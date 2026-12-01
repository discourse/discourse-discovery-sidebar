// Renames the label field of saved resource links to title. A nested field
// named label clashed with the admin label of the links collection.
function renameLabel({ label, ...link }) {
  if (label === undefined || "title" in link) {
    return link;
  }

  return { ...link, title: label };
}

export default function migrate(settings) {
  if (settings.has("resources")) {
    settings.set(
      "resources",
      settings.get("resources").map((entry) => ({
        ...entry,
        links: (entry.links ?? []).map(renameLabel),
      }))
    );
  }

  return settings;
}
