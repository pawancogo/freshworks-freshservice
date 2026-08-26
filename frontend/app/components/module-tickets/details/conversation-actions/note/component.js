import Component from '@glimmer/component';
import AtMention from 'freshservice/Class/at-mention';
import translatePaths from 'freshservice/utils/translate-path-value';

import { onAtMentionAdded, onGroupExpand, onAtMentionRemoved } from 'freshservice/utils/tcpr/conversation-at-mention';
import { run } from '@ember/runloop';
import { task } from 'ember-concurrency';
import { A, isArray } from '@ember/array';
import { tracked } from "@glimmer/tracking";
import { sendEvent } from '@ember/object/events';
import { inject as service } from "@ember/service";
import { reads } from 'macro-decorators';
import { action, set, setProperties} from '@ember/object';
import { validator, buildValidations } from 'ember-cp-validations';
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';
import { saveAndRestoreCursorPosition } from 'freshservice/utils/froala-util';
import { handleTicketFormSubmitFailure } from 'freshservice/utils/ticket-details-util';
import { LANGUAGES } from 'freshservice/constants/common/languages';
import { NOTE_TYPES, FREDDY_SUMMARY_CONVO_TYPE, CONTEXTUAL_COLLAB_NOTE_SOURCE_ID,EMAILS_LIMIT  } from 'freshservice/constants/tickets/conversation';
import { extractEmailFromAngularTag } from 'freshservice/utils/common';

const FROALA_EDITOR_UNIQE_ID_PREFIX = 'note-conversation-froala-editor';
const NOTE_EDITOR_ID_PREFIX = ".ticket-note-editor-";
export default class ModuleTicketsDetailsConversationActionsNoteComponent extends Component {

	@service intl;
	@service store;
	@service fetch;
	@service flashMessages;
	@service announcer;
	@service currentUser;
	@service currentAccount;
	@service conversation;
	@service propertyForm;
	@service marketplaceAdapter;
	@service('agents-groups') agentsGroupsService;
	@service('module-fields') moduleFieldsService;
	@service('keyboard-shortcuts.ticket-details') ticketDetailsShortcutsService;
	@service('keyboard-shortcuts.ctrl-enter') ctrlEnterService;
	@service('tickets') ticketsService;
	@service currentTheme;
	@reads('currentTheme.isDarkTheme') isDarkTheme;

	@tracked isSubmitInProgress = false;
	@tracked editErrors = false;
	@tracked attachmentUploaded = true;
	@tracked showCannedResponse = false;
	@tracked showInsertSolutionModal = false;
	@tracked prevStatusBfreSendAndSet = null;
	@tracked sharedAttachments = A([]);
	@tracked attachments = A([]);
	@tracked cloudFiles = A([]);
	@tracked selectedToEmails = A([]);
	@tracked selectedToGroups = A([]);
	@tracked selectedNoteType = 'private';
	@tracked isPrivate = true;
	@tracked parentEntity = null;
	@tracked parentCloudFiles = A([]);
	@tracked froalaEditorInstance;
	@tracked noteModel;
	@tracked atMentionedUsers = {};
	@tracked bodyContentFromMkp;
	@tracked allowDragAndDrop = false;
	@tracked editableNoteContent;
	@tracked generateWritingAssistantInProgress = false;
	@tracked respSuggestionDetectedLang = this.args.respSuggestionDetectedLang;
	@tracked isToEmailsAddedViaMention = false;
	@tracked selectedLanguage = this.defaultSelectedLanguage;

	toFieldOptions = [];
	accLanguages = [...new Set([...this.currentAccount.secondaryLanguages, this.currentAccount.language])]; // primary + secondary
	atMention = null;

	get defaultSelectedLanguage() {
		const userLang = this.currentUser?.language;
		const accPrimary = this.currentAccount?.language;
		const preferredCode = this.accLanguages.includes(userLang) ? userLang : accPrimary;
		return this.respGenSupportedLangs.find(l => l.code === preferredCode);
	}

	get noteTypes() {
		const shouldShowPublicNotes = !this.conversation.restrictBusinessAgentAccess &&
			(this.hasReplyPermission || this.ticketModel.requesterId === this.currentUser.userId);

		return shouldShowPublicNotes
			? NOTE_TYPES
			: NOTE_TYPES.filter(type => type.id !== 'public');
	}

	get ticketModel() {
		return this.args.ticketModel;
	}

	get froalaFieldOptions(){
		return this.conversation.froalaFieldOptions(this.noteModel, this.parentEntity.id, "note", this.noteEditorElementId, null, null, this.onFroalaEditorFocus);
	}

    get noteType() {
		let noteObject = NOTE_TYPES.filter(item => item.id === this.selectedNoteType)[0];
		return noteObject;
    }
	get emailsLimitReached() {
		return this.noteModel.toEmails?.length > EMAILS_LIMIT;
	}
	get enableAddNote() {
		if (this.isCollabNote) {
			return this.editableNoteContent !== "" && this.editableNoteContent.string !== "";
		} else {
			return (this.noteModel.body && (this.noteModel.body !== "" && this.noteModel.body.string !== "") && this.attachmentUploaded) && !this.emailsLimitReached;

		}
	}

	get convoEditorExternalData() {
		return this.args.convoEditorExternalDataHash;
	}

	get froalaEditorElementById() {
		let elementId = `${FROALA_EDITOR_UNIQE_ID_PREFIX}-${this.parentEntity.id}`;
		return document.getElementById(elementId);
	}

	get noteEditorElementId() {
		return `${NOTE_EDITOR_ID_PREFIX}${this.args.uniqueId}`;
	}

	get fromConversationCard() {
		return this.args.fromConversationCard;
	}

	get hideChangeAction() {
		return this.fromConversationCard || (!this.hasReplyPermission && !this.hasForwardPermission);
	}

	get hasReplyPermission() {
		return this.conversation.replyTicketPermission(this.ticketModel);
	}

	get hasForwardPermission() {
		return this.conversation.forwardTicketPermission(this.ticketModel);
	}

	get isTktAgentCurrentUserDifferent() {
		return this.ticketModel.responderId && this.ticketModel.responderId != this.currentUser.userId;
	}

	get isCollabNote() {
		return this.noteModel.source === CONTEXTUAL_COLLAB_NOTE_SOURCE_ID
	}

	get canShowNoteTypeSwitcher() {
		return !this.args.fromConversationCard && (this.ticketModel.isSharedWithoutModuleAccess || this.hasReplyPermission);
	}

	get showWritingAssistant() {
		return this.currentUser.hasWritingAssistantEnabled(this.ticketModel.workspaceId);
	}

	get isEditorDisabled() {
		return this.isSubmitInProgress || this.generateWritingAssistantInProgress;
	}

	get hasBodyText() {
		return this.noteModel.body && (this.noteModel.body !== "" && this.noteModel.body.string !== "");
	}

	get respGenSupportedLangs() {
		return LANGUAGES.filter(language => this.accLanguages.includes(language.code)).map(language => this.mapper(language)).sort((lang1, lang2) => lang1.label.localeCompare(lang2.label));
	}

	get selectedToOptions() {
		return this.selectedToEmails.concat(this.selectedToGroups);
	}

	get isSolutionsQuickPreviewEnabled() {
		return this.currentAccount.hasTempFeature('mee_solutions_preview');
	}

	mapper(language) {
		setProperties(language, {
			label: language.name,
			code: language.code
		})
		return language;
	}

	constructor() {
		super(...arguments);
		translatePaths(NOTE_TYPES, this.intl);

		this.noteModel = this.fromConversationCard ? this.args.conversation : this.args.noteModel;
		this.parentEntity = this.fromConversationCard ? this.args.conversation : this.ticketModel;

		this.setValidations();

		if (this.fromConversationCard) {
			this.selectedNoteType = this.noteModel.private ? 'private' : 'public';
			this.isPrivate = this.noteModel.private;
		} else {
			// Prefill notify to data with agent email if agent is different from currentUser
			if (this.isTktAgentCurrentUserDifferent) {
				let agentId = this.ticketModel.responderId;
				let agentData = this.store.peekRecord('agent', agentId);
				if (!agentData) {
					this.getTicketAgent(agentId).then((agentData) => {
						this.setNoteToEmails(agentData);
					});
				} else {
					this.setNoteToEmails(agentData);
				}
			}

			let toEmailArrayFromMkp = this.marketplaceAdapter.interfaceFormProperties['ticket']['addNote-toEmails-value'];
			toEmailArrayFromMkp && this.getValidAgents(toEmailArrayFromMkp).then((validEmails) => {
				this.selectedToEmails = A(validEmails) || this.noteModel.toEmails;
				this.noteModel.toEmails = this.selectedToEmails;
			});

			let noteTypeFromMkp = this.marketplaceAdapter.interfaceFormProperties['ticket']['noteType-value'];
			noteTypeFromMkp && this.setNoteTypeFromMkp(noteTypeFromMkp);

			if (this.bodyContentFromMkp) {
				this.insertMkpDataCB(this.bodyContentFromMkp);
			}
		}

		this.attachments = this.conversation.getParentAttachments(this.noteModel.attachments, 'attachment');

		let existingCloudFiles = this.conversation.getParentAttachments(this.noteModel.cloudFiles, 'cloudFile');
		// Removing file.applicationId to add it 'files' list in attach-files component to maintain attachment count
		this.cloudFiles = this.conversation.rmvAttachmentIdForExistingCloudFiles(existingCloudFiles);

		this.marketplaceAdapter.on(MarketplaceConstants.emitableEvents.setValue, this, this.setMarketplaceValue);

		this.bindKeyboardShortcutsContext();

		if (this.isCollabNote) {
			this.editableNoteContent = this.extractEditableNoteContent('editable-collab-note-content')
		}
  }

	extractEditableNoteContent(className) {
		const parser = new DOMParser();
		const doc = parser.parseFromString(this.noteModel.body, 'text/html');
		const element = doc.querySelector(`.${className}`);

		return element ? element.innerHTML : '';
	}

	injectEditableNoteContent(className) {
		const parser = new DOMParser();
		const bodyHTML = parser.parseFromString(this.noteModel.body, 'text/html');
		const targetElement = bodyHTML.querySelector(`.${className}`);

		if (targetElement) {
			targetElement.innerHTML = this.editableNoteContent;
		}

		return bodyHTML.documentElement.outerHTML;
	}

	bindKeyboardShortcutsContext() {
		this.ticketDetailsShortcutsService.context = {
			closeCurrentEditor: () => this.conversation.closeCurrentEditor(this.froalaEditorInstance, this.args.cancelAction, 'note', this.noteModel)
		};
	}

	setNoteToEmails(agentData) {
		let agentEmail = `${agentData.name} <${agentData.email}>`
		this.selectedToEmails.pushObject(agentEmail);
		this.noteModel.toEmails = this.selectedToEmails;
	}

	async getTicketAgent(agentId) {
		return this.store.findRecord('agent', agentId);
	}

	initCtrlEnterService() {
		this.ctrlEnterService.initialize({
			container: this.noteEditorElementId,
			saveCallback: () => { this.enableAddNote && this.addNoteAction() }
		});
	}

	setValidations() {
		let validations = buildValidations({
			'body': validator('presence', true)
		});
		if(this.noteModel) {
			this.noteModel.reopen(validations);
		}
	}

	/*
	We are using evented service and it is initialised in constructor
	*/
	setMarketplaceValue(options) {
		let subField = options.subField;
		let value = options.fieldValue;
		if (options.field === 'addNote' && MarketplaceConstants.ALLOWED_MKP_FIELDS["note_form"].includes(subField)) {
			this.getValidAgents(value).then((validEmails) => {
				this.selectedToEmails = A(validEmails);
				if (!(this.noteModel.isDestroyed || this.noteModel.isDestroying)) {
					set(this.noteModel, subField, this.selectedToEmails);
				}
			});
		} else if (options.field === 'editor') {
			// resetting previously applied data(convoEditorExternalDataHash) before performing mkp update
			this.args.resetConversationEditorOptions?.();

			let editor = this.froalaEditorInstance.editor;
			if (options.retainCursorPosition) saveAndRestoreCursorPosition(editor, this.conversation)

			let noteContent = this.currentTheme.getLightThemeContent(editor.html.get());
			this.noteModel.body = this.conversation.updatedEditorDataFromMkp(options, noteContent);
			this.conversation.resetCursorPosition(this.froalaEditorInstance);
		} else if(options.field === 'noteType') {
			this.setNoteTypeFromMkp(value);
		}
	}

	async getValidAgents(value) {
		let validAgents = [];
		await this.agentsGroupsService.taskInstance;
		let activeAgentsList = this.agentsGroupsService.agents.filterBy('deleted', false);
		if (isArray(value) && value.length) {
			validAgents = A(activeAgentsList).filter(agent => {return value.includes(agent.email)})
													.map(agent => {return agent.email});
		}
		return validAgents;
	}

	setNoteTypeFromMkp(noteTypeFromMkp) {
		let noteObject = NOTE_TYPES.filter(item => item.id === noteTypeFromMkp)?.[0];
		noteObject && this.onNoteTypeChange(noteObject);
	}


  @task(function* (status, dropdown) {

		this.editErrors = false;
		let ticketModelValidation = true;
		let areDynamicNFSFieldsValid = true;

		if(status) {
			this.prevStatusBfreSendAndSet = this.ticketModel.changedAttributes()?.status?.[0] || this.ticketModel.status;
			ticketModelValidation = yield this.propertyForm.modelValidation(this.ticketModel, status);
			this.propertyForm.triggerDynamicNFSFieldsValidation();
			areDynamicNFSFieldsValid = this.propertyForm.areDynamicNonModelSchemaFieldsValid;
		}
		let noteValidations = yield this.noteModel.validate();

		if (noteValidations.validations.isValid && ticketModelValidation && areDynamicNFSFieldsValid) {
			if (status) {
				this.ticketModel.brExecutor?.setFieldStates(this.ticketModel); // set BR field states
				this.propertyForm.triggerResetCustomFields();
			}
			this.isSubmitInProgress = true;

			let requestHash = {
				'body': this.noteModel.body.string || this.noteModel.body,
				'conversation_from_summary': this.convoEditorExternalData?.parentType === FREDDY_SUMMARY_CONVO_TYPE
			};

			if(this.sharedAttachments.length) {
				requestHash['shared_attachments'] = this.sharedAttachments.map((attachment) => +attachment.id);
			}

			let additionalKeysHash = this.conversation.generateRequestHash(this.noteModel, status, this.parentCloudFiles, 'note', this.ticketModel);
			requestHash = {...requestHash, ...additionalKeysHash };

			if (this.fromConversationCard) {
				this.fetch.request(`conversations/${this.args.conversation.id}`, {
					method: 'PUT',
					body: requestHash
				})
				.then((response) => {
					this.isSubmitInProgress = false;
					this.noteModel.cloudFiles = this.noteModel.cloudFiles?.toArray().filter((item) => {return !item.isNew});
					this.args.convoCreateSuccessCallback({ type: 'note', responseData: response.conversation, isUserAtMentioned: this.isToEmailsAddedViaMention });
				})
				.catch((errorResponse) => {
					this.isSubmitInProgress = false;
					handleTicketFormSubmitFailure({
						flashMessages: this.flashMessages,
						intl: this.intl,
						errorResponse
					});
				});
			} else {
				requestHash['private'] = this.isPrivate;
				if (this.noteModel.toEmails?.length) {
					requestHash['notify_emails'] = this.noteModel.toEmails;
				}
				this.ticketModel.notesSave(requestHash)
				.then((response) => {
					this.isSubmitInProgress = false;
					this.args.convoCreateSuccessCallback({ type: 'note', responseData: response.conversation, statusId: status, isUserAtMentioned: this.isToEmailsAddedViaMention });
					this.propertyForm.checkAndResetStatus(this.ticketModel, status);
					run.next(() => {
						this.noteModel.unloadRecord();
					});
				})
				.catch((errorResponse) => {
					this.isSubmitInProgress = false;
					this.propertyForm.resetStatusOnFailure(this.ticketModel, this.prevStatusBfreSendAndSet);
					this.prevStatusBfreSendAndSet = null;
					handleTicketFormSubmitFailure({
						flashMessages: this.flashMessages,
						intl: this.intl,
						errorResponse,
						statusName: this.ticketModel.statusName.toLowerCase(),
						formFieldsHash: this.moduleFieldsService.ticketFormFieldHash,
						closureRuleNavigation: this.args.closureRuleNavigation,
						dynamicNFSFields: this.ticketsService?.dynamicNFSFields?.fields
					});
				});
			}

		}
		else {
			this.editErrors = true;
			if(!ticketModelValidation || !areDynamicNFSFieldsValid) {
				this.propertyForm.triggerValidationFailure(this.ticketModel);
			}
		}
		dropdown?.actions?.close();
    }).drop() dispatchAction;

	@action
	onFroalaEditorInsert(editorInstance) {
		this.froalaEditorInstance = editorInstance;
		editorInstance.editor.events.focus();
		editorInstance.editor.selection.setAtStart(editorInstance.editor.$el.get(0));
		editorInstance.editor.selection.restore();

		this.updateNoteEditorContent();
		this.args?.onEditorInsert?.();
		this.initAtMention(editorInstance.editor);
	}

	@action
	addNoteAction(status, dropdown) {
		if (!this.isSubmitInProgress) {
			sendEvent(this.froalaEditorElementById, 'wrapFont');
			if (this.isCollabNote) {
				this.noteModel.body = this.injectEditableNoteContent('editable-collab-note-content');
			}
			this.dispatchAction.perform(status, dropdown);
		}
	}

	updateAtmentionUsers() {
		const newAtMention = {}; // need to replace here, because we want to remove delete objects
		this.selectedToEmails.forEach(item => {
			const email = extractEmailFromAngularTag(item);
			newAtMention[email] = this.atMentionedUsers[email] ?? false;
		})
		this.atMentionedUsers = newAtMention;
	}

	@action
	onToChange(field) {
		this.selectedToEmails = A(field);
		this.noteModel.toEmails = this.selectedToEmails;
		this.updateAtmentionUsers();
	}

	@action
	clearToField() {
		this.selectedToEmails = A([]);
		this.noteModel.toEmails = this.selectedToEmails;
		this.selectedToGroups = A([]);
	}

	@action
	onToChangeGroup(field) {
		this.selectedToGroups = A(field);
	}

	@action
	onNoteTypeChange(noteType) {
		this.selectedNoteType = noteType.id;

		let isPrivate = noteType.id === 'private';
		this.isPrivate = isPrivate;
		this.noteModel.private = isPrivate;
	}

	// updateAttachments callback after successfull attachment upload invoked from attachment component
	@action
	updateAttachments(fileIds, actionType, totalFileCount) {
		let files = this.store.peekAll('attachment').filter(file => fileIds.includes(file.id));
		this.noteModel.attachments = files;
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
		this.noteModel.cloudFiles.pushObject(cloudFiles);
		A(this.cloudFiles).pushObject(cloudFiles);
	}

	@action
	deleteCloudFile(targetFile){
		A(this.cloudFiles).removeObject(targetFile);
		this.noteModel.cloudFiles.removeObject(targetFile);
	}

	@action
	deleteAttachment(targetFile){
		this.attachments.removeObject(targetFile);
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
	skipCloudFileDeletionFromDB(attachmentId) {
		return this.conversation.skipCloudfileDeletion(this.parentCloudFiles, attachmentId)
	}

	@action
	toggleCannedResponse(value) {
		this.showCannedResponse = value;
	}

	@action
	onConvoEditorExternalDataHashUpdate() {
		this.updateNoteEditorContent();
	}

	@action
	updateNoteEditorContent(editorData) {
		let params = {
			convoEditorExternalData: editorData || this.convoEditorExternalData,
			froalaEditorElementById: this.froalaEditorElementById,
			convoModel: this.noteModel,
			ticketModel: this.ticketModel,
			conversationsCount: this.args.conversationsCount,
			insertCannedResponseCB: this.insertCannedResponseCB,
			insertSolutionCB: this.insertSolutionCB,
			insertMkpDataCB: this.insertMkpDataCB
		}
		this.conversation.updateEditorContentWithExternalData(params);
		this.conversation.focusEditor(this.noteEditorElementId);

		if (this.fromConversationCard) {
			this.conversation.adjustEditorTopByHeaderHeight();
		}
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
	onDragEnter() {
		this.allowDragAndDrop = true;
	}

	@action
	updateSharedAttchments(attachments) {
		attachments.forEach(attachment => {
			if(!this.sharedAttachments.includes(attachment)) {
				this.sharedAttachments.pushObject(attachment);
			}
		});
	}

	// Insert data on editor for 'openNote' interface API
	@action
	insertMkpDataCB(data) {
		this.bodyContentFromMkp = data;
		if (this.froalaEditorInstance) {
			this.noteModel.body = data;
			this.conversation.resetCursorPosition(this.froalaEditorInstance);
		}
	}

	@action
	toggleSolution(value) {
		this.showInsertSolutionModal = value;
	}

	@action
	onFroalaEditorFocus() {
		this.initCtrlEnterService();
	}

	@action
	setGenerateAssistantInProgress(disabled) {
		this.generateWritingAssistantInProgress = disabled;
	}

	@action
	handleLanguageChange(language) {
		this.selectedLanguage = language;
	}

	/**
	 * atMentionActions used for performing actions absed based on callbacks from at mentions
	 * @param {string} type
	 * @param {*} data
	 */
	@action
	atMentionActions(action, data) {
		this.isToEmailsAddedViaMention = true;
		let values;
		switch(action) {
			case 'MemberAdded': {
				values =  onAtMentionAdded({
					item: data,
					currentEmails: this.selectedToEmails,
					currentGroups: this.selectedToGroups,
					isNotes: true,
					notesAtMentionedEmails: this.atMentionedUsers,
				});
				break;
			}
			case 'groupMembersAdded': {
				const { userEmails, fromGroup } = data;
				values = onGroupExpand({
					userEmails,
					fromGroup,
					currentEmails: this.selectedToEmails,
					isNotes: true,
					notesAtMentionedEmails: this.atMentionedUsers,
				});
				break;
			}
			case 'MembersRemoved': {
				const { onDone } = data;
				values = onAtMentionRemoved({
					...data,
					currentEmails: this.selectedToEmails,
					currentGroups: this.selectedToGroups,
					isNotes: true,
					notesAtMentionedEmails: this.atMentionedUsers,
				});
				onDone?.(values.agentGroupMaps);
				break
			}
		}
		if (values.notesAtMentionedEmails) {
			this.atMentionedUsers = values.notesAtMentionedEmails;
		}
		this.onToChange(values.emails);
		this.onToChangeGroup(values.groups);
	}

	/***
	 * onAtMentionAdded is callback function for atmention class
	 * used to one member to cc
	 */
	@action
	onAtMentionAdded(event) {
		this.atMentionActions('MemberAdded', event.detail.item.original);
	}

	/***
	 * onGroupExpand is callback function for atmention class
	 * used to add members to cc
	 */
	@action
	onGroupExpand(userEmails, fromGroup) {
		this.atMentionActions('groupMembersAdded', {
			userEmails,
			fromGroup,
		});
	}

	/***
	 * onAtMentionRemoved is callback function for atmention class
	 * used to remove members and group in cc field.
	 */
	@action
	onAtMentionRemoved(params) {
		if ((params.removeEmailList || params.removeGroupList)
			&& (this.selectedToEmails?.length || this.selectedToGroups?.length)) {
			this.atMentionActions('MembersRemoved', params);
		}
	}

	@action
	isAgentDuplicated(agent) {
		const email = this.selectedToEmails?.find(item => extractEmailFromAngularTag(item) === agent.email);
		return !!email;
	}

	@action
	getIsDarkTheme() {
		return this.isDarkTheme
	}

	@action
	initAtMention(editor) {
		// at-mention not available for collabNote and from conversation
		if(!this.fromConversationCard && !this.isCollabNote) {
			this.atMention = new AtMention({
				editor,
				fetch: this.fetch,
				getIsDarkTheme: this.getIsDarkTheme,
				workspaceId: this.ticketModel.workspaceId,
				intl: this.intl,
				announcer: this.announcer,
				includeGroups: this.currentAccount.hasTempFeature('itsm_at_mention_group'),
				agentsGroupsService: this.agentsGroupsService,
				flashMessages: this.flashMessages,
				isSearchOnlyAgent: true, // in case of note, search only agent while at-mentioning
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

	willDestroy() {
		super.willDestroy(...arguments);

		this.ctrlEnterService.unInitialize();
		this.prevStatusBfreSendAndSet = null;
		this.marketplaceAdapter.off(MarketplaceConstants.emitableEvents.setValue, this, this.setMarketplaceValue);
		this.detachAtMention();
	}
}
