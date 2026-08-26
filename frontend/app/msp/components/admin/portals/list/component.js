import AdminPortalsList from 'freshservice/components/admin/portals/list/component';
import { inject as service } from '@ember/service';
import { MSP_SIDE_BAR } from 'freshservice/constants/admin/portal';

export default class MspAdminPortalsList extends AdminPortalsList {
	sidebarContent = MSP_SIDE_BAR;

	@service currentAccount;

	get canShowWorkspacesList() {
		return this.currentAccount.msp;
	}

	get canShowCreate() {
		return true;
	}
}