import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import translatePaths from 'freshservice/utils/translate-path-value';
import { CUSTOM_STATUS_FORM_SCHEMA } from 'freshservice/constants/admin/status-page/customization/custom-status';
import { tracked } from '@glimmer/tracking';
import { STATUS_PAGES_ROUTES } from 'freshservice/constants/admin/status-page/common';
import { showErrorMessages, transitionToStatusPageRoute } from 'freshservice/utils/modules/status-page/common';
import { expandAccordionWithErrorFields } from 'freshservice/utils/common';
export default class AdminStatusPageCustomizationCustomStatusComponent extends Component {
	@service intl;
	@service router;
	@service store;
	@service('status-page') statusPageService;
	@tracked statusPageModel;
	@service flashMessages;
	@tracked showCancelDialog = false;
	@tracked transitionRoute = null;
	@tracked showErrorMessage = false;
	@reads('router.currentRoute.name') currentRouteName;

	constructor() {
		super(...arguments);
		this.statusPageModel = this.args.model;
		this.statusPageService.setStatusGroupsAndLimits(this.statusPageModel);
		this.buildFormProperties();
		this.router.on('routeWillChange', this, this.handlePageTransition);
	}

	get disableSaveButton() {
		return !this.statusPageService.hasCustomStatusChanges;
	}


	@(task(function* () {
		try {
			// Field validation and showing error message.
			const { validations } = yield this.statusPageService.statusGroups?.validate();
			if (validations.isInvalid) {
				setTimeout(expandAccordionWithErrorFields, 0);
				return;
			}

			// Update the disruption Statuses.
			const updatedStatuses = [
				...(this.statusPageService.statusGroups?.incidentStatuses || []),
				...(this.statusPageService.statusGroups?.maintenanceStatuses || [])
			];

			yield this.statusPageModel.updateDisruptionStatuses(updatedStatuses);

			yield this.statusPageModel.hasMany('disruptionStatuses').reload();
			yield this.statusPageModel.hasMany('statusesLimits').reload();

			this.statusPageService.setStatusGroupsAndLimits(this.statusPageModel);
			
			this.flashMessages.success(this.intl.t('fs.status_page.update_success'));
		} catch (error) {
			console.error("Failed to update disruption statuses:", error);
			showErrorMessages.call(this, error);
		}
	}).drop())
	updateForm;

	//Handle tab transition events and show confirmation dialog if there are unsaved changes.
	handlePageTransition(transition) {
		if (this.transitionRoute) {
			return true;
		} else if (
			transition.from?.name != transition.to?.name &&
			!this.disableSaveButton
		) {
			this.showCancelDialog = true;
			this.transitionRoute = transition.to.name;
			transition.abort();
		}
	}

	buildFormProperties() {
		const FORM_SCHEMA_COPY = { ...CUSTOM_STATUS_FORM_SCHEMA };
		this.formSchema = translatePaths(FORM_SCHEMA_COPY, this.intl);
	}

	@action
	onCancel() {
		transitionToStatusPageRoute(this.router, STATUS_PAGES_ROUTES.MANAGE_CONFIG);
	}

	@action
	onDiscardChanges() {
		this.showCancelDialog = false;
		this.statusPageModel.disruptionStatuses.forEach((status) => {
			status.rollbackAttributes();
		});
		this.statusPageService.resetCustomStatuses();
		this.router.transitionTo(this.transitionRoute);
	}

	@action
	cancelTransition() {
		this.transitionRoute = null;
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.router.off('routeWillChange', this, this.handlePageTransition);
	}
}
