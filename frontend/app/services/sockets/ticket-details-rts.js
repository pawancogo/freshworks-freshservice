import Service, { inject as service } from '@ember/service';
import { action } from '@ember/object';
import SocketActionsRts from 'freshservice/Class/socket-actions-rts';
import { isPresent } from '@ember/utils';

/**
 * @class SocketsTicketDetailsRtsService
 *
 * @description Instantiates the RTS socket layer using SocketActionsRts for Tickets Details - Auto refresh & Agent collision
 */
export default class SocketsTicketDetailsRtsService extends Service {
    ticketDisplayId;

    _socketActionsRts = null;

    @service('sockets.ticket-details-auto-refresh-rts') _autoRefreshRts;
    @service('sockets.ticket-details-freddy-rts') _freddyRts;
    @service('sockets.ticket-details-agent-collision-rts') _agentCollisionRts;
    @service('sockets.writing-assistant-freddy-rts') _writingAssistantFreddyRts;
    @service('sockets.details-page-communications-rts')
		_detailsPageCommunicationsRts;
    @service('sockets.requested-item-rts') _requestedItemActiveDocumentRts;
    @service('sockets.post-incident-report-rts') _postIncidentReportRts;
    @service currentAccount;

    get areChannelsSubscribed() {
        return this._socketActionsRts?.areChannelsSubscribed;
    }

    get isIniting() {
      return this._socketActionsRts?.isIniting;
    }
    
    get isInited() {
        return this._socketActionsRts?.isInited;
    }

    get socketActionsRts() {
      return this._socketActionsRts;
    }

    _autoRefreshChannels(skip) {
        return skip ? [] : [this._autoRefreshRts.channels(this.ticketDisplayId)];
    }

    _agentCollisionChannels(skipSubscription) {
        if (this.currentAccount.hasFeature('collision')) {
            return [...this._agentCollisionRts.channels(this.ticketDisplayId, skipSubscription)];
        }
        return [];
    }

    _freddyChannels() {
        if (this.currentAccount.isFreddyCopilotEnabled) {
            return this._freddyRts.channels(this.ticketDisplayId);
        }
        return [];
    }

    _writingAssistantChannels() {
        if (this.currentAccount.isWritingAssistantEnabled) {
            return this._writingAssistantFreddyRts.channels();
        }
        return [];
    }


    _communicationUpdatesChannels() {
        return [
            this._detailsPageCommunicationsRts.channels(
                this.ticketDisplayId,
                'ticket'
            ),
        ];
    }

    _postIncidentReportRtsChannels() {
        return [
            this._postIncidentReportRts.channels(this.ticketDisplayId, 'ticket'),
        ];
    }

    _requestedItemActiveDocumentRtsChannels() {
        return [this._requestedItemActiveDocumentRts.channels(this.ticketDisplayId)];
    }

    _setupReferences() {
        this._socketActionsRts = new SocketActionsRts(this, 'ticket_details');
        this._autoRefreshRts.setContext(this._socketActionsRts);
        this._agentCollisionRts.setContext(this._socketActionsRts);
        this._freddyRts.setContext(this._socketActionsRts);
        this._writingAssistantFreddyRts.setContext(this._socketActionsRts);
        this._detailsPageCommunicationsRts.setContext(this._socketActionsRts);
        this._requestedItemActiveDocumentRts.setContext(this._socketActionsRts);
        this._postIncidentReportRts.setContext(this._socketActionsRts);
    }

    _removeReferences() {
        delete this._socketActionsRts;
        this._autoRefreshRts.removeContext();
        this._agentCollisionRts.removeContext();
        this._freddyRts.removeContext();
        this._writingAssistantFreddyRts.removeContext();
        this._detailsPageCommunicationsRts.removeContext();
        this._requestedItemActiveDocumentRts.removeContext();
        this._postIncidentReportRts.removeContext();
    }
    
    prepareChannelOptions(ticketDisplayId, skipAutoRefresh = false) {
        let channelOptions, extras;

        this.ticketDisplayId = ticketDisplayId;
	
        if(isPresent(ticketDisplayId)) {
            channelOptions = [
                ...this._autoRefreshChannels(skipAutoRefresh),
                ...this._freddyChannels(),
                ...this._writingAssistantChannels(),
                ...this._communicationUpdatesChannels(),
                ...this._agentCollisionChannels(!skipAutoRefresh), // When auto refresh is skipped, agent collision should be subscribed on page load.
                ...this._requestedItemActiveDocumentRtsChannels(),
                ...this._postIncidentReportRtsChannels()
            ]; // 1(or 0) + 4
        } else {
            /**
             * Not passing ticketDisplayId implies an attempt by the caller, to eager-establish RTS cnx asap 
             * and do not need subscription of channels at this point in time
             */
            channelOptions = [{ channelName: '*' }];
            extras = { autoSubscribeAfterInit: false };
        }

        return { channelOptions, extras };
    }
    
    // options = {skipAutoRefresh, reuseInstanceIfExisting}
    initializeRTSConnection(ticketDisplayId, options = {}) {
        // Skip new connection, if already inited ?
        if (options?.reuseInstanceIfExisting && this._socketActionsRts && this._socketActionsRts.isIniting) {
            return;
        }

        this._setupReferences();
        let { channelOptions, extras } = this.prepareChannelOptions(ticketDisplayId, options?.skipAutoRefresh);
	
        this._socketActionsRts.fetchRTSAccountInfo(channelOptions, extras);
    }

    /**
     * Resets existing ticket's auto-refresh notifications
     *
     * @public
     * @method resetTicketDetails
     */
    @action
    resetTicketDetails(transition) {
        // If route's queryParams alone changed, then no need to reset existing rts data.
        if(this.ticketDisplayId == transition?.to?.parent?.params?.ticket_id) {
            return;
        }
        this._agentCollisionRts.resetUpdates();
        this._autoRefreshRts.resetUpdates();
        this._freddyRts.resetUpdates();
        this._detailsPageCommunicationsRts.resetAllUpdates();
        this._postIncidentReportRts.resetUpdates();
    }

    /**
     * @private
     * @method resetAndUnsubscribeChannels
     */
    _resetAndUnsubscribeChannels(shouldCloseSocket /*, callbacks */) {
        this.resetTicketDetails();
        this._socketActionsRts?.unsubscribeChannels(shouldCloseSocket, {});
        this._removeReferences();
    }
    
    /* @public */
    subscribeChannels(channels) {
        this._socketActionsRts.subscribeToChannels(channels);
    }

    /**
     * Unsubscribes from all channels and terminates the socket
     *
     * @public
     * @method closeRTSConnection
     * @param shouldCloseSocket {Boolean}
     * @param callbacks {eachChannelCb:Function, socketCloseCb: Function}
     */
    closeRTSConnection(shouldCloseSocket, callbacks) {
        this._resetAndUnsubscribeChannels(shouldCloseSocket, callbacks);
    }
}
