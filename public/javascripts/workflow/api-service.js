/* API Calls and Update workflow UI Service */
function WFAPIService(id, module){
    var workflow_id = id;
    var workflow_module = module;
    var pathname = window.location.pathname;
    
    // list of fields that has the 'name' property for autocomplete search results
    var FIELD_SEARCH_RESULTS_WITH_NAME_PROPS = ['associated_asset_ids', 'impacted_service_ids', 'client_display_id'];
    
    // list of fields that use the ID to save filter rule
    var FIELD_LIST_RULE_VALUE_AS_ID = ['custom_lookup_bigint', 'custom_multi_lookup', 'dept_ids', 'custom_lookup', 'software_name', 'contract', 'client_display_id'];

    // list of D42 data sources
    var D42_DATA_SOURCES = D42Util.INVENTORY_DATA_SOURCES;
    
    // Used to update the existed node object and DOM attributes after update call
    function updateDOMProps(type, data, dom, customTemplateFn){
        switch(type){
        case 'node':
            var nodeElm = jQuery('.node[data-wf_node='+ data.wf_node +']');
            var nodeObj = WF_UTILS.findNode("id", nodeElm.attr('id'));
            nodeObj.label = data.label;
            nodeObj.evaluate_on = (data.data || {}).evaluate_on;
            nodeObj.is_new = false;
            nodeElm.attr('data-node-id', data.id);
            if (api_v1_deprecated_wf_feature) {
                nodeObj.has_v1_api = data.additional_config && data.additional_config.has_v1_api ? data.additional_config.has_v1_api : false;   
            }
            
            // Update prefix ID for supported nodes and call ellipsis
            if (WF_UTILS.isPrefixedNode(nodeObj.block_type) && data.data.label_id !== undefined){
                nodeObj.label_id = data.data.label_id;
                nodeElm.find('p').text(data.label)
                            .attr({'data-original-title': data.label,
                                    'prefix-id': WF_UTILS.getPrefixLabel(nodeObj.block_type, data.data.label_id)})
                            .ellipsis({ lines: 2 });
            }
            else{
                nodeElm.find('p').text(data.label).attr('data-original-title', data.label).ellipsis({ lines: 2 });
            }

            if(nodeObj.block_type === 'ORCHESTRATION') {
                nodeObj.app_name = data.data.app_name;
                nodeObj.actionType = data.data.value;
                setAppIcon(nodeObj);
            }
            else if (nodeObj.block_type === 'PARSER') {
                nodeObj.output_data = data.data.output_data;
            }
            else if (nodeObj.block_type === 'EXPRESSION') {
                nodeObj.output_type = data.data.output_type;
            }

            // Add tooltip for lengthy label names
            nodeElm.find('p').toggleClass('tooltip', window.workflowEditor.shouldShowTooltip(nodeElm));

            break;

        case 'autocomplete_dropdown':
            dom.html('');
            if(data.length >= 1){
                data.each(function(i){
                    var li = jQuery('<li class="autocomplete-li">').attr({ id: i.id, email: i.email });
                    if(customTemplateFn) {
                        li.addClass('li-custom-template-option').html(customTemplateFn(i))
                        
                    } else {
                        li.text(i.value);
                    }
                    dom.append(li);
                });
            }else{
                dom.append(jQuery('<p class="nope" >').text(translate('no_results_found')));
            }

            dom.find('li').not('.hide, .avoid').first().addClass('hover');

            var filter = dom.closest('.filter');
            if(filter.length != 0){
                dom.css({ top: parseInt(filter.position().top) + filter.outerHeight() + 1, left: parseInt(dom.closest('.filter-autocomplete').offset().left) });
                dom.addClass('inline-block');
            }
            break;
        case 'alert_tags':
            dom.html('');
            var selectedEntries = [];
            dom.closest('.filter').find('.filter-selected').each(function(){
              selectedEntries.push(jQuery(this).attr('value'));
            });
            var data = _.reject(data, function (entry) {
                return entry.id && selectedEntries.indexOf(entry.id.toString()) !== -1  || selectedEntries.indexOf(entry.value) !== -1 ;
            });
            if (data.length) {
                data.each(function (i) {
                    dom.append(jQuery('<li class="mso" >').attr({
                        id: null,
                        name: i
                    }).text(unescapeHtml(i)));
                });
            } else {
                dom.append(jQuery('<p class="nope" >').text(translate('no_results_found')));
            }
            dom.find('li').not('.hide, .avoid').first().addClass('hover');
            break;
        case 'integration_id':
        case 'service_id':
        case 'department_name':
        case 'department_id_value':
        case 'department_id':
        case 'user_id':
        case 'tag_names':
        case 'department_names':
        case 'custom_lookup_bigint':
        case 'custom_multi_lookup':
        case 'dept_ids':
        case 'associated_asset_ids':
        case 'custom_lookup':
        case 'impacted_service_ids':
        case 'contract':
        case 'software_name':
        case 'remove_tag':
        case 'wf_requester_groups':
        case 'location':
        case 'client_display_id':
        case 'associated_d42_asset_ids':
        case 'associated_d42_device_ids':
        case "associated_d42_resource_ids":
        case "associated_d42_business_service_ids":
        case "impacted_d42_business_service_ids":
        case (WORKFLOW_CONSTANTS.WAAS_ASSET_WF_AUTOCOMPLETE_FIELDS.includes(type) && window.isWaasBasedAssetWorkflow)? type : '':
            // Determine the attribute key based on the field type
            var attrValueKey = _.include(FIELD_SEARCH_RESULTS_WITH_NAME_PROPS, type) ? 'name' : 'value';
            // Check if the field is id-based rule value
            var isIDBasedField = _.include(FIELD_LIST_RULE_VALUE_AS_ID, type);
            dom.html('');
            var selectedEntries = [];
            dom.closest('.filter').find('.filter-selected').each(function(){
              selectedEntries.push(jQuery(this).attr('value'));
            });
            var data = _.reject(data, function (entry) {
                return entry.id !== undefined && selectedEntries.indexOf(entry.id.toString()) != -1  || selectedEntries.indexOf(entry.value) != -1 ;
            });
            if (data.length) {
                data.each(function (i) {
                    var liElement = jQuery('<li>').attr({
                        id: i.id,
                      name: ((['ticket', 'change', 'task', 'application_user', 'asset'].includes(workflowModal.module)) && !isIDBasedField ) ? i.value : i.id,                        
                        class: (workflowModal.module === 'application_user' && type === 'software_name' && !i.can_show_usage_column) ? 'mso disable_sub_cond': 'mso'
                    })
                    if(customTemplateFn) {
                        liElement.html(customTemplateFn(i))
                    }else {
                        liElement.text(unescapeHtml(i[attrValueKey]))
                    }
                    dom.append(liElement);
                });
            } else {
                dom.append(jQuery('<p class="nope" >').text(translate('no_results_found')));
            }
            dom.find('li').not('.hide, .avoid').first().addClass('hover');
            break;

        case 'autocomplete_req_search_dropdown':
            dom.html('');

            var req_arr = [];
            dom.closest('.filter').find('.filter-selected').each(function(){
                req_arr.push(jQuery(this).attr('value'));
            });

            if(data.length >= 1){
                data.each(function(i){
                    dom.append('<li class="avoid" name="-1"><b>'+ i.text + '</b></li>');
                    i.children.each(function(j){
                        var req_arr_check = true;
                        _.filter(req_arr, function(item, index){
                            if(req_arr[index] == j.id){
                                req_arr_check = false
                            }
                        });
                        if(req_arr_check) {
                            var liElement = jQuery('<li>').attr({ id: j.id, email: j.email, name: j.id, type: j.type });
                            // in msp mode, show user info with email and client info
                            if(customTemplateFn) {
                                liElement.html(customTemplateFn(j));
                            } else {
                                var text = j.email ? j.name + ' <' + j.email + '>' : j.name;
                                liElement.text(text);
                            }
                            dom.append(liElement);
                        }
                    });
                });
            }else{
                dom.append(jQuery('<p class="nope" >').text(translate('no_results_found')));
            }


            var filter = dom.closest('.filter').find('.filter-dropdown');
                filter_avoid = filter.find('.avoid').not('.muted');

            if(filter.find('li:not(.avoid, .muted)').length == 0){
                dom.html(jQuery('<p class="nope" >').text(translate('no_results_found')));
            }
            if(filter_avoid.length == 2 && filter_avoid.eq(0).next('.avoid').length == 1){
                filter_avoid.eq(0).remove();
            }
            if(filter_avoid.length == 2 && filter_avoid.eq(1).next('li').length == 0){
                filter_avoid.eq(1).remove();
            }

            dom.find('li').not('.hide, .avoid').first().addClass('hover');

            if(filter.length != 0){
                dom.css({ top: parseInt(filter.position().top) + filter.outerHeight() + 1, left: parseInt(dom.closest('.filter-dropdown').offset().left) });
                dom.addClass('inline-block');
            }
            break;
        case 'generate_document':
            dom.html('');
            var docGenLabelContainer = jQuery('.doc-gen-service-items-label-container');
            docGenLabelContainer.show();
            dom.closest('.filter-dropdown').removeClass('ignore-prevent');
            var selectedEntries = [];
            var searchedText = dom.closest('.filter-input').find('.filter-autosuggest').val();
            dom.closest('.filter').find('.filter-selected[data-type="value"]').each(function(){
                selectedEntries.push(jQuery(this).attr('value'));
            });
            var availableOptions = _.reject(data, function (entry) {
                return entry.id !== undefined && selectedEntries.indexOf(entry.id.toString()) != -1  || selectedEntries.indexOf(entry.value) != -1 ;
            });
            if (searchedText === '' && availableOptions.length === 0 && selectedEntries.length === 0) {
                docGenLabelContainer.hide();
                dom.append('<p class="doc-gen-service-items-info no-doc-gen-service-item" >' + I18n.t('js_translations.workflows.doc_gen.no_doc_service_item') + '</p>');
                return;
            }
            if (selectedEntries.length === DOC_GEN_CONSTANTS.SERVICE_ITEMS_LIMIT) {
                docGenLabelContainer.hide();
                var limitInfo = '<p class="doc-gen-service-items-info doc-gen-limit-error">' + I18n.t("js_translations.workflows.doc_gen.limit_error", { limit_count: DOC_GEN_CONSTANTS.SERVICE_ITEMS_LIMIT }) + '</p>';
                dom.closest('.filter-input').addClass('prevent').find('.filter-dropdown').addClass('ignore-prevent');
                dom.append(limitInfo);
                return
            }
            if (availableOptions.length > 0) {
                availableOptions.each(function (serviceItem) {
                    var docGenServiceItem = WF_UTILS.getDocGenServiceItem(serviceItem);
                    dom.append(jQuery('<li>').attr({ id: serviceItem.id, name: serviceItem.id }).data('docGenServiceItem', docGenServiceItem).text(serviceItem.name));
                });
            } else {
                dom.append(jQuery('<p class="nope" >').text(translate('no_results_found')));
            }
            dom.find('li').not('.hide, .avoid').first().addClass('hover');
            break;
        }
    }

    function setAppIcon(node){
        var ele = jQuery("#" + node.id),
            target = ele.find('span.wf-icon'),
            new_cls = "wf-icon wf-app-icon "+node.app_name;
        target.attr('class', new_cls);
    }

    function getNodeId(gridId) {
        var isNew = jQuery('#' + gridId).attr('data-new') == 'true', nodeId;
        if(!isNew) {
            nodeId = jQuery('#' + gridId).data('node-id');
        }
        return nodeId
    }

    function updateNodeProperty(data, grid_id){
        var node = WF_UTILS.findNode("id", grid_id);
        
        if(node) {
            if(window.IS_WORKFLOW_CLIENT_RENDER && typeof data === 'object') {
                node.wf_node = data.wf_node;
                node.node_id = data.id;
            }
            else {
                node.wf_node = data;
            }
        }
    }

    function checkNodeType(data, key, value) {
        var isMatched = false;
        var actions = data.actions;
        if(actions){
            for(var i = 0; i < actions.length; i++){
                var actionValue = actions[i][key];
                if (actionValue === value || (value === 'send_approval_mail' && actionValue === 'request_for_approval')) {
                    isMatched = true;
                    break;
                }
            }
        }
        return isMatched;
    }

    function updateReaderType(gridId, data) {
        const node = WF_UTILS.findNode('id', gridId);
        if (node.block_type === 'READER') {
            node['return_type'] = data.return_type;
            workflowEditor.grid[gridId]['return_type'] = data.return_type;
        }
    }

    function updateNodeType(data, grid_id){
        var node = WF_UTILS.findNode("id", grid_id);
        var processedData = typeof data.data == 'string' ? JSON.parse(data.data) : data.data;
        if(checkNodeType(processedData, "name", "send_approval_mail")){
            node.type = "approval";  
            workflowEditor.grid[grid_id].type = "approval";
        }
        else if (processedData.name === 'trigger_app'){
            node.type = 'orchestration';
            workflowEditor.grid[grid_id].type = 'orchestration';
        }
        else if(WF_UTILS.getFieldType(data.wf_node) == 'webrequest'){
           node.type = 'webrequest';
           workflowEditor.grid[grid_id].type = 'webrequest';
        }else if(node.block_type == "TIMER"){
            node.type = 'timer';
            workflowEditor.grid[grid_id].type = 'timer';
        }
        else {
            delete node.type;
            delete workflowEditor.grid[grid_id].type;
        }
    }

    function outOfSync(err){        
        toastr.error(err +  '<a class="ml5 ficon-refresh" href="'+pathname+'"></a>' , "", {extendedTimeOut : 0, timeOut : 0 });
        jQuery('.workflow_close').trigger('click');   
    }

    function updateSpecialNodeResponse(response, data, grid_id, is_insertion_node, hidden_event_data) {
        var newStageId = window.workflowEditor.wf_node_count['EVENT'];
        window.workflowEditor.nodes.push({ block_type : "EVENT", visible : 0, stage_id : newStageId, wf_node : newStageId });                                                                          
        updateDOMProps('node', response.item, null);    
        updateNodeProperty(window.IS_WORKFLOW_CLIENT_RENDER ? {wf_node: response.item.wf_node, id: response.item.id} : data.wf_node, grid_id);
        updateReaderType(grid_id, response.item.data);
        window.workflowEditor.setSpecialNodeAttributes(grid_id, newStageId, is_insertion_node ? data.wf_node : data.prev_node.id, is_insertion_node, hidden_event_data.hidden_stage.cond);                                                                                                                                 
        postAjax(grid_id, response, 'update'); 
        if(is_insertion_node){
            window.workflowEditor.createAndUpdateGridWithNodePositions();                                   
            window.workflowEditor.createEdgesFromNodes();           
            window.workflowEditor.drawNodesAndEdges(); 
        }
    }

    function postAjax(grid_id, res, operation, node_obj){
        var node = jQuery('#'+grid_id);
        var $dLink = jQuery('.dummy-link');
        var $dLinkPlainLabel =  $dLink.find('.label-type.plain');            // yes-no
        var $dLinkApprovalLabel = $dLink.find('.label-type.appr-label');     // approved-rejected
        var $dLinkAppLabel = $dLink.find('.label-type.status-label');        // success-failure
        var condition_node = node.attr('block-type') === 'CONDITION';
        var orch_node = node.attr('block-type') === 'ORCHESTRATION';
        if(node.attr('data-new') == 'true'){
            var workflowIdAtAdd = workflow_id;
            // Show eligible arrows when node added
            if(!node[0].hasAttribute('data-next_node_id') && jQuery('#canvas-container .node:not(.subflow-ui-node)').length != 1 && !(workflowEditor.grid[grid_id].type == "approval" && workflow_module=="task")){
                if (workflow_id === workflowIdAtAdd) {
                    $dLink.show().addClass('hover-link hover-add-link')
                        .css({ 'left': parseInt(node.css('left')) + 200, 'top': node.css('top') })
                        .filter('.down').hide();
                    if(condition_node){
                        $dLinkPlainLabel.show();
                        $dLinkAppLabel.hide();
                        $dLinkApprovalLabel.hide();
                        $dLink.filter('.down').show().css({ 'left': node.css('left'), 'top': parseInt(node.css('top')) + 68 });
                    }
                    var gridItem = workflowEditor.grid[grid_id];
                    var gridType = gridItem.type;
                    if(gridType != undefined && !_.include(WORKFLOW_CONSTANTS.ORCH_WEB_NODES, gridType)) {
                        if(gridType === "approval") {
                            $dLinkPlainLabel.hide();
                            $dLinkAppLabel.hide();
                            $dLinkApprovalLabel.show();
                        }
                        $dLink.filter('.down').show().css({ 'left': node.css('left'), 'top': parseInt(node.css('top')) + 68 });
                    }
                    setTimeout(function(){ 
                        if (workflow_id !== workflowIdAtAdd) return;
                        $dLink.not('.active-hover').find('.label-type').hide().end().fadeOut(500); 
                    },3000);
                }
            }
            
            // Auto scroll canvas when node added
            setTimeout(function(){
                if (workflow_id !== workflowIdAtAdd) return;
                var node_l = node.position().left,
                    node_t = node.position().top,
                    stage_elm = jQuery('.stage');

                if(node_l > stage_elm.scrollLeft() + stage_elm.width()/2){
                    jQuery('.workflow-container, .stage').animate({ 
                        scrollLeft: node_l - stage_elm.width()/2 + 200,
                        scrollTop: node_t - stage_elm.height()/2 + 100 }, 1000);
                }
                if(node_t > stage_elm.scrollTop() + stage_elm.height()/2)
                    jQuery('.workflow-container, .stage').animate({ scrollTop: node_t - stage_elm.height()/2 + 100 }, 1000);
            },300);

            // When new node added, if it is subflow node, fetch and set the subflow hash
            if(node.attr('block-type') === 'SUBFLOW') {
                var workflowNode = res.item.wf_node;
                var subflowID = workflowModal.wfSubflowNode.getSubflowId();
                contextNodeService.getSubflowHash(workflowNode, subflowID);
            }
        }
        node.attr('data-new', '');            
        jQuery('.workflow_close').trigger('click'); 
        workflow_token = res.token.toString();

        if (window.SubflowUtils.hasNode(node.attr('block-type'))) {
            return;
        }
        
        if(operation == 'update'){
            var label = res.item.label,
                node_type = node.attr('block-type').toLowerCase();
                toast_node_type = I18n.t('js_translations.workflow_apps.wf_node_label.' + node_type);
            
            toastr.success(I18n.t('js_translations.workflow_lookup.saved_successfully', {value: toast_node_type+' - '+label}));
        }else{
            toastr.success(translate('node_is_deleted'));
        }

        if(node.attr('block-type') === 'READER' || (node_obj && (/^6[0-9]{4}.*$/).test(String(node_obj.wf_node)))) {
            contextNodeService.updateReaderPlaceholders(workflow_module, workflow_id, false);
        }
    }

    function createEvent(data, grid_id){
        if(window.IS_WORKFLOW_CLIENT_RENDER) {
            var eventId = getNodeId(grid_id);
            WorkflowLifecycleService.saveEvent(workflow_module, workflow_id, data, eventId).then(function(resp) {
                var token = resp.token;
                delete resp.token;
                updateDOMProps('node', resp, null);
                updateNodeProperty({wf_node: resp.wf_node, id: resp.id}, grid_id);
                postAjax(grid_id, {item: resp, token: token}, 'update');
            }).catch(function() {
                outOfSync(translate('out_of_sync'));
            });
        }
        else {
            jQuery.ajax({
                url: createEsmUrl({action_name: 'event'}),
                type: 'PUT',
                dataType: 'JSON',
                data: data,
                success: function(res){
                    if(res.status){
                        updateDOMProps('node', res.item, null);
                        updateNodeProperty(data.wf_node, grid_id);
                        postAjax(grid_id, res, 'update');
                        workflowLogger.invoke({action: workflowLogger.saveInsertNode , apiData: data});
                    }else{
                        outOfSync(res.errors);
                    }
                },
                error: function(){
                    outOfSync(translate('out_of_sync'));
                }
            });
        }
    }

    function createSpecialNode(data, grid_id, is_insertion_node, prev_node_type){
        if(showPrivatePlaceholderWarning()) return false;
        if(_.include(WORKFLOW_CONSTANTS.ORCH_WEB_NODES, prev_node_type)){
            if(prev_node_type === 'orchestration'){
               var  hidden_stage_label = 'Orchestration Listener',
                    hidden_stage_data = JSON.stringify({"performer":{"type":"3"}, "events":[]});

            }else if(prev_node_type === 'webrequest'){
                var hidden_stage_label = 'Web Request Response',
                    hidden_stage_data = JSON.stringify({"performer":{"type":"3"}, "events":[]});

            }else if(prev_node_type === 'timer'){
                var hidden_stage_label = 'Timer Node',
                    hidden_stage_data = JSON.stringify({"performer":{"type":"3"}, "events":[{"name":"ticket_action","value":"schedule"}]});
            }
            var node_type = prev_node_type;
        }
        else{
            var hidden_stage_label = 'Approval',
                hidden_stage_data = JSON.stringify({"performer":{"type":"3"},"events":[{"name":"approval_status","from":"--","to":"--"}]}),
                node_type = 'approval';
        }

        var hidden_event_data = {
            hidden_stage: {
                wf_node: ++window.workflowEditor.wf_node_count['EVENT'],
                label: hidden_stage_label,
                data: hidden_stage_data,
                flow: "prev",
                node_type: node_type,
                cond: data.prev_node.condition
            }
        };
        jQuery.extend(data, hidden_event_data);
        if(data.next_node && data.next_node.condition !== undefined){
            hidden_event_data.hidden_stage.cond = data.next_node.condition;
            hidden_event_data.hidden_stage.flow = "next";
        }
        else if(data.next_node !== undefined && _.include(WORKFLOW_CONSTANTS.ORCH_WEB_NODES, prev_node_type)){
            hidden_event_data.hidden_stage.flow = "next";
        }
        if(window.IS_WORKFLOW_CLIENT_RENDER) {
            WorkflowLifecycleService.saveNode(workflow_module, workflow_id, data).then(function(resp) {
                var token = resp.token;
                delete resp.token;
                updateSpecialNodeResponse({item: resp, token: token}, data, grid_id, is_insertion_node, hidden_event_data);
            }).catch(function() {
                outOfSync(translate('out_of_sync'));
            });
        }
        else {
            jQuery.ajax({
                url: createEsmUrl({action_name: 'create_special_node'}),
                type: 'PUT',
                dataType: 'JSON',
                data: data,
                success: function(res){                
                    if(res.status){ 
                        if (workflowModal.wfLoopConfig && data.subflow_id) {
                            if (data.subflow_id === workflowModal.wfLoopConfig.getSubflowId()) {
                                workflow_token = res.token.toString();
                                workflowModal.wfLoopConfig.canvas.init(res.item, 'special-node');
                                return;
                            }
                        }                                                                       
                        updateSpecialNodeResponse(res, data, grid_id, is_insertion_node, hidden_event_data);
                        workflowLogger.invoke({action: workflowLogger.saveInsertNode , apiData: data});
                    }else if(hasValidationError(res)){
                        toastr.error(res.errors);
                        jQuery("#workflow-submit").removeClass("disabled");
                        workflowEditor.movingNodes = {};
                    }else{
                        outOfSync(res.errors);
                    }
                },
                error: function(){
                    outOfSync(translate('out_of_sync'));
                }
            });
        }
    }

    function createNode(data, grid_id, approval_action_wfnode){
        if(showPrivatePlaceholderWarning()) return false;
        if(window.IS_WORKFLOW_CLIENT_RENDER) {
            var nodeId = getNodeId(grid_id);
            WorkflowLifecycleService.saveNode(workflow_module, workflow_id, data, nodeId).then(function(resp) {
                var token = resp.token;
                delete resp.token;
                updateDOMProps('node', resp, null);
                updateNodeProperty({wf_node: resp.wf_node, id: resp.id}, grid_id);
                updateNodeType(data, grid_id);
                if(approval_action_wfnode){
                    window.workflowEditor.setSpecialNodeAttributes(grid_id, data.stage_id, approval_action_wfnode);
                }
                postAjax(grid_id, {item: resp, token: token}, 'update');
            }).catch(function() {
                outOfSync(translate('out_of_sync'));
            });
        }
        else {
            jQuery.ajax({
                url: createEsmUrl({action_name: 'node'}),
                type: 'PUT',
                dataType: 'JSON',
                data: data,
                success: function(res){                
                    if(res.status){
                        if (workflowModal.wfLoopConfig && data.subflow_id) {
                            if (data.subflow_id === workflowModal.wfLoopConfig.getSubflowId()) {
                                workflow_token = res.token.toString();
                                workflowModal.wfLoopConfig.canvas.init(res.item);
                                return;
                            }
                        }

                        updateDOMProps('node', res.item, null);
                        updateNodeProperty(data.wf_node, grid_id);
                        updateNodeType(data, grid_id);
                        updateReaderType(grid_id, res.item.data);
                        if(approval_action_wfnode){
                            window.workflowEditor.setSpecialNodeAttributes(grid_id, data.stage_id, approval_action_wfnode);
                        }
                        postAjax(grid_id, res, 'update');
                        workflowLogger.invoke({action: workflowLogger.saveInsertNode , apiData: data});
                    }else{
                        // This toastr is shown in case of reader node filter limit is reached (or) in case of validation error and we need to keep side panel open,
                        if(hasValidationError(res)){
                            toastr.error(res.errors);
                            jQuery("#workflow-submit").removeClass("disabled");
                            workflowEditor.movingNodes = {};
                        }    
                        else {
                            outOfSync(res.errors);
                        }
                    }
                },
                error: function(){
                    outOfSync(translate('out_of_sync'));
                }
            });
        }
    }

    function hasValidationError(response) {
        const errorKeys = ['limit_error', 'restricted_fields_error', 'subflow_validation_error'];
        return errorKeys.some(function(key) { return response.hasOwnProperty(key) });
    }

    function handleDelete(res, grid_id, is_special, wf_node, is_vertical) {
        if(is_special){
            jQuery('.twipsy:visible').remove();
            _.each(workflowEditor.nodes, function(item,index){
                if(item.wf_node == wf_node){
                    delete workflowEditor.grid[item.hidden_stage_id]
                    delete item.hidden_stage_id;
                    item.target = item.target[is_vertical ? '1' : '0'];
                }
                if(item.stage_id == data.wf_node && item.block_type == "EVENT")
                    workflowEditor.nodes.splice(index,1);
            });
            workflowEditor.clonednodes = workflowEditor.nodes;
        }
        workflowEditor.deleteNode();
        postAjax(grid_id, res, 'delete');
    }

    function deleteEvent(data, grid_id, is_special, wf_node, is_vertical){  
        if(window.IS_WORKFLOW_CLIENT_RENDER) {
            var eventId = jQuery('#' + grid_id).data('node-id');
            WorkflowLifecycleService.deleteEvent(workflow_module, eventId, workflow_id, data).then(function(resp) {
                var token = resp.token;
                delete resp.token;
                handleDelete({item: resp, token: token}, grid_id, is_special, wf_node, is_vertical);
            }).catch(function() {
                outOfSync(translate('out_of_sync'));
            });
        }
        else {    
            jQuery.ajax({
                url: createEsmUrl({action_name: 'delete_event'}),
                type: 'PUT',
                dataType: 'JSON',
                data: data,
                success: function(res){
                    if(res.status){
                        workflowLogger.invoke({action: workflowLogger.deleteNode, apiData: data});
                        handleDelete(res, grid_id, is_special, wf_node, is_vertical);
                    }else{
                        outOfSync(res.errors);
                    }
                },
                error: function(){
                    outOfSync(translate('out_of_sync'));
                }
            });
        }
    }

    function deleteNode(data, grid_id, url, is_prev_node_app){
        if(window.IS_WORKFLOW_CLIENT_RENDER) {
            var nodeId = jQuery('#' + grid_id).data('node-id');
            WorkflowLifecycleService.deleteNode(workflow_module, nodeId, workflow_id, data).then(function(resp) {
                var token = resp.token;
                delete resp.token;
                if(is_prev_node_app) { // app node case
                    workflowEditor.removeBranchingAppNodeAttributes(grid_id);
                }
                if(url) { // approval case
                    workflowEditor.removeApprovalAttributes(grid_id, data.hidden_stage.wf_node, data.hidden_stage.flow);
                }
                workflowEditor.deleteNode();
                postAjax(grid_id, {item: resp, token: token}, 'delete', data);
            }).catch(function() {
                outOfSync(translate('out_of_sync'));
            });
        }
        else {
            jQuery.ajax({
                url: url || createEsmUrl({action_name: 'delete_node'}),
                type: 'PUT',
                type: 'PUT',
                dataType: 'JSON',
                data: data,
                success: function(res){
                    if(res.status){
                        if(is_prev_node_app) { // app node case
                            workflowEditor.removeBranchingAppNodeAttributes(grid_id);
                        }
                        if(url) { // approval case
                            workflowEditor.removeApprovalAttributes(grid_id, data.hidden_stage.wf_node, data.hidden_stage.flow);
                        }
                        workflowLogger.invoke({action: workflowLogger.deleteNode, apiData: data});
                        workflowEditor.deleteNode();
                        postAjax(grid_id, res, 'delete', data);
                    }else{
                        outOfSync(res.errors);
                    }
                },
                error: function(){
                    outOfSync(translate('out_of_sync'));
                }
            });
        }
    }

    function getEventNode(target, callback){
        var node = target.parents('.node');
        if(window.IS_WORKFLOW_CLIENT_RENDER) {
            WorkflowLifecycleService.getEvent(workflow_module, workflow_id, node.attr('data-node-id')).then(function(resp) {
                callback(target, true, {item: resp});
            }).catch(function() {
                outOfSync(translate('out_of_sync'));
            });
        }
        else {
            WF_UTILS.allowNodeActions(false);
            jQuery.ajax({
                url: createEsmUrl({existing_paths: ['ws', workflowModal.workspace_data.current, 'admin', workflow_module+'_automators', workflow_id, 'node_info', '?']}).concat('wf_node='+ node.attr('data-wf_node')),
                type: 'GET',
                dataType: 'JSON',
                success: function(res){
                    callback(target, true, res);
                },
                error: function(){
                    outOfSync(translate('out_of_sync'));
                },
                complete: function(){
                    setTimeout(function(){
                        WF_UTILS.allowNodeActions(true);
                    },1500);
                }
            });
        }
    }

    function getDataSourceFromEditItem(editItem, choices) {
        if (!editItem || !editItem.name || !choices) return null;
        
        // Find the matching choice by field name
        for (var i = 0; i < choices.length; i++) {
            var choice = choices[i];
            if (choice.name === editItem.name && choice.field_options && choice.field_options.data_source) {
                return choice.field_options.data_source;
            }
        }
        return null;
    }

    function getConditionsArray(conditionData) {
        // Helper function to get conditions array regardless of 'any' or 'and' key
        if (!conditionData) return null;
        if (conditionData.any && Array.isArray(conditionData.any)) return conditionData.any;
        if (conditionData.and && Array.isArray(conditionData.and)) return conditionData.and;
        return null;
    }

    function secondaryConditionHasD42InventoryLookup(conditionData) {
        var conditions = getConditionsArray(conditionData);
        if (!conditions) return false;

        for (var i = 0; i < conditions.length; i++) {
            var condition = conditions[i];
            if (condition.subconditions) {

                for (var subconditionId in condition.subconditions) {
                    var subcondition = condition.subconditions[subconditionId];
                    if (subcondition.edit_data) {

                        for (var j = 0; j < subcondition.edit_data.length; j++) {
                            var editItem = subcondition.edit_data[j];
                            if (editItem.field_type === 'custom_lookup_bigint' || editItem.field_type === 'custom_multi_lookup') {
                                var dataSource = getDataSourceFromEditItem(editItem, subcondition.choices);
                                if (dataSource && D42_DATA_SOURCES.includes(dataSource.toString())) return true;
                            }
                        }
                    }
                }
            }
        }
        return false;
    }

    function populateD42LookupMetaData(conditionData, callback) {
        var conditions = getConditionsArray(conditionData);
        if (!conditions) {
            callback(conditionData);
            return;
        }

        var d42FieldsToProcess = [];
        var idsToFetch = {
            assets: [],
            devices: [],
            businessapps: [],
            resources: []
        };

        var conditionKey = conditionData.any ? 'any' : 'and';

        conditions.forEach(function(condition, conditionIndex) {
            if (condition.subconditions) {
                for (var subconditionId in condition.subconditions) {
                    var subcondition = condition.subconditions[subconditionId];
                    if (subcondition.edit_data) {
                        subcondition.edit_data.forEach(function(editItem, editIndex) {
                            if ((editItem.field_type === 'custom_lookup_bigint' || editItem.field_type === 'custom_multi_lookup') 
                                && (!editItem.meta_data || editItem.meta_data.length)) {
                                
                                var dataSource = getDataSourceFromEditItem(editItem, subcondition.choices);
                                if (dataSource && D42_DATA_SOURCES.includes(dataSource.toString())) {
                                    var fieldInfo = {
                                        conditionIndex: conditionIndex,
                                        subconditionId: subconditionId,
                                        editIndex: editIndex,
                                        editItem: editItem,
                                        dataSource: dataSource,
                                        conditionKey: conditionKey  // Store which key we're using
                                    };
                                    d42FieldsToProcess.push(fieldInfo);

                                    var d42Type = getD42TypeFromDataSource(dataSource);
                                    if (d42Type && editItem.value && Array.isArray(editItem.value)) {
                                        editItem.value.forEach(function(id) {
                                            if (id && idsToFetch[d42Type].indexOf(id) === -1) {
                                                idsToFetch[d42Type].push(id);
                                            }
                                        });
                                    }
                                }
                            }
                        });
                    }
                }
            }
        });

        if (d42FieldsToProcess.length) {
            callback(conditionData);
            return;
        }

        fetchD42CumulativeData(idsToFetch)
            .done(function(cumulativeResponse) {
                d42FieldsToProcess.forEach(function(fieldInfo) {
                    var d42Type = getD42TypeFromDataSource(fieldInfo.dataSource);
                    var metaData = [];

                    if (cumulativeResponse[d42Type] && fieldInfo.editItem.value && Array.isArray(fieldInfo.editItem.value)) {
                        fieldInfo.editItem.value.forEach(function(id) {
                            var item = cumulativeResponse[d42Type].find(function(item) {
                                var itemId = getItemId(item, d42Type);
                                return itemId && itemId.toString() === id.toString();
                            });
                            if (item) {
                                var itemName = item.name;
                                var itemId = isNaN(id) ? id : parseInt(id, 10);
                                metaData.push([itemId, itemName]);
                            }
                        });
                    }

                    var conditionsArray = conditionData[fieldInfo.conditionKey];
                    var condition = conditionsArray[fieldInfo.conditionIndex];
                    var subcondition = condition.subconditions[fieldInfo.subconditionId];
                    var editItem = subcondition.edit_data[fieldInfo.editIndex];
                    editItem.meta_data = metaData;
                });
            })
            .always(function() {
                callback(conditionData);
            });
    }

    function getD42TypeFromDataSource(dataSource) {
        return D42Util.DATA_SOURCE_ID_TO_KEY[dataSource.toString()] || null;
    }

    function getItemId(item, d42Type) {
        // Map each D42 type to its corresponding ID field
        var idFieldMapping = D42Util.SOURCE_ID_MAPPING;
        
        var idField = idFieldMapping[d42Type];
        return idField ? item[idField] : item.id; // fallback to 'id' if mapping not found
    }

    function fetchD42CumulativeData(idsToFetch) {
        // Configuration for D42 API endpoint
        var D42_API_CONFIG = {
            baseUrl: 'api/channel/itam/config-items',
            defaultParams: {
                filter: '',
                page: 1,
                per_page: 1000
            }
        };

        // Build query parameters for cumulative API call
        var queryParams = [];

        const entities = D42Util.INVENTORY_DATA_SOURCE_ENTITIES
        entities.forEach(entity => {
            if (idsToFetch[entity] && idsToFetch[entity].length) {
                queryParams.push(entity + '=' + idsToFetch[entity].join(','));
            }
        });

        // Add default parameters
        for (var param in D42_API_CONFIG.defaultParams) {
            queryParams.push(param + '=' + D42_API_CONFIG.defaultParams[param]);
        }

        var apiUrl = D42_API_CONFIG.baseUrl + '?' + queryParams.join('&');

        return jQuery.ajax({
            url: apiUrl,
            type: 'GET',
        }).then(function(response) {
            var transformedResponse = {
                assets: [],
                devices: [],
                businessapps: [],
                resources: []
            };

            // Handle the actual API response format
            if(response) {
                const entities = D42Util.INVENTORY_DATA_SOURCE_ENTITIES
                entities.forEach(entity => {
                    if (response[entity] && Array.isArray(response[entity])) {
                        transformedResponse[entity] = response[entity];
                    }
                });
            }

            return transformedResponse;
        });
    }

    function getNode(target, callback){
        var node = target.parents('.node');
        if(window.IS_WORKFLOW_CLIENT_RENDER) {

            if(window.isWaasBasedAssetWorkflow){
                var waasAssetApiService = new WaasAssetApiService(workflow_id, workflow_module);
                waasAssetApiService.getWaasAssetWorkflowNodeData(target, callback);
            } else{
                WorkflowLifecycleService.getNode(workflow_module, workflow_id, node.attr('data-node-id')).then(function(resp) {
                       callback(target, true, {item: resp});
                   }).catch(function(e) {
                       outOfSync(translate('out_of_sync'));
                   });
            }

        }
        else {
            WF_UTILS.allowNodeActions(false);
            jQuery.ajax({
                url: createEsmUrl({existing_paths: ['ws', workflowModal.workspace_data.current, 'admin', workflow_module+'_automators', workflow_id, 'node_info', '?']}).concat('stage_id='+ node.attr('data-stage_id') +'&wf_node='+ node.attr('data-wf_node')),
                type: 'GET',
                dataType: 'JSON',
                success: function(res){
                    if(node.attr('block-type') === 'CONDITION' && secondaryConditionHasD42InventoryLookup(res.item.data)) {
                        // Populate D42 inventory lookup meta_data before callback
                        populateD42LookupMetaData(res.item.data, function(enrichedData) {
                            res.item.data = enrichedData;
                            callback(target, true, res);
                        });
                    } else {
                        callback(target, true, res);
                    }
                },
                error: function(){
                    outOfSync(translate('out_of_sync'));
                },
                complete: function(){
                    setTimeout(function(){
                        WF_UTILS.allowNodeActions(true);
                    },1500);
                }
            });
        }
    }

    function getSubConditionData(target, callback, module){
        var modId, mod, modulePath;
        if (module === 'application_user') {
            modId = target.attr('id');
            mod = 'application';
            modulePath = 'application_user_automators';
        } else {
            modId = target.attr('name');
            mod = 'catalog_item';
            modulePath = 'ticket_automators'
        }
        

        jQuery.ajax({
            url: createEsmUrl({existing_paths: ['ws', workflowModal.workspace_data.current, 'admin',modulePath,'fetch_mod_custom_fields']}),
            data: { mod, mod_id: modId},
            success: function(res){
                const isValidResp = module === 'application_user' ? res.length > 0 : true;
                if(isValidResp){
                    subconditions_hash.set(modId, res);
                    callback(target);
                }
            }
        }); 
    }
    function getD42FieldUrlParam(type, value) {
        var fieldMap = {
            'physical_subtype': 'physicalsubtype',
            'physicalsubtype_id': 'physicalsubtype',
            'device_alias': 'alias',
            'associated_d42_resource_ids': "resource_name"
        };
        var field = fieldMap[type] || 'name';
        return `advanced=${field} contains+ ("${encodeURIComponent(value)}")`;
    }

    function autocompleteResults(value, dropdown, url, type, isSingleHandling, successCallback){
        var urlMap = {
            'associated_asset_ids': 'sSearch='+ value,
            'impacted_service_ids': 'sSearch='+ value,
            'alert_tags': 'context=tags&term=' + encodeURIComponent(value),
            'service_id': 'search=' + value,
            'generate_document': 'item_type=' + DOC_GEN_CONSTANTS.SERVICE_ITEM_TYPE.toString() + '&search_term=' + encodeURIComponent(value),
            'add_a_cc': 'include_rg=true&include_ag=true&q=' + encodeURIComponent(value),
        };
        
        // Add the parameter, checking if the URL already contains another param ("?" ex: url = /cmdb/items/itil_dialog_search?ci_type=27000310461)
        var separator = url.includes('?') ? '&' : '?';

        var isD42Field = WF_UTILS.isWaasAssetAutocompleteField(type) || D42WorkflowUtils.isAssociatedAssetAutocompleteField(type);
        // Handle D42 fields with special logic for physical_subtype
        if (isD42Field) {
            url = url.concat(separator + getD42FieldUrlParam(type, value));
        } else {
            url = url.concat(separator + (urlMap[type] || ('q=' + encodeURIComponent(value))));
        }
        
        if(type === 'integration_id') {
            url = url + '&workspace_id=[' + workflowModal.workspace_data.current + ']';
        }
        
        if(['contract', 'software_name', 'generate_document'].includes(type)) {
            url += '&workspace_id=' + workflowModal.workspace_data.current;
        }
     


        // render with msp client context
        var renderWithMspClientInfo = isMspModule && WORKFLOW_CONSTANTS.MSP.CLIENT_INFO_APPLICABLE_FIELDS.includes(type);

        if(renderWithMspClientInfo) {
          var isFieldBelongsToMultipleWorkspace = WORKFLOW_CONSTANTS.MSP.BELONGS_TO_WORKSPACE_FIELDS.includes(type);
          var excludeWorkspacesParams = WORKFLOW_CONSTANTS.MSP.EXCLUDE_WORKSPACES_PARAMS.includes(type);
          
          //include_workspace=true in case of msp mode account, only for the fields in not included in EXCLUDE_WORKSPACES_PARAMS field list
            if(!excludeWorkspacesParams) {
                url += '&include_workspaces=true';
            }
            // add belongs_to_workspace_id only for the workspace level
            if (workflowModal.workspace_data.current !== workflowModal.workspace_data.global) {
                var workspaceParamKey =  isFieldBelongsToMultipleWorkspace ? 'belongs_to_workspace_id': 'workspace_id';
                url += '&' + workspaceParamKey + '=' + workflowModal.workspace_data.current;
            }
        }
        
        // add workspace_status=active for the fields in CLIENT_ACTIVE_FILTER_FIELDS
        if(WORKFLOW_CONSTANTS.MSP.CLIENT_ACTIVE_FILTER_FIELDS.includes(type)) {
            url += '&state=active';
        }

       jQuery.ajax({
            url: url,
            type: 'GET',
            dataType: 'JSON',
            success: function(res){
                if (_.include([
                    'send_approval_mail', 'set_requester', 'set_request_for', 'add_a_cc',
                    'share_ticket_with', 'wf_department_head', 'wf_reporting_manager', 'reporting_manager_id'
                ], type)) {
                    var templateFn = renderWithMspClientInfo ?  function (data) {
                        return JST[WORKFLOW_CONSTANTS.TEMPLATE_PATH_LIST['dropdown_option_with_msp_client']]({ data: data });
                    } : null;
                    
                    updateDOMProps('autocomplete_req_search_dropdown', res, dropdown, templateFn);
                }
                else if(_.include(WORKFLOW_CONSTANTS.DROPDOWN_AUTOCOMPLETE_FIELDS, type)){
                    var results = res.results;
                    if(renderWithMspClientInfo && type === 'wf_requester_groups') {
                        // search response avialable as requester_groups
                        results = res.requester_groups;
                    }
                    
                    if(type === 'alert_tags' && res.results && res.results.length >= 0) {
                        results.unshift(value);
                    }
                    var customDropdownOptionTemplateFn = renderWithMspClientInfo ?  function (data) {
                        if(!data.name) {
                            // add the name attribute, as msp client dropdown depends on name
                            data['name'] = data.value;
                        }
                        return JST[WORKFLOW_CONSTANTS.TEMPLATE_PATH_LIST['dropdown_option_with_msp_client']]({ 
                            data: data,
                        });
                    } : null;

                    updateDOMProps(type, results, dropdown, customDropdownOptionTemplateFn);
                }
                else if(WF_UTILS.isServiceOrIntegration(type)){
                    var data = res[type.split('_')[0] + 's'];
                    var executeType = type;
                    if(isSingleHandling) {
                        executeType = 'autocomplete_dropdown';
                    }
                    if(type == 'service_id') {
                        data = _.map(data, function(service) {
                            return {
                                id: service.display_id,
                                value: service.name
                            };
                        });
                    }
                    updateDOMProps(executeType, data, dropdown);
                }
                else if(type === 'generate_document') {
                    updateDOMProps(type, res.items, dropdown);
                    successCallback(res.items);
                }
                else if(renderWithMspClientInfo && WORKFLOW_CONSTANTS.MSP.AUTOCOMPLETE_EMAIL_FIELDS.includes(type)) {
                    var customDropdownOptionTemplateFn = function (data) {
                        data['belongs_to_workspaces'] = data.workspaces;
                        data['name'] = data.value;
                        return JST[WORKFLOW_CONSTANTS.TEMPLATE_PATH_LIST['dropdown_option_with_msp_client']]({ 
                            data: data,
                            selectedOptionText: data.email,
                            selectedValue: data.email
                        });
                    };
                    updateDOMProps('autocomplete_dropdown', res.results, dropdown, customDropdownOptionTemplateFn);
                }
                else if(isD42Field){
                    
                    // Transform response format from {id, text, url} to {id, value}
                    var transformedResults = res.results.map(function(item) {
                        return {
                            id:  parseInt(item.id, 10),
                            value:  item.text 
                        };
                    });
                    updateDOMProps(type, transformedResults, dropdown);
                }
                else{
                    updateDOMProps('autocomplete_dropdown', res.results, dropdown);
                }
            }
        });
    }

    function readerFieldLookup(dropdown, search_term, search_url, field_name, field_type, bo_id) {
        var data = { q: search_term, sSearch: search_term, bo_id: bo_id };

        const isD42Field = window.isWaasAssetWorkflowEnabled && WORKFLOW_CONSTANTS.WAAS_ASSET_WF_AUTOCOMPLETE_FIELDS.includes(field_name);
        if (isD42Field) {
            var separator = search_url.includes('?') ? '&' : '?';
            search_url = search_url.concat(separator + getD42FieldUrlParam(field_name, search_term));
            data = {};
        }
        jQuery.ajax({
            url: search_url,
            type: 'GET',
            data: data,
            success: function(response){
                if(isD42Field) {
                    response.results = response.results.map(function(item) {
                        return {
                            id:  parseInt(item.id, 10),
                            value:  item.text 
                        };
                    })
                }
               updateDOMProps(field_type, response.results, dropdown);
            }
        });
    }

    function autocompleteLookup(value, dropdown, name, item_id, type, module_name, data_source, fieldData) {
        var data = { q: value, field_name: name, item_id: item_id, module: module_name, source: 'automator' };
        var currentWS = workflowModal.workspace_data.current;
        var globalWs = workflowModal.workspace_data.global;
        var isGlobalWorkspace = currentWS === globalWs;
        var renderWithMspClientInfo = false;

        if (isMspModule) {
          renderWithMspClientInfo = WORKFLOW_CONSTANTS.MSP.CLIENT_INFO_APPLICABLE_FIELDS.includes(data_source || type);
          data['include_workspace'] = true;
          if (!isGlobalWorkspace){
            if (_.include(WORKFLOW_CONSTANTS.MSP.LOOKUP_ATTRIBUTES_WITH_BELONGS_TO_QUERY_PARAM, data_source)) {
              data['belongs_to_workspace_id'] = currentWS;
            } else if (_.include(WORKFLOW_CONSTANTS.MSP.LOOKUP_ATTRIBUTES_WITH_WORKSPACE_MAPPING, data_source)) {
              data['workspace_id'] = currentWS;
            }
          }
        } else {
          data['workspace_id'] = currentWS;          
        }

        var customDropdownOptionTemplateFn = renderWithMspClientInfo ?  function (data) {
          if(!data.name) {
              // add the name attribute, as msp client dropdown depends on name
              data['name'] = data.value;
          }
          var additionalInfo = '';
          if (!data.email && data.workspace) {
            additionalInfo = escapeHtml(' (' + data.workspace.name + ')');
          }
          return JST[WORKFLOW_CONSTANTS.TEMPLATE_PATH_LIST['dropdown_option_with_msp_client']]({ 
            data: data,
            selectedOptionText: data.name + additionalInfo,
          });
        } : null;

        var url = '/lookup_choices';

        if(D42Util.INVENTORY_DATA_SOURCE_KEYS.includes(data_source)) {
            url = fieldData.field_options.link;

            data = {
                advanced: D42Util.buildD42Query(value, data_source, JSON.parse(fieldData.field_options.conditions).agent),
            }

            customDropdownOptionTemplateFn = function(data) {
                return escapeHtml(data.text);
            }
        }

        jQuery.ajax({
            url,
            type: 'GET',
            data: data,
            success: function(res){

               updateDOMProps(type, res.results, dropdown, customDropdownOptionTemplateFn, data_source);
            }
        });

    }

    function createEsmUrl(opts) {
        var paths;
        if(opts.existing_paths)
            paths = opts.existing_paths;
        else
            paths = ['ws', workflowModal.workspace_data.current, 'admin', workflow_module+'_automators', workflow_id, opts.action_name];
        return ItilUtil.createUrl.apply(this, paths);
    }

    function checkDeprecatedV1Endpoint(data, successCallback, errorCallback) {
        jQuery.ajax({
            url: "/admin/workflows/validate_v1_url",
            type: 'POST',
            data: data,
            dataType: 'JSON',
            async: false,
            success: function (res) {
                successCallback(res)
            },
            error: function(error){
                errorCallback(error)
            }
          });
    }

    function autoCompleteWithDefaultOptions() {
        var defaultOptionsMap = {};
        var debouncedAutoCompleteResults = _.debounce(autocompleteResults, 300);
        var prevValue = null;
        function autoComplete(value, dropdown, url, type) {
            if (value !== '' && prevValue === value) return;
            var successCallback = function(res) {
                if (value === '') {
                    defaultOptionsMap[type] = res;
                }
            }
            dropdown.html(jQuery('<p class="nope" />').text(translate('btn_searching')));
            var defaultOptions = defaultOptionsMap[type];
            if (value === '' && Array.isArray(defaultOptions)) {
                updateDOMProps(type, defaultOptions, dropdown);
            } else {
                debouncedAutoCompleteResults(value, dropdown, url, type, false, successCallback);
            }
            prevValue = value;
        }
        autoComplete.clear = function() {
            defaultOptionsMap = {};
            prevValue = null;
        }
        return autoComplete;
    }

    // Show warning message if requester private placeholders are used
    function showPrivatePlaceholderWarning() {
        if(workflowModal.showPrivatePlaceholderUsageWarning) {
            jQuery('.workflow-placeholder-info .x_close').click();
            jQuery('#private-placeholder-warning').show();
            WF_UTILS.closePopupIfOpen('.service-items-issues-modal', '.x_close');
            return true;
        }
        return false;
    }

    function createSubflowNode(data, grid_id, callback, action){
        jQuery.ajax({
            url: createEsmUrl({ action_name: window.SUBFLOW.DB_NAME.toLowerCase() }),
            type: 'PUT',
            dataType: 'JSON',
            data: data,
            success: function(res){
                if(res.status){
                    if (action === 'init-loop-canvas') {
                        callback(res.item, res.token);
                        return;
                    }
                    updateDOMProps('node', res.item, null);
                    updateNodeProperty(data.wf_node, grid_id);
                    postAjax(grid_id, res, 'update');
                    workflowLogger.invoke({action: workflowLogger.saveInsertNode , apiData: data});
                    callback(res.item);
                }else{
                    outOfSync(res.errors);
                }
            },
            error: function(){
                outOfSync(translate('out_of_sync'));
            }
        });
    }

    function getSubflowGrid(url, callback, opts) {
        opts = opts || {};
        return jQuery.ajax({
            url: url,
            type: 'GET',
            dataType: 'JSON',
            data: { load_workflow_filters: opts.loadWorkflowFilters !== false },
            success: function(res){
                callback(res);
            },
            error: function(err){
                toastr.error(err.errors);
            }
        });
    }

    function setWorkflowId(id) {
        workflow_id = id;
    }

    function getDocumentTemplateFields(templateId, callbacks) {
        privateApiAjax({
            url: API_V2_PATH + '/document_templates/' + templateId + '/fields',
            type: 'GET',
            success: callbacks.success,
            error: (e) => {
                ItilUtil.handleException({ error: e });
            },
            complete: callbacks.complete
        });
    }
    
    // WFAPIService : Public methods
    return {
        createEvent: createEvent,
        createNode: createNode,
        createSpecialNode : createSpecialNode,
        createSubflowNode: createSubflowNode,
        getSubflowGrid: getSubflowGrid,
        updateNodeType : updateNodeType,
        checkNodeType: checkNodeType,
        deleteEvent: deleteEvent,
        deleteNode: deleteNode,        
        getEventNode: getEventNode,
        getNode: getNode,
        outOfSync: outOfSync,
        getSubConditionData: getSubConditionData,
        autocompleteResults: autocompleteResults,
        autocompleteLookup: autocompleteLookup,
        readerFieldLookup: readerFieldLookup,
        checkDeprecatedV1Endpoint: checkDeprecatedV1Endpoint,
        autoCompleteWithDefaultOptions: autoCompleteWithDefaultOptions(),
        setWorkflowId: setWorkflowId,
        getDocumentTemplateFields: getDocumentTemplateFields
    };
}
