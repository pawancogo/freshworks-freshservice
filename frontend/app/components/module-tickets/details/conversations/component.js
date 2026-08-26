import Component from '@glimmer/component';

import { task } from 'ember-concurrency';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { timeout } from 'ember-concurrency';
import { CONV_PER_PAGE, CONV_FIRST_LOAD_PER_PAGE } from 'freshservice/constants/tickets/conversation';
import { GENERIC_ERROR } from 'freshservice/constants/board/common';
import { A } from '@ember/array';
import { sort } from '@ember/object/computed';
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';
import { setEventListener } from 'freshservice/utils/dom-utils';

const DEBOUNCE_DELAY = 500;
const UPDATE_VIEW_INTERVAL = 60000; // 1min;

export default class ModuleTicketsDetailsConversationsComponent extends Component {

	@service intl;
	@service store;
	@service fetch;
	@service flashMessages;
	@service('keyboard-shortcuts.ticket-details') ticketDetailsShortcutsService;
	@service marketplaceAdapter;
	@service currentAccount;
	
	@service conversation;
	@service propertyForm;
	@service pubsub;

	@tracked firstPageLoad = true;
	@tracked updateView = 0;
	@tracked remainingConversationCount = 0;
	@tracked conversations = [];
	@tracked conversationsCount;
	@tracked ticketData = this.args.ticketModel;
	@tracked deletedConversations = A([]);

	@tracked sortingKey = ['createdAt'];
	@sort('conversations', 'sortingKey') sortedConversations;

	updateViewInterval = UPDATE_VIEW_INTERVAL;

	constructor() {
		super(...arguments);
		this.fetchTicketConversationsTask.perform();
		this.marketplaceAdapter.on(MarketplaceConstants.emitableEvents.click, this, this.initMarketplaceActions);
		this.marketplaceAdapter.on(MarketplaceConstants.emitableEvents.defaultApps, this, this.initMarketplaceDefaultAppActions);
		this.ticketDetailsShortcutsService.context = {
			loadMoreConversations: () => {
				if (this.remainingConversationCount > 0) {
					this.loadMoreConversations();
				}
			},
		};
		
		// Triggered when a document is sent
		this.pubsub.subscribe('ticketDetails-refreshConversations--pubsubEvent', () => {
			this.conversations = [];
			this.firstPageLoad = true;
			this.fetchTicketConversationsTask.perform();
			this.args.updateAttachmentListState?.(true);
		});
	}

	initMarketplaceActions(options){
		if (options.field === 'expandConversations' && this.isFromTktDetailsConvoList) {
			if (this.remainingConversationCount > 0) {
				this.loadMoreConversations();
			}
		}
	}

	initMarketplaceDefaultAppActions(options) {
		if (options.field === 'reverseNoteOrder' && this.isFromTktDetailsConvoList) {
			this.conversations = this.conversations.reverse();
		}
	}

	get showConvoAction() {
		return !this.ticketData.archived && (this.isFromTktDetailsConvoList || this.isFromFreddySimilarIncidents) && !this.args.hideConvoAction;
	}

	get isFromFreddySimilarIncidents() {
		return this.args.sourceLocation === 'ticketFreddySimilarIncidents';
	}
	
	get isFromTktDetailsConvoList() {
		return this.args.sourceLocation === 'ticketDetailsConversationList';
	}

	get mkpReverseConversationOrder() {
        if (this.isFromTktDetailsConvoList && this.marketplaceAdapter.interfaceFormProperties["ticket"]["reverseNoteOrder-defaultApp"]) {
            return true;
        }
        return false;
    }

	get updateViewTimerPaused() {
		return this.args?.currentTab?.name !== 'details';
	}

	@(task(function*() {
		let queryParams = {
			ticket: this.ticketData.displayId,
			per_page: this.firstPageLoad ? CONV_FIRST_LOAD_PER_PAGE : CONV_PER_PAGE,
			include: 'user,phone,feedback'
		}
		if(!this.firstPageLoad && this.conversations.length){
			//offset values will be 3, 33, 63, 93 ...
			//once conversations are deleted through 'delete' action, offset value will be change based on conversation count and it will not be 3, 33, 63, ...
			let tempQuery = {
				offset: this.conversations.length
			}
			queryParams = {...queryParams, ...tempQuery };
		}
		yield this.store.query('conversation', queryParams).then(fetchedConversations => {
			if (this.mkpReverseConversationOrder) {
				this.conversations = [...this.conversations, ...fetchedConversations.toArray()];
			} else {
				this.conversations = [...fetchedConversations.toArray().reverse(), ...this.conversations];
			}

			this.conversationsCount = fetchedConversations.meta?.count;
			this.remainingConversationCount = this.conversationsCount - this.conversations.length;

			if (this.firstPageLoad) {
				this.args.conversationsCallback(this.conversationsCount);
				this.firstPageLoad = false;
				let expandConversationFromMkp = this.marketplaceAdapter.interfaceFormProperties["ticket"]['expandConversations-click'];
				if (this.isFromTktDetailsConvoList && expandConversationFromMkp && this.remainingConversationCount > 0) {
					this.loadMoreConversations();
				}
			}
			this.args?.chatApiContext?.restoreHighlights();
		}).catch(errorResp => {
			this.flashMessages.danger(this.intl.t(GENERIC_ERROR));
			throw errorResp
		});
	})) fetchTicketConversationsTask

	@action
	loadMoreConversations() {
		this.fetchTicketConversationsTask.perform()
	}

	// did-update hook - executes when a new conversation is added
	@action 
	onConversationCreate() {
		this.updateConversationList(this.args.recentlyCreatedConversation);
	}

	@action
	onConversationCreateFromCard(recentlyCreatedConversation, actionType) {
		this.updateConversationList(recentlyCreatedConversation);
		
		// After restoring, sorting the conversation array to show the restored conversation in its intial position
		if (actionType === "restore") {
			if (this.mkpReverseConversationOrder) {
				this.sortingKey = ['createdAt:desc'];
			}
			this.conversations = this.sortedConversations;
		}
	}

	@action
	updateConversationList(recentlyCreatedConversation) {
		// recentlyCreatedConversation - should not be present in existing and deleted list.
		// This is to avoid adding duplicates in rendered list.
		if (recentlyCreatedConversation && !this.conversations.includes(recentlyCreatedConversation) && !this.deletedConversations.includes(recentlyCreatedConversation)) {
			if (this.mkpReverseConversationOrder) {
				this.conversations = [recentlyCreatedConversation, ...this.conversations];
			} else {
				this.conversations = [...this.conversations, recentlyCreatedConversation];
			}
		}
		this.args.updateAttachmentListState?.(recentlyCreatedConversation?.attachments?.length);
	}

	@action
	async onConversationDelete(conversation, hasAttachments) {
		conversation?.unloadRecord();
		await timeout(DEBOUNCE_DELAY);
		A(this.conversations).removeObject(conversation);
		this.deletedConversations.pushObject(conversation);
		this.args.updateAttachmentListState?.(hasAttachments);
	}

	@action 
	onAttachmentDelete(convoId, attachmentType, targetFile) {
		let convo = this.store.peekRecord('conversation', convoId);
		convo[attachmentType].removeObject(targetFile);
	}

	@action
	afterAttachmentDeleted() {
		this.args.updateAttachmentListState?.(true);
	}

	@action
	setConvoListEventListener() {
		let ticketSummaryModal = document.querySelector('.ticket-summary-modal');
		ticketSummaryModal && setEventListener(ticketSummaryModal, 'click', this.conversation.hideAnnotation.bind(this));	
	}

	@action
	updateTicketPropertiesOnSendAndSet(responseData) {
		this.args.ticketModel.rollbackAttributes();
		this.store.pushPayload({'ticket': responseData.ticket});
		this.propertyForm.resetDataAfterUpdateSuccess();
	}

	willDestroy(){
		super.willDestroy(...arguments);
		this.marketplaceAdapter.off(MarketplaceConstants.emitableEvents.click, this, this.initMarketplaceActions);
		this.marketplaceAdapter.off(MarketplaceConstants.emitableEvents.defaultApps, this, this.initMarketplaceDefaultAppActions);
		this.pubsub.unsubscribe('ticketDetails-refreshConversations--pubsubEvent');
	}

	@action
	updateConversationTime() {
		this.updateView = this.updateView + 1;
	}

	@action
	onClickAttachment(...args) {
		this.args.onClickAttachment(...args);
	}
}
