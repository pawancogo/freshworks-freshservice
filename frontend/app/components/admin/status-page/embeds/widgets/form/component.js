import { tracked } from '@glimmer/tracking';
import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { buildValidations } from 'ember-cp-validations';
import { alias, reads } from 'macro-decorators';

import translatePaths from 'freshservice/utils/translate-path-value';
import { STATUS_PAGE_APP_VALIDATIONS } from 'freshservice/utils/modules/status-page/validations';
import {
	WIDGET_FORM_SCHEMA,
	WIDGET_FORM_VALIDATIONS,
	WIDGET_DEFAULT_POSITION,
	WIDGET_DEFAULT_FIELDS,
} from 'freshservice/constants/admin/status-page/embeds/widgets';
import { STATUS_PAGES_ROUTES } from 'freshservice/constants/admin/status-page/common';
import { transitionToStatusPageRoute } from 'freshservice/utils/modules/status-page/common';

export default class AdminStatusPageEmbedsWidgetFormComponent extends Component {
	isNewForm;
	savedWidget;

	@service flashMessages;
	@service intl;
	@service router;
	@service store;

	@alias('args.model') widgetModel;
	@alias('args.statusPageModel') statusPageModel;

	@tracked showCancelDialog = false;
	@tracked showUpdateConfirmationModal = false;
	@reads('router.currentRoute.name') currentRouteName;

	constructor() {
		super(...arguments);
		this.isNewForm = this.widgetModel.isNew;

		this.setSavedWidget();
		this.formSchema = translatePaths(WIDGET_FORM_SCHEMA, this.intl);
		this.addValidations();
		this.router.on('routeWillChange', this, this.handlePageTransition);
	}

	/**
	 * disable save button if there are no dirty attributes
	 */
	get isSaveButtonDisabled() {
		if (this.widgetModel.isNew) {
			return !(
				Object.entries(WIDGET_DEFAULT_FIELDS).some(
					// attribute is dirty if its value is not defaultValue
					([attr, defaultValue]) => this.widgetModel.get(attr) !== defaultValue
				) || this.widgetModel.name
			);
		}
		return !this.widgetModel.hasDirtyAttributes;
	}

	get statusPageRoutes() {
		return STATUS_PAGES_ROUTES;
	}

	/**
	 * This method sets the attrs of saved model(badge)
	 */
	setSavedWidget() {
		this.savedWidget = {
			style: this.widgetModel.style,
			position: this.widgetModel.get('settings.position'),
		};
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
			transition.to?.name !== this.statusPageRoutes.WIDGETS_EDIT
		) {
			if(this.isSaveButtonDisabled) {
				this.widgetModel.isNew && this.widgetModel.deleteRecord();
			} else {
				this.showCancelDialog = true;
				this.transitionRoute = transition.to.name;
				transition.abort();
			}
		}
	}

	addValidations() {
		const validationsObject = WIDGET_FORM_VALIDATIONS.reduce(
			(validationMap, { propertyName, validations }) => {
				const validators = validations.map(({ type, options = [] }) =>
					STATUS_PAGE_APP_VALIDATIONS[type](...options)
				);
				validationMap[propertyName] = validators;
				return validationMap;
			},
			{}
		);
		this.widgetModel.reopen(buildValidations(validationsObject));
	}

	/**
	 * This action is used to make api call to create or update the badge model
	 * and handle response
	 */
	@action
	async createOrUpdateWidget() {
		try {
			await this.widgetModel.save({
				adapterOptions: {
					statusPageId: this.statusPageModel.id,
				}
			});
			const successMessagePath = this.isNewForm
			? 'fs.status_page.status_embeds.widget.create_success_message'
			: 'fs.status_page.status_embeds.widget.edit_success_message';

			this.flashMessages.success(
				this.intl.t(successMessagePath, { name: this.widgetModel.name })
			);
			if (this.isNewForm) {
				this.router.transitionTo(
					this.statusPageRoutes.WIDGETS_EDIT,
					this.widgetModel.id
				);
			} else {
				this.setSavedWidget();
			}
		} catch (res) {
			let errorMessage = 'fs.errors.something_went_wrong';
			const validationError = res.errors?.[0]?.detail;
			if (validationError?.field && validationError?.code) {
				errorMessage = `fs.status_page.status_embeds.widget.errors.${validationError.field}.${validationError.code}`;
			}
			this.flashMessages.danger(this.intl.t(errorMessage));
		} finally {
			// close update confirmation modal if opened
			this.showUpdateConfirmationModal = false;
		}
	}

	/**
	 * This action is used to update the form values
	 * when style is changed -> update the widget position value based on the selected style
	 * set position to previously saved value if the selected style is equal to saved style else default value
	 */
	@action
	updateForm(model, property, value) {
		if (property === 'style') {
			const position =
				value === this.savedWidget.style
					? this.savedWidget.position
					: WIDGET_DEFAULT_POSITION[value];
			this.widgetModel.set('settings.position', position);
		}
		set(model, property, value);
	}

	/**
	 * This action is used to
	 * 1. creates the widget in new form
	 * 2. show update confirmation modal in update form
	 */
	@action
	async saveWidget() {
		const { validations } = this.widgetModel;
		if (validations.isInvalid) return;
		if(this.widgetModel.isNew) {
			await this.createOrUpdateWidget();
		} else {
			this.showUpdateConfirmationModal = true;
		}
	}

	/**
	 * This action is triggered when user clicks on discard change button
	 */
	@action
	onDiscardChanges() {
		this.showCancelDialog = false;
		if (this.widgetModel.isNew) {
			this.widgetModel.deleteRecord();
		} else {
			//rollback
			this.widgetModel.rollbackAttributes();
		}
		this.router.transitionTo(this.transitionRoute);
	}

	/**
	 * This action is triggered to cancel the transition to the index page
	 */
	@action
	cancelTransition() {
		this.transitionRoute = null;
	}

	/**
	 * This action is triggered when cancel button of the form is triggered
	 * and opens the confirmation pop-up
	 */
	@action
	cancelFormChanges() {
		transitionToStatusPageRoute(this.router, this.statusPageRoutes.WIDGETS);
	}

	/**
	 * This method is used to rollback any changes in the badge model
	 * and cancel the routeWillChange event
	 */
	willDestroy() {
		super.willDestroy(...arguments);
		this.router.off('routeWillChange', this, this.handlePageTransition);
	}
}
