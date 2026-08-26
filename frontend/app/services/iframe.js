import Service from '@ember/service';
import { action } from '@ember/object';
import { IFRAME_CHANNEL_LIST, IFRAME_EVENTS } from 'freshservice/constants/iframe';

export default class IframeService extends Service {
    iframeEvents = {};
    channelNamespace;

    constructor() {
        super(...arguments);
        this.listenForIframeEvents();
    }

    /**
     * @description Utility Func: Raises exception for given message
     * @param {String} errorMsg
     */
    raiseException(errorMsg) {
        throw new Error(errorMsg);
    }

    /**
     * @description Utility Func: Checks the given obj whether the key is present
     * @param obj
     * @param matchStr
     */
    valuePresent(obj, matchStr) {
        return Object.values(obj).indexOf(matchStr) > -1;
    }

    /**
     * @description After init initialize this funciton to set the channel name and event callback details
     * @param  {string} channelNamespace - Name of the channel where events will be sent and received
     * @param  {object} events - { <eventName> : callback } Callbacks will be triggered on event.
     */
    registerIframeEvent(channelNamespace, events) {
        
        // validate args
        
        !this.valuePresent(IFRAME_CHANNEL_LIST, channelNamespace) && this.raiseException(`Invalid :: ${channelNamespace} is not a valid channelNamespace`);

        for ( const event in events ) {
            !this.valuePresent(IFRAME_EVENTS, event) && this.raiseException(`Register Event :: ${event} is not valid`);
        }

        this.channelNamespace = channelNamespace;
        this.iframeEvents = events;
    }

    /**
     * @description Register the iframe to listen for message events.
     */
    listenForIframeEvents() {
        window.addEventListener('message', this.onIframeEvent);
    }

    /**
     * @description Send the events to parent window where the iframe is initialized
     * @param {string} eventAction Type of event refer - IFRAME_EVENTS
     * @param {key:val} payload JS Object that is sent to the parent window
    */
    @action
    triggerEvent(eventAction, payload) {
        if ( !payload ) { payload = {} }
        window.parent.postMessage({ action: eventAction, channel: this.channelNamespace, payload }, window.location.origin);
    }


    /**
     * @description Receive the events from parent window where the iframe is initialized 
     * @param {MessageEvent} e
     */
    @action
    onIframeEvent(e) {
        if ( e.origin !== window.location.origin ) {
            return;
        }

        if ( e.data && e.data.channel === this.channelNamespace ) {
            !this.valuePresent(IFRAME_EVENTS, e.data.action) && this.raiseException(`Event :: ${e.data.action} is not valid`);
            this.iframeEvents[e.data.action] && this.iframeEvents[e.data.action](e.data.payload);
        }
    }

    /**
     * @description Should be called on component 'onDestroy' hook to destroy the iframe events
     */
    @action
    destroyIframeEvents() {
        this.channelNamespace = null;
        this.iframeEvents = {};
        window.removeEventListener('message', this.onIframeEvent);
    }
}
