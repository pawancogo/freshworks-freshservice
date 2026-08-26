// Contains all the stage level context nodes related functions
// Ex: Reader/Orch/Parser Outputs and placeholders to conditions and actions
// Note: this.self in this file refers to WorkFlowFilter

var contextNodeService = (function($){
    var methods = {};
    var dropdownSources = ['ticket', 'problem', 'change', 'release'];

    // Builds a hash (object) that groups field names by their DOM type
    const generateDomTypeHash = function (data) {
        return data.reduce((acc, item) => {
            let domType = item.domtype;
            if (
                !item.visible || !domType
                || (item.source && !dropdownSources.includes(item.source))
            ) return acc;

            domType = domType.toUpperCase();
            // Treat DROPDOWN_BLANK same as DROPDOWN
            if (domType === 'DROPDOWN_BLANK') domType = 'DROPDOWN';

            if (!acc[domType]) acc[domType] = [];
            acc[domType].push(item.name);
            return acc;
        }, {});
    }

    //  Builds a hash (object) that groups field names by their source type
    const generateSourceHash = function (data, reader) {
        return data.reduce((acc, item) => {
            let source = item.source;
            let boID = item.bo_id;
            // skip items that are not visible or have no source
            if (!item.visible || !source) {
                // exception for "Record ID" and "Asset ID" fields from reader
                // consider these fields are self selection of the Reader
                if (reader && (item.name === "bo_display_id" || item.name === "display_id")) {
                    source = reader.source;
                    boID = reader.bo_id;
                }
                else return acc;
            }

            if (!acc[source]) acc[source] = [];

            if (source === "custom_object") {
                // check if this bo_id already exists in the list
                let existing = acc.custom_object.find(obj => obj.bo_id === boID);
                if (existing) {
                    existing.value.push(item.name);
                } else {
                    acc.custom_object.push({
                        bo_id: boID,
                        value: [item.name]
                    });
                }
            } else {
                // default case: group by source -> array of names
                acc[source].push(item.name);
            }

            return acc;
        }, {});
    }

    methods.getOutputParams = function(output, outputKeys, nested_key) {
        for (var key in output) {
            if(output[key].type == "object") {
                 if (nested_key !== ""){
                    nested_key = nested_key + "." + key;
                }else{
                    nested_key = key;
                }
                contextNodeService.getOutputParams(output[key].properties, outputKeys, nested_key);
                nested_key = nested_key.substr(0, nested_key.lastIndexOf("."));;
            }
            else {
               if (nested_key !== ""){
                    outputKeys[nested_key+"."+key] = output[key];
                }else{
                    outputKeys[key] = output[key];
                }
            }
        }
    }

    methods.getPreviousNode = function(currentNode, stageID, nodeIDs, node_type) {
        if(currentNode == undefined || currentNode.block_type == "EVENT") {
            return; // break condition
        } else {
            if(currentNode.block_type == node_type) {
                nodeIDs.push(currentNode.wf_node)
            }
            var id = currentNode.prev_connected_id;
            contextNodeService.getPreviousNode(workflowEditor.grid[id], stageID, nodeIDs, node_type);
        }
    }

    methods.getStageLevelNode = function(stageID, module, prevNode, node_type, currentNodeType) {
        var output = [],
            nodesfiltered = [],
            outputNodes = [];

        if (currentNodeType === 'output') {
            // For subflow output, exclude leaf nodes (specifically, webrequest, orchestration)
            outputNodes = _.filter(workflowEditor.nodes, function(node) {
                if (node.block_type !== node_type) return false;
                if (_.include(WORKFLOW_CONSTANTS.LEAF_NODES, node.block_type) && node.target == null) return false;
                return true;
            });
        } else if (currentNodeType === 'do-until') {
            outputNodes = _.filter(workflowEditor.nodes, function(node) {
                return node.block_type === node_type;
            });
        } else if (currentNodeType === 'for_loop') {
            outputNodes = [{
                id: 'C1R1',
                label: workflowModal.wfLoopConfig.data.name,
                label_id: workflowModal.wfLoopConfig.data.prefix,
                wf_node: workflowModal.wfLoopConfig.nodeMeta.wfNode
            }]
        } else {
            contextNodeService.getPreviousNode(prevNode, stageID, nodesfiltered, node_type);
            outputNodes = _.filter(workflowEditor.nodes, function(node) {
                return _.contains(nodesfiltered, node.wf_node);
            });
        }

        outputNodes.each(function(node) {
            var nodeOutput = { 'label': node.label, 'label_id': node.label_id, 'id': node.id },
                outputKeys = {};
            if (node_type === 'ORCHESTRATION') {
                var cachedApp = _.find(workflowModal.orch_apps, function(app) { return app.name === node.app_name; }),
                    action = cachedApp ? cachedApp["actions"][node.actionType] : null;
                if (action) {
                    var outputParams = action.response.properties.output.properties;
                    contextNodeService.getOutputParams(outputParams, outputKeys, "");
                }
                nodeOutput["appName"] = node.app_name;
                nodeOutput["output"] = outputKeys;
            } else if (node_type === 'PARSER') {
                nodeOutput["output_data"] = node.output_data;
            } else if (node_type === 'EXPRESSION'){
                nodeOutput["output_type"] = node.output_type;
            } else if (node_type === window.SUBFLOW.NODES[0]){
                nodeOutput.label = translate('input_placeholder');
                nodeOutput["wf_node"] = node.wf_node;
                nodeOutput["input_data"] = node.input_data;
            } else if (node_type === window.SUBFLOW.NODE_TYPE){
                nodeOutput["wf_node"] = node.wf_node;
                nodeOutput["output_data"] = node.output_data;
            } else if (node_type === window.LOOP.NODE_NAMES.LOOP_BLOCK){
                nodeOutput["wf_node"] = node.wf_node;
            }
            output.push(nodeOutput);
        });
        return output;
    }

    methods.getParent = function(row_data, parents) {
        if(row_data){
            parents.push(row_data.key);
            contextNodeService.getParent(row_data.parent, parents);
        }
    }

    methods.transformParserOutput = function(data, count, parent, transformed_hash) {
        var parents = [],
            toggle_icon_class = data['c'].length > 0 ? 'class="toggle-parser ficon-arrow-right"' : 'class="empty-icon pl5"',
            child = data['c'].length > 0 ? true : false;
        
        var row_data = {
                    key: data.n,
                    type: WORKFLOW_CONSTANTS.PARSER_DATA_TYPES[data.t],
                    path_expression: data.p,
                    indent_value: count,
                    parent: parent,
                    child: child,
                    indent: '<span style="margin-left:' + (count) * 20 + 'px" ' + toggle_icon_class + '></span>'
                };
        contextNodeService.getParent(row_data.parent, parents);
        row_data['parser_hierarchy'] = parents.length > 0 ? parents.reverse().join('.') + '.' + data.n : data.n;
        transformed_hash.push(row_data);
        count = count + 1;  
        data["c"].each(function (child){
            contextNodeService.transformParserOutput(child, count, row_data,transformed_hash);
        });
    }

    // Populate parser/orchestration data in condition, action, reader nodes
    methods.dropdownItems = function(stageID, module, prevNode, node_type, currentNodeType) {
        var self = this,
            node_obj = [],
            nodesfiltered = [],
            outputNodes = [],
            id = prevNode.attr('id'),
            currentNodeID = prevNode.data('wf_node'),
            currentNode = workflowEditor.grid[id],
            store_type = WORKFLOW_CONSTANTS.STORE_TYPES[node_type], // STORE_TYPES can be current_readers, current_orchs, current_parser
            reader_type = WORKFLOW_CONSTANTS.READER_TYPES[node_type]; // READER_TYPES can be orch_reader_options, parser_reader_options which is used in reader filters

        contextNodeService.getPreviousNode(currentNode, stageID, nodesfiltered, node_type.toUpperCase());

        workflowModal.store[store_type] = {};

        if (node_type === window.SUBFLOW.NODE_NAMES.INPUT) {
            workflowModal.wfSubflowConfig.setContextStoreData(node_obj, workflowModal.store[store_type]);
        } else {
            if (currentNodeType === 'do-until') {
                outputNodes = _.filter(workflowEditor.nodes, function(node) {
                    return node.block_type === node_type.toUpperCase();
                });
            } else {
                outputNodes = _.filter(workflowEditor.nodes, function(node) {
                    var ignoreCurrentNodeForSubflow = (node_type != window.SUBFLOW.NAME || node.wf_node != currentNodeID)
                    return _.contains(nodesfiltered, node.wf_node) && ignoreCurrentNodeForSubflow;
                });
            }

            if (window.isLoop) {
                if (node_type === window.LOOP.NODE_NAMES.LOOP_BLOCK) {
                    outputNodes = [{
                        id: 'C1R1',
                        label: workflowModal.wfLoopConfig.data.name,
                        label_id: workflowModal.wfLoopConfig.data.prefix,
                        wf_node: workflowModal.wfLoopConfig.nodeMeta.wfNode
                    }];
                } else if ((workflowModal.wfLoopConfig.previousNodes[node_type] || []).length) {
                    outputNodes = workflowModal.wfLoopConfig.previousNodes[node_type].concat(outputNodes);
                }
            }
        }

        outputNodes.each(function(node) {
            var nodeOutput = {},
                outputKeys = {},
                output_order = [],
                output_row = {},
                dom_type = '',
                choices = [],
                boolean_choices = [],
                transformed_hash = [];

            if (node_type === 'orchestration') {
                var cachedApp = _.find(workflowModal.orch_apps, function(app) { return app.name === node.app_name; }),
                    action = cachedApp ? cachedApp["actions"][node.actionType] : null;
                if (action) {
                    var outputParams = action.response.properties.output.properties;

                    contextNodeService.getOutputParams(outputParams, outputKeys, "");
                }
                jQuery.each(outputKeys, function(key, value) {
                    if (key === 'meta') {
                        jQuery.each(outputKeys.meta, function(meta_key, meta_val) {
                            if (meta_val.type === 'string') {
                                choices.push({
                                    domtype: "text",
                                    id: meta_key,
                                    name: 'meta.' + meta_key,
                                    value: meta_key,
                                    operatortype: "text"
                                });
                            }
                        });
                    } else {
                        choices.push({
                            domtype: key === "meta.status_code" ? "number" : "text",
                            id: key,
                            name: key,
                            value: key,
                            operatortype: key === "meta.status_code" ? "numeric" : "text"
                        });
                    }
                });
            } else if (node_type === 'parser') {
                node.output_data.each(function(node) {
                   contextNodeService.transformParserOutput(node, 0, false, transformed_hash);
                });
                
                transformed_hash.each(function(output_row) {
                        if(output_row.type == 'number'){
                              dom_type = 'number';
                        }
                        else if(output_row.type == 'boolean'){ // Required for boolean parser output to populate true/false
                            dom_type = 'choicelist'; 
                            boolean_choices = [['true', 'True'], ['false','False']];
                        }else{
                           dom_type = 'text';
                        }

                        choices.push({
                            domtype: dom_type,
                            id: output_row.key,
                            name: output_row.parser_hierarchy,
                            value: output_row.key,
                            operatortype: dom_type,
                            indent: output_row.indent_value,
                            child: output_row.child,
                            type: output_row.type
                        });

                        if(output_row.type == 'boolean'){
                            choices.last().choices = boolean_choices;
                            choices.last().node_type = node_type;
                        }
                });
            } else if (node_type === 'webrequest'){
                jQuery.each(WORKFLOW_CONSTANTS.WEB_REQUEST_OUTPUT, function(i, value){
                    choices.push({
                        domtype: value === "status_code" ? "number" : "text",
                        id: value,
                        name: value,
                        value: I18n.t('js_translations.wf_webrequest.'+value),
                        operatortype: value === "status_code" ? "numeric" : "text"
                    });
                });
            } else if (node_type === 'expression'){
                var value = WORKFLOW_CONSTANTS.EXPR_OUTPUT[0],
                    dom_type = WORKFLOW_CONSTANTS.EXPR_OUTPUT_TYPES[node.output_type];
                dom_type = {string: 'text', boolean: 'choicelist'}[dom_type] || dom_type;
                var operatortype = (dom_type == 'number') ? 'numeric' : dom_type;
                choices.push({
                    domtype: dom_type,
                    id: value,
                    name: value,
                    value: I18n.t('js_translations.wf_expression.test_result'),
                    operatortype: operatortype
                });

                if(node.output_type == '3'){
                    choices.last().choices = [['true', 'True'], ['false','False']];
                }
            } else if (node_type === window.SUBFLOW.NAME){
                choices = window.SubflowUtils.createDropdownChoices(node, 'output_data');
            } else if (node_type === window.LOOP.NODE_NAMES.LOOP_BLOCK) {
                jQuery.extend(true, [], workflowModal.wfLoopConfig.nodeMeta.fields).each((field) => {
                    if (field.visible !== false) {
                        switch(true) {
                            case (field.operatortype === 'reader'):
                                field['is_non_reader'] = true;
                                choices.push(field);
                                break;

                            case (Boolean(field.domtype)):
                                choices.push(field);
                                break;
                        }
                    }
                });
            }
            workflowModal.store[store_type][node.wf_node] = {
                "options": choices,
                "hash": self.addToHash(choices)
            };

            var prefix_id = WF_UTILS.getPrefixLabel(node_type, node.label_id);

            node_obj.push({
                'id': prefix_id,
                'name': prefix_id + ' - ' + node.label,
                'label': prefix_id + ' - ' + node.label,
                'multilevel': true,
                'type': node_type,
                'node_id': node.wf_node,
                'choices': choices
            });
        });

        if (node_type == window.LOOP.NODE_NAMES.LOOP_BLOCK) {
            return node_obj;
        }

        var readerChoices = [];
        var isSubflowNode = (node_type == window.SUBFLOW.NAME || node_type == window.SUBFLOW.NODE_NAMES.INPUT);

        // For Reader RHS dropdown choices
        $.each(node_obj, function(key, item) {
            var child_choices_obj = {},
                child_choice_arr = [];
            
            $.each(item.choices, function() {
                child_choices_obj[this.name] = node_type === 'parser' ? this : this.value;
                child_choice_arr.push(this.name);
            });

            var choice = {
                'id': item.id,
                'label': item.label,
                'name': item.name,
                'choices': child_choices_obj,
                'domtype': child_choice_arr,
                'type': node_type
            };

            // For Subflow nodes, build additional metadata for the choices, to allow filtering
            if (isSubflowNode) {
                // 1) domtype → groups choices by their DOM type (e.g., AUTO_COMPLETE, DROPDOWN, NESTED_FIELD etc.)
                choice['domtype'] = generateDomTypeHash(item.choices);
                // 2) source → groups choices by their source (e.g., agent, requester, asset, custom_object etc.)
                choice['source'] = generateSourceHash(item.choices);
                // - For example usage, refer the methods "processDropdownField" and "processStandardObjectField" from "subflow-field-processor.js"
            }

            readerChoices.push(choice);
        });

        workflowModal.store[reader_type] = readerChoices;

        if (isSubflowNode) {
            // The sections below add Subflow/Input Data entries to action fields of types 'custom_text', 'custom_paragraph', and 'custom_date'.
            // For subflows, the text field is added in the displayStageLevelSubflows() function.
            // Subflows do not support paragraph or date fields, so those are ignored.
            return node_obj;
        }

        var current_action = [],
            actionsChoices = [],
            pristine_action = {};

        if(node_type == 'parser' && workflowPristineData.associated_actions){
            if(self.module == 'task'){
                WORKFLOW_CONSTANTS.ACTION_ASSOCIATIONS['task'] = 'parent_' + workflowPristineData.task_parent_entity
            }
            // As parser action choices are concatenated after orch node when BO is not enabled, workflowModal.store.action contains the appended data from orch.
            pristine_action = workflowModal.store.action[self.module]['options'].concat(workflowModal.store.action[WORKFLOW_CONSTANTS.ACTION_ASSOCIATIONS[self.module]]['options'] || []);
        }
        else if(node_type == 'parser' && self.module === 'asset'){
            // Same reason as above. As Asset module doesn't have associated actions we are appending only the module actions.
            pristine_action = workflowModal.store.action[self.module]['options'];
        }
        else{
            // Contains actions_list concating with action.choices itself as BO is enabled and have action choices of its own.
            pristine_action = workflowPristineData.actions.concat(workflowPristineData.associated_actions || []); 
        }
        
        $.each(workflowModal.store.action, function(key, value) {
            current_action = $.merge(current_action, value.options)
        });

        // For action RHS dropdown choices
        $.each(node_obj, function(key, item) {
            var choice = [];
            choice.push(item.id, item.label, 'multilevel', item.choices, { node_id: item.node_id, node_type: WF_UTILS.getFieldType(item.node_id) });
            actionsChoices.push(choice);
        });

        $.each(current_action, function(key, action) {
            if (action.choices && pristine_action[key] && self.module !== "alert" && (action.field_type === 'custom_text' || action.field_type === 'custom_paragraph' || (action.field_type == 'custom_date'))) {
                if (!workflowPristineData.lookup_feature)
                    action.choices = pristine_action[key].choices.concat(actionsChoices);
                else
                    action.choices = actionsChoices.concat(action.choices);
            }
        });

        return node_obj;
    }

    // Add Stages to the Reader data
    methods.addStageToReaders = function(nodes) {
        $.each(nodes, function(key, reader) {
            var node = WF_UTILS.findNode("wf_node", reader.node_id);
            reader["multiRecord"] = node.return_type == 2;
            reader["stage_id"] = node.stage_id;
        });
    }

    methods.fetchReadersForNode = function(stageID, $node) {
        var readers = [];
        var id = $node.attr('id'),
            nodeID = $node.data('wf_node'),
            isLoopNode = $node.attr('block-type') === window.LOOP.NODE_TYPE,
            readerIDs = [];

        var currentNode = workflowEditor.grid[id];
        contextNodeService.getPreviousNode(currentNode, stageID, readerIDs, 'READER');

        readers = _.filter(workflowEditor.readerNodes, function(reader) {
            const isValid = _.contains(readerIDs, reader.node_id);
            if (!isValid) return false;

            if (isLoopNode) {
                // multiRecord is valid only for LOOP_BLOCK node (for each config)
                if (reader.multiRecord) {
                    return true;
                }
                workflowModal.wfLoopConfig.previousNodes.reader.push(reader);
                return false;
            }

            return !reader.multiRecord;
        });

        return readers;
    }

    methods.fetchSubflowsForNode = function(stageID, $node) {
        var gridID = $node.attr('id'), subflowIDs = [];
        var currentNode = workflowEditor.grid[gridID];
        contextNodeService.getPreviousNode(currentNode, stageID, subflowIDs, window.SUBFLOW.NODE_TYPE);
        return subflowIDs;
    }

    methods.displayStageLevelSubflows = function(stageID, $node, currentNodeType) {
        var current_action = [],
            subflows = [];
        var associatedActions = workflowPristineData.associated_actions || [];
        var pristine_action = workflowPristineData.actions.concat(associatedActions);

        $.each(workflowModal.store.action, function(key, value) {
            current_action = current_action.concat(value.options)
        });

        if (isSubflow) {
            workflowModal.wfSubflowConfig.setContextStoreData(subflows);
        } else {
            var subflowIDs = contextNodeService.fetchSubflowsForNode(stageID, $node);
            workflowModal.wfSubflowNode.setContextStoreData(subflows, subflowIDs, currentNodeType);
        }

        $.each(current_action, function(key, action) {
            var subflowChoices = [];
            if(action.choices && pristine_action[key] && action.domtype != 'nested_field' &&
                action.domtype != 'fr_task' && action.domtype != 'fr_project') {
                $.each(subflows, function(key, subflow) {
                    var choice = [],
                        subflow_fields = subflow.choices;
                    
                    var fields = contextNodeService.filterReaderFieldsOnTypes(subflow_fields, action);
                    if(fields.length) {
                        choice.push(subflow.id, subflow.label, 'multilevel', fields, {node_id: subflow.node_id});
                        subflowChoices.push(choice);
                    }
                })
                action.choices = subflowChoices.concat(action.choices)
            }
        });
    }

    methods.displayStageLevelReaders = function(stageID, wfModule, $node, currentNodeType) {
        workflowModal.store.multilevel_conditions = [];
        workflowModal.store.current_orch_server = {};
        workflowModal.store.multilevel_conditions_date = [];

        if (!business_object_enabled){
            return;
        }
        var self = this.self; // assigned from WorkflowFilter
        // Populate the Action Object with the stage based reader data
        // Collect all the actions in the store
        var current_action = [],
            readers = [],
            readerChoices = [];

        workflowModal.store.current_readers = {};

        // Multilevel condition group for all automators
        var associatedActions = [];
        if(window.IS_WORKFLOW_CLIENT_RENDER) {
            associatedActions = contextNodeService.flattenAssociatedActions(workflowPristineData.associated_actions);
        } else {
            associatedActions = workflowPristineData.associated_actions || [];
        }
        
        var pristine_action = workflowPristineData.actions.concat(associatedActions);

        $.each(workflowModal.store.action, function(key, value) {
            current_action = current_action.concat(value.options)
        });

        if (_.include(['output', 'do-until'], currentNodeType)) {
            readers = workflowEditor.readerNodes || [];
        } else {
            readers = $node ?
                    contextNodeService.fetchReadersForNode(stageID, $node) :
                    _.filter(workflowEditor.readerNodes, function(reader) { return reader.stage_id == stageID })
        }

        // include parent to loop canvas
        if (window.isLoop) {
            readers = workflowModal.wfLoopConfig.previousNodes.reader.concat(readers);
        }

        // Iterate the reader data for a given stage
        $.each(readers, function(key, reader) {
            var choice = [];
            choice.push(reader.id, reader.label, 'multilevel', reader.fields, {node_id: reader.wf_node});
            readerChoices.push(choice);
        });

        $.each(current_action, function(key, action) {
            var readerChoices = [];
            if(action.choices && pristine_action[key] && action.domtype != 'nested_field' &&
                action.domtype != 'fr_task' && action.domtype != 'fr_project') {
                $.each(readers, function(key, reader) {
                    var choice = [],
                    fields = contextNodeService.filterReaderFieldsOnTypes(reader.fields, action);
                    if(fields.length) {
                        choice.push(reader.id, reader.label, 'multilevel', fields, {node_id: reader.node_id});
                        readerChoices.push(choice);
                    }
                })
                action.choices = readerChoices.concat(pristine_action[key].choices)
            }
        });

        var readerOpts = [];
        $.each(readers, function(key, reader) {
            var fields = _.filter(reader.fields, function(field) { return field.field_type === 'text' && field.visible });
            if(fields.length) {
                readerOpts.push({
                    'id': reader.id,
                    'name': reader.label,
                    'value': reader.label,
                    'group': 'multilevel',
                    'type': 'multilevel',
                    'fields': fields
                });
            }
        })
        var orch_reader_opts = readerOpts;
        workflowModal.store.current_orch_server['choices'] = orch_reader_opts;

        var reader_reader_options = [],
            current_node_id = +$('.node.open').attr('data-wf_node'),
            is_new_node = $node && $node.attr('data-new') === 'true';
        // Populate Condition Data
        $.each(readers, function(index, reader) {
            var choices = _.filter(reader.fields, function(field) { return field.visible || field.name === "bo_display_id" });
            var choices_date = _.filter(choices, function(field) { return field.visible && (field.field_type === 'custom_date' || field.field_type == 'custom_date_time')})
            choices.push(WORKFLOW_CONSTANTS.READER_RECORD) 
            var field = [{
                'id': reader.id,
                'name': reader.label,
                'label': reader.label,
                'choices': choices,
                'multilevel': true,
                'type': 'reader',
                'node_id': reader.node_id
            }];

            var field_date = [{
                'id': reader.id,
                'name': reader.label,
                'label': reader.label,
                'choices': choices_date,
                'multilevel': true,
                'type': 'reader',
                'node_id': reader.node_id
            }];

            // allow reader object for new node case and exclude current node object
            if(is_new_node || reader.node_id !== current_node_id){
                var child_choices_obj = {};
                $.each(choices, function() {
                    child_choices_obj[this.name] = this.value;
                });

                var reader_field = {
                    'id': reader.id,
                    'name': reader.label,
                    'label': reader.label,
                    'choices': child_choices_obj,
                    'multilevel': true,
                    'type': 'reader',
                    // domtype and source are added to organize choices into groups
                    // These groupings are later used to filter and resolve reader choices
                    // - For example usage, refer the methods "processDropdownField" and "processStandardObjectField" from "subflow-field-processor.js"
                    'domtype': generateDomTypeHash(choices),
                    'source': generateSourceHash(choices, reader)
                };
                reader_reader_options.push(reader_field);
            }

            workflowModal.store.current_readers[reader.node_id] = {
                options: choices,
                hash: self.addToHash(choices)
            };
            workflowModal.store.multilevel_conditions = $.merge(workflowModal.store.multilevel_conditions, field);
            workflowModal.store.multilevel_conditions_date = $.merge(workflowModal.store.multilevel_conditions_date, field_date);
        });

        workflowModal.store.reader_reader_options = reader_reader_options;
        // Populate Placeholder Data
        workflowModal.placeholders[wfModule]['readers'] = contextNodeService.getReaderPlaceholders(readers);
        if(wfModule === 'ticket' && (workflowModal.employee_onboarding_enabled || workflowModal.employee_offboarding_enabled)){
            workflowModal.placeholders['associated_predecessor_tickets']['readers'] = workflowModal.placeholders[wfModule]['readers'];
            workflowModal.placeholders['associated_successor_tickets']['readers'] = workflowModal.placeholders[wfModule]['readers'];
        }
    }

    // Populate parser/orchestration node data in placeholders
    methods.contextPlaceholders = function(stageID, module, prevNode, node_type, currentNodeType) {
        var nodeOutput = contextNodeService.getStageLevelNode(stageID, module, prevNode, node_type.toUpperCase(), currentNodeType),
            placeholder_type = WORKFLOW_CONSTANTS.PLACEHOLDER_TYPES[node_type],
            node_placeholders = [];// placeholder types can be orchestration_placeholder, parser_placeholder

        if (window.isLoop && (workflowModal.wfLoopConfig.previousNodes[node_type] || []).length) {
            nodeOutput = workflowModal.wfLoopConfig.previousNodes[node_type].concat(nodeOutput);
        }

        nodeOutput.each(function(node) {
            var label_id = WF_UTILS.getPrefixLabel(node_type, node.label_id),
                node_name = label_id + ' - ' + node.label, transformed_hash = [];
            var placeholders = [label_id, node_name, node.id];
            if (node_type === 'orchestration') {
                 placeholders[4] = {nested: []};
                jQuery.each(node.output, function(key, output) {
                    var pl_label = "{{" + label_id + "." + key + "}}",
                        field_placeholder = [pl_label, key, key, key];
                    placeholders[4]["nested"].push(field_placeholder);
                });
            } else if (node_type === 'parser') {
                node.output_data.each(function(node) {
                   contextNodeService.transformParserOutput(node, 0, false, transformed_hash);
                });
                placeholders.push(transformed_hash);
                placeholders.push(node.output_order);
            } else if (node_type == 'webrequest'){
                placeholders[4] = {nested: []};
                jQuery.each(WORKFLOW_CONSTANTS.WEB_REQUEST_OUTPUT, function(key, output) {
                    var pl_label = "{{" + label_id + "." + output + "}}",
                        field_placeholder = [pl_label, output, output, output];
                    placeholders[4]["nested"].push(field_placeholder);
                });
            } else if (node_type == 'expression'){
                placeholders[4] = {nested: []};
                var output = WORKFLOW_CONSTANTS.EXPR_OUTPUT[0];
                var pl_label = "{{" + label_id + "." + output + "}}",
                        field_placeholder = [pl_label, output, output, output];
                    placeholders[4]["nested"].push(field_placeholder);
            } else if (node_type == window.SUBFLOW.NODE_NAMES.INPUT) {
                workflowModal.wfSubflowConfig.setPlaceholderData(node_placeholders, node);
            } else if (node_type == window.SUBFLOW.NAME) {
                workflowModal.wfSubflowNode.setPlaceholderData(placeholders, node, label_id);
            } else if (node_type == window.LOOP.NODE_NAMES.LOOP_BLOCK) {
                placeholders[4] = {nested: []};
                jQuery.extend(true, [], workflowModal.wfLoopConfig.nodeMeta.fields).each((field) => {
                    if (!field.placeholder_name) return;

                    let placeholderKey = null;
                    if (field.operator_type === window.LOOP.NODE_NAMES.LOOP_BLOCK) {
                        placeholderKey = `{{${label_id}.[${label_id}.counter].${field.placeholder_name}}}`;
                    } else if (field.visible !== false) {
                        placeholderKey = `{{${label_id}.${field.placeholder_name}}}`;
                    }

                    if (placeholderKey) {
                        placeholders[4].nested.push([
                            placeholderKey,
                            field.placeholder_value,
                            "",
                            field.placeholder_name
                        ]);
                    }
                });
            }

            if (node_type != window.SUBFLOW.NODE_NAMES.INPUT) {
                node_placeholders.push(placeholders);
            }
        });
        workflowModal.placeholders[module][placeholder_type] = node_placeholders;
        if(module === 'ticket' && workflowModal.employee_onboarding_enabled){
            workflowModal.placeholders['associated_predecessor_tickets'][placeholder_type] = node_placeholders;
            workflowModal.placeholders['associated_successor_tickets'][placeholder_type] = node_placeholders;
        }
    }

    methods.getSubflowHash = function(wf_node, subflow_id){
        var liveStoreObj = this.self; // assigned from WorkflowFilter
        var paths = ESM_UTILS.workspacePathArray(['admin', workflow_module+'_automators','nodes_data'], liveStoreObj);
        jQuery.ajax({
            url: ItilUtil.createUrl.apply(this, paths),
            type: 'GET',
            data: {
                'id': subflow_id,
                'subflow_fields': window.isSubflow ? 'input' : 'output'
            },
            success: function(res){
                workflowEditor.subflowHash[wf_node] = res;
            }
        });
    }

    methods.populateSubflowHash = function(){
        if (!window.loopNodeEnabled) return;
        let subflowNodes = [];

        if (!window.isSubflow) {
            subflowNodes = workflowEditor.nodes.filter(node => node.block_type == "SUBFLOW");
        } else {
            const currentSubflow = workflowEditor.nodes.find(node => node.block_type == "INPUT");
            subflowNodes.push({
                wf_node: currentSubflow.wf_node,
                subflow_id: workflow_id
            });
        }

        for (var i = 0; i < subflowNodes.length; i++) {
            const node = subflowNodes[i];
            contextNodeService.getSubflowHash(node.wf_node, node.subflow_id);
        }
    }

    methods.updateReaderPlaceholders = function(module_name, workflow_id, isPageLoad){
        if (!business_object_enabled){
            return;
        }
        var self = this.self; // assigned from WorkflowFilter
        var liveStoreObj = isPageLoad ? self : workflowModal;
        if(isPageLoad && window.isSideLoadStoreEnabled && window.isSideLoadReaderStoreEnabled){
            setTimeout(function(){
                contextNodeService.constructReaderPlaceholders(workflowPristineData.reader_fields_data, module_name, self, liveStoreObj);
            }); // using timeout to delay execution until "workflowModal" gets constructed
        }
        else{
            if(window.IS_WORKFLOW_CLIENT_RENDER) {
                WorkflowLifecycleService.getNodesData(module_name, workflow_id).then(function(res) {
                    contextNodeService.constructReaderPlaceholders(res, module_name, self, liveStoreObj);
                });
            } else {
                var paths = ESM_UTILS.workspacePathArray(['admin', module_name+'_automators','nodes_data'], liveStoreObj);
                jQuery.ajax({
                    url: ItilUtil.createUrl.apply(this, paths),
                    type: 'GET',
                    data: {
                        'id': workflow_id
                    },
                    success: function(res){
                        contextNodeService.constructReaderPlaceholders(res, module_name, self, liveStoreObj);
                    }
                });
            }
        }
    }

    methods.constructReaderPlaceholders = function(res, module_name, self, liveStoreObj){
        var stage_id = workflowEditor.wf_node_count['EVENT'];
        var value = workflowEditor.nodes.filter(function(node){
            return node.block_type == 'READER' && node.stage_id == stage_id;
         }).map(function (r_n) {
            return r_n.wf_node;
        });
        workflowEditor.readerNodes = res.readers;
        if(jQuery.isEmptyObject(res)){
            liveStoreObj.placeholders[module_name]['readers'] =  res;
        }else{
            contextNodeService.addStageToReaders(workflowEditor.readerNodes);
        }
        contextNodeService.displayStageLevelReaders(stage_id, module_name);
        
        if(self.orchestration_feature){
            contextNodeService.contextPlaceholders(stage_id, module_name, null, 'orchestration');
        }
        contextNodeService.contextPlaceholders(stage_id, module_name, null, 'parser');
        contextNodeService.contextPlaceholders(stage_id, module_name, null, 'webrequest');
        contextNodeService.contextPlaceholders(stage_id, module_name, null, 'expression');
        if (window.subflowEnabled) {
            if (window.isSubflow) {
                contextNodeService.contextPlaceholders(stage_id, module_name, null, window.SUBFLOW.NODE_NAMES.INPUT);
            } else {
                contextNodeService.contextPlaceholders(stage_id, module_name, null, window.SUBFLOW.NAME);
            }
        }
        if (window.isLoop && workflowModal.wfLoopConfig.data.type === 'for-each') {
            contextNodeService.contextPlaceholders(stage_id, module_name, null, 'loop_block', 'for_loop');
        }
    }

    methods.getReaderPlaceholders = function(data){
        var placeholders = [], reader_label = [];
        var $node = $('.node.open'),
            current_node_id = +$node.attr('data-wf_node'),
            is_edit_node = $node.attr('data-new') !== 'true';
        
        data.forEach(function(data_info){
            if(is_edit_node && data_info.node_id === current_node_id){
                return false;
            }
            reader_label[0] = data_info["node_id"] , reader_label[1] = data_info["label"], reader_label[2]  = '';
            reader_label[3] = data_info["id"];
            reader_label[4] = {};
            reader_label[4]["nested"] = [];
            data_info["fields"].forEach(function(field){
                var field_placeholder = ["{{" + data_info["id"] + "." + field["placeholder_name"] + "}}", field["placeholder_value"], field["placeholder_value"], field["placeholder_name"]];
                if (field.data_before_enhancements !== undefined) {
                    if(window.isWFTimezoneUIRepresentationEnabled && field.data_before_enhancements.field_type === "date_time"){
                        field_placeholder = ["{{" + data_info["id"] + "." + field["placeholder_name"] + "}}", field["placeholder_value"], I18n.t('js_translations.filter_component.placeholders.date_field_info'), field["placeholder_name"]];
                    }
                }
                if(field.field_type == 'date' || field.field_type == 'date_time')
                    field_placeholder[4] = {nested:  [["{{"+data_info["id"]+"."+field["placeholder_name"]+"_iso}}", field["placeholder_value"]+" ISO", field["placeholder_value"]+" ISO", field["placeholder_name"]]]}
                reader_label[4]["nested"].push(field_placeholder);
            }
            );
            placeholders.push(reader_label.slice());
        });
        return placeholders
    }

    methods.filterReaderFieldsOnTypes = function(choices, data) {
        var chList = [],
            textFields = ['text', 'paragraph'],
            nestedFields = ['nested_field'],
            departFields = ['department'],
            self = this.self,
            fieldTypeMapping = {
                'department_id': ['department'],
                'send_email_to_agent': ['agent'],
                'send_email_to_group': ['group'],
                'send_email_to': ['agent', 'requester', 'group'],
                'add_note': ['agent'],
                'send_approval_mail': ['agent', 'requester'],
                'set_requester': ['requester', 'agent'],
                'set_request_for': ['requester', 'agent'],
                'add_a_cc': ['agent', 'requester', 'group'],
                'group_id': ['group'],
                'owner_id': ['agent'],
                'responder_id': ['agent'],
                'add_watcher': ['agent'],
                'add_responder_group': ['group']
            };
        // cab is applicable only for changes.
        if(workflow_module == 'change'){
            fieldTypeMapping['send_approval_mail'].push('cab');
            fieldTypeMapping['send_email_to'].push('cab');
        }

        if(data) {
            chList = _.filter(choices, function(choice) {
                var type = choice.field_type;

                if(choice.visible) {
                    if (choice.is_enhanced_reader_field && choice.data_before_enhancements) {
                        type = choice.data_before_enhancements.field_type;
                    }

                    type = type && type.replace(/[_]/g, '').toLowerCase();

                    var fieldName = data.name;
                    if (fieldName === 'request_for_approval') {
                        fieldName = 'send_approval_mail';
                    }

                    if(fieldTypeMapping.hasOwnProperty(fieldName)) {
                        return _.contains(fieldTypeMapping[fieldName], choice.source)
                    } else {
                        if(type == 'dropdown' && self.module == choice.source) {
                            // Allow reader fields to be compatible with both current and global dropdown fields
                            // Global workspace fields use 'dropdown_blank' domtype while current workspace fields use 'dropdown'
                            // This compatibility check ensures reader data appears in both global and current workspace dropdowns
                            return type == data.domtype || data.domtype == 'dropdown_blank';
                        } else if(self.module !== 'alert' && data.field_type == 'custom_text' || (type == 'datetime' && data.domtype == 'date')) {
                            return true;
                        } else if(type == 'text') {
                            return _.contains(textFields, data.domtype);
                        } else if(type == 'dependentdd') {
                            return _.contains(nestedFields, data.domtype);
                        } else {
                            return type == data.domtype;
                        }
                    }
                }
            })
        } else {
            chList = choices;
        }

        return chList;
    }

    methods.renderOrcPayloadSection = function(options) {
        var cachedApp = _.find(this.store.orch_apps, function(app){ return app.name === options.appName; }),
            action = cachedApp ? cachedApp["actions"][options.action] : null;
        if(action) {
            var inputParams = action.properties.input.properties,
                outputParams = action.response.properties.output.properties,
                requiredParams = action.properties.input.required,
                orch_config = cachedApp['configs'],
                id = options.appName.concat('_').concat(Math.floor(Math.random() * 10000)),
                onPremiseApp = cachedApp['is_on_premise'];
            var outputKeys = {};
            contextNodeService.getOutputParams(outputParams, outputKeys, "");
            options.editMode && (inputParams._formid = id);
            WF_UTILS.refreshPlaceholders(this);
            var payloadTemplate = JST[this.templatepath["orch_app_payload"]],
                $payloadSection = $(payloadTemplate({ context: this, 
                                    obj: inputParams,
                                    data: options.data,
                                    req_params: requiredParams,
                                    id: id,
                                    app_params: action,
                                    obj_output: outputKeys,
                                    config_obj: orch_config,
                                    itam_deprecated_cloud_actions: workflowPristineData.itam_deprecated_cloud_actions, //TODO: remove after ERM cleanup
                                    orc_servers: workflowModal.store.current_orch_server,
                                    onPremiseApp: onPremiseApp }).trim());
            $(options.endEl).before($payloadSection);
        }
    }

    methods.osrServer = function(app_servers, orc_servers){
        $('.osr_config').multistageSelect2({
            multiple: false,
            allowClear: true,
            placeholder: ' ',
            ajax: {
              url: API_V2_PATH + "/orchestration_server/search",
              dataType: 'json',
              transport: privateApiAjax,
              data: function (term) {
                return { q: term }
              },
              results: function(data){
                var search_result = [];
                if ((data || []).length){
                  search_result = orc_servers.concat(data);
                  search_result.unshift({'sep': true , 'text': I18n.t('js_translations.orchestration_center.workflow_osr.type_to_search_osr')});
                }
                return {results: search_result};
              },
            },
            formatNoMatches: function () {
              return I18n.t('js_translations.catalog.items.no_results_found');
            },
            initSelection : function (element, callback) {
              if (app_servers !== undefined){
                callback(app_servers)
                $(element).val(app_servers.name);
              }
            },
            formatResult: WorkFlowFilter.prototype.reqOptions,
            formatSelection: WorkFlowFilter.prototype.reqOptions,
            formatResultCssClass: WorkFlowFilter.prototype.setMultiOptionClass
        }).select2('val', []);    
    }

    methods.flattenAssociatedActions = function(associatedActionsArr) {
        return associatedActionsArr.reduce(function(flattenedArr, action) {
            return flattenedArr.concat(action);
        }, []);
    }

    return methods;
})(jQuery)
