import Component from "@glimmer/component";
import { themePrefix } from "virtual:theme";
import { block } from "discourse/blocks";
import getURL from "discourse/lib/get-url";
import dIcon from "discourse/ui-kit/helpers/d-icon";
import I18n, { i18n } from "discourse-i18n";
import BlockPanel from "../components/block-panel";

function isExternal(url) {
  try {
    return (
      new URL(url, window.location.origin).origin !== window.location.origin
    );
  } catch {
    return false;
  }
}

// Reads translated link text without interpolation, so text an admin typed
// with %{…} shows as entered. The saved value covers sites where the theme
// translations leave the object text out.
function linkText(prefix, link, field) {
  const translation = I18n.findTranslationWithFallback(
    themePrefix(`${prefix}.links.${link.translation_key}.${field}`),
    {}
  );
  return (translation ?? link[field])?.trim() || null;
}

function normalizeLink(prefix, link) {
  const url = link.url?.trim();
  const title = linkText(prefix, link, "title");
  if (!title || !url) {
    return null;
  }
  const external = isExternal(url);
  return {
    title,
    description: linkText(prefix, link, "description"),
    icon: link.icon?.trim() || null,
    url:
      /^[a-z][a-z\d+.-]*:/i.test(url) || url.startsWith("//")
        ? url
        : getURL(url.startsWith("/") ? url : `/${url}`),
    external,
  };
}

// The layout selects the resource links for the current category and passes
// them here, with the translation prefix of their entry. Link fields follow
// core's link-list block (url, icon, description), except title, which
// link-list calls label: a nested label field would clash with the admin label
// of the links collection in the theme locale file.
@block("theme:discovery-sidebar:resources", {
  description: "A titled list of resource links",
  args: {
    title: { type: "string", required: true },
    icon: { type: "string" },
    mobile: { type: "boolean", default: false },
    translationPrefix: { type: "string", required: true },
    links: { type: "array", default: [] },
  },
})
export default class BlockResources extends Component {
  get links() {
    return (this.args.links ?? [])
      .map((link) => normalizeLink(this.args.translationPrefix, link))
      .filter(Boolean);
  }

  <template>
    {{#if this.links.length}}
      <BlockPanel
        @title={{i18n (themePrefix @title)}}
        @icon={{@icon}}
        @mobile={{@mobile}}
        class="block-resources"
      >
        <:content>
          <ul class="block-resources__list">
            {{#each this.links as |link|}}
              <li class="block-resources__item">
                <a
                  class="block-resources__link"
                  href={{link.url}}
                  target={{if link.external "_blank"}}
                  rel={{if link.external "noopener noreferrer"}}
                >
                  {{#if link.icon}}
                    <span class="block-resources__icon">{{dIcon
                        link.icon
                      }}</span>
                  {{/if}}
                  <span class="block-resources__text">
                    <span class="block-resources__label">{{link.title}}</span>
                    {{#if link.description}}
                      <span
                        class="block-resources__description"
                      >{{link.description}}</span>
                    {{/if}}
                  </span>
                </a>
              </li>
            {{/each}}
          </ul>
        </:content>
      </BlockPanel>
    {{/if}}
  </template>
}
