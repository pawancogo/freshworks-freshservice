import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class AdminStatusPageServiceGroupServiceRowComponent extends Component {

	@service intl;
	@service currentAccount;

	@tracked stateModel = {};
	@tracked showEditServiceModal = false;
	@tracked showServiceNames = true;

	get isCrossWorkspaceServiceEnabled() {
		return this.currentAccount.hasTempFeature('itom_sp_xws_svccfg');
	}

	get serviceName() {
		// In ITAM mode, use the serviceName attribute (set by serializer from API response)
		if (this.args.model.serviceName) {
			return this.args.model.serviceName;
		}
		
		// Use the model's name attribute directly (Status Page display name)
		// This is always available and is the safest fallback
		if (this.args.model.name) {
			return this.args.model.name;
		}
		
		// In legacy mode with loadServices, try to load from the service relationship
		if (this.args.loadServices && this.args.areServicesLoaded) {
			return this.args.model.service.get('name') || '-';
		}
		
		// Loading state
		return '-';
	}
	get isSelected() {
		return this.args.parentStateModel.isSelected || !!this.args.selectedServices?.findBy('id', this.args.model.id);
	}

	get formScope() {
		return { showErrorMessage: this.args.showErrorMessage };
	}

	get workspace() {
		const workspaceId = this.args.model.settings?.workspace_id;
		if (this.args.workspacesMap && workspaceId) {
			return this.args.workspacesMap.get(workspaceId);
		}
		return null;
	}

	get shouldShowWorkspaceLogo() {
		return this.isCrossWorkspaceServiceEnabled && this.workspace && this.args.showWorkspaceLogo;
	}

	constructor() {
		super(...arguments);
		this.stateModel = { id: this.args.model.id, isSelected: this.isSelected, typeId: this.args.model.typeId };
		this.args.parentStateModel.components[this.args.index] = this.stateModel;
		if(this.args.hideServiceNames) {
			this.showServiceNames = false;
		}
	}

	@action
	didInsert() {
		this.args.updateParentState?.();
	}

	@action
	closeModal() {
		this.showEditServiceModal = false;
	}

	@action
	onSelect(e) {
		const isSelected = e.target.checked
		this.args.setIsSelected(this.stateModel, isSelected);
		this.args.updateParentState?.();
		this.args.onSelect(this.args.model, isSelected);
	}

	@action
	onUpdateStatus(value) {
		this.args.model.status = value.id;
		this.args.onServiceUpdateStatus?.();
	}

}
