import { set } from '@ember/object';
import { KEYWORDS } from 'freshservice/constants/service-requests/common';

const SERVER_ERROR_TYPE =  { INLINE: 'inline' }

/**
 * Processes inline field validation errors and attaches them to the model.
 * Extracts field names and error messages from the error details and converts them
 * to server field errors that can be displayed inline in the form.
 * 
 * @param {Object} options
 * @param {Array} options.inlineFieldErrors - Array of inline validation error objects
 * @param {Object} options.model - The service request model to attach errors to
 */

function handleSIFieldValidationsError({inlineFieldErrors, model}) {
	if (!inlineFieldErrors.length) return;
	const serverFieldErrors = {}
	const childItemServerFieldErrors = {};
	inlineFieldErrors?.forEach((error) => {
		const { field: fieldName, message, meta } = error.detail;
		const itemId = meta?.item_id || model.itemId;
		const isParent = itemId === model.itemId;
		const modelAttributeName = isParent? `customField.${KEYWORDS.PREFIX}${fieldName}` : `${KEYWORDS.PREFIX}${meta.field_name}`;
		if(isParent) {
			serverFieldErrors[modelAttributeName] = message;
		} else {
			childItemServerFieldErrors[itemId] = childItemServerFieldErrors[itemId] || {};
			childItemServerFieldErrors[itemId][modelAttributeName] = message;
		}
	});
	if(Object.keys(serverFieldErrors).length) {
		set(model, 'serverErrors', serverFieldErrors);
	}

	// attach error for child items
		if(model.childItems?.length) {
			Object.entries(childItemServerFieldErrors).forEach(([itemId]) => {
				const childItem  = model.childItems?.findBy('service_item_id', itemId);
				set(childItem.customField, 'serverErrors', childItemServerFieldErrors[itemId]);
			})
		}
}

/**
 * Checks if inline field validation errors exist and applies them via a handler function.
 * Filters errors by the INLINE type and invokes the provided handler if any are found.
 * 
 * @param {Object} errClass - The error response object containing errors array
 * @param {Function} handlerFn - Callback function to handle filtered inline errors
 * @returns {boolean} - True if inline errors were found and handler was called, false otherwise
 */

function hasInlineFieldValidationErrorsApplied(errClass, handlerFn) {
    const inlineFieldErrors = errClass?.errors?.filter(
        er => er.detail.meta?.type === SERVER_ERROR_TYPE.INLINE
    );
    if (inlineFieldErrors?.length > 0) {
        handlerFn(inlineFieldErrors);
        return true;
    }
    return false;
}

export {
	handleSIFieldValidationsError,
	hasInlineFieldValidationErrorsApplied
}