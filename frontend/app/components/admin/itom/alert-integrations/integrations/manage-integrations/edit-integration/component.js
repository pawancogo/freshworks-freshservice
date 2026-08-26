import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { A } from '@ember/array'
import { INTEGRATIONS_PER_PAGE, ALERT_INTEGRATION_DETAILS_DYNAMIC_FORM } from 'freshservice/constants/ams/integration';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';
import translatePaths from 'freshservice/utils/translate-path-value';

export default class AlertIntegrationEditIntegrationComponent extends Component {

	pagePerRecord = INTEGRATIONS_PER_PAGE;
	alertsRoutes = EMBER_ROUTES.alerts;
	formData = A([]);

	@service intl;
	@service flashMessages;
	@service currentAccount;
	@service currentUser;
	@service router;

	@tracked deleteModalActive = false;
	@tracked advanceSettingsModalOpen = false;
	@tracked showDescriptionInput = false;

	get hasViewAlertPrivilege() {
		return this.currentUser.hasAbility('view_alerts', this.currentAccount.currentWorkspaceId);
	}

	get showViewAlertsLink() {
		return this.hasViewAlertPrivilege
	}

	get showNewAdvanceSettingsView() {
		//As of now we are enabling new Advance settings flow for email
		return this.args.model.email;
	}

	constructor() {
		super(...arguments);
		this.formData = ALERT_INTEGRATION_DETAILS_DYNAMIC_FORM;
		translatePaths(this.formData, this.intl);
		this.showDescriptionInput = Boolean(this.args.model.description?.length);
	}

	onDeleteSuccess() {
		this.deleteModalActive = false;
		this.flashMessages.success(this.intl.t('fs.ams.admin.integration.delete_success'));
		this.args.navigateOnDelete();
	}

	@action
	onUpdate(model, property, value) {
		set(model, property, value);
	}

	@action
	deleteIntegration() {
		this.args.model.destroyRecord()
			.then(() => {
				this.onDeleteSuccess();
			})
			.catch((e) => {
				if (e.errors?.[0].accepted) {
					//TODO: Need to fix this in future as this API call is handling in catch block
					this.onDeleteSuccess();
					return;
				}
				this.flashMessages.danger(this.intl.t('fs.ams.admin.integration.delete_failure'));
			});
	}

	@action
	onAdvanceSettingsClick() {
		this.args.navigateToAdvancedSettings(this.args.model.id)
	}

	@action
	toggleAdvanceSettingsModal() {
		this.advanceSettingsModalOpen = !this.advanceSettingsModalOpen;
	}
}
