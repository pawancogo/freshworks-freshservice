import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, get, set } from '@ember/object';
import { underscore } from '@ember/string';
import { run } from '@ember/runloop';

import { EMAIL_REGEX_FIELDS } from 'freshservice/constants/ams/monitoring-tools/form';
import { REGEX_MATCH_GROUP_OPTIONS } from 'freshservice/constants/ams/monitoring-tools/form';

export default class AdminItomAlertIntegrationEditFormAccordion extends Component {

	formScope = { ...this.args.formScope, showErrorMessage: true };

	arrayFields = ['payloadMappingsNew.additionalInfo', 'payloadMappingsNew.tags'];

	@tracked schema;

	@service intl;

	get payloadMapModel() {
		return get(this.args.model, this.args.propertyName);
	}

	get isArrayField() {
		return this.arrayFields.includes(this.args.propertyName);
	}

	get propertyNameUnderScore() {
		return underscore(this.args.propertyName);
	}

	get hasError() {
		const payloadMappingsName = this.args.schema.name;
		const hasError = this.args.model.payloadMappingsNew.validations.attrs[payloadMappingsName]?.isInvalid;
		if(payloadMappingsName === 'severity') {
			return hasError || this.args.model.validations.attrs.severityMappings.isInvalid;
		} 
		return hasError;
		
	}

	constructor() {
		super(...arguments);
		this.schema = this.getFieldSchema();
	}

	@action
	getFieldSchema() {
		return {
			name: `payload-mapping-${this.args.propertyName}`,
			fields: [
				...EMAIL_REGEX_FIELDS('', this.intl, this.payloadMapModel)
			]
		};
	}

	@action
	onUpdateFields(payloadMap, fieldName, value) {
		payloadMap[fieldName] = value;
		if(['source', 'regex'].includes(fieldName)) {
			const templateField = this.schema.fields[0].fields.find(field => field.name === 'template');
			run.next(() => {
				payloadMap.hasDirtyAttributes && (payloadMap.template = '');
				set(templateField, 'getChoices', REGEX_MATCH_GROUP_OPTIONS(this.intl, payloadMap));
			});
		}
	}

}
