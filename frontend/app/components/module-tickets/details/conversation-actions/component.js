import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from "@ember/service";
import { tracked } from '@glimmer/tracking';
import { A } from '@ember/array';
import { run } from '@ember/runloop';
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';
import { getClosureStatusValuesByModule } from 'freshservice/constants/property';
import { MODIFIER_KEYS } from 'freshservice/constants/keyboard-shortcut-trap';
import isKey from 'ember-keyboard/utils/is-key';
import ReplyUsingAiUtils from 'freshservice/utils/modules/ticket/reply-using-ai';
import { task } from 'ember-concurrency';
import { TRS_SOURCES } from 'freshservice/services/metrics/trs';
import { safeJsonParse } from 'freshservice/utils/common';
import { uuid } from 'freshservice/helpers/uuid';

const CONVERSATION_TYPE_HASH = {
	"reply": "showReplyEditor",
	"forward": "showForwardEditor",
	"note": "showNoteEditor"
};

export default class ModuleTicketsDetailsConversationActionsComponent extends Component {

	@service currentUser;
	@service store;
	@service intl;
	@service flashMessages;
	@service conversation;
	@service('keyboard-shortcuts.ticket-details') ticketDetailsShortcutsService;
	@service propertyForm;
	@service marketplaceAdapter;
	@service router;
	@service currentAccount;
	@service('sockets.ticket-details-freddy-rts') freddyRts;
	@service("sockets.ticket-details-agent-collision-rts") _agentCollisionRts;
	
	@service('metrics.trs') trsMetrics; // For logging metrics on new trs dropdown actions.

	@tracked conversationModel = null;
	@tracked freddySuggestions = null;

	@tracked savedReplyCc = A([]);
	@tracked savedReplyBcc = A([]);
	@tracked savedForwardCc = A([]);
	@tracked savedForwardBcc = A([]);

	@tracked showActionBtns = true;
	@tracked showReplyEditor = false;
	@tracked showForwardEditor = false;
	@tracked showNoteEditor = false;
	@tracked convoEditorExternalDataHash;

	@tracked replyDraftData = null;
	@tracked showInsertQuotedTextOption = true;

	isTicketActive = !this.ticketModel.deleted && !this.ticketModel.spam && !this.ticketModel.archived;
	userHasTRSScopedAbilities = ReplyUsingAiUtils.getUserHasTRSScopedAbilities(this.currentAccount, this.currentUser, this.ticketModel);
	hasReplyUsingAiFeature = ReplyUsingAiUtils.hasFeatureFlag(this.currentAccount);
	hasReplyUsingAiPermission = ReplyUsingAiUtils.getHasPermission({
		currentAccount: this.currentAccount,
		userHasTRSScopedAbilities: this.userHasTRSScopedAbilities,
		userHasCopilotForWorkspace: this.hasCopilotForWorkspace,
		isTicketActive: this.isTicketActive
	});
	canShowReplyUsingAi = this.hasReplyUsingAiFeature && this.hasReplyUsingAiPermission && this.hasReplyPermission && this.ticketHasFromEmail;

	/** New TRS: Dropdown disabled/enabled conditions */
	@tracked isResolutionFetching;
	@tracked otherOptionSelected;
	@tracked responseAlreadySuggested;
	@tracked isFollowUpAllowed;

	/** New TRS: Passing selected option's data to reply component (child), on selecting  any option from new trs button */
	@tracked generateResponseApiDataFromBar;
	@tracked replyUsingAiOtherOptionId;

	get ticketModel() {
		return this.args.ticketModel;
	}

	get hasCopilotForWorkspace() {
		return this.currentAccount.isFreddyCopilotEnabled && this.currentUser.hasAbility('freddy_co_pilot', this.ticketModel.workspaceId);
	}

	get currentUserLanguage() {
		let languageCode = this.currentUser.userData?.language;
		return languageCode?.includes('-') ? languageCode.split('-').map((code, index) => index === 1 ? code.toUpperCase() : code).join('-') : languageCode;
	}

	get hasReplyTranslationFeature() {
		return this.hasCopilotForWorkspace && this.currentAccount.hasFreddyConfig("freddy_translations_enabled");
	}

	// Reply option should be hidden if requester doesnt have email id
	// Requester can be created with phone number alone - without email id.
	get ticketHasFromEmail() {
		return this.ticketModel.fromEmail;
	}

	get respSuggestionDetectedLang() {
		return this.freddySuggestions?.detectedLanguage || 'en';
	}

	get disableActions() {
		return this.ticketModel.archived;
	}

	get showReplyActionBtn() {
		return this.hasReplyPermission && this.ticketHasFromEmail;
	}

	/** TODO: Move into reply-using-ai util */
	get canShowGenerateResponse() {
		return this.currentAccount.isResponseSuggesterEnabled
			&& (this.currentAccount.skipFreddyAddonCheck || (this.currentAccount.isFreddyCopilotEnabled && this.currentUser.hasScopedAbilities(['reply_suggester'], this.ticketModel)))
			&& !this.ticketModel.deleted
			&& !this.ticketModel.spam
			&& !this.disableActions;
  }

	get addNotePermission() {
		// if entity is shared, without the agent access, bypassing the marketplace app check
		return this.ticketModel.isSharedWithoutModuleAccess || !this.marketplaceAdapter.interfaceFormProperties[this.args.page]["note-hidden"];
	}

	get closureStatuses() {
		return getClosureStatusValuesByModule("ticket");
	}

	get hasReplyPermission() {
		return this.conversation.replyTicketPermission(this.ticketModel);
	}

	get hasForwardPermission() {
		return this.conversation.forwardTicketPermission(this.ticketModel);
	}

	constructor() {
		super(...arguments);

		// Always set ticketId to ensure it's current, even when reply suggester feature is disabled
		this.trsMetrics.setTicketDetails({ ticketId: this.ticketModel.id });

		if (this.args.openEditorType && this.args.openEditorType !== 'reply'
			&& ((this.args.openEditorType === "forward" && this.hasForwardPermission) || this.args.openEditorType === "note")) {
			run.later(() => this.showEditor(this.args.openEditorType), 100);
		} else if (this.showReplyActionBtn && !this.disableActions) {
			this.ticketModel.getDraft()
				.then((data) => {
					this.replyDraftData = data;
					let draftHasQuotedText = data?.indexOf('freshdesk_quote') > -1;
					this.showInsertQuotedTextOption = !draftHasQuotedText;
					// if editor has draft or explicitly asked to open reply editor
					if (this.replyDraftData || (this.args.openEditorType === 'reply')) {
						this.showEditor('reply');
					}
				})
				.catch(() => {
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				})
		}

		this.bindKeyboardShortcutsContext();

		if (this.canShowGenerateResponse || this.canShowReplyUsingAi) {
			this.fetchFreddySuggestions();
		}
	}

	initTrsMetrics() {
		// ticketId is already set in constructor, just update the other metrics
		this.trsMetrics.setTicketDetails({ 
			ticketId: this.ticketModel.id, // Ensure it's current
			hasSuggestedArticles: this.freddySuggestions?.solutions?.length > 0,
			hasSuggestedGroups: this.freddySuggestions?.groups?.length > 0,
			pageLoadTime: new Date()
		});
	}

	bindKeyboardShortcutsContext() {
		this.ticketDetailsShortcutsService.context = {
			isEditorVisible: () => Boolean(this.currentOpenedEditor)
		};
	}

	fetchFreddySuggestions() {
		this.ticketModel.getFreddySuggestionsForResponseSuggester()
			.then(response => {
				this.freddySuggestions = {
					solutions: response?.articles,
					groups: response?.groups,
					detectedLanguage: response?.meta?.target_lang || 'en'
				};
				if (response?.filtered_articles) {
					this.freddySuggestions.filteredArticles = response.filtered_articles;
				}

				this.isResolutionUnavailable = this.canShowReplyUsingAi && !response.articles?.length && !response.groups?.length;

				if (this.canShowReplyUsingAi) {
					this.initTrsMetrics();
					this.trsMetrics.logTrsEnabledOnPageLoad();
				}
			});
	}

	get currentOpenedEditor() {
		if (this.showReplyEditor) return 'reply';
		if (this.showForwardEditor) return'forward';
		if (this.showNoteEditor) return 'note';
		return null;
	}

	@action
	openReplyEditor() {
		this.trsMetrics.replyOpenedUsingAi = false;
		this.trsMetrics.replyOpenedUsingAiTime = new Date();
		this.trsMetrics.conversationId = null;
		this.generateResponseApiDataFromBar = null;
		this.replyUsingAiOtherOptionId = null;
		this.showEditor('reply');
	}

	@action
	showEditor(actionType) {
		this.showActionBtns = false;
		let editorType = CONVERSATION_TYPE_HASH[actionType];
		this[editorType] = true;
		this.conversationModel = this.store.createRecord('conversation', {});

		// Note: Subscribe reply event is not triggered for saved reply draft. (Current prod behavior.)
		if(!(actionType === 'reply' && this.replyDraftData)) {
			this._agentCollisionRts.subscribeReplyEvent();
		}
		this.marketplaceAdapter.publishEvent({ type: MarketplaceConstants.eventMap[this.args.page][editorType], data: {} });
	}

	@action
	updateActionType(actionType, model, source) {
		// For changeaction inside editors, not additional data is required to be passed down.
		// Data available only in the template api response will be used
		if (source === "changeAction") {
			this.args.resetConversationEditorOptions?.();
		}
		if (this.currentOpenedEditor !== actionType) {
			Object.keys(CONVERSATION_TYPE_HASH).forEach(key => {
				let editorType = CONVERSATION_TYPE_HASH[key];
				this[editorType] = (key === actionType);
			});
			// Deleting existing record
			model && model.unloadRecord();

			// Reset conversation editor data thats received from external components on updating the editor type
			// Like data received through inserting solution/Canned response/Similar incident content
			if (source !== 'mkpAction' && source !== 'freddy_ticket_summary') {
				this.convoEditorExternalDataHash = {};
			}

			// Creating new record for updated action type
			this.conversationModel = this.store.createRecord('conversation', {});

			// mkp events for editors on replacing one editor with another without cancelling
		}
		this.marketplaceAdapter.publishEvent({ type: MarketplaceConstants.eventMap[this.args.page][CONVERSATION_TYPE_HASH[actionType]], data: {} });
	}

	@action
	cancelAction(actionType, model) {
		this.showActionBtns = true;
		let editorType = CONVERSATION_TYPE_HASH[actionType];
		this[editorType] = false;
		model && model.unloadRecord();

		// Reset conversation editor data thats received from external components on closing the editor
		// Like data received through inserting solution/Canned response/Similar incident content
		this.convoEditorExternalDataHash = {};
		this.args.resetConversationEditorOptions?.();
		this._agentCollisionRts.unSubscribeReplyEvent();

		this.generateResponseApiDataFromBar = null;
		this.replyUsingAiOtherOptionId = null;
	}

	@action
	setEditorFlags() {
		// If any of the editor is open, insert in opened editor (reply/forward/note)
		// If not open reply editor and insert
		// By default reply editor will be sent in openEditorType. If user doesnt have reply privilege, note editor will be used
		// If incase replaceOpenedEditor is set as true, replace the already opened editor with newly passed type. Will be used in conversation btns from quick actions.
		this.convoEditorExternalDataHash = this.args.convoEditorExternalDataHash;
		//editor type to be opened
		let editorType = this.convoEditorExternalDataHash?.editorType;

		if((this.showActionBtns || this.args.replaceOpenedEditor) && this.args.openEditorType) {
            if(this.showActionBtns) {
                let editorToOpen = this.args.openEditorType;
				if (this.conversation.canOpenOrUpdateEditor(editorToOpen, this.ticketModel)) {
					this.showEditor(editorToOpen);
				}
            } else if (this.args.replaceOpenedEditor && this.currentOpenedEditor !== editorType) {
				if (this.conversation.canOpenOrUpdateEditor(this.args.openEditorType, this.ticketModel)) {
					this.updateActionType(this.args.openEditorType, this.conversationModel, this.convoEditorExternalDataHash?.parentType);
				}

            }
        }
	}

	@action
	updateReplyDraftData(draftData, showInsertQuotedTextOption) {
		this.replyDraftData = draftData;
		this.showInsertQuotedTextOption = showInsertQuotedTextOption;
	}

	@action
	convoCreateSuccessCallback({ type, responseData, statusId, isUserAtMentioned }) {
		this.flashMessages.success(this.intl.t(`fs.tickets.conversations.${type}_success_msg`));

		if(responseData.ticket && type !== "forward") {
			if (statusId) {
				this.ticketModel.rollbackAttributes();
				this.store.pushPayload({'ticket': responseData.ticket});
				this.propertyForm.resetDataAfterUpdateSuccess();
			} else {
				this.store.pushPayload({
					'tickets': {
						id: responseData.ticket.id,
						state: responseData.ticket.state,
						stats: responseData.ticket.stats
					}
				});
			}
			delete responseData.ticket;
		}

		this.store.pushPayload({ 'conversation': responseData });
		let recentConversation = this.store.peekRecord('conversation', responseData.id);
		this.args.updateConversationList(recentConversation);
		let eventData = responseData.body_text;
		this.marketplaceAdapter.publishEvent({ type: MarketplaceConstants.eventMap[this.args.page]["conversationSubmit"], data: eventData });

		// to show cc and bcc emails in the next reply editor
		if (type === "reply") {
			this.savedReplyCc = recentConversation.ccEmails;
			this.savedReplyBcc = recentConversation.bccEmails;
		}
		else if (type === "forward") {
			this.savedForwardCc = recentConversation.ccEmails;
			this.savedForwardBcc = recentConversation.bccEmails;
		}

		this.cancelAction(type);

		this.args?.openGrantShareAccessModal({recentConversation, statusId, isUserAtMentioned });

		let isClosureStatus = [this.closureStatuses.resolved, this.closureStatuses.closed].includes(statusId);
		if (type !== "forward" && statusId && isClosureStatus) {
			// Transition to Tickets List view.
			return this.router.transitionTo('tickets.view');
		}
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.editor?.removeEventListener('keydown', this.keydownHandler);
		if (this.canShowReplyUsingAi) {
			this.trsMetrics.setTicketDetails({});
		}
	}

	@action
	registerSectionElem(elem) {
		this.section = elem;
	}

	@action
	keydownHandler(e) {
		if (isKey(`keydown:${MODIFIER_KEYS.CMD}+${MODIFIER_KEYS.ALT}+${MODIFIER_KEYS.RETURN}`, e)) {
			e.stopImmediatePropagation();
			this.ticketDetailsShortcutsService.shortcutOpenSendDropdown(e);
		}
		return false;
	}

	@action
	onEditorInsert() {
			this.editor = this.section?.querySelector('[contenteditable="true"]');
			this.editor.removeEventListener('keydown', this.keydownHandler, true); // fallsafe remove before adding new
			this.editor.addEventListener('keydown', this.keydownHandler, true);
	}

	@action
	updateRequesterInEditor() {
		// if the reply editor is in open state & requester having phone no, will close the editor
		if(this.showReplyEditor && this.ticketHasFromEmail === null) {
			this.cancelAction("reply");
		}
	}

	@action
	onReplyUsingAiDropdownOpen() {
		this.trsMetrics.logDropdownOpened({ source: TRS_SOURCES.OUTER_BUTTON });
		this.isResolutionUnavailable = !this.freddySuggestions?.solutions.length && !this.freddySuggestions?.groups?.length;

		if (
			!this.generateResponseApiDataFromBar && 
			!this.ticketModel.isResolved &&
			!this.ticketModel.isClosed
		) {
			this.isResolutionFetching = true;
			this.fetchReplyMetaInfoAndTRS.perform();
		}
	}

	@action
	onOtherOptionSelect(otherOptionId) {
		this.trsMetrics.replyOpenedUsingAi = true;
		this.trsMetrics.replyOpenedUsingAiTime = new Date();
		this.trsMetrics.conversationId = uuid();
		this.generateResponseApiDataFromBar = null;
		this.replyUsingAiOtherOptionId = otherOptionId;
		this.trsMetrics.logOtherOptionSelect({ source: TRS_SOURCES.OUTER_BUTTON, otherOptionId: otherOptionId });
		this.showEditor('reply');
	}

	@action
	onSuggestResolutionSelect() {
		this.trsMetrics.replyOpenedUsingAi = true;
		this.trsMetrics.replyOpenedUsingAiTime = new Date();
		this.trsMetrics.conversationId = uuid();
		this.trsMetrics.logSuggestResolutionSelect({ source: TRS_SOURCES.OUTER_BUTTON });
		this.showEditor('reply');
	}

	@(task(function* () {
		yield this.ticketModel
			.replyUsingAiMetaInfo()
			.then((data) => {
				this.responseAlreadySuggested = data.response_suggested && !data.first_response;
				this.isFollowUpAllowed = data.follow_up;

				if (!this.responseAlreadySuggested && !this.isResolutionUnavailable) {
					this.generateResponseAction();
				} else {
					this.isResolutionFetching = false;
				}
			})
			.catch(() => {
				this.isResolutionFetching = false;
				this.isResolutionUnavailable = true;
			});
	}).drop())
	fetchReplyMetaInfoAndTRS;

	@action
	generateResponseAction() {
		this.freddyRts.subscribeFreddyChannel(
			this.generateResponse.bind(this),
			this.receiveResponseFromRTS.bind(this),
			'responseSuggester'
		);
	}

	@action
	generateResponse() {
		let params = {
			articles: this.freddySuggestions?.solutions?.map(article => article.id),
			groups: this.freddySuggestions?.groups?.map(group => group.id),
			target_lang: this.hasReplyTranslationFeature ? this.currentUserLanguage : 'en'
		}
		if (this.freddySuggestions?.filteredArticles) {
			params.filtered_articles = this.freddySuggestions?.filteredArticles;
		}

		let generateResp = this.ticketModel.generateArticleSummary.bind(this.ticketModel);

		generateResp(params)
			.then((response) => { 
				if (response.generated_text) {
					this.generateResponseApiDataFromBar = response;
					this.isResolutionFetching = false; 
				}
			})
	}

	receiveResponseFromRTS(data) {
		const rtsMsg = data?.msg && safeJsonParse(data.msg)?.generated_text;

		if (rtsMsg) {
			this.isResolutionUnavailable = false;
			this.generateResponseApiDataFromBar = data;
		} else {
			this.isResolutionUnavailable = true;
		}

		this.isResolutionFetching = false;
	}
}
