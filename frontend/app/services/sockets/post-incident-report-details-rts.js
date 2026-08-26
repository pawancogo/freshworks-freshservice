import Service, { inject as service } from '@ember/service';
import SocketActionsRts from 'freshservice/Class/socket-actions-rts';
import { isPresent } from '@ember/utils';

/**
 * @class SocketsPostIncidentReportDetailsRtsService
 *
 * @description Service for Post Incident Report Real-Time Socket connections.
 * Manages the lifecycle of PIR-specific RTS connections with optimized channel preparation
 * that supports both specific ticket connections and wildcard connections for eager initialization.
 * Includes connection deduplication and state tracking to prevent unnecessary reconnections.
 */
export default class SocketsPostIncidentReportDetailsRtsService extends Service {
	_socketActionsRts = null;
	_currentTicketDisplayId = null;
	_currentModuleName = null;

	@service('sockets.post-incident-report-rts') _postIncidentReportRts;

	/**
	 * @public
	 * @readonly
	 * @description Returns true if RTS connection is currently initializing
	 */
	get isRTSInitializing() {
		return this._socketActionsRts?.isIniting ?? false;
	}

	/**
	 * @public
	 * @readonly
	 * @description Returns true if RTS connection has been successfully initialized
	 */
	get isRTSInitialized() {
		return this._socketActionsRts?.isInited ?? false;
	}

	/**
	 * @private
	 * @method _postIncidentReportChannels
	 * @param {String} ticketDisplayId - The display ID of the ticket
	 * @param {String} moduleName - The module name (typically 'ticket')
	 * @returns {Object} Channel configuration for PIR RTS
	 * @description Generates channel configuration for PIR real-time updates
	 */
	_postIncidentReportChannels(ticketDisplayId, moduleName) {
		return this._postIncidentReportRts.channels(ticketDisplayId, moduleName);
	}

	/**
	 * @private
	 * @method _setupReferences
	 * @description Initializes the SocketActionsRts instance with PIR identifier and establishes
	 * context for the PIR RTS service to enable bidirectional real-time communication.
	 */
	_setupReferences() {
		this._socketActionsRts = new SocketActionsRts(this, 'post_incident_report');

		this._postIncidentReportRts.setContext(this._socketActionsRts);
	}

	/**
	 * @private
	 * @method _removeReferences
	 * @description Cleans up socket instance, removes PIR service context, and resets tracking variables
	 * to prevent memory leaks and ensure clean disconnections.
	 */
	_removeReferences() {
		delete this._socketActionsRts;
		this._postIncidentReportRts.removeContext();
		this._currentTicketDisplayId = null;
		this._currentModuleName = null;
	}

	/**
	 * @private
	 * @method _shouldSkipConnection
	 * @param {String} ticketDisplayId - The display ID of the ticket
	 * @param {String} moduleName - The module name
	 * @returns {Boolean} True if connection should be skipped
	 * @description Determines if connection should be skipped based on initialization state or existing connection to same ticket/module
	 */
	_shouldSkipConnection(ticketDisplayId, moduleName) {
		return (
			this.isRTSInitializing ||
			(this.isRTSInitialized &&
				this._currentTicketDisplayId === ticketDisplayId &&
				this._currentModuleName === moduleName)
		);
	}

	/**
	 * @public
	 * @method prepareChannelOptions
	 * @param {String} ticketDisplayId - The display ID of the ticket
	 * @param {String} moduleName - The module name (typically 'ticket')
	 * @returns {Object} Object containing channelOptions array and optional extras for RTS initialization
	 * @description Prepares channel options with support for specific ticket channels
	 */
	prepareChannelOptions(ticketDisplayId, moduleName) {
		let channelOptions, extras;
		if (isPresent(ticketDisplayId) && isPresent(moduleName)) {
			channelOptions = [
				this._postIncidentReportChannels(ticketDisplayId, moduleName),
			];
		} else {
			channelOptions = [{ channelName: '*' }];
			extras = { autoSubscribeAfterInit: false };
		}

		return { channelOptions, extras };
	}

	/**
	 * @public
	 * @method initializeRTSConnection
	 * @param {String} ticketDisplayId - The display ID of the ticket
	 * @param {String} moduleName - The module name (typically 'ticket')
	 * @description Initializes RTS connection for PIR updates with connection deduplication optimization
	 * and support for both specific ticket connections and eager initialization patterns.
	 */
	initializeRTSConnection(ticketDisplayId, moduleName) {
		if (this._shouldSkipConnection(ticketDisplayId, moduleName)) {
			console.debug(
				'PIR RTS: Skipping connection - already connected or initializing'
			);
			return;
		}
		this._currentTicketDisplayId = ticketDisplayId;
		this._currentModuleName = moduleName;
		this._setupReferences();
		const { channelOptions, extras } = this.prepareChannelOptions(
			ticketDisplayId,
			moduleName
		);
		this._socketActionsRts.fetchRTSAccountInfo(channelOptions, extras);
	}

	/**
	 * @private
	 * @method _resetAndUnsubscribeChannels
	 * @param {Boolean} shouldCloseSocket - Whether to completely close the socket connection
	 * @description Performs complete cleanup by resetting PIR updates, unsubscribing from channels,
	 * and removing all references to ensure clean disconnection without memory leaks.
	 */
	_resetAndUnsubscribeChannels(shouldCloseSocket) {
		this._postIncidentReportRts.resetUpdates();
		this._socketActionsRts?.unsubscribeChannels(shouldCloseSocket);
		this._removeReferences();
	}

	/**
	 * @public
	 * @method closeRTSConnection
	 * @description Cleanly closes the RTS connection by performing complete cleanup operations.
	 * Should be called when component is destroyed or PIR updates are no longer needed.
	 */
	closeRTSConnection() {
		this._resetAndUnsubscribeChannels(true);
	}
}
