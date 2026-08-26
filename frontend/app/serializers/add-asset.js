import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';
import {
	AUTOCOMPLETE_FIELDS
} from 'freshservice/constants/purchase-orders/add-to-inventory';

export default class AddAsset extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	attrs = {
		assets: { embedded: 'always' }
	}

	serialize(snapshot) {
		let json = super.serialize(...arguments);

		let type_field = {};
		// HACK: The field are not getting the values while serialize the data,
		// may be due to the dynamically constructing the model prop.
		snapshot.record.typeFieldAttrs.forEach((item) => {
			type_field[item] = snapshot.record.customField[item]
		});

		// This approach is the hacky way to serializing the autocomplete field.
		// In other modules we are sending the autocomplete fields as an object.
		// So that will helps us to repopulate the selected data in the EDIT page scenatios.
		json = this.serializeAutocompleteField(json);

		json.type_fields = type_field;

		delete json.custom_field;

		return { asset: json };
	}

	serializeAutocompleteField(json) {
		Object.keys(json).forEach((item) => {
			if(AUTOCOMPLETE_FIELDS.includes(item)) {
				json[item] = (item == 'agent_id') ? json[item].user_id : json[item].id
			}
		});

		return json;
	}
}
