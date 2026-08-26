import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { ARRAY_UTILS } from 'freshservice/utils/common';

export default class InstanceManagementInstancesDowngradePreferenceModalComponent extends Component {
	@service intl;
	@service fetch;
	@service flashMessages;

	@tracked saveDisabled = true;
	@tracked showSelectionError = false;
	@tracked selectedInstances = this.expiringInstances;

	get expiringInstances() {
		return [...this.args.expiringInstances];
	}

	validateSelection() {
		this.showSelectionError = (this.selectedInstances.length !== this.expiringInstances.length);

		const validSelection = !this.showSelectionError
			&& ARRAY_UTILS.symmetricDifference(this.selectedInstances, this.expiringInstances).length > 0;
		this.saveDisabled = !validSelection;
	}

	@action
	onSelectionChange(instance, event){
		let currentSelection = [...this.selectedInstances];
		if (event.target.checked) {
			currentSelection.push(instance);
		} else {
			currentSelection = currentSelection.filter(item => item.id !== instance.id);
		}
		this.selectedInstances = currentSelection;

		this.validateSelection();
	}

	@action
	onSave(){
		if (this.saveDisabled) return;

		const selectedIds = this.selectedInstances.map(item => item.id);
		const options = {
			method: 'PUT',
			body: { ids: selectedIds }
		};
		const saveURL = 'instance-management/cloned-instances/update-scheduled-instances';

		this.fetch.request(saveURL, options)
			.then(() => {
				this.flashMessages.success(this.intl.t("fs.instance_management.instances.downgrade_warning.preference_modal.success_message"));
				this.args.refreshInstances(0);
				this.args.closeModal();
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				this.args.closeModal();
			});
	}

	@action
	onClose(){
		this.args.closeModal();
	}
}
