import Service from '@ember/service';
import { JOURNEY_REQUEST_CHANNELS } from 'freshservice/constants/module-journeys';
import SocketActionsRts from 'freshservice/Class/socket-actions-rts';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { isPresent } from '@ember/utils';
import ENV from 'freshservice/config/environment';

export default class JourneyRequestsListAutoRefreshRtsService extends Service {
  @service currentUser;
  @service logger;
  @tracked requestStatusUpdates = [];
  @tracked isPillVisible;

  get _rtsChannels() {
		let channels = [];
		let channelOption = {
			channelName: '',
			options: {
				opt: 0, // subscribe to main channel only
				messageHandler: this.onRTSMessageCallback.bind(this),
			}
		};

    channelOption.channelName = JOURNEY_REQUEST_CHANNELS.listViewChannel;
    channels.push(channelOption);

		return channels;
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
   * Check if the request row is in the view
   * @param {Object} updateInfo 
   * @returns {Boolean}
   */
  _checkIfRequestInView(updateInfo) {
    const requestRow = document.querySelector(`[data-display-id="${updateInfo?.model_properties?.display_id}"]`);
    return isPresent(requestRow);
  }

  onRTSMessageCallback(data) {
    const payload = JSON.parse(data.msg);
    this.logger.info('journey-requests-list-rts payload', payload);
    const updateInfo = this._handleJourneyEntityUpdates(payload);
    const isRequestInView = this._checkIfRequestInView(updateInfo);
    if (isRequestInView || ENV.environment === 'test') {
      this.requestStatusUpdates = [...this.requestStatusUpdates, updateInfo];
      this.isPillVisible = true;
    }
  }

  initializeRTSConnection() {
		let options = this._rtsChannels;

		this._socketActionsRts = new SocketActionsRts(this, 'journeys');
		this._socketActionsRts.fetchRTSAccountInfo(options);
	}

  closeRTSConnection(shouldCloseSocket=true) {
		this._resetAndUnsubscribeChannels(shouldCloseSocket);
	}

  _resetAndUnsubscribeChannels(shouldCloseSocket) {
		this._socketActionsRts?.unsubscribeChannels(shouldCloseSocket);
		this._socketActionsRts = null;
	}

  @action
  resetUpdates() {
    this.requestStatusUpdates = [];
    this.isPillVisible = false;
  }
}