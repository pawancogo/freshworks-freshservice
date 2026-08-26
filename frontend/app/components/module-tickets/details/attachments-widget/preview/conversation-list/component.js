import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { handleException } from 'freshservice/utils/roles-utils';
import { CONVERSATION_COMPONENTS_PATH_CONFIG } from 'freshservice/constants/tickets/conversation';

export default class ModuleTicketsAttachmentsWidgetPreviewConversationListComponent extends Component {
    @service intl;
    @service store;
    @service flashMessages;
    @service currentAccount;

    @tracked conversations = [];
    @tracked hasPrevious = false;
    @tracked hasNext = false;
    @tracked orderType = null;
    showConvoAction = false;
    allowDelete = false;
    sourceLocation = '';
    conversationComponentsPathConfig = CONVERSATION_COMPONENTS_PATH_CONFIG;

    constructor() {
        super(...arguments);
        this.fetchConversations();
    }

    get loadingConversations() {
        return !this.conversations.length && this.fetchTicketConversationsTask.isRunning;
    }

    get loadingPreviousConversations() {
        return this.orderType === 'desc' && this.fetchTicketConversationsTask.isRunning;
    }

    get loadingNextConversations() {
        return this.orderType === 'asc' && this.fetchTicketConversationsTask.isRunning;
    }

    /**
     * Fetches ticket conversations
     *
     * @param {number} conversationId - The ID of the conversation to fetch.
     * @param {string} orderType - The order type for fetching conversations ('asc' or 'desc').
     * @param {number} perPage - The number of conversations to fetch per page.
     * @param {boolean} [intialCall=false] - Flag indicating if this is the initial call.
     * @yields {Promise<void>} - A promise that resolves when the conversations are fetched and processed.
     */
    @(task(function*(conversationId, orderType, perPage, intialCall = false) {
        this.orderType = orderType;
		let queryParams = {
            include: 'user',
			ticket: this.args.ticketModel.id,
            page_token: conversationId,
            per_page: perPage,
            order_type: orderType
		}
		yield this.store.query('conversation', queryParams).then(fetchedConversations => {
            let conversations = fetchedConversations.toArray();
            if (!intialCall) {
                // exclude the first conversation from the api response since that conversation was available already
                conversations = conversations.slice(1);
            }
			if (orderType === 'desc') {
                this.conversations = [...conversations.reverse(), ...this.conversations];
                this.hasPrevious = !!fetchedConversations.meta?.has_more;
            } else {
                this.conversations = [...this.conversations, ...conversations];
                this.hasNext = !!fetchedConversations.meta?.has_more;
			}
		}).catch(e => {
			handleException({
				errors: e?.errors || [],
				fallbackLocaleKey: 'fs.errors.something_went_wrong',
				flashMessages: this.flashMessages,
				intl: this.intl
			});
		});
	}).maxConcurrency(1).enqueue()) fetchTicketConversationsTask;

	@action
	loadMoreConversations(orderType) {
        const conversationIdIndex = orderType === 'desc' ? 0 : this.conversations.length - 1;
        // We send a conversation ID to the backend, which returns that conversation along with the next 30 conversations — totaling 31 conversations in the response.
        // So sending 31 as perPage to get next 30 conversation
        this.fetchTicketConversationsTask.perform(this.conversations[conversationIdIndex].id, orderType, 31);
	}

    @action
    fetchConversations () {
        this.conversations = []; // reset conversations initially
        this.fetchTicketConversationsTask.perform(this.args.conversationId, 'asc', 5, true); // Initially load only 5 conversations
        this.fetchTicketConversationsTask.perform(this.args.conversationId, 'desc', 1); // to check if older conversations are present
    }
}
