import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { APP_NAME } from 'freshservice/constants/app-constants';
import { PAYLOAD_MAPPING_FIELDS_NEW, PAYLOAD_MAPPING_FIELDS_NEW_D42 } from 'freshservice/constants/ams/integration';
import { getAttrForLink } from 'freshservice/utils/common';

/**
 * @component: Integration Create/Edit - Payload Mapping
 * @description: Contains sections to map Integration payload values with each of the Freshservice payload fields
 */
export default class AlertIntegrationPayloadMappingComponent extends Component {
	appName = APP_NAME;
	advancedSettingsLinkClass = getAttrForLink(`${window.location.pathname}/advanced-settings`, 'adv-settings-link bold');
	alertPayloadLinkClass = getAttrForLink(`${window.location.pathname}/alert-payload`, 'payload-link bold');

	@service store;
	@service router;
	@service currentAccount;

	get alertFieldMappings() {
		return this.currentAccount.isD42Enabled 
			? PAYLOAD_MAPPING_FIELDS_NEW_D42
			: PAYLOAD_MAPPING_FIELDS_NEW;
	}

	get isDefaultIntegration(){
			let sourceName = this.args.source?.name.toLocaleLowerCase();
			return sourceName != 'email' && sourceName != 'webhook';
	}
	
	constructor() {
		super(...arguments);
		if (!this.args.model.payloadMappings) {
			this.args.model.payloadMappings = this.store.createFragment('fragments/alert-integration/payload-mappings');
		}
	}
}
