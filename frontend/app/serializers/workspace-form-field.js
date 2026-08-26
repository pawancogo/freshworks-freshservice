import FormFieldSerializer from 'ember-dynamic-form/serializers/field';
import { sectionArrayToFlatStructure } from 'freshservice/utils/serializer-utils/serializer-util';
import { FIELD_NAME_MAP, CLIENT_STATES_OLD } from 'freshservice/constants/clients/common';

export default class WorkspaceFormFieldSerializer extends FormFieldSerializer {
	normalizeFindAllResponse(store, modelClass, payload, id, requestType) {
		// map field name to model attribute name
		const fieldCallback = (field) => {
			field.name = FIELD_NAME_MAP[field.name] || field.name;
		}
		const workspace_form_fields = sectionArrayToFlatStructure(payload.workspace_form_fields, fieldCallback);
		
		// Backend choices not in sync with new enum values
		// Temporarily mapping backend values to new enum values
		const state = workspace_form_fields.find(field => field.name === 'state');
		if(state && state.choices) {
			state.choices = state.choices.map((choice) => ({...choice, id: CLIENT_STATES_OLD[choice.id]}));
		}
		return super.normalizeFindAllResponse(
			store,
			modelClass,
			{ workspace_form_fields },
			id,
			requestType
		);
	}
}