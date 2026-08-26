(function ($) {
    /**
     * @param  {
     *  iframeId: : {String} IframeId 
     *  url : {String} Iframe Url
     *  appendToCont : {JquerySelector} Iframe is appended to this element
     *  eventActions: {Object} { <eventName> : callback } Callbacks will be triggered on event.
     *  triggerBtn: {JquerySelector} Button that is used to trigger the iframe
     *  eventChannel: {String} Iframe events are filtered based on this event name.
     *  eagerLoad: {Boolean} Default: false, If true Iframe will be loaded on init
     * } opts
     */
    window.IframeManager = function(opts) {
        this.iframeId = opts.iframeId;
        this.iframeUrl = opts.url;
        this.appendToCont = opts.appendToCont;
        this.eventActions = opts.eventActions;
        this.triggerBtn = opts.triggerBtn;
        this.eventChannel = opts.eventChannel;
        this.iframeClass = opts.iframeClass;

        this.iframe = $('<iframe>');
        this.iframeLoaded = false;
        
        // Remove existing event listener if available
        if ( !window.IframeManager.eventListener ) {
            window.IframeManager.eventListener = {};
        } else if ( window.IframeManager.eventListener[this.eventChannel] ) {
            this.destroyIframe();
        }
        
        if ( opts.eagerLoad ) {
            this.loadIframe();
        }
    };

    IframeManager.prototype = {
        
        /**
         * @description Create Iframe object and append to this.appendToCont
         */
        loadIframe: function() {
            this.registerIframeEvents();
            $('#' + this.iframeId).remove();
            this.iframe.attr({
                src: this.iframeUrl,
                id: this.iframeId,
                loading: 'eager',
                class: this.iframeClass
            });
            this.appendToCont.append(this.iframe);
        },

        /**
         * @description called when iframe is to be displayed/hidden
         * @param {Boolean} show
         */
        toggleIframe: function(show) {
            this.iframe.toggleClass('active', this.iframeLoaded && show);
        },
        
        /**
         * @description Send iframe event from current window to iframe page
         * @param {String} action Iframe Events - open | close | updated 
         * @param {Object} payload JSobject contains raw data 
         */
        triggerIframeEvent: function(action, payload) {
            if ( !payload ) { payload = {}; }
            this.iframe[0].contentWindow.postMessage(
                { action: action, channel: this.eventChannel, payload }, 
                window.location.origin
            );
        },
        
        /**
         * @description Listen for iframe events sent from parent window  
         */
        registerIframeEvents: function() {
            window.IframeManager.eventListener[this.eventChannel] = this.onIframeEvent.bind(this);
            window.addEventListener('message', window.IframeManager.eventListener[this.eventChannel]);
            this.iframe.on('load', this.onIframeLoad.bind(this));
        },
        
        /**
         * @description called after iframe is loaded 
         */
        onIframeLoad: function() {
            this.iframe.contents().find('body').toggleClass('loaded-in-iframe', true);
            this.triggerBtn && this.triggerBtn.toggleClass('action_disabled', false);
            this.iframeLoaded = true;
        },

        
        /**
         * @description Receives event from iframe page 
         * @param {MessageEvent} e
         */
        onIframeEvent: function(e) {
            if ( e.origin !== window.location.origin) {
                return
            }

            var eventData = e.data;
            if ( eventData && eventData.channel === this.eventChannel ) {
                this.eventActions[eventData.action] && this.eventActions[eventData.action](eventData.payload);
            }
        },
        
        /**
         * @description destroy iframe and remove event listeners
         */
        destroyIframe: function() {
            this.iframeLoaded = false;
            this.triggerBtn && this.triggerBtn.toggleClass('action_disabled', true);
            window.removeEventListener('message', window.IframeManager.eventListener[this.eventChannel]);
            this.iframe.off('showPanel');
            this.iframe.off('load');
            this.iframe.remove();
        }
    }
})(window.jQuery);