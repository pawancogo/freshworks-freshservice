import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { inject as service } from '@ember/service';
import { alias, reads } from 'macro-decorators';
import { action, set } from '@ember/object';
import { camelize } from '@ember/string';
import { buildValidations } from 'ember-cp-validations';
import { task } from 'ember-concurrency';

import translatePaths from 'freshservice/utils/translate-path-value';
import { PAGE_INFORMATION_FORM_SCHEMA, ATTACHMENT_RECOMMENDED_SIZES, SOCIAL_LINKS, MAX_FOOTER_LINKS } from 'freshservice/constants/admin/status-page/customization/page-information';
import { STATUS_PAGE_VALIDATIONS_HASH, STATUS_PAGES_ROUTES } from 'freshservice/constants/admin/status-page/common';
import { populateValidations } from 'freshservice/utils/modules/status-page/validations';
import { showErrorMessages, transitionToStatusPageRoute } from 'freshservice/utils/modules/status-page/common';
import { expandAccordionWithErrorFields } from 'freshservice/utils/common';

export default class AdminStatusPageCustomizationPageInformationComponent extends Component {
  formSchema;
	savedAttachments;

	@service currentAccount;
	@service intl;
	@service store;
	@service flashMessages;
	@service router;
	@service('libphonenumber') libphonenumberService;

	@alias('args.model') statusPageModel;

	@tracked areAttachmentsDirty = false;
	@tracked showCancelDialog = false;
	@tracked transitionRoute = null;
	@reads('router.currentRoute.name') currentRouteName;

  @(task(function*() {
		yield this.libphonenumberService.taskInstance;
	})) loadPhoneNumber;

	constructor() {
		super(...arguments);
    this.loadPhoneNumber.perform().then(()=> {
			this.savedAttachments = {
				logoId: this.statusPageModel.get('logo.id'),
				faviconId: this.statusPageModel.get('favicon.id')
			};
      this.buildFormProperties();
      this.router.on('routeWillChange', this, this.handlePageTransition);
    });
	}

	get disableSaveButton() {
		 // disable save button if there are no dirty attribues or when attachments api call is running
		 return !(this.areAttachmentsDirty || this.statusPageModel.hasDirtyAttributes)
		 || (this.statusPageModel.get('favicon.isLoading'))
		 || (this.statusPageModel.get('logo.isLoading'));
  }

	/**
   * showErrors is used to show error in the customization form
   * here we are using statusPage model to track the @showErrors param as customDomain component also requires
   * this showErrors param
   */
  get showErrors() {
    return this.statusPageModel.get('showErrors');
  }

	/**
   * adding the setter for showErrors to allow formserv to update the @showErrors param when the save button is clicked
   */
  set showErrors(value) {
    this.statusPageModel.set('showErrors', value);
  }

	/**
	 * This method creates formSchema
	 */
	buildFormProperties() {
		const formSchema = { ...PAGE_INFORMATION_FORM_SCHEMA };
		const fieldsSchema = PAGE_INFORMATION_FORM_SCHEMA.fields.filter((field) =>
			(!field.flag || this.currentAccount.hasTempFeature(field.flag)) &&
			!(field.withoutFlag && this.currentAccount.hasTempFeature(field.withoutFlag))
		);
		set(formSchema, 'fields', fieldsSchema);
    this.formSchema = translatePaths(formSchema, this.intl);
    this.setAttachmentFieldOptions('favicon');
    this.setAttachmentFieldOptions('logo');
		this.setFooterLinkFieldOptions();
		this.setSocialLinksFieldOptions();
		this.addValidations();
  }

	addValidations() {
    const VALIDATIONS_FIELD_MAP = {
      description: [STATUS_PAGE_VALIDATIONS_HASH.MAX_LENGTH_1000],
			footers: [STATUS_PAGE_VALIDATIONS_HASH.HAS_MANY],
			headers: [STATUS_PAGE_VALIDATIONS_HASH.HAS_MANY],
			social_links: [STATUS_PAGE_VALIDATIONS_HASH.HAS_MANY],
			home_page_url: [STATUS_PAGE_VALIDATIONS_HASH.URL],
			report_problem_url: [STATUS_PAGE_VALIDATIONS_HASH.URL],
			portal_url: [STATUS_PAGE_VALIDATIONS_HASH.URL],
      phone_number: [STATUS_PAGE_VALIDATIONS_HASH.PHONE],
			copyright_disclaimer: [STATUS_PAGE_VALIDATIONS_HASH.MAX_LENGTH]
    };

    const validationsJSON = populateValidations(this.formSchema.fields, VALIDATIONS_FIELD_MAP);
    this.statusPageModel.reopen(buildValidations(validationsJSON));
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

	/**
	 * This method updates the field options of social links field
	 */
	setSocialLinksFieldOptions() {
		const socialLinksField = PAGE_INFORMATION_FORM_SCHEMA
			.fields.find((field) => field.name === 'headerAndFooter')
			.fields.find((field) => field.name === 'social_links');
		const socialLinkOptions = SOCIAL_LINKS.filter((link) => !(link.value === 'rss' || link.value === 'home'));
		set(socialLinksField, 'fieldOptions', {
			...socialLinksField.fieldOptions,
			linkOptions: socialLinkOptions,
			maxLinks: socialLinkOptions.length
		});
	}

	/**
	 * This method updates the field options of social links field
	 */
	setFooterLinkFieldOptions() {
		const socialLinksField = PAGE_INFORMATION_FORM_SCHEMA
			.fields.find((field) => field.name === 'headerAndFooter')
			.fields.find((field) => field.name === 'footers');
		set(socialLinksField, 'fieldOptions', {
			...socialLinksField.fieldOptions,
			maxLinks: MAX_FOOTER_LINKS
		});
	}

	/**
	 *
	 * @param {string} propName
	 * This method updates the field options of the attachment fields
	 */
	setAttachmentFieldOptions(propName) {
    const attachmentField = PAGE_INFORMATION_FORM_SCHEMA
			.fields.find((field) => field.name === 'basic')
			.fields.find((field) => field.name === 'titleAndIcons')
			.fields.find((field) => field.name === propName);
    const recommendedSize = ATTACHMENT_RECOMMENDED_SIZES[propName];
    set(attachmentField, 'fieldOptions', {
      ...attachmentField.fieldOptions,
      description: this.intl.t('fs.status_page.customization.upload_recommenede_size', {size: recommendedSize}),
      onFileUpload: (options) => this.onImageUpload(propName, options),
      onRemove: (options) => this.onImageRemove(propName, options)
    });
  }

	/**
	 *
	 * @param {string} propName
	 * @param {Object} options Attachment field options
	 * This method is invoked when an image is added. This method is used to save the image
	 */
	async onImageUpload(propName, options) {
    if(!this.areAttachmentsDirty) this.areAttachmentsDirty = true;
    const camelizedOptions = Object.keys(options).reduce((acc, key) => {
      acc[camelize(key)] = options[key];
      return acc;
    }, {});

    this.statusPageModel.set(propName, this.store.createRecord('status-attachment', camelizedOptions));
    return new Promise((resolve, reject) => {
      if(this.statusPageModel.get(`validations.attrs.${propName}.isInvalid`)) {
        this.statusPageModel.set('showErrors', true);
        reject();
      } else {
        this.statusPageModel.set(`${propName}.isLoading`, true);
        this.statusPageModel.get(propName).content
        .save({
          adapterOptions: {
            statusPageId: this.statusPageModel.get('id')
          }
        })
        .then(() => {
          this.statusPageModel.set(`${propName}.networkError`, false);
          resolve();
        })
        .catch(async () => {
          this.statusPageModel.set(`${propName}.networkError`, true);
          this.statusPageModel.set('showErrors', true);
          reject();
        })
        .finally(() => {
          this.statusPageModel.set(`${propName}.isLoading`, false);
        });
      }
    });
  }

	/**
	 *
	 * @param {string} propName
	 * This method is used to remove an image
	 */
  onImageRemove(propName) {
    if(!this.areAttachmentsDirty) this.areAttachmentsDirty = true;
    this.statusPageModel.set(propName, null);
		this.statusPageModel.set('settings.show_title', true);
  }

	/**
	 *
	 * This action is triggered to update the page information details - customization form
	 */
	@action
	async updateStatusPage() {
		let { validations } = await this.statusPageModel.validate();
		if(validations.isInvalid) {
      this.statusPageModel.set('showErrors', true);
			expandAccordionWithErrorFields();
			return;
    }

		try {
			if(!(this.statusPageModel.get('isCustomDomain') && this.statusPageModel.get('customDomain'))) {
        this.statusPageModel.setProperties({
          customDomain: null,
          'settings.custom_domain_settings.cname_key': undefined,
          'settings.custom_domain_settings.cname_value': undefined
        });
      }

			await this.statusPageModel.save({
				adapterOptions: {
					statusPageUpdate: true
				}
			});
			this.savedAttachments = {
				logoId: this.statusPageModel.get('logo.id'),
				faviconId: this.statusPageModel.get('favicon.id')
			};
			this.statusPageModel.set('isCustomDomainGenerated', false);
			this.flashMessages.success(this.intl.t('fs.status_page.update_success'));
		} catch(err) {
			showErrorMessages.call(this, err);
		}
	}

	/**
	 * Updates the form field value
	 * @param {Object} model
	 * @param {string} fieldName
	 * @param {any} value
	 */
	@action
  onFieldsChange(model, fieldName, value) {
    if(fieldName === 'isCustomDomain') {
      this.isStatusPageUrlOptionChanged = true;
    }
    model.set(fieldName, value);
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
	 * This action is triggered when user clicks on discard change button
	 */
  @action
  onDiscardChanges() {
    this.showCancelDialog = false;
		this.statusPageModel.rollbackAttributes();
		const { logoId, faviconId } = this.savedAttachments;
    const currentLogoId = this.statusPageModel.get('logo.id');
    const currentFaviconId = this.statusPageModel.get('favicon.id');

		const icons = {
			logo: {
				id: logoId,
				currentId: currentLogoId
			},
			favicon: {
				id: faviconId,
				currentId: currentFaviconId
			}
		};

		Object.keys(icons).forEach((iconName) => {
			const icon = icons[iconName];
			if(!icon.id) {
				this.statusPageModel.set(iconName, null);
			} else if(icon.id != icon.currentId) {
				this.statusPageModel.set(iconName, this.store.peekRecord('status-attachment', icon.id));
			}
		});

    delete this.statusPageModel.isCustomDomainGenerated;
    delete this.statusPageModel.isCustomDomain;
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
