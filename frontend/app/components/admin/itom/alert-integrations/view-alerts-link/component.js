import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { jsonStringify } from 'freshservice/utils/common';

export default class AdminItomAlertIntegrationsViewAlertsLinkComponent extends Component {

	@service currentAccount;

	/**
	 * Here we generating the url for alert list page with integration filter.
	 * @param {}
	 *
	 * Returns the url for alert list page with integration filter.
	 */
	get viewAlertUrl() {
		const integration = this.args.model;
		let integrationFilter = [{
			"condition": "integration_id",
			"operator": "is_in",
			"value": [{'id': +integration.id, 'value': integration.name}]
		}];
		if(this.currentAccount.isMultiWorkspaceMode){
			integrationFilter = [...integrationFilter, {
				"condition": "workspace_id",
				"operator": "is_in",
				"value": [integration.workspaceId]
			}];
		}
		return `/a/alerts/view/all_alerts?query_hash=${jsonStringify(integrationFilter)}`;
	}

	@action
	onClick(){
		this.args.onClick?.(...arguments);
	}
}
