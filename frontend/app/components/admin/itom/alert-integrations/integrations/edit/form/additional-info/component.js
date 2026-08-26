
import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action, get, set } from '@ember/object';
import { run } from '@ember/runloop';

import { ADDITIONAL_INFO_ROW_FIELDS } from 'freshservice/constants/ams/monitoring-tools/form';
import { FIELD_MAPPING_VALIDATIONS } from 'freshservice/constants/ams/integration';

import { REGEX_MATCH_GROUP_OPTIONS } from 'freshservice/constants/ams/monitoring-tools/form';

export default class AdminItomAlertIntegrationEditFormAdditionalInfo extends Component {

	formScope = { ...this.args.formScope, showErrorMessage: true };

	@service intl;
	@service store;
	@service currentAccount;

	get additionalInfoLimits () {
		return FIELD_MAPPING_VALIDATIONS.ADDITIONAL_INFO
	}
	
	get additionalInfoMax() {
		return this.additionalInfoLimits.MAX;
		}

	get additionalInfoMin() {
		return this.additionalInfoLimits.MIN;
	}

	get payloadMapList() {
		return get(this.args.model, this.args.propertyName);
	}

	get rowsCount() {
		return this.payloadMapList.length;
	}

	get isAddDisabled() {
		return this.payloadMapList.length === this.additionalInfoMax;
	}

	get isDeleteDisabled() {
		return this.payloadMapList.length ===  this.additionalInfoMin;
	}

	@action
	getFieldScheme(index) {
		const payloadMap = this.payloadMapList.objectAt(index);
		return {
			name: `payload-mapping-additional-info-${index}`,
			fields: [
				...ADDITIONAL_INFO_ROW_FIELDS('', this.intl, payloadMap)
			]
		};
	}

	@action
	onAddRow() {
		this.payloadMapList.createFragment();
		run.later(() => {
			const $ruleContainer = document.querySelector('.rule-add-info-rows')
			$ruleContainer.scrollTo({ top: $ruleContainer.scrollHeight, behavior: 'smooth' });
		}, 50);
	}

	@action
	onDeleteRow(payloadMap, index) {
		this.payloadMapList.removeAt(index);
		if(payloadMap.isNew) {
			payloadMap.unloadRecord();
		}
	}

	@action
	onUpdateFields(schema, payloadMap, fieldName, value) {
		if(payloadMap[fieldName] !== value) {
			payloadMap[fieldName] = value;
			if(['source', 'regex'].includes(fieldName)) {
				const templateField = schema.fields[1].fields[0].fields.find(field => field.name === 'template');
	
				payloadMap.hasDirtyAttributes && (payloadMap.template = '');
				set(templateField, 'getChoices', REGEX_MATCH_GROUP_OPTIONS(this.intl, payloadMap));
			}
		}
	}

}
