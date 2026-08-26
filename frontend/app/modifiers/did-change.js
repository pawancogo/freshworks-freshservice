import { modifier } from 'ember-modifier';

/**
 * Ember modifier that invokes a callback whenever the element is inserted or updated.
 * Combines the functionality of both `did-insert` and `did-update` modifiers.
 *
 * @param {HTMLElement} element - The DOM element the modifier is applied to.
 * @param {Array} positional - Positional arguments; the first item should be the callback function.
 * @param {Object} named - Named arguments passed to the modifier.
 *
 * @example
 * // Usage in template:
 * <div {{did-change this.handleChange @trackedValue arg1=val1}}></div>
 *
 * @remarks
 * The callback is called with the element, remaining positional arguments, and named arguments.
 */
export default modifier((element, positional, named) => {
	// positional[0] is the callback function
	let callback = positional[0];
	if (typeof callback === 'function') {
		callback(element, positional.slice(1), named);
	}
});
