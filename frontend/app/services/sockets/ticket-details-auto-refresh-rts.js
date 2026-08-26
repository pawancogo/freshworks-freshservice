import Service, { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import ENV from 'freshservice/config/environment';

import { TICKET_CHANNELS } from 'freshservice/constants/tickets/auto-refresh';
import { PUBLIC, TASK_CREATE, TASK_UPDATE, TICKET_UPDATE, TICKET_ASSET,
    TICKET_ASSOCIATION, TICKET_APPROVAL, TICKET_CHILD_ASSOCIATION, AGENT_REPLY,
    PRIVATE_NOTE, CUSTOMER_REPLY, BROADCAST_NOTE, NOTE_CREATE, NOTE_UPDATE,
    ALERT_UPDATE, ALERT_DESTROY, CONVERSATIONS_GROUP, UPDATES_GROUP,
    DUPLICATE_ATTR_LIST, ATTRIBUTES_LIST, WORKSPACE_CHANGE, 
    AAR_PROP_PANE_ATTRS, AAR_STOP_ATTRS, AAR_ACCESS_CONTROL_ATTRS, AAR_STOP_MESSAGES,
    AAR_REFLECT_DELAY, AAR_REFLECT_DELAY_TEST_ENV, ZOOM_MEETING_STATUS } from 'freshservice/constants/tickets/details-auto-refresh';

// option type value for auto-refresh channel subcription
const CALLBACK_OPT_TYPE = 513;
const MODULE_NAME = 'ticket';

/**
 * @class SocketsAutoRefreshRtsService
 *
 * @description Acts as a RTS socket layer for Ticket details Auto Refresh, consuming the instance of SocketActionsRts class
 */
export default class SocketsTicketDetailsAutoRefreshRtsService extends Service {
    @service intl;
    @service currentUser;
    @service currentAccount;

    ticketDisplayId = '';
	_socketActionsRts = null;

    @tracked createdConversations = 0;
    @tracked ticketUpdates = 0;
    @tracked visible;

    @service('sockets.ticket-details-agent-collision-rts') _agentCollisionRts;
    @service('sockets.advanced-auto-refresh') _advancedAutoRefresh;

    get rtsChannels() {
        let channelOption = {
            channelName: '',
            options: {
                opt: CALLBACK_OPT_TYPE,
                messageHandler: this.autoRefreshMessageHandler.bind(this),
            }
        };

        // ticket autorefresh channel
        channelOption.channelName = `${TICKET_CHANNELS.ticketRefreshScope}${this.ticketDisplayId}`;
        channelOption.callback = this.autoRefreshCallback.bind(this);

        return channelOption;
    }

    get advancedAutoRefreshContext() {
        return {
            module: MODULE_NAME,
            id: this.ticketDisplayId,
            options: {
                propPaneAttrs: AAR_PROP_PANE_ATTRS,
                stopAttrs: AAR_STOP_ATTRS,
                stopMessages: AAR_STOP_MESSAGES(this.intl),
                accessControlAttrs: AAR_ACCESS_CONTROL_ATTRS,
                viewAccess: 'manage_tickets',
                delay: ENV.environment === 'test' ? AAR_REFLECT_DELAY_TEST_ENV : AAR_REFLECT_DELAY
            }
        }
    }

    /**
     * Sets the socketActionRtsInstance within this
     * 
     * @public
     * @method setContext
     * @param socketActionRtsInstance {SocketActionRts}
     */
    setContext(socketActionRtsInstance) {
        this._socketActionsRts = socketActionRtsInstance;
    }
    
    removeContext() {
        delete this._socketActionsRts;
        this._advancedAutoRefresh.resetContext();
    }

    channels(ticketDisplayId) {
        this.ticketDisplayId = ticketDisplayId;

        // setting advanced auto-refresh context here as it is dependent on ticketDisplayId
        this._advancedAutoRefresh.setContext(this.advancedAutoRefreshContext);
        return this.rtsChannels;
    }

    autoRefreshMessageHandler(data) {
        let msg = JSON.parse(data.msg);
        let payload = JSON.parse(msg.payload);
        this.updateTicketNotification(payload);
    }

    autoRefreshCallback() {
        // Subscribe to agent-collision channels only after auto-refresh subscription is completed !!
        this._agentCollisionRts.subscribeAgentCollisionChannels();
    }

    /**
     * Handling notification data based on ticket udpate types
     *
     * @private
     * @method updateTicketNotification
     */
    updateTicketNotification(payload) {
        let message = JSON.parse(payload.extra);
        let payloadType = payload.notification_type;
        const currentUserId = this.currentUser.userId.toString();
        // Check for Alert related updates
        if ((payloadType === ALERT_UPDATE) || (payloadType === ALERT_DESTROY)) {
            this.updateAutoRefreshNotification(ALERT_UPDATE);
            return;
        }
        // Check for different ticket's update and same user's updates
        if (this.ticketDisplayId.toString() !== message.display_id || currentUserId === message.actor_id || (message.initiated_by && currentUserId === message.initiated_by)) {
            return;
        }

        // for now, advanced auto-refresh handles auto-refresh for ticket updates only
        if(payloadType === TICKET_UPDATE) {
            this._advancedAutoRefresh.triggerNotification(payload);
        }

        let modelChanges = JSON.parse(message.model_changes);

        // Check for Workspace change
        if (payloadType === TICKET_UPDATE && modelChanges.workspace_id != null) {
            this.updateAutoRefreshNotification(WORKSPACE_CHANGE);
            return;
        }

        let systemChanges = JSON.parse(message.system_changes);
        let action = TICKET_UPDATE;
        
        if (payloadType === TICKET_UPDATE) {
            var changeCnt = Object.keys(modelChanges).length;
            // If the model_changes is empty or if the model_changes has only updated_at
            // information, we skip the auto-refresh icon. Eg. when send_and_set_as with same
            // status as current ticket status is added, we send ticket_update payload with 
            // model_changes having just ticket updated_at information
            if(changeCnt == 0 || (changeCnt == 1 && this.isKeyPresent(modelChanges, 'updated_at'))) {
                return;
            }

            // Ticket forwarding email is coming as ticket update and note create.
            // So returning to avoid duplicate notification
            if (changeCnt === 2 && this.isKeyPresent(modelChanges, 'cc_email') &&
                this.isKeyPresent(modelChanges, 'updated_at')) {
                return;
            }
        }
        if (payloadType === NOTE_CREATE || payloadType === NOTE_UPDATE) {
            if(message.category === PUBLIC) {
                action = BROADCAST_NOTE;
            } else {
                action = PRIVATE_NOTE;
            }
        } else if(systemChanges.length > 0 && systemChanges[0].changes != null ) {
            if (systemChanges[0].changes.add_task != null || systemChanges[0].changes.update_task != null) {
                action = TASK_UPDATE;
            } else if (systemChanges[0].changes.send_email_to_agent != null) {
                action = AGENT_REPLY;
            }
        } else if (payloadType === TASK_CREATE || payloadType === TASK_UPDATE) {
            action = TASK_UPDATE;
        } else if (modelChanges.attached != null || modelChanges.detached != null) {
            action = TICKET_ASSOCIATION;
        } else if (modelChanges.assets != null) {
            action = TICKET_ASSET;
        } else if (modelChanges.approval_status != null) {
            action = TICKET_APPROVAL;
        } else if (modelChanges.minor_ticket_properties != null) {
            action = TICKET_CHILD_ASSOCIATION;
        }  else if (modelChanges.from_email != null) {
            action = CUSTOMER_REPLY;
        }

        // Trigger counter change accordingly.
        this.updateAutoRefreshNotification(action, modelChanges)
    }

    /**
     * Ticket Detail Page Auto refresh socket event handler
     *
     * @param action {String}
     * @param params {Object}
     */
    updateAutoRefreshNotification(action, params) {
        if (CONVERSATIONS_GROUP.includes(action)) {
            this.createdConversations = this.createdConversations + 1;
        } else if (UPDATES_GROUP.includes(action)) {
            var incr = (action === TICKET_UPDATE) ? this.actualChangesCount(params) : 1;
            this.ticketUpdates = this.ticketUpdates + incr;
        } else if ([ALERT_UPDATE, ALERT_DESTROY, WORKSPACE_CHANGE].includes(action)) {
            this.ticketUpdates = this.ticketUpdates + 1;
        }
        this.visible = true;
    }

    /**
     * Resets existing ticket's notifications
     *
     * @public
     * @method resetUpdates
     */
    @action
    resetUpdates() {
        this.createdConversations = 0;
        this.ticketUpdates = 0;
        this._advancedAutoRefresh.resetUpdates();
    }

    /**
     * Util methods
     */ 
    actualChangesCount(params) {
        let changeCnt = Object.keys(params).length;

        // Decrement by 1 if duplicates are available
        for (let m = 0; m < DUPLICATE_ATTR_LIST.length; m++) {
            if (this.isKeyPresent(params, DUPLICATE_ATTR_LIST[m])) {
                changeCnt--;
            }
        }

        // Decrement by 1 if attribute's alias are available
        for (let i = 0; i < ATTRIBUTES_LIST.length; i++) {
            if (this.isKeyPresent(params, ATTRIBUTES_LIST[i][0]) && this.isKeyPresent(params, ATTRIBUTES_LIST[i][1])) {
                changeCnt--;
            }
        }

        // Handling category field updates
        let diffCount = this.actualCategoryCount(params);
        if(diffCount > 0) {
            changeCnt -= diffCount;
        }

        // Handling same agent and responder
        if(this.agentResponderExist(params)) {
            changeCnt--;
        }
        return (changeCnt > 0) ? changeCnt : 1;
    }

    actualCategoryCount(params) {
        var diffCount = 0;
        if(this.isKeyPresent(params, 'category') && 
            this.isKeyPresent(params, 'sub_category') &&
            this.isKeyPresent(params, 'item_category')) {
            diffCount = 2;
        } else if((this.isKeyPresent(params, 'category') && this.isKeyPresent(params, 'sub_category')) ||
            (this.isKeyPresent(params, 'category') && this.isKeyPresent(params, 'item_category')) ||
            (this.isKeyPresent(params, 'sub_category') && this.isKeyPresent(params, 'item_category')) ) {
            diffCount = 1;
        }
        return diffCount;
    }

    agentResponderExist(params) {
        if(this.isKeyPresent(params, 'responder_id') && this.isKeyPresent(params, 'agent_id')) {
            if(params.responder_id[1] == params.agent_id[1]) {
                return true;
            }
        }
        return false;
    }

    isKeyPresent(params, key) {
        return params[key] !== undefined;
    }
}
