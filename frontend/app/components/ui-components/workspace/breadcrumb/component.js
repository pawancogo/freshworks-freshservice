import Component from '@glimmer/component';
import { tracked } from "@glimmer/tracking";
import { inject as service } from '@ember/service';

import ENV from 'freshservice/config/environment';
import { ADMIN_ROUTE } from 'freshservice/constants/rails-route';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class WorkspaceBreadcrumbComponent extends Component {
	@service currentAccount;
	@service store;

	adminRoute = ADMIN_ROUTE;
	isGlobalSettings = !this.currentAccount.isSingleWsMode && this.currentAccount.currentWorkspaceId === GLOBAL_WORKSPACE_DISPLAY_ID;
    isSingleWsMode = this.currentAccount.isSingleWsMode;
	
	@tracked workspace;
	@tracked wsSettingsRoute;
	@tracked isDraftWS;

	get isMSPEnabled() {
		return this.currentAccount.hasFeature('msp_plugin');
	}

	constructor() {
		super(...arguments);
		if(this.isGlobalSettings) {
			this.wsSettingsRoute = `${ENV.workspacePath}${GLOBAL_WORKSPACE_DISPLAY_ID}${this.adminRoute}`;
		} else {
			this.workspace = this.currentAccount.isSingleWsMode ? this.store.peekAll('workspace').findBy('primary', true) : this.store.peekRecord('workspace', this.currentAccount.currentWorkspaceId);
			this.wsSettingsRoute = `${ENV.workspacePath}${this.workspace.id}${this.adminRoute}`;
			this.isDraftWS = this.workspace.state === 'draft';
		}
	}
}
