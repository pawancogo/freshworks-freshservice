import moment from 'moment';

/**
 * Checks if a string is a valid date
 * @param {string} dateString - The string to validate
 * @returns {boolean} - True if valid date string
 */
export function isValidDateString(dateString) {
	const isString = typeof dateString === 'string';
	return (isNaN(Number(dateString)) && isString) && moment(dateString).isValid();
}

/**
 * Converts resolved value based on form field type
 * @param {Object} fieldConfig - The field configuration object
 * @param {Object} fieldData - The resolved value object with value and type
 * @param {string} dateFormat - The date format string from currentAccount.dateFormat
 * @param {Function} isValidDateFn - The isValidDate function to use for date validation
 * @returns {*} - The converted value
 */
export function getResolvedFieldValue(
	{ type: activeFieldType, choices, field_options: { data_source: activeDataSource } = {} },
	{ id, value, type: fieldType, data_source: dataSource}
) {
	if (value === null || value === undefined || String(value).trim() === '') {
		return value;
	}

	switch (activeFieldType) {
		case 'date_time': {	
			// When form field is date and resolved value is valid date, it can be converted to date
			return isValidDateString(value) ? value : null;
		}
		case 'number': {
			const convertedValue = Number(value);
			// When form field is integer, convert to integer
			return !isNaN(convertedValue) && Number.isInteger(convertedValue) ? convertedValue : null;
		}
		case 'decimal': {
			const convertedValue = Number(value);
			return !isNaN(convertedValue) ? convertedValue : null;
		}
		case 'checkbox': {
			// When form field is checkbox, ensure boolean value
			return fieldType === activeFieldType && value;
		}
		case 'dropdown':
			return ((fieldType === activeFieldType) && id && choices.find((choice) => choice.id === id)) ? id : null;
		case 'lookup': {
			if (fieldType === activeFieldType && dataSource === activeDataSource && value) {
				return { id: id, name: value, value, email: value };
			}
			return null;
		}
		default:
			return typeof value === 'boolean' ? '' : value;
	}
}
