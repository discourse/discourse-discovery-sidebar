# frozen_string_literal: true

RSpec.describe Theme do
  it "adds missing resource translation keys and renames link labels to titles" do
    directory = File.expand_path("../..", __dir__)
    settings = YAML.safe_load(File.read(File.join(directory, "settings.yml")))
    resources = settings["resources"]
    resources["default"].each do |entry|
      entry.delete("translation_key")
      entry["links"].each do |link|
        link.delete("translation_key")
        link["label"] = link.delete("title")
      end
    end
    properties = resources["schema"]["properties"]
    properties.delete("translation_key")
    link_schema = properties["links"]["schema"]
    link_schema["identifier"] = "label"
    link_properties = link_schema["properties"]
    link_properties.delete("translation_key")
    link_properties["label"] = link_properties.delete("title")
    %w[label description].each { |key| link_properties[key].delete("translatable") }

    theme = Fabricate(:theme, component: true)
    theme.set_field(target: :settings, name: "yaml", value: settings.to_yaml)
    theme.save!

    category = Fabricate(:category)
    saved = [
      {
        "categories" => [category.id],
        "links" => [
          { "translation_key" => "link_2", "label" => "Docs", "url" => "/docs" },
          { "label" => "Help", "url" => "/help" },
        ],
      },
      { "translation_key" => "resources_1", "links" => [] },
    ]
    theme.update_setting(:resources, saved)
    theme.save!

    updated = RemoteTheme.import_theme_from_directory(directory, theme_id: theme.id)

    expected = saved.deep_dup
    expected.first["translation_key"] = "resources_2"
    expected.first["links"].last["translation_key"] = "link_1"
    expected.first["links"].each { |link| link["title"] = link.delete("label") }
    expect(updated.get_setting(:resources)).to eq(expected)
    expect(updated.object_translation_defaults.keys).to contain_exactly(
      "resources.resources_2.links.link_2.title",
      "resources.resources_2.links.link_2.description",
      "resources.resources_2.links.link_1.title",
      "resources.resources_2.links.link_1.description",
    )
  end
end
