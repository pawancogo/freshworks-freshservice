/**
 * Strategy Utils
 *
 * Provides utilities to configure modules based on the active workspace strategy (e.g., msp, itsm)
 * without directly checking strategy mode in business code. This implementation provides a rule-based
 * approach that supports multiple strategy modes with the following API:
 *  - registerStrategy(strategyName, strategyConfig)
 *  - requireStrategy(strategyNames, callback, context)
 *  - getStrategy(strategyName, context)
 *  - getCurrentMode()
 *  - hasStrategy(strategyName)
 *  - getRegisteredStrategies()
 *  - clearStrategy(strategyName)
 *  - clearStrategies()
 *
 * Rules are stored in memory and merged based on the current strategy mode.
 * Context can be passed to rule functions for dynamic configuration.
 * 
 * ## Supported Strategy Modes
 * 
 * - **MSP**: Managed Service Provider mode
 * - **ITSM**: IT Service Management mode  
 * - **Future modes**: Easily extensible for additional modes (e.g., CSP, EDU, etc.)
 *
 * ## Context Usage
 *
 * The context parameter allows passing runtime data to strategy functions for dynamic configuration.
 * When a strategy rule is defined as a function, the context object is passed as the first argument.
 *
 * ### Common Context Properties:
 * - current_workspace_id: ID of the currently selected workspace/client
 * - user_id: ID of the current user
 * - module_name: Name of the module requesting the strategy
 * - form_data: Current form data for context-aware configurations
 * - permissions: User permissions for conditional strategies
 * - page_context: Current page or route information
 *
 * ### Examples:
 *
 * 1. Workspace-dependent URLs:
 * ```javascript
 * strategyUtils.registerStrategy('api_endpoints', {
 *   msp: function(context) {
 *     return {
 *       search_url: '/api/workspaces/' + context.current_workspace_id + '/search',
 *       tickets_url: '/api/workspaces/' + context.current_workspace_id + '/tickets'
 *     };
 *   },
 *   itsm: function(context) {
 *     return {
 *       search_url: '/api/search',
 *       tickets_url: '/api/tickets'
 *     };
 *   }
 * });
 *
 * // Usage with context
 * strategyUtils.requireStrategy('api_endpoints', function(config) {
 *   if (config) {
 *     initializeAPI(config.search_url, config.tickets_url);
 *   }
 * }, { current_workspace_id: 123 });
 * ```
 *
 * 2. Permission-based configuration:
 * ```javascript
 * strategyUtils.registerStrategy('form_fields', {
 *   msp: function(context) {
 *     var fields = ['title', 'description'];
 *     if (context.permissions && context.permissions.includes('manage_workspace')) {
 *       fields.push('workspace_id');
 *     }
 *     return { visible_fields: fields };
 *   },
 *   itsm: { visible_fields: ['title', 'description', 'priority'] }
 * });
 * ```
 *
 * 3. Multiple strategies with shared context:
 * ```javascript
 * var sharedContext = {
 *   current_workspace_id: getCurrentWorkspaceId(),
 *   user_permissions: getCurrentUserPermissions(),
 *   module_name: 'tickets'
 * };
 *
 * strategyUtils.requireStrategy(
 *   ['api_endpoints', 'form_fields', 'ui_config'],
 *   function(apiConfig, formConfig, uiConfig) {
 *     // Each config object receives the same context
 *     initializeModule(apiConfig, formConfig, uiConfig);
 *   },
 *   sharedContext
 * );
 * ```
 *
 * ### Best Practices:
 * - Keep context objects lightweight and focused
 * - Use consistent property names across different modules
 * - Validate context properties in strategy functions before use
 * - Consider caching expensive context calculations
 * - Document expected context properties in strategy registrations
 * - Design strategy configurations to be extensible for future modes
 * 
 * ## Extensibility for Future Strategy Modes
 * 
 * The utility is designed to easily support new strategy modes. To add a new mode:
 * 
 * 1. **Add configuration for the new mode** in existing strategy registrations
 * 2. **Ensure the mode is returned** by `getCurrentMode()` when active
 * 3. **Test thoroughly** with the new mode
 * 
 * ### Example: Adding CSP (Cloud Solution Provider) mode:
 * ```javascript
 * // Existing strategy that gets extended for CSP mode
 * strategyUtils.registerStrategy('api_endpoints', {
 *   msp: function(context) {
 *     return {
 *       search_url: '/api/workspaces/' + context.current_workspace_id + '/search',
 *       tickets_url: '/api/workspaces/' + context.current_workspace_id + '/tickets'
 *     };
 *   },
 *   itsm: function(context) {
 *     return {
 *       search_url: '/api/search',
 *       tickets_url: '/api/tickets'
 *     };
 *   },
 *   csp: function(context) { // New mode added
 *     return {
 *       search_url: '/api/cloud/' + context.tenant_id + '/search',
 *       tickets_url: '/api/cloud/' + context.tenant_id + '/tickets',
 *       billing_url: '/api/cloud/' + context.tenant_id + '/billing'
 *     };
 *   }
 * });
 * 
 * // Works automatically with existing code
 * strategyUtils.requireStrategy('api_endpoints', function(config) {
 *   if (config) {
 *     initializeAPI(config.search_url, config.tickets_url, config.billing_url);
 *   }
 * });
 * ```
 * 
 * ### Example: Adding EDU (Education) mode:
 * ```javascript
 * // Adding education-specific configurations
 * strategyUtils.registerStrategy('pricing_config', {
 *   msp: { plan: 'enterprise', billing_cycle: 'monthly' },
 *   itsm: { plan: 'standard', billing_cycle: 'annual' },
 *   edu: { plan: 'education', billing_cycle: 'semester', discount: 0.5 } // New mode
 * });
 * ```
 */

window.strategyUtils = window.strategyUtils || {};

(function () {
  "use strict";

  // Global storage for registered strategy rules
  var registeredStrategies = {};

  /**
   * Helper function to resolve strategy value (function or object)
   * @private
   * @param {Function|Object} strategyRule - The strategy rule to resolve
   * @param {Object} [context] - Context object passed to strategy functions for dynamic configuration
   * @returns {Object|null} Resolved configuration object or null if not resolvable
   */
  function _resolveStrategyValue(strategyRule, context) {
    if (typeof strategyRule === "function") {
      try {
        var functionResult = strategyRule(context || {});
        return typeof functionResult === "object" && functionResult !== null
          ? functionResult
          : null;
      } catch (error) {
        console.error(
          "strategyUtils: Error executing strategy function:",
          error
        );
        return null;
      }
    } else if (strategyRule !== null && strategyRule !== undefined) {
      return strategyRule;
    }

    return null;
  }

  /**
   * Helper function to validate requireStrategy inputs
   * @private
   * @param {Array<string>|string} strategyNames - Strategy names to validate
   * @param {Function} callback - Callback function to validate
   * @returns {boolean} True if both inputs are valid, false otherwise
   */
  function _validateRequireStrategyInputs(strategyNames, callback) {
    // Validate strategy names
    if (
      !strategyNames ||
      (typeof strategyNames !== "string" && !Array.isArray(strategyNames)) ||
      (Array.isArray(strategyNames) && strategyNames.length === 0) ||
      (typeof strategyNames === "string" && strategyNames.trim() === "")
    ) {
      console.warn(
        "strategyUtils.requireStrategy: strategyNames must be a non-empty string or array"
      );
      return false;
    }

    // Validate callback function
    if (typeof callback !== "function") {
      console.warn(
        "strategyUtils.requireStrategy: callback must be a function"
      );
      return false;
    }

    return true;
  }

  /**
   * Helper function to process a single strategy rule
   * @private
   * @param {string} strategyName - Name of the strategy rule
   * @param {string} currentStrategy - Current strategy mode
   * @param {Object} context - Context object to pass to functions
   * @returns {Object|null} Resolved configuration or null
   */
  function _processStrategyRule(strategyName, currentStrategy, context) {
    var rule = registeredStrategies[strategyName];

    if (!rule) {
      console.warn(
        'strategyUtils: Strategy rule "' + strategyName + '" not found'
      );
      return null;
    }

    var strategyRule = rule[currentStrategy];
    if (strategyRule === undefined) {
      return null;
    }

    return _resolveStrategyValue(strategyRule, context);
  }

  /**
   * Register a strategy rule with configurations for different strategy modes
   * @param {string} strategyName - Unique identifier for the rule
   * @param {Object} strategyConfig - Configuration object with strategy mode properties (msp, itsm, etc.)
   * @param {Object|Function} [strategyConfig.msp] - MSP-specific configuration or function returning config
   * @param {Object|Function} [strategyConfig.itsm] - ITSM-specific configuration or function returning config
   *
   * When using functions, they receive a context object as the first parameter for dynamic configuration.
   * See the main class documentation for detailed context usage patterns and examples.
   *
   * @example
   * // Static configuration
   * strategyUtils.registerStrategy('timeout_config', {
   *   msp: { api_timeout: 5000, max_retries: 3 },
   *   itsm: { api_timeout: 3000, max_retries: 2 }
   * });
   *
   * @example
   * // Dynamic configuration with context
   * strategyUtils.registerStrategy('search_config', {
   *   msp: function(context) {
   *     return {
   *       search_urls: ItilUtil.getMspSearchUrls(context.current_workspace_id),
   *       workspace_filter: true
   *     };
   *   },
   *   itsm: function(context) {
   *     return {
   *       search_urls: defaultItsmUrls,
   *       workspace_filter: false
   *     };
   *   }
   * });
   */
  strategyUtils.registerStrategy = function (strategyName, strategyConfig) {
    if (!strategyName || typeof strategyName !== "string") {
      console.warn(
        "strategyUtils.registerStrategy: strategyName must be a non-empty string"
      );
      return;
    }

    if (!strategyConfig || typeof strategyConfig !== "object") {
      console.warn(
        "strategyUtils.registerStrategy: strategyConfig must be an object"
      );
      return;
    }

    registeredStrategies[strategyName] = strategyConfig;
  };

  /**
   * Apply strategy rules and process them based on current strategy
   * @param {Array<string>|string} strategyNames - Array of rule names or single rule name to process
   * @param {Function} callback - Callback function that receives strategy results as individual arguments
   * @param {Object} [context] - Optional context object passed to rule functions for dynamic configuration
   *                            See the main class documentation for detailed context usage examples
   *
   * The callback receives each strategy result as a separate argument in the same order
   * as the strategy names in the input. Each argument can be:
   * - Configuration object if rule exists and has config for current strategy
   * - null if rule doesn't exist or has no config for current strategy
   *
   * Context Usage:
   * When strategy rules are functions, the context object is passed as the first parameter,
   * allowing for dynamic configuration based on runtime data like workspace ID, user permissions, etc.
   *
   * @example
   * // Multiple strategies with context
   * strategyUtils.requireStrategy(['search_config', 'api_config'], function(searchConfig, apiConfig) {
   *   // searchConfig = strategy-specific search config or null
   *   // apiConfig = strategy-specific api config or null
   *   if (searchConfig) {
   *     jQuery('#component').plugin(searchConfig);
   *   }
   *   if (apiConfig) {
   *     jQuery('#api').init(apiConfig);
   *   }
   * }, { current_workspace_id: 123, user_permissions: ['read', 'write'] });
   *
   * @example
   * // Single strategy without context - automatically uses current strategy mode
   * strategyUtils.requireStrategy('timeout_config', function(config) {
   *   // config = current strategy mode config or null (msp/itsm/etc.)
   *   if (config) {
   *     jQuery.ajaxSetup({ timeout: config.api_timeout });
   *   }
   * });
   */
  strategyUtils.requireStrategy = function (
    strategyNames,
    callback,
    context
  ) {
    // Validate input types
    if (!_validateRequireStrategyInputs(strategyNames, callback)) {
      return;
    }

    // Normalize to array - convert string to single-element array
    var normalizedStrategyNames = Array.isArray(strategyNames)
      ? strategyNames
      : [strategyNames];

    var currentStrategy = strategyUtils.getCurrentMode();
    var strategyResults = [];

    // Process each rule in order, maintaining array index alignment with strategyNames
    normalizedStrategyNames.forEach(function (strategyName) {
      var result = _processStrategyRule(strategyName, currentStrategy, context);
      strategyResults.push(result);
    });

    // Execute callback with strategy results as individual arguments
    callback.apply(this, strategyResults);
  };

  /**
   * Get strategy configuration for a single strategy rule
   * @param {string} strategyName - Name of the strategy rule to retrieve
   * @param {Object} [context] - Optional context object passed to rule functions for dynamic configuration
   *                            See the main class documentation for detailed context usage examples
   * @returns {Object|null} Resolved configuration object or null if rule doesn't exist or has no config for current strategy
   *
   * This method follows the same logic as requireStrategy but returns the result directly
   * instead of using a callback. Useful when you need to retrieve a single strategy configuration
   * synchronously.
   *
   * @example
   * // Get strategy configuration with context
   * var searchConfig = strategyUtils.getStrategy('search_config', {
   *   current_workspace_id: 123,
   *   user_permissions: ['read', 'write']
   * });
   * 
   * if (searchConfig) {
   *   // searchConfig will contain the configuration for current strategy (msp/itsm)
   *   jQuery('#component').plugin(searchConfig);
   * }
   *
   * @example
   * // Get strategy configuration without context
   * var timeoutConfig = strategyUtils.getStrategy('timeout_config');
   * if (timeoutConfig) {
   *   // timeoutConfig contains settings specific to current strategy mode
   *   initializeAPI(timeoutConfig);
   * }
   */
  strategyUtils.getStrategy = function (strategyName, context) {
    // Validate strategy name
    if (
      !strategyName ||
      typeof strategyName !== "string" ||
      strategyName.trim() === ""
    ) {
      console.warn(
        "strategyUtils.getStrategy: strategyName must be a non-empty string"
      );
      return null;
    }

    var currentStrategy = strategyUtils.getCurrentMode();
    return _processStrategyRule(strategyName, currentStrategy, context);
  };

  /**
   * Get the current strategy mode
   * @returns {string} Current strategy mode ('msp', 'itsm', or other supported modes)
   */
  strategyUtils.getCurrentMode = function () {
    return (
      (window.account_attributes && window.account_attributes.mode) || "itsm"
    );
  };

  /**
   * Check if a strategy is registered
   * @param {string} strategyName - Name of the strategy to check
   * @returns {boolean} True if strategy exists
   */
  strategyUtils.hasStrategy = function (strategyName) {
    return registeredStrategies.hasOwnProperty(strategyName);
  };

  /**
   * Get all registered strategy names
   * @returns {Array<string>} Array of registered strategy names
   */
  strategyUtils.getRegisteredStrategies = function () {
    return Object.keys(registeredStrategies);
  };

  /**
   * Clear a specific registered strategy
   * @param {string} strategyName - Name of the strategy to clear
   * @returns {boolean} True if strategy was found and removed, false otherwise
   */
  strategyUtils.clearStrategy = function (strategyName) {
    if (!strategyName || typeof strategyName !== "string") {
      console.warn(
        "strategyUtils.clearStrategy: strategyName must be a non-empty string"
      );
      return false;
    }

    if (registeredStrategies.hasOwnProperty(strategyName)) {
      delete registeredStrategies[strategyName];
      return true;
    }

    return false;
  };

  /**
   * Clear all registered strategies (mainly for testing)
   */
  strategyUtils.clearStrategies = function () {
    registeredStrategies = {};
  };
})();