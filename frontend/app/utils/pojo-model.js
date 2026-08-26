import { buildValidations } from 'ember-cp-validations';
import EmberObject, { defineProperty, set } from '@ember/object';

/**
 * A factory function that creates a POJO Model with specified keys and validations.
 * 
 * @param {Array} keys - An array of property keys for the EmberObject.
 * @param {Object} validations - Validation rules to be applied using ember-cp-validations.
 * @returns {EmberObject} - An EmberObject instance with the specified keys and validations.
 * 
 * Usage:
 * 
 * import POJOModel from 'freshservice/utils/pojo-model';
 * 
 * const PERSON_VALIDATION = { name: validator('length', { min: 1, max: 1000 }) }
 * @classic class PersonModel extends POJOModel(['name'], PERSON_VALIDATION) {};
 * 
 * @tracked personModel = PersonModel.create(getOwner(this).ownerInjection());
 * 
 */

export default function (keys = [], validations = {}) {
  return EmberObject.extend(buildValidations(validations), {
    /**
     * Initialization method that sets up the EmberObject with specified keys.
     */
    init() {
      this._super(...arguments);
      this.keys = keys;
      this.createKeys();
    },

    /**
     * Method to dynamically create properties on the EmberObject based on specified keys.
     */
    createKeys() {
      this.keys.forEach((attribute) => defineProperty(this, attribute, undefined));
    },

    /**
     * Method to convert the EmberObject to a plain object
     * @returns {Object} - A plain JavaScript object with keys and their corresponding values.
     */
    toJSON() {
      return this.keys.reduce((obj, key) => ({ ...obj, [key]: this[key]?.string || this[key] }), {});
    },

    /**
     * Method to get the value of a specified key.
     * @param {string} key - The key for which to retrieve the value.
     * @returns {*} - The value associated with the specified key.
     */
    get(key = '') {
      return this[key];
    },

    /**
     * Method to set values for specified keys based on provided data.
     * @param {Object} data - An object containing key-value pairs to set on the EmberObject.
     */
    set(data = {}) {
      this.keys.forEach((key) => (data[key] && set(this, key, data[key])));
    }
  });
}
