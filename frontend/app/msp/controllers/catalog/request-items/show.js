import CatalogRequestItemShowController from 'freshservice/controllers/catalog/request-items/show';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';

export default class MSPCatalogRequestItemShowController extends CatalogRequestItemShowController {
	queryParams = ['preview', 'workspace_id'];

	// Query param to pre-populate workspace when navigating from catalog list
	workspace_id = null;
	shouldRenderClientField = true;

	// selectedWorkspaceId: set by the form when user picks a client.
	@tracked selectedWorkspaceId = null;

	get workspaceIdForMarketplace() {
		return this.selectedWorkspaceId || this.workspace_id;
	}

	@action
	setSelectedWorkspaceId(value) {
		this.selectedWorkspaceId = value;
	}
}

