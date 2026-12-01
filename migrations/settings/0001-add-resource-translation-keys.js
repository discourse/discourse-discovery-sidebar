// Gives saved resource entries and their links the translation_key that
// translatable labels and descriptions need. Existing keys are kept.
function addKeys(objects, prefix) {
  const used = new Set(objects.map((object) => object.translation_key));
  let next = 1;

  return objects.map((object) => {
    if (object.translation_key) {
      return object;
    }

    let key;
    do {
      key = `${prefix}_${next++}`;
    } while (used.has(key));
    used.add(key);

    return { ...object, translation_key: key };
  });
}

export default function migrate(settings) {
  if (settings.has("resources")) {
    settings.set(
      "resources",
      addKeys(settings.get("resources"), "resources").map((entry) => ({
        ...entry,
        links: addKeys(entry.links ?? [], "link"),
      }))
    );
  }

  return settings;
}
