import BaseValidator from 'ember-cp-validations/validators/base';

const RichTextValidator = BaseValidator.extend({

	/**
	 * Validates the presence of non-blank content
	 * in the Froala rich text editor field
	 *
	 * @param value String
	 * @param options Object
	 * @returns {boolean|String}
	 */
	validate(value, options /*, model, attribute */) {

		let el = document.createElement('div');
		el.innerHTML = value;
		let trimmed = el.innerText.trim();
		let isValid = trimmed.length > 0;

		if (options.includeImageCheck) {
			isValid = isValid || el.querySelector('img');
		}
		// TODO: To replace with regex check later, instead of DOM manipulation hack.
		// Checks only empty <p> tags and <br> tags as of now. (https://regex101.com/r/uqdY3h/1)
		// let pattern = `<([^>\\s]+)[^>]*>(?:\\s*(?:<br>|<br \\/>|<br\\/>|&nbsp;|&thinsp;|&ensp;|&emsp;|&#8201;|&#8194;|&#8195;)\\s*)*<\\/\\1>`;

		return isValid || this.createErrorMessage('richTextValidator', value, options);
	}

});

export default RichTextValidator;
