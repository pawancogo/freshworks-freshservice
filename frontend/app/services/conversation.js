import Service from '@ember/service';
import { inject as service } from '@ember/service';
import { isEmpty } from '@ember/utils';
import { run } from '@ember/runloop';
import { sendEvent } from '@ember/object/events';
import { isArray } from '@ember/array';
import { action, computed } from '@ember/object';
import { FROALA_TOOLBAR_OPTIONS_CONVERSATION_FORM } from 'freshservice/constants/froala-editor/conversation';
import {
	EMAIL_REGEX,
	EVENT_INSERT_CANNED_RESPONSE,
	EVENT_FREDDY_SUMMARY,
	EVENT_INSERT_SOLUTION_DATA,
	EVENT_INSERT_SOLUTION_URL,
	CONVERSATION_ACTIONS_HASH,
	NOTE_SOURCE_ID,
	CONTEXTUAL_COLLAB_NOTE_SOURCE_ID,
	EVENT_INSERT_NATIVE_INTEGRATION_DATA,
	SPECIAL_CHARACTERS_REGEX,
	DOUBLE_QUOTES_REGEX,
	FREDDY_SUMMARY_CONVO_TYPE,
	FREDDY_SOL_CONVO_TYPE
} from 'freshservice/constants/tickets/conversation';
import { setEventListener } from 'freshservice/utils/dom-utils';
import { getClosureStatusValuesByModule } from 'freshservice/constants/property';
import Evented from '@ember/object/evented';
import { tracked } from '@glimmer/tracking';
import { openUrl, trimNewlineAtEnd } from 'freshservice/utils/common';
import { convertTinyMceHtmlToFroala } from 'freshservice/utils/tiny-to-froala-compat-parsers';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { getFroalaVisiblePopup, closeAllFroalaPopup  } from 'freshservice/utils/ticket-details-util';
import { PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

const REPLY_EDITOR_UNIQUE_ID_PREFIX = 'reply-conversation-froala-editor';
const REPONSE_SUGGESTER_REGEX = /^Reply: \n\n/;
const COLOR_GREY = '#475867'

export default class ConversationService extends Service.extend(Evented) {
	@service currentUser;
	@service currentAccount;
	@service workspaces;
	@service intl;
	@service store;
	@service flashMessages;
	@service propertyForm;
	@service fetch;
	@service router;
	@service moduleFields;
	@service marketplaceAdapter;
	@service('tickets') ticketsService;
	@service currentTheme;

	@tracked restrictBusinessAgentAccess = false;
	@tracked hiddenSendAndSetAsOpts = [];
	// if some conversation is deleted, below fn will updated with undoActionFn,
	// to undo previously deleted conversation, call below function
	restoreRecentAction;
	@action
	replyTicketPermission(model) {
		return this.currentUser.hasScopedAbilities(['reply_ticket'], model);
	}

	@action
	forwardTicketPermission(model) {
		return this.currentUser.hasScopedAbilities(['forward_ticket'], model);
	}

	@action
	canDeleteConversation(model) {
		return this.currentUser.hasScopedAbilities(['edit_conversation'], model);
	}

	get canViewSolutions() {
		return !this.restrictBusinessAgentAccess && this.currentUser.hasAbility('view_solutions');
	}

	/*
        This method has been overridden in MSP mode,
        Ensure any further changes are updated in the overridden component class inside the msp folder.
    */
	@extendForMSP(EXTENSION_TYPE.PARENT)
	get canShowCannedResponses() {
		return true
	}

	@action
	canSplitTicket(model) {
		return this.currentUser.hasScopedAbilities(['merge_or_split_ticket'], model)
	}

	isPersonalizedEmailRepliesEnabled(workspaceId) {
		workspaceId || (workspaceId = PRIMARY_WORKSPACE_DISPLAY_ID);
		const currentWorkspace = this.workspaces.getWorkspaceObjectById(workspaceId);
		return currentWorkspace?.preferences['personalized_email_replies'];
	}

	get isFreddyEnabled() {
		return this.currentAccount.hasFeature('predictive_intelligence');
	}

	get closureStatuses() {
		return getClosureStatusValuesByModule("ticket");
	}

	get canViewContact() {
		return this.currentUser.hasAbility('view_contacts');
	}

	modifyHiddenSendAndSetAsOpts(actionName, choiceId) {
		let tmpArray = this.hiddenSendAndSetAsOpts;
		choiceId = +choiceId;
		if (actionName == 'show') {
			tmpArray.splice(this.hiddenSendAndSetAsOpts.indexOf(choiceId), 1);
		} else if (actionName == 'hide' && !this.hiddenSendAndSetAsOpts.includes(choiceId)) {
			tmpArray.push(choiceId);
		}
		this.hiddenSendAndSetAsOpts = tmpArray;
	}

	get sendAndSetAsOpts() {
		let options = this.ticketStatuses;

		const hiddenOptions = this.hiddenSendAndSetAsOpts;
		const excludedOptions = this.propertyForm.brExcludedStatusFieldChoices.map(e => +e.id);

		if (hiddenOptions.length || excludedOptions.length) {
			options = options.filter((choice) => {
				return !hiddenOptions.includes(choice.id) && !excludedOptions.includes(+choice.id);
			});
		}

		return options;
	}

	@computed('moduleFields.moduleFieldsUpdated')
	get ticketStatuses() {
		return this.moduleFields.ticketFormFieldHash?.status?.choices || [];
	}

	get mkpHideConvoEditBtnData() {
		return this.marketplaceAdapter.interfaceFormProperties.ticket["ticketNoteEdit-hidden"];
	}

	get mkpHideConvoDeleteBtnData() {
		return this.marketplaceAdapter.interfaceFormProperties.ticket["ticketNoteDelete-hidden"];
	}

	showReplyAction(conversation, parentModel) {
		return this.replyTicketPermission(parentModel) && conversation.private;
	}

	showForwardAction(parentModel) {
		return this.forwardTicketPermission(parentModel)
	}

	showSplitAction(conversation, model) {
		return this.canSplitTicket(model) && conversation.incoming;
	}

	showEditAction(conversation, model) {
		return ((conversation.source == NOTE_SOURCE_ID) || (conversation.source == CONTEXTUAL_COLLAB_NOTE_SOURCE_ID)) && conversation.user?.is_agent && (this.currentUser.hasScopedAbilities(['edit_note'], model) || (this.currentUser.hasScopedAbilities(['edit_note_own'], model) && (conversation.userId == this.currentUser.userId)));
	}

	showDeleteAction(conversation, parentModel) {
		return this.canDeleteConversation(parentModel) && conversation.user?.is_agent;
	}

	getConvoActionsList(conversation, parentModel) {
		let actionsList = [];
		this.showReplyAction(conversation, parentModel) && actionsList.push(CONVERSATION_ACTIONS_HASH["reply"]);
		this.showForwardAction(parentModel) && actionsList.push(CONVERSATION_ACTIONS_HASH["forward"]);
		this.showSplitAction(conversation, parentModel) && actionsList.push(CONVERSATION_ACTIONS_HASH["split"]);
		this.showEditAction(conversation, parentModel) && actionsList.push(CONVERSATION_ACTIONS_HASH["edit"]);
		this.showDeleteAction(conversation, parentModel) && actionsList.push(CONVERSATION_ACTIONS_HASH["delete"]);
		return actionsList;
	}

	showReplyAnnotation(ticketModel) {
		let tktModel = isArray(ticketModel) ? ticketModel[0] : ticketModel;
		return tktModel?.fromEmail && this.replyTicketPermission(tktModel);
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	isEmailConfigApplicable = (emailConfig, ticketWorkspaceId) => {
		return (
			emailConfig.active === true &&
			(this.currentAccount.isMultiWorkspaceMode
				? emailConfig.workspaceId === ticketWorkspaceId
				: true)
		);
	};

	@extendForMSP(EXTENSION_TYPE.PARENT)
	preProcessEmailConfigs = (emailConfigs) => {
		return emailConfigs;
	};

	generateFromOptions(emailConfigs, ticketWorkspaceId) {
		let activeEmailConfigs = this.preProcessEmailConfigs(emailConfigs.toArray(), ticketWorkspaceId)
			.filter((emailConfig) =>
				this.isEmailConfigApplicable(emailConfig, ticketWorkspaceId)
			);
		// If no active emails present, fallback to default account domain.
		if(isEmpty(activeEmailConfigs)) {
			return [{
				email: `support@${this.currentAccount.full_domain}`,
				value: `support@${this.currentAccount.full_domain}`
			}];
		}
				let personalizedName = this.isPersonalizedEmailRepliesEnabled(ticketWorkspaceId) ? this.currentUser.userName : "";
				return activeEmailConfigs.map(option => {
						let name = this.getEmailFormatName(personalizedName || option.name);
						let fullReplyEmail = name ? `${name} <${option.replyEmail}>` : `<${option.replyEmail}>`;
						return {
				"name": name,
				"value": fullReplyEmail,
				"email": option.replyEmail,
				"primaryRole": option.primaryRole,
				"id": option.id,
				"departmentId": option.departmentId,
				"workspaceId": option.workspaceId
						}
				});
		}

		getEmailFormatName(name) {
		// Backend reference:
		// SPECIAL_CHARACTERS_REGEX in lib/account_constants.rb
		// format_name method in app/models/email_config.rb
			if(SPECIAL_CHARACTERS_REGEX.test(name) && !DOUBLE_QUOTES_REGEX.test(name)) {
				return `"${name}"`;
			}
			return name;
		}

	getSlectedFromEmail(fromOptions, ticketEmailConfigId) {
		let selectedFromEmail;
		if (ticketEmailConfigId) {
			selectedFromEmail = fromOptions?.filter((email) => email.id == ticketEmailConfigId)?.[0];
		} else {
			selectedFromEmail = fromOptions?.filter((email) => email.primaryRole === true && !email.departmentId)?.[0];
		}
		// Select first of dropdown if none of email configs is active.
		if(isEmpty(selectedFromEmail)) {
			selectedFromEmail = fromOptions?.[0];
		}
		return selectedFromEmail;
	}

	getValidEmails(emailList) {
		if (emailList) {
			let validEmailList = emailList.filter(email => {
				return email.isValid;
			}).map(item => item.details);
			return validEmailList;
		}
	}

	buildSavedEmailObject(mergedEmailArray) {
		if (mergedEmailArray && isArray(mergedEmailArray)) {
			return mergedEmailArray?.map(email => {
				let isValidEmail = EMAIL_REGEX.test(email);
				return {
					details: email,
					email: email,
					isValid: isValidEmail
				}
			})
		}

	}

	mergeArrays(inputArrays) {
		return [...new Set([].concat(...inputArrays))];
	}

	generateRequestHash(model, status, existingCloudFiles, editorType, ticketModel) {
		let requestHash = {};

		if (editorType !== 'note') {
			let filteredCcEmails = this.getValidEmails(model.ccEmails);
			if (!isEmpty(filteredCcEmails)) {
				requestHash["cc_emails"] = filteredCcEmails;
			}

			let filteredBccEmails = this.getValidEmails(model.bccEmails);
			if (!isEmpty(filteredBccEmails)) {
				requestHash["bcc_emails"] = filteredBccEmails;
			}
		}

		let parsedAttachments = model.attachments.toArray().map((attachment) => {
			return parseInt(attachment.id);
		});
		if (!isEmpty(parsedAttachments)) {
			requestHash["attachments"] = parsedAttachments;
		}

		let serializedCloudFiles = model.cloudFiles.toArray().filter(attachment => attachment.isNew).map(file => file.serialize());
		let mergedCloudFiles = this.mergeArrays([serializedCloudFiles, existingCloudFiles]);
		// removing file id to create a new cloud file for the conversation being created instead using same copy of parent's cloudfile
		mergedCloudFiles = mergedCloudFiles.map(file => {
			delete file.id;
			return file;
		})
		if (!isEmpty(mergedCloudFiles)) {
			requestHash["cloud_attachments"] = mergedCloudFiles;
		}

		if (status) {
			let changedTicketProps = ticketModel.serialize();
			requestHash["helpdesk_ticket"] = changedTicketProps;
			/* if status selected from set-and-send dropdown is not available in property form status dropdown
				due to br rules, then br rules execution will set first value of available status as selected status,
				but if backend throw Invalid Status Error, then in frontend it will revert back the status from first value of available status to prev selected value.
			*/
			requestHash["helpdesk_ticket"].status = status;
		}

		return requestHash;
	}

	froalaFieldOptions(model, parentId, editorType, parentContainerId, saveDraftAction, fromConversationCard, onEditorFocus) {
		let fieldOptions = Object.assign({}, FROALA_TOOLBAR_OPTIONS_CONVERSATION_FORM.fieldOptions);
		fieldOptions.customEventsArray.forEach(customEvent => {
			let eventCallbackName = `${customEvent['event']}Content`
			customEvent["callback"] = (eventObj) => {
				this[eventCallbackName]?.(eventObj);
			}
		});

		fieldOptions.id = `${editorType}-conversation-froala-editor-${parentId}`;
		fieldOptions.parentContainerId = parentContainerId;

		if (editorType === 'reply' && !fromConversationCard) {
			fieldOptions.contentChangeCallback = saveDraftAction;
		}

		if(fromConversationCard) {
			fieldOptions.fromConversationCard = true;
		}

		if (onEditorFocus) fieldOptions.onEditorFocus = onEditorFocus;
		fieldOptions.useDivOnEnter = true;
		fieldOptions.skipEmptyBR = true;
		fieldOptions.replaceWithSpanForPaste = true;

		return fieldOptions;
	}

	updateEditorContentWithExternalData(params) {
		let dataHash = params.convoEditorExternalData?.dataHash;
		let parentType = params.convoEditorExternalData?.parentType;
		if (dataHash?.data) {
			if (parentType === "solution_article") {
				this.updateEditorContentForSolution(dataHash, params);
			}
			else if (parentType === "canned_response") {
				this.updateEditorContentForCannedResponse(dataHash, params);
			}
			else if (parentType === "logmein") {
				this.updateEditorContentForNativeIntegrationData(dataHash, params);
			}
			else if (parentType === "mkpAction") {
				params.insertMkpDataCB?.(dataHash.data);
			}
			else if (parentType === FREDDY_SOL_CONVO_TYPE) {
				this.updateEditorContentForFreddySolData(dataHash, params);
			}
			else if (parentType === FREDDY_SUMMARY_CONVO_TYPE) {
				this.updateEditorContentForFreddyTicketData(dataHash, params);
			}
		}
	}

	updateEditorContentForCannedResponse(dataHash, params) {
		let cannedResponse = dataHash.data;
		params.convoModel.cannedResponse = cannedResponse;

		// safari browser: run call needed
		run.next(() => {
			sendEvent(params.froalaEditorElementById, EVENT_INSERT_CANNED_RESPONSE);
		});

		params.insertCannedResponseCB?.(cannedResponse);
	}

	updateEditorContentForFreddySolData(dataHash, params) {
		let additionalInfo = this.intl.t('fs.tickets.conversations.generate_response_info');
		let publishedArticles = dataHash.articles.filter(article => article.is_published);

		publishedArticles.forEach(article => {
			additionalInfo += `<p><a href="${article.url}" target="_blank" rel="noopener noreferrer">${article.title}</a></p>`;
		});

		params.convoModel.freddySummary = `<div id="select-freddy-summary" data-freddy-generated="true">
			${dataHash.data
				.replace(REPONSE_SUGGESTER_REGEX, '')
				.replaceAll('\n', '<br>')
			}
			${ publishedArticles.length ? `<br><br><p> ${additionalInfo} </p>` : '' }
		</div>`;

		// safari browser: run call needed
		run.next(() => {
			sendEvent(params.froalaEditorElementById, EVENT_FREDDY_SUMMARY);
		});
	}

	updateEditorContentForFreddyTicketData(dataHash, params) {
		params.convoModel.freddySummary = `
			${this.intl.t('fs.tickets.conversations.ticket_summary_info')}
			<br><br>
			<div id="select-freddy-summary">
				${dataHash.data}
			</div>
			<br>`;

		params.convoModel.insertAsItalic = true;

		run.next(() => {
			sendEvent(params.froalaEditorElementById, EVENT_FREDDY_SUMMARY);
		});
	}

	updateEditorContentForSolution(dataHash, params) {
		params.convoModel.solution = dataHash?.data;
		run.next(() => {
			if (dataHash?.type === "url") {
				sendEvent(params.froalaEditorElementById, EVENT_INSERT_SOLUTION_URL);
			} else {
				sendEvent(params.froalaEditorElementById, EVENT_INSERT_SOLUTION_DATA);
			}
		});
		params.insertSolutionCB?.(dataHash?.data);
		this.incrementInsertCount(dataHash, params.ticketModel, params.conversationsCount);
	}

	updateEditorContentForNativeIntegrationData(dataHash, params) {
		params.convoModel.nativeIntegrationData = dataHash.data;

		run.next(() => {
			sendEvent(params.froalaEditorElementById, EVENT_INSERT_NATIVE_INTEGRATION_DATA);
		});
	}

	insertCannedResponseContent(froalaEditor) {
		let cannedRespContent = froalaEditor.args.object.cannedResponse?.contentHtml.trimEnd();
		this.insertDataIntoEditor(froalaEditor, trimNewlineAtEnd(cannedRespContent));
	}

	insertTemplateContent(froalaEditor) {
		this.insertDataIntoEditor(froalaEditor, trimNewlineAtEnd(froalaEditor.args.object.template));
	}

	insertQuotedTextContent(froalaEditor) {
		froalaEditor.args.object.quotedText = trimNewlineAtEnd(froalaEditor.args.object.quotedText);
		if (froalaEditor.options.id.includes(REPLY_EDITOR_UNIQUE_ID_PREFIX)) {
			let editor = froalaEditor.editor;
			editor.selection.restore();
			this.setCursorPositionAtEnd(editor.$el[0], true);
			this.insertDataIntoEditor(froalaEditor, froalaEditor.args.object.quotedText)
			if (froalaEditor.options.fromConversationCard) {
				this.scrollToEditorTop(froalaEditor, true);
			}
		} else {
			this.insertDataIntoEditor(froalaEditor, froalaEditor.args.object.quotedText);
			let adjustByHeader = froalaEditor.options.fromConversationCard ? true : false;
			this.scrollToEditorTop(froalaEditor, adjustByHeader);
		}
	}

	insertSignatureContent(froalaEditor) {
		let signatureContent = `</br> ${froalaEditor.args.object.signature}`;
		this.insertDataIntoEditor(froalaEditor, trimNewlineAtEnd(signatureContent));
	}

	insertSolutionDataContent(froalaEditor) {
		const content = froalaEditor.args.object.solution?.description;
		const htmlForEditor = this.currentAccount.modernTextEditorEnabledPreviously
				? convertTinyMceHtmlToFroala(content)
				: content;

		this.insertDataIntoEditor(froalaEditor, trimNewlineAtEnd(htmlForEditor));
	}

	insertFreddySummaryContent(froalaEditor) {
		let editor = froalaEditor.editor;

		/*
			If the editor is not reply editor, set the cursor position at the start of the editor.
			For reply, cursor position will be fetched from template
		*/
		if (!froalaEditor.options.id.includes(REPLY_EDITOR_UNIQUE_ID_PREFIX)) {
			editor.selection.setAtStart(editor.$el.get(0));
		}

		this.insertDataIntoEditor(froalaEditor, froalaEditor.args.object.freddySummary);
		// run.next required as froala otherwise sets the cursor position and removes selection
		run.next(() => {
			this.selectInsertedFreddySummaryContent(document.getElementById('select-freddy-summary'));

			if (froalaEditor.args.object.insertAsItalic) {
				const textColor = this.currentTheme.getThemeColor(COLOR_GREY);
				editor.colors.text(textColor);
				editor.commands.italic();
			}
		});
	}

	selectInsertedFreddySummaryContent(selectedContent) {
		let selection = window.getSelection();
		let newRange = document.createRange();

		selectedContent.removeAttribute('id');
		newRange.setStart(selectedContent.firstChild, 0);
		newRange.setEnd(selectedContent, selectedContent.childNodes.length);

		selection.removeAllRanges();
		selection.addRange(newRange);
	}

	insertNativeIntegrationDataContent(froalaEditor) {
		this.insertDataIntoEditor(froalaEditor, froalaEditor.args.object.nativeIntegrationData);
	}

	insertSolutionUrlContent(froalaEditor) {
		if (froalaEditor?.editor) {
			let editorInput = `<p><a href=${froalaEditor.args.object.solution?.url} target="_blank" rel="noopener noreferrer">${froalaEditor.args.object.solution?.title}</a></p>`;
			this.insertDataIntoEditor(froalaEditor, editorInput);
		}
	}

	@action
	setCursorPositionAtEnd(editorElem, positionAtEnd = false) {
		// Gets length of the element's content.
		let element = editorElem;
		let range = document.createRange();
		let selection = window.getSelection();

		//find the element lastC
		while (element.lastChild) {
			element = element.lastChild;
		}
		// Check if the last child is a text node or an element node.
		if (positionAtEnd && element.nodeType === Node.TEXT_NODE) {
			// If it's a text node, set the range to the end of the text node.
			range.setStart(element, element.length);
		} else {
			range.setStart(element, 0);
		}
		// Removes other selection ranges.
		selection.removeAllRanges();
		// Adds the range to the selection.
		selection.addRange(range);
	}

	@action
	setCursorAt(root, index) {
		let nodeStack = [root];
		let charCount = 0;

		while (nodeStack.length > 0) {
			let node = nodeStack.pop();

			if (node.nodeType === Node.TEXT_NODE) {
				let nextCharCount = charCount + node.textContent.length;

				if (index <= nextCharCount) {
					let offset = index - charCount;

					let range = document.createRange();
					let sel = window.getSelection();

					range.setStart(node, offset);
					range.collapse(true);

					sel.removeAllRanges();
					sel.addRange(range);
					return;
				}
				charCount = nextCharCount;
			} else {
				for (let i = node.childNodes.length - 1; i >= 0; i--) {
					nodeStack.push(node.childNodes[i]);
				}
			}
		}
	}

	@action
	scrollToEditorTop(froalaEditor, adjustTopByHeader) {
		if (froalaEditor?.editor) {
			// scroll beginning of editor content to viewport (without this editor will be scrolled to bottom and end of content will be visible to user)
			froalaEditor.editor.$el.get(0).firstChild?.scrollIntoView();
			let editorParent = document.querySelector(froalaEditor.options.parentContainerId);
			// scroll whole reply container to viewport (result of above scrollIntoView will bring editors start content to viewport but will be hidden behind fixed header)
			editorParent?.scrollIntoView();
			if (adjustTopByHeader) {
				this.adjustEditorTopByHeaderHeight();
			}
		}
	}

	@action
	adjustEditorTopByHeaderHeight() {
		var scrolledY = window.scrollY;
		if(scrolledY){
			// scroll again by subtracting fixed header's height since target element is hidden behind fixed header
			window.scroll(0, window.scrollY - this.ticketsService.headerHeight);
		}
	}

	@action
	insertDataIntoEditor(froalaEditor, content) {
		if (froalaEditor?.editor && content) {
			froalaEditor.editor.events.focus();
			froalaEditor.editor.html.insert(this.currentTheme.getThemedContent(content));

			froalaEditor.args.object['body'] = this.currentTheme.getLightThemeContent(froalaEditor.editor.html.get());
			froalaEditor.args.fieldOptions?.contentChangeCallback?.();
		}
	}

	@action
	updatedEditorDataFromMkp(options, existingData = '') {
		let updatedBodyContent;
		if (options.replace) {
			updatedBodyContent = options.fieldValue;
		} else {
			if(options.position === "end")  {
				updatedBodyContent = existingData + '<br><p>' + options.fieldValue + '</p>'
			} else {
				updatedBodyContent = '<p>' + options.fieldValue + '</p><br>' + existingData;
			}
		}
		return updatedBodyContent;
	}

	@action
	resetCursorPosition(froalaEditor) {
		if (froalaEditor) {
			froalaEditor.editor?.selection.save();
			froalaEditor.editor?.events.focus();
		}
	}

	getParentAttachments(existingAttachments, modelName) {
		let attachedFileIds = existingAttachments.map(file => { return parseInt(file.id) });
		return this.store.peekAll(modelName).filter(file => attachedFileIds.includes(parseInt(file.id)));
	}

	// Removing file.applicationId to add it 'files' list in attach-files component to maintain attachment count
	rmvAttachmentIdForExistingCloudFiles(attachedCloudFiles) {
		return attachedCloudFiles.toArray()
			.map(file => {
				file.applicationId = "";
				return file;
			});
	}

	createNewcloudFilesObjFromExisting(existingCloudFiles) {
		return existingCloudFiles.map(attachment => {
			return {
				attachment_url: attachment.attachment_url || attachment.attachmentUrl,
				name: attachment.name,
				provider: attachment.provider,
				id: attachment.id
			}
		});
	}

	deleteConversation(conversationRecord, deleteCallback, restoreCallback) {
		const deletedConversation = conversationRecord;
		const hasAttachments = conversationRecord.attachments.length;

		this.ticketsService.updateRestoreCallback(() => {
			this.restoreDeletedNote.call(this, conversationRecord, restoreCallback);
			return conversationRecord.id;
		})

		conversationRecord.destroyRecord()
			.then(() => {
				document.querySelector(`#ticket-conversation-card-${deletedConversation.id}`).classList.add('transform-delete');
				this.flashMessages.success(this.intl.t('fs.tickets.conversations.note_deleted_msg'), {
					link: {
						text: this.intl.t('fs.common.modules.tasks.undo'),
						action: this.restoreDeletedNote.bind(this, conversationRecord, restoreCallback)
					},
					class: `flash-undo-action-${deletedConversation.id}`,
					timeout: (30 * 1000)
				});
				deleteCallback(deletedConversation, hasAttachments);
			})
			.catch(() => {
				this.showErrorFlashMessage();
			});
	}

	restoreDeletedNote(conversationRecord, restoreCallback) {
		conversationRecord.restore()
			.then((responseData) => {
				this.flashMessages.success(this.intl.t(`fs.tickets.conversations.note_restored_msg`));
				this.store.pushPayload({ 'conversation': responseData.conversation });
				let recentConversation = this.store.peekRecord('conversation', responseData.conversation.id);
				restoreCallback(recentConversation, 'restore');
			})
			.catch(() => {
				this.showErrorFlashMessage();
			});
	}

	splitConversation(conversation, ticketModel, deleteCallback) {
		const targetConversation = conversation;
		let params = { "note_id": targetConversation.id };

		ticketModel.splitTicket(params)
			.then((responseData) => {
				this.toggleConfirmSplitTicket = false;
				document.querySelector(`#ticket-conversation-card-${targetConversation.id}`).classList.add('transform-delete');
				deleteCallback(targetConversation);

				let newTicket = responseData.ticket;
				this.store.pushPayload({ 'ticket': newTicket });

				const url = this.router.urlFor('tickets.show.index', newTicket.display_id);
				openUrl(url, null, true);
			})
			.catch((error) => {
				this.toggleConfirmSplitTicket = false;
				this.showErrorFlashMessage(error);
			});
	}

	showErrorFlashMessage(error) {
		const errorMessage = error?.errors?.[0]?.detail?.message;
		const message = errorMessage || this.intl.t(`fs.errors.something_went_wrong`);
		this.flashMessages.danger(message);
	}

	incrementInsertCount(dataHash, ticketModel, conversationsCount) {
		let url = `solutions/articles/${dataHash.data.id}/increment_insert_count?position=${conversationsCount}&tkt_id=${ticketModel.stats.ticket_id}`
		this.fetch.request(url, {
			method: 'PUT',
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}

	@action
	focusEditor(element) {
		//  If the element is a HTMLElement, it will be used to set focus.
		//  If not, incase element's class or Id is sent, that is used to find DOM element and focus will be set to it
		let editorElement;
		if (element instanceof HTMLElement) {
			editorElement = element
		} else if (typeof element === 'string') {
			editorElement = document.querySelector(element);
		}
		if (editorElement instanceof HTMLElement) {
			editorElement.scrollIntoView();
		}
	}

	@action
	focusField(selector, editorId) {
		run.next(() => {
			if (editorId) {
				let element = document.querySelector(editorId)?.querySelector(selector);
				element?.dispatchEvent(new MouseEvent('mousedown', { bubbles: true }));
			}
		});
	}

	@action
	removeAnnotationEventListener() {
		let allConversationCards = document.querySelectorAll('.ticket-conversation-card .ticket-conversation-card--desc-text');
		allConversationCards.forEach(card => {
			card.removeEventListener('mouseup', this.onMouseUpHandler.bind(this));
		});
	}

	@action
	setCardEventListener(element, ticketModel) {
		if (this.showReplyAnnotation(ticketModel) && element.closest('.ticket-freddy-si-summary-modal')) {
			setEventListener(element, 'mouseup', this.onMouseUpHandler.bind(this));
		}
	}

	@action
	onMouseUpHandler(event) {
		this.onContentSelectCallBack(event.currentTarget);
	}

	@action
	onContentSelectCallBack(targetElement) {
		run.later(() => {
			let selection = window.getSelection();
			if (selection?.toString().trim().length > 0) {
				let parentElement = targetElement.getElementsByClassName('ticket-conversation-card--desc-text')?.[0];
				if (parentElement) {
					let insertOptionsDD = document.querySelector(".ticket-freddy-si-summary-modal .insert-reply-btn");
					let freddySISummaryModalBody = document.querySelector(".ticket-freddy-si-summary-modal .ember-modal-body");

					let noteElem = selection.anchorNode ?
						this.getParentElementWithClass(selection.anchorNode.parentNode, 'tkt-summary-convo-card--desc') : null;
					let focusNodeElem = selection.focusNode ?
						this.getParentElementWithClass(selection.focusNode.parentNode, 'tkt-summary-convo-card--desc') : null;
					let isValidSelection = noteElem === focusNodeElem ? !!noteElem : false;

					let isTooltipHidden = window.getComputedStyle(insertOptionsDD).display === "none";

					if (isValidSelection && !isTooltipHidden && selection.toString().length <= 0) {
						this.hideAnnotation();
						selection.empty();
						return false;
					}

					var container = parentElement;
					let selectionRange;
					if (!isValidSelection) { // triple click event & valid text selection
						if (noteElem) {
							selectionRange = {
								end: selection.anchorNode,
								endOffset: selection.anchorOffset
							}
						} else {
							selectionRange = {
								end: selection.focusNode,
								endOffset: selection.focusOffset
							}
						}
						selection.setBaseAndExtent(container, 0, selectionRange.end, selectionRange.endOffset);
					}

					if (selection.toString().length <= 0) selection.getRangeAt(0).setEnd(container, 2)
					let range = selection.getRangeAt(0);
					if (range.endContainer.parentElement.nodeName == "TD") {
						range.setStart(this.getParentForClass(
							range.startContainer.parentElement, parentElement), 0);
					}

					let newElement = document.createElement('div');
					newElement.append(range.cloneContents());
					this.trigger('setSelectedValue', newElement.innerHTML);

					let selectionRectsForVp = this.getSelectionVpLoc();
					let leftcontentRects = document.querySelector(".ticket-freddy-si-summary-modal").getBoundingClientRect();
					let modalScrollTop = freddySISummaryModalBody.scrollTop;
					let dropDownPos = {
						left: selectionRectsForVp.right - leftcontentRects.left - selectionRectsForVp.center - (insertOptionsDD.getWidth() / 3),
						top: selectionRectsForVp.top + modalScrollTop - 140
					};
					insertOptionsDD.classList.remove('hideAnnotationTooltip');
					insertOptionsDD.classList.add('showAnnotationTooltip');

					Object.assign(insertOptionsDD.style, { left: `${dropDownPos.left}px`, top: `${dropDownPos.top}px` });
				}
			}
		}, 500);
	}

	@action
	getParentElementWithClass(el, cls) {
		while (!el.classList.contains(cls) && (el = el.parentElement));
		return el;
	}

	@action
	getSelectionVpLoc() {
		var range = window.getSelection().getRangeAt(0);
		var rects = range.getClientRects();
		var extremeBoundary = { left: Infinity, right: 0 };
		for (var i = 0; i < rects.length; i++) {
			if (extremeBoundary.left > rects[i].left) {
				extremeBoundary.left = rects[i].left;  // minimum left
			}
			if (extremeBoundary.right < rects[i].right) {
				extremeBoundary.right = rects[i].right;  // maximum right
			}
		}
		// First rect has top most range's numbers
		extremeBoundary.top = rects[0].top;
		extremeBoundary.center = (extremeBoundary.right - extremeBoundary.left) / 2;
		return extremeBoundary;
	}

	@action
	hideAnnotation() {
		let insertOptionsDD = document.querySelector(".ticket-freddy-si-summary-modal .insert-reply-btn");
		if (insertOptionsDD) {
			let isTooltipHidden = window.getComputedStyle(insertOptionsDD).display === "none";
			if (!isTooltipHidden && window.getSelection().toString().length <= 0) {
				insertOptionsDD.classList.remove('showAnnotationTooltip');
				insertOptionsDD.classList.add('hideAnnotationTooltip');
			}
		}
	}

	@action
	navigateToList(statusId) {
		let isClosureStatus = [this.closureStatuses.resolved, this.closureStatuses.closed].includes(statusId);
		if (isClosureStatus) {
			return this.router.transitionTo('tickets.view');
		}
	}

	@action
	fromValueFromMkp(fromOptions, value) {
		let validFromOption = fromOptions?.filter((item) => item.email === value);
		return validFromOption.length && validFromOption[0];
	}

	@action
	skipCloudfileDeletion(parentCloudFiles, attachmentId) {
		return parentCloudFiles.some(file => file.id == attachmentId);
	}

	@action
	closeCurrentEditor(editor, callback, editorType, converstaionModel) {
		const visiblePopups = getFroalaVisiblePopup(editor)
		if (visiblePopups?.length) {
			closeAllFroalaPopup(editor)
		} else {
			callback?.(editorType, converstaionModel);
		}
	}

	@action
	canOpenOrUpdateEditor(editorType, ticketModel) {
		return (editorType === "reply" && this.replyTicketPermission(ticketModel) && ticketModel.fromEmail)
		|| (editorType === "forward" && this.forwardTicketPermission(ticketModel)) || editorType === "note";
	}
}
