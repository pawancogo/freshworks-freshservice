import Component from '@ember/component';
import {
	computed,
	get,
	set,
	setProperties
} from '@ember/object';
import { inject as service } from '@ember/service';
import { FIELD_TYPES, SECTION_TYPE, AUTO_COMPLETE_TYPE, RELATIONSHIP_TYPE, DEPENDENT_KEY, CAT_DEPENDENT_KEY, LOOKUP_ID, DROPDOWN_ID, DROPDOWN_TYPE, DROPDOWN_SUBFIELDS_NAMES } from 'freshservice/constants/business-object-constants';


export default Component.extend({

	fetch: service(),
	intl:service(),
	currentAccount: service(),

	isEdit: false,
	type: '',
	fieldName: '',
	hasNestedFields: false,
	showIdentityCheckbox: false,
	fieldTypes: FIELD_TYPES,
	selectedCatField: null,

	// Lifecycle methods
	init() {
		this._super(...arguments);
		let fieldModel = this.model,
				key = fieldModel?.type;

		// If key exists - Edit mode else create mode - If Edit mode, populate the form with values
		if(key) {
			let subKey = this.types[this.model.type].hasSubFields && this.model.fieldOptions.fieldType;
			let selectedType = (subKey && get(this, `types.${key}.subFields.${subKey}.type`)) || get(this,`types.${key}.type`)

			let sourceID = get(this,'model.fieldOptions') && get(this,'model.fieldOptions.sourceId');

			let lookupCOId = get(this,'model.fieldOptions') && get(this,'model.fieldOptions.lookupCOId');

			// Catalog item id
			let catId = get(this,'model.fieldOptions') && get(this,'model.fieldOptions.catalogItemId');

			let fieldID = get(this,'model.fieldOptions') && get(this,'model.fieldOptions.fieldId');

			setProperties(this, {
				'isEdit': true,
				'type': key,
				'fieldsList': get(this, `dropdownFields.${selectedType}`),
				'hasNestedFields': get(this,`types.${key}.hasSubFields`),
				'showIdentityCheckbox': this.canShowIdentityField(fieldModel)
			});

			// 'SECTION' is a type given to nested/dependent fields, here when a dependent field is selected
			// we automatically select the dropdown field type since SECTION fields are subset of dropdown fields
			// according to lego standards. Here '2' refers to dropdown type
			if(key == 'SECTION') {
				set(this, `types.AUTO_COMPLETE.subFields.2.selected`, true)
			} else {
				(subKey &&
				set(this, `types.${key}.subFields.${subKey}.selected`, true))
				||	set(this, `types.${key}.selected`, true)
			}

			let selectedField = (sourceID != null || sourceID != undefined);
			if(selectedField && selectedType === 'lookup'){
				let objectList;

				// Custom Object inside Lookup option
				if(parseInt(sourceID) === -1 && lookupCOId){
					objectList = get(this, 'fieldsList')[1];
					selectedField = objectList.options.find(item => item.id == lookupCOId);
				}
				else{ // Standard Lookup option
					objectList = get(this, 'fieldsList')[0];
					selectedField = objectList.options.find(item => item.id == parseInt(sourceID));
				}
			}
			else{
				selectedField = selectedField && get(this, 'fieldsList').find(item => item.id == parseInt(sourceID));
			}

			let selectedCatField = (catId != null || catId != undefined)
									&& selectedField.catalog_items
									&& selectedField.catalog_items.find(item => item.id == catId);
			setProperties(this, {
				'selectedField': selectedField,
				'selectedCatField': selectedCatField
			})
			if(!catId) {
				let selectedSubField = (fieldID != null || fieldID != undefined)
										 && selectedField.fields.find(item => item.id == fieldID);
				set(this, 'selectedSubField', selectedSubField)
			}
		}
		this.filterFieldTypeBasedOnFlag();
	},

	filterFieldTypeBasedOnFlag() {
		const hasCoLookupFieldTypeFeature = this.currentAccount.hasTempFeature("co_lookup_field_type");
		const key = this.model?.type;
		const isKeyDropdown = key === DROPDOWN_TYPE;

		this.updateSubFieldsValues(AUTO_COMPLETE_TYPE, LOOKUP_ID, !hasCoLookupFieldTypeFeature);
		this.updateSubFieldsValues(RELATIONSHIP_TYPE, LOOKUP_ID, hasCoLookupFieldTypeFeature);

		this.updateSubFieldsValues(AUTO_COMPLETE_TYPE, DROPDOWN_ID, !isKeyDropdown);
		this.updateSubFieldsValues(DROPDOWN_TYPE, DROPDOWN_ID, isKeyDropdown);
	},

	updateSubFieldsValues(key, subField, value) {
		// For now, updated the values of the constant based on erm checks, to avoid the breakages of existing code, since the similar behaviour has been observed in this component.
		// Ideally dynamically changing the values of the constants needs to be avoided. This needs to be rewritten in future
		set(this, `types.${key}.subFields.${subField}.hasSubFields`, value);
	},

	willDestroyElement(){
		this._super(...arguments);
		set(this, 'isEdit', false);
		this.removeSelectedFieldAttr(get(this, 'types'));
	},


	// Computed Values
	fieldsList: computed('dropdownFields', function() {
		return get(this, `dropdownFields.${get (this,'fieldName')}`)
	}),

	selectedField: computed('dropdownFields', function() {
		return get(this, `fieldsList.firstObject`)
	}),

	selectedSubField: computed(function() {
		return get(this, `selectedField.fields.firstObject`)
	}),


	// Functions
	removeSelectedFieldAttr(types) {
		Object.keys(types).forEach((key) => {
			if(types[key].selected) {
				set(types, `${key}.selected`, false);
			}
			else {
				(types[key].subFields) && this.removeSelectedFieldAttr(types[key].subFields)
			}
		});
	},

	changeField(key, field) {
		const selectedType = field['type'];
		setProperties(this, {
			'selectedField': '',
			'selectedSubField': '',
			'selectedCatField': '',
			'type': key,
			'fieldName': selectedType,
			'model.type': key,
			'model.fieldOptions.fieldType': null,
			'model.fieldOptions.sourceId': null,
			'model.fieldOptions.sourceName': null,
			'model.fieldOptions.catalogItemId': null,
			'model.fieldOptions.fieldId': null,
			'model.fieldOptions.fieldName': null,
			'model.filterable': true,
			'hasNestedFields': field.hasSubFields,
			'showIdentityCheckbox': this.canShowIdentityField(field)
		});

		if(key === 'PARAGRAPH'){
			setProperties(this, {
				'model.filterable': field.filterable,
			});
		}

		// Remove the 'selected' aatribute from the existing fields
		this.removeSelectedFieldAttr(get(this, 'types'));
	},

	selectSubField({key, subField, parentId}) {
		this.changeField(parentId, subField);
		set(this, 'markAsIdentity', false);
		set(this, 'model.fieldOptions.fieldType', subField.fieldType);
		set(this, `types.${parentId}.subFields.${key}.selected`, true);

		if(!Object.keys(get(this, `dropdownFields`)).length) {
			get(this,'setDropdownFields')();
		} else {
			let fieldsList = get(this, `dropdownFields.${subField['type']}`);

			if(subField['type'] === 'lookup'){
				fieldsList.forEach((obj) => {
					if(obj.groupName == "standard_objects" || obj.groupName === "custom_objects"){
						obj.groupName = get(this, 'intl').t('fs.business_objects.form.'+obj.groupName);
					}
				});
			}
			set(this, 'fieldsList', fieldsList);
		}
	},

	selectFieldType(key, fieldType) {
		this.changeField(key, fieldType);
		set(this, `types.${key}.selected`, true);
		if(key === "TEXT" && !this.hasTextFields)
			set(this, 'markAsIdentity', true);
		else
			set(this, 'markAsIdentity', false);
	},

	canShowIdentityField(field) {
		let showIdentityField = field.type?.toUpperCase() === 'TEXT' && (this.model.searchable || !this.model._id) && this.parentModel.formOptions.searchable_entity === 'true';

		if(this.currentAccount.hasTempFeature('ticket_custom_lookup')) {
			showIdentityField = showIdentityField &&
									(!this.parentModel.formOptions.fs_identity_fields ||
									this.parentModel.formOptions.fs_identity_fields === field.name)
		}
		return showIdentityField;
	},

	actions: {
		changeField: function(selected) {
			const properties = {
				'selectedField': selected,
				'selectedSubField': '',
				'selectedCatField': '',
				'model.fieldOptions.sourceId': selected.id,
				'model.fieldOptions.sourceName': selected.name
			};

			if (selected.source_id) {
				if (selected.source_id === -1) {
					properties['model.fieldOptions.sourceId'] = -1;
					properties['model.fieldOptions.sourceName'] = 'custom_object';
					properties['model.fieldOptions.lookupCOId'] = selected.id;
				}
			} else {
				properties['model.fieldOptions.lookupCOId'] = null;
			}

			// RelationShip type with look up option, lego id is passed here to avoid additional lego call on POST
			if (this.model.type === RELATIONSHIP_TYPE && this.model.fieldOptions.fieldType === LOOKUP_ID) {
				properties['model.related_entity_id'] = selected.lego_id;
			}

			setProperties(this, properties);
		},

		selectFieldTypeAction: function(key, fieldType, event) {
			this.selectFieldType(key, fieldType, event);
		},

		selectSubFieldType: function(key, subField, parentId, field) {
			this.selectSubField({key, subField, parentId, field})
		},

		changeCatalogItemField: function(selected) {
			setProperties(this, {
				'selectedCatField': selected,
				'model.fieldOptions.catalogItemId': selected.id
			})
		},

		changeSubField: function(selected) {
			let fieldType = selected.is_category_dep_dd ? CAT_DEPENDENT_KEY : DEPENDENT_KEY;
			setProperties(this, {
				'selectedSubField': selected,
				'model.fieldOptions.fieldId': selected.id,
				'model.fieldOptions.fieldName': selected.label,
			})
			// If selected field is a dependent field, we change the type to 'SECTION'
			if(selected.is_dependent_field) {
				setProperties(this, {
					'model.fieldOptions.fieldType': fieldType,
					'model.type': SECTION_TYPE
				});
			} else if (this.model.type == SECTION_TYPE) {
				setProperties(this, {
					'model.fieldOptions.fieldType': fieldType,
					'model.type': AUTO_COMPLETE_TYPE // If a already selected field is a dependent field and when non-dependent field is selected, we change the type to 'AUTO_COMPLETE'
				});
			}
			if ([AUTO_COMPLETE_TYPE, DROPDOWN_TYPE].includes(this.model.type)) {
				if (DROPDOWN_SUBFIELDS_NAMES.includes(selected.name) && this.currentAccount.hasTempFeature('co_lookup_field_type')) {
					setProperties(this, {
						'model.type': DROPDOWN_TYPE // If co_lookup_field_type is enabled and type is Autocomplete and if the field Ticket is selected and subfields are any of this types Urgency, Impact, Priority, we change the type to 'DROPDOWN'
					});
				} else {
					setProperties(this, {
						'model.type': AUTO_COMPLETE_TYPE // Resetting the value to Autocomplete
					});
				}
			}
		}
	}
});
