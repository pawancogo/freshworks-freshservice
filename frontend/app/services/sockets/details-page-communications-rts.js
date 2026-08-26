import Service, { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';

const CALLBACK_OPT_TYPE = 64;
const SOURCES_SHORT_NAME = { ticket: 'tkt' };
/**
 * @class SocketsCommunicationsUpdatesRtsService
 *
 * @description Acts as a RTS socket layer for zoom meetings updates, consuming the instance of SocketActionsRts class
 */
export default class SocketsCommunicationsUpdatesRtsService extends Service {
	@service currentUser;

	@tracked updates = { zoom: { updatesCount: 0, visible: false } };

	socketActionsRts = null;

	/**
	 * Sets the socket action instance context.
	 */
	setContext(socketActionRtsInstance) {
		this.socketActionsRts = socketActionRtsInstance;
	}

	/**
	 * Removes the socket action reference when closing the connection.
	 */
	removeContext() {
		delete this.socketActionsRts;
	}

	/**
	 * Prepare a dynamic channel name based on the model name and model ID.
	 * @param {Number} ticketDisplayId
	 * @param {String} moduleName
	 * @returns
	 */
	channels(ticketDisplayId, moduleName) {
		const channelName = `fs_${SOURCES_SHORT_NAME[moduleName]}_comm_update_${ticketDisplayId}`;
		let channelOption = {
			channelName,
			options: {
				opt: CALLBACK_OPT_TYPE,
				messageHandler: this.messageHandler.bind(this),
			},
		};

		return channelOption;
	}

	/**
	 * Handles incoming data from RTS and updates the communication details
	 * to reflect changes in the notification display.
	 * @param {Object} data
	 */
	messageHandler(data) {
		const { channel_type: channelType, event, metadata } = JSON.parse(data.msg);
		const isSelfAction = this.currentUser.userId === metadata?.actor_id;
		const isCreationOrDeletion = event === 'created' || event === 'deleted';

		if (isSelfAction && isCreationOrDeletion) {
			return;
		}

		const currentUpdateDetails = this.updates[channelType] || {
			updatesCount: 0,
			visible: false,
		};
		this.updates = {
			...this.updates,
			[channelType]: {
				updatesCount: currentUpdateDetails.updatesCount + 1,
				visible: true,
			},
		};
	}

	/**
	 * Resets the update details for a specific communication channel.
	 * @param {String} channelType
	 */
	@action
	resetChannelUpdates(channelType) {
		this.updates = {
			...this.updates,
			[channelType]: {
				updatesCount: 0,
				visible: false,
			},
		};
	}

	/**
	 * Resets all Zoom update details during unsubscribe.
	 * @method resetAllUpdates
	 */
	@action
	resetAllUpdates() {
		this.updates = { zoom: { updatesCount: 0, visible: false } };
	}
}
