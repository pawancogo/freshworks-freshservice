/**
 * Its a common utils for workspace strategies (itsm, msp) which is been used in both legacy and ember pages.
 */
window.WorkspaceStrategiesUtils = window.WorkspaceStrategiesUtils || {};

(function () {
    "use strict";
    
    WorkspaceStrategiesUtils = {
        GLOBAL_WORKSPACE_ID: 1,

        /**
         * @param {Object} options It contains strategy, module, clientId based on that clientId will be obtained.
         * @returns {Number} clientId
         * @description Gets the clientId which is used for specific admin module based on the passed strategy.
         */
        getClientIdFromStrategy: function (options) {
            var strategy = options.strategy;
            var visibility = WORKSPACE_STRATEGIES[strategy].module_visibility;
            return (visibility[options.module] === MODULE_VISIBILITY.GLOBAL) ? this.GLOBAL_WORKSPACE_ID : options.clientId;
        },

        getVisibility: function(options) {
            var strategy = options.strategy;
            var visibility = WORKSPACE_STRATEGIES[strategy].module_visibility;
            return visibility[options.module];
        },

        /**
         * Gets the visibility scope for a given element based on the provided options.
         *
         * @param {Object} options - The options object containing strategy and module.
         * @param {string} options.strategy - The workspace strategy to use.
         * @param {string} options.module - The module for which to get the visibility scope.
         * @returns {string|number} MODULE_VISIBILITY.
         */
        getElementScope: function(options) {
          var strategy = options.strategy;
          if(!strategy || !WORKSPACE_STRATEGIES[strategy]) {
            throw new Error('Invalid strategy: ' + strategy);
          }
          var visibility = WORKSPACE_STRATEGIES[strategy].element_scope;
          return visibility[options.module];
        },

        getsearchVisiblityStrategy: function(options) {
            var strategy = options.strategy;
            var matchEntity = options.basePath && options.basePath.match(/\/api\/_\/([^/]+)\/autocomplete$|\/?search\/autocomplete\/([^/?]+)(?:\?.*)?$/);
            var entity = matchEntity ? matchEntity[1] || matchEntity[2]: options.entity || '';
            var searchVisiblityStrategy = 
                WORKSPACE_STRATEGIES[strategy] &&
                WORKSPACE_STRATEGIES[strategy].search &&
                WORKSPACE_STRATEGIES[strategy].search[entity];

            return searchVisiblityStrategy ||  SEARCH_QUERY.WORKSPACE_PATH
        },

        /**
         * Determines if a dom Element should be shown for a given workspace based on visibility.
         * @param {Object} options - { strategy, module }
         * @returns {Boolean}
        */
        elementVisibility: function(options) {
          var visibility = this.getElementScope(options);
          switch (visibility) {
            case MODULE_VISIBILITY.GLOBAL:
              return options.workspaceId === this.GLOBAL_WORKSPACE_ID;
            case MODULE_VISIBILITY.LOCAL:
              return options.workspaceId && options.workspaceId !== this.GLOBAL_WORKSPACE_ID;
            case MODULE_VISIBILITY.GLOBAL_AND_LOCAL:
              return true;
            default:
              // Unknown visibility, do not show
              return false;
          }
        },
        
        /**
        * Gets the module URL for a given strategy and module.
        * @param {Object} options - Contains strategy, module.
        * @returns {String} module URL
        */
        getModuleURL: function(options) {
          if (!options || !options.strategy || !options.module) {
            throw new Error('Invalid options passed to getModuleURL');
          }
          var urlPatterns = MODULE_URL_PATTERNS[options.strategy];
          if (!urlPatterns) {
            throw new Error('URL patterns not found for the strategy: ' + options.strategy);
          }
          var modulePath = urlPatterns[options.module];
          if (typeof modulePath === 'function') {
            return modulePath(options);
          } else if (typeof modulePath === 'string') {
            return modulePath;
          }
          throw new Error('Module URL not found for ' + options.module + ' in strategy ' + options.strategy);
        },

          /**
         * Returns workspace IDs based on field visibility configuration.
         * @param {Object} options - Configuration options.
         * @param {string} options.strategy - Strategy type ('itsm' or 'msp').
         * @param {string} options.fieldType - Field type.
         * @param {Array} [options.workspaceIds=[]] - Workspace ID array.
         * @param {Object} [options.fieldConfig] - Field config with lookupConfig.
         * @returns {Array} Array of workspace IDs.
         */
        getWorkspacesOfField: function(options) {
          var strategy = options.strategy;
          var workspaceIds = options.workspaceIds || [];
          var fieldType = options.fieldType;
          var isCustomField = false;
          var customFieldConfig = options.fieldConfig;
          
          if (options.fieldConfig && options.fieldConfig.fieldType) {
            fieldType = options.fieldConfig.fieldType;
            isCustomField = fieldType === 'custom_lookup';
            customFieldConfig = options.fieldConfig && options.fieldConfig.lookupConfig;
          }

          var visibility = null;
          var strategyConfig = WORKSPACE_STRATEGIES[strategy];

          if (isCustomField && strategyConfig && strategyConfig.module_fields_visibility) {
            var moduleFieldsVisibility = strategyConfig.module_fields_visibility;
            var keys = Object.keys(moduleFieldsVisibility);
            for (var i = 0; i < keys.length; i++) {
              var key = keys[i];
              var field = moduleFieldsVisibility[key];
              if (field && field.data_source === (customFieldConfig && customFieldConfig.data_source)) {
                visibility = field.visibility;
                break;
              }
            }
          } else if (strategyConfig && strategyConfig.module_fields_visibility) {
            var fieldVisibility = strategyConfig.module_fields_visibility[fieldType];
            if (fieldVisibility) {
              visibility = fieldVisibility.visibility;
            }
          }

          var workspaces = workspaceIds.slice();
          if (visibility != null) {
            switch (visibility) {
              case MODULE_VISIBILITY.LOCAL:
                workspaces = workspaceIds.length === 1 
                  ? [workspaceIds[0], this.GLOBAL_WORKSPACE_ID]
                  : [this.GLOBAL_WORKSPACE_ID, ...workspaceIds];
                break;
              case MODULE_VISIBILITY.GLOBAL:
                workspaces = [this.GLOBAL_WORKSPACE_ID];
                break;
              case MODULE_VISIBILITY.GLOBAL_AND_LOCAL:
                break;
            }
          }

          return workspaces;
        },
        
        /**
         * Determines URL configuration for workspace parameters based on strategy and data source.
         * This function analyzes the visibility settings of a field to decide whether workspace
         * parameters should be added to URLs and which parameter name to use.
         * 
         * @param {Object} options - Configuration options
         * @param {string} options.strategy - The workspace strategy (e.g., 'itsm', 'msp')
         * @param {string} [options.dataSource] - The data source identifier to look up field configuration (optional)
         * @param {number} [options.searchStrategyForEntity] - The search strategy value to look up field configuration (optional)
         * @returns {Object} URL configuration object with:
         *   - shouldAddWorkspaceParams: boolean indicating if workspace params should be added to URLs
         *   - paramName: string specifying which parameter name to use ('workspace_id' or 'belongs_to_workspace_id')
         */
        getWorkspaceUrlConfig: function (options) {
          var strategy = options.strategy;
          var dataSource = options.dataSource;
          var searchStrategyForEntity = options.searchStrategyForEntity;
          
          if (!strategy) {
            return { shouldAddWorkspaceParams: false };
          }         
          var strategyConfig = WORKSPACE_STRATEGIES[strategy];
          var fieldConfig = null;        
          if (typeof searchStrategyForEntity === 'number') {
            var searchConfig = strategyConfig.search;
            var entityFieldName = null;         
            for (var name in searchConfig) {
              if (searchConfig[name] === searchStrategyForEntity) {
                entityFieldName = name;
                break;
              }
            }
            
            if (entityFieldName) {
              var moduleFieldsVisibility = strategyConfig.module_fields_visibility;
              
              for (var key in moduleFieldsVisibility) {
                var config = moduleFieldsVisibility[key];
                if (config.name === entityFieldName) {
                  fieldConfig = config;
                  break;
                }
              }
            }
          }
          else if (dataSource) {
            var keys = Object.keys(strategyConfig.module_fields_visibility);
            for (var i = 0; i < keys.length; i++) {
              var field = strategyConfig.module_fields_visibility[keys[i]];
              if (field && field.data_source === dataSource) {
                fieldConfig = field;
                break;
              }
            }
          }
          
          if (!fieldConfig || !fieldConfig.visibility) {
            return { shouldAddWorkspaceParams: false };
          }
          var visibility = fieldConfig.visibility;
          if (visibility === MODULE_VISIBILITY.GLOBAL) {
            return { shouldAddWorkspaceParams: false };
          }
          if (
            visibility === MODULE_VISIBILITY.LOCAL ||
            visibility === MODULE_VISIBILITY.GLOBAL_AND_LOCAL ||
            visibility === MODULE_VISIBILITY.BELONGS_TO_WORKSPACE
          ) {
            var searchStrategy =
              fieldConfig.name && strategyConfig.search[fieldConfig.name];
            var paramName =
              searchStrategy === SEARCH_QUERY.BELONGS_TO
                ? 'belongs_to_workspace_id'
                : 'workspace_id';
        
            return {
              shouldAddWorkspaceParams: true,
              paramName: paramName
            };
          }
        
          return { shouldAddWorkspaceParams: false };
        },
        /**
         * Gets the input type of workspace based on the startegy
         * @param {*} options 
         * @returns {String}
         */
        getMultiSelectWorkspaceInputType: function(options) {
          if (!options || !options.strategy) {
            throw new Error('Invalid options passed to getMultiSelectWorkspaceInputType');
          }
          return WORKSPACE_STRATEGIES[options.strategy].multi_select_input_type
        },
              /**
         * Gets the appropriate query parameters for autocomplete requests based on workspace strategy.
         * 
         * @param {Object} options - The options object containing workspace and search configuration.
         * @param {number} [options.workspaceId] - Single workspace ID (mutually exclusive with workspaceIds)
         * @param {number[]} [options.workspaceIds] - Array of workspace IDs (mutually exclusive with workspaceId)
         * @param {string} [options.strategy] - The workspace strategy to use.
         * @param {string} [options.entity] - The entity type for search configuration.
         * @returns {Object} Query parameters object for autocomplete requests.
         * @description Determines the correct query parameters to include in autocomplete requests
         *              based on the workspace strategy and visibility configuration. Either workspaceId
         *              OR workspaceIds should be provided, not both. Returns different parameter formats
         *              depending on the search visibility strategy.
         */
          getAutoCompleteQueryParams: function(options) {
            var strategy = (options && options.strategy) || null;  
            var workspaceId = (options && options.workspaceId) || null;
            var workspaceIds = (options && options.workspaceIds) || [];

            // Strategy is required
            if(!strategy) {
              return {};
            }
            
            var searchVisiblityStrategy = this.getsearchVisiblityStrategy(options || {});

            switch (searchVisiblityStrategy) {
              case SEARCH_QUERY.WORKSPACE_AS_PARAM:

                if(workspaceIds.length > 0) {
                  return { workspace_ids: workspaceIds };
                }

                return workspaceId && workspaceId !== this.GLOBAL_WORKSPACE_ID ? { workspace_id: workspaceId } : {};
              case SEARCH_QUERY.BELONGS_TO:
                return workspaceId && workspaceId !== this.GLOBAL_WORKSPACE_ID ? { belongs_to_workspace_id: workspaceId } : {};
              default:
                return {};
            }

        },

        canRemoveWorkspace: function(options) {
          if(!options || !options.strategy) {
            return false;
          }
          const removeWorkspaceFieldConfig = WORKSPACE_STRATEGIES[options.strategy].remove_workspace;
          if(!removeWorkspaceFieldConfig) {
            return false;
          }
          return removeWorkspaceFieldConfig[options.field];
        },

        canRemoveEmail: function(options) {
          if(!options || !options.strategy) {
            return false;
          }
          return WORKSPACE_STRATEGIES[options.strategy].remove_email;
        },

        /**
         * Determines if catalog items should be shared across workspaces
         * @param {Object} options - Parameters object
         * @param {string} options.strategy - The current mode (msp or itsm)
         * @returns {boolean} - True if its shared catalog, false otherwise
         */
        isSharedCatalog: function(options) {
          if(!options || !options.strategy) {
            return false;
          }
          return WORKSPACE_STRATEGIES[options.strategy].is_shared_catalog;
        },

        /**
         * Determines if module should be included in query parameters
         * @param {Object} options - Parameters object
         * @param {string} options.strategy - The current workspace strategy
         * @param {string} options.module - The module name to check
         * @returns {boolean} - True if module should be included as query param, false otherwise
         */
        shouldIncludeModuleInQueryParams: function(options) {
          if(!options || !options.strategy || !options.module) {
            return false;
          }
          var strategyConfig = WORKSPACE_STRATEGIES[options.strategy];
          if (!strategyConfig.module_as_query_param || !strategyConfig.module_as_query_param[options.module]) {
            return false;
          }
          return true;
        }
    };
}());
