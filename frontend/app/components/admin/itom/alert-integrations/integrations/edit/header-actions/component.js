import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { task } from 'ember-concurrency';

import { getFilterObject } from 'freshservice/utils/common';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';
export default class AdminItomAlertIntegrationEditHeaderActions extends Component {

	alertsRoutes = EMBER_ROUTES.alerts;

	@service flashMessages;
	@service intl;
	@service currentUser;
	@service currentAccount;
	@service router;

	@tracked deleteModalActive = false;
	@tracked editModalActive = false;
	@tracked clonedModel;

	get filterParams() {
		return getFilterObject('integration_id', 'is_in', [{ 'id': +this.args.model.id, 'value': this.args.model.name }]);
	}

	get hasViewAlertPrivilege() {
		return this.currentUser.hasAbility('view_alerts', this.currentAccount.currentWorkspaceId);
	}

	get showViewAlertsButton() {
		return this.hasViewAlertPrivilege && this.args.model.alerts;
	}

	@(task(function* () {
		this.clonedModel = yield this.args.model.copy();
	}).drop()) doCloneModel;

	onDeleteSuccess() {
		this.deleteModalActive = false;
		this.flashMessages.success(this.intl.t('fs.ams.admin.integration.delete_success'));
		this.args.onIntegrationDelete?.();
	}

	@action
	openEditDetailsModal() {
		this.doCloneModel.perform();
		this.toggleEditIntegrationModal();
	}

	@action
	toggleEditIntegrationModal() {
		this.editModalActive = !this.editModalActive;
	}

	@action
	toggleAdvanceSettingsModal() {
		set(this.args.advanceSettingsState, 'isAdvancedSettingsOpen', !this.args.advanceSettingsState.isAdvancedSettingsOpen);
	}

	@action
	saveIntegrationDetails(model) {
		if (model.validations && model.validations.isValid) {
			this.args.model.name = this.clonedModel.name;
			this.args.model.description = this.clonedModel.description;
			this.toggleEditIntegrationModal();
		}
	}

	@action
	deleteIntegration() {
		this.args.model.destroyRecord()
			.then(() => {
				this.onDeleteSuccess();
			})
			.catch((e) => {
				if (e.errors?.[0].accepted) {
					this.onDeleteSuccess();
					return;
				}
				this.flashMessages.danger(this.intl.t('fs.ams.admin.integration.delete_failure'));
			});
	}
}
