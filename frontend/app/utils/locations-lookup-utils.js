/*
	These util functions are required and used only by Change module temporarily for legacy backward compatibility purposes
*/
import { A } from '@ember/array';
import { LOOKUP_DATA_SOURCE_MAP } from 'freshservice/constants/common/form-field-configs/default';
import { OBJECT_UTILS } from 'freshservice/utils/common';

const isLocationsLookupField =  (query = {}) => {
	return query.type === 'custom_field' && query.datasource && LOOKUP_DATA_SOURCE_MAP[query.datasource] === 'locations';
}

// modifying incoming payload changes for `change` lookup `locations` field
const modifyIncomingValueForChangeLocationsLookupField = (value = A([])) => {
	return value.map(v => OBJECT_UTILS.isObject(v) ? v['id'] : v);
}

// modifying outgoing payload changes for `change` lookup `locations` field
const modifyOutgoingValueForChangeLocationsLookupField = (value = A([])) => {
	return value.map(v => OBJECT_UTILS.isObject(v) ? v : { id: v });
}

export {
	isLocationsLookupField,
	modifyIncomingValueForChangeLocationsLookupField,
	modifyOutgoingValueForChangeLocationsLookupField
};
