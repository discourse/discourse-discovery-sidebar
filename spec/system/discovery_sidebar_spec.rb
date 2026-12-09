# frozen_string_literal: true

RSpec.describe "Discovery sidebar" do
  let!(:theme) { upload_theme_or_component }

  fab!(:admin)
  fab!(:user)
  fab!(:parent_category) { Fabricate(:category, name: "Product") }
  fab!(:subcategory) do
    Fabricate(:category, name: "Product ideas", parent_category: parent_category)
  end
  fab!(:other_category) { Fabricate(:category, name: "Off topic") }

  let(:sidebar) { ".discovery-layout__sidebar" }

  def update_setting(name, value)
    theme.update_setting(name, value)
    theme.save!
  end

  def create_event(title, starts_at)
    start = starts_at.utc.strftime("%Y-%m-%d %H:%M")
    PostCreator.create!(
      admin,
      title:,
      raw: "[event start=\"#{start}\" status=\"public\" timezone=\"UTC\"]\n[/event]",
    )
  end

  before { sign_in(user) }

  describe "layout" do
    it "renders the panels on topic lists" do
      visit("/latest")

      expect(page).to have_css("#{sidebar} .block-space.--global")
      expect(page).to have_css("#{sidebar} .block-topics")
      expect(page).to have_css("#{sidebar} .block-resources")
    end

    it "renders the panels on the categories page only when the space panel links there" do
      visit("/categories")

      expect(page).to have_css(".category-list, .category-boxes")
      expect(page).to have_no_css("#{sidebar} .block-space")
      expect(page).to have_no_css("#{sidebar} .block-topics")
      expect(page).to have_no_css("#{sidebar} .block-resources")

      update_setting(:spaces, [{ "all_spaces_url" => "/categories" }])
      visit("/categories")

      expect(page).to have_css("#{sidebar} .block-space.--global")
      expect(page).to have_css("#{sidebar} .block-topics")
      expect(page).to have_css("#{sidebar} .block-resources")
    end
  end

  describe "space panel" do
    it "lists the top-level categories on global lists" do
      visit("/latest")

      within("#{sidebar} .block-space") do
        expect(page).to have_css(".block-space__name", text: parent_category.name)
        expect(page).to have_css(".block-space__name", text: other_category.name)
        expect(page).to have_no_css(".block-space__name", text: subcategory.name)
      end
    end

    it "shows the parent and its subcategories on a subcategory page, the current one marked" do
      visit(subcategory.url)

      within("#{sidebar} .block-space") do
        expect(page).to have_css(".block-space__head", text: parent_category.name)
        expect(page).to have_css(".block-space__item.--current", text: subcategory.name)
      end
    end

    it "applies a scoped entry on its categories and the fallback elsewhere" do
      update_setting(
        :spaces,
        [
          { "categories" => [other_category.id], "all_spaces_url" => "/categories" },
          { "all_spaces_url" => "/latest" },
        ],
      )

      visit(other_category.url)
      expect(page).to have_css("#{sidebar} .block-space .block-panel__link[href$='/categories']")

      visit(parent_category.url)
      expect(page).to have_css("#{sidebar} .block-space .block-panel__link[href$='/latest']")
    end

    it "shows only on scoped categories when there is no fallback entry" do
      update_setting(:spaces, [{ "categories" => [other_category.id], "all_spaces_url" => "/" }])

      visit(other_category.url)
      expect(page).to have_css("#{sidebar} .block-space")

      visit(parent_category.url)
      expect(page).to have_css("#{sidebar} .block-topics")
      expect(page).to have_no_css("#{sidebar} .block-space")
    end
  end

  describe "events panel" do
    before do
      SiteSetting.discourse_events_enabled = true
      SiteSetting.discourse_post_event_enabled = true
    end

    it "lists upcoming events" do
      create_event("Community meetup next week", 3.days.from_now)

      visit("/latest")

      within("#{sidebar} .block-events") do
        expect(page).to have_css(".block-panel__title", text: "Upcoming events")
        expect(page).to have_css(".block-events__name", text: "Community meetup next week")
      end
    end

    it "lists an all-day event of today as upcoming" do
      topic = Fabricate(:topic_with_op, title: "All-day community workshop")
      Fabricate(
        :event,
        post: topic.first_post,
        all_day: true,
        original_starts_at: Time.now.utc.midnight,
      )

      visit("/latest")

      within("#{sidebar} .block-events") do
        expect(page).to have_css(".block-panel__title", text: "Upcoming events")
        expect(page).to have_css(".block-events__name", text: "All-day community workshop")
      end
    end

    it "falls back to recent events when none are upcoming" do
      create_event("Community meetup last week", 5.days.ago)

      visit("/latest")

      within("#{sidebar} .block-events") do
        expect(page).to have_css(".block-panel__title", text: "Recent events")
        expect(page).to have_css(".block-events__name", text: "Community meetup last week")
      end
    end

    it "hides the panel when the events plugin is disabled" do
      SiteSetting.discourse_events_enabled = false

      visit("/latest")

      expect(page).to have_css("#{sidebar} .block-space")
      expect(page).to have_no_css("#{sidebar} .block-events")
    end
  end

  describe "leaderboard panel" do
    fab!(:leaderboard) { Fabricate(:gamification_leaderboard, name: "Top helpers") }
    fab!(:scorer) { Fabricate(:user, username: "top_scorer") }

    before do
      SiteSetting.discourse_gamification_enabled = true
      Fabricate(
        :gamification_leaderboard_score,
        leaderboard_id: leaderboard.id,
        user_id: scorer.id,
        score: 25,
      )
      DiscourseGamification::LeaderboardCachedView.create_all
    end

    it "lists the default leaderboard under its own name" do
      visit("/latest")

      within("#{sidebar} .block-leaderboard") do
        expect(page).to have_css(".block-panel__title", text: "Top helpers")
        expect(page).to have_css(".block-leaderboard__name", text: "top_scorer")
      end
    end

    it "hides the panel when the gamification plugin is disabled" do
      SiteSetting.discourse_gamification_enabled = false

      visit("/latest")

      expect(page).to have_css("#{sidebar} .block-space")
      expect(page).to have_no_css("#{sidebar} .block-leaderboard")
    end
  end

  describe "topics panel" do
    fab!(:tag) { Fabricate(:tag, name: "featured") }
    fab!(:tagged_topic) do
      Fabricate(:topic_with_op, title: "A tagged topic about pricing", tags: [tag])
    end
    fab!(:untagged_topic) { Fabricate(:topic_with_op, title: "An untagged topic about billing") }
    fab!(:pinned_topic) do
      Fabricate(:topic_with_op, title: "A pinned topic with the rules", pinned_at: 1.hour.ago)
    end

    fab!(:category_topic) do
      Fabricate(:topic_with_op, title: "A topic inside the product category", category: subcategory)
    end

    before { update_setting(:topic_lists, [{ "order" => "activity" }]) }

    it "leaves out pinned topics" do
      visit("/latest")

      within("#{sidebar} .block-topics") do
        expect(page).to have_css(".block-topics__title", text: tagged_topic.title)
        expect(page).to have_css(".block-topics__title", text: untagged_topic.title)
        expect(page).to have_no_css(".block-topics__title", text: pinned_topic.title)
      end
    end

    it "narrows the list to the configured tag" do
      update_setting(:topic_lists, [{ "order" => "activity", "tag" => [tag.name] }])

      visit("/latest")

      within("#{sidebar} .block-topics") do
        expect(page).to have_css(".block-topics__title", text: tagged_topic.title)
        expect(page).to have_no_css(".block-topics__title", text: untagged_topic.title)
      end
    end

    it "narrows the list to the current top-level category" do
      visit("/c/#{parent_category.slug}/#{parent_category.id}")

      within("#{sidebar} .block-topics") do
        expect(page).to have_css(".block-topics__title", text: category_topic.title)
        expect(page).to have_no_css(".block-topics__title", text: untagged_topic.title)
      end
    end

    it "sorts the list by the configured order" do
      untagged_topic.update!(like_count: 10)
      update_setting(:topic_lists, [{ "order" => "likes" }])

      visit("/latest")

      expect(page).to have_css(
        "#{sidebar} .block-topics__row:first-child .block-topics__title",
        text: untagged_topic.title,
      )
    end

    it "links to the same list of the current top-level category" do
      update_setting(:topic_lists, [{ "order" => "likes" }])

      visit("/c/#{subcategory.slug}/#{subcategory.id}")

      expect(page).to have_css(
        "#{sidebar} .block-topics .block-panel__link[href='/c/#{parent_category.slug}/#{parent_category.id}/l/latest?order=likes']",
      )
    end
  end

  describe "resources panel" do
    before do
      update_setting(
        :resources,
        [
          {
            "translation_key" => "product",
            "categories" => [parent_category.id],
            "links" => [
              {
                "translation_key" => "docs",
                "title" => "Product docs",
                "description" => "Uses %{placeholder} as typed",
                "url" => "/docs",
              },
            ],
          },
        ],
      )
    end

    it "shows the saved text as typed" do
      visit(parent_category.url)

      within("#{sidebar} .block-resources") do
        expect(page).to have_css(".block-resources__label", text: "Product docs")
        expect(page).to have_css(
          ".block-resources__description",
          text: "Uses %{placeholder} as typed",
        )
      end
    end

    it "shows the translation in the user's language" do
      user.update!(locale: "fr")
      I18n.with_locale(:fr) do
        theme.update_translation("resources.product.links.docs.title", "Documentation produit")
        theme.update_translation("resources.product.links.docs.description", "Guides et API")
      end
      theme.save!

      visit(parent_category.url)

      within("#{sidebar} .block-resources") do
        expect(page).to have_css(".block-resources__label", text: "Documentation produit")
        expect(page).to have_css(".block-resources__description", text: "Guides et API")
      end
    end
  end
end
