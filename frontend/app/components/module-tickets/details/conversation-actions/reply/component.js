import Component from '@glimmer/component';
import AtMention from 'freshservice/Class/at-mention';
import { reads } from 'macro-decorators';
import { inject as service } from "@ember/service";
import { action, set, setProperties } from '@ember/object';
import { A } from '@ember/array';
import { isEmpty, isPresent } from '@ember/utils';
import { task, timeout } from 'ember-concurrency';
import { tracked } from "@glimmer/tracking";
import { sendEvent } from '@ember/object/events';
import { run, later, cancel } from '@ember/runloop';
import { validator, buildValidations } from 'ember-cp-validations';
import ReplyUsingAiUtils from 'freshservice/utils/modules/ticket/reply-using-ai';
import { EVENT_INSERT_TEMPLATE,
	EVENT_INSERT_SIGNATURE,
	EVENT_INSERT_QUOTED_TEXT,
	EMPTY_PLACEHOLDER,
	EDITOR_FIELD_SELECTOR,
	FREDDY_SUMMARY_CONVO_TYPE,
	FREDDY_SOL_CONVO_TYPE,
	EMAILS_LIMIT
} from 'freshservice/constants/tickets/conversation';
import { onAtMentionAdded, onGroupExpand, onAtMentionRemoved } from 'freshservice/utils/tcpr/conversation-at-mention';
import { conditionalLogger, trackInAnalytics, safeJsonParse, getEnvValue } from 'freshservice/utils/common';
import { TEMPLATE_CURSOR_IMAGE_SELECTOR } from 'freshservice/constants/froala-editor/all';
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';
import { handleTicketFormSubmitFailure } from 'freshservice/utils/ticket-details-util';
import { PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { LANGUAGES } from 'freshservice/constants/common/languages';
import { saveAndRestoreCursorPosition } from 'freshservice/utils/froala-util';
import { uuid } from 'freshservice/helpers/uuid';
import FreddyTranslationUtil from 'freshservice/Class/freddy/ai-translation/parser-util';
import { TICKET_STATUSES, RESOLVED_STATES } from 'freshservice/constants/ticket';
import {
	additionalResponseSuggestions,
	generateResponseSuggester,
	channelMapping,
	payloadForResponseSuggestions
} from 'freshservice/constants/app-components/freddy/editor-copilot/more-responses';
import { FeedbackFeatureType, FeedbackSentiments } from 'freshservice/constants/freddy-feedback/freddy-feedback.enum';
import { TRS_SOURCES } from 'freshservice/services/metrics/trs';

const FROALA_EDITOR_UNIQE_ID_PREFIX = 'reply-conversation-froala-editor';
const REPLY_EDITOR_ID_PREFIX = ".ticket-reply-editor-";
const DRAFT_TIMEOUT = getEnvValue({ prod: 3000, test: 100 });
const RESPONSE_SUGGESTER_TIMEOUT = getEnvValue({ prod: 30000, test: 500 });
const RESPONSE_SUGGESTER_SUBSCRIPTION_TIMEOUT = getEnvValue({ prod: 1000, test: 100 });
const MKP_CC_BCC_FIELDS = ['ccEmails', 'bccEmails'];
const MIN_TEXT_FOR_DETECTION = 5;
const MAX_TEXT_FOR_DETECTION = 200;
const LANGUAGE_DETECTION_TIMEOUT = getEnvValue({ prod: 5000, test: 200 });
/** For TRS, a ghost placeholder will be inserted on editor load. On click of below Froala features, it will be removed */
const RESTRICTED_TOOLBAR_OPTIONS_FOR_REPLY_WITH_AI = [
	'insertLink',
	'insertImage',
	'formatUL',
	'formatOL',
	'insertTable',
	'align'
];

export default class ModuleTicketsDetailsConversationActionsReplyComponent extends Component {

	@reads('args.hasGenerateResponse') hasGenerateResponse;

	@service intl;
	@service store;
	@service fetch;
	@service announcer;
	@service flashMessages;
	@service currentAccount;
	@service currentUser;
	@service propertyForm;
	@service conversation;
	@service workspaces;
	@service marketplaceAdapter;
	@service agentsGroups;
	@service replyWithAi;
	@service('module-fields') moduleFieldsService;
	@service('keyboard-shortcuts.ticket-details') ticketDetailsShortcutsService;
	@service('keyboard-shortcuts.ctrl-enter') ctrlEnterService;
	@service('sockets.ticket-details-freddy-rts') freddyRts;
	@service('freddy.translations') freddyTranslations;
	@service('tickets') ticketsService;
	@service currentTheme;
	@service('freddy/freddy-feedback') freddyFeedback;
	@reads('currentTheme.isDarkTheme') isDarkTheme;
	@service('freddy.addon') freddyAddons;
	@service('metrics.trs') trsMetrics;

	delayedRtsUnsubscribe = null;

	@tracked fromOptions = [];
	@tracked options =[];
	@tracked selectedFromOption = null;
	@tracked isSubmitInProgress = false;
	@tracked generateResponseInProgress = false;
	@tracked generateWritingAssistantInProgress = false;
	@tracked generateResponseError = null;
	@tracked responseAlreadySuggested; // this indicates whether a response is already suggested and submitted for a ticket
	@tracked editErrors = false;
	@tracked attachmentUploaded = true;
	@tracked hasDraft = false;
	@tracked prevStatusBfreSendAndSet = null;
	@tracked cancelDraftToggle = false;
	@tracked cancelTranslationToggle = false;
	@tracked showCannedResponse = false;
	@tracked showInsertSolutionModal = false;
	@tracked sharedAttachments = A([]);
	@tracked attachments = A([]);
	@tracked cloudFiles = A([]);
	@tracked parentCloudFiles = A([]);
	@tracked replyTemplateData = {};
	@tracked showInsertQuotedTextOption = true;
	@tracked showCc =  false;
	@tracked showBcc = false;
	@tracked emailConfigs = A([]);
	@tracked parentEntity = null;
	@tracked oldReplyEditorData;
	@tracked isEditorDataChanged = false;
	@tracked hasAgentTyped = false;
	@tracked showEmailFields = false;
	@tracked draftSavingInProgress = false;
	@tracked froalaEditorInstance;
	@tracked setFromExternalAction;
	@tracked bodyContentFromMkp;
	@tracked allowDragAndDrop = false;
	@tracked replyTemplateApiData = null;
	@tracked respSuggestionDetectedLang = this.freddySuggestions?.detectedLanguage;
	@tracked updateCCFieldOnAtMention = false;
	@tracked isCcAddedViaMention = false;
	@tracked differentLangDetected;
	@tracked isLangDetectionDone;
	@tracked isTranslationInProgress;
	@tracked hasTranslationError;
	@tracked translatedContent;
	@tracked isTranslationDeleted;
	@tracked detectedLanguage;
	@tracked isAutoTranslateEnabled = !this.ticketModel?.ticketUserPreferences?.reply_translation_toggle_disabled;
	@tracked generateRespIn = this.defaultGenerateRespIn;
	@tracked generateResBtnDisabled;
	@tracked showBanner;
	@tracked intentBasedRespAttr;
	@tracked isAgentFirstResponse = false;
	@tracked generatedResponse;
	@tracked canShowDownvotePopover = false;
	@tracked sameLanguageNudgeDismissed = false;
	
	@tracked previewClicked;
	@tracked sameLanguageNudgeShown;

	autoTranslateFeedbackType = FeedbackFeatureType.AUTO_TRANSLATE;

	// Flags to track when both getReplyTemplate finally and onFroalaEditorInsert have been called
	@tracked getReplyTemplateCompleted = false;
	@tracked froalaEditorInsertCompleted = false;

	uuidForLangDetection = uuid();
	langDetectionTimeout;
	freddyTranslationUtil = new FreddyTranslationUtil({ isRichText: true });
	accLanguages = [...new Set([...this.currentAccount.secondaryLanguages, this.currentAccount.language])]; // primary + secondary
	atMention = null;

	get defaultGenerateRespIn() {
		const userLang = this.currentUser?.language;
		const accPrimary = this.currentAccount?.language;
		const preferredCode = this.accLanguages.includes(userLang) ? userLang : accPrimary;
		return this.respGenSupportedLangs.find(l => l.code === preferredCode);
	}

	freddyReplySuggesterChannels = ['responseSuggester', 'acknowledgementGenerator', 'moreInforGenerator', 'followupGenerator', 'confirmResolutionGenerator'];
	genRespSuggAttr = generateResponseSuggester;
	suggestedResponse = null;
	hasCsatSurveyServEnabled = this.currentAccount.hasTempFeature('csat_survey_serv');

	/** For New TRS (Reply using AI) */
	@tracked isResolutionFetching;
	@tracked isFollowUpAllowed;
	@tracked isResolutionUnavailable = this.canShowReplyUsingAi && !isPresent(this.suggestedSolutions) && !isPresent(this.suggestedGroups);
	hasReplyUsingAiFeature = ReplyUsingAiUtils.hasFeatureFlag(this.currentAccount);
	canShowReplyUsingAi = this.args.canShowReplyUsingAi;
	lastGeneratedRespLang = this.generateRespIn?.code;

	/**
	 * If suggest resolution has already been used in another comment, disable it further.
	 * We aren't resetting responseAlreadySuggested if the reply where it was already used was deleted.
	 * To mitigate this, we are always enabling suggest resolution if its the first response
	 * TODO: Overriding isAgentFirstResponse is a temp hack. responseAlreadySuggested should be fixed to show the right value from BE
	 */
	get isResolutionGiven() {
		return this.responseAlreadySuggested && !this.isAgentFirstResponse;
	}

	get isModernPage() {
		return window.mode === 'modern-ui';
	}

	get respGenSupportedLangs() {
		return LANGUAGES.filter(language => this.accLanguages.includes(language.code)).map(language => this.mapper(language)).sort((lang1, lang2) => lang1.label.localeCompare(lang2.label));
	}

	mapper(language) {
		setProperties(language, {
			label: language.name,
			code: language.code
		  })
		return language;
	}

	get ticketModel() {
		return this.args.ticketModel;
	}

	get froalaFieldOptions(){
		let options = this.conversation.froalaFieldOptions(this.replyModel, this.parentEntity.id, 'reply', this.replyEditorElementId, this.saveDraftAction, this.fromConversationCard, this.onFroalaEditorFocus);
		/** Watch for specific Froala toolbar option clicks, to reset the TRS ghost placeholder */
		if(this.canShowReplyUsingAi) {
			options.events = this.replyWithAi.createEditorEvents(RESTRICTED_TOOLBAR_OPTIONS_FOR_REPLY_WITH_AI);
		}
		return options;
	}

	get replyModel() {
		return this.args.replyModel;
	}

	get ticketUniqueIdForAnalytics() {
		return `${this.currentAccount.id}-${this.ticketModel?.id}`;
	}

	get freddySuggestions() {
		return this.args.freddySuggestions;
	}

	get suggestedSolutions() {
		return this.freddySuggestions?.solutions || [];
	}

	get suggestedGroups() {
		return this.freddySuggestions?.groups || [];
	}

	get suggestedFilteredArticles() {
		return this.freddySuggestions?.filteredArticles;
	}

	get showWritingAssistant() {
		return this.currentUser.hasWritingAssistantEnabled(this.ticketModel.workspaceId);
	}

	get hasCopilotForWorkspace() {
		return this.currentAccount.isFreddyCopilotEnabled && this.currentUser.hasAbility('freddy_co_pilot', this.ticketModel.workspaceId);
	}

	get hasFreddyTranslationsEnabled() {
		return this.currentAccount.hasFreddyConfig("freddy_translations_enabled");
	}

	get hasReplyTranslationFeature() {
		return this.hasCopilotForWorkspace && this.hasFreddyTranslationsEnabled && !this.isPrivateNoteReply;
	}

	get showCoPilotFooter() {
		return this.displayGenerateResponseBtn || this.showWritingAssistant || this.hasFreddyIntentBasedResponse || this.canShowReplyUsingAi;
	}

	/**
	 * In old TRS, when generate response was loading, we disabled the footer, so user couldn't access writing assistant or such while fetching gen response
	 * In new TRS, we fetch suggest response only on demand (dropdown open), so no need to disable
	 */
	get disableCopilotFooter() {
		return this.generateResponseInProgress && !this.hasResponseSuggesterChannel && !this.canShowReplyUsingAi;
	}

	get hasCc() {
		return (this.showCc || (this.replyModel.ccEmails && this.replyModel.ccEmails.length));
	}

	get hasBcc() {
		return (this.showBcc || (this.replyModel.bccEmails && this.replyModel.bccEmails.length));
	}

	get showCcField() {
		return !this.hideCcFromMkp && this.hasCc;
	}

	get showBccField() {
		return !this.hideBccFromMkp && this.hasBcc;
	}

	get showCcBtn() {
		return !this.hideCcFromMkp && !this.hasCc;
	}

	get showBccBtn() {
		return !this.hideBccFromMkp && !this.hasBcc;
	}

	get showRelatedTickets() {
		return this.currentAccount.hasFeature('related_tickets') && (this.ticketModel.hierarchy === 2);
	}

	get isSurveyEnabled() {
		return this.hasCsatSurveyServEnabled
			? (this.replyTemplateData.csat_survey)
			: this.replyTemplateData.show_satisfaction_survey;
	}

	get isSurveyMonkeyEnabled() {
		return this.replyTemplateData?.show_survey_monkey;
	}

	get showSurveyServToggleBtn() {
		return this.isSurveyEnabled && this.hasCsatSurveyServEnabled;
	}

	get hasBodyText() {
		return this.replyModel.body && (this.replyModel.body !== "" && this.replyModel.body.string !== "");
	}

	get ccEmailsLimitReached() {
		return this.replyModel.ccEmails?.length > EMAILS_LIMIT;
	}

	get bccEmailsLimitReached() {
		return this.replyModel.bccEmails?.length > EMAILS_LIMIT;
	}

	get enableReply() {
		return (this.hasBodyText && this.attachmentUploaded && !this.draftSavingInProgress && !this.disableReplyForTranslate) && !this.ccEmailsLimitReached && !this.bccEmailsLimitReached;
	}

	// New UX: show the footer only when the ticket language is different from the agent's language and translation is available. Hide it when a reply is being submitted.
	// Legacy UX: show the footer when the editor has content, a different language was detected, a target language is set, translation has not been deleted, and a reply is not being submitted.
	get showAutoTranslateFooter() {
		if (this.currentAccount.isTranslationImprovedUXEnabled) {
			const ticketLangDiffersFromAgent = this.ticketModel.ticketLang !== this.currentUser.language;
			const targetDiffersFromAgent = this.effectiveTranslationLanguageCode !== this.currentUser.language;
			const agentChoseTargetLang = isPresent(this.ticketModel.ticketLangChange);
			return (
				this.hasReplyTranslationFeature &&
				ticketLangDiffersFromAgent &&
				(targetDiffersFromAgent || agentChoseTargetLang) &&
				!this.isSubmitInProgress
			);
		}
		return this.hasBodyText && this.differentLangDetected && this.autoTranslateLanguage && !this.isTranslationDeleted && !this.isSubmitInProgress;
	}

	get disableReplyForTranslate() {
		return this.hasReplyTranslationFeature && (!this.isLangDetectionDone || this.isTranslationInProgress || this.hasTranslationError);
	}

	get requesterEmail() {
		return this.ticketModel.requester?.email;
	}

	get ticketFromEmail() {
		return this.ticketModel.fromEmail;
	}

	get convoEditorExternalData() {
		return this.args.convoEditorExternalDataHash;
	}

	get froalaEditorElementById() {
		let elementId = `${FROALA_EDITOR_UNIQE_ID_PREFIX}-${this.parentEntity.id}`;
		return document.getElementById(elementId);
	}

	get replyEditorElementId() {
		return `${REPLY_EDITOR_ID_PREFIX}${this.args.uniqueId}`;
	}

	get isRemoveQuotedTextEnabled() {
		let workspaceId = this.ticketModel.workspaceId || PRIMARY_WORKSPACE_DISPLAY_ID;
		const currentWs = this.workspaces.getWorkspaceObjectById(workspaceId);
		return currentWs?.preferences['remove_quoted_text'];
	}

	get fromConversationCard() {
		return this.args.fromConversationCard;
	}

	// private note reply
	get isPrivateNoteReply() {
		return this.fromConversationCard && this.args.conversation?.private;
	}

	get disableFromField() {
		return (this.marketplaceAdapter.interfaceFormProperties.ticket['reply-fromEmail-editable'] == false)
	}

	get hideCcFromMkp() {
		return this.marketplaceAdapter.interfaceFormProperties.ticket['reply-ccEmails-hidden'];
	}

	get hideBccFromMkp() {
		return this.marketplaceAdapter.interfaceFormProperties.ticket['reply-bccEmails-hidden'];
	}

	get isEditorDisabled() {
		return this.isSubmitInProgress || (this.generateResponseInProgress && !this.hasResponseSuggesterChannel) || this.generateWritingAssistantInProgress || this.isTranslationInProgress;
	}

	get updateCCFieldFromExternalAction() {
		return this.setFromExternalAction || this.updateCCFieldOnAtMention;
	}

// Returns the effective translation target language code.
// Uses ticketLangChange only when it is present and matches a known LANGUAGES entry; falls back to ticketLang.
	get effectiveTranslationLanguageCode() {
		const langChange = this.ticketModel.ticketLangChange;
		const isKnownLang = isPresent(langChange) && LANGUAGES.some((l) => l.code === langChange);
		return isKnownLang ? langChange : this.ticketModel.ticketLang;
	}


	get isTranslationImprovedUXEnabled() {
		return this.currentAccount.isTranslationImprovedUXEnabled;
	}

// Returns the display name for the current effective translation language code.
// Looks up the code in `LANGUAGES` and returns `name`; returns undefined if no match exists.
	get autoTranslateLanguage() {
		const language = LANGUAGES.find((lang) => lang.code === this.effectiveTranslationLanguageCode);
		return language?.name || '';
	}

	/** Same-language nudge under reply (improved UX): single { show, text } for popover; toggle tooltip disabled when show. */
	get sameLanguageNudge() {
		const detectedLang = this.detectedLanguage;
		const ticketLang = this.ticketModel.ticketLang;
		const ticketLangChange = this.ticketModel.ticketLangChange;

		const isSame =
			(ticketLang && detectedLang === ticketLang) ||
			(isPresent(ticketLangChange) && detectedLang === ticketLangChange);

	  if (!this.hasAgentTyped || !isSame || this.sameLanguageNudgeDismissed) {
			return { show: false, text: '' };
		}

		const language =
			LANGUAGES.find((lang) => lang.code === detectedLang)?.name;

		return {
			show: true,
			text: this.intl.t('fs.tickets.conversations.same_language_nudge', { language })
		};
	}

// Builds the "Change language" dropdown list by moving `ticketLang` to the top.
// The top entry is labeled via `translation_language_detected` ("{name} (Detected)"), followed by remaining languages in original order.

get translationLanguages() {
	const detectedCode = this.ticketModel.ticketLang;
	const detectedEntry = LANGUAGES.find((l) => l.code === detectedCode);

	if (!detectedEntry) {
		return LANGUAGES;
	}

	const remainingLanguages = LANGUAGES.filter((l) => l.code !== detectedCode);
	const list = [...remainingLanguages];

	list.unshift({
		...detectedEntry,
	 name: this.intl.t(
        'fs.tickets.conversations.translation_language_detected',
        { name: detectedEntry.name }
      ),
    });

	return list;
}

	get currentUserLanguage() {
		let languageCode = this.currentUser.userData?.language;
		return languageCode.includes('-') ? languageCode.split('-').map((code, index) => index === 1 ? code.toUpperCase() : code).join('-') : languageCode;
	}

	get hasFreddyIntentBasedResponse() {
		return this.currentAccount.isResponseSuggesterEnabled
			&& (this.currentAccount.skipFreddyAddonCheck || (this.currentAccount.isFreddyCopilotEnabled && this.currentUser.hasAbility('freddy_co_pilot', this.ticketModel.workspaceId)));
	}

	get generateResponseTooltip() {
		return this.generateResBtnDisabled
			? `fs.tickets.conversations.${this.generateResponseInProgress ? "related_articles_found" : "no_related_articles_found"}`
			: "fs.tickets.conversations.generate_response_success";
	}

	get hasResponseSuggesterChannel() {
		return this.intentBasedRespAttr.channel === 'responseSuggester';
	}

	get displayGenerateResponseBtn() {
		const hasNoSuggestedResponse = !this.getReplyTemplate.isRunning && !this.responseAlreadySuggested;
		return this.hasGenerateResponse && (this.isAgentFirstResponse || hasNoSuggestedResponse);
	}

	get isSolutionsQuickPreviewEnabled() {
		return this.currentAccount.hasTempFeature('mee_solutions_preview');
	}

	constructor() {
		super(...arguments);

		this.parentEntity = this.fromConversationCard ? this.args.conversation : this.ticketModel;

		if (!this.fromConversationCard) {
			// If reply has draft, set draft data to body
			this.replyModel.body = this.args.draftData;
			if (this.args.draftData) {
				this.hasDraft = true;
				if (this.hasReplyTranslationFeature) {
					// If the ticket already has the draft, detect the language upfront.
					this.prepareForLangDetection();
					this.detectLanguage();
				}
			}
			this.showInsertQuotedTextOption = this.args.showInsertQuotedTextOption;
		}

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

		if (this.isPrivateNoteReply) {
			this.getPvtNoteReplyTemplate.perform();
		}
		else {
			this.getReplyTemplate.perform();
		}

		this.setValidations();
		this.marketplaceAdapter.on(MarketplaceConstants.emitableEvents.setValue, this, this.setMarketplaceValue);
		this.bindKeyboardShortcutsContext();

		/** If parent convo button was clicked using TRS feature, this will be already set, else create a new unique tracker for this trs cycle */
		this.trsMetrics.conversationId = this.trsMetrics.conversationId || uuid();
	}

	bindKeyboardShortcutsContext() {
		this.ticketDetailsShortcutsService.context = {
			closeCurrentEditor: () => this.conversation.closeCurrentEditor(this.froalaEditorInstance, this.deleteReply)
		};
	}

	@action
	onUpdateSummary(fieldObject, fieldName, safeString) {
		set(fieldObject, fieldName, safeString);
		safeString = safeString?.toString();
		if (isEmpty(safeString) && this.isValidFeatureType) {
			this.clearFeedbackValues();
		}
		/*
  If improved translation UX is ON AND translation exists:
     - Clear translated content
     - Reset translation error
     (because user changed the text → old translation is no longer valid)
*/
		if (this.currentAccount.isTranslationImprovedUXEnabled && this.translatedContent) {
			this.translatedContent = null;
			this.hasTranslationError = false;
		}
	}

	@action
	clearFeedbackValues() {
		this.freddyFeedback.clearFeedbackValues();
	}

	get isValidFeatureType() {
		return [FeedbackFeatureType.REPLY_GENERATOR, FeedbackFeatureType.WRITING_ASSISTANT].includes(this.freddyFeedback.featureType);
	}

	initCtrlEnterService() {
		this.ctrlEnterService.initialize({
			container: this.replyEditorElementId,
			saveCallback: () => { this.enableReply && this.replyAction() }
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
		yield this.ticketModel.replyTemplate()
				.then((data) => {
					this.responseAlreadySuggested = data.reply_template?.response_suggested;
					this.suggestedResponse = data.reply_template?.generated_freddy_response;
					this.getReplyTemplateCompleted = true;

					if(this.froalaEditorInstance?.editor){
						this.onReplyTemplateSuccess(data.reply_template, data.meta);
					}
					else{
						this.replyTemplateApiData = data;
					}
				})
				.catch(() => {
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				})
	}).drop()) getReplyTemplate;

	@(task(function*() {
		yield this.args.conversation.privateNoteReplyTemplate()
			.then((data) => {
				if(this.froalaEditorInstance?.editor){
					this.onReplyTemplateSuccess(data.private_note_reply, data.meta);
				}
				else {
					this.replyTemplateApiData = data;
				}
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			})
	}).drop()) getPvtNoteReplyTemplate;

	/**
	 * This method is called whenever there are updates in the editor,
	 * so language detection and translation flows are initiated here.
	 */
	@(task(function*() {
		if (this.hasReplyTranslationFeature && !this.isTranslationDeleted) {
			this.prepareForLangDetection();
			if (this.translatedContent || this.hasTranslationError) {
				this.resetTranslation();
			}
			if (!this.isLangDetectionDone) {
				/**
				 * When this.isLangDetectionDone is false, the send button will be disabled.
				 * Triggering detectLanguage() here ensures that the language is detected immediately
				 * without waiting for the DRAFT_TIMEOUT delay.
				 *
				 * TODO:
				 * This triggers two language detection calls: one here and another after the timeout.
				 * Avoid the duplicate/redundant second call.
				 */
				this.detectLanguage();
			}
		}
		yield timeout(DRAFT_TIMEOUT);
		let bodyText = this.replyModel.body?.string || this.replyModel.body;
		bodyText = this.canShowReplyUsingAi ? this.replyWithAi.sanitizeFroalaBody(bodyText) : bodyText;
		if (bodyText) {
			this.isEditorDataChanged = this.oldReplyEditorData !== bodyText;
			if (this.isEditorDataChanged) {
				this.draftSavingInProgress = true;
				if (this.hasReplyTranslationFeature && !this.isTranslationDeleted) {
					this.detectLanguage();
				}
				yield this.ticketModel.saveDraft({"body": bodyText})
				.then(() => {
					this.hasDraft = true;
					this.args.updateReplyDraftData?.(bodyText, this.showInsertQuotedTextOption);
					this.oldReplyEditorData = bodyText;
					this.isEditorDataChanged = false;
				})
				.finally(() => {
					this.draftSavingInProgress = false;
				});
			} else {
				if (this.hasReplyTranslationFeature) {
					this.skipLangDetection();
				}
			}
		}
	}).restartable()) saveDraft;

	@task(function* (status, dropdown) {
		let ticketModelValidation = true;
		let areDynamicNFSFieldsValid = true;
		this.editErrors = false;

		if (status) {
			this.prevStatusBfreSendAndSet = this.ticketModel.changedAttributes()?.status?.[0] || this.ticketModel.status;
			ticketModelValidation = yield this.propertyForm.modelValidation(this.ticketModel, status);
			this.propertyForm.triggerDynamicNFSFieldsValidation();
			areDynamicNFSFieldsValid = this.propertyForm.areDynamicNonModelSchemaFieldsValid;
		}
		let replyValidations = yield this.replyModel.validate();
		let isValidPublicReply = replyValidations.validations.isValid && ticketModelValidation && areDynamicNFSFieldsValid;

		let filteredToEmails = this.conversation.getValidEmails(this.replyModel.toEmails);
		let isValidPrivateReply = isValidPublicReply && !isEmpty(filteredToEmails);

		let isEditorValid = this.isPrivateNoteReply ? isValidPrivateReply : isValidPublicReply;
		if (isEditorValid) {
			if (status) {
				this.ticketModel.brExecutor?.setFieldStates(this.ticketModel); // set BR field states
				this.propertyForm.triggerResetCustomFields();
			}
			this.isSubmitInProgress = true;

			let bodyContent = this.replyModel.body.string || this.replyModel.body;
			let body = this.canShowReplyUsingAi ? this.replyWithAi.sanitizeFroalaBody(bodyContent) : bodyContent;

			let requestHash = {
				'body': body,
				'from_email': this.replyModel.fromEmail,
				'add_to_related': this.replyModel.addToRelated,
				'send_survey': this.replyModel.sendSurvey,
				'send_sm_link': this.replyModel.sendSmLink,
				'response_suggested': this.replyModel.responseSuggested,
				'acknowledgement_generated': this.replyModel.ackGenerated,
				'freddy_message_id': this.replyModel.freddy_message_id,
				'more_info_generated': this.replyModel.moreInfoGenerated,
				'followup_generated': this.replyModel.followupGenerated,
				'confirm_resolution_generated': this.replyModel.resolutionGenerated,
				'conversation_from_summary': this.convoEditorExternalData?.parentType === FREDDY_SUMMARY_CONVO_TYPE
			};

			Object.keys(payloadForResponseSuggestions).forEach(key => {
				requestHash[key] = this.replyModel[payloadForResponseSuggestions[key]];
			})

			if(this.sharedAttachments.length) {
				requestHash['shared_attachments'] = this.sharedAttachments.map((attachment) => +attachment.id);
			}

			let additionalKeysHash = this.conversation.generateRequestHash(this.replyModel, status, this.parentCloudFiles, 'reply', this.ticketModel);
			requestHash = {...requestHash, ...additionalKeysHash };

			if (this.isPrivateNoteReply) {
				requestHash["private_note_reply"] = true;
				let filteredToEmails = this.conversation.getValidEmails(this.replyModel.toEmails);
				if (!isEmpty(filteredToEmails)) {
					requestHash["notify_emails"] = filteredToEmails;
				}
			}

			// scenario: when quoted text not expanded in reply model
			if(this.showInsertQuotedTextOption && this.replyModel.quotedText && !this.isRemoveQuotedTextEnabled) {
				requestHash["full_text"] = requestHash["body"] + this.replyModel.quotedText;
			}

			if (this.hasReplyTranslationFeature) {
				// Decides whether reply translation should run before send.
				// New UX: require auto-translate on, not deleted, and (target != agent language or manual language selection); Legacy: require auto-translate on, not deleted, and detected language mismatch.
				const baseCondition = this.isAutoTranslateEnabled && !this.isTranslationDeleted;
				const targetDiffersFromAgent = this.effectiveTranslationLanguageCode !== this.currentUser.language;
				const agentChoseTargetLang = isPresent(this.ticketModel.ticketLangChange);
				const shouldTranslate = this.currentAccount.isTranslationImprovedUXEnabled
					? baseCondition && (targetDiffersFromAgent || agentChoseTargetLang)
					: baseCondition && this.differentLangDetected;
				requestHash['translate_reply'] = shouldTranslate;
				if (shouldTranslate) {
					requestHash['detected_lang'] = this.detectedLanguage;
					if (this.translatedContent) {
						requestHash['translated_body'] = this.translatedContent;
						this.replySave(requestHash, status);
					} else {
						this.fetchTranslation({ requestHash, status });
					}
				} else {
					this.replySave(requestHash, status);
				}
			} else {
				this.replySave(requestHash, status);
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
	closeBanner() {
		this.showBanner = false;
		this.generateResponseError = null;
	}

	@action
	replySave(requestHash, status) {
		const freddy_generated_content_id = this.freddyAddons.getGeneratedTextId('reply_suggester');
		requestHash['freddy_message_id'] = freddy_generated_content_id;
		this.ticketModel.replySave(requestHash)
			.then((response) => {
				this.isSubmitInProgress = false;
				this.hasDraft = false;
				this.args.updateReplyDraftData?.("", true);
				this.args.convoCreateSuccessCallback({ type: 'reply', responseData: response.conversation, statusId: status, isUserAtMentioned: this.isCcAddedViaMention });

				this.propertyForm.checkAndResetStatus(this.ticketModel, status);
				if(this.replyModel.responseSuggested) {
					// Tracks the reply sent with the generated response to end users/requesters.
					trackInAnalytics({ eventName: 'trs-funnel-tracker', options: { response_used: true, ticketUniqueIdForAnalytics: this.ticketUniqueIdForAnalytics }});
				}
				run.next(() => {
					// Delete model to clear umcommitted data from ember model
					this.replyModel.unloadRecord();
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

	disableGenerateRespBtn() {
		this.generateResBtnDisabled = true;
		this.generateResponseInProgress = false;
	}

	resetGenerateResponseState() {
		this.generateResBtnDisabled = false;
		this.generateResponseInProgress = false;
		this.isResolutionFetching = false;
		// tracks trs-funnel-tracker event on successful generation of response
		trackInAnalytics({ eventName: 'trs-funnel-tracker', options: { response_generated: true, ticketUniqueIdForAnalytics: this.ticketUniqueIdForAnalytics }});
		const payload = {
			...this.freddyAddons.getTicketMetricsPayload(this.ticketModel.id, 'response_suggester', 'response_suggester_callback'),
			intent: 'response_suggester'
		};
		this.freddyAddons.logMetricsApi.perform({ path: '/response_suggester/click', payload });
	}

	onReplyTemplateSuccess(data, meta) {
		this.replyTemplateData = data;
		if (data.quoted_text) {
			// Appending EMPTY_PLACEHOLDER to move the cursor above quoted text content
			this.replyModel.quotedText = `${data.quoted_text} ${EMPTY_PLACEHOLDER}`;
		}

		if (this.bodyContentFromMkp) {
			this.insertMkpDataCB(this.bodyContentFromMkp);
		} else {
			// If reply has draft, draft data takes higher priority than template and signature.
			if (!this.fromConversationCard && !this.hasDraft && data.template) {
				this.replyModel.template = data.template;
				// Check whether run next can be used here
					sendEvent(this.froalaEditorElementById, EVENT_INSERT_TEMPLATE);
			}

			if (!this.hasDraft && meta?.signature) {
				this.replyModel.signature = meta.signature;
				// Check whether run next can be used here
					sendEvent(this.froalaEditorElementById, EVENT_INSERT_SIGNATURE);
			}

			if (this.fromConversationCard && data.quoted_text && !this.isPrivateNoteReply) {
					this.insertQuotedText();
			}

			if (this.froalaEditorInstance?.editor) {
					this.setCursorPositionforEditor(this.froalaEditorInstance);
			}
		}

		let options = additionalResponseSuggestions(this.intl);
		let hasFollowupEnabled = meta.follow_up;
		this.isFollowUpAllowed = hasFollowupEnabled;

		this.isAgentFirstResponse = meta.first_response;

		if (this.hasGenerateResponse && !isPresent(this.suggestedSolutions) && !isPresent(this.suggestedGroups)) {
			this.disableGenerateRespBtn();
		}

		/**
		 * In TRS-v5 phase, we will be triggering generate response API call on reply click event
		 * trigger generateResponseAction() only when cache is empty
		 * Else fetch the generated response from cache
		 */
		if (!this.fromConversationCard && this.hasGenerateResponse && (!this.responseAlreadySuggested || (this.isAgentFirstResponse && this.responseAlreadySuggested))) {
			/**
			 * Tracks trs-funnel-tracker event on reply click
			 * This event is tracked only for users with Freddy Copilot enabled
			 * and if the generate reply button is visible.
			 *  */
			trackInAnalytics({ eventName: 'trs-funnel-tracker', options: { reply_clicked: true, ticketUniqueIdForAnalytics: this.ticketUniqueIdForAnalytics }});
			if(!this.generateResBtnDisabled) {
				this.intentBasedRespAttr = this.genRespSuggAttr;
				if(this.suggestedResponse) {
					this.generatedResponse = this.suggestedResponse;
					this.resetGenerateResponseState();
				} else {
					this.generateResBtnDisabled = true;
					this.generateResponseInProgress = true;
					if (!this.hasReplyUsingAiFeature) {
						// While details page load, generate response suggester channel is skipped and hence it is not subscribed.
						// To avoid this, a timeout is added
						run.later(() => {
							this.generateResponseAction(this.intentBasedRespAttr);
						}, RESPONSE_SUGGESTER_SUBSCRIPTION_TIMEOUT);
					}
				}
			}
		}

		if (this.hasCsatSurveyServEnabled && this.froalaEditorInstance) {
			run.next(() => {
				/**
				 * To ensure the survey is not editable in the reply editor,
				 * adding contenteditable="false" directly in the backend introduces issues, as the HTML attributes are sanitized during draft saving. Adding it here minimizes the impact.
				 *
				 * Place this code inside run.next because the data insertion occurs in run.next. Therefore, it is necessary to include this logic within run.next
				 */
				const csatSurveyEmailEmbedContent = this.froalaEditorInstance.editor?.el?.querySelector?.('.freshdesk_satisfaction_survey.csat_survey');
				csatSurveyEmailEmbedContent?.setAttribute("contenteditable", false);

				this.removeSurveyEmbeddedLinks();
			});
		}

		this.options = options.map(option => {
			if (RESOLVED_STATES.includes(TICKET_STATUSES[this.ticketModel.status]) && option.path !== 'confirm_resolution') {
				return { ...option, disabled: true };
			} else if (option.path === 'follow_up' && !hasFollowupEnabled) {
				return { ...option, disabled: true };
			}
			return option;
		});

		// For private note reply, to email field is editable
		this.replyModel.toEmails = this.conversation.buildSavedEmailObject(data.notify_emails);

		let ccEmailArrayFromMkp = this.marketplaceAdapter.interfaceFormProperties['ticket']['reply-ccEmails-value'];
		let bccEmailArrayFromMkp = this.marketplaceAdapter.interfaceFormProperties['ticket']['reply-bccEmails-value'];

		// To show saved cc and bcc recieved in response data along with locally added cc and bcc emails
		let exsistingCcArray = ccEmailArrayFromMkp || (this.args.savedReplyCc?.length ? this.args.savedReplyCc : data.cc_emails);
		let exsistingBccArray = bccEmailArrayFromMkp || (this.args.savedReplyBcc?.length ? this.args.savedReplyBcc : data.bcc_emails);
		this.replyModel.ccEmails = A(this.conversation.buildSavedEmailObject(exsistingCcArray));
		this.replyModel.bccEmails = this.conversation.buildSavedEmailObject(exsistingBccArray);

		this.showEmailFields = true;
		this.replyTemplateApiData = {};
		this.replyTemplateCompleted = true;

		if (this.args.replyUsingAiOtherOptionId) {
			this.onOtherOptionSelect(this.args.replyUsingAiOtherOptionId, true);
		}

		this.editorPostLoadCallback();
	}

	setValidations() {
		let validationFields = {
			'body': validator('presence', true)
		};
		if (this.isPrivateNoteReply) {
			validationFields['toEmails'] = validator('presence', true)
		}
		let validations = buildValidations(validationFields);
		if(this.replyModel) {
			this.replyModel.reopen(validations);
		}
	}

	generateFromOptions() {
		let workspaceID = this.currentAccount.isMultiWorkspaceMode ? this.ticketModel.workspaceId : null;
		this.fromOptions = this.conversation.generateFromOptions(this.emailConfigs, workspaceID);
		let selectedFromEmail = this.conversation.getSlectedFromEmail(this.fromOptions, this.ticketModel.emailConfigId);

		let fromEmailValFromMkp = this.marketplaceAdapter.interfaceFormProperties['ticket']['reply-fromEmail-value'];
		if (fromEmailValFromMkp) {
			let validFromOption = this.conversation.fromValueFromMkp(this.fromOptions, fromEmailValFromMkp);
			selectedFromEmail = validFromOption || selectedFromEmail;
		}

		if (selectedFromEmail) {
			this.replyModel.fromEmail = selectedFromEmail.value;
			this.selectedFromOption = selectedFromEmail;
		}
	}
	/*
		set generation in progress as false and show error near the Generate response button
	*/
	generateResponseErrorCallback(errorCode) {
		this.isResolutionFetching = false;
		this.isResolutionUnavailable = true;

		if (this.hasResponseSuggesterChannel) {
			this.disableGenerateRespBtn();
			return;
		} else {
			this.generateResponseError = this.intl.lookup(`freddy_ai_common.errors.${errorCode}`) ?? this.intl.t('fs.tickets.conversations.generate_response_failed');
		}
		this.generateResponseInProgress = false;
		this.showBanner = true;
	}

	@action
	handleRespSuggestionLangChange(language) {
		this.generateRespIn = language;
		//In TRS v5, we will detect language changes and trigger the generate response API to ensure that the generated response is in the selected language.
		// In reply using AI, call will be made on demand on dropdown open, so no need to autocall gen response on lang change immediately
		if (this.displayGenerateResponseBtn && !this.generateResBtnDisabled && !this.hasReplyUsingAiFeature) {
			this.generateResBtnDisabled = true;
			this.generateResponseAction(this.genRespSuggAttr);
		}

		if (this.canShowReplyUsingAi) {
			this.suggestedResponse = null;
		}
	}

	@action
	handleGenerateResponseClick() {
		// Tracks the number of times generate response button is clicked.
		trackInAnalytics({ eventName: 'trs-funnel-tracker', options: { generate_response_clicked: true, ticketUniqueIdForAnalytics: this.ticketUniqueIdForAnalytics }});
		this.intentBasedRespAttr = this.genRespSuggAttr;
		// Trigger a BE API on click of generate response button so that the TRS usage can be tracked properly.
		this.ticketModel.generateCopilotReport().catch(() => {});
		this.insertGeneratedResponseInReplyEditor(this.generatedResponse);
	}

	getSuggestedSolutionsToInsert(response) {
		return response.articles_used?.length
			? response.articles_used.map(article => this.suggestedSolutions.find(solution => solution.id == article.id))
			: [];
	}

	/*
		request response summary to chat GPT
	*/
	generateResponse() {
		let targetLanguage = (this.hasReplyTranslationFeature ? this.currentUserLanguage : this.generateRespIn?.code) || 'en';
		let params = {
			articles: this.suggestedSolutions.map(article => article.id),
			groups: this.suggestedGroups.map(group => group.id),
			target_lang: targetLanguage
		}
		if (this.suggestedFilteredArticles) {
			params.filtered_articles = this.suggestedFilteredArticles;
		}
		let generateResp = this.ticketModel.generateArticleSummary.bind(this.ticketModel);

		if(this.intentBasedRespAttr.path !== 'generateArticleSummary') {
			params = { target_lang: targetLanguage };
			generateResp = this.ticketModel.generateIntentBasedResponseAction(this.intentBasedRespAttr.path).bind(this.ticketModel);
		}

		generateResp(params)
			.then(response => {
				// cached data present in FS BE
				if (response.generated_text) {
					if(this.hasResponseSuggesterChannel) {
						this.generatedResponse = response;
						this.resetGenerateResponseState();
					} else {
						this.generateResponseInProgress = false;
						this.insertGeneratedResponseInReplyEditor(response);
					}
				}
				// wait for response from RTS
				else {
					// Unsubscribe from RTS channel post timeout
					this.delayedRtsUnsubscribe = later(() => {
						this.freddyRts.unSubscribeFreddyChannel(
							this.generateResponseErrorCallback.bind(this),
							this.intentBasedRespAttr.channel
						);
					}, RESPONSE_SUGGESTER_TIMEOUT);
				}
			})
			.catch(() => {
				this.freddyRts.unSubscribeFreddyChannel(
					this.generateResponseErrorCallback.bind(this),
					this.intentBasedRespAttr.channel
				)}
			);
	}

	insertGenerateReplyContent(params, response) {
		// Opens editor and inserts content
		this.updateReplyEditorContent(params);
		this.freddyAddons.setGeneratedTextId('reply_suggester', response?.prompt_io_trace_id);
		this.freddyFeedback.setFeedbackValues(response.prompt_io_trace_id, FeedbackFeatureType.REPLY_GENERATOR, this.ticketModel?.id, 'Ticket');

		// set value in reply model to be sent on reply submit.
		this.replyModel[channelMapping[this.intentBasedRespAttr.channel]] = true;
		this.hasResponseSuggesterChannel && response.message_id && (this.replyModel.freddy_message_id = response.message_id);

		if (this.generateResponseApiDataFromBar) {
			this.generateResponseInProgress = false;
		}
	}

	/*
		insert generated response in reply editor
	*/
	insertGeneratedResponseInReplyEditor(response) {
		let errors = response.errors || {};
		let isEmptyResponse = !response.generated_text;
		let hasErrors = Object.keys(errors).length || isEmptyResponse;
		this.generateResponseInProgress = false;

		let insertParams = {
			editorType: 'reply',
			parentType: FREDDY_SOL_CONVO_TYPE,
			dataHash: {
				data: response.generated_text,
				articles: (this.intentBasedRespAttr.channel === 'responseSuggester') ? this.getSuggestedSolutionsToInsert(response) : [],
				type: 'content',
				isMLSuggested: true
			}
		}

		if (this.hasResponseSuggesterChannel || this.args.generateResponseApiDataFromBar) {
			this.insertGenerateReplyContent(insertParams, response);
		} else {
			this.freddyRts.unSubscribeFreddyChannel(() => {
				if (hasErrors) {
					this.generateResponseErrorCallback(errors.code);
				} else {
					this.insertGenerateReplyContent(insertParams, response);
				}
			}, this.intentBasedRespAttr.channel);
		}
	}

	/*
		RTS message handler
	*/
	receiveResponseFromRTS(data) {
		let msg = JSON.parse(data.msg);

		cancel(this.delayedRtsUnsubscribe);
		/**
		 * When TRS-v5 flag enabled, capture the generated text and error.
		 * insertGeneratedResponseInReplyEditor() will be triggered on clicking the 'Generate Reply' button.
		 */
		if (this.hasResponseSuggesterChannel) {
			this.generatedResponse = msg;
			let isEmptyResponse = !msg.generated_text;
			let hasErrors = Object.keys(msg.errors ?? {}).length || isEmptyResponse;
			this.freddyRts.unSubscribeFreddyChannel(() => {
				// callback post unsubscription
				if (hasErrors) {
					this.generateResponseErrorCallback(msg.errors?.code);
				} else {
					this.resetGenerateResponseState();
				}
			}, 'responseSuggester');
		} else {
			this.insertGeneratedResponseInReplyEditor(msg);
			this.isResolutionFetching = false;
		}
	}

	/*
	We are using evented service and it is initialised in constructor
	*/
	setMarketplaceValue(options) {
		let subField = options.subField;
		if (options.field === 'reply' && MarketplaceConstants.ALLOWED_MKP_FIELDS["reply_form"].includes(subField)) {
			let emailArray;
			if (MKP_CC_BCC_FIELDS.includes(subField)) {
				this.setFromExternalAction = true;
				emailArray = A(this.conversation.buildSavedEmailObject(options.fieldValue));
			} else if (subField === 'fromEmail') {
				let validFromOption = this.conversation.fromValueFromMkp(this.fromOptions, options.fieldValue);
				if (validFromOption) {
					emailArray = validFromOption.value;
					this.selectedFromOption = validFromOption;
				}
			}
			if (!(this.replyModel.isDestroyed || this.replyModel.isDestroying)) {
				if(MKP_CC_BCC_FIELDS.includes(subField) || isPresent(emailArray)) {
					set(this.replyModel, subField, emailArray);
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
			if (options.retainCursorPosition) saveAndRestoreCursorPosition(editor, this.conversation);

			let replyContent = this.currentTheme.getLightThemeContent(editor.html.get());
			this.replyModel.body = this.conversation.updatedEditorDataFromMkp(options, replyContent);
			this.conversation.resetCursorPosition(this.froalaEditorInstance);
			this.saveDraft.perform();
		}
	}

	@action
	replyAction(status, dropdown) {
		if(!this.isSubmitInProgress) {
			sendEvent(this.froalaEditorElementById, 'wrapFont');
			this.dispatchAction.perform(status, dropdown);
			if (this.canShowReplyUsingAi) {
				this.trsMetrics.logSendAction();
			}
		}

	}

	@action
	deleteReply() {
		if (!this.fromConversationCard && this.hasDraft) {
			this.cancelDraftToggle = true;
		}
		else {
			this.args.cancelAction('reply', this.replyModel);
		}
	}


	detectLanguage() {
		conditionalLogger.log(`📝 ticketLang: ${this.ticketModel.ticketLang}`);
		if (this.ticketModel.ticketLang && !this.freddyTranslations.isSupportedLang(this.ticketModel.ticketLang)) {
			// No need to detect if ticket language itself is unsupported
			this.isLangDetectionDone = true;
			return;
		}

		const fullTextContent = this.getTextContent();

		if ((fullTextContent.length < MIN_TEXT_FOR_DETECTION) || (this.detectedLanguage && fullTextContent.length > MAX_TEXT_FOR_DETECTION)) {
			// Skip detection if not enough characters for detection, or
			// detection is already done and text exceeds 200 characters
			this.isLangDetectionDone = true;
			return;
		}

		// Getting the first 1000 text characters for language detection
		const text = fullTextContent.trim().substring(0, 1000);

		const content = {
			text,
			ref: {
				id: this.uuidForLangDetection
			}
		}

		// Clear any existing timeout before setting a new one
		if (this.langDetectionTimeout) {
			clearTimeout(this.langDetectionTimeout);
		}

		this.langDetectionTimeout = setTimeout(() => {
			// Fallback if onDetect is not called within the timeout
			if (!this.isLangDetectionDone) {
				conditionalLogger.log('📝 Language detection timeout 🕒');
				this.isLangDetectionDone = true; // If detection fails for any reason, we should not keep the Send button disabled
			}
		}, LANGUAGE_DETECTION_TIMEOUT);

		this.freddyTranslations.detect(content, this.onDetect.bind(this));
	}

	@action
	onDetect(detectedLanguage) {
		conditionalLogger.log(`📝 detectedLanguage: ${detectedLanguage}`);
		// Clear the timeout as detection succeeded
		clearTimeout(this.langDetectionTimeout);
		this.isLangDetectionDone = true;

		// check if the language of the content is different from the ticket language
		this.differentLangDetected = this.ticketModel.ticketLang
			&& this.freddyTranslations.isSupportedLang(detectedLanguage)
			&& this.ticketModel.ticketLang !== detectedLanguage;
		this.detectedLanguage = detectedLanguage;
	}

// `reply_translation_toggle_disabled = !value` via API, then reloads ticket on success or shows error on failure.
	@action
	toggleAutoTranslate(value) {
		this.isAutoTranslateEnabled = value;

		this.ticketModel
			.updateReplyTranslationUserPreferences({
				ticket_user_preferences: {
					reply_translation_toggle_disabled: !value,
					preview_clicked: this.previewClicked,
					has_translation_error: this.hasTranslationError,
					same_language_nudge_shown: this.sameLanguageNudgeShown
				}
			})
			.then(() => {
				if (!value) {
					this.translatedContent = null;
					this.hasTranslationError = false;
					this.isTranslationInProgress = false;
					this.canShowDownvotePopover = !this.sameLanguageNudge.show;
				} else {
					this.closeDownvotePopover();
				}
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				this.isAutoTranslateEnabled = !value;
			});
	}

	submittedReason = (reasons) => {
		const { reasons: selectedFeedback, comment } = this.freddyFeedback.processDownvoteReasons(reasons);
		this.freddyFeedback.submitFeedback({
			featureType: FeedbackFeatureType.AUTO_TRANSLATE,
			sentiment: FeedbackSentiments.NEGATIVE,
			metadata: {
				context_id: this.ticketModel?.displayId,
				parent_context_id: this.ticketModel?.displayId,
				parent_context_type: 'ticket',
				note_id: this.trsMetrics.conversationId,
				...(selectedFeedback ? { selected_feedback: selectedFeedback } : {}),
				...(comment ? { additional_feedback: comment } : {})
			}
		});
		this.closeDownvotePopover();
	}

	@action
	closeDownvotePopover() {
		this.canShowDownvotePopover = false;
	}

	@action
	markSameLanguageNudgeShown() {
		this.sameLanguageNudgeShown = true;
	}

	@action
	closeSameLanguageNudge() {
		this.sameLanguageNudgeShown = true;
		this.sameLanguageNudgeDismissed = true;
	}

	handleOutsideClick = (event) => {
		const toggleAnchor = document.querySelector('.translation-same-lang-nudge');
		if (toggleAnchor && !toggleAnchor.contains(event.target) && this.canShowDownvotePopover) {
			this.closeDownvotePopover();
		}
	}

// Handles "Change language": closes the dropdown, clears current translation state,
// then persists the selected `lang.code` via the detected-language API, reloads the ticket on success, and shows an error on failure.
	@action
	changeTranslationLanguage(lang, dropdown) {
		dropdown.actions.close();
		this.ticketModel
			.updateDetectedLanguage({ from_language: lang.code })
			.then(() => {
				this.translatedContent = null;
				this.hasTranslationError = false;
				this.ticketModel.reload();
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});
	}

	@action
	fetchTranslation(requestParams) {
		this.previewClicked = true;
		const payload = this.freddyAddons.getTicketMetricsPayload(this.ticketModel.id, 'translator', 'reply_translated');
		this.freddyAddons.logMetricsApi.perform({ path: '/translator/click', payload });
		const content = this.getContentWithoutQuoted(this.replyModel.body).innerHTML;

		const toTranslate = this.freddyTranslationUtil.getTranslateArray(content);
		this.isTranslationInProgress = true;

		const uuidForTranslation = uuid();
		const toLanguage = this.effectiveTranslationLanguageCode;
		this.freddyTranslations.translate(toTranslate, uuidForTranslation, this.onTranslationReceived.bind(this, requestParams), toLanguage);
  }

	@action
	onTranslationReceived(requestParams, translation) {
		conditionalLogger.log(`📜 Translation received: ${translation}`);
		this.isTranslationInProgress = false;

		if (translation.length === 0) {
			this.hasTranslationError = true;
			if (requestParams) {
				this.isSubmitInProgress = false;
			}
			return;
		}

		this.hasTranslationError = false;
		this.translatedContent = this.freddyTranslationUtil.updatedContent(translation);

		if (requestParams) {
			requestParams.requestHash['translated_body'] = this.translatedContent;
			this.replySave(requestParams.requestHash, requestParams.status);
		}
	}

	@action
	deleteTranslation() {
		this.cancelTranslationToggle = true;
	}

	@action
	confirmDeleteTranslation() {
		this.isTranslationDeleted = true;
		this.hasTranslationError = false;
		this.translatedContent = '';
		this.cancelTranslationToggle = false;
		if (this.isTranslationImprovedUXEnabled) {
			this.isAutoTranslateEnabled = false;
			this.closeDownvotePopover();
		}
	}

	/**
	 * We will detect the language only if a minimum number of characters are present in the note.
	 * This will prevent incorrect detections that happen when there are very few characters present.
	 * When it reaches that minimum number of characters, we will detect the language and
	 * keep the Send button disabled until detection is complete.
	 */
	prepareForLangDetection() {
		const text = this.getTextContent();
		if (text.length < MIN_TEXT_FOR_DETECTION) {
			// Reset detection and mark as done as text is too short; Send button will be enabled
			this.resetLangDetection();
			this.isLangDetectionDone = true;
		} else if (!this.detectedLanguage) {
			// If sufficient text is present but no language is detected yet, Send button will be disabled
			this.isLangDetectionDone = false;
		}
	}

	/**
	 * Method to be called if `detectLanguage` was not required after `prepareForLangDetection` had been called
	 */
	skipLangDetection() {
		const text = this.getTextContent();
		if (text.length < MIN_TEXT_FOR_DETECTION || this.detectedLanguage) {
			this.isLangDetectionDone = true;
		} else {
			this.detectLanguage();
		}
	}

	resetLangDetection() {
		this.differentLangDetected = false;
		this.detectedLanguage = null;
	}

	resetTranslation() {
		const oldContent = this.getContentWithoutQuoted(this.oldReplyEditorData)?.innerHTML;
		const newContent = this.getContentWithoutQuoted(this.replyModel.body)?.innerHTML;
		if (oldContent !== newContent) {
			this.isTranslationInProgress = false;
			this.hasTranslationError = false;
			this.translatedContent = '';
		}
	}

	getTextContent() {
		const textContent = this.getContentWithoutQuoted(this.replyModel.body).textContent || '';
		return textContent.trim();
	}

	getContentWithoutQuoted(content) {
		const domParser = new DOMParser();
		const documentNode = domParser.parseFromString(content, 'text/html');

		// Remove quoted text
		const quotedText = documentNode.querySelector('.freshdesk_quote');
		if (quotedText) {
			while (quotedText.nextSibling) {
				quotedText.nextSibling.remove();
			}
			quotedText.remove();
		}

		// Remove the last element if it's an empty div (this div is removed when quoted text is opened)
		const lastChild = documentNode.body.lastElementChild;
		if (lastChild && lastChild.tagName === 'DIV' && lastChild.innerHTML.trim() === '') {
			lastChild.remove();
		}

		return documentNode.body;
	}

	@action
	setGenerateAssistantInProgress(disabled) {
		this.generateWritingAssistantInProgress = disabled;
	}

	/*
		action called on Generate response button click
	*/
	@action
	generateResponseAction(type) {
		this.intentBasedRespAttr = type;
		this.generateResponseInProgress = true;
		this.generateResponseError = null;

		/*
			Flow:
			1) subscribe to RTS channel
			2) trigger generate_response api call
			3) if cached value present in FS BE, consume response of generate_response api call, unsubscribe channel
			and add summary to reply
			4) if cached value not present, wait for summary from RTS, , unsubscribe channel
			and add summary to reply
		*/

		this.freddyRts.subscribeFreddyChannel(
			this.generateResponse.bind(this), // triggers generate response call post RTS channel subscription
			this.receiveResponseFromRTS.bind(this), // RTS messge handler method
			this.intentBasedRespAttr.channel
		);
	}

	@action
	clearDraft() {
		this.ticketModel.clearDraft()
		.then(() => {
			this.hasDraft = false;
			this.args.cancelAction('reply', this.replyModel);
			this.args.updateReplyDraftData?.("", true);
		});
	}

	@action
	onFromChange(field) {
		this.selectedFromOption = field;
		this.replyModel.fromEmail = field.value;
	}

	@action
	onDragEnter() {
		this.allowDragAndDrop = true;
	}

	@action
	toggleCc() {
		this.showCc = true;
		let fieldSelector = this.intl.formatMessage(EDITOR_FIELD_SELECTOR, {fieldType: "cc", editorType: "reply"})
		this.conversation.focusField(fieldSelector, this.replyEditorElementId);
	}

	@action
	toggleBcc() {
		this.showBcc = true;
		let fieldSelector = this.intl.formatMessage(EDITOR_FIELD_SELECTOR, {fieldType: "bcc", editorType: "reply"})
		this.conversation.focusField(fieldSelector, this.replyEditorElementId);
	}

	@action
	clearCc() {
		this.showCc = false;
		this.replyModel.ccEmails = A([]);
	}

	@action
	clearBcc() {
		this.showBcc = false;
		this.replyModel.bccEmails = [];
	}

	@action
	onCcChange(ccEmails) {
		this.replyModel.ccEmails = A(ccEmails);
	}

	@action
	onBccChange(bccEmails) {
		this.replyModel.bccEmails = bccEmails;
	}

	@action
	onToChange(toEmails) {
		this.replyModel.toEmails = toEmails;
	}

	// updateAttachments callback after successfull attachment upload invoked from attachment component
	@action
	updateAttachments(fileIds, actionType, totalFileCount) {
		let files = this.store.peekAll('attachment').filter(file => fileIds.includes(file.id));
		this.replyModel.attachments = files;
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
		this.replyModel.cloudFiles.pushObject(cloudFiles);
		A(this.cloudFiles).pushObject(cloudFiles);
	}

	@action
	deleteCloudFile(targetFile){
		A(this.cloudFiles).removeObject(targetFile);
		this.parentCloudFiles = this.parentCloudFiles.filter(file => file.id != targetFile.id);
		this.replyModel.cloudFiles.removeObject(targetFile);
	}

	@action
	deleteAttachment(targetFile){
		this.attachments.removeObject(targetFile);
		// this.attachmentUploaded = true;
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
		this.updateReplyEditorContent();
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
	updateReplyEditorContent(editorData) {
		let params = {
			convoEditorExternalData: editorData || this.convoEditorExternalData,
			froalaEditorElementById: this.froalaEditorElementById,
			convoModel: this.replyModel,
			ticketModel: this.ticketModel,
			conversationsCount: this.args.conversationsCount,
			insertCannedResponseCB: this.insertCannedResponseCB,
			insertSolutionCB: this.insertSolutionCB,
			insertMkpDataCB: this.insertMkpDataCB
		}
		this.updateReplyParams = params;
		if(this.editorCallbackCompleted && this.replyTemplateCompleted){
			this.conversation.updateEditorContentWithExternalData(params);
			this.conversation.focusEditor(this.replyEditorElementId);
			if (editorData) {
				this.saveDraftAction();
			}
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
	updateSharedAttchments(attachments) {
		attachments.forEach(attachment => {
			if(!this.sharedAttachments.includes(attachment)) {
				this.sharedAttachments.pushObject(attachment);
			}
		});
	}

	// Insert data on editor for 'openReply' interface API
	@action
	insertMkpDataCB(data) {
		this.bodyContentFromMkp = data;
		if (this.froalaEditorInstance) {
			this.replyModel.body = data;
			this.conversation.resetCursorPosition(this.froalaEditorInstance);
			this.saveDraft.perform();
		}

	}

	@action
	insertQuotedText() {
		sendEvent(this.froalaEditorElementById, EVENT_INSERT_QUOTED_TEXT);
		//sets the cursor position at the beginning of first element after inserting the quote
		this.setCursorPositionforEditor(this.froalaEditorInstance);
		this.showInsertQuotedTextOption = false;

		/**
		 * Remove the survey embedded links in the quoted text to avoid agent submitting he survey
		 * Place this code inside run.next because the data insertion occurs in run.next. Therefore, it is necessary to include this logic within run.next
		 *
		* Case 1: When the reply editor initializes, the backend provides
		* survey-embedded content. We programmatically set the DOM attributes to make this content non-editable.
		* Case 2: For existing reply drafts containing survey links, we
		* apply the same non-editable attributes to preserve the survey editable.
		*/
		if (this.hasCsatSurveyServEnabled && this.froalaEditorInstance) {
			run.next(() => {
				this.removeSurveyEmbeddedLinks();
			});
		}
	}

	@action
	removeQuotedText() {
		this.showInsertQuotedTextOption = false;
		this.args.updateReplyDraftData?.((this.replyModel.body.string || this.replyModel.body), this.showInsertQuotedTextOption)
	}

	@action
	saveDraftAction() {
		if (!this.fromConversationCard) {
			this.saveDraft.perform();
		}
	}

	@action
	writingAssistantCallback(response) {
		// Need to fetch HTML and set it to the body, as this is not handled inside replaceSelectedContent in Writing Assistant.
		const editorInstance = this.froalaEditorInstance;
		editorInstance.args.object['body'] = editorInstance.editor.html.get();
		this.saveDraftAction();
		this.freddyFeedback.setFeedbackValues(response.prompt_io_trace_id, FeedbackFeatureType.WRITING_ASSISTANT, this.ticketModel?.id, 'Ticket');
	}

	@action
	toggleSolution(value) {
		this.showInsertSolutionModal = value;
	}

	@action
	onFroalaEditorInsert(editorInstance) {
		this.froalaEditorInstance = editorInstance;
		this.froalaEditorInsertCompleted = true;
		this.insertGhostTRSWhenReady();

		if(this.replyTemplateApiData){
			let { reply_template, meta, private_note_reply } = this.replyTemplateApiData
			this.onReplyTemplateSuccess(reply_template || private_note_reply, meta);
		}
		else {
			this.setCursorPositionforEditor(editorInstance);
		}
		// Updating reply editor content on external events while opening the editor itself
		// Like inserting solutions/canned response/Similar incidents from freddy suggestions
		if (!this.fromConversationCard) {
			this.updateReplyEditorContent();

			// contentChanged event is not firing if content is changed without pressing Enter due to selection.save (Existing froala issue).
			// Using keyup event to listen to content change in editor (not through external action)
			this.froalaEditorElementById?.addEventListener('keyup', (event) => {
				let interactingWithGhostText = ['Tab', 'ArrowRight', 'ArrowLeft', 'ArrowUp', 'ArrowDown'].includes(event.key);
				let isGhostTextDropdown = event.target.className.includes('basic-dropdown-item')
				if (!interactingWithGhostText && !isGhostTextDropdown) {
					this.saveDraftOnKeyup(editorInstance);
				}
			});

			if (this.hasReplyTranslationFeature) {
				editorInstance.editor.events.on('paste.after', () => {
					this.resetLangDetection();
				});
			}
		}
		this.args.onEditorInsert?.();
		this.editorCallbackCompleted = true;
		this.initAtMention(editorInstance.editor);

		if (this.args.generateResponseApiDataFromBar) {
			/** If uncached, apiData contains RTS string inside msg. If already cached, backend sends generated_text already parsed */
			this.generatedResponse =
				this.args.generateResponseApiDataFromBar?.msg ?
					safeJsonParse(this.args.generateResponseApiDataFromBar?.msg) :
					this.args.generateResponseApiDataFromBar;
			this.onSuggestResolutionSelect(true);
		}
	}

	@action
	editorPostLoadCallback(){
		if(this.updateReplyParams){
			this.conversation.updateEditorContentWithExternalData(this.updateReplyParams);
			this.conversation.focusEditor(this.replyEditorElementId);
		}
		this.updateReplyParams = null;
	}

	@action
	saveDraftOnKeyup(editor) {
		editor.args.object['body'] = this.currentTheme.getLightThemeContent(editor.editor.html?.get());
		this.hasAgentTyped = true;
		this.saveDraftAction();
	}

	@action
	setCursorPositionforEditor(editorInstance) {
		if (this.isPrivateNoteReply) {
			editorInstance.editor.selection.setAtStart(editorInstance.editor.$el.get(0));
			editorInstance.editor.selection.restore();
			run.next(() => this.insertGhostTRSWhenReady());
		} else {
				run.next(() => {
					let cursorImg;
					const editorContainer = document.querySelector(this.replyEditorElementId);
					cursorImg = editorContainer?.querySelector(TEMPLATE_CURSOR_IMAGE_SELECTOR) ?? document.querySelector(TEMPLATE_CURSOR_IMAGE_SELECTOR);
					if (cursorImg) {
						this.conversation.setCursorPositionAtEnd(cursorImg);
					} else { //Draft use case
						editorInstance.editor.selection.setAtStart(editorInstance.editor.$el.get(0));
					}
					this.conversation.scrollToEditorTop(editorInstance, false);

					editorInstance.editor.selection.restore();

					if(cursorImg) {
							var n = document.createRange();
							n.selectNode(cursorImg);
							n.deleteContents();
						}
					this.insertGhostTRSWhenReady();
			});
		}
	}

	@action
	onFroalaEditorFocus() {
		this.initCtrlEnterService();
	}

	/**
	 * atMentionActions used for performing actions absed based on callbacks from at mentions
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
					currentEmails: this.replyModel.ccEmails,
				})
				break;
			}
			case 'groupMembersAdded': {
				const { userEmails, fromGroup } = data;
				values = onGroupExpand({
					userEmails,
					fromGroup,
					currentEmails: this.replyModel.ccEmails,
				});
				break;
			}
			case 'MembersRemoved': {
				const { onDone } = data;
				values = onAtMentionRemoved({
					...data,
					currentEmails: this.replyModel.ccEmails
				});
				onDone?.(values.agentGroupMaps);
				break
			}
		}
		if(!this.hasCc) {
			this.showCc = true;
		}
		this.replyModel.ccEmails = values.emails;
		run.next(() => {
			// This will be set only for external action, making it false to avoid duplication of options in autocomplete field
			this.updateCCFieldOnAtMention = false;
		});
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
		if((params.removeEmailList || params.removeGroupList) &&
		 (this.replyModel.ccEmails?.length)) {
			this.atMentionActions('MembersRemoved', params);
		}
	}

	@action
	isAgentDuplicated(agent) {
		const email = this.replyModel.ccEmails.find(item => item.email === agent.email);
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
				intl: this.intl,
				getIsDarkTheme: this.getIsDarkTheme,
				workspaceId: this.ticketModel.workspaceId,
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

	@action
	toggleIncludeSurvey(surveyState) {
		this.replyModel.sendSurvey = !surveyState;
	}

	@action
	removeSurveyEmbeddedLinks() {
		const quotedWrapperElem = this.froalaEditorInstance.editor?.el?.querySelector('.freshdesk_quote');
		const surveyEmbedLinks = quotedWrapperElem?.querySelectorAll('.freshdesk_satisfaction_survey.csat_survey') || [];
		surveyEmbedLinks.forEach(el => el?.remove());
	}

	@action
	onReplyUsingAiDropdownOpen() {
		/** generateRespIn is the dropdown's current selected value */
		const currentGeneratedRespLang = this.hasReplyTranslationFeature ? this.currentUserLanguage : this.generateRespIn?.code;
		this.trsMetrics.logDropdownOpened({ source: TRS_SOURCES.INNER_BUTTON });

		/**
		 * If response already suggested from be (in another reply), don't fetch again from rts, its disabled
		 * If cached response present, or response was just now generated already, only re-fetch if the language dropdown was changed
		 */
		if (
			!this.ticketModel.isResolved &&
			!this.ticketModel.isClosed &&
			!this.isResolutionGiven &&
			!this.isResolutionUnavailable &&
			(
				(!this.suggestedResponse && !this.generatedResponse) ||
				currentGeneratedRespLang !== this.lastGeneratedRespLang
			)
		) {
			const targetLanguage = (this.hasReplyTranslationFeature ? this.currentUserLanguage : this.generateRespIn?.code) || 'en';
			this.lastGeneratedRespLang = targetLanguage;
			this.intentBasedRespAttr = { path: 'generateArticleSummary', channel: 'responseSuggester' };
			this.isResolutionFetching = true;
			this.generateResponseInProgress = true;
			this.generateResponseError = null;
			this.generateResponseAction(this.intentBasedRespAttr);
		} else {
			this.isResolutionFetching = false;
		}
	}

	@action
	onSuggestResolutionSelect(fromParent = false) {
		this.intentBasedRespAttr = { path: 'generateArticleSummary', channel: 'responseSuggester' };
		/** If selection wasn't from parent (convo bar button), log metrics, else already logged in parent */
		if (!fromParent) {
			this.trsMetrics.logSuggestResolutionSelect({ source: TRS_SOURCES.INNER_BUTTON });
		}
		if (this.suggestedResponse) {
			this.insertGeneratedResponseInReplyEditor(this.suggestedResponse);
		} else if (this.generatedResponse) {
			this.insertGeneratedResponseInReplyEditor(this.generatedResponse);
		}
	}

	@action
	onOtherOptionSelect(otherOptionId, fromParent = false) {
		cancel(this.delayedRtsUnsubscribe);
		this.freddyRts.unSubscribeFreddyChannel(() => {
		if (this.options?.length) {
				const selectedOption = this.options.find(option => option.path === otherOptionId);
				this.intentBasedRespAttr = selectedOption;

				/** If selection wasn't from parent (convo bar button), log metrics, else already logged in parent */
				if (!fromParent) {
					this.trsMetrics.logOtherOptionSelect({ source: TRS_SOURCES.INNER_BUTTON, otherOptionId: otherOptionId });
				}

				this.generateResponseAction(this.intentBasedRespAttr);
			}
		}, 'responseSuggester');
	}

	/**
	 * Only insert the placeholder when reply template is fetched, inserted, and Froala has been initialized have been called
	 * Also don't insert if Reply using ai was clicked from the parent
	 */
	insertGhostTRSWhenReady() {
		if (
			this.canShowReplyUsingAi &&
			this.getReplyTemplateCompleted &&
			this.froalaEditorInsertCompleted &&
			this.froalaEditorInstance &&
			!this.args.generateResponseApiDataFromBar &&
			!this.args.replyUsingAiOtherOptionId
		) {
			if(this.isCursorInNewLine(this.froalaEditorInstance.editor)) {
				this.replyWithAi.addGhostReply(this.froalaEditorInstance);
				this.froalaEditorInstance.editor.events.on('keydown', this.handleTabKey.bind(this));
				run.next(() => {
					this.ghostTextPosition = this.froalaEditorInstance.editor.el.innerText.indexOf(this.intl.t('fs.freddy_editor_copilot.reply_using_ai.ghost_reply_text'));
				})
			}
		}
	}

	isCursorInNewLine(editor) {
		const selection = editor.selection.get();
		if (!selection || selection.rangeCount === 0) {
			return false;
		}
		const range = selection.getRangeAt(0);
		const cursorNode = range.startContainer;
		const cursorOffset = range.startOffset;
		//cursorNode.innerText check along with the cursorOffset being zero indicates that the cursor is in a new line
		//Also checking if innerText starts with '\n' to handle the case when there is a line break(<br>) at the beginning of the editor
		return cursorOffset === 0 && ((cursorNode.innerText === "") || ( cursorNode.innerText && cursorNode.innerText.startsWith('\n')))
	}

	@action
	handleTabKey(e) {
		if (e.key === 'Tab' && this.replyWithAi.doesReplyWithAiExist()) {
			this.openBarDropdownAndRemoveGhost();
		}
	}

	@action
	openBarDropdownAndRemoveGhost() {
		this.trsMetrics.logDropdownOpened({ source: TRS_SOURCES.GHOST_TEXT });
		this.replyWithAi.triggerDropdownState('open');
		document.querySelector('.fr-popup.fr-active')?.remove();
		run.next(() => {
			this.conversation.setCursorAt(this.froalaEditorInstance.editor.el, this.ghostTextPosition);
			this.replyWithAi.removeGhostReply();
		})
	}

	willDestroy(){
		super.willDestroy(...arguments);

		this.ctrlEnterService.unInitialize();
		this.prevStatusBfreSendAndSet = null;
		this.freddyReplySuggesterChannels.forEach(channel => {this.freddyRts.unSubscribeFreddyChannel(null,channel)});
		this.marketplaceAdapter.off(MarketplaceConstants.emitableEvents.setValue, this, this.setMarketplaceValue);
		this.froalaEditorElementById?.removeEventListener('keyup', () => {
			this.saveDraftOnKeyup(this);
		});
		if (this.froalaEditorInstance?.editor) {
			this.froalaEditorInstance.editor.events.$off('keydown', this.handleTabKey.bind(this), true);
		}
		this.detachAtMention();
		this.clearFeedbackValues();
		if(this.canShowReplyUsingAi) {
			// Reset tracking flags
			this.getReplyTemplateCompleted = false;
			this.froalaEditorInsertCompleted = false;
			this.trsMetrics.conversationId = null;
		}
	}
}
