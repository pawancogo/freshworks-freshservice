import { getOwner, setOwner } from '@ember/application';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { isEmpty, isPresent } from '@ember/utils';

import injectScripts from 'freshservice/utils/inject-scripts';
import { SCRIPTS } from 'freshservice/constants/injected-scripts';

/**
 * @class SocketActionsRts
 *
 * @description Acts a RTS base class containing all main methods
 * like init, subscribe channel, get users subscribed to channel, unsubscribe channel & close.
 *
 * Any consumer service of this class, will have to create a new instance of the same.
 */
export default class SocketActionsRts {
	@service currentUser;
	@service fetch;
	@service intl;

	@tracked channels;
	@tracked channelNames;
	@tracked source;
	@tracked areChannelsSubscribed = false;
	@tracked isConnected = false;

	SERVICE_ID = 'freshservice';
	RTS_URL = `rts?channel_name={channelNames}&source={source}`;

	/**
	 * Active RTS socket instance for the source
	 */
	rtsInstance = null;

	isIniting = false;

	/**
	 * Flag to enable logs from RTS.
	 * (To be set to true only in dev/staging envs)
	 */
	DEBUG = window.RTS_ENABLE_DEBUG_LOGS;

	get _rtsAccountInfoUrl() {
		return this.intl.formatMessage(this.RTS_URL, {
			channelNames: this.channelNames,
			source: this.source,
		});
	}

	/**
	 * @public
	 * @method fetchChannels
	 */
	get fetchChannels() {
		return this.channels;
	}

	/**
	 * Returns true if connected is already inited.
	 */
	get isInited() {
		return isPresent(this.rtsInstance);
	}

	get isIniting() {
		return this.isIniting && !this.isInited;
	}

	/**
	 * @constructor
	 * @param {String} source - Initiator page name
	 * 		- In fetch token API, BE has a separate handling for source='ticket_details' alone, rest will be skipped
	 * 		- Value to match the support present in `api/app/constants/itil/api_rts_constants.rb`
	 *
	 * - Each page that requires RTS APIs, will have to instantiate a new object for this class
	 * - This is generally instantiated inside a service that handled RTS for the page (ex: ticket-list-auto-refresh-rts, ticket-details-rts.js, etc)
	 *
	 * Example usage:
	 * 	this._socketActionsRts = new SocketActionsRts(this, 'ticket_details');
	 * 	this._socketActionsRts.fetchRTSAccountInfo(channelOptions);
	 */
	constructor(context, source) {

		// This is mandatory for service injection to work to access fetch, intl & currentUser inside this class, since this is just a native class.
		setOwner(this, getOwner(context));

		/* eslint-disable no-console */
		!source && console.error(`Mandatory param missing - 'source' for the instantiation for SocketActionsRts class !`);

		this.source = source;
	}

	// PUBLIC METHODS

	/**
	 * Gets RTS account info and inits socket
	 *
	 * @public
	 * @method fetchRTSAccountInfo - main method to be invoked by the consumer, which inits the RTS connection by itself
	 * @param {Array of Objects} channels
	 */
	fetchRTSAccountInfo(channels, options = {}) {
		const { autoSubscribeAfterInit = true } = options;

		// Validate params
		if (isEmpty(channels)) {
			/* eslint-disable no-console */
			console.error(`RTS cannot be inited. Missing mandatory param - 'channels'`);
			return;
		}

		this._updateChannelNames(channels);

		this.fetch
			.request(this._rtsAccountInfoUrl)
			.then((response) => this._initializeRTS(response, channels, autoSubscribeAfterInit))
			.catch(() => {
				/* eslint-disable no-console */
				console.error('RTS log :: Failed to fetch RTS account info');
			});
	}

	/**
	 * @public
	 * @method updateChannels
	 * @param {Array of Objects} channels
	 */
	updateChannels(channels) {
		this.channels = channels;
		this._updateChannelNames(channels);
	}

	/**
	 * @public
	 * @method subscribeToChannels
	 * @param {Array of Objects} channels
	 */
	subscribeToChannels(channels) {
		this.channels = channels;

		if (isEmpty(channels)) {
			return;
		}

		let channelsToSubscribe = 0;
		let channelsSubscribed = 0;

		const wrapCallback = (cb) => {
			cb?.();
			if (channelsToSubscribe === ++channelsSubscribed) {
				this.areChannelsSubscribed = true;
			}
		};

		channels.forEach((channel) => {
			let callback = wrapCallback.bind(this, channel.callback);
			/**
			 * skipSubscription {Boolean} -> Used to skip subscribing to the channel.
			 * There are scenarios where we don't have to subscribe to few channels during the initial page load.
			 * (on-demand based subscription)
			 */
			if (!channel.skipSubscription) {
				channelsToSubscribe++;
				this.subscribeToChannel(channel.channelName, callback, channel.options);
			}
		});
	}

	/**
	 * Subscribes to the single given channel
	 *
	 * @public
	 * @method subscribeToChannel
	 * @param {String} channelName
	 * @param {Function} callback
	 * @param {Object} options
	 */
	subscribeToChannel(channelName, callback, options) {
		// The subscriptions done via `subscribeSocket` are unique to a particular socket
		// (socket based subscription)

		this.rtsInstance?.subscribeSocket(channelName, callback, options);
	}

	/**
	 * @public
	 * @method usersSubscribedToChannel
	 * @param {String} channelName
	 * @param {*} callBack
	 * @param {*} options
	 */
	usersSubscribedToChannel(channelName, callBack, options) {
		this.rtsInstance?.channelWho(channelName, callBack, options);
	}

	/**
	 * Unsubscribes from the channels that were already subscribed and close socket connection if needed
	 * (Bulk un-subscription)
	 *
	 * @public
	 * @method unsubscribeChannels
	 * @param {Boolean} shouldCloseSocket: Close socket in the end, once all un-subscription is done
	 * (since socket may not be needed anymore, due to page navigation, etc.,)
	 */
	unsubscribeChannels(shouldCloseSocket = false, callbacks = {}) {
		let channels = this.channels || [];
		let { eachChannelCb, socketCloseCb } = callbacks;

		if (isEmpty(channels)) {
			return;
		}

		let unsubscribedChannelCount = 0;

		const callBack = (channelName) => {
			eachChannelCb?.(channelName);
			if (shouldCloseSocket) {
				unsubscribedChannelCount++;
				if (unsubscribedChannelCount === channels.length) {
					this._closeRTSSocket(socketCloseCb);
				}
			}
		};

		this.channels.forEach(({ channelName, options }) => {
			this.unsubscribeChannel(channelName, callBack.bind(this, channelName), options);
		});
	}

	/**
	 * Unsubscribe from a single given channel
	 *
	 * @public
	 * @method unsubscribeChannel
	 * @param {String} channelName
	 * @param {Function} callBack
	 * @param {Object} options
	 */
	unsubscribeChannel(channelName, callBack, options) {
		/**
		 * IMPORTANT:
		 * Since FS uses socket based subscription type,
		 * `unsubscribeAll()` should NOT be in place of `unsubscribeSocket(chName)`,
		 * as the former does the un-subscription at the client level instead of doing at each
		 * socket level as latter, and in a typical multi-tabs FS scenario - every other tab
		 * will lose the socket connection, resulting in loss of all RTS functionalities in
		 * all those tabs.
		 *
		 * Hence `unsubscribeSocket(chName)` is the preferred way, and an average delay
		 * of 2.5-3s on the RTS side for unsubscribing a channel is expected.
		 * (Worst case, it could even reach 4s range for few cx due to network latency)
		 */
		this.rtsInstance?.unsubscribeSocket(channelName, callBack, options);
	}

	// PRIVATE METHODS

	/**
	 * This method will be called by RTS whenever token expires
	 *
	 * @private
	 * @method _fetchToken
	 * @param {Function} callback
	 */
	_fetchToken(callback) {
		this.fetch
			.request(this._rtsAccountInfoUrl)
			.then((res) => callback(res.rts.token));
	}

	/**
	 * Initializes the RTS socket with the given configuration
	 *
	 * @private
	 * @method _initializeRTS
	 * @param response {Object}
	 * @param channels {Array}
	 */
	_initializeRTS(response, channels, autoSubscribeAfterInit) {
		isPresent(channels) && (this.channels = channels);

		if (!response?.rts) return;
		if (!response.rts.cdn_url) return;

		this.isIniting = true;

		const { rts_account_id: accId = '', url: origin, cdn_url: rtsCdnUrl, token } = response.rts;
		const RTS_OPTIONS = {
			accId, origin, token,
			userId: this.currentUser.userId,
			serviceId: this.SERVICE_ID,
			fetchToken: this._fetchToken.bind(this),
			onConnect: this._onSocketConnection.bind(this, autoSubscribeAfterInit),
			debug: this.DEBUG,
		};

		const setupRTS = () => {
			if (!window.RTS) return; // Inject script failed for some reason. Bail out.
			// Init RTS
			this.rtsInstance = new window.RTS(RTS_OPTIONS);
		};

		if (window.RTS) { /* Loaded already via legacy ? */
			setupRTS();
		} else {
			document.addEventListener('RTS:READY', setupRTS, { once: true });
			injectScripts({ src: rtsCdnUrl, id: SCRIPTS.rtsjs }); /* Load RTS library from given region-specific CDN URL, on window */
		}
	}

	/**
	 * @private
	 * @method _updateChannelNames
	 */
	_updateChannelNames(channels=[]) {
		if (channels.length >= 2) {
			this.channelNames = channels.map((channel) => channel.channelName).join();
		} else if (channels.length) {
			this.channelNames = channels[0].channelName;
		}
	}

	/**
	 * onConnect callback for the socket
	 *
	 * @private
	 * @method _onSocketConnection
	 */
	_onSocketConnection(autoSubscribeAfterInit = true) {
		this.isConnected = true;
		autoSubscribeAfterInit && this.subscribeToChannels(this.channels);
	}

	/**
	 * @private
	 * @method _closeRTSSocket
	 */
	_closeRTSSocket(callback) {
		this.rtsInstance?.close();
		delete this.rtsInstance;
		this.isIniting = false;
		this.areChannelsSubscribed = false;
		this.isConnected = false;
		callback?.();
	}
}
