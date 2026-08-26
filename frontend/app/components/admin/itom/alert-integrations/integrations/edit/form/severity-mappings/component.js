import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, get } from '@ember/object';

import { SEVERITY_LEVEL_MAPPING_FIELD } from 'freshservice/constants/ams/monitoring-tools/form';

export default class AdminItomAlertIntegrationEditFormSeverityMappings extends Component {

	formScope = { ...this.args.formScope, showErrorMessage: true };

	@tracked schema;

	@service intl;
	@service store;

	get severityMappings() {
		return get(this.args.model, this.args.propertyName);
	}

	constructor() {
		super(...arguments);
		this.schema = this.getFieldSchema();
	}

	getFieldSchema() {
		return {
			name: `severity-mapping-${this.args.propertyName}`,
			fields: [
				...SEVERITY_LEVEL_MAPPING_FIELD(this.intl)
			]
		};
	}


	@action
	onUpdateFields(payloadMap, fieldName, value) {
		payloadMap[fieldName] = value;
	}


}
