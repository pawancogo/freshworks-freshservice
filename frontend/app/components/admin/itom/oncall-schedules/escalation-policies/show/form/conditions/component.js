import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

import {
	PROPERTY_VALUE_FIELD_TYPE_MAP,
	CONDITION_COUNT,
	CONDITION_MATCH_OPTIONS
} from 'freshservice/constants/admin/itom/escalation-policy-condition';

export default class AdminItomOnCallSchedulesEPConditionsComponent extends Component {

	formScope = { ...this.args.formScope, showErrorMessage: true };
	conditionTypeOptions = CONDITION_MATCH_OPTIONS(this.intl);

	@service intl;
	@service store;
	@service currentUser;
	@service('module-fields') moduleFieldsService;

	@tracked allowedFields;

	get isDeleteDisabled() {
		return this.conditionList.length === CONDITION_COUNT.min;
	}

	get hasNoManageAbility() {
		return !this.currentUser.hasAbility('manage_schedules');
	}

	get conditionList() {
		return this.args.model.conditions.filter(model => !model.isSubField);
	}

	get isAddDisabled() {
		return this.conditionList.length === CONDITION_COUNT.max;
	}

	constructor() {
		super(...arguments);
		this.loadAllowedFields();
	}

	loadAllowedFields() {
		const allowedFieldsTypeMap = PROPERTY_VALUE_FIELD_TYPE_MAP;
		const modules = Object.keys(allowedFieldsTypeMap)
		this.allowedFields = modules.reduce((acc, module) => {
			const fieldTypes = Object.keys(allowedFieldsTypeMap[module]);

			acc[module] = fieldTypes.reduce((acc, fieldType) => {
				const fields = this.moduleFieldsService.getModuleFieldByType(fieldType, module).filter(field => !field.lookupConfig);
				acc = [...acc, ...fields]
				return acc;
			}, [])
			return acc;
		}, {});
	}

	@action
	onAddRow() {
		const conditionFrag = this.args.model.conditions.createFragment();
		conditionFrag.initiallyOpened = true;
	}

	@action
	onDeleteRow(conditionFrag) {
		const removeRecordFn = (frag) => {
			this.args.model.conditions.removeObject(frag);
			if (frag.isNew) {
				frag.unloadRecord();
			}
		}
		removeRecordFn(conditionFrag);
		if(conditionFrag.isNestedField) {
			const fragmentsToBeRemoved = this.args.model.conditions.filter(condFrag => {
				if(condFrag?.isSubField) {
					const isNestedField = conditionFrag.moduleField.nestedFields.some(nestedField =>  nestedField.name === condFrag.property);
					return isNestedField;
				}
			});
			fragmentsToBeRemoved.forEach(removeRecordFn)
		}

	}

}
