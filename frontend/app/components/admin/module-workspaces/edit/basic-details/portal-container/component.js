import Component from '@glimmer/component';
import { inject as service } from "@ember/service";

const PORTAL_SHOW_COUNT = 3;

export default class AdminModuleWorkspacesPortalContainerComponent extends Component {
    @service currentAccount;
    workspacePortals = this.args.workspacePortals;

	get portalsToShowUpfront() {
		return this.workspacePortals.slice(0, PORTAL_SHOW_COUNT);
	}

	get canShowPortalMoreCount() {
		return this.workspacePortals.length > PORTAL_SHOW_COUNT;
	}

	get morePortalList() {
		return this.workspacePortals.slice(PORTAL_SHOW_COUNT, this.workspacePortals.length);
	}

	get morePortalsLogoList() {
		return this.morePortalList.slice(0, 2);
	}
}
