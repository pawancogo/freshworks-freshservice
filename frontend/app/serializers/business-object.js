import ApplicationSerializer from './application';
import { VISIBILITY_KEYS } from 'freshservice/constants/business-object-constants';


export default ApplicationSerializer.extend({

	serialize(snapshot) {
		let json = this._super(...arguments);

		if (json.fields === undefined)
			json.fields = snapshot.attributes().fields.map(field => field.attributes())
		if(json.fields) this.removeKeys(json);
		return json;
	},

	removeKeys(json){
		if(json.fields.length) {
			json.fields.forEach(field => {
				field.id = field._id;
				delete field["_id"];
				delete field["removed"];
				if(field.field_options.attr) {
					let fieldObj = {};

					VISIBILITY_KEYS.forEach(key => {
						if(field.field_options.attr(key) !== undefined && field.field_options.attr(key) !== null)
							fieldObj[key] = field.field_options.attr(key)
					})
					field.field_options = Object.assign({}, fieldObj)
				}

			})
		}
	},

	normalizeResponse(store, ModelClass, payload, id, requestName) {
		if(payload.business_object) {
			payload.business_object.records_count =  payload.business_object.meta && payload.business_object.meta.total_records_count;
			this.manipulateFields(payload.business_object.fields);
		}
		return this._super(store, ModelClass, payload, id, requestName);
	},

	/**
	 *  Due to the API constraints, we are merging two different attributes to form a model
	 *  Merging field_options and meta attributes
	 *  Formed field_options with attributes - source_id, source_name, field_id, field_name
	 */
	manipulateFields(fields) {
		if(fields) {
			fields.forEach(field => {
				field._id = field.id;
				if(field.type == 'SECTION' && field.fields.length) {
					field.required = field.fields[0].required;
				}
				if(field.meta) {
					field.removed = field.meta.deleted_field;
					field.field_options.source_name = field.field_options.source_id && field.meta.source_name
					field.field_options.field_name = field.field_options.field_id && field.meta.field_name
				}
			})
		}
	}
});
