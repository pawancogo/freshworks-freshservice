import Component from '@glimmer/component';
import { A } from '@ember/array';
import { tracked } from '@glimmer/tracking';
import { set, action } from '@ember/object';
import { reads, or } from 'macro-decorators';
import { inject as service } from '@ember/service';
import { task, timeout } from 'ember-concurrency';
import { validator, buildValidations } from 'ember-cp-validations';
import EmberObject from '@ember/object';
import { getOwner } from '@ember/application';
import { OBJECT_UTILS } from 'freshservice/utils/common';
import { later } from '@ember/runloop';
import { camelize } from '@ember/string';
import { handleException } from 'freshservice/utils/roles-utils';
import { INDEX_MANDATORY, INDEX_PLACEHOLDER_VALUE, PREVIEW_ERROR_KEYS, NUMERIC_VALIDATOR_TYPES, TEXT_FIELD_MAX_LENGTH } from 'freshservice/constants/admin/document-templates/generate-document';
import { helpdeskDateFormats } from 'freshservice/constants/date-time';
import { getResolvedFieldValue } from 'freshservice/utils/modules/ticket/generate-document';
import { LOCATION_LOOKUP_API, LOCATION_LOOKUP_SOURCE_ID, setLocationConfigForAutoComplete } from 'freshservice/constants/common/form-field-configs/default';

const POLLING_INTERVAL = 1000;
const MAX_RETRIES = 10;
const PRESENCE_VALIDATOR = validator('presence', { presence: true, ignoreBlank: true });

export default class GenerateDocumentComponent extends Component {
	@service currentUser;
	@service currentAccount;
	@service intl;
	@service store;
	@service fetch;
	@service flashMessages;
	@service conversation;
	@service documentTemplates;

	wsUrlPrefix = null;
	replyEditorElementId = '#document-reply-editor';
	fieldMapper	= {};
	fieldConfigMap = {};
	fieldObject = {
		inputType: 'text-field',
		editable: true,
		required: true,
		autocomplete: 'off',
		choices: [],
		fieldOptions: {}
	};
	ticketModel = this.args.serviceRequest;
	tooltipDelay = 100;
	pollingTries = 0;
	emailConfigs = A([]);
	fieldHintComponentMapping = {};
	skipSendScreen = false;
	tabs = [
		{ id: 1, label: this.intl.t('fs.module_admin.document_templates.generate_document') },
		{ id: 2, label: this.intl.t('fs.module_admin.document_templates.send_for_esign') }
	];
	docTemplateFields = [];

	@tracked modelSchema = {};
	@tracked formScope = {
		showErrorMessage: false
	};
	@tracked formSchema = {
		name: 'Placeholders Form',
		fields: [],
	};
	@tracked signatureFormSchema = {
		name: 'Signatures Form',
		signatureList: [],
	};
	@tracked signatureFormScope = {
		showErrorMessage: false
	};

	@tracked generatingPdf = false;
	@tracked generatingPreview = false;
	@tracked enableGenerate = false;
	@tracked previewLoaderKey = 'fs.module_admin.document_templates.loading_preview';
	@tracked docGenerated = false;
	@tracked showCc =  false;
	@tracked showBcc = false;
	@tracked fromOptions = [];
	@tracked selectedFromOption = null;
	@tracked generatedPdfDocument;
	@tracked newSignatureModel;
	@tracked signatureProperties;
	@tracked attachmentUrl;
	@tracked docInfo;
	@tracked previewDocInfo;
	@tracked sendForEsign = false;
	@tracked automateSendDocument;
	@tracked sendingDocument = false;
	@tracked showSendScreen;
	@tracked newActiveDocumentId;
	
	@reads('args.esignProvider') esignProvider;
	@reads('args.activeRequestedDocument') activeRequestedDocument;
	@or('docGenerated', 'sendForEsign') isDocReadyForSending;

	createFormModel(fields) {
		let validations = buildValidations(fields)
		return EmberObject
			.extend(this.modelSchema)
			.extend(validations)
			.create(getOwner(this).ownerInjection());
	}

	getFieldValidators(fieldType, isMandatory) {
		const numericValidatorType = NUMERIC_VALIDATOR_TYPES[fieldType];
		let typeValidator;

		if (numericValidatorType) {
			typeValidator = validator(numericValidatorType, { allowBlank: !isMandatory });
		} else if (this.isDocListViewEnabled && fieldType === 'text') {
			typeValidator = validator('length', { max: TEXT_FIELD_MAX_LENGTH, allowBlank: !isMandatory });
		} else if (isMandatory) {
			return PRESENCE_VALIDATOR;
		} else {
			return null;
		}
		return isMandatory ? [PRESENCE_VALIDATOR, typeValidator] : typeValidator;
	}

	afterUpdatePreview(pollingResponse) {
		this.previewDocInfo = {
			id: pollingResponse.id,
			previewUrl: pollingResponse.attachment_url
		};
		this.attachmentUrl = null;
		later(() => {
			this.attachmentUrl = pollingResponse.attachment_url;
		}, 50);
		this.enableGenerate = true;
		this.generatingPreview = false;
	}

	onPollingSuccess(pollingResponse) {
		this.docGenerated = true;
		this.generatingPdf = false;
		this.store.pushPayload({ 'attachment': pollingResponse });
		this.generatedPdfDocument = this.store.peekRecord('attachment', pollingResponse.id);
		this.afterUpdatePreview(pollingResponse);
		this.newActiveDocumentId = pollingResponse.active_requested_document_id;
	}

	updateSendDocumentAutomation() {
		// Don't take them to the second screen if this.skipSendScreen is true and directly send the document
		this.showSendScreen = !this.skipSendScreen;
		this.automateSendDocument = {
			trigger: this.skipSendScreen,
			callback: (loading) => { // this callback will be called when the send document is triggered and completed. This is used to show the loading state in the send button
				this.sendingDocument = loading;
			}
		};
		this.skipSendScreen = false;
	}

	constructor() {
		super(...arguments);
		this.wsUrlPrefix = `ws/${this.ticketModel.workspaceId}`;
		this.initData();
	}

	get disableSend() {
		return !this.enableGenerate || this.generatingPdf || this.generatingPreview || this.sendingDocument || this.args.viewMode;
	}

	get isNonNativeEsignProvider() {
		return this.args.isSignedDocRequest && !!this.esignProvider && this.esignProvider?.id > 0;
	}

	get pdfUrlNotAvailable() {
		return !this.attachmentUrl;
	}

	get isDocListViewEnabled() {
		return this.currentAccount.hasTempFeature('esm_doc_list_view');
	}

	get accountDateFormat() {
		return helpdeskDateFormats[this.currentAccount.dateFormat];
	}

	@action
	initData() {
		this.fetchDocPlaceholders.perform();
		this.automateSendDocument = { trigger: false };
	}

	@action
	formFieldUpdate(model, property, value) {
		set(model, property, value);
		this.enableGenerate = false;
	}

	/**
	 * On click of back to edit document, we reset the flow
	 */
	@action
	backToEdit() {
		this.showSendScreen = false;
		this.sendForEsign = false;
		this.pollingTries = 0;
	}

	@(task(function* () {
		const url = `requested_documents/${this.activeRequestedDocument?.id}`;

		yield this.fetch.request(url).then(async (res) => {
			this.attachmentUrl = res.presigned_url;
		}).catch((error) => {
			console.error(error);
			handleException({
				errors: error?.errors || [],
				fallbackLocaleKey: 'fs.errors.something_went_wrong',
				flashMessages: this.flashMessages,
				intl: this.intl
			});
		});
	}).drop()) fetchRequestedDocument;

	@task(function*(id) {
		const res = yield this.fetch.request(`document_templates/${id}/fields`);
		return res.fields;
	}).drop() fetchDocTemplateFields;

	@(task(function*() {
		let fields = {};
		let signatureFields = {};
		const url = `tickets/${this.ticketModel.id}/requested_items/${this.args.reqItem.id}/template-properties?view_mode=true` + (this.isDocListViewEnabled ? '&template_key=field_name' : '');

		try {
			let res = yield this.fetch.request(url);
			if(res?.template_properties) {
				// Create a map of field configs from documentTemplate.form.fields keyed by field name
				if (this.isDocListViewEnabled) {
					this.docTemplateFields = yield this.fetchDocTemplateFields.perform(res.document_properties.id);
					this.docTemplateFields.forEach((fieldConfig) => {
						this.fieldConfigMap[fieldConfig.name] = fieldConfig;
					});
				}

				Object.keys(res.template_properties).forEach((key, index) => {
					const field = {...this.fieldObject};
					// Get field config from documentTemplate if available
					const fieldConfig = this.isDocListViewEnabled ? this.fieldConfigMap[key] : null;
					// Use fieldType from fieldConfig if available, otherwise fall back to text default type
					const fieldType = fieldConfig?.type || 'text';
					const fieldData = res.template_properties[key]; // Holds a field value and its 'mandatory' status, e.g. ['{{ticket.id}}', true]
					const isMandatory = this.isDocListViewEnabled ? fieldConfig?.required : fieldData[INDEX_MANDATORY];
					let name = this.isDocListViewEnabled ? key : key.replace('{{', '').replace('}}', '').replaceAll('.', '_');
					name = camelize(`${index}_${name}`); // prefix the index to avoid the usage special keywords like 'init'. Also to avoid duplication
					field.name = name;
					field.label = this.isDocListViewEnabled ? fieldConfig?.label : key;
					field.editable = !this.args.viewMode;
					field.required = isMandatory;

					switch (fieldType) {
						case 'date_time': {
							field.inputType = 'date-field';
							field.placeholder = this.accountDateFormat;
							field.fieldOptions = {
								dateFormat: this.accountDateFormat,
								allowClear: field.editable
							};
							break;
						}
						case 'paragraph':
							field.inputType = 'textarea-field';
							break;
						case 'dropdown': {
							field.inputType = 'power-select-field';
							field.getChoices = fieldConfig.choices;
							field.optionLabelPath = 'value';
							field.optionValuePath = 'id';
							field.renderInPlace = true;
							field.searchEnabled = true;
							field.placeholder = this.intl.t('fs.form.dropdown.select');
							field.fieldOptions = {
								allowClear: field.editable
							};
							break;
						}
						case 'lookup': {
							const isLocationLookup = fieldConfig?.field_options?.data_source == LOCATION_LOOKUP_SOURCE_ID;
							field.inputType = 'auto-complete';
							field.optionTargetPath = 'results';
							field.optionLabelPath = isLocationLookup ? 'name' : fieldConfig?.field_options?.display_attribute;
							field.renderInPlace = true;
							field.placeholder = this.intl.t('fs.common.search');
							field.link = `${fieldConfig?.field_options?.link}?field_name=${key}&module=document_template&template_id=${res.document_properties.id}`;
							field.fieldOptions = {
								creatable: false,
								allowClear: field.editable,
							};
							field.lookupConfig = {
								data_source: fieldConfig?.field_options?.data_source
							}
							if(isLocationLookup) {
								field.locationLookupApiLink = `${this.fetch.host}${LOCATION_LOOKUP_API}`;
								setLocationConfigForAutoComplete(field, field, true);
							}
							break;
						}
						case 'checkbox': {
							field.inputType = 'checkbox-field';
							break;
						}
						default:
							field.inputType = 'text-field';
					}
					
					this.formSchema.fields.push(field);
					let initialValue =  '';
					if (!this.args.viewMode) {
						initialValue = this.isDocListViewEnabled ? getResolvedFieldValue(fieldConfig, fieldData) : fieldData[INDEX_PLACEHOLDER_VALUE];
					}
					if(['text', 'paragraph'].includes(fieldType) && OBJECT_UTILS.isObject(initialValue)) {
						// for Table placeholders, template_properties is sent as {{key}}: {type: 'table', display_label: '* table data'}
						// We save this as a separate `field_objval` and display the display_label in the input field.
						set(this.modelSchema, `${name}_objval`, initialValue);
						initialValue = initialValue.display_label;

						// Table placeholders are not editable during preview. And a hint is shown about it.
						field.editable = false;
						this.fieldHintComponentMapping[field.name] = 'ui-components/form-fields/form-hint';
						field.hint = this.intl.t('fs.module_admin.document_templates.table_placeholder_not_editable');
						field.fieldOptions.hintPosition = 'bottom';
					}
					set(this.modelSchema, name, initialValue);
					this.fieldMapper[name] = key;
					// Add validations based on field type
					const fieldValidation = this.getFieldValidators(fieldType, isMandatory);
					if (fieldValidation) {
						fields[name] = fieldValidation;
					}
				});
			}
			// Signature Info
			if (res.esign_props?.length > 0) {
				const labelOrderMapping = (res?.document_properties?.configs?.signature_info || []).reduce((acc, signature) => {
					acc[signature.name] = signature.order;
					return acc;
				}, {});

				this.signatureProperties = res.esign_props.map((signature) => {
					return {
						...signature,
						order: labelOrderMapping[signature.label]
					};
				});


				this.signatureProperties.forEach((signature) => {
					// Skip if this signature label has already been processed
					if (this.signatureFormSchema.signatureList.find(({ sname }) => sname === signature.label)) {
						return;
					}

					['signee_name', 'signee_email'].forEach(key => {
						const field = {...this.fieldObject};
						let name = camelize(`${signature.label}_${key}`);
						field.name = name;
						field.label = this.intl.t(`fs.module_admin.document_templates.${key}`);
						field.editable = !this.args.viewMode;

						let existingObj = this.signatureFormSchema.signatureList.find((signeeInfo) => {
							return signeeInfo.sname === signature.label;
						});
						if (existingObj) {
							existingObj?.fields.push(field)
						} else {
							this.signatureFormSchema.signatureList.push({
								sname: signature.label,
								order: signature.order,
								fields: [field]
							});
						}
						let initialValue =  this.args.viewMode ? '' : signature[camelize(key)];
						set(this.modelSchema, name, initialValue);
						if (key === 'signee_email') {
							signatureFields[name] = [
								validator('presence', { presence: true }),
								validator('custom-email', {
									messageKey: 'fs.validation.invalid_email',
									multiple: false,
									type: 'email',
									allowNonTld: true,
								})
							]
						} else {
							signatureFields[name] = validator('presence', { presence: true });
						}
					})
				})
			}
			if(res?.document_properties){
				const configs = res.document_properties.configs;
				this.docInfo = {
					name: res.document_properties.name,
					attachment_id: res.document_properties.attachment_id,
					previewUrl: res.document_properties.attachment_url,
					id: res.document_properties.id,
					configs,
					coordinate_system: configs?.coordinate_system,
					page_layout: configs?.page_layout,
				};
				this.signatureList = res.document_properties.configs?.signature_info || [];
			}
			this.newDocumentModel = this.createFormModel(fields);
			this.newSignatureModel = this.createFormModel(signatureFields);
			if (this.args.viewMode) {
				this.fetchRequestedDocument.perform();
			} else {
				const pdfAttachmentUrl = res?.document_properties?.pdf_attachment_url;
				this.pollingTries = 0;
				// we directly update the preview and pdf will be generated
				const isValid = yield this.isValidPlaceholderMapping(this.isNonNativeEsignProvider, false);
				if(isValid) {
					this.updateDocumentPreview.perform();
				} else {
					this.attachmentUrl = pdfAttachmentUrl;
				}
			}
		} catch (error) {
			console.error(error);
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) fetchDocPlaceholders;

	/**
	 * This task validates and takes for esign
	 */
	@(task(function*() {
		const isValid = yield this.isValidPlaceholderMapping();
		if(!isValid) return;

		this.sendForEsign = true;
		this.updateSendDocumentAutomation();
	}).drop()) proceedForEsign;

	@action
	async updatePreview() {
		const isValid = await this.isValidPlaceholderMapping(this.isNonNativeEsignProvider);
		if(!isValid) return;
		this.updateDocumentPreview.perform();
	}

	async isValidPlaceholderMapping(validateSignature = true, showErrors = true) {
		await this.newDocumentModel.validate();
		if (validateSignature) {
			await this.newSignatureModel.validate();
		}

		if (showErrors && !this.formScope.showErrorMessage) {
			this.formScope = { showErrorMessage: true }
		}

		if (showErrors && !this.signatureFormScope.showErrorMessage) {
			this.signatureFormScope = { showErrorMessage: true }
		}

		return this.newDocumentModel.validations.isValid && (!validateSignature || this.newSignatureModel.validations.isValid);
	}

	/**
	 * This task is used to update the preview of the docx file with the selected placeholders
	 * @param {boolean} hideErrors - If update preview call is made immediately after template properties api, we don't show the error message
	 */
	@(task(function* () {
		this.generatingPreview = true;
		let fieldName, properties = {}, fieldConfig = {};

		for(fieldName in this.modelSchema){
			const key = this.fieldMapper[fieldName];
			if (key) {
				if (this.isDocListViewEnabled) {
					fieldConfig = this.fieldConfigMap[key];
				}
				if (fieldConfig.type === 'lookup') {
					properties[key] = this.newDocumentModel[fieldName]?.id;
				} else {
					// If the field is a table placeholder, we need to send the object value
					properties[key] = this.newDocumentModel[`${fieldName}_objval`] || this.newDocumentModel[fieldName];
				}
			}
		}

		const body = {
			'resolved_properties': properties,
			'attachment_id': this.docInfo.attachment_id,
		}

		if (this.args.isSignedDocRequest) { // we need to send the signature meta data. So that pdf can be generated with the signatures
			body.signature_meta = this.signatureProperties.map((prop) => {
				let signatureLabel = camelize(prop.label);
				return {
					name: this.newSignatureModel[`${signatureLabel}SigneeName`],
					email_address: this.newSignatureModel[`${signatureLabel}SigneeEmail`],
					order: prop.order,
					label: prop.label,
				};
			});
		}

		let options = {
			method: "POST",
			body
		};

		yield this.fetch.request(`tickets/${this.ticketModel.id}/requested_items/${this.args.reqItem.id}/document-preview${this.isDocListViewEnabled ? '?template_key=field_name' : ''}`, options)
			.then((response) => {
				this.generatingPreview = true
				this.previewLoaderKey = 'fs.module_admin.document_templates.updating_preview';
				this.pollingTries = 0;
				this.skipSendScreen = false;
				this.pollAndGenerate.perform(response.preview_code);
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t("fs.errors.something_went_wrong"));
			});

	}).drop()) updateDocumentPreview;

	/**
	 * previewCode - @string
	 * isPreview - @boolean
	 * timer - @float
	 * This task is a keepLatest task used for the polling the document generation endpoint
	 * We have a timer starting at 1000ms and a MAX_TRIES limit for how many polling attempts to be made, every time
	 * we invoke the task with an increased interval of 1.5x and reattempt the generation
	 */

	@(task(function*(previewCode, timer = POLLING_INTERVAL) {
		let url = `tickets/${this.ticketModel.id}/requested_items/${this.args.reqItem.id}/fetch-draft-document`;
		if (previewCode) {
			url += `?preview_code=${previewCode}`;
			yield timeout(timer);
		}
		this.generatingPreview = true;

		yield this.fetch.request(url, {
			method: 'GET'
		}).then((response = {}) => {
			if (!response.attachment_url && (response.status === 'pending') && (this.pollingTries < MAX_RETRIES)) {
				this.pollAndGenerate.perform(previewCode, timer * 1.5);
				this.pollingTries += 1;
			} else if (this.pollingTries === MAX_RETRIES || (response.status === 'failed')) {
				this.pollAndGenerate.cancelAll();
				this.flashMessages.danger(this.intl.t("fs.errors.something_went_wrong"));
			} else {
				this.onPollingSuccess(response);
			}
		}).catch((error) => {
			// Handle 422 and other error status codes
			this.pollAndGenerate.cancelAll();
			const errorMessage = PREVIEW_ERROR_KEYS[error.error_code] || 'fs.errors.something_went_wrong';
			this.flashMessages.danger(this.intl.t(errorMessage));
		});
	}).keepLatest()) pollAndGenerate;

	@action
	sendDocument(skipSendScreen = false) {
		this.skipSendScreen = skipSendScreen;
		if (this.args.isSignedDocRequest) {
			this.proceedForEsign.perform();
		} else {
			this.updateSendDocumentAutomation();
		}
	}

	/**
	 * Handles the close action for the generate document modal/component.
	 * Calls the parent closeAction with information about changes and the new document id.
	 * @param {boolean} hasChanges - Indicates if the send document operation is successful.
	 */
	@action
	onClose(hasChanges = false) {
		this.args.closeAction(hasChanges, this.newActiveDocumentId);
	}
}
