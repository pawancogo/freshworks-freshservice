/* eslint-disable no-console */

import Service, { inject as service } from '@ember/service';

const SW_CACHE_NAME = 'FS-api-cache-1';
export default class ServiceWorkerService extends Service {
    //Each service consuming this service should subscribe to this list with an unique Id mapped to the needed callbacks
    onMessageListenerHash = {};

    @service('request-header') requestHeaderService;
    
    // Native 'fetch' API expects this by default
    fetchOptions = {
        credentials: 'include',
        referrer: window.location.host,
        referrerPolicy: 'strict-origin-when-cross-origin',
    };

    get browserHasSWSupport() {
		const hasSupport = 'serviceWorker' in window.navigator;
		!hasSupport && window.console.log('ServiceWorker not supported. Falling back to actual network fetch.');
		return hasSupport;
	}

    get currentSWRegistration() {
		return window.navigator.serviceWorker?.getRegistration()
			.catch(() => {
				window.console.log('ServiceWorker failed due to some user settings. Falling back to actual network fetch.');
			});
	}

    constructor() {
		super(...arguments);

		const _onMessageFromSW = this._onMessageFromSW.bind(this);
		window.navigator.serviceWorker?.removeEventListener('message', _onMessageFromSW);
		window.navigator.serviceWorker?.addEventListener('message', _onMessageFromSW);
	}

    subscribeToSwOnMsg(uniqueTag, callback) {
        if(!uniqueTag || !callback) {
            window.console.log('No unique ID or callback given to subscribe to SW onMessage listener');
            return;
        }
        window.console.log('Subscribed to SW on message listener with unique tag : ', uniqueTag);
        this.onMessageListenerHash[uniqueTag] = callback;
    }

    unsubscribeToSwOnMsg(uniqueTag) {
        delete this.onMessageListenerHash[uniqueTag];
    }

    _onMessageFromSW(resp) {
        console.log('SW has posted back to our app - sw service in message. Response :', resp);
        let response = resp.data;
        this.onMessageListenerHash[response.triggeredFrom]?.(response.data);
    }

    async postMessageToSW(postType, triggeredFrom, addnMsgOptions = {}) {

        let messageOptions = {
            type: postType,
            options: {
                headers: this.requestHeaderService.headers,
                ...this.fetchOptions
            }, 
            triggeredFrom,
            ...addnMsgOptions 
        };

        if(window.navigator.serviceWorker?.controller) {
            console.log('window.navigator has sw controller');
            await window.navigator.serviceWorker.controller.postMessage(messageOptions);
        } else {
            console.log('window.navigator does not have sw controller, registring newly and posting message');
            let swRegistration = await window.navigator.serviceWorker?.getRegistration();
            let activeSw = swRegistration?.active;
            activeSw?.postMessage(messageOptions);
        } 
    }

    async deleteSWCache(workspaceId) {
        if(!window.caches) return [];
        
        let FSSWCache = await window.caches.open(SW_CACHE_NAME);
		let cachedAPIRequests = await FSSWCache.keys();
        let cachedAPIURLs = cachedAPIRequests.map((req) => req.url) || [];

        let cachedAPIURLsForWs = cachedAPIURLs.filter((url) => {//filtering to get the WS's caches
			return new URL(url).pathname.startsWith(`/api/_/ws/${workspaceId}`);
		});

        cachedAPIURLsForWs.forEach((url) => {
            FSSWCache.delete(url);
        })
    }
}
