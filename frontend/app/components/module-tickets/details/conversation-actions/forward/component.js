import Component from '@glimmer/component';
import AtMention from 'freshservice/Class/at-mention';

import { inject as service } from "@ember/service";
import { reads } from 'macro-decorators';
import { action, set } from '@ember/object';
import { A } from '@ember/array';
import { task } from 'ember-concurrency';
import { tracked } from "@glimmer/tracking";
import { isEmpty, isPresent } from '@ember/utils';
import { sendEvent } from '@ember/object/events';
import { run } from '@ember/runloop';
import { validator, buildValidations } from 'ember-cp-validations';
import { onAtMentionAdded, onGroupExpand, onAtMentionRemoved } from 'freshservice/utils/tcpr/conversation-at-mention';
import { EVENT_INSERT_SIGNATURE,
	EVENT_INSERT_QUOTED_TEXT,
	EMPTY_PLACEHOLDER,
	EDITOR_FIELD_SELECTOR,
	FREDDY_SUMMARY_CONVO_TYPE,
	EMAILS_LIMIT
} from 'freshservice/constants/tickets/conversation';
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';
import { handleTicketFormSubmitFailure } from 'freshservice/utils/ticket-details-util';
import { saveAndRestoreCursorPosition } from 'freshservice/utils/froala-util';

const FROALA_EDITOR_UNIQE_ID_PREFIX = 'forward-conversation-froala-editor';
const FORWARD_EDITOR_ID_PREFIX = ".ticket-forward-editor-";
const MKP_TO_CC_BCC_FIELDS = ['ccEmails', 'bccEmails', 'toEmails'];
export default class ModuleTicketsDetailsConversationActionsForwardComponent extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service announcer;
	@service agentsGroups;
	@service flashMessages;
	@service currentAccount;
	@service currentUser;
	@service conversation;
	@service marketplaceAdapter;
	@service('keyboard-shortcuts.ticket-details') ticketDetailsShortcutsService;
	@service('keyboard-shortcuts.ctrl-enter') ctrlEnterService;
	@service currentTheme;
	@reads('currentTheme.isDarkTheme') isDarkTheme;

	@tracked editErrors = false;
	@tracked isSubmitInProgress = false;
	@tracked attachmentUploaded = true;
	@tracked fromOptions = [];
	@tracked selectedFromOption = null;
	@tracked showCannedResponse = false;
	@tracked showInsertSolutionModal = false;
	@tracked sharedAttachments = A([]);
	@tracked attachments = A([]);
	@tracked cloudFiles = A([]);
	@tracked parentCloudFiles = A([]);
	@tracked parentAttachments = A([]);
	@tracked forwardTemplateData = "";
	@tracked showCc =  false;
	@tracked showBcc = false;
	@tracked emailConfigs = A([]);
	@tracked parentEntity = null;
	@tracked froalaEditorInstance;
	@tracked setFromExternalAction;
	@tracked allowDragAndDrop = false;
	@tracked updateCCFieldOnAtMention = false;
	@tracked isCcAddedViaMention = false;

	ticketModel = this.args.ticketModel;
	atMention = null;

	get froalaFieldOptions(){
		return this.conversation.froalaFieldOptions(this.forwardModel, this.parentEntity.id, 'forward', this.forwardEditorElementId, null, this.fromConversationCard, this.onFroalaEditorFocus);
	}

	get hasCc() {
		return (this.showCc || (this.forwardModel.ccEmails && this.forwardModel.ccEmails.length));
	}

	get hasBcc() {
		return (this.showBcc || (this.forwardModel.bccEmails && this.forwardModel.bccEmails.length));
	}

	get showCcBtn() {
		return !this.hideCcFromMkp && !this.hasCc;
	}

	get showBccBtn() {
		return !this.hideBccFromMkp && !this.hasBcc;
	}

	get showCcField() {
		return !this.hideCcFromMkp && this.hasCc;
	}

	get showBccField() {
		return !this.hideBccFromMkp && this.hasBcc;
	}
	get toEmailsLimitReached() {
		return this.forwardModel.toEmails?.length > EMAILS_LIMIT;
	}
	get ccEmailsLimitReached() {
		return this.forwardModel.ccEmails?.length > EMAILS_LIMIT;
	}
	get bccEmailsLimitReached() {
		return this.forwardModel.bccEmails?.length > EMAILS_LIMIT;
	}

	get emailsLimitReached() {
		return this.toEmailsLimitReached || this.ccEmailsLimitReached || this.bccEmailsLimitReached;
	}
	get enableForward() {
		return this.forwardModel.body &&
		(this.forwardModel.body !== "" && this.forwardModel.body.string !== "") &&
		this.attachmentUploaded && !this.emailsLimitReached
	}

	get convoEditorExternalData() {
		return this.args.convoEditorExternalDataHash;
	}

	get froalaEditorElementById() {
		let elementId = `${FROALA_EDITOR_UNIQE_ID_PREFIX}-${this.parentEntity.id}`;
		return document.getElementById(elementId);
	}

	get forwardEditorElementId() {
		return `${FORWARD_EDITOR_ID_PREFIX}${this.args.uniqueId}`;
	}

	get fromConversationCard() {
		return this.args.fromConversationCard;
	}

	get disableFromField() {
		return (this.marketplaceAdapter.interfaceFormProperties.ticket['forward-fromEmail-editable'] == false)
	}

	get hideCcFromMkp() {
		return this.marketplaceAdapter.interfaceFormProperties.ticket['forward-ccEmails-hidden'];
	}

	get hideBccFromMkp() {
		return this.marketplaceAdapter.interfaceFormProperties.ticket['forward-bccEmails-hidden'];
	}

	// private notes and forwards
	get isPrivateNoteForward() {
		return this.fromConversationCard && this.args.conversation?.private;
	}

	get updateCCFieldFromExternalAction() {
		return this.setFromExternalAction || this.updateCCFieldOnAtMention;
	}

	get isSolutionsQuickPreviewEnabled() {
		return this.currentAccount.hasTempFeature('mee_solutions_preview');
	}

	constructor() {
		super(...arguments);

		this.forwardModel = this.args.forwardModel;
		this.parentEntity = this.fromConversationCard ? this.args.conversation : this.ticketModel;

		this.emailConfigs = this.store.peekAll('emailConfig');
		// Incase of non esm accounts we load all email configs at once, whereas for esm we only load specific ws's email config
		if (this.currentAccount.isMultiWorkspaceMode) {
			this.getEmailConfigs.perform();
		} else {
			if (this.emailConfigs.length) {
				this.generateFromOptions();
			}
			else {
				this.getEmailConfigs.perform();
			}
		}

		if (this.isPrivateNoteForward) {
			this.getPvtNoteForwardTemplate.perform();
		}
		else if (this.fromConversationCard) {
			this.getNoteForwardTemplate.perform();
		}
		else {
			this.getForwardTemplate.perform();
		}

		this.setValidations();

		this.marketplaceAdapter.on(MarketplaceConstants.emitableEvents.setValue, this, this.setMarketplaceValue);

		this.bindKeyboardShortcutsContext();
	}

	bindKeyboardShortcutsContext() {
		this.ticketDetailsShortcutsService.context = {
			closeCurrentEditor: () => this.conversation.closeCurrentEditor(this.froalaEditorInstance, this.args.cancelAction, 'forward', this.forwardModel)
		};
	}

	initCtrlEnterService() {
		this.ctrlEnterService.initialize({
			container: this.forwardEditorElementId,
			saveCallback: () => { this.enableForward && this.forwardAction() }
		});
	}

	@(task(function*() {
		if(this.currentAccount.isMultiWorkspaceMode) {
			yield this.store.query('emailConfig', {workspace_id: this.ticketModel.workspaceId}).then((resp) => {
				this.emailConfigs = resp;
				this.generateFromOptions();
			})
		} else {
			yield this.store.findAll('emailConfig')
					.then((response) => {
						this.emailConfigs = response;
						this.generateFromOptions();
					})
					.catch(() => {
						this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
					});
		}
	}).drop()) getEmailConfigs;

	@(task(function*() {
		yield this.ticketModel.forwardTemplate()
				.then((data) => {
					this.onForwardTemplateSuccess(data.forward_template, data.meta);
				})
				.catch(() => {
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				})
	}).drop()) getForwardTemplate;

	@(task(function*() {
		yield this.args.conversation.forwardTemplate()
				.then((data) => {
					this.onForwardTemplateSuccess(data.note_forward_template, data.meta);
				})
				.catch(() => {
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				})
	}).drop()) getNoteForwardTemplate;

	@(task(function*() {
		yield this.args.conversation.privateNoteForwardTemplate()
				.then((data) => {
					this.onForwardTemplateSuccess(data.private_note_forward, data.meta);
				})
				.catch(() => {
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				})
	}).drop()) getPvtNoteForwardTemplate;

	onForwardTemplateSuccess(data, meta) {
		this.forwardTemplateData = data;

		if (meta?.signature) {
			this.forwardModel.signature = meta?.signature;
			run.next(() => {
				sendEvent(this.froalaEditorElementById, EVENT_INSERT_SIGNATURE);
				this.focusTofield();
			});
		}

		if (data.quoted_text) {
			// Appending EMPTY_PLACEHOLDER to move the cursor above quoted text content
			this.forwardModel.quotedText =  `${EMPTY_PLACEHOLDER} ${data.quoted_text}`;
			run.next(() => {
				sendEvent(this.froalaEditorElementById, EVENT_INSERT_QUOTED_TEXT);
				this.focusTofield();
			});
		}

		run.next(() => {
			this.froalaEditorInstance?.editor.selection.clear();
		});

		if (!this.fromConversationCard) {
			this.updateForwardEditorContent();
		}

		let toEmailArrayFromMkp = this.marketplaceAdapter.interfaceFormProperties['ticket']['forward-toEmails-value'];
		let ccEmailArrayFromMkp = this.marketplaceAdapter.interfaceFormProperties['ticket']['forward-ccEmails-value'];
		let bccEmailArrayFromMkp = this.marketplaceAdapter.interfaceFormProperties['ticket']['forward-bccEmails-value'];

		if (toEmailArrayFromMkp || ccEmailArrayFromMkp || bccEmailArrayFromMkp) {
			this.setFromExternalAction = true;
		}

		// To show saved cc and bcc recieved in response data along with locally added cc and bcc emails
		let exsistingCcArray = ccEmailArrayFromMkp || (this.args.savedForwardCc?.length ? this.args.savedForwardCc : data.cc_emails);
		let exsistingBccArray = bccEmailArrayFromMkp || (this.args.savedForwardBcc?.length ? this.args.savedForwardBcc : data.bcc_emails);
		this.forwardModel.ccEmails = A(this.conversation.buildSavedEmailObject(exsistingCcArray));
		this.forwardModel.bccEmails = this.conversation.buildSavedEmailObject(exsistingBccArray);
		this.forwardModel.toEmails = this.conversation.buildSavedEmailObject(toEmailArrayFromMkp);

		// Below check ensures that it is only for forward templates and excludes private forward templates
		if (!this.fromConversationCard && data.attachments?.length) {
			let attachmentIds = this.store.peekAll('attachment').toArray().map((attachment) => parseInt(attachment.id));
			let srAttachments = data.attachments.filter((attachment) => !attachmentIds.includes(attachment.id));
			if (srAttachments.length > 0) {
				/**
				 * When the forward editor is opened via the board view, the attachments for the SR items are not available in the Forward Editor.
				 * This is because, SR attachments are not yet stored in the Ember store.
				 * To handle this, push the attachment fetched from BE response into the store.
				 */
				this.store.pushPayload({ attachments: srAttachments });
			}
		}
		// To show ticket/parent conversation attachments and cloudfiles in forward editor
		let attachedFiles = this.conversation.getParentAttachments(data.attachments, 'attachment');
		// Keeping different reference of attachedFiles in model, attachments, parentAttachments
		this.forwardModel.attachments = A([...attachedFiles]);
		this.attachments =  A([...attachedFiles]);
		this.parentAttachments =  A([...attachedFiles]);

		let attachedCloudFiles = this.conversation.getParentAttachments(data.cloud_files, 'cloudFile');
		attachedCloudFiles = this.conversation.rmvAttachmentIdForExistingCloudFiles(attachedCloudFiles);
		this.forwardModel.cloudFiles =  A([...attachedCloudFiles]);
		this.cloudFiles =  A([...attachedCloudFiles]);
		this.parentCloudFiles = this.conversation.createNewcloudFilesObjFromExisting(data.cloud_files);

		run.next(() => {
			// This will be set only for external action, making it false to avoid duplication of options in autocomplete field
			this.setFromExternalAction = false;
		});
	}

	setValidations() {
		let validations = buildValidations({
			'body': validator('presence', true),
			'toEmails': validator('presence', true)
		});
		if(this.forwardModel) {
			this.forwardModel.reopen(validations);
		}
	}

	generateFromOptions() {
		let workspaceID = this.currentAccount.isMultiWorkspaceMode ? this.ticketModel.workspaceId : null;
		this.fromOptions = this.conversation.generateFromOptions(this.emailConfigs, workspaceID);

		let selectedFromEmail = this.conversation.getSlectedFromEmail(this.fromOptions, this.ticketModel.emailConfigId);

		let fromEmailValFromMkp = this.marketplaceAdapter.interfaceFormProperties['ticket']['forward-fromEmail-value'];
		if (fromEmailValFromMkp) {
			let validFromOption = this.conversation.fromValueFromMkp(this.fromOptions, fromEmailValFromMkp);
			selectedFromEmail = validFromOption || selectedFromEmail;
		}

		if (selectedFromEmail) {
			this.forwardModel.fromEmail = selectedFromEmail.value;
			this.selectedFromOption = selectedFromEmail;
		}
	}

	getTicketAttachments(tktAttachments, modelName) {
		let attachedFileIds = tktAttachments.map(file => {return file.id});
		return this.store.peekAll(modelName).filter(file => attachedFileIds.includes(parseInt(file.id)));
	}

	@action
	focusTofield() {
		// in case forward editor is opened by Freddy, focus should not be moved to TO field
		if(this.convoEditorExternalData?.parentType !== FREDDY_SUMMARY_CONVO_TYPE) {
			let fieldSelector = this.intl.formatMessage(EDITOR_FIELD_SELECTOR, {fieldType: "to", editorType: "forward"});

			this.conversation.focusField(fieldSelector, this.forwardEditorElementId);
		}
	}

	/*
	We are using evented service and it is initialised in constructor
	*/
	setMarketplaceValue(options) {
		let subField = options.subField;
		if (options.field === 'forward' && MarketplaceConstants.ALLOWED_MKP_FIELDS["forward_form"].includes(subField)) {
			let emailArray;
			if (MKP_TO_CC_BCC_FIELDS.includes(subField)) {
				this.setFromExternalAction = true;
				emailArray = A(this.conversation.buildSavedEmailObject(options.fieldValue));
			} else if (subField === 'fromEmail') {
				let validFromOption = this.conversation.fromValueFromMkp(this.fromOptions, options.fieldValue);
				if (validFromOption) {
					emailArray = validFromOption.value;
					this.selectedFromOption = validFromOption;
				}
			}
			if (!(this.forwardModel.isDestroyed || this.forwardModel.isDestroying)) {
				if(MKP_TO_CC_BCC_FIELDS.includes(subField) || isPresent(emailArray)) {
					set(this.forwardModel, subField, emailArray);
				}
				run.next(() => {
					// This will be set only for external action, making it false to avoid duplication of options in autocomplete field
					this.setFromExternalAction = false;
				});
			}
		} else if (options.field === 'editor') {
			// resetting previously applied data(convoEditorExternalDataHash) before performing mkp update
			this.args.resetConversationEditorOptions?.();

			let editor = this.froalaEditorInstance.editor;
			if (options.retainCursorPosition) saveAndRestoreCursorPosition(editor, this.conversation)

			let fwdContent = this.currentTheme.getLightThemeContent(editor.html.get());
			this.forwardModel.body = this.conversation.updatedEditorDataFromMkp(options, fwdContent);
			this.conversation.resetCursorPosition(this.froalaEditorInstance);
		}
	}

	@task(function* () {
		this.editErrors = false;
		let filteredToEmails = this.conversation.getValidEmails(this.forwardModel.toEmails);
		let { validations } = yield this.forwardModel.validate();
		if (validations.isValid && !isEmpty(filteredToEmails)) {
			this.isSubmitInProgress = true;
			let requestHash = {
				'body': this.forwardModel.body.string || this.forwardModel.body,
				'from_email': this.forwardModel.fromEmail,
				'notify_emails': filteredToEmails,
				'conversation_from_summary': this.convoEditorExternalData?.parentType === FREDDY_SUMMARY_CONVO_TYPE,
				'private': true
			};

			if(this.args.sendConversationId) {
				requestHash['conversation_id'] = parseInt(this.args.conversation.id);
			}

			if(this.sharedAttachments.length) {
				requestHash['shared_attachments'] = this.sharedAttachments.map((attachment) => +attachment.id);
			}

			let additionalKeysHash = this.conversation.generateRequestHash(this.forwardModel, false, this.parentCloudFiles, 'forward', this.ticketModel);
			requestHash = {...requestHash, ...additionalKeysHash };

			if (this.isPrivateNoteForward) {
				requestHash["private_note_forward"] = true;
			}

			this.ticketModel.forwardSave(requestHash)
			.then((response) => {
				this.isSubmitInProgress = false;
				this.args.convoCreateSuccessCallback({ type: 'forward', responseData: response.conversation, isUserAtMentioned: this.isCcAddedViaMention });
				run.next(() => {
					this.forwardModel.unloadRecord();
				});
			})
			.catch((errorResponse) => {
				this.isSubmitInProgress = false;
				handleTicketFormSubmitFailure({
					flashMessages: this.flashMessages,
					intl: this.intl,
					errorResponse
				});
			});
		}
		else {
			this.editErrors = true;
		}

	}).drop() dispatchAction;

	@action
	forwardAction() {
		if (!this.isSubmitInProgress) {
			sendEvent(this.froalaEditorElementById, 'wrapFont');
			this.dispatchAction.perform();
		}
	}

	@action
	onFromChange(field) {
		this.selectedFromOption = field;
		this.forwardModel.fromEmail = field.value;
	}

	@action
	toggleCc() {
		this.showCc = true;
		let fieldSelector = this.intl.formatMessage(EDITOR_FIELD_SELECTOR, {fieldType: "cc", editorType: "forward"})
		this.conversation.focusField(fieldSelector, this.forwardEditorElementId);
	}

	@action
	toggleBcc() {
		this.showBcc = true;
		let fieldSelector = this.intl.formatMessage(EDITOR_FIELD_SELECTOR, {fieldType: "bcc", editorType: "forward"})
		this.conversation.focusField(fieldSelector, this.forwardEditorElementId);
	}

	@action
	onDragEnter() {
		this.allowDragAndDrop = true;
	}

	@action
	clearCc() {
		this.showCc = false;
		this.forwardModel.ccEmails = A([]);
	}

	@action
	clearBcc() {
		this.showBcc = false;
		this.forwardModel.bccEmails = [];
	}

	@action
	onToChange(toEmails) {
		this.forwardModel.toEmails = toEmails;
	}

	@action
	onCcChange(ccEmails) {
		this.forwardModel.ccEmails = ccEmails;
	}

	@action
	onBccChange(bccEmails) {
		this.forwardModel.bccEmails = bccEmails;
	}

	// updateAttachments callback after successfull attachment upload invoked from attachment component
	@action
	updateAttachments(fileIds, actionType, totalFileCount) {
		let files = this.store.peekAll('attachment').filter(file => fileIds.includes(file.id));
		this.forwardModel.attachments = files;
		if (totalFileCount === fileIds.length) {
			this.attachmentUploaded = true;
		}
	}

	@action
	onFileSelected(selectedFiles) {
		selectedFiles.map((item) => {
			this.attachments.pushObject(item);
		})
	}

	@action
	onCloudFileSelected(cloudFiles) {
		this.forwardModel.cloudFiles.pushObject(cloudFiles);
		A(this.cloudFiles).pushObject(cloudFiles);
	}

	@action
	deleteCloudFile(targetFile){
		A(this.cloudFiles).removeObject(targetFile);
		this.parentCloudFiles = this.parentCloudFiles.filter(file => file.id != targetFile.id);
		this.forwardModel.cloudFiles.removeObject(targetFile);
	}

	@action
	deleteAttachment(targetFile){
		this.attachments.removeObject(targetFile);
		this.parentAttachments = this.parentAttachments.filter(file => file.id != targetFile.id);
		this.forwardModel.attachments.removeObject(targetFile);
	}

	@action
	deleteSharedFile(targetFile) {
		this.sharedAttachments.removeObject(targetFile);
	}

	@action
	isAttachmentUploaded(value) {
		this.attachmentUploaded = value;
	}

	// removing attachments from editor instead doing db deletion for parent attachmnets
	@action
	skipAttachmentDeletionFromDB(attachmentId) {
		return this.parentAttachments.some(file => file.id == attachmentId);
	}

	// removing cloud files from editor instead doing db deletion for parent attachmnets
	@action
	skipCloudFileDeletionFromDB(attachmentId) {
		return this.conversation.skipCloudfileDeletion(this.parentCloudFiles, attachmentId)
	}

	@action
	toggleCannedResponse(value) {
		this.showCannedResponse = value;
	}

	@action
	onConvoEditorExternalDataHashUpdate() {
		this.updateForwardEditorContent();
		// if cc Field hidden from Mkp, detach the at-mention from editor
		// since at-mention update the value in cc fields
		if(this.hideCcFromMkp) {
			this.detachAtMention();
		} else {
			// if at-mention not initialized, init at-mentioned to the editor
			!this.atMention && this.froalaEditorInstance && this.initAtMention(this.froalaEditorInstance.editor);
		}
	}

	@action
	updateForwardEditorContent(editorData) {
		let params = {
			convoEditorExternalData: editorData || this.convoEditorExternalData,
			froalaEditorElementById: this.froalaEditorElementById,
			convoModel: this.forwardModel,
			ticketModel: this.ticketModel,
			conversationsCount: this.args.conversationsCount,
			insertCannedResponseCB: this.insertCannedResponseCB,
			insertSolutionCB: this.insertSolutionCB
		}
		this.conversation.updateEditorContentWithExternalData(params);

		this.conversation.focusEditor(this.forwardEditorElementId);
	}

	@action
	insertCannedResponseCB(cannedResponse) {
		this.updateSharedAttchments(cannedResponse.attachments);
		this.toggleCannedResponse(false);
	}

	@action
	insertSolutionCB(solutionCB) {
		this.updateSharedAttchments(solutionCB?.attachments || []);
		this.toggleSolution(false);
	}

	@action
	updateSharedAttchments(attachments) {
		attachments.forEach(attachment => {
			if(!this.sharedAttachments.includes(attachment)) {
				this.sharedAttachments.pushObject(attachment);
			}
		});
	}

	@action
	toggleSolution(value) {
		this.showInsertSolutionModal = value;
	}

	@action
	onFroalaEditorInsert(editorInstance) {
		this.froalaEditorInstance = editorInstance;
		this.args.onEditorInsert?.();
		this.focusTofield();
		this.initAtMention(editorInstance.editor);
	}

	@action
	onFroalaEditorFocus() {
		this.initCtrlEnterService();
	}

	/**
	 * atMentionActions used for performing actions based on callbacks from at mentions
	 * @param {string} type
	 * @param {*} data
	 */
	@action
	atMentionActions(action, data) {
		this.updateCCFieldOnAtMention = true; // setting to update the selected values in the cc values
		this.isCcAddedViaMention = true;
		let values;
		switch(action) {
			case 'MemberAdded': {
				values = onAtMentionAdded({
					item: data,
					currentEmails: this.forwardModel.ccEmails,
				});
				break;
			}
			case 'groupMembersAdded': {
				const { userEmails, fromGroup } = data;
				values = onGroupExpand({
					userEmails,
					fromGroup,
					currentEmails: this.forwardModel.ccEmails,
				});
				break;
			}
			case 'MembersRemoved': {
				const { onDone } = data;
				values = onAtMentionRemoved({
					...data,
					currentEmails: this.forwardModel.ccEmails
				});
				onDone?.(values.agentGroupMaps);
				break
			}
		}
		if(!this.hasCc) {
			this.showCc = true;
		}
		this.forwardModel.ccEmails = values.emails;
		run.next(() => {
			// This will be set only for external action, making it false to avoid duplication of options in autocomplete field
			this.updateCCFieldOnAtMention = false;
		});
	}


	@action
	onAtMentionAdded(event) {
		this.atMentionActions('MemberAdded', event.detail.item.original);
	}

	@action
	onGroupExpand(userEmails, fromGroup) {
		this.atMentionActions('groupMembersAdded', { userEmails, fromGroup });
	}

	@action
	onAtMentionRemoved(params) {
		if ((params.removeEmailList || params.removeGroupList) && this.forwardModel.ccEmails?.length) {
			this.atMentionActions('MembersRemoved', params);
		}
	}

	@action
	isAgentDuplicated(agent) {
		const email = this.forwardModel.ccEmails?.find(item => item.email === agent.email);
		return !!email;
	}

	@action
	getIsDarkTheme() {
		return this.isDarkTheme
	}

	@action
	initAtMention(editor) {
		if(!this.hideCcFromMkp) {
			this.atMention = new AtMention({
				editor,
				fetch: this.fetch,
				getIsDarkTheme: this.getIsDarkTheme,
				workspaceId: this.ticketModel.workspaceId,
				intl: this.intl,
				announcer: this.announcer,
				includeGroups: this.currentAccount.hasTempFeature('itsm_at_mention_group'),
				agentsGroupsService: this.agentsGroups,
				flashMessages: this.flashMessages,
				onAtMentionAdded: this.onAtMentionAdded,
				onAtMentionRemoved: this.onAtMentionRemoved,
				onGroupExpand: this.onGroupExpand,
				isAgentDuplicated: this.isAgentDuplicated,
				accountMode: this.currentAccount.mode
			});
		}
	}

	@action
	detachAtMention() {
		if(this.atMention) {
			this.atMention.detach();
			this.atMention = null;
		}
	}

	willDestroy(){
		super.willDestroy(...arguments);

		this.ctrlEnterService.unInitialize();
		this.marketplaceAdapter.off(MarketplaceConstants.emitableEvents.setValue, this, this.setMarketplaceValue);
		this.detachAtMention();
	}
}
