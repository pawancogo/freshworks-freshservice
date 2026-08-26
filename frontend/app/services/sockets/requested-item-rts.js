// Service for managing real-time socket auto-refresh for the active requested document in the requested items in tickets
import Service from '@ember/service';
import { TICKET_CHANNELS } from 'freshservice/constants/tickets/auto-refresh';

// Option type for callback subscription
const CALLBACK_OPT_TYPE = 513;

/** Event types for routing RTS messages on the same channel (maps to payload.event_type from backend) */
const RTS_EVENT_TYPES = {
    REQUESTED_DOCUMENT: 'requested_document',
    CHECKLIST_STATUS: 'checklist_status',
};

// Main service class for requested item active document auto-refresh via RTS (Real-Time Service)
export default class SocketsRequestItemActiveDocumentRtsService extends Service {
    // Holds the socket actions context
    _socketActionsRts = null;

    // Currently active ticket display ID
    ticketDisplayId = null;

    // Map to store callbacks for each requested item by ID (active document)
    _requestedDocumentCallbacks = new Map();

    // Map to store callbacks for checklist status updates by requested item ID
    _checklistCallbacks = new Map();

    /**
     * Returns the channel option object for subscribing to a requested item channel
     * @param {string} ticketDisplayId - The display ID of the ticket
     * @returns {Object} Channel option for RTS subscription
     */
    channels(ticketDisplayId) {
        this.ticketDisplayId = ticketDisplayId;
        const channelOption = {
            channelName: TICKET_CHANNELS.requestedItemScope + ticketDisplayId,
            options: {
                opt: CALLBACK_OPT_TYPE,
                messageHandler: this.autoRefreshMessageHandler.bind(this),
            },
            callback: this.autoRefreshCallback.bind(this),
        };

        return channelOption;
    }

    /**
     * Callback invoked when the channel is successfully subscribed
     */
    autoRefreshCallback() {
        console.log(TICKET_CHANNELS.requestedItemScope + this.ticketDisplayId, ' channel subscribed');
    }

    /**
     * Handles incoming RTS messages for auto-refresh.
     * Backend sends: message.payload = { event_type, data: { requested_item_id, ... } }
     * Routes by event_type: requested_document -> active document callbacks,
     * checklist_status -> checklist callbacks.
     * @param {Object} data - The message data from the socket
     */
    autoRefreshMessageHandler(data) {
        try {
            const msg = JSON.parse(data.msg);
            const payload = msg.payload;
            const eventType = payload?.event_type;
            const eventData = payload?.data;

            if (!eventData?.requested_item_id) return;

            const requestedItemId = Number(eventData.requested_item_id);

            if (eventType === RTS_EVENT_TYPES.CHECKLIST_STATUS) {
                const cb = this._checklistCallbacks.get(requestedItemId);
                if (typeof cb === 'function') {
                    cb(eventData);
                }
            } else {
                const cb = this._requestedDocumentCallbacks.get(requestedItemId);
                if (typeof cb === 'function') {
                    cb(eventData);
                }
            }
        } catch (error) {
            console.error('Error in Request Item Auto Refresh Message Handler', error);
        }
    }

    /**
     * Sets the socket actions context
     * @param {Object} context - The socket actions context
     */
    setContext(context) {
        this._socketActionsRts = context;
    }

    /**
     * Removes the socket actions context
     */
    removeContext() {
        this._socketActionsRts = null;
    }

    /**
     * Subscribes a callback for a specific requested item ID
     * @param {string} requestedItemId - The requested item ID
     * @param {Function} callback - The callback to invoke on message
     */
    subscribe(requestedItemId, callback) {
        if (typeof callback === 'function') {
            this._requestedDocumentCallbacks.set(Number(requestedItemId), callback);
        }
    }

    /**
     * Unsubscribes the callback for a specific requested item ID
     * @param {string} requestedItemId - The requested item ID
     */
    unsubscribe(requestedItemId) {
        this._requestedDocumentCallbacks.delete(requestedItemId);
    }

    /**
     * Subscribes a callback for checklist status updates for a specific requested item ID
     * @param {string|number} requestedItemId - The requested item ID
     * @param {Function} callback - The callback to invoke on checklist_status message
     */
    subscribeChecklist(requestedItemId, callback) {
        if (typeof callback === 'function') {
            this._checklistCallbacks.set(Number(requestedItemId), callback);
        }
    }

    /**
     * Unsubscribes the checklist callback for a specific requested item ID
     * @param {string|number} requestedItemId - The requested item ID
     */
    unsubscribeChecklist(requestedItemId) {
        this._checklistCallbacks.delete(Number(requestedItemId));
    }
}
