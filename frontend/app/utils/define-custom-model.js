import DS from 'ember-data';

/* This util is used to define custom fields in run time in a modules model so that
 we can leverage the embers capability to observe attribute change in the custom fields also */

export default function defineCustomModel({ fieldsModelName, customModel, callBack, params, utc=true, queryParams = {} }, store) {

	function defineCustomFieldModel(fields, customModel) {
		let fieldObj = {};
		fields.forEach((item) => {
			if(item.custom) {
				if(item.domType === 'checkbox') {
					fieldObj[item.name] = DS.attr('boolean');
				} else if(['number', 'big_number', 'decimal'].includes(item.domType)) {
					fieldObj[item.name] = DS.attr('number');
				} else if(item.domType === 'date' && utc !== false) {
					// this will convert in complete ISO8601 api format
					// if the api expectation is YYYY-MM-DD, you should handle in serializer
					fieldObj[item.name] = DS.attr('iso-date', { nullOnEmpty: true });
				} else {
					fieldObj[item.name] = DS.attr('string');
				}
			}
		});
		customModel.reopen(fieldObj);
	}

	return store.query(fieldsModelName, queryParams).then((fields) => {
		defineCustomFieldModel(fields, customModel);
		if(callBack) {
				return callBack(params, fields);
		} else {
				return {};
		}
	});
}
