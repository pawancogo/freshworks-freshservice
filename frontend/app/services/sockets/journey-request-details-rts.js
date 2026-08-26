import Service, { inject as service } from '@ember/service';
import { action } from '@ember/object';
import SocketActionsRts from 'freshservice/Class/socket-actions-rts';
import { isPresent } from '@ember/utils';
import { tracked } from '@glimmer/tracking';
import { JOURNEY_REQUEST_CHANNELS } from 'freshservice/constants/module-journeys';

const CALLBACK_OPT_TYPE = 513; // subscribe to main channel and notify channel with presence notifications enabled on notify channel
const RTS_MODEL_MAP = {
    request: 'journeyrequest',
    phase: 'journeyrequestphase',
    activity: 'journeyrequestactivity',
}
/**
 * @class SocketsJourneyRequestDetailsRtsService
 *
 * @description Instantiates the RTS socket layer using SocketActionsRts for Journey Request Details - Auto refresh & Agent collision
 */
export default class SocketsJourneyRequestDetailsRtsService extends Service {
    journeyRequestDisplayId;
    _socketActionsRts = null;

    @service currentUser;
    @service logger;
    @tracked requestStatusUpdates = [];
    @tracked phaseUpdates = [];
    @tracked activityUpdates = [];
    @tracked isPillVisible = false;

    @tracked phasesUpdated = false; // For silent phases updates via request status change
    @tracked activitiesUpdated = false; // For silent activity updates via request status change

    @tracked reloadPhases = false; // For refreshing the phases on different actor updates
    @tracked reloadActivities = false; // For refreshing the activities on different actor updates
    @tracked reloadSpecificActivities = false; // For refreshing the specific activities on different actor updates

    get rtsChannels() {
        let channelOption = {
            channelName: '',
            options: {
                opt: CALLBACK_OPT_TYPE,
                messageHandler: this.onRTSMessageCallback.bind(this),
            }
        };

        // journey request autorefresh channel
        channelOption.channelName = `${JOURNEY_REQUEST_CHANNELS.detailViewChannel}${this.journeyRequestDisplayId}`;
        channelOption.callback = () => { /** Callback after channel is connected */};

        return channelOption;
    }

    get areChannelsSubscribed() {
        return this._socketActionsRts?.areChannelsSubscribed;
    }

    get socketActionsRts() {
        return this._socketActionsRts;
    }

    channels(journeyRequestDisplayId) {
        this.journeyRequestDisplayId = journeyRequestDisplayId;
        // Set context for other services if needed
        return this.rtsChannels;
    }

    onRTSMessageCallback(data) {
        let rtsPayload = JSON.parse(data.msg);
        this.logger.info('journey-request-details-rts payload', rtsPayload);
        this.updateJourneyRequestNotification(rtsPayload);
    }

    _handleJourneyEntityUpdates(payload) {
        // Changes => has the update info from-to
        // model_properties => has the model info
        // actor => has the info of who triggered the change
        const { changes, model_properties, actor } = payload;
        const [from_status, to_status] = changes?.model_changes?.status || [];
        const updateInfo = {
            fromStatus: from_status,
            toStatus: to_status,
            isDifferentActor: actor?.id !== this.currentUser.userData?.user_id,
            actor: actor,
            model_properties: model_properties,
        }
        return updateInfo;
    }

    /**
     * Handling notification data based on journey request update types
     *
     * @private
     * @method updateJourneyRequestNotification
     */
    updateJourneyRequestNotification(payload) {
        const updateInfo = this._handleJourneyEntityUpdates(payload);
        switch (payload.model) {
            case RTS_MODEL_MAP.request:
                this.requestStatusUpdates = [...this.requestStatusUpdates, updateInfo];
                break;
            case RTS_MODEL_MAP.phase:
                this.phaseUpdates = [...this.phaseUpdates, updateInfo];
                break;
            case RTS_MODEL_MAP.activity:
                this.activityUpdates = [...this.activityUpdates, updateInfo];
                break;
            default:
                break;
        }
        this.isPillVisible = true;
    }

    setEntityReloadState(reloadPhases, reloadActivities) {
        this.reloadPhases = reloadPhases ?? this.reloadPhases;
        this.reloadActivities = reloadActivities ?? this.reloadActivities;
    }

    _setupReferences() {
        this._socketActionsRts = new SocketActionsRts(this, 'journeys');
    }

    _removeReferences() {
        this._socketActionsRts = null;
    }
    
    prepareChannelOptions(journeyRequestDisplayId) {
        let channelOptions;

        this.journeyRequestDisplayId = journeyRequestDisplayId;
    
        if(isPresent(journeyRequestDisplayId)) {
            channelOptions = [
                this.channels(this.journeyRequestDisplayId)
            ];
        }

        return { channelOptions };
    }
    
    // options = {skipAutoRefresh, reuseInstanceIfExisting}
    initializeRTSConnection(journeyRequestDisplayId) {
        this._setupReferences();
        let { channelOptions } = this.prepareChannelOptions(journeyRequestDisplayId);
    
        this._socketActionsRts.fetchRTSAccountInfo(channelOptions);
    }

    @action
	hideNotification() {
		this.isPillVisible = false;
	}

    /**
     * Resets existing journey request's notifications
     *
     * @public
     * @method resetUpdates
     */
    @action
    resetUpdates() {
        this.requestStatusUpdates = [];
        this.phaseUpdates = [];
        this.activityUpdates = [];
        this.isPillVisible = false;
        this.phasesUpdated = false;
        this.activitiesUpdated = false;
    }

    /**
     * Resets existing journey request's auto-refresh notifications
     *
     * @public
     * @method resetJourneyRequestDetails
     */
    @action
    resetJourneyRequestDetails() {
        this.resetUpdates();
    }

    /**
     * @private
     * @method resetAndUnsubscribeChannels
     */
    _resetAndUnsubscribeChannels(shouldCloseSocket /*, callbacks */) {
        this.resetJourneyRequestDetails();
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