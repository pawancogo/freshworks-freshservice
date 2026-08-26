import { isPresent } from '@ember/utils';
import { LOOKUP_DATA_SOURCE_MAP } from 'freshservice/constants/common/form-field-configs/default';
import TimeUtil from 'freshservice/utils/time-util';

const serializeValueByType = (value, { fieldType, dateOnly } = {}, { momentService, utc = true, convertNumberToString = false } = {}) => {
	switch(fieldType) {
		case 'custom_number':
			if (convertNumberToString) {
				return isNaN(value) ? value : (value + '').split('.')[0];
			} else {
				return isNaN(value) ? value : Math.trunc ? Math.trunc(value) : ~~value;
			}
		case 'custom_decimal':
			return +value;
		case 'custom_date':
			// Convert UTC ISO8601 to API format (date & date time)
			// for date only field API expects to be YYYY-MM-DD
			if(utc === false) {
				return value;
			} else {
				// when templates are applied, these values are set directly on the model, we are handling those scenatios here
				if(typeof value === 'string' && value.length === 10) {
					value = TimeUtil.getISOFormat({ date: value, momentService });
				}
				return momentService.moment(value).locale('en').format(dateOnly ? 'YYYY-MM-DD' : '');
			}
		case 'date':
			return value || null;

		case 'dropdown_blank':
			return value ? parseInt(value) : value;

		case 'custom_lookup':
			return value.id;

		case 'custom_multi_lookup':
			return value.map(_value => _value.id);

		default:
			return value;
	}
};

/**
 * Extracts all the custom fields data and serialize the data
 *
 * @param {EmberDataStore} store
 * @param {Object} customFields Custom Fields JSON
 * @param {Object} options {module: 'x', removePrefix: boolean}
 * @returns
 */
const serializeCustomFields = (store, customFields, { module, removePrefix, isEdit, momentService, utc, convertNumberToString, convertCheckboxToBoolean, moduleFieldName }) => {
	const formFieldModelName = moduleFieldName || `${module}-form-field`;
	const customFieldsArray = store.peekAll(formFieldModelName).filterBy('defaultField', false);

	const customFieldsSerializedData = {};

	const fieldTypesMapByCustomFieldName = customFieldsArray.reduce((map, { name: customFieldName, fieldType, dateOnly, lookupConfig }) => {
		const key = removePrefix ? customFieldName.replace('cf_', '') : customFieldName;
		if(lookupConfig?.data_source && LOOKUP_DATA_SOURCE_MAP[lookupConfig.data_source] === 'locations') {
			// Incase of location lookup, we are consuming it like a dropdown and multidropdown in various other places like list, once that is changed to autocomplete we can remove this check by changing inputType in BE itself
			fieldType = (fieldType === 'custom_multi_select_dropdown') ? 'custom_multi_lookup' : 'custom_lookup'
		}
		if(module === 'asset' && fieldType === 'lookup') {
			fieldType = 'custom_lookup';
		}
		map.set(key, { fieldType, dateOnly });
		return map;
	}, new Map());

	Object.keys(customFields).forEach(cfKey => {
		const value = customFields[cfKey];
		// TODO: Need to remove the invalidFieldNames sent to this util and handle it in ember-form and section-field-validation util
		if (isPresent(value)) {
			customFieldsSerializedData[cfKey] = serializeValueByType(value, fieldTypesMapByCustomFieldName.get(cfKey), { momentService, utc, convertNumberToString });
		} else if(isEdit) { // For ticket details, we have reset value cases which is not valid for new ticket. This adding isEdit check to allow null value in request payload.
			const shouldUpdateAsBoolean = convertCheckboxToBoolean && fieldTypesMapByCustomFieldName.get(cfKey)?.fieldType === 'custom_checkbox';
			customFieldsSerializedData[cfKey] = shouldUpdateAsBoolean ? Boolean(value) : value;
		}
	});

	return customFieldsSerializedData;
}

/**
 * Recursively collects formula field names from a tree of fields (including nested section fields).
 * @param {Array} fields - Array of field schema objects (may have nested .fields)
 * @returns {Set<string>} - Set of formula field names
 */
const collectFormulaFieldNames = (fields, { isFormulaField, normalizeFieldName }) => {
	const names = new Set();
	fields.forEach(field => {
		if (isFormulaField(field) && normalizeFieldName(field)) {
			names.add(normalizeFieldName(field));
		}
		const nested = field?.fields;
		if (Array.isArray(nested) && nested.length > 0) {
			collectFormulaFieldNames(nested, { isFormulaField, normalizeFieldName }).forEach(name => names.add(name));
		}
	});
	return names;
};

/**
 * Filters out formula fields from custom fields object
 * Formula fields are computed by the backend, so they should not be sent in the request payload
 *
 * @param {Object} customFields - Custom fields object with field names as keys
 * @param {Object} serviceItem - Service item model containing field definitions in customFields array
 * @returns {Object} - Filtered custom fields object without formula fields
 */
const filterFormulaFields = (customFields, customFieldOptionsObj, { isFormulaField, normalizeFieldName }) => {
	// Get formula field names (including inside sections) as a Set
	const formulaFieldNames = collectFormulaFieldNames(customFieldOptionsObj, { isFormulaField, normalizeFieldName });

	// Filter out formula fields from custom_fields
	return Object.fromEntries(
		Object.entries(customFields).filter(([key]) => !formulaFieldNames.has(key))
	);
};

const filterServiceItemFormulaFields = (customFields, serviceItem) => {
	if (!serviceItem?.customFields || !Array.isArray(serviceItem.customFields)) {
		return customFields;
	}

	return filterFormulaFields(customFields, serviceItem.customFields, {
		isFormulaField: field => field.field_options?.formula === 'true',
		normalizeFieldName: field => field.name
	});
};

/**
 * Helper to filter formula fields from custom_fields by finding the service item from store
 * 
 * @param {Object} customFields - Custom fields object to filter
 * @param {String} itemId - Service item ID or display_id
 * @param {Object} store - Ember Data store
 * @returns {Object} - Filtered custom fields object without formula fields
 */
const filterFormulaFieldsByItemId = (customFields, itemId, store) => {
	if (!customFields || !itemId || !store) {
		return customFields;
	}

	const serviceItem = store.peekAll('service-item').find(item => 
		(item.displayId == itemId || item.id == itemId) && Array.isArray(item.customFields)
	);

	return serviceItem ? filterServiceItemFormulaFields(customFields, serviceItem) : customFields;
};

/**
 * Helper to filter formula fields from task custom_fields by using task field definitions from store.
 *
 * @param {Object} customFields - Task custom fields object to filter
 * @param {String} moduleName - Parent module name (ticket, change, problem, release)
 * @param {Object} store - Ember Data store
 * @returns {Object} - Filtered custom fields without formula keys
 */
const filterTaskFormulaFields = (customFields, customFieldOptions) => {
	return filterFormulaFields(customFields, customFieldOptions, {
		isFormulaField: field => field.fieldOptions?.formula === 'true',
		normalizeFieldName: field => field.name?.replace('cf_', '')
	});
};

export { serializeValueByType, serializeCustomFields, filterFormulaFields, filterFormulaFieldsByItemId, filterTaskFormulaFields, filterServiceItemFormulaFields };
