import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { LIST_ITEMS_PER_PAGE, DISMISSED_SERVICE_TAB_NAME } from 'freshservice/constants/services/common'

export default class ModuleAmsServicesPotentialServicesListCardComponent extends Component {

	@service currentAccount;
	@service('services') servicesService;

	@tracked isOpenServiceModal = false;

	get isMonToolCurrentWs() {
		return this.currentAccount.isMultiWorkspaceMode 
						? this.currentAccount.currentWorkspaceId === this.args.service.integration.get('workspaceId')
						: true;
	}

	get workspaceId() {
		return this.currentAccount.isSingleWsMode ? this.currentAccount.currentWorkspaceId : this.args.service.workspaceId;
	}

	get canShowActions() {
		return this.servicesService.canScopeManageAsset(this.args.service);
	}

	@action
	onDismiss() {
		this.args.service.dismiss()
			.then(() => {
					this.args.loadAssetCandidates.perform(1, LIST_ITEMS_PER_PAGE);
			});
	}

	@action
	onApprove() {
		this.isOpenServiceModal = true;
	}

	@action
	closeServiceModal() {
		this.isOpenServiceModal = false;
		if(this.args.isDismissable) {
			this.args.loadAssetCandidates.perform(1, LIST_ITEMS_PER_PAGE);
		}
		else {
			this.args.loadAssetCandidates.perform(1, LIST_ITEMS_PER_PAGE, DISMISSED_SERVICE_TAB_NAME);
		}
	}
}
