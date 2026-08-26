import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { isPresent } from '@ember/utils';
import { task } from 'ember-concurrency';
import { htmlSafe } from '@ember/template';
import { run } from '@ember/runloop';
import { handleException } from 'freshservice/utils/roles-utils';
import { A } from '@ember/array';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { 
	getUnsupportedPlaceholdersInStoragePath,
	getInvalidCharactersInStoragePath,
	headerAndTabContainerHeight,
	preventFormFocusScroll
} from 'freshservice/utils/document-template';
import {
	nonFormSchemaFields
} from 'freshservice/constants/business-rule-executor';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { getStickyTopOffset } from 'freshservice/utils/common';
import {
	DESCRIPTION_MAX_CHARACTERS_LENGTH,
	EXTRACT_DOCUMENT_PLACEHOLDER_URL,
	MAX_PLACEHOLDERS_LIMIT,
	PLACEHOLDER_ERROR_CODES,
	ACCEPTED_FILE_TYPES,
	PLACEHOLDER_DATA_TYPES,
	DEFAULT_FIELD_TYPE
} from 'freshservice/constants/admin/document-templates/form';
import { hookDynamicBannerBasedCalc } from 'freshservice/utils/common';

export default class AdminDocumentTemplatesFormComponent extends Component {
	wsUrlPrefix = null;

	@service router
	@service infinity;
	@service intl;
	@service flashMessages;
	@service store;
	@service fetch;
	@service currentAccount;
	@service documentTemplates;

	@tracked attachmentPlaceholderList = [];
	@tracked showDescription;
	@tracked attachments = A([]);
	@tracked isAttaching = false;
	@tracked disableSubmit = false;
	@tracked validAttachment = null;
	@tracked attachmentFieldState = deepCloneNestedObject(nonFormSchemaFields.attachment_ids);
	@tracked showDeleteConfirmation = false;
	@tracked attachmentToDelete;
	@tracked tabs = A([
		{ id: 1, name: 'form', labelKey: 'fs.module_admin.document_templates.form_document_upload_doc_label'},
		{ id: 2, name: 'esign', labelKey: 'fs.module_admin.document_templates.esign_title', tooltipKey: 'fs.module_admin.document_templates.disable_signature_tooltip' },
		{ id: 3, name: 'storage_configuration', labelKey: 'fs.module_admin.document_templates.storage_configuration.title' }
	]);
	@tracked selectedTab;
	@tracked signatureList;
	@tracked allowAttachmentDownload = true;
	@tracked isPreviewLoading = true;
	@tracked pdfAttachment = this.args.model?.pdfAttachment;
	@tracked placeholderError;
	@tracked showPlaceholderErrorModal = false;
	@tracked showPlaceholderOrSignatureChangeModal = false;
	@tracked storageConfigurationError;
	@tracked placeholdersConfig;
	@tracked allPlaceholdersMap;
	@tracked showDataTypeNotSelectedWarningModal = false;
	@tracked showDataTypeNotSelectedErrorOnFields = false;
	@tracked showDropdownChoicesErrorOnFields = false;
	@tracked isInvalidFileUploaded = false;
	descriptionMaxCharacters = DESCRIPTION_MAX_CHARACTERS_LENGTH;
	maxPlaceholdersLimit = MAX_PLACEHOLDERS_LIMIT;
	selectedEsignProvider;
	documentTemplateMeta = null;
	allowedAttachmentExts = ACCEPTED_FILE_TYPES;
	alreadySavedPlaceholderFields = [];

	constructor() {
		super(...arguments);
		this.getPlaceholdersConfig.perform();
		this.showDescription = !!this.args.model.description;
		this.wsUrlPrefix = workspaceUrlPrefix();
		this.sampleFileUrl = `${this.fetch.host}/${this.wsUrlPrefix}admin/document_templates/download-sample-file`;
		this.selectedTab = this.tabs.firstObject;

		if (this.args.model.attachments?.length) {
			this.attachments = A([...this.args.model.attachments.toArray()]);
			this.validAttachment = this.attachments.firstObject;
			this.attachmentPlaceholderList = this.modelSchema.placeholders;
			set(this.tabs.objectAt(1), 'disabled', (!this.attachmentPlaceholderList.length || !this.pdfAttachmentUrl));
			if(!this.pdfAttachmentUrl) {
				this.disableSubmit = true;
				this.getPdfAttachmentData.perform(this.modelSchema.id);
			}
		}

		if(this.isEditPage) {
			set(this.tabs.objectAt(1), 'disabled', !this.pdfAttachmentUrl); // On the edit page, if there is no PDF attachment, disable the 'Add Signature' tab until a PDF URL is available.
		} else {
			this.documentTemplates.isDocListViewEnabled && this.modelSchema.set('deleteDocumentsOnTicketDelete', true);
		}

		set(this.tabs.objectAt(1), 'disabled', this.args.page !== 'edit');// Disable the signature tab for new form scenario when there is no attachment added
		this.signatureList = A(this.args.model?.signatureInfo) || A([]);
		if(this.documentTemplates.isDocListViewEnabled) {
			this.alreadySavedPlaceholderFields = this.modelSchema.form.fields.toArray().map(f => f.toJSON());
			// Prevent unwanted scroll-to-top on form submit caused by focus logic handleErrors function in FormFor component.
			preventFormFocusScroll();
		}
	}

	@(task(function* () {
		try {
			const response = yield this.fetch.request(`${this.wsUrlPrefix}${EXTRACT_DOCUMENT_PLACEHOLDER_URL}/${this.validAttachment.id}`, {});

			this.attachmentPlaceholderList = response?.placeholders || [];
			if(this.documentTemplates.isDocListViewEnabled) {
				// Clear out any stale deleted field ids each time during placeholder extraction
				this.modelSchema.form.set('deleted_field_ids', []);
				if(this.isEditPage) {
					const fieldFragments = this.getFieldFragments();

					this.modelSchema.form.fields.setObjects(fieldFragments);

					// Add IDs of removed placeholders to deleted_field_ids
					this.alreadySavedPlaceholderFields.forEach(field => {
						if(!this.attachmentPlaceholderList.some(placeholder => placeholder === field.label)) {
							this.modelSchema.form.deleted_field_ids.push(field._id);
						}
					});
				} else {
					this.modelSchema.form.fields = A([]);
					// Create field fragment objects (plain objects, not records)
					const fieldFragments = this.attachmentPlaceholderList.map(placeholder => {
						return {
							label: this.getPlaceholderLabel(placeholder),
							type: '',
							required: true
						};
					});
					this.modelSchema.form.fields.setObjects(fieldFragments);
				}
			}

		} catch (error) {
			this.attachmentPlaceholderList = [];
			if (error?.errors?.length) {
				this.placeholderError = error.errors;
				if (this.placeholderError?.[0]?.code === 'invalid_docx') {
					this.isInvalidFileUploaded = true;
				} else {
					this.showPlaceholderErrorModal = this.placeholderError.some(err => PLACEHOLDER_ERROR_CODES.includes(err.code));
				}
			} else {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
		} finally {
			const hasPlaceholders = !!this.attachmentPlaceholderList.length;
			set(this.tabs.objectAt(1), 'disabled', !hasPlaceholders || !this.pdfAttachmentUrl);
			this.disableSubmit = !this.pdfAttachmentUrl;
		}
	}).drop()) extractPlaceholderFromTemplate;

	get modelSchema() {
		return this.args.model;
	}

	get stickyTop() {
		return getStickyTopOffset(64);
	}

	get personalisedHeaderClass() {
		// If the sticky header offset is greater than 100, assume a personalized banner is shown and adjust layout accordingly.
		return this.stickyTop > 100 ? 'include-header' : '';
	}

	get pageTitle() {
		const isEdit = this.args.page === 'edit';
		const key = isEdit ? 'edit_template' : 'create_template';
		return this.intl.t(`fs.module_admin.document_templates.${key}`);
	}

    get breadcrumbs() {
		return  [
			{
			    title: this.intl.t("fs.module_admin.document_templates.page_title"),
			    testId: 'document-templates-title',
			    linkToPjax: {
			        transitionTo: {
				    name: "admin.document-templates.index"
				}}
			},
			{
				title: this.pageTitle,
				testId: "document-template-form"
			}
		];
    }

	get descriptionLength() {
		return this.modelSchema.description?.length || 0;
	}

	get isDescriptionLimitExceeded() {
		return this.modelSchema.description && this.modelSchema.description.length > this.descriptionMaxCharacters;
	}

	get canShowPlaceholders() {
		return this.validAttachment;
	}

	get canShowPlaceholderLoader() {
		return this.extractPlaceholderFromTemplate.isRunning;
	}

	get hasNoPlaceholder() {
		return this.validAttachment && !this.attachmentPlaceholderList.length && !this.extractPlaceholderFromTemplate.isRunning;
	}

	get additionalPlaceholders() {
		const additionalPlaceholderCount = this.attachmentPlaceholderList.length - this.maxPlaceholdersLimit;
		return Math.max(0, additionalPlaceholderCount);
	}

	get hasPlaceholderErrorInAttachment() {
		// when this.showPlaceholderErrorModal is true, show error in modal instead of showing error inline
		return (this.additionalPlaceholders || this.isInvalidFileUploaded || this.hasNoPlaceholder) && !this.showPlaceholderErrorModal;
	}

	get attachmentClasses() {
		let classes = [];
		if (this.attachments.length) {
		  classes.push('document-template-attachment');
		}
		if (!this.allowAttachmentDownload) {
		  classes.push('disable-download');
		}
		if(this.hasPlaceholderErrorInAttachment) {
			classes.push('attachment-placeholder-error');
		}
		return classes.join(' ');
	}

	get isEsignTabSelected() {
		return this.selectedTab.name === 'esign';
	}

	get showFormActionButtons() {
		return !this.isEsignTabSelected;
	}

	get isEditPage() {
		return this.args.page === 'edit';
	}

	get pdfAttachmentUrl() {
		return this.pdfAttachment?.attachment_url;
	}

	get isPdfAttachmentLoading() {
		return (this.isPreviewLoading || this.getPdfAttachmentData.isRunning);
	}

	get allPlaceholders() {
		return Object.values(this.allPlaceholdersMap || {});
	}

	get placeholderFields() {
		return this.modelSchema.form?.fields || A([]);
	}

	get dropdownFieldsWithoutChoices() {
		return this.placeholderFields.filter(field => field.type === PLACEHOLDER_DATA_TYPES.DROPDOWN && (!field.choices || !field.choices.length));
	}

	get hasDropdownChoicesError() {
		return this.documentTemplates.isDocListViewEnabled && this.dropdownFieldsWithoutChoices.length > 0;
	}

	getFieldFragments() {
		return this.attachmentPlaceholderList.map(placeholder => {
			let phLabel = this.getPlaceholderLabel(placeholder); // Keep the label without curly braces '{{' and '}}'
			const field = this.alreadySavedPlaceholderFields.find(field => field.label === phLabel);
			if(field) {
				return {
					label: phLabel,
					type: field.type,
					required: field.required,
					_id: field._id,
					choices: [...field.choices],
					field_options: { ...field.field_options }
				};
			} else {
				return {
					label: phLabel,
					type: '',
					required: true,
				};
			}
		});
	}

	getValidAttachments() {
		return this.attachments
		.filter((file) => !file.limitError && file.id)
		.map((file) => this.store.peekRecord('itilAttachment', file.id));
	}

	@task(function *() {
		try {
			const { placeholdersConfig, allPlaceholdersMap } = yield this.documentTemplates.getPlaceholders.perform();
			this.placeholdersConfig = placeholdersConfig;
			this.allPlaceholdersMap = allPlaceholdersMap;
		} catch (error) {
			handleException({
				errors: error.errors || [],
				fallbackLocaleKey: 'fs.errors.something_went_wrong',
				flashMessages: this.flashMessages,
				intl: this.intl
			});
		}

	}).drop() getPlaceholdersConfig;

	getPlaceholderLabel(placeholder) {
		return placeholder.replace(/^\{\{|\}\}$/g, '');
	}

	@action
	onUploadDocumentSectionInsert() {
		hookDynamicBannerBasedCalc([{
			el: document.querySelector('.templates-form-page .step-1-container'),
			setElmCustomProperty: 'height',
			heightCalcUnit: 'vh',
			additionalTopSpacing: headerAndTabContainerHeight()
		}]);
	}

	@action
	updateSignatureList(signatureList) {
		this.signatureList = signatureList;
	}

	@action
	onTabSelect(tab) {
		this.selectedTab = tab;
	}

	@action
	update(model, property, value) {
		set(this.modelSchema, property, value);
	}

	@action
	cancelForm() {
		this.modelSchema.rollbackAttributes && this.modelSchema.rollbackAttributes();
		this.router.transitionTo('admin.document-templates.index');
	}

	@action
	onFileSelected(selectedFiles) {
		this.attachments.pushObjects(selectedFiles);
		this.isAttaching = (this.attachments.filterBy('uploadOnProgress', true)?.length > 0);
		set(this.attachmentFieldState, 'inValid', false);
		this.modelSchema.send('becomeDirty')
	}

	@action
	skipAttachmentDeletionFromDB(attachmentId) {
		return this.attachments && A(this.attachments).findBy('id', attachmentId);
	}

	@action
	deleteAttachment(targetFile, confirmDelete = false) {
		if (confirmDelete || this.args.page !== 'edit') {
			this.attachments.removeObject(targetFile);
			this.attachmentPlaceholderList = [];
			this.validAttachment = null;
			this.pdfAttachment = null;
			this.extractPlaceholderFromTemplate.cancelAll();
			this.getPdfAttachmentData.cancelAll();
			set(this.attachmentFieldState, 'inValid', false);
			this.attachmentToDelete = null;
			this.showDeleteConfirmation = false;
			this.signatureList = A([]);
			this.isInvalidFileUploaded = false;
			set(this.tabs.objectAt(1), 'disabled', true);
			if(this.documentTemplates.isDocListViewEnabled) {
				// Use setObjects([]) instead of clear() to ensure proper array replacement
				this.modelSchema.form.fields.setObjects([]);
				this.store.unloadAll('fragments/document-template-form/field');
			}
		} else {
			this.attachmentToDelete = targetFile;
			this.showDeleteConfirmation = true;
		}
	}

	removeSelectedAttachment() {
		// this.attachments.removeObject() works by object reference, so we need to find the attachment by ID first, then pass that object to remove,
		// because for existing attachment, it was of attachment model type, for newly added attachment it was of file type
		const attachmentToDelete = this.attachments.findBy('id', this.validAttachment.id);
		this.deleteAttachment(attachmentToDelete, true);
	}

	@action
	onPlaceholderErrorConfirm() {
		this.showPlaceholderErrorModal = false;
		this.removeSelectedAttachment();
	}

	@action
	onPlaceholderOrSignatureChangeConfirm(markServiceItemAsDraft) {
		this.documentTemplateMeta = {
			mark_service_items_as_draft: markServiceItemAsDraft
		};
		this.showPlaceholderOrSignatureChangeModal = false;
		this.saveTemplate.perform();
	}

	@action
	onPlaceholderOrSignatureChangeCancel() {
		this.showPlaceholderOrSignatureChangeModal = false;
		// Save/Update button will be disabled during modal validation, we need to reset it on popup cancel
		this.disableSubmit = false;
	}

	@action
	cancelDeleteAttachment() {
		this.attachmentToDelete = null;
		this.showDeleteConfirmation = false;
	}

	@action
	onFileUpdate() {
		this.isAttaching = (this.attachments.filterBy('uploadOnProgress', true)?.length > 0);
	}

	@action
	onUpdate() {
		this.isAttaching = false;
		// We show the preview and placeholders after attaching
		let validAttachments = this.getValidAttachments();
		validAttachments = A([...validAttachments]);
		if (validAttachments.length > 0) {
			this.disableSubmit = true;
			this.validAttachment = validAttachments.firstObject;
			this.extractPlaceholderFromTemplate.perform();
			this.getPdfAttachmentData.perform();
			this.isPreviewLoading = true;
			set(this.attachmentFieldState, 'inValid', false);
			this.allowAttachmentDownload = false;
		}
	}

	@action
	setSelectedEsignProvider(provider) {
		this.selectedEsignProvider = provider;
	}

	@action
	validateStoragePath() {
		if (!this.modelSchema.storageAppId) {
			this.storageConfigurationError = '';
			return; // no need to validate if storage app is not selected
		}
		const storagePath = (this.modelSchema?.storageConfig?.storage_path || "").trim();
		if (!storagePath) {
			this.storageConfigurationError = this.intl.t('fs.validation.required');
			return;
		}

		const unsupportedPlaceholders = getUnsupportedPlaceholdersInStoragePath(storagePath, this.allPlaceholdersMap);

		if (unsupportedPlaceholders.length) {
			this.storageConfigurationError = htmlSafe(this.intl.t('fs.module_admin.document_templates.storage_configuration.unsupported_placeholders'));
			return;
		}

		const invalidChars = getInvalidCharactersInStoragePath(storagePath, this.intl);
		this.storageConfigurationError = invalidChars.length ? htmlSafe(this.intl.t("fs.module_admin.document_templates.storage_configuration.invalid_storage_path_error", { characters: `(${invalidChars.join(", ")})` }))  : "";
	}

	@action
	onProceedWithoutDataType() {
		this.showDataTypeNotSelectedWarningModal = false;
		this.placeholderFields.forEach(field => {
			if(!isPresent(field.type)) {
				field.type = DEFAULT_FIELD_TYPE;
			}
		});
		this.validateAndSaveTemplate.perform();
	}

	@action
	onCancelWithoutDataType() {
		this.showDataTypeNotSelectedWarningModal = false;
		// Create/update button will be disabled during modal validation, we need to reset it on popup cancel
		this.disableSubmit = false;
	}

	@task(function* (templateId) {
		try {
			const pdfAttachment = yield this.documentTemplates.getPdfAttachment.perform(this.validAttachment.id, templateId);
			this.pdfAttachment = pdfAttachment;
			this.modelSchema.setProperties({
				'pdfAttachment': pdfAttachment
			});
			set(this.tabs.objectAt(1), 'disabled', (!this.attachmentPlaceholderList.length || !this.pdfAttachment?.attachment_url));
		} catch (e) {
			console.error(e);
			if(e.code !== 'invalid_file') {
				handleException({
					errors: e.errors || [],
					fallbackLocaleKey: 'fs.errors.something_went_wrong',
					flashMessages: this.flashMessages,
					intl: this.intl
				});
			}
		} finally {
			this.disableSubmit = false;
		}
	}).drop()
	getPdfAttachmentData;

	shouldShowDataTypeNotSelectedWarningModal() {
		return this.placeholderFields.any(field => !field.type);
	}

	shouldShowPlaceholderOrSignatureChangeModal() {
		if (!(this.isEditPage && this.modelSchema?.srLinked)) {
			return false;
		}

		const oldPlaceholders = this.modelSchema.placeholders || [];
		const newPlaceholders = this.attachmentPlaceholderList;

		if(this.isChangeInArrayData(oldPlaceholders, newPlaceholders)) {
			return true;
		}

		const oldSignNames = (this.modelSchema.signatureInfo ?? []).map(s => s.name);
		const newSignNames = (this.signatureList ?? []).map(s => s.name);

		return this.isChangeInArrayData(oldSignNames, newSignNames);
	}

	isChangeInArrayData(oldData, newData) {
		return oldData.length !== newData.length || oldData.some(item => !newData.includes(item));
	}

	scrollToFirstDropdownError() {
		// Wait for the DOM to reflect the latest error state before focusing or scrolling to the first error field.
		run.later(() => {
			const tableElement = document.querySelector('#doc-temp-placeholder-section #placeholder-fields-list');
			if (tableElement) {
				// Find the first row with dropdown-choices-error-message class
				const errorCell = tableElement.querySelector('.dropdown-choices-error-message');
				if (errorCell) {
					const errorRow = errorCell.closest('tr');
					if (errorRow) {
						errorRow.scrollIntoView({ behavior: 'smooth' });
					}
				}
			}
		}, 100);
	}

	areMainRequiredFieldsInvalid() {
		const { validations } = this.modelSchema || {};
		return !validations?.isValid || this.isDescriptionLimitExceeded || this.attachmentFieldState.inValid || this.hasPlaceholderErrorInAttachment;
	}

	// Centralized tab validation logic
	tabValidationMap = {
		form: {
			isInValid: () => {
				return this.areMainRequiredFieldsInvalid() || this.hasDropdownChoicesError;
			},
			onError: () => {
				// Show dropdown choices error state
				if (this.hasDropdownChoicesError) {
					this.showDropdownChoicesErrorOnFields = true;
				}

				if (this.areMainRequiredFieldsInvalid()) {
					if (!this.isDescriptionLimitExceeded && !this.hasPlaceholderErrorInAttachment) {
						this.flashMessages.danger(this.intl.t('fs.module_admin.document_templates.mandatory_fields'));
						document
							.querySelector('[name="document-template[name]"]')
							?.scrollIntoView({ behavior: 'smooth' });
						window.scrollTo({ top: 0, behavior: 'smooth' });
					}
				} else if (this.hasDropdownChoicesError) {
					// Only scroll to dropdown error if there are no main required field errors
					this.scrollToFirstDropdownError();
				}
			},
		},

		esign: {
			isInValid: () => this.selectedEsignProvider?.isDisabled,
		},

		storage_configuration: {
			isInValid: () => {
				this.validateStoragePath();
				return !!this.storageConfigurationError;
			},
			onError: () => {
				if (!this.modelSchema?.storageConfig?.storage_path.trim()) {
					this.flashMessages.danger(this.intl.t('fs.module_admin.document_templates.mandatory_fields'));
				}
			},
		},
	};

	@task(function* () {
		this.disableSubmit = true;
		this.showDropdownChoicesErrorOnFields = false;
		this.showDataTypeNotSelectedErrorOnFields = false;

		const { validations } = yield this.modelSchema.validate();

		const validAttachments = this.getValidAttachments();

		// Set the attachment data to the document-template model if there are placeholders
		if (this.attachmentPlaceholderList?.length && validations.isValid) {
			this.modelSchema.set('attachments', validAttachments);
		}
		// mark attachment field as invalid if there is no valid attachment
		if (!validAttachments.length) {
			set(this.attachmentFieldState, 'inValid', true);
		}

		const currentTabName = this.selectedTab.name;

		// --- 1 Validate current tab first ---
		const currentValidator = this.tabValidationMap[currentTabName];
		if (currentValidator && currentValidator.isInValid()) {
			this.disableSubmit = false;
			currentValidator.onError?.();
			return;
		}

		// --- 2 Validate other tabs next ---
		for (const tab of this.tabs) {
			const tabName = tab.name;
			if (tabName === currentTabName) {
				continue; // Skip already validated current tab
			}

			const validator = this.tabValidationMap[tabName];
			if (validator && validator.isInValid()) {
				this.selectedTab = tab;
				this.disableSubmit = false;
				validator.onError?.();
				return;
			}
		}

		// --- 3 Final save or modal ---
		if (this.documentTemplates.isDocListViewEnabled && this.shouldShowDataTypeNotSelectedWarningModal()) {
			this.showDataTypeNotSelectedWarningModal = true;
			// Show error styles for placeholder fields that are missing a data type selection
			this.showDataTypeNotSelectedErrorOnFields = true;
		} else if (this.shouldShowPlaceholderOrSignatureChangeModal()) {
			this.showPlaceholderOrSignatureChangeModal = true;
		} else {
			this.saveTemplate.perform();
		}
	}).drop()
	validateAndSaveTemplate;

	@task(function* () {
		this.modelSchema.set('signatureInfo', this.signatureList);

		yield this.modelSchema.save({ adapterOptions: this.documentTemplateMeta })
			.then(() => {
				this.disableSubmit = false;
				const translationKey = (this.args.page === 'edit') ? 'edit_template_success' : 'new_template_success';
				this.router.transitionTo('admin.document-templates.index');
				this.flashMessages.success(this.intl.t(`fs.module_admin.document_templates.${translationKey}`));
			})
			.catch(e => {
				this.disableSubmit = false;
				handleException({
					errors: e.errors || [],
					fallbackLocaleKey: 'fs.errors.something_went_wrong_contact_support',
					flashMessages: this.flashMessages,
					intl: this.intl,
					handleMessage: ["name", "storage_path"]
				});
			});
	}).drop()
	saveTemplate;

	@action
	addDescription() {
		this.showDescription = true;
	}

	@action
	afterPdfLoaded() {
		this.isPreviewLoading = false;
	}

	@action
	onDeleteDocumentsOnTicketDeleteChange(e) {
		this.modelSchema.deleteDocumentsOnTicketDelete = e.target.checked;
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.modelSchema && this.modelSchema.rollbackAttributes();
	}
}
