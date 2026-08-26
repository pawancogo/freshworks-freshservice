import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { alias, reads } from 'macro-decorators';
import { buildValidations } from 'ember-cp-validations';

import translatePaths from 'freshservice/utils/translate-path-value';
import { ADVANCED_FORM_SCHEMA } from 'freshservice/constants/admin/status-page/customization/advanced';
import { STATUS_PAGE_VALIDATIONS_HASH, STATUS_PAGES_ROUTES } from 'freshservice/constants/admin/status-page/common';
import { expandAccordionWithErrorFields } from 'freshservice/utils/common';
import { populateValidations } from 'freshservice/utils/modules/status-page/validations';
import { showErrorMessages, transitionToStatusPageRoute } from 'freshservice/utils/modules/status-page/common';

export default class AdminStatusAdvancedComponent extends Component {
	formSchema;

	fieldNameToHintComponentMap = {
		title: 'ui-components/form-fields/form-hint',
		keywords: 'ui-components/form-fields/form-hint',
		description: 'ui-components/form-fields/form-hint'
	}

	@service flashMessages;
	@service router;
	@service intl;

	@alias('args.model.settings') settings;
  @alias('args.model') statusPageModel;

	@tracked showCancelDialog = false;
	@tracked transitionRoute = null;
	@reads('router.currentRoute.name') currentRouteName;

	constructor() {
		super(...arguments);
		this.formSchema = translatePaths(ADVANCED_FORM_SCHEMA, this.intl);
		this.addValidations();
		this.router.on('routeWillChange', this, this.handlePageTransition);
	}

	get disableSaveButton() {
		return !this.statusPageModel.hasDirtyAttributes;
	}

	/**
	 * Handles the transition of the page
	 * @param {Object} transition
	 */
	handlePageTransition(transition) {
    if(this.transitionRoute) {
      return true;
    }
    else if(transition.from?.name != transition.to?.name
        && !this.disableSaveButton) {
      this.showCancelDialog = true;
      this.transitionRoute = transition.to.name;
      transition.abort();
    }
  }

	addValidations() {
    const VALIDATIONS_FIELD_MAP = {
      top_status_message: [STATUS_PAGE_VALIDATIONS_HASH.PRESENCE, STATUS_PAGE_VALIDATIONS_HASH.MAX_LENGTH],
			title: [STATUS_PAGE_VALIDATIONS_HASH.MAX_LENGTH],
			description: [STATUS_PAGE_VALIDATIONS_HASH.MAX_LENGTH],
			keywords: [STATUS_PAGE_VALIDATIONS_HASH.MAX_LENGTH],
    };

    const validationsJSON = populateValidations(this.formSchema.fields, VALIDATIONS_FIELD_MAP);
    this.statusPageModel.reopen(buildValidations(validationsJSON));
  }

  @action
  async updateStatusPage() {
		try {
			let { validations } = await this.statusPageModel.validate();
			if(validations.isInvalid) {
				expandAccordionWithErrorFields();
				return;
			}
			this.flashMessages.clearMessages();

			await this.statusPageModel.save({
				adapterOptions: {
					statusPageUpdate: true
				}
			});
			this.flashMessages.success(this.intl.t('fs.status_page.update_success'));
		} catch(err) {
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
	 * This action is triggered when user clicks on discard change button
	 */
  @action
  onDiscardChanges() {
    this.showCancelDialog = false;
		this.statusPageModel.rollbackAttributes();
		this.router.transitionTo(this.transitionRoute);
  }

	/**
	 * This action is triggered to route to status page home page
	 */
  @action
  onCancel() {
		transitionToStatusPageRoute(this.router, STATUS_PAGES_ROUTES.MANAGE_CONFIG);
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
