import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action, get, set } from '@ember/object';
import { run } from '@ember/runloop';

import { EMAIL_REGEX_FIELDS } from 'freshservice/constants/ams/monitoring-tools/form';
import { FIELD_MAPPING_VALIDATIONS } from 'freshservice/constants/ams/integration';
import { REGEX_MATCH_GROUP_OPTIONS } from 'freshservice/constants/ams/monitoring-tools/form';

export default class AdminItomAlertIntegrationEditFormTags extends Component {

	formScope = { ...this.args.formScope, showErrorMessage: true };

	@service intl;
	@service store;
	@service currentAccount;

	get payloadMapList() {
		return get(this.args.model, this.args.propertyName);
	}

	get rowsCount() {
		return this.payloadMapList.length;
	}

	get tagsLimit() {
		return FIELD_MAPPING_VALIDATIONS.TAGS;
	}

	get isAddDisabled() {
		return this.payloadMapList.length === this.tagsLimit.MAX;
	}

	get isDeleteDisabled() {
		return this.payloadMapList.length === this.tagsLimit.MIN;
	}

	@action
	getFieldScheme(index) {
		const payloadMap = this.payloadMapList.objectAt(index);
		return {
			name: `payload-mapping-tags-${index}`,
			fields: [
				...EMAIL_REGEX_FIELDS('', this.intl, payloadMap)
			]
		};
	}

	@action
	onAddRow() {
		this.payloadMapList.createFragment();
		run.later(() => {
			const $ruleContainer = document.querySelector('.rule-tags-rows')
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
				const templateField = schema.fields[0].fields.find(field => field.name === 'template');

				payloadMap.hasDirtyAttributes && (payloadMap.template = '');
				set(templateField, 'getChoices', REGEX_MATCH_GROUP_OPTIONS(this.intl, payloadMap));
			}
		}
	}


}
