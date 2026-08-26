import Service, { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { isPresent } from '@ember/utils';

const CALLBACK_OPT_TYPE = 64;
const SOURCES_SHORT_NAME = { ticket: 'tkt' };
const DEFAULT_UPDATE_STATE = { updatesCount: 0, visible: false };

/**
 * @class SocketsPostIncidentReportRtsService
 *
 * @description Core RTS service for Post Incident Report real-time updates. Handles channel creation,
 * message processing, and update state management. Works in conjunction with SocketActionsRts to
 * provide real-time notifications for PIR changes excluding self-initiated actions.
 */
export default class SocketsPostIncidentReportRtsService extends Service {
	@service currentUser;

	@tracked updates = { ...DEFAULT_UPDATE_STATE };

	socketActionsRts = null;

	/**
	 * @public
	 * @method setContext
	 * @param {SocketActionsRts} socketActionRtsInstance - The SocketActionsRts instance for RTS communication
	 * @description Establishes the socket context reference for real-time communication
	 */
	setContext(socketActionRtsInstance) {
		this.socketActionsRts = socketActionRtsInstance;
	}

	/**
	 * @public
	 * @method removeContext
	 * @description Cleanly removes the socket reference to prevent memory leaks during disconnection
	 */
	removeContext() {
		delete this.socketActionsRts;
	}

	/**
	 * @public
	 * @method channels
	 * @param {String|Number} ticketDisplayId - The display ID of the ticket
	 * @param {String} moduleName - The module name (e.g., 'ticket')
	 * @returns {Object} Channel configuration object with name and options
	 * @description Generates dynamic channel configuration for PIR real-time updates with proper message handling
	 */
	channels(ticketDisplayId, moduleName) {
		if (!isPresent(ticketDisplayId) || !isPresent(moduleName)) {
			console.warn('PIR RTS: Missing required parameters for channel creation');
			return null;
		}

		const channelName = `fs_${SOURCES_SHORT_NAME[moduleName]}_pir_update_${ticketDisplayId}`;

		return {
			channelName,
			options: {
				opt: CALLBACK_OPT_TYPE,
				messageHandler: this.messageHandler.bind(this),
			},
		};
	}

	/**
	 * @public
	 * @method messageHandler
	 * @param {Object} data - RTS message data containing PIR update information
	 * @description Processes incoming RTS messages and updates notification state, filtering out self-initiated actions
	 */
	messageHandler(data) {
		const { metadata } = JSON.parse(data?.msg);

		const isSelfAction = this.currentUser.userId === metadata?.actor_id;
		if (isSelfAction) {
			return;
		}
		this.updates = {
			updatesCount: (this.updates?.updatesCount || 0) + 1,
			visible: true,
		};
	}

	/**
	 * @public
	 * @action
	 * @method setUpdates
	 * @param {Object} updateData - Object containing update properties to merge
	 * @description Updates the PIR notification state with provided data, merging with existing state
	 */
	@action
	setUpdates(updateData = {}) {
		this.updates = {
			...this.updates,
			...updateData,
		};
	}

	/**
	 * @public
	 * @action
	 * @method resetUpdates
	 * @description Resets PIR update notifications to default state, typically called during channel unsubscription or cleanup
	 */
	@action
	resetUpdates() {
		this.updates = { ...DEFAULT_UPDATE_STATE };
	}
}
