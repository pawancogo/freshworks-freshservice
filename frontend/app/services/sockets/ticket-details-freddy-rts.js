import Service, { inject as service } from '@ember/service';
import { action } from '@ember/object';

// subscribe the user to main channel with presence notifications disabled
const CALLBACK_OPT_TYPE = 64;
const FREDDY_CHANNELS = {
    responseSuggester: {
        key: 'fs_ticket_details_response_suggester',
        featureCheck: 'isResponseSuggesterEnabled'
    },
    summary: {
        key: 'fs_ticket_details_summary',
        featureCheck: 'isTicketSummaryEnabled'
    },
    resolutionSummary: {
        key: 'fs_ticket_resolution_notes',
        featureCheck: 'isTicketResolutionNotesEnabled'
    },
	contextualCollaborationSummary: {
		key: 'fs_contextual_collab_conversation_summary',
		featureCheck: 'isTicketSummaryEnabled'
	},
    acknowledgementGenerator: {
        key: 'fs_ticket_details_acknowledgement',
        featureCheck: 'isFreddyCopilotEnabled'
    },
    moreInforGenerator: {
        key: 'fs_ticket_details_more_info',
        featureCheck: 'isFreddyCopilotEnabled'
    },
    followupGenerator: {
        key: 'fs_ticket_details_follow_up',
        featureCheck: 'isFreddyCopilotEnabled'
    },
    confirmResolutionGenerator: {
        key: 'fs_ticket_details_confirm_resolution',
        featureCheck: 'isFreddyCopilotEnabled'
    }
};

/**
 * @class SocketsTicketDetailsFreddyRtsService
 *
 * @description Acts as a RTS socket layer for Ticket details Freddy, consuming the instance of SocketActionsRts class
 */
export default class SocketsTicketDetailsFreddyRtsService extends Service {
    @service currentUser;
    @service currentAccount;

    ticketDisplayId = '';
    freddyChannels = FREDDY_CHANNELS;
    socketActionsRts = null;

    get rtsChannels() {
        let channelOptions = Object.values(this.freddyChannels)
            .filter(channel => this.currentAccount[channel.featureCheck])
            .map(channel => {
                return {
                    channelName: this.getChannelName(channel.key),
                    skipSubscription: true, // the channel will be subscribed only on click of the generate response button
                };
            })

        return channelOptions;
    }

    getChannelKey(channelName) {
        return this.freddyChannels[channelName].key;
    }

    getChannelName(channelKey) {
        let channelKeysWithUserID = [this.freddyChannels.responseSuggester.key,
        this.freddyChannels.contextualCollaborationSummary.key,
        this.freddyChannels.acknowledgementGenerator.key,
        this.freddyChannels.confirmResolutionGenerator.key,
        this.freddyChannels.followupGenerator.key,
        this.freddyChannels.moreInforGenerator.key
        ];
        return channelKeysWithUserID.includes(channelKey)
            ? `${channelKey}_${this.ticketDisplayId}_${this.currentUser.userId}`
            : `${channelKey}_${this.ticketDisplayId}`
    }

    setContext(socketActionRtsInstance) {
        this.socketActionsRts = socketActionRtsInstance;
    }

    removeContext() {
        delete this.socketActionsRts;
    }

    channels(ticketDisplayId) {
        this.ticketDisplayId = ticketDisplayId;
        return this.rtsChannels;
    }

    generateChannelOptions(callback, channelKey, messageHandler) {
        return [
            this.getChannelName(channelKey),
            callback,
            {
                opt: CALLBACK_OPT_TYPE,
                messageHandler: messageHandler
            }
        ];
    }

    subscribeFreddyChannel(callback, messageHandler, channelKey) {
        if(this.socketActionsRts?.isInited) {
            this.socketActionsRts.subscribeToChannel(
                ...this.generateChannelOptions(callback, this.getChannelKey(channelKey), messageHandler)
            );
        }
    }

    unSubscribeFreddyChannel(callback, channelKey) {
        if(this.socketActionsRts?.isInited) {
            this.socketActionsRts.unsubscribeChannel(
                ...this.generateChannelOptions(callback, this.getChannelKey(channelKey))
            );
        }
    }

    @action
    resetUpdates() {
        this.summary = '';
    }

    setTicketDisplayId(ticketDisplayId) {
      this.ticketDisplayId = ticketDisplayId;
    }
}
