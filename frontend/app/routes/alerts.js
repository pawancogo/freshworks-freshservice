import { inject as service } from '@ember/service';
import ModuleIndexRoute from 'freshservice/Class/routes/module-index';
import { MODULE_CONFIG } from 'freshservice/constants/alerts/module-config';

export default class AlertsIndexRoute extends ModuleIndexRoute {

	@service currentAccount;
	@service('alerts') alertService;
	@service store;

	constructor() {
		const options = {
			module: 'alert',
			moduleConfig: MODULE_CONFIG,
			abilities: {
				view: 'view_alerts'
			},
			features: {
				moduleFeature: 'alert_management'
			}
		};

		super(options, ...arguments);
		const isWorkspaceHeaderPresent = this.alertService.tableHeaders?.find(header => header.key === 'workspace_id');
		/* This code will check if any workspace mode is changed or not. If yes, will clear the existing table headers in local storage and will fetch freshly from API
			For E.g..,
			If user is in single workspace and user added one more workspace. then we should add workspace column to the table header and vice versa.
		*/
		if((this.currentAccount.isMultiWorkspaceMode && !isWorkspaceHeaderPresent) || (this.currentAccount.isSingleWsMode && isWorkspaceHeaderPresent)){
			this.alertService.clearTableHeaders();
		}
	}
}
