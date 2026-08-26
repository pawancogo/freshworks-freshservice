/**
 * @class RTSConnection
 * 
 * @description Acts as a RTS base utility containing all main methods
 * like connect, subscribe channel, handle messages & disconnect.
 * 
 * This utility follows a singleton pattern, exposed as window.rtsConnection
 * Any portal page that requires RTS functionality can use this utility.
 * 
 * Example usage:
 *  window.rtsConnection.connect('channel_name', 'source_name', function(message) {
 *    // Handle your RTS message here
 *  });
 */

/**
 * RTS Configuration Constants
 * @constant
 * @type {Object}
 */
var RTS_CONFIG = {
  /**
   * Service identifier for RTS
   * @constant
   * @type {String}
   */
  SERVICE_ID: 'freshservice',

  /**
   * Default options for channel subscription
   * @constant
   * @type {Object}
   */
  SUBSCRIPTION_OPTIONS: {
    opt: 0 // no notifications
  },

  /**
   * Script attributes for RTS script injection
   * @constant
   * @type {Object}
   */
  SCRIPT_ATTRIBUTES: {
    id: 'rtsjs',
    type: 'text/javascript',
    async: true
  }
};

var RTSConnection = function() {
  /**
   * Active RTS socket instance
   * @type {Object|null}
   */
  this.rtsInstance = null;

  /**
   * Flag to track if RTS is currently being initialized
   * @type {Boolean}
   */
  this.isInitializing = false;
};

RTSConnection.prototype = {
  /**
   * Get the current user ID from the global USER_INFO
   * @private
   * @returns {number} User ID
   */
  _getUserId: function() {
    return window.USER_INFO ? window.USER_INFO.user_id : null;
  },

  /**
   * Get debug mode status
   * @private
   * @returns {boolean} Whether debug mode is enabled
   */
  _getDebugMode: function() {
    return !!window.RTS_ENABLE_DEBUG_LOGS;
  },

  /**
   * Handles incoming RTS messages
   * Parses the message and invokes the callback if provided
   * 
   * @private
   * @method handleMessage
   * @param {Object} data - Raw message data from RTS
   * @param {Function} callback - Callback to handle the parsed message
   */
  handleMessage: function(data, callback) {
    try {
      var msg = JSON.parse(data.msg);
      if (callback && typeof callback === 'function') {
        callback(msg);
      }
    } catch (e) {
      console.error("Failed to parse RTS message", e);
    }
  },

  /**
   * Subscribes to a specific RTS channel
   * 
   * @public
   * @method subscribeToChannel
   * @param {String} channelName - Name of the channel to subscribe to
   * @param {Function} onMessage - Callback function to handle messages from this channel
   * @returns {Promise} Resolves when subscription is successful
   * @throws {Error} If RTS is not initialized
   */
  subscribeToChannel: function(channelName, onMessage) {
    var self = this;
    
    if (!this.rtsInstance) {
      throw new Error('RTS not initialized. Call connect() first.');
    }

    return new Promise(function(resolve) {
      var options = Object.assign({}, RTS_CONFIG.SUBSCRIPTION_OPTIONS, {
        messageHandler: function(data) {
          self.handleMessage(data, onMessage);
        }
      });

      self.rtsInstance.subscribe(channelName, function() {
        resolve();
      }, options);
    });
  },

  /**
   * Sets up the RTS instance with provided configuration
   * 
   * @private
   * @method setupRTS
   * @param {Object} rtsConfig - Configuration object from the server
   * @param {String} rtsConfig.rts_account_id - RTS account ID
   * @param {String} rtsConfig.url - RTS server URL
   * @param {String} rtsConfig.token - Authentication token
   * @param {String} channelName - Channel to subscribe to after connection
   * @param {Function} onMessage - Message handler for the channel
   * @returns {Promise} Resolves when RTS is setup and connected
   */
  setupRTS: function(rtsConfig, channelName, onMessage) {
    var self = this;
    var userId = this._getUserId();

    if (!userId) {
      return Promise.reject(new Error('User ID not available'));
    }

    return new Promise(function(resolve, reject) {
      window.simpleRTS = self.rtsInstance = new RTS({
        accId: rtsConfig.rts_account_id,
        origin: rtsConfig.url,
        token: rtsConfig.token,
        userId: userId,
        serviceId: RTS_CONFIG.SERVICE_ID,
        debug: self._getDebugMode(),
        onConnect: function() {
          if (channelName) {
            self.subscribeToChannel(channelName, onMessage)
              .then(resolve)
              .catch(reject);
          } else {
            resolve();
          }
        },
        onError: function(err) {
          console.error("RTS connection failed", err);
          reject(err);
        }
      });
    });
  },

  /**
   * Injects the RTS script into the page if not already present
   * 
   * @private
   * @method injectRTSScript
   * @param {String} cdnUrl - URL of the RTS script
   * @returns {Promise} Resolves when script is loaded
   */
  injectRTSScript: function(cdnUrl) {
    return new Promise(function(resolve, reject) {
      if (window.RTS) {
        resolve();
        return;
      }

      var script = document.createElement('script');
      script.src = cdnUrl;
      Object.assign(script, RTS_CONFIG.SCRIPT_ATTRIBUTES);
      script.onload = resolve;
      script.onerror = reject;
      document.getElementsByTagName('head')[0].appendChild(script);
    });
  },

  /**
   * Main method to initialize RTS connection
   * Fetches configuration, injects script if needed, and establishes connection
   * 
   * @public
   * @method connect
   * @param {String} channelName - Channel to subscribe to
   * @param {String} source - Source identifier for the RTS connection (e.g., 'ticket_listview', 'journey_request_bulk')
   * @param {Function} onMessage - Callback to handle messages from the channel
   * @returns {Promise} Resolves when connection and subscription are complete
   * 
   * Example usage:
   *   window.rtsConnection.connect('fs_ticket_listview_global', 'ticket_listview', function(message) {
   *     console.log('Received message:', message);
   *   });
   */
  connect: function(channelName, source, onMessage) {
    var self = this;
    
    if (this.isInitializing) {
      console.warn('RTS connection is already being initialized');
      return Promise.reject(new Error('RTS connection is already being initialized'));
    }

    this.isInitializing = true;

    return new Promise(function(resolve, reject) {
      performServerCall({
        url: API_URLS.rts.getConnectionDetails.replace('[channel_name]', channelName).replace('[source_name]', source),
        type: "GET"
      })
      .then(function(response) {
        if (!response || !response.rts) {
          throw new Error('Invalid RTS configuration received');
        }

        return self.injectRTSScript(response.rts.cdn_url)
          .then(function() {
            return self.setupRTS(response.rts, channelName, onMessage);
          });
      })
      .then(resolve)
      .catch(function(error) {
        console.error('Failed to initialize RTS:', error);
        reject(error);
      })
      .finally(function() {
        self.isInitializing = false;
      });
    });
  },

  /**
   * Disconnects from RTS and cleans up resources
   * 
   * @public
   * @method disconnect
   */
  disconnect: function() {
    if (this.rtsInstance) {
      this.rtsInstance.disconnect();
      this.rtsInstance = null;
    }
    this.isInitializing = false;
  }
};

// Create and export a singleton instance
window.rtsConnection = new RTSConnection(); 