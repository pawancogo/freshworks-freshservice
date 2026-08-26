import Component from "@glimmer/component";
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { inject as service } from '@ember/service';

import { SECURITY_SETTINGS_SCHEMA, RESTRICT_CONFIRMATION_DETAILS } from 'freshservice/constants/admin/status-page/security-settings';
import { transitionToStatusPageRoute } from 'freshservice/utils/modules/status-page/common';
import { STATUS_PAGES_ROUTES } from 'freshservice/constants/admin/status-page/common';

/**
 * @description This component is used to render security settings form
 * @param model<Object> status-page
 * Ex:
 * <Admin::StatusPage::SecuritySettings::Form
 * 	@model={{this.statusPage}}
 * />
 */
export default class AdminStatusPageSecuritySettingsFormComponent extends Component {
	@service intl;
	@service flashMessages;
	@service router;

	@reads('args.model') statusPage;

	formSchema = SECURITY_SETTINGS_SCHEMA;

	@tracked showCancelDialog = false;
	@tracked showRestrictConfirmation = false;
	@tracked restrictConfirmationData;
	@tracked transitionRoute = null;
	@reads('router.currentRoute.name') currentRouteName;

	_originalRestrictValue;

	constructor() {
		super(...arguments);
		this._originalRestrictValue = this.statusPage?.settings?.get('restrict_to_internal_users') || false;
		this.router.on('routeWillChange', this, this.handlePageTransition);
	}

	get disableSaveButton() {
		return !this.statusPage.hasDirtyAttributes && !this.statusPage.settings?.hasDirtyAttributes;
	}

	/**
	 * Handles the transition of the page
	 * @param {Object} transition
	 */
	handlePageTransition(transition) {
		if (this.transitionRoute) {
			return true;
		} else if (transition.from?.name != transition.to?.name && !this.disableSaveButton) {
			this.showCancelDialog = true;
			this.transitionRoute = transition.to.name;
			transition.abort();
		}
	}

	/**
	 * Saves the status page if all the validations are valid.
	 * Shows confirmation if restrict_to_internal_users has changed from its original value.
	 */
	@action
	updateStatusPage() {
		const { validations } = this.statusPage.settings;
		if (validations.isInvalid) {
			return;
		}

		const currentRestrictValue = this.statusPage.settings.get('restrict_to_internal_users');
		if (currentRestrictValue !== this._originalRestrictValue) {
			this.restrictConfirmationData = currentRestrictValue
				? RESTRICT_CONFIRMATION_DETAILS.enable
				: RESTRICT_CONFIRMATION_DETAILS.disable;
			this.showRestrictConfirmation = true;
			return;
		}

		this._saveStatusPage();
	}

	@action
	async confirmRestrictAndSave() {
		this.showRestrictConfirmation = false;
		await this._saveStatusPage();
	}

	@action
	cancelRestrictConfirmation() {
		this.showRestrictConfirmation = false;
	}

	async _saveStatusPage() {
		try {
			this.flashMessages.clearMessages();
			await this.statusPage.save({
				adapterOptions: {
					statusPageUpdate: true,
					excludeComponents: true
				}
			});
			this._originalRestrictValue = this.statusPage.settings.get('restrict_to_internal_users');
			this.transitionRoute = STATUS_PAGES_ROUTES.MANAGE_CONFIG;
			this.router.transitionTo(this.transitionRoute);
			this.flashMessages.success(this.intl.t('fs.status_page.security_settings.update_success'));
		} catch (err) {
			let errorMessageKey = 'fs.errors.something_went_wrong';
			const validationError = err.errors?.[0]?.detail;
			if (validationError?.code === 'invalid_ip_range') {
				errorMessageKey = 'fs.status_page.errors.invalid_ip_range';
			}
			this.flashMessages.danger(this.intl.t(errorMessageKey));
		}
	}

	/**
	 * @description This action is triggered to cancel the transition to the index page
	 */
	@action
	cancelTransition() {
		this.transitionRoute = null;
	}

	/**
	 * @description This action is triggered to set the transition to open the confirmation pop-up
	 */
	@action
	onCancel() {
		transitionToStatusPageRoute(this.router, STATUS_PAGES_ROUTES.MANAGE_CONFIG);
	}

	/**
	 * @description This action is triggered when user clicks on discard change button
	 */
	@action
	onDiscardChanges() {
		this.showCancelDialog = false;
		this.statusPage.rollbackAttributes();
		this.router.transitionTo(this.transitionRoute);
	}

	/**
	 * @description This method is used to rollback any changes in the status page model
	 * and cancel the routeWillChange event
	 */
	willDestroy() {
		super.willDestroy(...arguments);
    this.router.off('routeWillChange', this, this.handlePageTransition);
	}
}
