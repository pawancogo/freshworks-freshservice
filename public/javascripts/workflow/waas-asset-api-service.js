/* API Calls and Update workflow UI Service */
function WaasAssetApiService(id, module){
    var workflow_id = id;
    var workflow_module = module;
    var pathname = window.location.pathname;

    function createEsmUrl(opts) {
        var paths;
        if(opts.existing_paths)
            paths = opts.existing_paths;
        else
            paths = ['ws', workflowModal.workspace_data.current, 'admin', workflow_module+'_automators', workflow_id, opts.action_name];
        return ItilUtil.createUrl.apply(this, paths);
    }
    
    /**
     * Converts response details from object format to [id, name] pairs format
     * @param {Array} detailsArray - Array of objects with id and name properties  
     * @returns {Array} Array of [id, name] pairs
     * 
     * Example:
     * Input: [{ "id": 6, "name": "Arun Krishnan" }, { "id": 1, "name": "Support" }]
     * Output: [[6, "Arun Krishnan"], [1, "Support"]]
     */
    function convertResponseToIdNamePairs(detailsArray) {
        if (!Array.isArray(detailsArray) || detailsArray.length === 0) {
            return [];
        }
        
        return detailsArray.map(function(item) {
            return [item.id, item.name|| item.text];
        });
    }
    
    /**
     * Helper function to collect IDs from node data based on field name
     * @param {Object} nodeData - The node data object
     * @param {String} nodeType - Either "ACTION" or "CONDITION"
     * @param {String} fieldName - The field name to look for (e.g., "user_id", "department_id")
     * @returns {Array} Array of collected IDs
     */
    function collectIdsFromNodeData(nodeData, nodeType, fieldName) {
        var idArray = [];
        
        if (nodeType === "ACTION" && nodeData.actions) {
            nodeData.actions.forEach(function(action) {
                if (action.name === fieldName) {
                    idArray.push(action.value);
                }
            });
        } else if (nodeType === "CONDITION") {
            ['any', 'all'].forEach(function(arrayType) {
                if (nodeData[arrayType] && Array.isArray(nodeData[arrayType])) {
                    nodeData[arrayType].forEach(function(item) {
                        if (item.name === fieldName) {
                          if(Array.isArray(item.value)){
                            item.value.forEach(function(value){
                                if(idArray.indexOf(value) === -1){
                                    idArray.push(value);
                                }
                            });
                          }
                          else{
                            if(idArray.indexOf(item.value) === -1){
                                idArray.push(item.value);
                            }
                          }
                        }
                    });
                }
            });
        }
        
        return idArray;
    }
    
    /**
     * Helper function to process condition items and set name properties
     * @param {Object} nodeData - The node data object
     * @param {String} fieldName - The field name to match (e.g., "user_id", "department_id")
     * @param {String} nameProperty - The property name to set (e.g., "user_name", "department_name")
     * @param {Array} detailsArray - The array of detail objects to use for conversion
     */
    function processConditionItems(nodeData, fieldName, nameProperty, detailsArray) {
        ['any', 'all'].forEach(function(arrayType) {
            if (nodeData[arrayType] && Array.isArray(nodeData[arrayType])) {
                nodeData[arrayType].forEach(function(item) {
                    if (item.name === fieldName) {
                        if (Array.isArray(item.value)) {
                            // For INCLUDE operations - convert to [id, name] pairs
                            item[nameProperty] = convertResponseToIdNamePairs( detailsArray.filter(x => item.value.includes(String(x.id))));
                        } else {
                            // For IS and IS NOT operations - use first item's name / text
                            if(item.value){
                                var foundItem = detailsArray.find(x => item.value==x.id);
                                item[nameProperty] = foundItem ? (foundItem.name || foundItem.text) : null;
                            }else{
                                item[nameProperty] = translate('none'); 
                            }
                        }
                    }
                });
            }
        });
    }

    function processActionItems(nodeData, detailsArray) {
        nodeData.actions.forEach((elem) => {
            let foundName;
            if (detailsArray && detailsArray.length > 0) {
                const foundItem = detailsArray.find(({ id }) => id == elem.value);
                if (foundItem) {
                    foundName = foundItem.name || foundItem.text;
                }
            }
            
            switch(elem.name) {
                case "user_id":
                    if(elem.value === "" || foundName) {
                        elem['user_name'] = elem.value === "" ? translate('none') : foundName;
                    }
                    break;
                case "department_id":
                    if(elem.value === "" || foundName) {
                        var departmentName = elem.value === "" ? translate('none') : foundName;
                        elem['department_name'] = departmentName;
                        elem['init_data'] = [
                            {
                                id: elem.value,
                                name: departmentName
                            }
                        ];
                    }
                    break;
                default:
                    if(elem.value === "" || foundName) {
                        elem['display_value'] = elem.value === "" ? translate('none') : foundName;
                    }
            }
        })
    }
    
    /**
     * Generic function to fetch details via AJAX
     * @param {Object} options - Configuration object
     * @param {String} options.url - The base URL
     * @param {Object} options.data - Data object to send (optional)
     * @param {String} options.endpointName - Name for logging purposes
     * @returns {Array} Array of fetched details
     */
    function fetchDetails(options) {        
        var result = null;
        jQuery.ajax({
            url: options.url,
            method: 'GET',
            async: false,
            data: options.data,
            success: function(response) {
                result = response.results || response;
            }
        });
        return result;
    }
    
    function getUserDetails(user_id_array) {
        return fetchDetails({ url: `/api/_/users/?id=${user_id_array.join(',')}` });
    }
    
    function getDepartmentDetails(department_id_array) {
        return fetchDetails({
            url: '/api/_/departments/get_department_by_ids',
            data: { q: department_id_array },
        });
    }


    function collectAllD42FieldIds(nodeData, nodeType) {
        var fieldIdsMap = {};
        var waasFields = WORKFLOW_CONSTANTS.WAAS_ASSET_WF_AUTOCOMPLETE_FIELDS || [];
        var allFields = waasFields;
        
        allFields.forEach(function(fieldName) {
            var ids = collectIdsFromNodeData(nodeData, nodeType, fieldName);
            if (ids.length > 0) {
                fieldIdsMap[fieldName] = ids;
            }
        });
        
        return fieldIdsMap; 
    }
    function fetchFieldDetailsFromD42(fieldName, idArray) {
        if (!idArray || idArray.length === 0) {
            return [];
        }
        
        // Get data_url from workflowPristineData (same pattern as filter-methods.js)
        var fieldConfig = jQuery.grep(workflowPristineData.conditions[workflow_module], function(item) {
            return item.name === fieldName;
        })[0];
        
        if (!fieldConfig || !fieldConfig.data_url) {
            return [];
        }
        
        var url = fieldConfig.data_url + '?advanced=' + `id IN (${idArray.filter(x => x !== '').join(',')})`;
        
        return fetchDetails({ url: url, data: null });
    }
    function processEmailActions(nodeData) {
        nodeData.actions.forEach((action) => {
            if(action.name !== 'send_email_to') return;

            var user = [], ag_list = [], rg_list = [];
            user = user.concat(action.email_to.user, action.email_cc.user, action.email_bcc.user);
            ag_list = ag_list.concat(action.email_to.ag_list, action.email_cc.ag_list, action.email_bcc.ag_list);
            rg_list = rg_list.concat(action.email_to.rg_list, action.email_cc.rg_list, action.email_bcc.rg_list);

            const user_info = user.length > 0 ? fetchDetails({ url: `/api/_/users?id=${user.join(",")}` }) : { users: [] };
            const ag_list_info = ag_list.length > 0 ? fetchDetails({ url: `/api/_/groups?ids=${ag_list.join(",")}` }) : { groups: [] };
            const rg_list_info = rg_list.length > 0 ? fetchDetails({ url: `/api/_/requester_groups?ids=${rg_list.join(",")}` }) : { requester_groups: [] };

            action.init_data = {
                user_info: user_info.users,
                ag_list_info: ag_list_info.groups,
                rg_list_info: rg_list_info.requester_groups,
            }
        })
    }
    function processAllD42WaasFields(nodeData, nodeType) {
        var fieldIdsMap = collectAllD42FieldIds(nodeData, nodeType);
       
        Object.keys(fieldIdsMap).forEach(function(fieldName) {
            var idArray = fieldIdsMap[fieldName];
            
            var validIds = idArray.filter(function(id) { return id !== '' && id !== null && id !== undefined; });
            var fieldDetails = validIds.length > 0 ? (fetchFieldDetailsFromD42(fieldName, validIds) || []) : [];
            
            // Process based on node type
            if (nodeType === 'CONDITION') {
                processConditionItems(nodeData, fieldName, "display_value", fieldDetails);
            } else if (nodeType === 'ACTION') {
                processActionItems(nodeData, fieldDetails);
            }
        });
    }
    function getWaasAssetWorkflowNodeData(target, callback){
        var node = target.parents('.node');
        WorkflowLifecycleService.getNode(workflow_module, workflow_id, node.attr('data-node-id')).then(function(resp) {
            var nodeType = node.attr('block-type');
            if(!['ACTION', 'CONDITION'].includes(nodeType)) {
                return callback(target, true, {item: resp});
            }
            var nodeData = resp.data;
            
            // Collect IDs to fetch using helper function
            var user_id_array = collectIdsFromNodeData(nodeData, nodeType, "user_id");
            var department_id_array = collectIdsFromNodeData(nodeData, nodeType, "department_id");
            var service_level_id_array = collectIdsFromNodeData(nodeData, nodeType, "service_level");

            // Fetch details for collected IDs
            var userDetails = user_id_array.length > 0 ? getUserDetails(user_id_array) : [];
            var departmentDetails = department_id_array.length > 0 ? getDepartmentDetails(department_id_array) : [];

            // Process condition items if needed
            if (user_id_array.length > 0) {
                if(nodeType === 'CONDITION') {
                    processConditionItems(nodeData, "user_id", "user_name", userDetails.users);
                } else if(nodeType === 'ACTION') {
                    processActionItems(nodeData, userDetails.users);
                }
            }

            if (department_id_array.length > 0) {
                if(nodeType === 'CONDITION') {
                    processConditionItems(nodeData, "department_id", "department_name", departmentDetails);
                } else if(nodeType === 'ACTION') {
                    processActionItems(nodeData, departmentDetails);
                }
            }

            if(nodeType === 'ACTION' && nodeData.actions) {
                processEmailActions(nodeData);
            }
            processAllD42WaasFields(nodeData, nodeType);

            callback(target, true, {item: resp});
           }).catch(function(e) {
               outOfSync(translate('out_of_sync'));
           });

    }

    return {
        getWaasAssetWorkflowNodeData:getWaasAssetWorkflowNodeData,
    };
}
