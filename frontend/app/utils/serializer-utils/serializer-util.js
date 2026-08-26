import { camelCaseToSnakeCase } from 'freshservice/utils/common';

const addAttributesToJson = ({ json, snapshot, forcedAttributes }) => {
	forcedAttributes.forEach(field => {
    const fieldCamelCase = field;  // Sending fields in camelCase already
    const fieldSnakeCase = camelCaseToSnakeCase(field);  // Convert camelCase to snake_case

    if (snapshot.record[fieldCamelCase]) {
      json[fieldSnakeCase] = snapshot.record[fieldCamelCase];
    }
  });
	return json;
}

/**
 * Converts an array of sections with fields into a flat structure of fields.
 * Each field will have a `parent_of` property set to the name of its parent section.
 * Optionally, a callback function can be applied to each field.
 *
 * @param {Array} sections - The array of sections to be flattened. Each section should have a `name` property and a `fields` array.
 * @param {Function} [fieldCallback=null] - An optional callback function to be applied to each field.
 * @returns {Array} - A flat array of fields with the `parent_of` property set.
 */
function sectionArrayToFlatStructure(sections = [], fieldCallback = null) {
  return sections.reduce((acc, section) => {
    section.fields.reduce((acc, field) => {
      field.parent_of = section.name;
      if (typeof fieldCallback === 'function') {
        fieldCallback(field);
      }
      acc.push(field);
      return acc;
    }, acc);
    return acc;
  }, []);
}

export { addAttributesToJson, sectionArrayToFlatStructure }
