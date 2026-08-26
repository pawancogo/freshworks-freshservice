import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { PAGERDUTY, WIDGET_ID_BY_NAME } from 'freshservice/constants/widgets-sidebar/common';
import { scrollToAccordionContainer } from 'freshservice/utils/common';

export default class PagerDuty extends Component {
	scrollToContainer = scrollToAccordionContainer;
	@service('native-integration') integrationProxy;

	@tracked pagerDutyConfig; // config object

	constructor() {
		super(...arguments);
		this.fetchPagerDutyConfig(this.ticketModuleId, this.args.modelId);
	}

	get pagerdutyWidgetId() {
		return WIDGET_ID_BY_NAME[PAGERDUTY];
	}

	get ticketModuleId() {
        // 1 refer to tickets
        return 1; // TODO: refactor dynamically 
    }

	get pagerDutyIncidentUrl() {
		return `https://${this.pagerDutyConfig.account}.pagerduty.com/incidents/${this.pagerDutyConfig.incidentId}`;
	}

	async fetchPagerDutyConfig(moduleId, ticketId) {
		try {
			const resp = await this.integrationProxy.getIntegratedResourcesData('pagerduty', moduleId, ticketId);
			const { "app_info": appInfo}  = resp?.widget_data;

			if (appInfo?.integrated_resources?.length > 0) {
				this.pagerDutyConfig = {
					incidentId: appInfo?.integrated_resources[0]?.remote_integratable_id,
					account: appInfo?.configs?.account
				}
			}
		} catch(e) {
			this.pagerDutyConfig = null;
		}

	}
}