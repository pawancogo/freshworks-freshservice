import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { buildValidations } from 'ember-cp-validations';
import { alias, reads } from 'macro-decorators';
import { PAGE_BRANDING_SCHEMA, CUSTOMIZATION_PROPERTIES } from 'freshservice/constants/admin/status-page/customization/page-branding';
import { STATUS_PAGE_VALIDATIONS_HASH, STATUS_PAGES_ROUTES } from 'freshservice/constants/admin/status-page/common';
import { STATUS_PAGE_APP_VALIDATIONS } from 'freshservice/utils/modules/status-page/validations';
import { showErrorMessages, transitionToStatusPageRoute } from 'freshservice/utils/modules/status-page/common';

export default class AdminStatusPageBrandingComponent extends Component {
	formSchema = PAGE_BRANDING_SCHEMA;

	@alias('args.model') statusPageModel;
	@alias('args.model.settings.brand_identity') brandIdentity;

	@tracked showErrorMessage = false;
	@tracked showCancelDialog = false;
	@tracked transitionRoute = null;

	@service flashMessages;
	@service router;
	@service intl;
	@reads('router.currentRoute.name') currentRouteName;

	get fieldActions() {
		return {
			showErrorMessage: this.showErrorMessage,
		};
	}

	get disableSaveButton() {
		return !this.statusPageModel.hasDirtyAttributes;
	}

	constructor() {
		super(...arguments);
		this.addValidations();
		this.router.on('routeWillChange', this, this.handlePageTransition);
	}

	addValidations() {
		const VALIDATIONS_FIELD_MAP = CUSTOMIZATION_PROPERTIES.reduce((acc, key) => {
			return {
				...acc,
				[key]: STATUS_PAGE_APP_VALIDATIONS[STATUS_PAGE_VALIDATIONS_HASH.COLOR]()
			}
		}, {});
		this.brandIdentity.reopen(buildValidations(VALIDATIONS_FIELD_MAP));
	}

	@action
	async updateStatusPage() {
		try {
			this.showErrorMessage = true;
			const { validations } = this.brandIdentity;
			if (validations.isInvalid) {
				return;
			}
			this.flashMessages.clearMessages();

			await this.statusPageModel.save({
				adapterOptions: {
					statusPageUpdate: true,
					excludeComponents: true,
				},
			});
			this.flashMessages.success(this.intl.t('fs.status_page.update_success'));
		} catch (err) {
			showErrorMessages.call(this, err);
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
	 * Handles the transition of the page
	 * @param {Object} transition
	 */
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

	/**
	 * This action is triggered when user clicks on discard change button
	 */
	@action
	onDiscardChanges() {
		this.showCancelDialog = false;
		this.statusPageModel.rollbackAttributes();
		this.router.transitionTo(this.transitionRoute);
	}

	/**
	 * This method is used to rollback any changes in the status page model
	 * and cancel the routeWillChange event
	 */
	willDestroy() {
		super.willDestroy(...arguments);
		this.router.off('routeWillChange', this, this.handlePageTransition);
	}
}
