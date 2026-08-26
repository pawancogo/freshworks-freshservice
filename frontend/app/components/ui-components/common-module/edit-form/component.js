import Component from '@glimmer/component';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { set, action } from '@ember/object';
import { A } from '@ember/array';
import { inject as service } from '@ember/service';
import { buildValidations } from 'ember-cp-validations';
import { sendEvent } from '@ember/object/events';
import { run } from '@ember/runloop';
import { getOwner } from '@ember/application';

import { EVENT_INSERT_CANNED_RESPONSE, TICKETS, REQUESTER_ID, DESCRIPTION } from 'freshservice/constants/common/edit-form';
import { EDIT_FORM_FROALA_ID } from 'freshservice/constants/tickets/edit-form';
import { COMMON_FIELDS_VALIDATORS } from 'freshservice/constants/common/validator';
import { LIFECYCLE_SUPPORTED_MODULES, LC_ATTACHMENT_STATE } from 'freshservice/constants/lifecycle-handler';

import { focusOnErrorField } from 'freshservice/utils/form-field-utils/common';
import populateValidations from 'freshservice/utils/populate-validations';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { handleTicketFormSubmitFailure } from 'freshservice/utils/ticket-details-util';

/**
 * @class UiComponentsCommonModuleEditFormComponent
 * @extends Component
 * @description This component is used to render the edit form for the modules.
 *
 * NOTE:
 *  - Email Notifications font customizable modules as per Admin settings (Admin > Email Notifications > Default Font dropdown) :
 * 			[ Tickets, Problems, Changes, Releases, Assets, Contracts, Projects, Tasks , Purchase Orders ]
 *  - This EditForm Component has `wrapFont` ENABLED BY DEFAULT in Froala fieldOptions, to support the above. !!!
 * 	- Currently, used for TPCR
 *  - Exercise caution when using this component for other modules not in the above list !!!
 */
export default class UiComponentsCommonModuleEditFormComponent extends Component {
	@service intl;
	@service store;
	@service router;
	@service flashMessages;
	@service currentAccount;
	@service currentTheme;
	@service entityAssociations;
	@service('module-fields') moduleFieldsService;
	@service('keyboard-shortcuts.ctrl-enter') ctrlEnterService;

	@tracked formSchema = {};
	@tracked cloudFiles = A([]);
	@tracked cloudAttachments = A([]);
	@tracked attachments = A([]); 						// To send to attachment component
	@tracked latestAttachments = A([]); 			// To track and send to BE api
	@tracked sharedAttachments = A([]);
	@tracked editErrors = false;
	@tracked attachmentUploaded = true;
	@tracked showCreateRequesterModal = false;

	modelObject = this.args.modelObject;
	modelType = this.args.modelType || TICKETS;
	modelTitle = this.args.modelTitle;
	moduleConfig = this.args.config;
	module = this.moduleConfig?.module;
	editFormFields = this.args.editFormFields;
	defaultValidationsJson = this.args.validationsJson;
	hasLifeCycleSupport = LIFECYCLE_SUPPORTED_MODULES.includes(this.module);
	moduleService = null;

	constructor() {
		super(...arguments);

		this.moduleService = getOwner(this).lookup(`service:${this.moduleConfig.modulePlural}`);

		if(this.modelObject) {
			if(this.modelObject.cloudFiles) {
				this.cloudFiles = this.modelObject.cloudFiles.toArray();
			}
			if(this.modelObject.attachments) {
				this.attachments = this.modelObject.attachments.toArray();

				// Initial state update is needed on `latestAttachments` as the user may try to update the form
				// without touching attachments and any BR rule that mandates attachments, should not block the submit accidentally
				// since this array will be empty in that case.
				this.latestAttachments = this.modelObject.attachments.toArray();
			}
			// cloudAttachments is only used for sending cloud files, so it is reset before each edit
			if(this.cloudAttachments) {
				this.cloudAttachments = A([]);
			}
		}

		let descField = this.editFormFields.find((f) => f.name === DESCRIPTION);
		if (descField) {
			let extraOptions;

			// Ticket module - Set Froala options for Insert-Canned-Response & wrapFont events
			if (this.modelType === TICKETS) {
				extraOptions = {
					customEventsArray: [
						{
							event: EVENT_INSERT_CANNED_RESPONSE,
							callback: this.insertCannedResponseContent.bind(this)
						},
						{ event: 'wrapFont', callback: null } 			// <-- Enforce Email notification font customization
					],
					backButtonText: 'fs.common.back_to_edit_description',
					replaceWithSpanForPaste: true
				};
			} else {

				// PCR module - Set Froala options for wrapFont event
				extraOptions = {
					customEventsArray: [
						{ event: 'wrapFont', callback: null } 			// <-- Enforce Email notification font customization
					]
				};
			}

			set(descField, 'fieldOptions', {
				...descField.fieldOptions,
				...extraOptions
			});
		}

		// FormSchema for the side modal.
		this.formSchema = {
			name: `edit-${this.modelType}-form`,
			formOptions: { class: 'ember-form' },
			fields: this.editFormFields
		};

		// apply when model opens
		this.executeBRonEditModal();

		if (this.hasLifeCycleSupport && this.modelObject?.lifecycleHandler) {
			this.executeLifecycleOnEditModal();
		}

		//enable add requester hint for requesterId
		this.args.hintConfig?.requesterId && this.enableRequesterHint();
	}

	get brAttachmentState(){
		return this.modelObject.brFieldStates?.attachment_ids;
	}

	// Disabling description via CLC should remove delete, download options from attachments and hide Attach files button
	// Attach files button - Hide
	// Attachments - remove delete, download options
	get attachmentFieldState() {
		if (this.hasLifeCycleSupport && this.moduleService?.isDescLockedByCLC) {
			return LC_ATTACHMENT_STATE;
		}
		return this.brAttachmentState;
	}

	get fieldUpdated() {
		return this.args.fieldUpdated;
	}

	get disableUpdate() {
		return !this.modelObject?.hasDirtyAttributes || this.fieldUpdated ||
			this.dispatchAction.isRunning || this.attachments?.isAny('taskInstance.isRunning');
	}

	executeBRonEditModal() {
		this.modelObject?.brExecutor?.execute(this.editFormFields, this.modelObject);
	}

	executeLifecycleOnEditModal() {
		this.modelObject.lifecycleHandler.lockFieldsForEditForm(this.formSchema, this.modelObject);
		this.modelObject.lifecycleHandler.mandateFieldsForEditForm(this.formSchema, this.modelObject);
	}

	@action
	enableRequesterHint() {
		if(this.args.showAddRequesterLink) {
			let requesterField = this.formSchema.fields.filter(({ name }) => name === REQUESTER_ID)?.[0];
			requesterField && this.args.requesterCreateable && (set(requesterField, 'hint', {
				callback: () => this.showCreateRequesterModal = true
			}));
		}
	}

	setValidations() {
		let validationsJSON = populateValidations(this.formSchema.fields, {
			camelize: true,
			customValidator: COMMON_FIELDS_VALIDATORS,
			disableCamelizeForCustomFields: true
		});

		if(this.defaultValidationsJson) {
			validationsJSON = { ...validationsJSON, ...this.defaultValidationsJson };
		}

		let validations = buildValidations(validationsJSON);
		this.modelObject.reopen(validations);
	}

	handleUpdateError(errorResponse) {
		// reset modelObject - otherwise, if property fields are updated followed by edit form failure,
		// edit field data will also be sent along with property field data for update call.
		this.modelObject.rollbackAttributes();
		handleTicketFormSubmitFailure({
			flashMessages: this.flashMessages,
			intl: this.intl,
			errorResponse,
			statusName: this.modelObject.statusName.toLowerCase(),
			formFieldsHash: this.moduleFieldsService[`${this.module}FormFieldHash`],
			closureRuleNavigation: this.args.closureRuleNavigation,
			moduleName: this.module,
			dynamicNFSFields: this.moduleService?.dynamicNFSFields?.fields
		});
		this.args.toggleEditModal?.();
	}

	handleUpdateSuccess() {
		this.args.toggleEditModal?.();
		this.args.afterEditCb?.();
		this.flashMessages.success(this.intl.t(this.frameModulePath('fs.', '.details.update_success')));
		this.executeBRonPropertyForm();
		this.entityAssociations.reset(this.args?.config?.module);
	}

	frameModulePath(before, after) {
		return `${before}${this.modelType}${after}`;
	}

	executeBRonPropertyForm(){
		if(this.modelObject?.brExecutor){
			this.modelObject.brExecutor.services.currentEntity = deepCloneNestedObject(this.modelObject);
			this.modelObject.brExecutor.execute(this.modelObject.brExecutor.formSchema, this.modelObject);
			this.args.afterBRExecuteCb?.();
		}
	}

	setModelAttachments(modelObject) {
		if (this.cloudAttachments) {
			modelObject.cloudAttachments = this.cloudAttachments.map(file => file.serialize());
		}
		if (this.latestAttachments) {
			const validAttachments = this.latestAttachments.filter((file) => !file.limitError && file.id);
			modelObject.attachments = validAttachments;
		}
		if (this.sharedAttachments) {
			const validSharedAttachments = this.sharedAttachments.filter((attachment) => !attachment.limitError);
			modelObject.sharedAttachmentIds = validSharedAttachments?.map((attachment) => +attachment.id);
		}
	}

	initCtrlEnterService() {
		this.ctrlEnterService.initialize({
			container: `.${this.modelType}-edit-form-container`,
			submitBtnSelector: `.${this.modelType}-edit-form-container button[type="submit"]`
		});
	}

	@task(function* (modelObject) {

		//It trigger the event which helps us to wrap editor content
		let froalaEditorElementById = document.getElementById(EDIT_FORM_FROALA_ID);
		sendEvent(froalaEditorElementById, 'wrapFont');

		// To nullify textarea field's value case
		if(modelObject.description && modelObject.description.string == ''){
			modelObject.description = '';
		}

		// perform validation on model on every update trigger.
		this.setValidations();

		// set attachments to modelObject.
		this.setModelAttachments(modelObject);

		let { validations } = yield modelObject.validate();
		let areNonModelSchemaFieldsValid = true;

		if(modelObject.brExecutor) {
			modelObject.brExecutor.areNonModelSchemaFieldsValid(modelObject);
			areNonModelSchemaFieldsValid = !this.brAttachmentState.inValid;
		}
		if (validations.isValid && modelObject.hasDirtyAttributes && areNonModelSchemaFieldsValid) {
			let isDepartmentChanged = Object.keys(modelObject.changedAttributes())?.includes('departmentId');

			// set BR field states
			modelObject.brExecutor?.setFieldStates(modelObject);

			modelObject.hasErrors = false;

			//to transform particular field
			this.args.transformFieldData?.(modelObject);

			yield modelObject.save({ adapterOptions: { isEditForm: true } })
				.then(this.handleUpdateSuccess.bind(this))
				.catch(this.handleUpdateError.bind(this));
			this.args.afterEditFormClose?.( { isDepartmentChanged } );
		} else {
			modelObject.hasErrors = true;
			this.editErrors = true;
			run.later(() => focusOnErrorField());
		}
	}) dispatchAction;

	@action
	editCloseCb() {
		// reset modelObject
		this.modelObject.rollbackAttributes();
		this.executeBRonPropertyForm();
		document.querySelector(`[data-test-id='btn-edit-${this.modelType}']`)?.focus();
		this.args.afterEditFormClose?.({});
	}

	@action
	insertCannedResponseContent(froalaEditor, selectedCannedResponse) {
		if (froalaEditor?.editor) {
			const themedCannedResponseContent = this.currentTheme.getThemedContent(selectedCannedResponse.contentHtml);
			froalaEditor.editor.html.insert(themedCannedResponseContent);

			/* model schema update */
			const froalaContent = froalaEditor.editor.html.get();
			froalaEditor.args.object['description'] = this.currentTheme.getLightThemeContent(froalaContent);
			selectedCannedResponse.attachments.forEach((attachment) => {
				if (!this.sharedAttachments.includes(attachment)) {
					A(this.sharedAttachments).pushObject(attachment);
				}
			});

			froalaEditor.editor.events.focus();
			this.fieldUpdated && this.args.updateFormFieldChange?.();
		}
	}

	@action
	formFieldChange(object, propertyName, value) {
		if(this.fieldUpdated && object[propertyName] !== value) {
			this.args.updateFormFieldChange?.();
		}

		// invoke the callback hook to update respective model with custom logics.
		this.args.modelFieldChange?.(object, propertyName, value);
	}

	@action
	updateAttachments(fileIds, _actionType, totalFileCount) {
		let files = this.store.peekAll('attachment').filter(file => fileIds.includes(file.id));
		// Can't set to model, as it will get added as association,
		// attachments gets added to model upon update action only.
		this.latestAttachments = files;

		if (totalFileCount === fileIds.length) {
			this.attachmentUploaded = true;
			this.modelObject.send('becomeDirty');
			this.fieldUpdated && this.args.updateFormFieldChange?.();
		}
	}

	@action
	onFileSelected(selectedFiles) {
		selectedFiles.map((file) => {
			A(this.attachments).pushObject(file);
			A(this.latestAttachments).pushObject(file);
		});

		if(this.modelObject.brFieldStates?.attachment_ids?.inValid) {
			set(this.modelObject.brFieldStates?.attachment_ids, 'inValid', false);
		}
	}

	@action
	onCloudFileSelected(cloudFile) {
		A(this.cloudFiles).pushObject(cloudFile);
		A(this.cloudAttachments).pushObject(cloudFile);
		this.modelObject.send('becomeDirty');
		this.fieldUpdated && this.args.updateFormFieldChange?.();
	}

	@action
	deleteCloudFile(targetFile){
		this.cloudFiles.removeObject(targetFile);
		this.cloudAttachments.removeObject(targetFile);
		targetFile.unloadRecord();
	}

	@action
	deleteAttachment(targetFile) {
		this.attachments.removeObject(targetFile);
		this.latestAttachments = A(this.latestAttachments.filter((attachment) => (attachment.id && attachment.id !== targetFile.id)));
	}

	@action
	deleteSharedFile(targetFile) {
		this.sharedAttachments.removeObject(targetFile);
	}

	@action
	isAttachmentUploaded(value) {
		this.attachmentUploaded = value;
	}

	@action
	handleNewAddSearchRequest(requestObj) {
		this.args.handleAddNewSearchRequest(requestObj);
		this.fieldUpdated && this.args.updateFormFieldChange?.();
		this.showCreateRequesterModal = false;
	}

	@action
	closeRequesterSideModal() {
		this.showCreateRequesterModal = false;
	}

	@action
	onFocusIn() {
		this.initCtrlEnterService();
	}

	willDestroy() {
		super.willDestroy(...arguments);

		this.ctrlEnterService.unInitialize();
	}
}
