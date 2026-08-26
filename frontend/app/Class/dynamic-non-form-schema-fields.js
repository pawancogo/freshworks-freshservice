import { tracked } from '@glimmer/tracking';

import { get, set, setProperties } from '@ember/object';

// DynamicNonFormSchemaFields - refers to any field outside form schema,& that needs participation in BR & CLC for field state management
export default class DynamicNonFormSchemaFields {

	// Generic state object to track fields & their states
	// Each field object to contain `fieldState` object - {editable, hidden, required, inValid}
	// field = { ..., fieldState: new DefaultState() }
	@tracked fields = {};
	@tracked inValidFields = [];

	// To be passed from the instantiating class with its context bound
	getDynamicNFSFieldValue() { }

	constructor(options) {
		this.getDynamicNFSFieldValue = options.getDynamicNFSFieldValue;
	}

	resetDynamicNFSFields() {
		this.fields = {};
	}

	/**
	 * @name setDynamicNFSFieldValue
	 * @param {object} field  - field data (like a field schema) viz, id, name, etc.,
	 * along with field states - editable, required, hidden, inValid -
	 * @returns
	 */
	setDynamicNFSFieldValue(field) {
		// field.name - ex: `cf_cfp_it_custom_planning_field_1`, `change_reason`, ...
		if (!field) return;

		this.fields = {
			...this.fields,
			[field.name]: { ...this.fields[field.name], ...field }
		};
	}

	// type = 'change-planning-field'
	getDynamicNFSFieldByStateType(type) {
		return Object.values(this.fields)?.filter(({ stateType }) => stateType === type);
	}

	updateDynamicNFSFieldState(fieldName, fieldState) {
		let field = this.fields[fieldName];
		if(!field || !fieldState) return;

		let { editable, required, hidden } = fieldState;
		setProperties(field.fieldState, { editable, hidden, required });
	}

	// Currently, all NFS fields must be validated together, not individually.
	// (Ex: Change details page - Planning fields + Maintenance window)
	areDynamicNFSFieldsValid(modelSchema) {
		let isValid = true;
		this.inValidFields = []; // start afresh !
		let name;

		for (name in this.fields) {
			if (Object.hasOwnProperty.call(this.fields, name)) {
				const field = this.fields[name];
				const hasModelData = get(modelSchema, field.modelPropertyPath);

				let fieldState = field.fieldState || field;
				const isFieldHidden = fieldState.hidden;
				const isFieldMandated = fieldState.required;

				// Hidden field ? skip validation
				if (isFieldHidden) continue;

				// Mandated field without model data ? set error state & propagate
				if (isFieldMandated && !hasModelData) {
					set(fieldState, 'inValid', true);
					this.inValidFields.push({ name, fieldName: field.fieldName, stateType: field.stateType });
					isValid = false;
				} else {
					if(fieldState.inValid === true) {
						set(fieldState, 'inValid', false);
						// If field is present in `inValidFields`, remove it, as it is not now.
						this.inValidFields = this.inValidFields.filter((field) => field.name !== name);
					}
				}
			}
		}

		return isValid;
	}
}
