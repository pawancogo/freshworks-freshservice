import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { action, set } from '@ember/object';
import { reads } from 'macro-decorators';
import { validator, buildValidations } from 'ember-cp-validations';

import { getTicketFormFieldsPlaceholders } from 'freshservice/utils/ticket-details-util';
import translatePaths from 'freshservice/utils/translate-path-value';
import {
	PIR_TEMPLATE_FORM_FIELDS,
	PLACEHOLDER_MODULES,
	PIR_UPLOAD_TEMPLATE_ERROR_MESSAGE,
} from 'freshservice/constants/froala-editor/post-incident-report-template';

const PAGE_LIMIT = 5;

/**
 * Component to handle the form for creating and editing post-incident report templates.
 * This component is responsible for initializing the form fields,
 * Setting up the RTS connection for uploaded template, and rendering of dirty-route-confirmation modal.
 * Setting the dynamic placeholders and saving the template, as well as actions for handling
 * the edit template title modal.
 */
export default class PostIncidentReportTemplateFormComponent extends Component {
	@service intl;
	@service flashMessages;
	@service router;
	@service('module-fields') moduleFieldsService;
	@service('sockets.pir-template-rts') pirTemplateRts;
	@service('post-incident-report-templates') pirTemplatesService;

	@tracked showEditTitleModal = false;
	@tracked showCancelDialog = false;
	@tracked uploadInProgress = false;

	@reads('args.model') model;
	@reads('args.isUploadedTemplate') isUploadedTemplate;

	formSchema = null;
	postIncidentReportTemplateFields;
	ticketFormFields;

	get breadcrumbs() {
		const titleKey = 'fs.post_incident_report.manage.title';
		const targetRoute = 'admin.post-incident-reports.manage.templates';
		return [
			{
				title: this.intl.t(titleKey),
				testId: "post-incident-report-templates",
				linkToPjax: {
					transitionTo: {
						name: targetRoute,
					},
				},
			},
			{
				title: this.model.title,
				testId: "post-incident-report-template-title",
			},
		];
	}

	get isModernUI() {
		return window.mode === 'modern-ui';
	}

	get scrollSelector() {
		return this.isModernUI ? '.post-incident-report-template-container' : null;
	}

	/**
	 * Task to handle the save process for the post-incident report template.
	 * Validates the model, saves it, and handles success and error scenarios.
	 */
	@(task(function* () {
		const {
			validations: { isValid },
		} = yield this.model.validate();

		if (isValid) {
			let msgKey = this.model.isNew
				? 'fs.post_incident_report.templates.form.save_success'
				: 'fs.post_incident_report.templates.form.update_success';

			try {
				yield this.model.save();
				this.flashMessages.success(
					this.intl.t(msgKey, {
						templateTitle: this.model.title,
					})
				);
				this.router.transitionTo('admin.post-incident-reports.manage.templates');
			} catch (error) {
				let errorMessage = this.intl.t('fs.errors.something_went_wrong');
				const validationErrorCode = error.errors?.[0]?.code;

				if (validationErrorCode) {
					errorMessage = this.intl.t(
						`fs.post_incident_report.templates.errors.${validationErrorCode}`
					);
				}
				this.flashMessages.danger(errorMessage);
			}
		}
	}).drop())
	onSave;

	/**
	 * Constructor to initialize the component.
	 * Sets up validations, maps and translates fields, sets placeholder modules,
	 * and initializes the form schema. If the template is an uploaded template,
	 * it sets up the (RTS) connection.
	 */
	constructor() {
		super(...arguments);
		if (this.isUploadedTemplate) {
			this.setupRTS();
		}
		this.postIncidentReportTemplateFields = this.mapAndTranslateFields(
			PIR_TEMPLATE_FORM_FIELDS
		);
		this.ticketFormFields = this.moduleFieldsService.ticketFormFields;
		this.placeholderModules = PLACEHOLDER_MODULES;
		this.dynamicPlaceholders = {
			ticket_fields: this.fetchTicketFieldPlaceholders.bind(this),
		};
		this._initialValues = new Map([['contentHtml', this.model.contentHtml]]);
		this.isFormDirty = this.isFormDirty.bind(this);
		this.formSchema = {
			name: 'post-incident-report-template-form',
			fields: this.postIncidentReportTemplateFields,
		};
		this.model.reopen(
			buildValidations({
				contentHtml: [
					validator('presence', { presence: true }),
					validator('rich-text-validator', {
						messageKey: 'fs.validation.required',
					}),
					validator(
						function (value, options, model) {
							if (model.pages > PAGE_LIMIT) {
								return options.currentContext.intl.t(
									'fs.validation.page_limit',
									{ page: PAGE_LIMIT }
								);
							}
							return true;
						},
						{
							currentContext: this,
							dependentKeys: ['model.pages'],
						}
					),
				],
			})
		);
	}

	/**
	 * Sets up the RTS for the post-incident report template.
	 * Adds a before unload listener to handle cleanup.
	 */
	setupRTS() {
		this.uploadInProgress = true;
		// Subscribe to the channel
		this.pirTemplateRts.subscribeChannel(this.onTemplateProcessingComplete);
		window.addEventListener('beforeunload', this.beforeUnloadListener);
	}

	/**
	 * Maps and translates the given fields.
	 * @param {Array} fields - The fields to be mapped and translated.
	 * @returns {Array} - The mapped and translated fields.
	 */
	mapAndTranslateFields(fields) {
		const mappedFields = [...fields];
		translatePaths(mappedFields, this.intl);
		return mappedFields;
	}

	/**
	 * Fetches ticket fields placeholders.
	 * @returns {Promise<Array>} - The ticket form fields placeholders.
	 */
	fetchTicketFieldPlaceholders() {
		return getTicketFormFieldsPlaceholders(this.ticketFormFields, this.intl);
	}

	/**
	 * Checks if the form is dirty.
	 * Compares the current values of the model's properties with their initial values.
	 * Returns true if the form is new and has been modified.
	 * @returns {boolean} - True if the form is modified.
	 */
	isFormDirty() {
		if (this.model.isNew) {
			let hasUserModified = false;
			this._initialValues.forEach((initialValue, prop) => {
				if (this.model[prop] !== initialValue) {
					hasUserModified = true;
				}
			});
			return hasUserModified;
		}
		return this.model.hasDirtyAttributes;
	}

	/**
	 * Listener for the beforeunload event.
	 * Ensures that the RTS connection is destroyed before the window is unloaded.
	 */
	@action
	beforeUnloadListener() {
		this.uploadInProgress && this.destroyRTS();
	}

	/**
	 * Handles the response from the RTS upload.
	 * Sets the contentHtml of the model.
	 * Calls the `destroyRTS` method to close the RTS connection and remove template type.
	 * @param {Object} msg - The message received from the RTS.
	 */
	@action
	async onTemplateProcessingComplete(msg) {
		const errorStatus = msg?.status;
		if (msg?.success && msg?.message) {
			const content = await this.model.fetchTransformedContent({
				token: msg?.message
			}).catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});
			set(this.model, 'contentHtml', content?.content_html);

		} else {
			this.flashMessages.danger(
				this.intl.t(PIR_UPLOAD_TEMPLATE_ERROR_MESSAGE[errorStatus])
			);
		}
		this.uploadInProgress = false;
		this.destroyRTS();
	}

	/**
	 * Destroys the RTS connection and removes event listeners.
	 */
	@action
	destroyRTS() {
		try {
			this.pirTemplateRts.closeRTSConnection();
			window.removeEventListener('beforeunload', this.beforeUnloadListener);
			this.pirTemplatesService.removeUploadFromTemplateType();
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	/**
	 * Action to show the edit template modal.
	 */
	@action
	toggleTitleFormModal(value = false) {
		this.showEditTitleModal = value;
	}

	/**
	 * Action to handle the cancel event.
	 * Transitions to the 'admin.post-incident-reports.manage.templates' route.
	 */
	@action
	onCancel() {
		this.router.transitionTo('admin.post-incident-reports.manage.templates');
	}

	/**
	 * Action will get called to set 0 as number of pages when form is rendered
	 */
	@action
	setInitialPageLines() {
		set(this.model, 'pages', 0);
	}

	/**
	 * Toggles on/off the related incident section
	 * @param {Boolean} value
	 */
	@action
	onToggleRelatedIncident(value) {
		this.model.isRelatedIncidentEnabled = value;
	}

	/**
	 * set the pages temp attribute to the model for validation for number of pages.
	 * @param {Number} value
	 */
	@action
	onPageLinesUpdated(pageLines) {
		set(this.model, 'pages', pageLines + 1);
	}

	/**
	 * Calls the `destroyRTS` method to close the RTS connection and remove event listeners.
	 */
	willDestroy() {
		super.willDestroy(...arguments);
		if (this.uploadInProgress) {
			this.destroyRTS();
		}
		if (this.model) {
			delete this.model.pages;
		}
		this.pirTemplatesService.removeTitle();
		this.pirTemplatesService.removeTemplateType();
	}
}
