import Service, { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

import { TICKET_CHANNELS } from 'freshservice/constants/tickets/auto-refresh';
import { CHANNEL_EVENTS } from 'freshservice/constants/tickets/details-auto-refresh';

// No operation callback
const NO_OP = () => { };

// 2's complement interpretation for RTS where first 8 bits are for ChannelOpt and last 8 bits are for CommandOpt
const OPT_VALUES = {
    /**
     * 00000010 - NOTIFY_PRESENCE_OPT : To send PRESENCE notifications (JOIN CHANNEL / CHANNEL LEFT) during subscription/unsubscription flow 
     * 00000001 - SUB_NOTIFY : If set, subscription is made for .notify channel along with the main channel
     */
    NOTIFY_PRESENCE_OPT__SUB_NOTIFY: 513, 

    /**
     * 00000000 - MESSAGE_CHANNEL_OPT : Default messaging channel involved in RTS
     * 00000000 - None
     */
    DEFAULT : 0
}

/**
 * @class SocketsAgentCollisionRtsService
 *
 * @description Acts as a RTS socket layer for Ticket AgentCollision, , consuming the instance of SocketActionsRts class
 */
export default class SocketsAgentCollisionRtsService extends Service {
    @service intl;
    @service currentUser;
    @service currentAccount;

    @tracked viewersIds  = [];
    @tracked repliersIds = [];

    ticketDisplayId = '';
	_socketActionsRts = null;


    get ticketViewScope() {
        return this.ticketDetailsChannelName(TICKET_CHANNELS.ticketViewScope);
    }

    get ticketViewPushScope() {
        return this.ticketDetailsChannelName(TICKET_CHANNELS.ticketViewPushScope);
    }

    get ticketReplyPushScope() {
        return this.ticketDetailsChannelName(TICKET_CHANNELS.ticketReplyPushScope);
    }

    get ticketReplyScope() {
        return this.ticketDetailsChannelName(TICKET_CHANNELS.ticketReplyScope);
    }

    get currentUserId() {
        return this.currentUser.userId?.toString();
    }

    get rtsChannels() {
        let channels = [];
        let channelOpt;
        
        /* 'opt' value ref: https://confluence.freshworks.com/display/PLAT/RTS+Websocket+API%27s */
        
        // 1. ticket view channel (--> sends out info)
        channelOpt = this.channelOption(
            this.ticketViewScope, 
            OPT_VALUES.NOTIFY_PRESENCE_OPT__SUB_NOTIFY,
            null,
            NO_OP,
            this.skipChannelSubscription);
        channels.push(channelOpt);

        // 2. ticket reply channel (--> sends out info)
        channelOpt = this.channelOption(
            this.ticketReplyScope, 
            OPT_VALUES.NOTIFY_PRESENCE_OPT__SUB_NOTIFY,
            null,
            NO_OP,
            true); // Always to be skipped.
        channels.push(channelOpt);

        // 3. ticket view notify channel (gets in info <--)
        channelOpt = this.channelOption(
            this.ticketViewPushScope, 
            OPT_VALUES.DEFAULT,
            this.agentCollisionMessageHandler.bind(this),
            this.viewerCollisionCallbackHandler.bind(this),
            this.skipChannelSubscription);
        channels.push(channelOpt);

        // 4. ticket reply notify channel (gets in info <--)
        channelOpt = this.channelOption(
            this.ticketReplyPushScope, 
            OPT_VALUES.DEFAULT,
            this.agentCollisionMessageHandler.bind(this),
            this.replierCollisionCallbackHandler.bind(this),
            this.skipChannelSubscription);
        channels.push(channelOpt);

        return channels;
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
    }

    /**
     * Initializes channel list to subscribe for the provided ticket
     *
     * @public
     * @method channels
     * @param ticketDisplayId {String}
     */
    channels(ticketDisplayId, skipSubscription) {
        this.ticketDisplayId = ticketDisplayId;
        this.skipChannelSubscription = skipSubscription;
        return this.rtsChannels;
    }

    /**
     * Subscribes to reply channel & unsubscribes from view channel
     * for the ticket for current agent, only during reply editor action
     * 
     * @public
     * @method subscribeReplyEvent
     */
    subscribeReplyEvent() {
		if (this.currentAccount.hasFeature('collision') && this._socketActionsRts.isInited) {
            this._socketActionsRts.subscribeToChannel(
                this.ticketReplyScope, 
                NO_OP,
                { opt: OPT_VALUES.NOTIFY_PRESENCE_OPT__SUB_NOTIFY });

            this._socketActionsRts.unsubscribeChannel(
                this.ticketViewScope, 
                NO_OP,
                { opt: OPT_VALUES.DEFAULT });

            // To update channels list in socket layer
            this.updateChannelsInSocket(this.ticketReplyScope, this.ticketViewScope);
        }
    }

    /**
     * Subscribes to view channel & unsubscribes from reply channel
     * for the ticket for current agent.
     * 
     * @public
     * @method unSubscribeReplyEvent
     */
    unSubscribeReplyEvent() {
        if(this.currentAccount.hasFeature('collision') && this._socketActionsRts.isInited) {

            this._socketActionsRts.subscribeToChannel(
                this.ticketViewScope, 
                NO_OP,
                { opt: OPT_VALUES.NOTIFY_PRESENCE_OPT__SUB_NOTIFY });
            
            this._socketActionsRts.unsubscribeChannel(
                this.ticketReplyScope, 
                NO_OP,
                { opt: OPT_VALUES.DEFAULT });

            // To update channels list in socket layer
            this.updateChannelsInSocket(this.ticketViewScope, this.ticketReplyScope);
        }
    }

	/**
     * Subscribes to view channel for the ticket.
     * 
     * @private
     * @method subscribeViewEvent
     */
    subscribeViewEvent() {
        this._socketActionsRts.subscribeToChannel(
            this.ticketViewScope,
            NO_OP,
            { opt: OPT_VALUES.NOTIFY_PRESENCE_OPT__SUB_NOTIFY }
        );
        // To update channels list in socket layer
        this.updateChannelsInSocket(this.ticketViewScope);
    }

    /**
     * Subscribes to view notify channel for the ticket.
     * 
     * @private
     * @method subscribeViewNotifyEvent
     */
    subscribeViewNotifyEvent() {
        this._socketActionsRts.subscribeToChannel(
            this.ticketViewPushScope,
            this.viewerCollisionCallbackHandler.bind(this),
            {
                opt: OPT_VALUES.DEFAULT,
                messageHandler: this.agentCollisionMessageHandler.bind(this)
            }
        );
        // To update channels list in socket layer
        this.updateChannelsInSocket(this.ticketViewPushScope);
    }

    /**
     * Subscribes to reply notify channel for the ticket.
     * 
     * @private
     * @method subscribeReplyNotifyEvent
     */
    subscribeReplyNotifyEvent() {
        this._socketActionsRts.subscribeToChannel(
            this.ticketReplyPushScope,
            this.replierCollisionCallbackHandler.bind(this),
            {
                opt: OPT_VALUES.DEFAULT,
                messageHandler: this.agentCollisionMessageHandler.bind(this)
            }
        );
        // To update channels list in socket layer
        this.updateChannelsInSocket(this.ticketReplyPushScope);
    }

    /**
     * Subscribes to all agent collision channels for the ticket.
     * 
     * @public
     * @method subscribeAgentCollisionChannels
     */
    subscribeAgentCollisionChannels() {
        if(this.currentAccount.hasFeature('collision') && this._socketActionsRts.isInited) {
            this.subscribeViewEvent();
            this.subscribeViewNotifyEvent();
            this.subscribeReplyNotifyEvent();
        }
    }

    /**
     * Resets existing ticket's collision counts
     *
     * @public
     * @method resetUpdates
     */
    @action
    resetUpdates() {
        this.viewersIds  = [];
        this.repliersIds = [];
    }

    updateChannelsInSocket(subscribedChannelName, unSubscribedChannelName) {
        // Fetch the current channel list from socket-rts
        let channels = this._socketActionsRts.fetchChannels;

        // 1. Add the new channel, de-duping
        if(subscribedChannelName) {
			let channelOpt = this.channelOption(
				subscribedChannelName, 
                OPT_VALUES.NOTIFY_PRESENCE_OPT__SUB_NOTIFY, 
                null, 
                false
            );
			
            // Check if existing already
            let existingChannelIndex = channels.findIndex(({ channelName }) => channelName === channelOpt.channelName);
            if (existingChannelIndex > -1) {
                channels.splice(existingChannelIndex, 1, channelOpt); /* 1.1 Replace existing one with new */
            } else {
                channels.push(channelOpt);                            /* 1.2 Add new */
            }
        }

        // 2. Remove the old channel
        if(unSubscribedChannelName) {
            channels = channels.filter(({ channelName }) => channelName !== unSubscribedChannelName);
        }

        // 3. Update the channel list to socket-rts
        this._socketActionsRts.updateChannels(channels);
    }

    updateAgentsCallback(err, data) {
        if(err !== null) {
            /* eslint-disable no-console */
            console.log(`AgentCollisionRts : updateAgentsCallback : error - ${err}`);
            return;
        }
        this.parseUserListResponse(data);
    }

    viewerCollisionCallbackHandler() {
        this._socketActionsRts.usersSubscribedToChannel(this.ticketViewScope,
            this.updateAgentsCallback.bind(this),
            { "End": 10 }
        );
    }

    replierCollisionCallbackHandler() {
        this._socketActionsRts.usersSubscribedToChannel(this.ticketReplyScope,
            this.updateAgentsCallback.bind(this),
            { "End": 10 }
        );
    }

    agentCollisionMessageHandler(data) {
        let msg = JSON.parse(data?.msg);
        
        if(this.ticketViewScope === msg?.channel) {
            this.updateTicketViewer([msg?.userId], data.event);
        } else if(this.ticketReplyScope === msg?.channel) {
            this.updateTicketReplier([msg?.userId], data.event);
        }
    }

    /**
     * Handling Ticket viewers data based on ticket update
     *
     * @private
     * @method updateTicketViewer
     * @param userIds {Array}
     * @param event {String}
     * @param override {Boolean}
     */
    updateTicketViewer(userIds, event, override=false) {
        if(event === CHANNEL_EVENTS.join) {
            userIds = userIds.filter((id) => id !== this.currentUserId);
            if(userIds) {
                if(override) {
                    this.viewersIds = [...new Set(userIds)];
                } else {
                    this.viewersIds = [...new Set([...this.viewersIds, ...userIds])];
                }
            }
        } else if(event === CHANNEL_EVENTS.left) {
            this.viewersIds = this.viewersIds.filter((id) => id !== userIds[0]);
        }
    }

    /**
     * Handling Ticket repliers data based on ticket update
     *
     * @private
     * @method updateTicketReplier
     * @param userIds {Array}
     * @param event {String}
     * @param override {Boolean}
     */
    updateTicketReplier(userIds, event, override=false) {
        if(event === CHANNEL_EVENTS.join) {
            userIds = userIds.filter((id) => id !== this.currentUserId);
            if(userIds) {
                if(override) {
                    this.repliersIds = [...new Set(userIds)];
                } else {
                    this.repliersIds = [...new Set([...this.repliersIds, ...userIds])];
                }
            }
        } else if(event === CHANNEL_EVENTS.left) {
            this.repliersIds = this.repliersIds.filter((id) => id !== userIds[0]);
        }
    }

    /**
     * Util methods
     */ 
    ticketDetailsChannelName(channelType) {
        return this.intl.formatMessage(channelType, {
            fullDomain: this.currentAccount.full_domain,
            ticketDisplayId: this.ticketDisplayId
        });
    }

    channelOption(channel, optValue, messageHandler, callback, skipSubscription) {
        let channelOpt = {};
        channelOpt = {
            channelName: channel,
            options: {
                opt: optValue,
                messageHandler: messageHandler || NO_OP
            }
        };

        if(callback) {
            channelOpt.callback = callback;
        }

        /**
         * skipSubscription {Boolean} - Used to skip subscribing to the channel during initial page load and will be subscribed on demand basis.
         */
        if(skipSubscription) {
            channelOpt.skipSubscription = skipSubscription;
        }

        return channelOpt;
    }

    parseUserListResponse(data) {
        if(data?.msg) {
            let msg = JSON.parse(data.msg);
            if(msg?.Count) {
                if(this.ticketViewScope === data.channel) {
                    msg.UserList && this.updateTicketViewer(this.parseUserIds(msg), CHANNEL_EVENTS.join, true);
                } else {
                    msg.UserList && this.updateTicketReplier(this.parseUserIds(msg), CHANNEL_EVENTS.join, true);
                }
            }
        }
    }

    parseUserIds(msg) {
        return msg.UserList.map(user => { return user[0] });
    }
}
