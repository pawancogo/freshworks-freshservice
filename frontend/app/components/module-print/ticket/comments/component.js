import Component from '@glimmer/component';

import { action } from '@ember/object';
import { schedule } from '@ember/runloop';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

import { TICKET_NOTE_ID, TICKET_CONVERSATIONS_LIMITS } from 'freshservice/constants/print/ticket';

export default class ModulePrintCommmentsComponent extends Component {

	@service intl;
	@service store;
	@service flashMessages;

	@tracked conversations = [];
	@tracked isLimitExceeded = false;

	remainingConversationCount = 0;
	maxPrintLimit = TICKET_CONVERSATIONS_LIMITS.CONVERSATIONS_LIMIT;
	offsetLimit = TICKET_CONVERSATIONS_LIMITS.CONVERSATIONS_OFFSET;
	totalConversationsCount;

	constructor() {
		super(...arguments);
		this.fetchTicketConversations();
	}

	fetchTicketConversations() {
		const queryParams = {
			ticket: this.args.model.displayId,
			per_page: this.offsetLimit,
			include: 'user,phone,feedback'
		}
		// TO DO: Need to call a single api to get all conversations
		this.store.query('conversation', queryParams).then(fetchedConversations => {
			this.conversations = [...fetchedConversations.toArray().reverse()];
			this.totalConversationsCount = fetchedConversations.meta?.count;
			if(this.totalConversationsCount <= this.maxPrintLimit) {
				this.remainingConversationCount = this.totalConversationsCount - this.conversations.length;
			} else {
				this.remainingConversationCount = this.maxPrintLimit - this.conversations.length;
				this.isLimitExceeded = true;
			}
			if(this.remainingConversationCount > 0) {
				Promise.all(this.getRemainingConversation()).then((allRemainingConversations)=>{
					allRemainingConversations.forEach(conv => {
						this.conversations = [...conv.toArray().reverse(), ...this.conversations];
					});
					this.setCommentsAsloaded();
				});
			} else {
				this.setCommentsAsloaded();
			}
			
		});
	}

	setCommentsAsloaded() {
		schedule('afterRender', () => { this.args.setDependencyAsLoaded('comments'); });
	}

	getRemainingConversation() {
		const noOfPaginatedConv = Math.ceil(this.remainingConversationCount / this.offsetLimit);
		const remainingConversations = [];
		for(let i = 1; i <= noOfPaginatedConv; i++) {
			let perPage = this.offsetLimit;
			if(noOfPaginatedConv === 3 && noOfPaginatedConv === i) {
				// get last 50 conversation out of 350
				perPage = this.offsetLimit / 2;
			}
			remainingConversations.push(this.store.query('conversation', {
				ticket: this.args.model.displayId,
				per_page: perPage,
				offset: this.offsetLimit * i,
				include: 'user,phone,feedback'
			}));
		}
		return remainingConversations;
	}

	// Translated ticket type of conversation is generated here.
	@action
	getEmailType(conversation) {
		if(conversation.source === TICKET_NOTE_ID){
			if(conversation.private) {
				return this.intl.t('fs.tickets.conversations.private_note');
			} else {
				return this.intl.t('fs.tickets.conversations.public_note');
			}
		} else {
			if(conversation.incoming) {
				return this.intl.t('fs.tickets.conversations.inbound_email');
			} else {
				return this.intl.t('fs.tickets.conversations.outbound_email');
			}
		}
	}
}
