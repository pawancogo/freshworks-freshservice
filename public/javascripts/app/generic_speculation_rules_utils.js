/**
 * ============================================================================
 *  GenericSpeculationRulesUtils
 *  --------------------------------------------------------------------------
 *  Purpose:
 *    Utility for safely leveraging the Chromium Speculation Rules API
 *    (prerender / prefetch) with advanced controls, environment awareness, and
 *    granular configuration options.
 *
 *  Key features:
 *      • Graceful degradation (no-op if browser lacks API support)
 *      • Environment-aware controls (data saver, battery level, network speed)
 *      • Granular enable/disable controls per action type
 *      • Performance mode presets (conservative/aggressive)
 *      • Dynamic URL provider with function support
 *      • Built-in debugging and monitoring tools
 *      • Concurrent rule limits and validation
 *
 *  Prerender example (full page rendering for instant navigation):
 *      window.GenericSpeculationRulesUtils.createRules({
 *          featureName: 'dew_preview',
 *          rules: {
 *              prerender: [{
 *                  urls: function() {
 *                      return [window.GenericSpeculationRulesUtils.buildUrl('/account/portal-preference', { preview: 'dew' })];
 *                  },
 *                  eagerness: 'immediate'
 *              }]
 *          },
 *          condition: function() { return jQuery('#classic_ui').is(':checked'); }
 *      });
 *
 *  Prefetch example (resource loading only - lightweight):
 *      window.GenericSpeculationRulesUtils.createRules({
 *          featureName: 'classic_preview',
 *          rules: {
 *              prefetch: [{
 *                  urls: ['/account/portal-preference?preview=classic'],
 *                  eagerness: 'moderate'
 *              }]
 *          },
 *          condition: function() { return jQuery('#freshworks_dew').is(':checked'); }
 *      });
 *
 *  Control system:
 *      window.GenericSpeculationRulesUtils.controls.set('prerenderEnabled', false); // disable prerender
 *      window.GenericSpeculationRulesUtils.controls.performanceMode();              // conservative settings
 *      window.GenericSpeculationRulesUtils.controls.aggressiveMode();               // maximum performance
 *
 *  Debugging:
 *      window.SpeculationDebug.status();     // Show current settings
 *      window.SpeculationDebug.disable();    // Emergency disable all
 *      window.SpeculationDebug.reset();      // Reset to defaults
 *
 *  Browser Support:
 *      Speculation Rules API is available in Chromium-based browsers.
 *      Non-supporting browsers will gracefully skip rule creation.
 *
 */

window.GenericSpeculationRulesUtils = window.GenericSpeculationRulesUtils || {

	// Valid speculation rule actions
	validActions: ['prerender', 'prefetch'],

	// Valid eagerness levels
	validEagerness: ['immediate', 'eager', 'moderate', 'conservative'],

	// Valid source types
	validSources: ['list', 'document'],

	// Active configurations (with fallback for older browsers)
	activeConfigs: (typeof Map !== 'undefined') ? new Map() : {
		_storage: {},
		set: function(key, value) { this._storage[key] = value; },
		get: function(key) { return this._storage[key]; },
		has: function(key) { return key in this._storage; },
		delete: function(key) { delete this._storage[key]; },
		forEach: function(callback) {
			for (var key in this._storage) {
				if (this._storage.hasOwnProperty(key)) {
					callback(this._storage[key], key);
				}
			}
		}
	},

	defaults: {
		enabled: true,
		storagePrefix: 'speculation_rules_',
		scriptIdPrefix: 'speculation-rules-',
		eagerness: 'moderate',
		source: 'list',
		// New control defaults
		controls: {
			globalEnabled: true,
			prerenderEnabled: true,
			prefetchEnabled: true,
			respectDataSaver: true,
			respectBatteryLevel: true,
			maxConcurrentRules: 10,
			networkThrottling: true,
		},
	},

	/**
	 * Enhanced control system
	 */
	controls: {
		/**
		 * Get control value with fallback
		 * @param {string} controlName - Name of the control
		 * @param {*} defaultValue - Default value if not set
		 * @returns {*} - Control value
		 */
		get: function (controlName, defaultValue) {
			try {
				if (!window.GenericSpeculationRulesUtils.isLocalStorageAvailable()) {
					return defaultValue !== undefined
						? defaultValue
						: window.GenericSpeculationRulesUtils.defaults.controls[controlName];
				}

				var storageKey =
					window.GenericSpeculationRulesUtils.defaults.storagePrefix +
					'control_' +
					controlName;
				var value = localStorage.getItem(storageKey);
				if (value === null) {
					return defaultValue !== undefined
						? defaultValue
						: window.GenericSpeculationRulesUtils.defaults.controls[controlName];
				}

				// Parse boolean values
				if (value === 'true') return true;
				if (value === 'false') return false;

				// Parse numbers
				if (!isNaN(value) && !isNaN(parseFloat(value))) {
					return parseFloat(value);
				}

				return value;
			} catch (e) {
				return defaultValue !== undefined
					? defaultValue
					: window.GenericSpeculationRulesUtils.defaults.controls[controlName];
			}
		},

		/**
		 * Set control value
		 * @param {string} controlName - Name of the control
		 * @param {*} value - Value to set
		 */
		set: function (controlName, value) {
			try {
				if (window.GenericSpeculationRulesUtils.isLocalStorageAvailable()) {
					var storageKey =
						window.GenericSpeculationRulesUtils.defaults.storagePrefix +
						'control_' +
						controlName;
					localStorage.setItem(storageKey, value.toString());
				}

				// Trigger update of all active rules
				if (window.GenericSpeculationRulesUtils.activeConfigs && window.GenericSpeculationRulesUtils.activeConfigs.forEach) {
					window.GenericSpeculationRulesUtils.activeConfigs.forEach(function(config, featureName) {
						if (config && typeof config._update === 'function') {
							try {
								config._update();
							} catch (updateError) {
								console.warn('Failed to update rule:', featureName, updateError);
							}
						}
					});
				}

			} catch (e) {
				console.warn('Failed to set control:', controlName, e);
			}
		},

		/**
		 * Reset all controls to defaults
		 */
		reset: function () {
			try {
				if (window.GenericSpeculationRulesUtils.isLocalStorageAvailable()) {
					var prefix = window.GenericSpeculationRulesUtils.defaults.storagePrefix + 'control_';
					var keysToRemove = [];
					
					// Collect keys to remove (avoid modification during iteration)
					for (var i = 0; i < localStorage.length; i++) {
						var key = localStorage.key(i);
						if (key && key.indexOf(prefix) === 0) {
							keysToRemove.push(key);
						}
					}
					
					// Remove collected keys
					for (var j = 0; j < keysToRemove.length; j++) {
						localStorage.removeItem(keysToRemove[j]);
					}
				}

				// Trigger update of all active rules
				if (window.GenericSpeculationRulesUtils.activeConfigs && window.GenericSpeculationRulesUtils.activeConfigs.forEach) {
					window.GenericSpeculationRulesUtils.activeConfigs.forEach(function(config, featureName) {
						if (config && typeof config._update === 'function') {
							try {
								config._update();
							} catch (updateError) {
								console.warn('Failed to update rule:', featureName, updateError);
							}
						}
					});
				}

			} catch (e) {
				console.warn('Failed to reset controls:', e);
			}
		},

		/**
		 * Get all current control values
		 * @returns {Object} - All control values
		 */
		getAll: function () {
			var controls = {};
			try {
				var defaultControls = window.GenericSpeculationRulesUtils.defaults.controls;
				if (defaultControls && typeof defaultControls === 'object') {
					for (var controlName in defaultControls) {
						if (defaultControls.hasOwnProperty(controlName)) {
							controls[controlName] = this.get(controlName);
						}
					}
				}
			} catch (e) {
				console.warn('Failed to get all controls:', e);
			}
			return controls;
		},

		/**
		 * Emergency disable - turns off all speculation
		 */
		emergencyDisable: function () {
			this.set('globalEnabled', false);
			this.set('prerenderEnabled', false);
			this.set('prefetchEnabled', false);
			console.warn('EMERGENCY: All speculation rules disabled');
		},

		/**
		 * Performance mode - conservative settings for low-end devices
		 */
		performanceMode: function () {
			this.set('prerenderEnabled', false);
			this.set('prefetchEnabled', true);
			this.set('maxConcurrentRules', 3);
			this.set('respectDataSaver', true);
			this.set('respectBatteryLevel', true);
		},

		/**
		 * Aggressive mode - maximum speculation for high-end devices
		 */
		aggressiveMode: function () {
			this.set('prerenderEnabled', true);
			this.set('prefetchEnabled', true);
			this.set('maxConcurrentRules', 20);
			this.set('respectDataSaver', false);
			this.set('respectBatteryLevel', false);
		},
	},

	/**
	 * Enhanced environment checks with robust error handling
	 */
	environmentChecks: {
		/**
		 * Check if data saver is enabled
		 * @returns {boolean}
		 */
		isDataSaverEnabled: function () {
			try {
				return navigator.connection && navigator.connection.saveData === true;
			} catch (e) {
				return false;
			}
		},

		/**
		 * Check battery level (if available) - returns promise
		 * @returns {Promise<number|null>} - Battery level 0-1, or null if unavailable
		 */
		getBatteryLevel: function () {
			try {
				if (navigator.getBattery && typeof navigator.getBattery === 'function') {
					return navigator.getBattery().then(function(battery) {
						return battery && typeof battery.level === 'number' ? battery.level : null;
					}).catch(function() {
						return null;
					});
				}
				return Promise.resolve(null);
			} catch (e) {
				return Promise.resolve(null);
			}
		},

		/**
		 * Check effective connection type
		 * @returns {string|null} - Connection type or null
		 */
		getConnectionType: function () {
			try {
				return navigator.connection && navigator.connection.effectiveType ? 
					navigator.connection.effectiveType : null;
			} catch (e) {
				return null;
			}
		},

		/**
		 * Check if device appears to be mobile
		 * @returns {boolean}
		 */
		isMobileDevice: function () {
			try {
				var userAgent = navigator.userAgent || '';
				var isMobileUA = /Android|webOS|iPhone|iPad|iPod|BlackBerry|IEMobile|Opera Mini/i.test(userAgent);
				
				var isSmallScreen = false;
				try {
					isSmallScreen = window.matchMedia && window.matchMedia('(max-width: 768px)').matches;
				} catch (e) {
					// Fallback to screen width if matchMedia fails
					isSmallScreen = window.screen && window.screen.width <= 768;
				}
				
				return isMobileUA || isSmallScreen;
			} catch (e) {
				return false;
			}
		},

		/**
		 * Check if user prefers reduced motion
		 * @returns {boolean}
		 */
		prefersReducedMotion: function () {
			try {
				return window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
			} catch (e) {
				return false;
			}
		},

		/**
		 * Check if user prefers reduced data
		 * @returns {boolean}
		 */
		prefersReducedData: function () {
			try {
				return window.matchMedia && window.matchMedia('(prefers-reduced-data: reduce)').matches;
			} catch (e) {
				return false;
			}
		},
	},

	/**
	 * Check if Speculation Rules API is supported
	 * @returns {boolean}
	 */
	isSupported: function () {
		try {
			return (
				typeof HTMLScriptElement !== 'undefined' &&
				typeof HTMLScriptElement.supports === 'function' &&
				HTMLScriptElement.supports('speculationrules')
			);
		} catch (e) {
			return false;
		}
	},

	/**
	 * Check if localStorage is available
	 * @returns {boolean}
	 */
	isLocalStorageAvailable: function () {
		try {
			var test = '__speculation_rules_test__';
			localStorage.setItem(test, 'test');
			localStorage.removeItem(test);
			return true;
		} catch (e) {
			return false;
		}
	},

	/**
	 * Enhanced isEnabled check with granular controls
	 * @param {string} action - Specific action to check (prerender, prefetch)
	 * @returns {boolean}
	 */
	isActionEnabled: function (action) {
		// Global enable check
		if (!this.controls.get('globalEnabled')) {
			return false;
		}

		// Legacy global enable check
		// if (!this.isEnabled()) {
		// 	return false;
		// }

		// Action-specific check
		var actionControl = action + 'Enabled';
		if (!this.controls.get(actionControl)) {
			return false;
		}

		// Environment-based checks
		if (
			this.controls.get('respectDataSaver') &&
			this.environmentChecks.isDataSaverEnabled()
		) {
			return false;
		}

		// Note: Battery API is async, so we can't check it synchronously here
		// For now, we'll skip battery-based restrictions in the sync path
		// Future enhancement could cache battery status

		if (this.environmentChecks.prefersReducedData()) {
			return false;
		}

		// Network-based throttling
		if (this.controls.get('networkThrottling')) {
			var connectionType = this.environmentChecks.getConnectionType();
			if (connectionType === 'slow-2g' || connectionType === '2g') {
				return false;
			}
		}

		return true;
	},

	/**
	 * Validate rule configuration
	 * @param {Object} rule - Rule configuration to validate
	 * @returns {boolean}
	 */
	validateRule: function (rule) {
		if (!rule || typeof rule !== 'object') return false;

		// Validate source
		if (rule.source && !this.validSources.includes(rule.source)) {
			console.warn('Invalid source:', rule.source);
			return false;
		}

		// Validate eagerness
		if (rule.eagerness && !this.validEagerness.includes(rule.eagerness)) {
			console.warn('Invalid eagerness:', rule.eagerness);
			return false;
		}

		// Validate required fields based on source
		if (rule.source === 'list' && !rule.urls) {
			console.warn('List source requires urls array');
			return false;
		}

		if (rule.source === 'document' && !rule.where) {
			console.warn('Document source requires where clause');
			return false;
		}

		return true;
	},

	/**
	 * Process and normalize rule configuration
	 * @param {Object} rule - Raw rule configuration
	 * @returns {Object} - Normalized rule
	 */
	normalizeRule: function (rule) {
		try {
			// Handle object spread for older browsers
			var normalized = {};
			for (var key in rule) {
				if (rule.hasOwnProperty(key)) {
					normalized[key] = rule[key];
				}
			}

			// Set defaults
			normalized.source = normalized.source || this.defaults.source;
			normalized.eagerness = normalized.eagerness || this.defaults.eagerness;

			// Process URLs if function
			if (normalized.urls && typeof normalized.urls === 'function') {
				try {
					normalized.urls = normalized.urls();
				} catch (urlError) {
					console.warn('Error calling URL function:', urlError);
					normalized.urls = [];
				}
			}

			// Ensure URLs is array
			if (normalized.urls && !Array.isArray(normalized.urls)) {
				normalized.urls = [normalized.urls];
			}

			// Filter out empty URLs
			if (normalized.urls && Array.isArray(normalized.urls)) {
				normalized.urls = normalized.urls.filter(function(url) {
					return url && typeof url === 'string' && url.length > 0;
				});
			}

			return normalized;
		} catch (e) {
			console.warn('Error normalizing rule:', e);
			return {
				source: this.defaults.source,
				eagerness: this.defaults.eagerness,
				urls: []
			};
		}
	},

	/**
	 * Enhanced createRules with granular control checks
	 */
	createRules: function (config) {
		if (!config || !config.featureName) {
			console.warn('Configuration requires featureName');
			return false;
		}

		if (!this.isSupported()) {
			return false;
		}

		var scriptId = this.defaults.scriptIdPrefix + config.featureName;
		this.activeConfigs.set(config.featureName, config);

		var self = this;
		var updateRules = function () {
			// Remove existing script
			try {
				var existingScript = document.getElementById(scriptId);
				if (existingScript) {
					if (existingScript.remove) {
						existingScript.remove();
					} else if (existingScript.parentNode) {
						existingScript.parentNode.removeChild(existingScript);
					}
				}
			} catch (removeError) {
				console.warn('Failed to remove existing script:', removeError);
			}

			// Check condition
			var shouldApply =
				!config.condition ||
				(function () {
					try {
						return !!config.condition();
					} catch (e) {
						console.warn('Condition evaluation failed:', e);
						return false;
					}
				})();

			if (!shouldApply) {
				return;
			}

			// Check concurrent rules limit
			var activeRulesCount = document.querySelectorAll(
				'script[type="speculationrules"]'
			).length;
			var maxConcurrent = self.controls.get('maxConcurrentRules');
			if (activeRulesCount >= maxConcurrent) {
				console.warn(
					'Max concurrent speculation rules reached:',
					maxConcurrent
				);
				return;
			}

			// Build speculation rules object with action-level checks
			var speculationRules = {};
			var hasValidRules = false;

			Object.keys(config.rules || {}).forEach(function (action) {
				if (!self.validActions.includes(action)) {
					console.warn('Invalid action:', action);
					return;
				}

				// Check if this specific action is enabled
				if (!self.isActionEnabled(action)) {
					return;
				}

				var actionRules = config.rules[action];
				if (!Array.isArray(actionRules)) {
					actionRules = [actionRules];
				}

				var validRules = actionRules
					.map(function (rule) {
						// Handle object spread for older browsers
						var processedRule = {};
						if (config.globalOptions) {
							for (var globalKey in config.globalOptions) {
								if (config.globalOptions.hasOwnProperty(globalKey)) {
									processedRule[globalKey] = config.globalOptions[globalKey];
								}
							}
						}
						for (var ruleKey in rule) {
							if (rule.hasOwnProperty(ruleKey)) {
								processedRule[ruleKey] = rule[ruleKey];
							}
						}
						return self.normalizeRule(processedRule);
					})
					.filter(function (rule) {
						return (
							self.validateRule(rule) && 
							((rule.urls && rule.urls.length > 0) || rule.where)
						);
					});

				if (validRules.length > 0) {
					speculationRules[action] = validRules;
					hasValidRules = true;
				}
			});

			// Create and insert script if we have valid rules
			if (hasValidRules) {
				try {
					var script = document.createElement('script');
					script.id = scriptId;
					script.type = 'speculationrules';
					
					// Safe JSON stringification
					try {
						script.textContent = JSON.stringify(speculationRules, null, 2);
					} catch (jsonError) {
						console.warn('JSON stringify failed, using basic format:', jsonError);
						script.textContent = JSON.stringify(speculationRules);
					}
					
					// Safe DOM insertion
					if (document.head) {
						document.head.appendChild(script);
					} else if (document.getElementsByTagName('head')[0]) {
						document.getElementsByTagName('head')[0].appendChild(script);
					} else {
						console.warn('No head element found, cannot insert speculation rules');
						return;
					}

				} catch (scriptError) {
					console.warn('Failed to create speculation rules script:', scriptError);
				}
			}
		};

		// Initial creation
		updateRules();

		// Store update function for later use
		config._update = updateRules;

		return updateRules;
	},

	/**
	 * Remove speculation rules for a feature
	 * @param {string} featureName - Name of the feature to remove
	 */
	removeRules: function(featureName) {
		try {
			var scriptId = this.defaults.scriptIdPrefix + featureName;
			var existingScript = document.getElementById(scriptId);
			if (existingScript) { 
				if (existingScript.remove) {
					existingScript.remove();
				} else if (existingScript.parentNode) {
					existingScript.parentNode.removeChild(existingScript);
				}
			}
			
			if (this.activeConfigs) {
				if (this.activeConfigs.delete) {
					this.activeConfigs.delete(featureName);
				} else if (this.activeConfigs._storage) {
					delete this.activeConfigs._storage[featureName];
				}
			}
		} catch (e) {
			console.warn('Failed to remove speculation rules:', featureName, e);
		}
	},

	/**
	 * Utility to build URL with query params
	 * @param {string} baseUrl - Base URL
	 * @param {Object} params - Query parameters
	 * @returns {string} - Built URL
	 */
	buildUrl: function(baseUrl, params) {
		try {
			params = params || {};
			
			// Check if URL constructor is available
			if (typeof URL !== 'undefined') {
				var url = new URL(baseUrl, window.location.origin);
				for (var key in params) {
					if (params.hasOwnProperty(key)) {
						url.searchParams.set(key, params[key]);
					}
				}
				return url.toString();
			} else {
				// Fallback for older browsers
				var separator = baseUrl.indexOf('?') !== -1 ? '&' : '?';
				var queryParams = [];
				for (var key in params) {
					if (params.hasOwnProperty(key)) {
						queryParams.push(encodeURIComponent(key) + '=' + encodeURIComponent(params[key]));
					}
				}
				return baseUrl + (queryParams.length > 0 ? separator + queryParams.join('&') : '');
			}
		} catch (e) {
			console.warn('Error building URL:', e);
			return baseUrl || '';
		}
	},

	/**
	 * Check if speculation is enabled (legacy compatibility)
	 * @param {boolean} defaultValue - Default enabled state
	 * @returns {boolean}
	 */
	isEnabled: function(defaultValue = true) {
		return this.controls.get('globalEnabled', defaultValue);
	},

	/**
	 * Enable/disable speculation globally (legacy compatibility)
	 * @param {boolean} enabled - Enable/disable state
	 */
	setEnabled: function(enabled) {
		this.controls.set('globalEnabled', enabled);
	}
};

// Add to browser console for debugging (compatible with older browsers)
if (typeof window !== 'undefined') {
	window.SpeculationDebug = {
		status: function() { 
			return window.GenericSpeculationRulesUtils.controls.getAll(); 
		},
		disable: function() { 
			return window.GenericSpeculationRulesUtils.controls.emergencyDisable(); 
		},
		performance: function() { 
			return window.GenericSpeculationRulesUtils.controls.performanceMode(); 
		},
		aggressive: function() { 
			return window.GenericSpeculationRulesUtils.controls.aggressiveMode(); 
		},
		reset: function() { 
			return window.GenericSpeculationRulesUtils.controls.reset(); 
		},

		// Quick toggles
		togglePrerender: function() {
			var current = window.GenericSpeculationRulesUtils.controls.get('prerenderEnabled');
			window.GenericSpeculationRulesUtils.controls.set('prerenderEnabled', !current);
		},

		togglePrefetch: function() {
			var current = window.GenericSpeculationRulesUtils.controls.get('prefetchEnabled');
			window.GenericSpeculationRulesUtils.controls.set('prefetchEnabled', !current);
		},
	};
}
