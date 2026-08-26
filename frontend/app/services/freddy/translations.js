import FreddyAddonService from 'freshservice/services/freddy/addon';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { debounce } from '@ember/runloop';
import { v4 } from 'uuid';
import { task } from 'ember-concurrency';
import ENV from 'freshservice/config/environment';
import TranslationPayloadHandler from 'freshservice/Class/freddy/ai-translation/payload-handler';
import { LANGUAGES } from 'freshservice/constants/common/languages';
import { stripNbsp, splitFreddyTranslatedString, TRANSLATE_DELIMITER } from 'freshservice/utils/freddy-translate';

const API_URL = {
	TRANSLATE: 'languages/translate',
	DETECT: 'languages/detect'
}

// Only limited message arrays can be handled in one API call in the Freddy's multi thread calls to Azure API.
// So, we need to split the messages into chunks and send them in multiple API calls.
const TRANSLATE_CHUNK_THRESHOLD = 10;
const MAX_API_CONCURRENCY = 3;
const DEBOUNCE_TIME_UI_UPDATE = {
	DETECT: 50,
	TRANSLATE: 150
};

const UNSUPPORTED_LANG = '-';

export default class TranslationService extends FreddyAddonService {
	@service fetch;
	@service router;
	@service('sockets.freddy-translation-rts') socket;

	@tracked liveTranslateOn = false;
	@tracked translationEligibleComponents = 0;
	@tracked mandateFullPageBadge = false;
	@tracked triggerTranslateFromQuickAction = false;

	currentUserLang         = this.currentUser.language || this.currentAccount.language;
	isRTL                   = this.currentUser.isRtl;
	translationPH           = null;
	detectPayload           = [];
	detectionAwaiting       = [];
	uniqueId                = v4();

	// For debugging purpose
	debug            = (ENV.environment === 'development') || (window?.localStorage?.getItem('debug_ui') === 'true');
	consoleMsgPrefix = '🤖';
	log = this.debug ? console.log.bind(console) : () => {};

	RTSStatusInfo = {
		detect : {
			channelName: `fs_freddy_detection_${this.currentUser.userId}_${this.currentAccount.id}_${this.uniqueId}`,
			subscriptionSuccess: false,
			subscriptionInProgress: false,
			waitingForSubscription: false,
			messageHandler: this.onDetect.bind(this),
			apiFnName: 'detectLanguage'
		},
		translate : {
			channelName: `fs_freddy_translation_${this.currentUser.userId}_${this.currentAccount.id}_${this.uniqueId}`,
			subscriptionSuccess: false,
			subscriptionInProgress: false,
			waitingForSubscription: false,
			messageHandler: this.onTranslate.bind(this),
			apiFnName: 'translateMultiple'
		}
	}

	get rtsToFSApiContext() {
		const traceId = this.socket.getTracerIndex();
		return {
			translate: {
				channel_name : this.RTSStatusInfo.translate.channelName,
				context_type : 'lang_translate',
				ti           : traceId
			},
			detect: {
				channel_name : this.RTSStatusInfo.detect.channelName,
				context_type : 'lang_detect',
				ti           : traceId
			}
		}
	}

	constructor() {
		super(...arguments);
		this.initTranslatePayloadHandler();
	}

	initRTS() {
		this.log('checking if connection already initialized is available for RTS?', !(this.socket.isSocketConnected || this.socket.hasInited));
		if(this.hasFreddyTranslationsEnabled && !(this.socket.isSocketConnected || this.socket.hasInited)) {
			this.log('initializing RTS connection');
			this.socket.initializeRTSConnection([this.RTSStatusInfo.detect.channelName, this.RTSStatusInfo.translate.channelName]);
		}
	}

	subscribeChannel(channelType) {
		!this.socket.isSocketConnected && this.initRTS();

		if(this.RTSStatusInfo[channelType].subscriptionInProgress) {
			return;
		}

		const rtsInfo = this.RTSStatusInfo[channelType];
		const options = { opt: 0, messageHandler: rtsInfo.messageHandler };
		this.log(this.consoleMsgPrefix, 'Subscribing for', channelType);
		this.socket.subscribeChannel(rtsInfo.channelName, () => this.onChannelSubscribe(channelType), options)
		rtsInfo.subscriptionInProgress = true;
	}

	onChannelSubscribe(channelType) {
		const rtsInfoContext = this.RTSStatusInfo[channelType];
		rtsInfoContext.subscriptionSuccess = true;
		rtsInfoContext.subscriptionInProgress = false;
		this.log(this.consoleMsgPrefix, `Channel Subsribed for ${channelType}`, rtsInfoContext.waitingForSubscription);

		if(rtsInfoContext.waitingForSubscription) {
			this.log(this.consoleMsgPrefix, 'Calling API after subscription success 📶', rtsInfoContext.apiFnName)
			this[rtsInfoContext.apiFnName]();
			rtsInfoContext.waitingForSubscription = false;
		}
	}

	isSubscriptionAvailable(channelType) {
		const RTSInfo = this.RTSStatusInfo[channelType];

		if(RTSInfo.subscriptionSuccess) {
			return true;
		}
		this.log(this.consoleMsgPrefix, 'Subscription not available for', channelType);
		RTSInfo.waitingForSubscription = true;
		this.subscribeChannel(channelType);
		return false;
	}

	toggleLiveTranslate() {
		this.liveTranslateOn = !this.liveTranslateOn;
		const liveTranslateEvent = new CustomEvent('liveTranslate', { detail: { liveTranslateOn: this.liveTranslateOn } });
		document.dispatchEvent(liveTranslateEvent);
	}

	initTranslatePayloadHandler() {
		this.translationPH = new TranslationPayloadHandler({
			currentUserLang: this.currentUserLang,
			log: this.log
		});
	}

	translateMultiple() {
		if(!this.isSubscriptionAvailable('translate')) {
			return;
		}
		/**
		 * Payload mapping and adding mapping for when the translation is received
		 */
		const tempPayload = [...this.translationPH.payload];
		this.translationPH.updateOnAwaiting();
		this.sequenceAPICall('translate', tempPayload.map(item => item.messagePayload));
	}

	_getErrorAndMessageCombined(responseData) {
		return [...responseData.messages, ...(responseData.error_messages || [])];
	}

	onTranslate(rtsMessage) {
		try {
			const response = JSON.parse(rtsMessage.msg);
			this.log(this.consoleMsgPrefix, 'Recevied Translation message from RTS', response);

			if(response.message_id) {
				this.evaluateFallbackRequirement(response)
			}
			else {
				this.onTranslationReceived(response);
			}
		}
		catch(e) {
			console.error(e);
		}
	}

	evaluateFallbackRequirement(response) {
		const data = this._getErrorAndMessageCombined(response);
		data.every(msg => {
			if(this.translationPH.responseReceivedFor[msg.ref.id]?.[msg.ref.part] === undefined) {
				this.fetchRTSCachedMessage.perform(response.message_id, this.onTranslationFallbackReceived.bind(this));
				return false;
			}
		});
	}

	onTranslationFallbackReceived(fallbackResponse) {
		const response = JSON.parse(fallbackResponse);
		this.log(this.consoleMsgPrefix, 'Fallback Received', response);
		this.onTranslationReceived(response);
	}

	onTranslationReceived(response) {
		const messages = response?.messages ?? [];
		for (const msg of messages) {
			const raw = msg?.translated_text;
			if (Array.isArray(raw) && raw.length > 0) {
				const first = raw[0];
				if (raw.length === 1 && typeof first === 'string' && first.includes(TRANSLATE_DELIMITER)) {
					msg.translated_text = splitFreddyTranslatedString(first);
				} else if (raw.length > 1 && raw.every((s) => typeof s === 'string')) {
					msg.translated_text = raw;
				} else if (typeof first === 'string') {
					msg.translated_text = splitFreddyTranslatedString(first);
				}
			}
		}
		const data = this._getErrorAndMessageCombined(response);
		this.log(this.consoleMsgPrefix,'AI TRANSLATE ::: ', data);

		this.translationPH.processResponse(data);
		this.translationPH.respondToComponents();
	}

	translate(content, id, callback, toLanguage) {
		this.subscribeChannel('translate');
		this.log(this.consoleMsgPrefix, content, callback);
		this.translationPH.addPayload({ content, id, callback, toLanguage });
		debounce(this, this.translateMultiple, DEBOUNCE_TIME_UI_UPDATE.TRANSLATE);
	}

	/**
	 * Detect the language of the content
	 * Merges the payload and then sends the request to the server to detect the language
	 */
	detect(content, callback) {
		content.text = stripNbsp(content.text); // To improve the translation accuracy strip &nbsp; from the content.
		this.subscribeChannel('detect');
		this.detectPayload.push({ content, callback });
		debounce(this, this.detectLanguage, DEBOUNCE_TIME_UI_UPDATE.DETECT);
	}

	/**
	 * detect will check for subscription availability, update the payload for the API call
	 * and initiate the API call
	 */
	detectLanguage() {
		if(!this.isSubscriptionAvailable('detect')) {
			return
		}

		const tempDetect = [...this.detectPayload];
		this._updateOnDetectAwaiting(tempDetect);
		this.detectPayload = [];

		this.sequenceAPICall('detect', tempDetect.map(item => item.content || item));
	}

	/**
	 * @private
	 *
	 * will update the detectionAwaiting object with the payload to match the
	 * component callback with the response received from the RTS socket
	 *
	 */
	_updateOnDetectAwaiting(payload) {
		payload.forEach(item => {
			this.detectionAwaiting[item.content.ref.id] = item;
		});
	}

	/**
	 *
	 * @private
	 *
	 * onDetect will be called when the RTS socket receives the response for the language detection
	 * This will match the response with the component callback and call the callback with the detected language
	 *
	 */
	onDetect(rtsMessage) {
		try {
			const data = JSON.parse(rtsMessage.msg);
			const messages = data.messages;
			this.log(this.consoleMsgPrefix, 'AI DETECT ::: ', data);
			messages.forEach((item) => {
				/**
				 * Consider 'is_reliable' only if the 'itsm_lang_detection_reliability_check' is enabled. 
				 */
				let detectedLanguage = item.detected_language;
				const languageCodes = LANGUAGES.map(lang => lang.code);
				// Check if the detected language is supported
				if (languageCodes.includes(detectedLanguage)) {
					if (this.currentAccount.hasTempFeature('itsm_lang_detection_reliability_check') && !item.is_reliable) {
						detectedLanguage = UNSUPPORTED_LANG;
					}
				} else {
					detectedLanguage = UNSUPPORTED_LANG;
				}
				if (this.detectionAwaiting[item.ref.id]) {
					this.detectionAwaiting[item.ref.id].callback(detectedLanguage);
					this.detectionAwaiting[item.ref.id] = null;
				}
			});
		}
		catch(e) {
			console.error(e);
		}
	}

	sequenceAPICall(type, payload) {
		/**
		 * Breaking the payload into the chunks and sending them in multiple API calls as Freddy can't handle multithread
		 * more than the speocified threshold
		*/
		for (let i = 0; i < payload.length; i += TRANSLATE_CHUNK_THRESHOLD) {
			const newPayload = payload.slice(i, (i + TRANSLATE_CHUNK_THRESHOLD));
			this.fetchFromFreddy.perform(API_URL[type.toUpperCase()], {
				context: this.rtsToFSApiContext[type],
				messages: newPayload
			});
		}
	}

	@(task(function* (apiUrl, payload) {
		if(!this.hasFreddyTranslationsEnabled) {
			return;
		}

		this.log(this.consoleMsgPrefix,'CALLING CHUNK FOR TRANSLATE:::', payload.messages.length);
		yield this.fetch.request(apiUrl, {
			method: 'POST',
			body: payload
		}).catch(error => {
			console.error(error);
			payload.messages?.messages?.forEach((item, index) => {
				payload.messages[index].callback([]);
			});
		});
	}).maxConcurrency(MAX_API_CONCURRENCY).enqueue()) fetchFromFreddy;

	destroyRTS() {
		this.socket.closeRTSConnection(true);
		this.resetRTSInfo();
	}

	resetRTSInfo() {
		for(let rtsInfo in this.RTSStatusInfo) {
			this.RTSStatusInfo[rtsInfo].subscriptionSuccess = false;
			this.RTSStatusInfo[rtsInfo].subscriptionInProgress = false;
			this.RTSStatusInfo[rtsInfo].waitingForSubscription = false;
		}
	}

	updateTranslationEligibleComponents() {
		this.translationEligibleComponents++;
	}

	isNotUserLang(lang) {
		const isSupportedLang = this.isSupportedLang(lang);
		const isUserLang = (this.currentUserLang?.toLowerCase() === lang?.toLowerCase());
		return lang && isSupportedLang && !isUserLang;
	}

	isSupportedLang(lang) {
		return lang !== UNSUPPORTED_LANG;
	}

	/** Quick-actions Translate: show toolbar if needed; FullPageBadge handles translation. */
	triggerTranslationFromQuickAction() {
		this.triggerTranslateFromQuickAction = true;
		this.mandateFullPageBadge = true;
	}

	clearTriggerTranslateFromQuickAction() {
		this.triggerTranslateFromQuickAction = false;
	}

	reset() {
		this.clearTriggerTranslateFromQuickAction();
		this.translationPH.destroyReferences();
		this.initTranslatePayloadHandler();
		this.detectPayload                 = [];
		this.detectionAwaiting             = [];
		this.liveTranslateOn               = false;
		this.translationEligibleComponents = 0;
		this.mandateFullPageBadge          = false;
	}
}
