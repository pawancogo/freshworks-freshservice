import Field from 'ember-dynamic-form/models/field';
import { computed } from '@ember/object';
import DS from 'ember-data';
import { isPresent, isBlank } from '@ember/utils';
import { FIELD_TYPE_MAP, DROPDOWN_INPUTS, LOOKUP_MAP } from 'freshservice/constants/common/custom-field-map';
import { ALL_D42_INVENTORY_DATA_SOURCES } from 'freshservice/constants/d42-constants';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

const { attr, hasMany, belongsTo } = DS;

const LOCATION_LOOKUP_SOURCE = '1', ASSET_LOOKUP_SOURCE = '4';

export default class CustomField extends Field {
	@attr('string') fieldType;
	@attr('number') type;
	@attr('number') formId;

	@attr('string') formservFieldName; 		// Used for Lookup field search params

	get inputType() {
		if (this.fieldOptions?.formula === 'true') {
			return 'formula-field';
		}

		let fieldType = LOOKUP_MAP[this.type] || FIELD_TYPE_MAP[this.type];
		let fieldDomType = this.fieldMap[fieldType];
		let isDependent = this.fieldOptions.dependent || this.fieldOptions.isSection || (this.parent && FIELD_TYPE_MAP[this.type] == 'dropdown');

		if(fieldType === 'date' && !this.fieldOptions.date_only) {
			return 'date-time-split-field'
		}

		if (isBlank(fieldDomType)) {
			return null;
		}

		if(this.isLocationField) {
			isDependent = isDependent || this.parent;
		}
		return (isPresent(isDependent) && isDependent) ? fieldDomType['dependent'] : fieldDomType['single'];
	}

	get optionValuePath() {
		if(LOOKUP_MAP[this.type]) 
			return null;
		if(this.isD42LookupField)
			return 'id';

		return 'value';
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get optionLabelPath() {
		if(this.isLocationField) {
			return 'name'
		} else if(this.isLookupField) {
			if(this.isD42LookupField) {
				return 'text';
			}
			return 'value';
		} else {
			return 'label';
		}
	}

	@computed('inputType')
	get renderInPlace() {
		return DROPDOWN_INPUTS.includes(this.inputType);
	}

	@belongsTo('custom-field', {
		async: false,
		inverse: 'fields'
	}) parent;

	@hasMany('custom-field', {
		async: false,
		inverse: 'parent'
	}) fields;

	get isLocationField() {
		return this.fieldOptions?.data_source === LOCATION_LOOKUP_SOURCE;
	}

	get isAssetLookup() {
		return this.fieldOptions?.data_source === ASSET_LOOKUP_SOURCE;
	}

	get isLookupField() {
		return this.fieldOptions?.data_source;
	}

	get isD42LookupField() {
		return ALL_D42_INVENTORY_DATA_SOURCES.includes(this.fieldOptions?.data_source);
	}

	get isNestedParent() {
		if(this.fields) {
			let choices = this.choices?.toArray();
			return choices?.some((ch) => ch.dependentIds?.choice?.length);
		}
		return false;
	}

	// Top level (L1) in a dependent field OR in a dependent field inside a dynamic/section field
	get isNestedTopLevelParent() {
		return this.isNestedParent && !this.parent?.isNestedParent;
	}

	get isNestedChild() {
		let arrChoices = this.parent?.choices?.toArray();
		return arrChoices?.some((ch) => ch.dependentIds?.choice?.length);
	}

	get dependentValues() {
		if(!this.parent) return null;

		let parentChoices = this.parent.getChoices.toArray();
		
		// Finds if the choices are created from BR Setoptions or from Formserv Directly
		let dependentIdKey = this.parent.getChoices instanceof this.choices.constructor ? 'dependentIds' : 'dependent_ids';

		if(this.isNestedChild) {
			return parentChoices.filter(ch => ch[dependentIdKey].choice.length)
				.map(ch => ch.value);
		} else {
			return parentChoices.filter(ch => ch[dependentIdKey].field?.includes(this.id))
				.map(ch => ch.value);
		}
	}
}
