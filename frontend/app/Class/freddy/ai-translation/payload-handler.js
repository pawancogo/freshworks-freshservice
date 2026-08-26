import ENV from 'freshservice/config/environment';
import { stripNbsp } from 'freshservice/utils/freddy-translate';
import { getEnvValue } from 'freshservice/utils/common';

// // Ref: https://learn.microsoft.com/en-us/azure/ai-services/translator/service-limits
const MAX_LENGTH = (ENV.environment === 'development') ? 50 : 1000;

const TRANSLATION_TIMEOUT_SECONDS = getEnvValue({ prod: 15, test: 2 });

/**
 * @utilName : Freddy Translation Payload Handler
 * @author : [Prabakaran Raja](@prabakaranfresh)
 * @description : This util class is responsible for handling translation payloads,
 * splitting them as required by the FS API, Freddy API and the Azure API combined,
 * and managing responses, and putting them back as needed by the component,
 * and handling timeouts and errors.
 *
 */

export default class FreddyTranslationPayloadHandler {
	payload = [];
	awaitingResponse = [];
	receivedParts = [];
	responseReceivedFor = {};
	callbacks = {};
	mergedTranslations = {};
	hasErrors = {};
	errorType = {};
	timeouts = {};

	currentUserLang = 'en';
	consoleMsgPrefix = '⽀ Translation Payload Handler:';

	constructor({ currentUserLang, log }) {
		this.currentUserLang = currentUserLang;
		this.log = log;
	}

	/**
	 * @public
	 * @param {Array} content
	 * @param {String} id
	 * @param {Function} callback
	 *
	 * This method is responsible for splitting the payload as per the max size limit based on the
	 * Azure Translation API and adding the payload to the queue for translation.
	 */
	addPayload({ content = [], id, callback, toLanguage }) {
		let count = 0;

		console.group();
		this.callbacks[id] = callback;
		while (content.length > 0) {
			const updatedContent = content.splice(0, MAX_LENGTH);
			updatedContent && this.payload.push({
				messagePayload: {
					to: toLanguage ?? this.currentUserLang,
					// Send segments as array so translation API preserves boundaries (avoids "Automation" etc. moving to next block)
					texts: updatedContent.map((segment) => stripNbsp(segment)),
					ref: {
						id: id,
						part: count++
					}
				}
			});
			this.log(this.consoleMsgPrefix, 'content length:', content.length);
		}
		console.groupEnd();

		// Initiating the Timeout Process once the payload is processed.
		this._initTimeout(id);
	}

	/**
	 * @public
	 * This method is responsible for updating the awaiting response object
	 */
	updateOnAwaiting() {
		this.payload.forEach(item => {
			const id = item.messagePayload.ref.id;
			if(!this.awaitingResponse[id]) {
				this.awaitingResponse[id] = [];
			}
			this.awaitingResponse[id].push(item);
		});
		this.payload = []
	}

	/**
	 * @public
	 * @param {Array} data
	 * This method is responsible for processing the response received from the translation API
	 */
	processResponse(data) {
		let msg, id;
		this.log(this.consoleMsgPrefix, 'Processing Response for ', data);
		for(let i=0; i<data.length; i++) {
			msg = data[i];
			id = msg.ref.id;

			const isResponseInvalid = (this.awaitingResponse[id] === (undefined || null));
			const isFailureResponse = this._didTranslateFail(msg, id);

			if(isResponseInvalid || isFailureResponse) {
				break;
			}

			this._updateResponseReceivedFor(msg.ref);
			this._addTranslateResponseToPartPayload(msg, id);
		}
	}

	/**
	 * @public
	 * This method is responsible for responding to the components with the translated text
	 */
	respondToComponents() {
		// Triggering the callback for the component with successful translations
	 for(let id in this.mergedTranslations) {
		(this.mergedTranslations[id]) && this.callbacks[id](this.mergedTranslations[id]);
		// this._clearResponsesFor(id);
	 }

	// Triggerinn the callback for the component with empty translations (Error States)
	 for(let id in this.hasErrors) {
		(this.hasErrors[id]) && this.callbacks[id]([], Object.keys(this.errorType[id]));
		// this._clearResponsesFor(id);
	 }

		const idList = new Set([
			...Object.keys(this.mergedTranslations),
			...Object.keys(this.hasErrors)
		]);
		idList.forEach(id => (this.mergedTranslations[id]!=null || this.hasErrors[id]!=null) && this._clearResponsesFor(id));
	}

	/**
	 * @public
	 * This method is responsible for destroying the callback references to the component
	 * to prevent memoryleak
	 */
	destroyReferences() {
		this.callbacks = null;
	}

	/**
	 * @private
	 * Since the translation is async and there are multiple point of failures possible,
	 * we need to timebound the response from the server.
	 */
	_initTimeout(id) {
		this.timeouts[id] = setTimeout(() => {
			this.log(this.consoleMsgPrefix, 'Translation Timeout');
			this.hasErrors[id] = true;
			this._respondTimeout(id);
		}, TRANSLATION_TIMEOUT_SECONDS * 1000);
	}

	/**
	 * @private
	 * This method is responsible for updating the responseReceivedFor object
	 * This is to identify if the RTS Fallback logic needs to be presued
	 */
	_updateResponseReceivedFor({id, part}) {
		if(this.responseReceivedFor[id] === undefined) {
			this.responseReceivedFor[id] = {}
		}
		this.responseReceivedFor[id][part] = true;
	}

	/**
	 * @private
	 * This method is responsible for mapping the translated payload parts to response parts
	 */
	_addTranslateResponseToPartPayload(msg, id) {
		this.log('msg', msg);
		const part = msg.ref.part;

		if(!this.awaitingResponse[id]) {
			return false;
		}

		if(!this.receivedParts[id]) {
			this.receivedParts[id] = {};
		}

		/**
		 * Merging the response back to the original payload received from the component.
		 * Reversal of the while loop in `this.translate` method
		 */
		this.awaitingResponse[id].forEach(item => {
			if(item.messagePayload.ref.part === part) {
				item.translated_text = msg.translated_text;
				this.receivedParts[id][part] = item
			}
		});
		this.awaitingResponse[id] = this.awaitingResponse[id].filter(item => item.messagePayload.ref.part !== part);

		(this.awaitingResponse[id].length === 0) &&  this._mergeTranslationParts(id);
	}


	/**
	 * @private
	 *
	 * Since the translation response is not in received in any specific order,
	 * we need to merge the translated parts in the correct order.
	 *
	 * combining translated parts of a message,
	 * triggering a callback with the combined translation,
	 * and cleaning up the awaiting objects.
	 */
	_mergeTranslationParts(id) {
		let combinedData = [];
		const partKeys = Object.keys(this.receivedParts[id]).sort((a, b) => Number(a) - Number(b));
		for (const partKey of partKeys) {
			combinedData = [...combinedData, ...this.receivedParts[id][partKey].translated_text];
		}
		this.mergedTranslations[id] = combinedData;
	}

	/**
	 * @private
	 * Verifying if the received message is an error response
	 */
	_didTranslateFail(msg, id) {
		if(msg.code) {
			this.awaitingResponse[id] = null;
			this.receivedParts[id] = null;
			this.hasErrors[id] = true;

			// Setting error types
			(!this.errorType[id]) && (this.errorType[id] = {});
			this.errorType[id][msg.code] = true;

			this.log('Received an error', id);
			return true;
		}
		return false;
	}

	/**
	 * @private
	 * This is to call the callback with empty translations in case of timeout
	 */
	_respondTimeout(id) {
		if(!this.callbacks) {
			return;
		}
		this.callbacks[id] && this.callbacks[id]([], this.errorType[id] ? Object.keys(this.errorType[id]) : []);
		this._clearResponsesFor(id);
	}

	/**
	 * @private
	 * This is to clear the references to the payload and the callbacks once the translation is processed
	 * and limit the memory usage
	 */
	_clearResponsesFor(id) {
		this.awaitingResponse[id] = null;
		this.receivedParts[id] = null;
		this.callbacks[id] = null;
		this.mergedTranslations[id] = null;
		this.hasErrors[id] = null;
		this.errorType[id] = null;
		clearTimeout(this.timeouts[id]);
		this.timeouts[id] = null;
	}

}
