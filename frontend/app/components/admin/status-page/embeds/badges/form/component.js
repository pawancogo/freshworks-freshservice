import { tracked } from '@glimmer/tracking';
import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { buildValidations } from 'ember-cp-validations';
import { camelize } from '@ember/string';
import { alias, reads } from 'macro-decorators';

import translatePaths from 'freshservice/utils/translate-path-value';
import StatusAttachmentUtil from 'freshservice/utils/modules/status-page/status-attachment';
import { STATUS_PAGE_APP_VALIDATIONS } from 'freshservice/utils/modules/status-page/validations';
import {
	BADGE_FORM_SCHEMA,
	BADGE_STYLES,
	TILE_STYLES,
	BADGE_FORM_VALIDATIONS,
	BADGE_STYLE_FIELDS_MAP,
	BADGE_SETTINGS_DEFAULT_VALUES,
	BADGE_DEFAULT_COLORS
} from 'freshservice/constants/admin/status-page/embeds/badge';
import { STATUS_PAGES_ROUTES } from 'freshservice/constants/admin/status-page/common';
import { transitionToStatusPageRoute } from 'freshservice/utils/modules/status-page/common';

/**
 * This component is used to render the new/edit form of badge embed
 */
export default class AdminStatusPageEmbedsBadgeFormComponent extends Component {
	@service flashMessages;
	@service intl;
	@service router;
	@service store;

	savedBadge;
	isNewForm;

	@alias('args.model') badgeModel;
	@alias('args.statusPageModel') statusPageModel;
	@alias('args.statusPageModel.logo.canonicalUrl') statusPageLogoUrl;

	@tracked formSchema;
	@tracked transitionRoute;
	@tracked showErrors = false;
	@tracked isLogoAttributeDirty = false;
	@tracked showCancelDialog = false;
	@tracked showUpdateConfirmationModal = false;
	@reads('router.currentRoute.name') currentRouteName;

	get statusPageRoutes() {
		return STATUS_PAGES_ROUTES;
	}

	constructor() {
		super(...arguments);
		this.isNewForm = this.badgeModel.isNew;

		this.setSavedBadge();
		this.setFormSchema();
		this.addValidations();
		this.router.on('routeWillChange', this, this.handlePageTransition);
	}

	/**
	 * disable save button if there are no dirty attributes or when attachments api call for badge logo is running
	 */
	get isSaveButtonDisabled() {
		return (
			!(this.isLogoAttributeDirty || this.hasDirtyAttributes) ||
			this.badgeModel.get('logo.isLoading')
		);
	}

	/**
	 * This getter checks if badgeModel has any dirty attributes
	 */
	get hasDirtyAttributes() {
		if(this.badgeModel.isNew) {
			// checks if badgeModel has default field values
			return this.badgeModel.style !== BADGE_STYLES.COMPACT
				|| this.badgeModel.get('settings.text_color') !== BADGE_DEFAULT_COLORS.TEXT_COLOR
				|| this.badgeModel.name;
		}
		return this.badgeModel.hasDirtyAttributes;
	}

	/**
	 * This method sets the attrs of saved model(badge)
	 */
	setSavedBadge() {
		this.savedBadge = {
			style: this.badgeModel.isNew ? 0 : this.badgeModel.style,
			logoId: this.badgeModel.get('logo.id')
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
			transition.to?.name !== this.statusPageRoutes.BADGES_EDIT
		) {
			if(this.isSaveButtonDisabled) {
				this.badgeModel.isNew && this.badgeModel.deleteRecord();
			} else {
				this.showCancelDialog = true;
				this.transitionRoute = transition.to.name;
				transition.abort();
			}
		}
	}

	addValidations() {
		const validationsObject = BADGE_FORM_VALIDATIONS.reduce(
			(validationMap, { propertyName, validations }) => {
				const validators = validations.map(({ type, options = [] }) =>
					STATUS_PAGE_APP_VALIDATIONS[type](...options)
				);
				validationMap[propertyName] = validators;
				return validationMap;
			},
			{}
		);
		this.badgeModel.reopen(buildValidations(validationsObject));
	}

	setFormSchema() {
		this.formSchema = translatePaths(BADGE_FORM_SCHEMA, this.intl);

		const styleOptionsSchema = this.formSchema.fields.find(
			(field) => field.name === 'style-options'
		);

		// set fieldOptions for uploadLogo field
		const uploadLogoFieldConfig =
			styleOptionsSchema.fieldOptions.config.uploadLogo;
		set(uploadLogoFieldConfig, 'fieldOptions', {
			...uploadLogoFieldConfig.fieldOptions,
			description: this.intl.t('fs.common.upload_recommended_size', {
				size: 60,
			}),
			onFileUpload: this.onBadgeLogoUpload.bind(this),
			onRemove: this.onBadgeLogoRemove.bind(this),
		});

		//set update action for tile-style radio-group field
		const tileStyleFieldConfig =
			styleOptionsSchema.fieldOptions.config.tileStyle;
		set(
			tileStyleFieldConfig,
			'updateTileStyle',
			this.updateTileStyle.bind(this)
		);
	}

	rollbackBadgeLogo() {
		const attachments = {
			logo: {
				id: this.savedBadge.logoId,
				currentId: this.badgeModel.get('logo.id')
			}
		};
		StatusAttachmentUtil.rollbackAttachments.call(this, this.badgeModel, attachments);
		this.isLogoAttributeDirty = false;
	}

	/**
	 * This method rollbacks attributes of the badge model
	 */
	rollbackBadgeAttributes() {
		this.badgeModel.settings.rollbackAttributes();
		if(this.badgeModel.style === BADGE_STYLES.TILE) {
			this.rollbackBadgeLogo();
		}
	}

	/**
	 *
	 * @param {Ember validations} validations
	 * @param {Ember Model} model
	 * @returns boolean
	 * This method is used to check if form is valid based on the selected style
	 */
	areSettingsInvalid(validations, model) {
		const badgeStyleFields = BADGE_STYLE_FIELDS_MAP[model.style];
		return validations.errors.some((err) =>
			badgeStyleFields.some((fieldName) => fieldName === err.attribute)
		);
	}

	onBadgeLogoRemove() {
		if (!this.isLogoAttributeDirty) this.isLogoAttributeDirty = true;
		this.badgeModel.set('logo', null);
	}

	async onBadgeLogoUpload(options) {
		if (!this.isLogoAttributeDirty) this.isLogoAttributeDirty = true;
		const camelizedOptions = Object.keys(options).reduce((acc, key) => {
			acc[camelize(key)] = options[key];
			return acc;
		}, {});

		this.badgeModel.set(
			'logo',
			this.store.createRecord('status-attachment', camelizedOptions)
		);
		return new Promise((resolve, reject) => {
			if (this.badgeModel.get('validations.attrs.logo.isInvalid')) {
				this.showErrors = true;
				reject();
			} else {
				const logo = this.badgeModel.logo;
				logo.set('isLoading', true);
				logo.content.save({
						adapterOptions: {
							statusPageId: this.statusPageModel.get('id'),
						},
					})
					.then(() => {
						logo.set('networkError', false);
						resolve();
					})
					.catch(async () => {
						logo.set('networkError', true);
						this.showErrors = true;
						reject();
					})
					.finally(() => {
						logo.set('isLoading', false);
					});
			}
		});
	}

	/**
	 * This action updates tile style of badge form
	 * field: badge -> settings -> tile_format
	 */
	@action
	updateTileStyle(model, propertyName, value) {
		set(model, propertyName, value);

		if (value === TILE_STYLES.ONLY_LOGO) {
			// empty display text when only logo option is selected
			set(this.badgeModel.settings, 'text', '');
		}
	}

	/**
	 * This action is used to update the form values
	 */
	@action
	updateForm(model, property, value) {
		if (property === 'style') {
			this.rollbackBadgeAttributes();
			if(value !== this.savedBadge.style) {
				const defaultValues = BADGE_SETTINGS_DEFAULT_VALUES[value];
				switch(value) {
					case BADGE_STYLES.COMPACT:
						this.badgeModel.set('settings', {
							...defaultValues
						});
						break;
					case BADGE_STYLES.HIGHLIGHTED:
						this.badgeModel.set('settings', {
							...defaultValues,
							status_label: this.intl.t(
								'fs.status_page.status_embeds.badge.system_status'
							)
						});
						break;
					case BADGE_STYLES.TILE:
						this.badgeModel.set('settings', {
							...defaultValues
						});
						if (this.statusPageLogoUrl) {
							this.badgeModel.set('logo', this.statusPageModel.logo);
						}
						break;
				}
			}
		}
		set(model, property, value);
	}

	/**
	 * This action is used to make api call to create or update the badge model
	 * and handle response
	 */
	@action
	async createOrUpdateBadge() {
		try {
			await this.badgeModel.save({
				adapterOptions: {
					statusPageId: this.statusPageModel.id,
				},
			});
			const successMessagePath = this.isNewForm
				? 'fs.status_page.status_embeds.badge.create_success_message'
				: 'fs.status_page.status_embeds.badge.edit_success_message';

			this.flashMessages.success(
				this.intl.t(successMessagePath, { name: this.badgeModel.name })
			);
			if (this.isNewForm) {
				this.router.transitionTo(
					this.statusPageRoutes.BADGES_EDIT,
					this.badgeModel.id
				);
			} else {
				this.isLogoAttributeDirty = false;
				this.setSavedBadge();
			}
		} catch (res) {
			let errorMessage = 'fs.errors.something_went_wrong';
			const validationError = res.errors?.[0]?.detail;
			if (validationError?.field && validationError?.code) {
				errorMessage = `fs.status_page.status_embeds.badge.errors.${validationError.field}.${validationError.code}`;
			}
			this.flashMessages.danger(this.intl.t(errorMessage));
		} finally {
			// close update confirmation modal if opened
			this.showUpdateConfirmationModal = false;
		}
	}

	/**
	 * This action is used to
	 * 1. creates the badge in new form
	 * 2. show update confirmation modal in update form
	 */
	@action
	async saveBadge() {
		const { validations } = this.badgeModel;
		if (
			validations.isInvalid &&
			this.areSettingsInvalid(validations, this.badgeModel)
		)
			return;
		if(this.badgeModel.isNew) {
			await this.createOrUpdateBadge();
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
		if(this.badgeModel.isNew) {
			this.badgeModel.deleteRecord();
		} else {
			//rollback
			this.badgeModel.rollbackAttributes();

			//rollback badge logo
			this.rollbackBadgeLogo();
		}
		this.router.transitionTo(this.transitionRoute);
	}

	/**
	 * This action is triggered when cancel button of the form is triggered
	 * and opens the confirmation pop-up
	 */
	@action
	cancelFormChanges() {
		transitionToStatusPageRoute(this.router, this.statusPageRoutes.BADGES);
	}

	/**
	 * This action is triggered to cancel the transition to the index page
	 */
	@action
	cancelTransition() {
		this.transitionRoute = null;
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
