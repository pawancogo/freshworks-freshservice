import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { reads } from 'macro-decorators';
import { STATUS_UPDATE_VISIBILITY } from 'freshservice/constants/common/status-update/update';

export default class AppComponentsStatusPageUpdatesDetailsComponent extends Component {
	@service intl;
	@service store;
	@service currentAccount;
	@reads('args.model') model;
	@reads('args.index') index;

	@tracked isUpdateFormOpened = false;
	@tracked updateSource;

	get showActionBtn() {
		return (
			this.args.hasUpsertPermission &&
			(!this.args?.statusIncident?.isResolved ||
				!this.args?.statusMaintenance?.isCompleted)
		);
	}

	get isASMEnabled() {
		return this.currentAccount.hasTempFeature('itom_sp_asm');
	}

	get isPrivateUpdate() {
		return this.model.visibility === STATUS_UPDATE_VISIBILITY.PRIVATE;
	}

	get isSilentUpdate() {
		return !this.isPrivateUpdate && this.model.notify_channels?.length === 0;
	}

	get modeClass() {	
		return this.isPrivateUpdate ? 'private_mode' : this.isSilentUpdate ? 'silent_mode' : '';
	}

	@action
	onEdit() {
		this.updateSource = this.args.isMaintenanceUpdate
			? this.args.statusMaintenance
			: this.args.statusIncident;
		//This is added so that validations run properly for date-time
		if (this.args.isMaintenanceUpdate) {
			set(this.model, 'maintenance', this.args.statusMaintenance);
		} else {
			set(this.model, 'incident', this.args.statusIncident);
		}
		this.isUpdateFormOpened = true;
	}

	@action
	hideUpdateForm(shouldCloseIncidentDetails) {
		this.isUpdateFormOpened = false;
		if (shouldCloseIncidentDetails) {
			this.args.onClose();
		}
	}
}
