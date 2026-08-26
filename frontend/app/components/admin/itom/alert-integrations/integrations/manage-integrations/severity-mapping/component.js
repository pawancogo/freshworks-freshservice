import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { capitalize } from '@ember/string';
import { alias } from 'macro-decorators';
import { APP_NAME } from 'freshservice/constants/app-constants';
import { ALERT_SEVERITIES } from 'freshservice/constants/ams/common';
import { getAttrForLink } from 'freshservice/utils/common';

/**
 * @component: Integration Create/Edit - Severity Mapping
 * @description: Contains sections to map Integration severity values with each of the Freshservice severity fields
 */
export default class AlertIntegrationServerityMappingComponent extends Component {

	@service store;
	@service router;

	@alias('args.model.severityMappings.validations.attrs') errorMessages;
	@alias('args.model.severityMappings.hasErrors') hasErrors;

	appName = APP_NAME;
	severityFields = ALERT_SEVERITIES;
	ok = ALERT_SEVERITIES[3].toLocaleUpperCase();
	advancedSettingsLink = getAttrForLink(`${window.location.pathname}/advanced-settings`, 'adv-settings-link bold');

	get warning() {
		return capitalize(ALERT_SEVERITIES[2]);
	}
	
	constructor() {
		super(...arguments);
		if (!this.args.model.severityMappings) {
			this.args.model.severityMappings = this.store.createFragment('fragments/alert-integration/severity-mappings');
		}
	}

	@action
	onSeverityUpdate(severity, values){
		this.args.model.severityMappings[severity] = values;
	}
}
