import Transform from '@ember-data/serializer/transform';
import { isEmpty } from '@ember/utils';

/**
 * Transform for rich text (Froala) custom fields
 * Adds inline styles to tables for better email rendering
 */
export default class RichText extends Transform {

  /**
   * Serialize rich text content - add inline styles to tables
   * @param {String} deserializedData - HTML content from Froala editor
   * @returns {String} - HTML with inline table styles
   */
  serialize(deserializedData) {
    let value = deserializedData.toString();

		// Handle if the value is already wrapped in {string: value} format
    if (isEmpty(value)) return null;

    const container = document.createElement('div');
    container.innerHTML = value;

    // Add border-collapse and border to all tables
    container.querySelectorAll('table').forEach(table => {
      table.style.borderCollapse = 'collapse';
      table.style.border = '1px solid #eaeef2';
    });

    // Add border and padding to all table cells
    container.querySelectorAll('th, td').forEach(cell => {
      cell.style.border = '1px solid #eaeef2';
      cell.style.padding = '8px';
    });

    return container.innerHTML;
  }

  /**
   * Deserialize rich text content - no transformation needed on load
   * @param {String} serializedData - HTML content from API
   * @returns {String} - Unmodified HTML
   */
  deserialize(serializedData) {
    return serializedData;
  }
}