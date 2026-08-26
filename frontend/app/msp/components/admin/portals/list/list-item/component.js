import AdminPortalsListItem from 'freshservice/components/admin/portals/list/list-item/component';
import { reads } from 'macro-decorators';
import { MSP_CLIENT_ID } from 'freshservice/constants/clients/common';

export default class MspAdminPortalsListItem extends AdminPortalsListItem {
    defaultLogo = 'freshservice-msp';
    @reads('portal.workspaces.0.id') workspaceId;

    get canDelete() {
		return !this.portal.mainPortal && !(this.portal.workspacesCount === 1 &&  this.workspaceId === MSP_CLIENT_ID);
	}
}