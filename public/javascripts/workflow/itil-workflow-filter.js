// asi - Auto Suggest Input acts as a search for the filter dropdown.

// Workflow Filter
(function($){
    'use strict';
    window.WorkFlowFilter = function(workflow_state, workflow_id, workflow_type){
        var _globals = window.IS_WORKFLOW_CLIENT_RENDER ? jQuery.extend(true, {}, window.workflowPristineData) : workflowStore();
        var _keys = { UP: 38, DOWN: 40, BACKSPACE: 8, ENTER: 13, ESCAPE: 27, LEFT: 37, RIGHT: 39, TAB: 9 };
        // single store
        var _store = {
            condition: {},
            action: {},
            orchestration:{},
            event: FilterUtils.getEventFilterOptions(this, _globals),
            associated_dropdown: _globals.associated_dropdown,
            placeholder_dropdown: _globals.placeholder_dropdown,
            orch_apps: _globals.orch_apps,
            special_fields: _globals.special_fields,
            entity_meta: _globals.entity_meta
        };
        // condition
        $.each(_globals.conditions, $.proxy(function(module_type){
            _store['condition'][module_type] = {};
            _store['condition'][module_type]['options'] = _globals.conditions[module_type];
            _store['condition'][module_type]['hash'] = this.addToHash(_globals.conditions[module_type]);
        }, this));

        // action
        _store['action'][_globals.module] = {};
        _store['action'][_globals.module]['options'] = _globals.actions;
        _store['action'][_globals.module]['hash'] = this.addToHash(_globals.actions);

        //orchestration
        if (_globals.orchestration_feature){
            _store['orchestration'][_globals.module] = {};
            _store['orchestration'][_globals.module]['options'] = _globals.orchestration;
            _store['orchestration'][_globals.module]['hash'] = this.addToHash(_globals.orchestration);
        }
        // associated action
        if(_globals.associated_dropdown[_globals.module] && _globals.associated_dropdown[_globals.module][1] != undefined){
            var associated_dropdowns = _globals.associated_dropdown[_globals.module] || []
            for (let index = 1; index < associated_dropdowns.length; index++) {
                if(window.IS_WORKFLOW_CLIENT_RENDER) {
                    _store['action'][_globals.associated_dropdown[_globals.module][index].name] = {};
                    _store['action'][_globals.associated_dropdown[_globals.module][index].name]['options'] = _globals.associated_actions[index - 1];
                    _store['action'][_globals.associated_dropdown[_globals.module][index].name]['hash'] = this.addToHash(_globals.associated_actions[index - 1]);
                }
                else {
                    _store['action'][_globals.associated_dropdown[_globals.module][index].name] = {};
                    _store['action'][_globals.associated_dropdown[_globals.module][index].name]['options'] = _globals.associated_actions;
                    _store['action'][_globals.associated_dropdown[_globals.module][index].name]['hash'] = this.addToHash(_globals.associated_actions);
                }
            }
            if(_globals.module == 'change'){ // Associate tickets for change module
              _store['action']['associated_tickets'] = {};
              var associated_options = _.filter(_globals.associated_ticket_actions, function(obj){ return obj });
              _store['action']['associated_tickets']['options'] = associated_options;
              _store['action']['associated_tickets']['hash'] = this.addToHash(associated_options);
            }
        }

        this.system_trigger = _globals.system_trigger;
        this.system_trigger_constant = _globals.system_trigger_constant;
        this.workspace_data = _globals.workspace_data || {};
        this.custom_field_types = ['custom_text', 'custom_paragraph', 'custom_number', 'custom_date'];
        this.addFilter = '#add';
        this.trigger = '.node';
        this.filter_delete = 'a.icon-minus';
        this.delete_node = '#workflow-delete';
        this.show_delete_node = false;
        this.form = '.workflow-form';
        this.modal_container = '#workflow_modal_container';
        this.modal = '#workflow-modal';
        this.modal_body = '#workflow-body';
        this.modal_label = '.workflow-label';
        this.modal_save = '#workflow-submit';
        this.modal_type_text = '#workflow-ruletype';
        this.modal_title = '#workflow-title';
        this.modal_close = '.workflow_close';
        this.modal_delete = '.modal_delete';
        this.modal_confirm = '.modal_confirm';
        this.modal_esc = '.modal_esc';
        this.mdoal_footer = '#workflow-footer';
        this.modal_deprecated = '.modal_deprecated';
        this.v1_proceed_save = "#workflow-v1-proceed";
        this.v2_proceed_save = "#workflow-v2-proceed";
        this.filterRuleNoteSelector = '.filter-rule-note';
        this.operators = this.processOperators(_globals.op_types, _globals.op_list);
        this.placeholders = _globals.placeholders;
        this.module = _globals.module;
        this.keys = _keys;
        this.store = _store;
        this.templatepath = WORKFLOW_CONSTANTS.TEMPLATE_PATH_LIST;
        this.service = new WFAPIService(workflow_id, _globals.module);
        this.ruletype = '';
        this.wf_node_id = '';
        this.label_id = '';
        this.associated_module = '';
        this.dom = null;
        this.editdata = null;
        this.filter_array = null;
        this.filter_hash = null;
        this.counter = 0;
        this.state = workflow_state;
        this.is_new_node = false;
        this.clone_modal_body = '';
        this.modal_input_text = '';
        this.custom_label_check = '';
        this.pristine_condition_data = jQuery.extend(true, {}, this.addToHash(workflowPristineData['conditions'][_globals.module]));
        this.itil_modules = ['problem','change','release'];
        this.empty_condition_options = WORKFLOW_CONSTANTS.EMPTY_CONDITION_OPTIONS;
        this.is_rfc_enabled = _globals.is_rfc_enabled;
        this.associated_module_mapper = {
            "associated_child_tickets": "ticket",
            'associated_successor_tickets': 'ticket',
            'associated_predecessor_tickets': 'ticket',
            "associated_problems": "problem",
            "associated_changes": "change",
            "associated_releases": "release",
            "associated_tickets": "ticket",
            "parent_ticket": "ticket",
            "parent_problem": "problem",
            "parent_change": "change",
            "parent_release": "release"
        };
        this.orch_apps = _globals.orch_apps;
        this.orchestration_feature = _globals.orchestration_feature;
        this.hide_orchestration_server = _globals.hide_orchestration_server;
        this.is_not_task_module = _globals.is_not_task_module;
        this.employee_onboarding_enabled = _globals.employee_onboarding_enabled;
        this.employee_offboarding_enabled = _globals.employee_offboarding_enabled;
        this.workload_management_enabled = _globals.workload_management_enabled;
        this.department_fields = ['department_name', 'department_names', 'department_id', 'dept_ids'];
        this.include_condition_options = ['includes', 'includes_any', 'does_not_include'];
        this.autocompleteOptions  = ['wf_department_head', 'wf_reporting_manager', 'send_approval_mail', 'reporting_manager_id', 'contract', 'software_name', 'set_requester', 'set_request_for', 'add_a_cc'];
        this.itemLookupFields = [I18n.t('js_translations.workflow_lookup.sr_fields'), 'serviceItemLookup'];
        this.approvalLookupFields = [-7, I18n.t('js_translations.workflow_lookup.sr_fields'), 'serviceItemLookup multilevel-option'];
        this.isMultiCondModule = (_globals.module === 'ticket' || _globals.module === 'task' || _globals.module === "change" || _globals.module === 'asset' || _globals.module === 'alert' ||  _globals.module === 'asset' || _globals.module === 'application_user');
        this.changeApprovalKeys = ["user_data", "cab_agents", "cab_data", "reader_data"];
        this.default_date_fields = ['due_by', 'planned_start_date', 'planned_end_date', 'work_start_date', 'work_end_date', 'due_date'];
        this.is_scheduled_primary_condition = false;
        this.shareTicketWithOptions = [translate('department_head'), translate('reporting_manager'), translate('event_performer'), translate('reply_cc_users'), translate('all_cc_users'), I18n.t('js_translations.workflows.owners_of_impacted_services'), I18n.t('js_translations.workflows.assignee_of_tasks'), I18n.t('js_translations.workflows.approvers'), translate('requested_for')]
        this.filterRuleNote = WORKFLOW_CONSTANTS.FILTER_RULE_NOTES;
        contextNodeService.self = this;
        this.showPrivatePlaceholderUsageWarning = false;
        this.hasEditAccessForUsedPrivatePlaceholderInNode = false;
        //Reader placeholders are not needed for waas asset workflow
        if(!(window.isWaasBasedAssetWorkflow)){
            contextNodeService.updateReaderPlaceholders(this.module, workflow_id, true);
            contextNodeService.populateSubflowHash();
        }
	
        this.disabledFilters = { module: '', fields: [] };
        this.docGenServiceItemsErrorsMap = {};
        this.docGenServiceItemsMap = {};
        this.docGenFieldsMap = {};
        this.lastAddedDocGenServiceItemId = null;
        return this;
    };

    WorkFlowFilter.prototype = {

        filterChoices: function(choices, selected_array){
            var unique_array = [];

            if(!Array.isArray(selected_array)){
                var _temp = [];
                _temp.push(selected_array);
                selected_array = _temp;
            }
            
            $.each(choices, function(i, el){
                if($.inArray(el[0].toString(), selected_array) === -1) unique_array.push(el);
            });

            return unique_array;
        },

        filterNestedChoices: function(choices, selected_array){
            var uniqueArray = [];

            $.each(choices, function(i, choice){
                var array = [];
                $.each(choice[1], function(i, el){
                    if($.inArray(el[0].toString(), selected_array) === -1) {
                        array.push(el);
                    }
                })
                var nestedArray = [choice[0], array];
                uniqueArray.push(nestedArray);
            })

            return uniqueArray;
        },

        hasChoice: function (selected, choices){
            // both params should be of same type integer or string
            var flag = false;
            choices.each(function(e){ 
                if(e == selected){
                    flag = true;
                }
            });
            return flag;
        },

        hasChoiceInArray: function (selected, choices){
            // both params should be of same type integer or string
            if(_.intersection(selected, choices).length !=0){
                return true;
            }
            return false;
        },
        isAggregateCondnModule: function (evaluate_on) {
            if (evaluate_on) return WORKFLOW_CONSTANTS.MODULES_WITH_AGGREGATE_CONDS.includes(evaluate_on);
            var parentKeyNameDom = this.dom && this.dom.filter.find('.filter-selected[data-type="name"]').attr('parent_key');
            return WORKFLOW_CONSTANTS.MODULES_WITH_AGGREGATE_CONDS.includes(parentKeyNameDom);
        },
        getArray: function(choices){
            var _temp = [];

            if(choices){
                for(var i=0; i<choices.length;i++){
                    _temp.push(choices[i][0].toString());
                }
            }
            return _temp;
        },
        getNestedArray: function(choices) {
            var _temp = [];

            if(choices){
                for(var i=0; i<choices.length;i++){
                    for(var j = 0; j < choices[i][1].length; j++){ 
                        _temp.push(choices[i][1][j][0].toString());
                    }
                }
            }
            return _temp;
        },
        getArrayIfString: function(value){
            return Array.isArray(value) ? value: [value];
        },
        preventFromDeleting: function(value, translate_key){
            if (window.approvalMailGroupEnabled) {
                var filterGroup = jQuery('.filter-selected[value="request_for_approval"]');
                if (filterGroup.length) {
                    filterGroup.addClass('disabled');
                    filterGroup.closest('.cond-rule-filter').addClass('disabled');
                    setTimeout(function() {
                        filterGroup.closest('.control-group').find('.icon-minus:not([data-filter])').addClass('tooltip custom_disabled').attr('title', translate(translate_key));
                    }, 100);
                }
                return;
            }

            var _elements = $('.rules').find('.filter-selected[data-type="name"][value="'+value+'"]').parents('.controls').last();
            _elements.find('.icon-minus').addClass('tooltip custom_disabled').attr('title', translate(translate_key));
            _elements.find('.filter-selected[data-type="name"]').addClass('disabled');
        },
        runPostLoop: function(){
            if (window.isLoop && this.grid_id === window.LOOP.DO_UNTIL_GRID_ID) return;

            var gridNode = workflowEditor.grid[this.grid_id];
            // handle simplified approval
            if(gridNode.hidden_stage_id != undefined){
                this.preventFromDeleting('send_approval_mail', 'send_approval_disabled');
            }
        },
        handleInvalidMultilevelCases: function(reader, obj, type) {
            var isAbsent = false,
                self = this,
                id = (type == 'data' ? reader.multilevel_key : reader.id); 
                
            if(!self.hasChoice(id , self.getArray(obj.choices))) {
                if (obj.domtype == 'date') {
                    isAbsent = _.isEmpty(this.store.multilevel_conditions_date.filter(function(element) { return element.name == id}));
                } else {
                    isAbsent = true;
                }
            } else if (reader.parent_type == 'reader' && obj.domtype == 'date') {
                var field = _.find(this.store.current_readers[reader.parent_value].options, function(item) {return item.name == reader.value} );
                isAbsent = _.isEmpty(field);
            } else {
               var selectedReader = _.find(obj.choices, function(choice){ return choice[0] == id});
               // eg: selectedReader = ['R1', 'R1-Read from Reader 1', 'multilevel', fields] => Here fields will be an array of objects(fields available for the reader)
               // selectedReader[3] - We query the fields and search for a particular field.
               var field = _.find(selectedReader[3], function(field){ return field.name == reader.value});
               isAbsent = _.isEmpty(field);
            }
            return isAbsent;
        },

        handleInvalidRHSValue: function(data, parent_value, parent_type) {
            var isAbsent = false;
            if (parent_type == 'reader') {
                var field = _.find(this.store.current_readers[parent_value].options, function(item) {return item.name == data.value} );
                isAbsent = _.isEmpty(field);
            } else if (parent_type.length == 0 && parent_value != 'service_request_fields') {
                var module_choices = this.store.multilevel_conditions_date.find(function(item) {return item.name == parent_value});
                var options = module_choices.choices.options;
                var selectedChoice = options.find(function(item) {return item.name == data.value});
                isAbsent = !selectedChoice ? true : false;
            }
            return isAbsent;
        },

        handleInvalidValues: function(_rule_temp, obj, value, data){
            var isChoiceNotPresent = false;
            var isDropdowmChoicesNotAdded = true;
            var isSubflowInCondition = (this.ruletype === 'condition' && (_.include(['subflow', 'loop_block', 'input'], data.parent_type)));
            // If multilevel_key is present - Reader - Validation for Action block
            // this allows the Subflow for Condition block, so do a special check to avoid that
            if(data.multilevel_key && data.parent_type && !data.is_enhanced_reader_field && !data.lhs_field_type && !isSubflowInCondition) {
                isChoiceNotPresent = this.handleInvalidMultilevelCases(data, obj, 'data');

            } else if ((data.multilevel_key && data.hasOwnProperty('date_field')) || data.hasOwnProperty('rhs_field_type')) {
                var parent_value = this.ruletype == 'condition' ? data.rhs_parent_value : data.parent_value;
                var parent_type = this.ruletype == 'condition' && data.hasOwnProperty('rhs_parent_type') ? data.rhs_parent_type : '';
                isChoiceNotPresent = this.handleInvalidRHSValue(data, parent_value, parent_type);
                if (isChoiceNotPresent) {
                    _rule_temp.find('[data-type=value]').remove();
                    if (data.hasOwnProperty('rhs_field_type')) {
                        isDropdowmChoicesNotAdded = false;
                        _rule_temp.find('.filter-dropdown').html(JST[this.templatepath['dropdown']]({options: this.store.multilevel_conditions_date, type: 'value', select: 'single', ruletype: this.ruletype }).trim());
                    }
                }
            } else if(FilterMethods.canShowCustomInputDropdown.call(this, data.field_type, data.name)) {

                if(!_rule_temp.find('.filter-selected').length > 1) {
                    isChoiceNotPresent = true;
                }

            } else if(["send_approval_mail", "set_requester", "set_request_for", "add_a_cc"].includes(data.name) && ((data.readers && data.readers.length) || (data.lookup_data && data.lookup_data.length))) {
                isChoiceNotPresent = false;
            }
            else if(data.name == "send_approval_mail" && Array.isArray(value)){
                isChoiceNotPresent = !this.hasChoiceInArray(value , this.getArray(obj.choices));
            }
            else if((data.name === 'responder_id' || data.name === 'owner_id') && ((data.sr_lookup_fields && Object.keys(data.sr_lookup_fields).length) || (data.lookup_data && Object.keys(data.lookup_data).length))){
                isChoiceNotPresent = false;
            }
            else {
                var getChoiceMethod = data.name == "associated_journey" ? this.getNestedArray : this.getArray;
                isChoiceNotPresent = !this.hasChoice(value , getChoiceMethod.call(this, obj.choices));
            }
            if(isChoiceNotPresent){
                if (isDropdowmChoicesNotAdded) {
                    var templatePath = obj.name == "associated_journey" ? 'group_dropdown' : 'dropdown';
                    var options = obj.name == "associated_journey" ? obj.choices : this.addToObj(obj.choices);
                    _rule_temp.find('.filter-dropdown').html(JST[this.templatepath[templatePath]]({options: options, type: 'value' }).trim());
                }
                _rule_temp.find('.filter-autosuggest').parent().removeClass('prevent');
                _rule_temp.find('.end').before('<label class="filter-error">'+translate('invalid_filter')+'</label>');
            }
        },

        // Shows the info : "Approval email will be sent to the Employee’s Reporting Manager and Department Head for onboarding tickets"
        // when 'Send Approval Mail to' is selected in the Action dialog.
        showOnboardingInfo: function(selection, target) {
            var canShowInfo = isOnboardingFeatureEnabled && (this.module === 'ticket');
            var selectedSendApprovalMail = (selection === 'send_approval_mail');
            var $eobInfoText = $('#workflow-modal').find('.eob-approval-text');
            if(canShowInfo) {
                if (selectedSendApprovalMail) {
                    var $infoText = $('<div/>')
                        .html('<div>' + I18n.t('js_translations.workflows.onboarding_info') + '</div>')
                        .attr({class: 'eob-approval-text ficon-info_icon'});
                    $eobInfoText.length === 0 && $(target).before($infoText);
                } else {
                    $eobInfoText.remove();
                }
            }
        },
        transformApprovalGroupDataNew2OldFormat: function(data) {
            var choices = this.getApprovalGroupFilter().choices;
            this.setSendApprovalMailDefaultChoices(choices);
            var sendApprovalMailDefaultChoices = this.sendApprovalMailDefaultChoices;

            var output = {
                name: data.name,
                group_name: data.group_name,
                email_from: String(data.email_from),
                approval_type: data.approval_type,
                value: [],
                readers: [],
                lookup_data: [],
                sr_lookup_fields: {},
                init_data: data.init_data,
            };
            var isChangeModule = this.editdata.performer.includes('change');

            if (isChangeModule) {
                output.value = {};
                if (data.meta.cab_data) {
                    var cabData = [];
                    jQuery.each(data.meta.cab_data || [], function(i, val) {
                        var cabOption = sendApprovalMailDefaultChoices[val];
                        if (cabOption && cabOption.type === 'cab_data') {
                            cabData.push(cabOption.id);
                        }
                    });
                    output.value.cab_data = cabData;
                }
            }

            var readerIdRegex = /R\d+/;
            var readerMeta = {};
            var lookupFields = {};
            for (var i = 0; i < choices.length; i++) {
                if (choices[i][2] === 'multilevel') {
                    var first = choices[i][0];
                    var fields = choices[i][3];
                    if (typeof first === 'string' && readerIdRegex.test(first)) {
                        readerMeta[first] = {};
                        jQuery.each(fields, function(_, field) {
                            readerMeta[first][field.name] = true;
                        });
                    } else {
                        jQuery.each(fields, function(_, field) {
                            lookupFields[field.name] = true;
                        });
                    }
                }
            }

            jQuery.each(data.value || [], function(i, val) {
                switch(val.type) {
                    case 'const_users':
                    case 'user_data':
                        if (isChangeModule) {
                            if (!output.value.user_data) {
                                output.value.user_data = [];
                            }
                            output.value.user_data.push(val.value.toString());    
                        } else {
                            output.value.push(val.value.toString());
                        }
                        break;

                    case 'lookup_data':
                        if (lookupFields[val.value]) {
                            var field = data.meta.lookup_data[val.value];
                            output.lookup_data.push({
                                id: val.value,
                                name: field.name,
                                value: field.value,
                                text: field.name,
                                parentID: 'lookup_data'
                            });
                        }
                        break;

                    case 'sr_lookup_fields':
                        var path = val.value.split('.');
                        var value = path[1];

                        output.value.push(value);

                        if (!output.sr_lookup_fields[path[0]]) {
                            output.sr_lookup_fields[path[0]] = [];
                        }
                        output.sr_lookup_fields[path[0]].push({
                            name: data.meta.sr_lookup_fields[path[0]][path[1]].name,
                            value: value
                        });
                        break;
                    
                    case 'readers':
                        var path = val.value.split(".");

                        if ((readerMeta[path[0]] || {})[path[1]]) {
                            if (isChangeModule) {
                                if (!output.value.reader_data) {
                                    output.value.reader_data = [];
                                }
                                output.value.reader_data.push(path[1]);
                            } else {
                                output.value.push(path[1]);
                            }

                            var reader = data.meta.readers[path[0]][path[1]];
                            output.readers.push({
                                id: reader.id,
                                node_id: reader.node_id,
                                value: reader.value,
                                name: reader.name,
                                parent: 'reader'
                            });
                        }
                        break;

                    case 'cab_agents':
                        if (!output.value.cab_agents) {
                            output.value.cab_agents = [];
                        }
                        output.value.cab_agents.push(val.value.toString());
                        break;
                    default:
                        console.log('sendApprovalMailTo data init other case', val);
                }
            });

            if (!isChangeModule) {
                if (output.value.length === 1) {
                    output.value = output.value.join('');
                } else if (!output.value.length) {
                    output.value = '';
                }

                if (!output.readers.length) {
                    delete output.readers;
                }

                if (typeof data.approval_type !== 'undefined') {
                    if (!_.isArray(output.value)) {
                        output.value = [output.value];
                    }
                }
            }

            return output;
        },
        transformApprovalGroupDataOld2NewFormat: function(data, domIndex) {
            this.setSendApprovalMailDefaultChoices();

            var value = [];
            var meta = {
                readers: {},
                lookup_data: {},
                sr_lookup_fields: {},
                cab_data: []
            };
            var uniqueCheckMap = {}; // key: type|value
            var filterInput = jQuery('.filter-selected[value="send_approval_mail"]').eq(domIndex).closest('.filter');

            jQuery.each(filterInput.find('[data-type="value"][value]'), function(index, item) {
                var _value, _type;
                var inputWrapper = jQuery(item);
                var dataValType = inputWrapper.attr('data-val_type');

                // Handle different types of data
                switch (dataValType) {
                    case 'reader':
                        var InputValue = inputWrapper.find('[name="approval_reader_data"]').val() || inputWrapper.find('[name="set_requester_reader_data"]').val() || inputWrapper.find('[name="set_request_for_reader_data"]').val() || inputWrapper.find('[name="add_a_cc_reader_data"]').val();
                        var reader = JSON.parse(InputValue);
                        _value = reader.id + '.' + reader.value;
                        _type = 'readers';
                        if (!meta.readers[reader.id]) {
                            meta.readers[reader.id] = {};
                        }
                        meta.readers[reader.id][reader.value] = reader;
                        break;

                    case 'lookup':
                        _value = inputWrapper.attr('value');
                        _type = 'lookup_data';
                        meta.lookup_data[_value] = {
                            name: inputWrapper.text().trim(),
                            value: _value
                        };
                        break;

                    case 'sr_lookup':
                        var srLookup = {
                            itemId: inputWrapper.find('[name="service_item_lookup_data"]').attr('data-item-id'),
                            value: inputWrapper.find('[name="value"]').val(),
                            name: inputWrapper.text().trim()
                        };
                        _value = srLookup.itemId + '.' + srLookup.value;
                        _type = 'sr_lookup_fields';
                        if (!meta.sr_lookup_fields[srLookup.itemId]) {
                            meta.sr_lookup_fields[srLookup.itemId] = {};
                        }
                        meta.sr_lookup_fields[srLookup.itemId][srLookup.value] = {
                            name: srLookup.name,
                            value: srLookup.value
                        };
                        break;

                    default:
                        _value = +inputWrapper.attr('value');
                        if (!isNaN(_value)) {
                            _type = (this.sendApprovalMailDefaultChoices[_value] || { type: 'user_data' }).type;

                            if (_type === 'cab_data') {
                                meta.cab_data.push(_value);
                                _value = null;
                            }
                        }
                }

                // Push processed value into the result array
                if (_value !== null) {
                    var uniqueKey = _type + '|' + _value;
                    if (!uniqueCheckMap[uniqueKey]) {
                        uniqueCheckMap[uniqueKey] = true;
                        value.push({
                            type: _type,
                            value: _value
                        });
                    }
                }
            }.bind(this));


            if (meta.cab_data.length) {
                var cabAgents = filterInput.closest('.controls').find('[name="cab_agents"]').val();
                for (var i = 0; i < cabAgents.length; i++) {
                    value.push({
                        type: 'cab_agents',
                        value: +cabAgents[i]
                    });
                }
            } else {
                delete meta.cab_data;
            }

            // Remove empty meta values
            for (var key in meta) {
                if (JSON.stringify(meta[key]) === '{}') {
                    delete meta[key];
                }
            }

            var _data = {
                name: data.name,
                group_name: data.group_name || 'group 1',
                value: value,
                meta: meta
            };

            if (typeof data.approval_type !== 'undefined') {
                _data['approval_type'] = +data.approval_type;
            } else {
                // prod issue fix; for sr item fields case
                if (value.length > 1) {
                    _data['approval_type'] = 1;
                }
            }

            if (typeof data.email_from !== 'undefined') {
                _data['email_from'] = +data.email_from;
            }

            _data['default_template'] = 0;

            return _data;
        },
        getApprovalGroupFilter: function() {
            var action = this.store.action;
            if (this.module === 'task') {
                if (action.hasOwnProperty('parent_ticket')) {
                    return action.parent_ticket.hash.get('send_approval_mail');
                }
                if (action.hasOwnProperty('parent_change')) {
                    return action.parent_change.hash.get('send_approval_mail');
                }
            }
            return action[this.module].hash.get('send_approval_mail');
        },
        shouldCheckApprovalConflictActions: function () {
            return window.approvalMailGroupEnabled && window.devopsPlatformEnabled && this.module === 'change' && workflow_type === 'event' && this.ruletype === 'action';
        },
        handleApprovalConflictActions: function () {
            // Identifier for "Request for approval" [Send Approval Mail] is `request_for_approval`
            // Identifier for "Set Approval Status" is `approval_status`

            var requestApprovalDom = jQuery('.filter-selected[value="request_for_approval"]');
            var hasRequestApproval = requestApprovalDom.length > 0;
            if (hasRequestApproval) {
                // Disable "Set Approval Status as" based on "Request for approval"
                // "Set Approval Status as" should be disabled when "Request for approval" is already present
                this.store.action[this.module].hash.get('approval_status').disabled = true;
                if (!this.disabledFilters.fields.includes('approval_status')) {
                    this.disabledFilters.module = this.module;
                    this.disabledFilters.fields.push('approval_status');
                }
            } else {
                this.store.action[this.module].hash.get('approval_status').disabled = false;
                var approvalStatusDisabledFilter = jQuery('.disabled[name="approval_status"]');
                approvalStatusDisabledFilter.removeClass('disabled');
                // Disable "Request for approval" based on "Set Approval Status as"
                // "Request for approval" should be disabled if "Set Approval Status as" is already present
                var approvalStatusDom = jQuery('.filter-selected[value="approval_status"]');
                var hasApprovalStatus = approvalStatusDom.length > 0;
                if (hasApprovalStatus) {
                    this.getApprovalGroupFilter().meta.filter.disabled = true;
                    if (!this.disabledFilters.fields.includes('request_for_approval')) {
                        this.disabledFilters.module = this.module;
                        this.disabledFilters.fields.push('request_for_approval');
                    }
                } else {
                    this.getApprovalGroupFilter().meta.filter.disabled = false;
                    var requestApprovalDisabledFilter = jQuery('.disabled[name="request_for_approval"]');
                    requestApprovalDisabledFilter.removeClass('disabled');
                }
            }
        },
        populateEditData: function(current_opened_node, is_copy_node){
            var data = this.editdata.data;
            this.counter = data.length;
            var rules = $('.rules');
            var multilevel = false;
            var condition_data;
            var _hash_obj;
            var rule;
            if(this.ruletype == 'action'){
                _hash_obj = this.store.action[this.editdata.performer].hash;
                var associated_module = workflowModal.associated_module_mapper[this.editdata.performer];
                if(business_object_enabled && associated_module && workflowModal.placeholders[associated_module] != undefined && workflowModal.placeholders[associated_module]['readers'] != workflowModal.placeholders[workflowModal.module]['readers']){
                  workflowModal.placeholders[associated_module]['readers'] = workflowModal.placeholders[workflowModal.module]['readers'];
                }
            }else if(this.ruletype == 'event'){
                _hash_obj = FilterUtils.getHashObject(this);
            }else if(this.ruletype === 'orchestration'){
                _hash_obj = this.store.orchestration[this.module].hash;
            }

            for (var i = 0; i < data.length; i++) {
                var obj = {};
                if(this.ruletype == 'condition'){

                    if (window.isLoop) {
                        // For Loop Block nodes, revert 'id' → original asset field names when loading data.
                       if (data[i].parent_type === window.LOOP.NODE_NAMES.LOOP_BLOCK &&
                           (data[i].field_type === 'associated_asset_ids' || D42WorkflowUtils.isAssociatedAssetAutocompleteField(data[i].field_type))) {
                           data[i]['name'] = data[i].field_type;
                       }
                    }
                    if(!data[i].multilevel_key) {
                        condition_data = _.find(this.store.multilevel_conditions, function(cond) {
                            return data[i].evaluate_on == cond.name
                        })
                        data[i].multilevel_key = condition_data.label;
                        multilevel = condition_data.multilevel;
                    }
                   if (data[i].parent_type && (WF_UTILS.isPrefixedNode(data[i].parent_type) || data[i].parent_type === 'input')) {
                        var store_type = WORKFLOW_CONSTANTS.STORE_TYPES[[data[i].parent_type][0]], // ex: data[i].parent_type = ["parser"]
                            node_id = data[i].evaluate_on, // node_id: parser-50001..55000, readers-60001..65000, orchs-70001..75000
                            items = workflowModal.store[store_type] && workflowModal.store[store_type][node_id] && workflowModal.store[store_type][node_id]['options'];
                        obj = jQuery.extend(true, {}, _.find(items, function(filter) { return filter.name === data[i].name }));
                    } else if(this.isMultiCondModule){
                        obj = jQuery.extend(true, {}, _.find(workflowPristineData.conditions[data[i].evaluate_on], function(filter){ return filter.name === data[i].name}))
                        if (_.isEmpty(obj) && data[i].evaluate_on == window.SUBFLOW.NODE_RANGE_ID) {
                            obj = this.addToHash(workflowModal.store['current_input'][data[i].evaluate_on]['options']).get(data[i].name);
                        }
                    }else{
                        obj = jQuery.extend(true, {}, _.find(workflowPristineData.conditions[this.module], function(filter){ return filter.name === data[i].name}));
                    }
                }else{
                    if(this.ruletype === 'orchestration'){
                        obj = _hash_obj.get(data[i].app_name);
                        data[i].name = data[i].app_name;// reset 'name' to actual app's name instead of 'trigger_app' which was tweaked while saving.
                    } else {
                        obj = _hash_obj.get(data[i].name);

                        if (window.approvalGroupMigrationEnabled && data[i].name == 'send_approval_mail') {
                            if (data[i].meta) {
                                data[i] = this.transformApprovalGroupDataNew2OldFormat(data[i]);
                            }
                        }

                        if (!obj && data[i].name === 'request_for_approval') {
                            obj = _hash_obj.get('send_approval_mail').meta.filter;
                            this.disabledFilters.module = this.editdata.performer;
                            this.disabledFilters.fields.push('request_for_approval');
                            obj.disabled = true;
                        }
                    }
                }
                var customView = CUSTOM_VIEW_DATA[this.editdata.performer];
                if(customView) {
                    obj = customView;
                }

                if (this.ruletype == 'condition' && obj.operatortype == 'reader') {
                    if (data[i].is_enhanced_reader_field) {
                        if (data[i].field_type == 'custom_dropdown' &&
                            (data[i].operator == 'is_empty' || data[i].operator == 'is_not_empty')) {
                            obj.field_type = 'text';
                            obj.domtype = 'text';
                        }
                    } else {
                        obj = obj.data_before_enhancements
                    }
                }
                if(obj != false && !_.isEmpty(obj)){
                    obj = $.extend(true, {}, obj);
                    obj._id = 'filter_'.concat(i).concat('_').concat(Math.floor(Math.random()*10000));
                    if(this.ruletype === "condition" && ((_.include(['includes','does_not_include'], data[i].operator) && !(_.include(['tag_names', 'alert_tags'], obj.name))) || (_.include(['department_names','dept_ids', 'associated_asset_ids', 'impacted_service_ids', 'integration_id', 'service_id', 'contract', 'software_name', 'asset'], obj.name) || D42WorkflowUtils.isAssociatedAssetAutocompleteField(obj.name) || obj.field_type === 'custom_multi_select_dropdown' || _.include(WORKFLOW_CONSTANTS.LOOKUP_FIELD_TYPES, obj.field_type) && data[i].operator === 'includes_any') || (obj.name =='wf_requester_groups'))){
                        if(((this.department_fields.indexOf(obj.name) !== -1) && department_search_enabled) || obj.name == 'associated_asset_ids' || obj.name === 'impacted_service_ids' || D42WorkflowUtils.isAssociatedAssetAutocompleteField(obj.name)){
                            if(obj.name == 'department_name' || obj.name == 'department_names'){
                                obj.choices = _.isArray(data[i].value) ? data[i].value.map(function(eid,elem){ return [eid,eid] }) : [[data[i].value, data[i].value]];
                            }
                            else if(obj.name == 'associated_asset_ids' || obj.name === 'impacted_service_ids'){
                                obj.choices = data[i].asset_names || [];
                            }
                            else if(D42WorkflowUtils.isAssociatedAssetAutocompleteField(obj.name)){
                                obj.choices = data[i].ci_names || [];
                            }
                            else{
                                obj.choices = data[i].department_name;
                            }
                            obj.domtype = 'autocomplete_multiple_select';
                        }else if((obj.name == 'department_name' || obj.name == 'department_names') && (this.module === 'ticket' || data[i].evaluate_on === 'ticket') && !department_search_enabled){
                            // modify names to ids before populating
                            data[i].value = _.filter(obj.choices, function(dep){ return _.include(data[i].value, dep[1]) }).map(function(dep){ return dep[0].toString(); });
                            obj.domtype = 'multiple_select';
                        }else if(obj.name =='wf_requester_groups' && !isMspModule){
                            data[i].value = _.filter(obj.choices, function(req){ return _.include(data[i].value, req[0].toString()) }).map(function(req){ return req[0].toString(); });
                            obj.domtype = 'multiple_select';
                        }else if(obj.name == 'user_id' && this.module === 'asset'){
                            obj.choices = data[i].user_name;
                            obj.domtype = 'autocomplete_multiple_select';
                        }else if(obj.name == 'contract' && this.module === 'application_user'){
                            obj.choices = data[i].value;
                            obj.domtype = 'autocomplete_multiple_select';
                        }else if(obj.name == 'software_name' && this.module === 'application_user'){
                            obj.choices = data[i].value;
                            obj.domtype = 'autocomplete_multiple_select_subconditions';
                        }else if(WF_UTILS.isServiceOrIntegration(obj.name) && (this.module === 'ticket' || this.module === 'alert')) {
                            if(data[i].operator == 'is' || data[i]. operator == 'is_not') {
                                obj.domtype = 'autocomplete';
                            }
                            else {
                                obj.domtype = 'autocomplete_multiple_select';
                            }
                        }
                        else{
                            obj.domtype = 'multiple_select';
                        }
                    }else if(this.ruletype === "condition" && (this.module === 'ticket' || data[i].evaluate_on === 'ticket') && (_.include(['department_name', 'department_names', 'job_title'], obj.name)) && !_.include(this.include_condition_options, data[i].operator)){
                        obj.domtype = 'text';
                    }else if(this.ruletype === 'condition' && (this.module === 'ticket' || this.module === 'alert' || this.module === 'task') && (obj.name === 'tag_names' || obj.name === 'alert_tags' || WF_UTILS.isServiceOrIntegration(obj.name) || obj.name === 'associated_asset_ids' || obj.name === 'impacted_service_ids' || D42WorkflowUtils.isAssociatedAssetAutocompleteField(obj.name))){
                        obj.domtype = 'autocomplete_multiple_select';
                    }
                    else if(this.ruletype === "condition" && this.module !== 'ticket' && data[i].evaluate_on != 'ticket' && (obj.name === 'department_id' || obj.name === 'user_id') && _.include(['is','is_not'], data[i].operator)){
                        // to support backend
                        if(department_search_enabled || obj.name === 'user_id'){
                            obj.domtype = 'autocomplete';
                        }else{
                            obj.domtype = 'dropdown';
                        }
                    }
                    //Handling DOM Type for D42 Fields in Conditions   
                    if( this.ruletype === "condition" && WF_UTILS.isWaasAssetAutocompleteField(obj.name) && this.module === 'asset') {
                          if(data[i].operator == 'is' || data[i]. operator == 'is_not') {
                              obj.domtype = 'autocomplete';
                          }
                          else {
                              obj.domtype = 'autocomplete_multiple_select';
                          }
                      }
                      // Handling DOM Type for Department ID in Conditions in WAAS WF
                      if(this.ruletype === "condition" && obj.name == 'department_id' && window.isWaasBasedAssetWorkflow){
                        if(data[i].operator == 'is' || data[i]. operator == 'is_not') {
                              obj.domtype = 'autocomplete';
                          }
                          else {
                              obj.domtype = 'autocomplete_multiple_select';
                          }
                        obj.choices = data[i].department_name
                    }

                    // Check users data
                    var req_init_arr = [];
                    if(obj.name == "send_email_to" && (this.module == "change" || this.module=="ticket" || this.module=="task" || data[i].evaluate_on == 'ticket' || this.module === 'asset' || this.module === 'alert')){   
                        if(data[i].init_data) {
                            Object.keys(data[i].init_data).forEach(function(val) {
                            if(!Array.isArray(data[i].init_data))
                                {var data_info = data[i].init_data[val];}      
                            else
                                {var data_info = data[i].init_data;}
                             _.filter(data_info, function(item, index){
                               var data_name = val === "user_info" ?  (data_info[index].name+' <'+data_info[index].email+'>') : data_info[index].name;
                                req_init_arr.push([data_info[index].id, data_name])
                                });
                            });
                        }
                    }
                    else{
                        if(data[i].name != 'add_a_cc'){
                            _.filter(data[i].init_data, function(item, index){
                              if (data[i].init_data[index].email != undefined) {
                                req_init_arr.push([data[i].init_data[index].id, data[i].init_data[index].name+' <'+data[i].init_data[index].email+'>'])
                              } else {
                                req_init_arr.push([data[i].init_data[index].id, data[i].init_data[index].name]);
                              }
                            });
                        }
                        else {
                            if(data[i].init_data){
                                var infoSources = ['user_info', 'ag_list_info', 'rg_list_info'];
                                infoSources.forEach(function(source) {
                                    if (data[i].init_data[source]) {
                                        _.each(data[i].init_data[source], function(item) {
                                            var displayName = item.name;
                                            if (item.email) {
                                                displayName += ' <' + item.email + '>';
                                            }
                                            req_init_arr.push([item.id, displayName]);
                                        });
                                    }
                                });
                            }
                        }
                    }
                    
                    if(req_init_arr.length != 0){
                        Array.prototype.push.apply(obj.choices || [], req_init_arr);
                        obj.init_data = data[i].init_data;
                    }

                    if(this.ruletype == 'condition' && obj.operatortype == "reader" && obj.field_type == "custom_lookup_bigint") {
                        if (data[i].operator == "is_empty" || data[i].operator == "is_not_empty")
                            obj.domtype = "text"
                        else {
                            var reader_field_choices = [];

                            if(data[i].meta_data) {
                                Object.keys(data[i].meta_data).forEach(
                                    function(val) {
                                        reader_field_choices.push(
                                            [val, data[i].meta_data[val]]
                                        );
                                    }
                                );
                            }

                            if(reader_field_choices.length != 0){
                                Array.prototype.push.apply(obj.choices, reader_field_choices);
                            }
                        }
                    }

                    // Multilevel for Action is false - RHS in Action will not have multilevel field, only the LHS will be have.
                    if(this.ruletype == 'action') {
                        multilevel = false;

                        if(workflowPristineData.lookup_feature && obj.domtype == 'nested_field'){

                            jQuery.each(workflowModal.store.multilevel_conditions, function(n, field) {
                                var nested_reader_options = [];
                                if(_.contains(['reader', 'subflow', 'input'], field.type)) {
                                    var child_choices = {};
                                    var fieldType;
                                    jQuery.each(field.choices, function(j, child_obj) {
                                        fieldType =
                                            (child_obj.is_enhanced_reader_field && child_obj.data_before_enhancements) ?
                                            child_obj.data_before_enhancements.field_type : child_obj.field_type;

                                        if(_.contains(["dependent_dd", "category_dep_dd"], fieldType)) {
                                            child_choices[child_obj.name] = child_obj.value
                                        }
                                    });
                                    if(!_.isEmpty(child_choices)) {
                                        nested_reader_options.push(field.name, field.name, {child_choices});
                                        obj.choices.unshift(nested_reader_options);
                                        obj.init_data = data[i].init_data;
                                    }
                                }
                            });
                            const { parent_type: parentType, multilevel_key: multilevelKey } = data[i];
                            if (_.contains(['reader', 'subflow', 'input'], parentType) && multilevelKey) {
                                const readerChoice = obj.choices.find(choice => choice[0] == multilevelKey);
                                if (!readerChoice) {
                                    this.attachFilter();
                                    jQuery('.filter:last').closest('.controls').find('.end').before(`<label class="filter-error">${translate('invalid_filter')}</label>`);
                                    continue;
                                }
                            }
                        }
                        if (data[i].name == 'responder_id' && data[i].sr_lookup_fields && Object.keys(data[i].sr_lookup_fields).length){
                            jQuery.each(data[i].sr_lookup_fields, function(key, value){
                                data[i].sr_lookup_fields[key] = [value];
                            });
                        }

                        if (_.include(['add_note', 'add_watcher'], obj.name) && this.module == 'ticket' && this.showLocalActions() && !isMspModule){
                            obj.choices.unshift(workflowModal.approvalLookupFields);
                        }

                        if ( _.include(WORKFLOW_CONSTANTS.LOOKUP_FIELD_TYPES, data[i].field_type) && _.include(['ticket', 'task', 'alert', 'asset'], this.module) ){
                          var usr_init_arr = [];
                          $.each(data[i].init_data, function(i, val) {
                            usr_init_arr.push([val.id, val.name])
                          });

                          
                          if (data[i].field_type === 'custom_lookup'){
                            data[i].value = [data[i].value];
                          }
                          if(usr_init_arr.length != 0){
                            Array.prototype.push.apply(obj.choices, usr_init_arr);
                            obj.init_data = data[i].initData;
                          }
                        }
                        if (data[i].name === 'generate_document') {
                            obj.choices = [];
                            data[i].value = (Array.isArray(data[i].value) ? data[i].value : []).map((function(serviceItem) {
                                this.docGenServiceItemsMap[serviceItem.id] = WF_UTILS.getDocGenServiceItem(serviceItem);
                                this.docGenFieldsMap[serviceItem.id] = serviceItem.fields;
                                obj.choices.push([serviceItem.id, serviceItem.name]);
                                return serviceItem.id;
                            }).bind(this));
                        }
                    }
                    // patching the aggregate conditions as choices to the obj, to list the aggregate options in dropdown
                    if (this.isAggregateCondnModule(data[i].evaluate_on)) {
                        obj.aggChoices = window.workflowPristineData.aggregate_conditions[data[i].evaluate_on];
                    }
                    // IF CHOISE IS NULL WILL THROW ERROR 
                    if(!obj.choices){
                      obj.choices = [];
                    }
                    var _rule_temp = $(JST[this.templatepath['edit_populate']]({
                      context: this, obj: obj, data: data[i], type: this.ruletype, module: this.module, id: i, multilevel: multilevel,
                      entityMeta: this.store.entity_meta
                    }).trim());
                    var additionField = data[i] && data[i].additional_field;
                    if(additionField) {
                        if(additionField[1] && additionField[1].name) {
                            var nodeData = _.find(this.store.special_fields, function(node) {
                                return node.name === additionField[1].name && node.target === additionField[0].name;
                            });
                            if(nodeData) {
                                if(nodeData.is_sibling) {
                                    _rule_temp.append(JST[nodeData.template_path]({value: additionField[1].value}));
                                }
                            }

                        }
                    }
                    var actionType = this.editdata.performer;
                    var conditionalCheckBoxNodeData = _.find(this.store.special_fields, function (node) {
                        return node.fieldVisibilityFor && node.fieldVisibilityFor.includes(actionType) && node.target === data[i].name;
                    });
                    if (conditionalCheckBoxNodeData) {
                        var conditionalCheckBoxKey = conditionalCheckBoxNodeData['apiAttribute'];
                        if (typeof data[i][conditionalCheckBoxKey] === 'boolean') {
                            if (conditionalCheckBoxNodeData.is_sibling) {
                                _rule_temp.append(JST[conditionalCheckBoxNodeData.template_path]({ value: data[i][conditionalCheckBoxKey], nodeConfig: conditionalCheckBoxNodeData }));
                            }
                        }
                    } 
                    if(obj.name == "send_email_to" ){
                        if(this.module == 'change'|| this.module == 'ticket' || this.module == 'task' || data[i].evaluate_on === 'ticket' ||  this.module === 'asset' || this.module === 'alert' || this.module === 'application_user'){
                            this.applySendEmailToOptionsChanges(_rule_temp.find('input.select-dropdown'), obj.choices, data[i].email_to, data[i]);
                        }
                        else{
                            this.applySendEmailToOptions(_rule_temp.find('input.select-dropdown'), obj.choices, data[i].email_to);
                        }
                    }
                    this.toggleRuleNote(obj.name, _rule_temp);
                    if(obj.domtype == 'autocomplete_multiple_select' || obj.domtype == 'multiple_select' || obj.domtype == 'multiple_select_subconditions' || obj.domtype === 'autocomplete_multiple_select_subconditions'){
                        // populate dropdown
                        if(Array.isArray(obj.choices)){
                            var filterMethod = obj.name == 'associated_journey' ? this.filterNestedChoices : this.filterChoices;
                            var selectedValue = obj.name == 'add_a_cc' ? [].concat(data[i].value, data[i].rg_list, data[i].ag_list) : data[i].value;
                            var unique_array = filterMethod.call(this, obj.choices, selectedValue), req_search_arr = [];

                            // Check users data

                            if(obj.name == 'send_approval_mail' && this.module == 'ticket' || ['set_requester', 'set_request_for', 'add_a_cc'].includes(obj.name)){
                                if(obj.name == 'add_a_cc'){
                                    req_search_arr = [].concat(unique_array);
                                    if(!data[i].external_emails){
                                        req_search_arr.push(['external_emails', translate('enter_text_placeholder'), 'multilevel']);
                                    }
                                } else {
                                    _.each(unique_array, function(item,index){
                                        if(_.include([translate('department_head'), translate('department_head_msp'), translate('reporting_manager')], unique_array[index][1]) || (unique_array[index][2] && unique_array[index][2] == 'multilevel'))
                                            req_search_arr.push(unique_array[index])
                                    });
                                }
                                this.includeApprovalLookupFields(obj, req_search_arr);
                                var translateString = obj.name == 'add_a_cc'
                                    ? (isMspModule ? 'msp_type_to_search_send_email_ticket_v2' : 'type_to_search_send_email_ticket_v2')
                                    : 'type_to_search_users';
                                _rule_temp.find('.filter-dropdown').html(JST[this.templatepath['dropdown']]({options: req_search_arr, type: 'value' }).trim()).find('ul').append(WF_UTILS.mutedSearchItem(translate(translateString)));
                            } else if(((department_search_enabled || isMspModule) && (this.department_fields.indexOf(obj.name) !== -1)) || obj.name === 'associated_asset_ids' || obj.name === 'impacted_service_ids' || D42WorkflowUtils.isAssociatedAssetAutocompleteField(obj.name)){
                                // make asi as search to support multi select dropdown autocomplete
                                _rule_temp.find('.filter-dropdown').html(JST[this.templatepath['dropdown']]({ options: [], type: 'req_search' }).trim()).find('ul').append(WF_UTILS.mutedSearchItem(I18n.t('js_translations.workflows.ph_search_departments'), obj.name));
                                if (!_.include(this.empty_condition_options, data[i].operator)){
                                    _rule_temp.find('.filter-autosuggest').parent().removeClass('prevent');
                                }
                            } else if(obj.name === 'wf_requester_groups' && !isMspModule){
                                if (!_.include(this.empty_condition_options, data[i].operator)){
                                    _rule_temp.find('.filter-autosuggest').parent().removeClass('prevent');
                                }
                            } else if(isMspModule && (WORKFLOW_CONSTANTS.MSP.CONTACT_AUTOCOMPLETE_FIELDS.includes(obj.name) || WORKFLOW_CONSTANTS.MSP.CLIENT_AUTOCOMPLETE_FIELDS.includes(obj.name))) {
                                // in msp mode, contact group and contact location is autocomplete
                                _rule_temp.find('.filter-dropdown').html(JST[this.templatepath['dropdown']]({ options: [], type: 'req_search' }).trim()).find('ul').append(WF_UTILS.mutedSearchItem(I18n.t('js_translations.workflows.search_'+ obj.name), obj.name));
                                if (!_.include(this.empty_condition_options, data[i].operator)){
                                    _rule_temp.find('.filter-autosuggest').parent().removeClass('prevent');
                                }
                            } else if(obj.name == 'user_id' && this.module == 'asset'){
                                _rule_temp.find('.filter-dropdown').html(JST[this.templatepath['dropdown']]({ options: [], type: 'req_search' }).trim()).find('ul').append(WF_UTILS.mutedSearchItem(translate('search_a_user')));
                                _rule_temp.find('.filter-autosuggest').parent().removeClass('prevent');
                            }else if((_.include(['tag_names', 'alert_tags', 'software_name', 'contract', 'remove_tag'], obj.name) || WF_UTILS.isServiceOrIntegration(obj.name) || _.include(WORKFLOW_CONSTANTS.LOOKUP_FIELD_TYPES, obj.field_type)) && (_.include(['ticket', 'task', 'change', 'alert', 'application_user', 'asset'], this.module))){
                                _rule_temp.find('.filter-dropdown').html(JST[this.templatepath['dropdown']]({ options: [], type: 'req_search' }).trim()).find('ul').append(WF_UTILS.mutedSearchItem(translate('autocomplete_type_more')));
                                if (!_.include(this.empty_condition_options, data[i].operator)){
                                    _rule_temp.find('.filter-autosuggest').parent().removeClass('prevent');
                                }
                            } else if (obj.name === 'generate_document') {
                                _rule_temp.find('.filter-dropdown')
                                    .html(JST[this.templatepath['doc_gen_dropdown_label']]())
                                    .append(JST[this.templatepath['dropdown']]({ options: [], type: 'req_search' }).trim())
                                    .find('ul').append(WF_UTILS.mutedSearchItem(translate('autocomplete_type_more')));
                                if (!_.include(this.empty_condition_options, data[i].operator)){
                                    _rule_temp.find('.filter-autosuggest').parent().removeClass('prevent');
                                }
                            } else if(obj.name === 'share_ticket_with' && this.module == 'ticket'){
                                var _this = this;
                                _.filter(unique_array, function(item,index){
                                    if(_this.shareTicketWithOptions.includes(unique_array[index][1]) || (unique_array[index][2] && unique_array[index][2] == 'multilevel'))
                                      req_search_arr.push(unique_array[index])
                                    });
                                _rule_temp.find('.filter-dropdown').html(JST[this.templatepath['dropdown']]({options: req_search_arr, type: 'value' }).trim()).find('ul').append(WF_UTILS.mutedSearchItem(translate('type_to_search_users')));
                            }
                            else{
                                var templatePath = obj.name == "associated_journey" ? 'group_dropdown' : 'dropdown';
                                _rule_temp.find('.filter-dropdown').html(JST[this.templatepath[templatePath]]({options: unique_array, type: 'value', name: obj.name, entityMeta: this.store.entity_meta }).trim());
                            }

                            if(!department_search_enabled && this.department_fields.indexOf(obj.name) !== -1){
                                if(!_.include(this.empty_condition_options, data[i].operator)){
                                    _rule_temp.find('.filter-autosuggest').parent().removeClass('prevent');
                                }
                            }else if((unique_array.length >=1 || req_init_arr.length >= 1) && data[i].name !== 'tag_names' && data[i].name !== 'alert_tags' && data[i].name !== 'wf_requester_groups'){
                              var isMSPDeptValueValid = isMspModule && this.ruletype === 'event' && data[i].name === 'department_id_value' && data[i].init_data.length === 2;
                              // In MSP mode for department_id_value's, prevent editing if the data is complete. ie from/to field is not empty,
                              // for other cases it should remove the prevent class and allow editing 
                              if (!isMSPDeptValueValid) {
                                _rule_temp.find('.filter-autosuggest').parent().removeClass('prevent');
                              }
                            }
                        }
                        var autocompleteFields = (isMspModule ? ['location', 'department', 'department_id_value', 'client_display_id'] : []).concat(WORKFLOW_CONSTANTS.AUTOCOMPLETE_FIELDS)
                        // throw validation error for single value
                        var getValuesMethod = obj.name == 'associated_journey' ? this.getNestedArray : this.getArray;
                        if(data[i].value && this.getArrayIfString(data[i].value).length == 1 && 
                            $.inArray((data[i].value instanceof Array ? data[i].value[0] : data[i].value), getValuesMethod.call(this, obj.choices)) == -1 && 
                            !(_.include(autocompleteFields, obj.name)) && 
                            !_.include(WORKFLOW_CONSTANTS.LOOKUP_FIELD_TYPES, obj.field_type)
                        ){
                            var isReader = data[i].parent_type && (['reader', 'subflow', 'input'].includes(data[i].parent_type)) &&
                                            $.inArray(data[i].multilevel_key, this.getArray(obj.choices)) != -1;
                            // Check if the approval Email has reader data [which comes separately - won't come with the regular value params]
                            if(!isReader && !data[i].readers && !data[i].sr_lookup_fields && !(data[i].lookup_data && Object.keys(data[i].lookup_data).length) && ! window.isWaasBasedAssetWorkflow) {
                                _rule_temp.find('.end').before('<label class="filter-error">'+translate('invalid_filter')+'</label>');
                            }else if(((data[i].init_data && data[i].init_data.length) != (data[i].value && data[i].value.length)) && _.include(WORKFLOW_CONSTANTS.LOOKUP_FIELD_TYPES, obj.field_type) ){
                                _rule_temp.find('.end').before('<label class="filter-error">'+translate('invalid_filter')+'</label>');
                            }

                        }

                        // throw error if value array is empty
                        if(obj.domtype === 'multiple_select' && _.include(['includes', 'does_not_include'], data[i].operator)){
                            // throw error if all the values are deleted
                            if(_.isEmpty(data[i].value)){
                                 !_rule_temp.find('.filter-error').length && _rule_temp.find('.end').before('<label class="filter-error">'+translate('invalid_filter')+'</label>');
                            }

                            var getValuesMethod = obj.name == 'associated_journey' ? this.getNestedArray : this.getArray;

                          if(!_.isEmpty(data[i].value) && !_.isEmpty(_.difference(data[i].value, _.filter(getValuesMethod.call(this, obj.choices), function(e){ return _.include(data[i].value, e) })))){
                                !_rule_temp.find('.filter-error').length && _rule_temp.find('.end').before('<label class="filter-error">'+translate('invalid_filter')+'</label>');
                            }
                        }
                    }
                    // Handle error case for Waas Based Asset Workflow
                    if(this.ruletype=='condition' && window.isWaasBasedAssetWorkflow ){
                        let hasValidationError = false;
                        
                        if(data[i].name == 'user_id'){
                            if(Array.isArray(data[i].value)) {
                                if(!data[i].user_name || data[i].user_name.length != data[i].value.length) {
                                    hasValidationError = true;
                                }
                            }else if(!data[i].user_name) {
                                hasValidationError = true;
                            }
                        }
                        if(WORKFLOW_CONSTANTS.WAAS_ASSET_WF_AUTOCOMPLETE_FIELDS.includes(obj.name)){
                            if(Array.isArray(data[i].value)) {
                                if(data[i].display_value.length != data[i].value.length) {
                                    hasValidationError = true;
                                }
                            }else if(!data[i].display_value) {
                                hasValidationError = true;
                            }
                        }
                        
                        if(hasValidationError) {
                            _rule_temp.find('.end').before('<label class="filter-error">'+translate('invalid_filter')+'</label>');
                        }
                    }

                    if(this.ruletype === 'action' && window.isWaasBasedAssetWorkflow && obj.name === "service_level") {
                        if(!data[i].display_value) {
                            _rule_temp.find('.end').before('<label class="filter-error">'+translate('invalid_filter')+'</label>');
                        }
                    }

                    if(obj.domtype == 'dependent_multiselect' && this.module === 'change' && obj.name == "send_approval_mail"){
                        if (Array.isArray(obj.choices)) {
                            var value = [];
                            var approval_list = ["cab_data", "user_data"];
                            for(var a=0; a < approval_list.length; a++){
                                if(data[i].value[approval_list[a]]){
                                    value = value.concat(data[i].value[approval_list[a]]);
                                }
                            }

                            var unique_array = this.filterChoices(obj.choices, value);
                            _rule_temp.find('.filter-dropdown').html(JST[this.templatepath['dropdown']]({
                                options: unique_array,
                                type: 'value'
                            }).trim()).find('ul li').filter('[name="-1"]').addClass('avoid');
                            if (unique_array.length >= 1) {
                                _rule_temp.find('.filter-autosuggest').parent().removeClass('prevent');
                            }
                        }
                    }

                    // handle error case when a selected option is deleted
                    if(obj.domtype == 'business_hours_dropdown'){
                        if(obj.business_hours_choices.length > 0){
                            var _has_value = this.hasChoice(data[i].business_hours_id, this.getArray(obj.business_hours_choices));
                        }

                        // choices available and not selected
                        if(obj.business_hours_choices.length > 0 && (!data[i].business_hours_id || !_has_value)){
                            _rule_temp.find('.filter-dropdown').html(JST[this.templatepath['dropdown']]({options: this.addToObj(obj.business_hours_choices), type: 'value' }).trim());
                            _rule_temp.find('.filter-autosuggest').parent().removeClass('prevent');
                        }
                    }

                    // handle error for generate document
                    if (obj.name === 'generate_document') {
                        this.validateGenerateDocumentData(_rule_temp.find('.controls'), true);
                    }

                    if(obj.name == 'subject' || ['paragraph', 'rich_text'].includes(obj.domtype)){
                        _rule_temp.find('.filter-selected:last').addClass('filter-selected-block');
                    }

                    // handle uninstalled apps
                    if(workflowModal.orchestration_feature && obj.category_id && obj.domtype == undefined){
                        obj.domtype = 'dropdown';
                        obj.choices = [];
                    }
                    // handle error case when a selected option is deleted
                    if((obj.domtype == 'dropdown' || obj.domtype == 'dropdown_with_cls' || obj.domtype == 'dropdown_blank') && this.ruletype != 'event'){

                        if(!(["set_requester", "set_request_for"].includes(obj.name) && data[i].sr_lookup_fields)){
                            this.handleInvalidValues(_rule_temp, obj, data[i].value, data[i]);
                        }
                        // make asi as search to support dropdown autocomplete
                        if (((department_search_enabled || isMspModule) && (this.department_fields.indexOf(obj.name) !== -1) ||  obj.name === 'associated_asset_ids' || obj.name === 'impacted_service_ids' || D42WorkflowUtils.isAssociatedAssetAutocompleteField(obj.name)) && this.ruletype == 'condition'){
                            _rule_temp.find('.filter-dropdown').html(JST[this.templatepath['dropdown']]({ options: [], type: 'req_search' }).trim()).find('ul').append(WF_UTILS.mutedSearchItem(I18n.t('js_translations.workflows.ph_search_departments'), obj.name));
                        }else if (_.include(WORKFLOW_CONSTANTS.LOOKUP_FIELD_TYPES, obj.field_type) && _.include(['ticket', 'task', 'alert', 'asset'], this.module) ) {
                            _rule_temp.find('.filter-dropdown').html(JST[this.templatepath['dropdown']]({ options: [], type: 'req_search' }).trim()).find('ul').append(WF_UTILS.mutedSearchItem(translate('autocomplete_type_more')));
                        } else if (isMspModule && this.ruletype === 'condition' && (WORKFLOW_CONSTANTS.MSP.CONTACT_AUTOCOMPLETE_FIELDS.includes(obj.name) || WORKFLOW_CONSTANTS.MSP.CLIENT_AUTOCOMPLETE_FIELDS.includes(obj.name))) {
                            _rule_temp.find('.filter-dropdown').html(JST[this.templatepath['dropdown']]({ options: [], type: 'req_search' }).trim()).find('ul').append(WF_UTILS.mutedSearchItem(I18n.t('js_translations.workflows.search_' + obj.name), obj.name));
                        }
                    }

                    if(this.ruletype == 'condition'){
                        //here we will restrict type of allowed operators
                        var allowed_operators = ['is','is_not'];
                        if(obj.operatortype == 'email' && ($.inArray(data[i].operator, allowed_operators) != -1)){
                            _rule_temp.find('.dom-value-input').addClass('email');
                        } 
                        if(obj.domtype == 'url' && ($.inArray(data[i].operator, allowed_operators) == -1)){
                            _rule_temp.find('.dom-value-input').removeClass('url');
                        }
                        else if((obj.name == 'associated_asset_ids' || obj.name === 'impacted_service_ids' || D42WorkflowUtils.isAssociatedAssetAutocompleteField(obj.name)) && !_.include(this.empty_condition_options, data[i].operator) && obj.choices.length == 0){
                            _rule_temp.find('.end').before('<label class="filter-error">'+translate('invalid_filter')+'</label>');
                        }
                    }

                    if (this.ruletype == 'condition' && obj.operatortype == 'reader') {
                        if (!obj.is_enhanced_reader_field) {
                            var enhancement_marker = _rule_temp.find('input[name="is_enhanced_reader_field"]');
                            var lookup_type_element = _rule_temp.find('input[name="lookup_type"]');
                            if (enhancement_marker.length) enhancement_marker.remove();
                            if (lookup_type_element.length) lookup_type_element.remove();
                        }
                    }

                    if(obj.domtype == 'single_email' && obj.name == 'add_a_cc' && this.ruletype == 'action'){
                        _rule_temp.find('.dom-value-input').addClass('email');
                    }

                    if(window.isWaasBasedAssetWorkflow && obj.name == 'department_id'){
                            if(Array.isArray(data[i].value)) {
                                if(data[i].department_name.length != data[i].value.length) {
                                    _rule_temp.find('.end').before('<label class="filter-error">'+translate('invalid_filter')+'</label>');
                                }
                            }else{
                                if(!data[i].department_name) {
                                    _rule_temp.find('.end').before('<label class="filter-error">'+translate('invalid_filter')+'</label>');
                                }
                            }
                    }else if(obj.name == 'department_id' && obj.domtype == 'autocomplete' && data[i].department_name == null){
                        _rule_temp.find('.end').before('<label class="filter-error">'+translate('invalid_filter')+'</label>');
                    }

                    if(this.ruletype == 'event'){
                        if(obj.type == 2 && obj.domtype == 'dropdown' && ($.inArray(data[i].from,this.getArray(obj.choices)) == -1 || $.inArray(data[i].to,this.getArray(obj.choices)) == -1)){
                            this.attachFilter();
                            $('.filter:last').closest('.controls').find('.end').before('<label class="filter-error">'+translate('invalid_filter')+'</label>');
                        }else if (obj.type == 2 && _.include(WORKFLOW_CONSTANTS.LOOKUP_FIELD_TYPES, data[i].field_type) && data[i].init_data.length != 2){
                            this.attachFilter();
                            $('.filter:last').closest('.controls').find('.end').before('<label class="filter-error">'+translate('invalid_filter')+'</label>');
                        }else{
                            rules.append(_rule_temp);
                        }
                    }else{
                        rules.append(_rule_temp);
                        // Handle Invalid Value check for Custom text, number and paragraph
                        if (data[i].hasOwnProperty('date_field')) {
                            data[i].field_type = 'custom_date' // adding field type as custom date to populate rhs dropdown choices
                        }
                        if(FilterMethods.canShowCustomInputDropdown.call(this, data[i].field_type, data[i].name) && data[i].field_type != 'date_time' && data[i].field_type != 'date') {

                            FilterMethods.setCustomInputCompChoice.call(this, data[i], obj.choices);
                            this.handleInvalidValues(_rule_temp, obj, data[i].value, data[i])
                        }
                    }

                    if(obj.domtype == 'multiple_select_subconditions' || obj.domtype == 'autocomplete_multiple_select_subconditions'){
                        var sub_rule = rules.find('.filter-wrapper.condition:last');
                        sub_rule.append($(JST[this.templatepath['elements']]({ type: 'multiple_select_subconditions', context: this }).trim()));
                        
                        var _sub_hash = this.addToHash(this.addToObj(obj.choices));
                        // populate sub condition dropdown
                        if(Array.isArray(data[i].value)){
                            for(var z=0; z < data[i].value.length; z++){
                                if((obj.name === 'software_name' && $.inArray(data[i].value[z], obj.choices) != -1) || $.inArray(data[i].value[z], this.getArray(obj.choices)) != -1){
                                    if(data[i].id_name_mapping !== undefined){
                                        sub_rule.find('.sub_conditions_dropdown').append('<li class="" id="'+data[i].value[z]+'" name="'+ data[i].value[z] +'">'+ data[i].id_name_mapping[data[i].value[z]] +'</li>');
                                    }else{
                                        sub_rule.find('.sub_conditions_dropdown').append('<li class="" name="'+ _sub_hash.get(data[i].value[z]).name +'">'+ _sub_hash.get(data[i].value[z]).value +'</li>');
                                    }
                                }
                            }
                        }else{
                            if($.inArray(data[i].value, this.getArray(obj.choices)) != -1){
                                sub_rule.find('.sub_conditions_dropdown').append('<li class="" name="'+ _sub_hash.get(data[i].value).name +'">'+ _sub_hash.get(data[i].value).value +'</li>');
                            }
                        }

                        for(var key in data[i].subconditions){
                            var text = sub_rule.find('.filter .filter-selected[value="'+key+'"]').text();
                            var sub_div = $('<div class="subcondition" data-id="'+key+'" id="subcondition_'+key+'" data-item-id="'+key+'"></div>').append('<p class="subcondition_name">'+text.trim()+'</p>');
                            sub_rule.find('.sub_conditions_rules').append(sub_div);
                        }
                        for(var key in data[i].subconditions){
                            var _data = data[i].subconditions[key];
                            var _data_hash = this.addToHash(_data.choices);
                            subconditions_hash.set(parseInt(key), _data.choices);
                            for(var k = 0; k < _data.edit_data.length; k++){
                                var e = _data.edit_data[k];
                                var sub_condition = $('<div />').addClass('control-group filter-wrapper sub-condition');
                                var _temp_sub = jQuery.extend(true, {}, _data_hash.get(e.name));
                                if(_temp_sub && !_.isEmpty(_temp_sub)){
                                    if(['custom_lookup_bigint', 'custom_multi_lookup'].include(e.field_type) || e.name == 'stage') {
                                        Array.prototype.push.apply(_temp_sub.choices, e.meta_data);
                                    }
                                    if(_.include(this.include_condition_options, e.operator)){
                                        _temp_sub.domtype = 'multiple_select';
                                    }
                                    _temp_sub =  $.extend(true, {}, _temp_sub);
                                    _temp_sub._id = 'filter_sub_'.concat(k).concat('_').concat(Math.floor(Math.random()*10000));
                                    sub_condition.attr('data-id', _temp_sub._id);
                                    sub_condition.append($(JST[this.templatepath['edit_populate']]({context: this, obj: _temp_sub, data: e, type: 'subcondition', module: 'module'}).trim()));

                                    if(['paragraph', 'rich_text'].includes(_temp_sub.domtype)){
                                        sub_condition.find('.filter-selected:last').addClass('filter-selected-block');
                                    }

                                    if (_temp_sub.field_type == 'custom_date' && e.name != 'filter-date' && $.inArray(e.operator, workflowPristineData.op_types.date.relative_values) == -1 && $.inArray(e.operator, ['is_empty', 'is_not_empty']) == -1) {
                                        this.handleInvalidValues(sub_condition, _temp_sub, e.value, e);
                                    }

                                    var _current_sub_condition_hash = this.addToHash(_data.choices).get(_data.edit_data[k].name);
                                    if(_current_sub_condition_hash && (_current_sub_condition_hash.field_type == 'custom_dropdown' || (['custom_lookup_bigint', 'custom_multi_lookup'].include(_current_sub_condition_hash.field_type) && _temp_sub.domtype == 'multiple_select'))){
                                        if(($.inArray(_data.edit_data[k].value.toString() , this.getArray(_current_sub_condition_hash.choices)) == -1) && _temp_sub.domtype !== 'multiple_select'){
                                            sub_condition.find('.filter-dropdown').html(JST[this.templatepath['dropdown']]({options: _current_sub_condition_hash.choices, type: 'value' }).trim());
                                            sub_condition.find('.filter-autosuggest').parent().removeClass('prevent');
                                            sub_condition.find('.end').before('<label class="filter-error">'+translate('invalid_filter')+'</label>');
                                        // support multiselect for subconditions (edit case) and handle error's
                                        }else if(_temp_sub.domtype === 'multiple_select'){
                                            var _current_sub_condition_hash_choices = _.filter(_current_sub_condition_hash.choices, function(el){ return !_.include(e.value, el[0]) });
                                            sub_condition.find('.filter-dropdown').html(JST[this.templatepath['dropdown']]({options: _current_sub_condition_hash_choices, type: 'value' }).trim());
                                            // do not show asi input if all options are selected
                                            if(_current_sub_condition_hash_choices.length){
                                                sub_condition.find('.filter-autosuggest').parent().removeClass('prevent');
                                            }
                                            if(!_.isEmpty(_.difference(e.value, this.getArray(_temp_sub.choices)))){
                                                sub_condition.find('.end').before('<label class="filter-error">'+translate('invalid_filter')+'</label>');
                                            }
                                        }
                                    }

                                    sub_rule.find('#subcondition_'+ key).append(sub_condition);

                                    if(sub_rule.find('#subcondition_'+ key).find('.sub-condition').length > 1){
                                        sub_condition.find('.icon-minus').append('<span class="and">'+translate('text_and')+'</span>');
                                    } 
                                }else{
                                    // populate empty filter if data not available
                                    var _empty_rule = JST[this.templatepath['rule']]({obj:obj, ruletype: 'subcondition', module: '', options: _data.choices});
                                    var _empty_rule_wrap = $('<div data-id="'+ 'filter_sub_'.concat(k).concat('_').concat(Math.floor(Math.random()*10000)) +'" class="control-group filter-wrapper sub-condition" />').append(_empty_rule);
                                    _empty_rule_wrap.find('.end').before('<label class="filter-error">'+translate('invalid_filter')+'</label>');
                                    sub_rule.find('#subcondition_'+ key).append(_empty_rule_wrap);    
                                }
                            }
                        }
                    }

                    // Edit flow - Add subconditions elements to the filter
                    if(this.isAggregateCondnModule(data[i].evaluate_on) && data[i].subconditions && Object.keys(data[i].subconditions).length){
                        var subRuleEl = rules.find('.filter-wrapper.condition:last');
                        var subId = Object.keys(data[i].subconditions)[0];
                        var condType = data[i].evaluate_on;
                        var subDivEl = $('<div class="subcondition" data-id="'+condType+'" id="subcondition_'+condType+'" data-item-id="'+subId+'"></div>');
                        var _subConditionsData = data[i].subconditions[subId];
                        var choices = workflowPristineData['conditions'][condType];
                        var unSupportedSubConditionOptions = WORKFLOW_CONSTANTS.UNSUPPORTED_OPTIONS_SUB_CONDITION[condType];
                        // Hide the option incase if it is not supported in sub condition dropdown
                        if (unSupportedSubConditionOptions) {
                            choices = _.filter(choices, function(option) { return !unSupportedSubConditionOptions.includes(option.name) });
                        }
                        var _subConditionsData_hash = this.addToHash(choices);
                        
                        // Append the subconditions wrapper to the filter wrapper element
                        subRuleEl.append($(JST[this.templatepath['elements']]({ type: 'single_select_subconditions', context: this, evaluate_on: data[i].evaluate_on }).trim()));
                        subRuleEl.find('.sub_conditions_rules').append(subDivEl);

                        subconditions_hash.set(data[i].evaluate_on, choices);

                        // Loop through the sub conditions data and add filter to the subRuleEl element
                        for(var k = 0; k < _subConditionsData.length; k++){
                            var e = _subConditionsData[k];
                            var subConditionEl = $('<div />').addClass('control-group filter-wrapper sub-condition');
                            var _temp_sub = jQuery.extend(true, {}, _subConditionsData_hash.get(e.name));
                            if(_temp_sub && !_.isEmpty(_temp_sub)) {
                                _temp_sub._id = 'filter_sub_'.concat(k).concat('_').concat(Math.floor(Math.random()*10000));
                                subConditionEl.attr('data-id', _temp_sub._id);
                                subConditionEl.append($(JST[this.templatepath['edit_populate']]({context: this, obj: _temp_sub, data: e, type: 'subcondition', module: 'module'}).trim()));
                                subRuleEl.find('#subcondition_'+ condType).append(subConditionEl);
                                if(subRuleEl.find('#subcondition_'+ condType).find('.sub-condition').length > 1){
                                    subConditionEl.find('.icon-minus').append('<span class="and">'+translate('text_and')+'</span>');
                                } 
                            } else{
                                // populate empty filter if data not available
                                var _emptyRule = JST[this.templatepath['rule']]({obj:obj, ruletype: 'subcondition', module: '', options: choices});
                                var _emptyRuleWrap = $('<div data-id="'+ 'filter_sub_'.concat(k).concat('_').concat(Math.floor(Math.random()*10000)) +'" class="control-group filter-wrapper sub-condition" />').append(_emptyRule);
                                _emptyRuleWrap.find('.end').before('<label class="filter-error">'+translate('invalid_filter')+'</label>');
                                subRuleEl.find('#subcondition_'+ condType).append(_emptyRuleWrap);    
                            }
                        }
                    }

                    if(obj.name == 'send_approval_mail'){
                        if(obj.domtype == 'dependent_multiselect'){
                            rule = rules.find('.filter-wrapper.action:last');
                            var approval_section = $(JST[this.templatepath['elements']]({ type: 'itil_send_approval_mail', context: this }).trim());
                            if (data[i].value["cab_data"]) {
                                var cab_list = [];
                                var cab_users = data[i].value["cab_data"];
                                if (Array.isArray(cab_users)) {
                                    for (var j = 0; j <= cab_users.length; j++) {
                                        if (obj.nested_choices[cab_users[j]]) {
                                            cab_list.push(obj.nested_choices[cab_users[j]]);
                                        }
                                    }
                                } else {
                                    if (obj.nested_choices[cab_users]) {
                                        cab_list.push(obj.nested_choices[cab_users]);
                                    }
                                }
                                this.handleCABApproval(rule.find('.cond-rule-filter'), approval_section, cab_list, {
                                    agents: data[i].value["cab_agents"],
                                    approval_type: data[i].approval_type
                                });
                                this.handleInvalidValues(_rule_temp, obj, data[i].value["cab_data"], data[i]);
                                if(data[i].value["user_data"]){
                                    this.handleInvalidValues(_rule_temp, obj, data[i].value["user_data"], data[i]); 
                                } 
                            }else if(data[i].value["user_data"]){
                                this.handleInvalidValues(_rule_temp, obj, data[i].value["user_data"], data[i]); 
                            } else {
                                var _key;
                                var nestedChoicesData;
                                var cabAgentsData;
                                var dataObj = data[i];
                                if(Array.isArray(dataObj.value)){
                                    _key = Object.keys(dataObj.value)[0]; // persisting the same logic as object as it is the old code and the this _key is being used at many places
                                    if(dataObj['cab_agents']){
                                        _key = dataObj.value;
                                    }
                                    nestedChoicesData = dataObj.value.reduce(function(accumulator, current){
                                        if(obj.nested_choices[current]){
                                            return accumulator.concat(obj.nested_choices[current]);
                                        }
                                        return accumulator;
                                    }, []);
                                    cabAgentsData = dataObj['cab_agents'];
                                    nestedChoicesData = nestedChoicesData.length === 0 ? undefined : nestedChoicesData;
                                } else {
                                    if (typeof dataObj.value == 'object') {
                                        _key = Object.keys(dataObj.value)[0];
                                        cabAgentsData = dataObj.value[_key];
                                    } else {
                                        _key = dataObj.value;
                                        cabAgentsData = dataObj['cab_agents'];
                                    }
                                    nestedChoicesData = obj.nested_choices[_key];
                                }
                                this.handleCABApproval(rule.find('.cond-rule-filter'), approval_section, nestedChoicesData, {
                                    agents: cabAgentsData,
                                    approval_type: dataObj.approval_type
                                });
                                this.handleInvalidValues(_rule_temp, obj, _key, dataObj);
                            }
                            if (data[i].value["reader_data"] !== undefined && !Array.isArray(data[i].value["reader_data"])) {
                                var reader_cab_choice = false;
                                for (var j = 0; j < obj.choices.length; j++) {
                                    if (_.include(obj.choices[j], data[i].readers[0].id)) {
                                        var reader_choice_data = obj.choices[j][3];
                                        for (var k = 0; k < reader_choice_data.length; k++) {
                                            if (reader_choice_data[k].name === data[i].readers[0].value && reader_choice_data[k].source === "cab") {
                                                reader_cab_choice = true
                                            }
                                        }
                                    }
                                }
                            }

                            rule.find('.end').before(approval_section);
                            //Check to display 'to be approved by' dropdown
                            var all_data = [];
                            if (data[i].value["user_data"]) {
                                all_data = all_data.concat(data[i].value["user_data"]);
                            }
                            if (data[i].value["reader_data"]) {
                                all_data = all_data.concat(data[i].value["reader_data"]);
                            }
                            if (data[i]['lookup_data']) {
                                all_data = all_data.concat(data[i]['lookup_data']);
                            }
                            var hasOwnerOfImpactedServices = Array.isArray(data[i].value["user_data"]) ? (data[i].value["user_data"].indexOf(WORKFLOW_CONSTANTS.OWNER_OF_IMPACTED_SERVICES) !== -1) :  (data[i].value["user_data"] === WORKFLOW_CONSTANTS.OWNER_OF_IMPACTED_SERVICES);
                            //need to populate to be approved by dropdown only when no of agents is >= 2
                            if ((!Array.isArray(data[i].value["cab_agents"])) && all_data.length >= 2 || reader_cab_choice || hasOwnerOfImpactedServices) {
                                rule.find('.end').before(JST[this.templatepath['elements']]({ type: 'send_approval_mail', context: this}).trim());
                                rule.find('.approval_choice_select').select2({minimumResultsForSearch: 10});
                            }
                        }else{
                            var from_section = $(JST[this.templatepath['elements']]({ type: 'send_approval_mail_from', context: this, obj: obj,data: data[i], module: this.module, id: i}).trim());
                            from_section.find('select').val(data[i].email_from); 
                            rules.find('.filter-wrapper.action:last').find('.end').before(from_section);
                            if(Array.isArray(data[i].value)){
                                rule = rules.find('.filter-wrapper.action:last');
                                var approval_section = $(JST[this.templatepath['elements']]({ type: 'send_approval_mail', context: this}).trim());
                                approval_section.find('select').val(obj.value);
                                rule.find('.end').before(approval_section);
                            }
                        }
                        this.showOnboardingInfo(obj.name, _rule_temp.find('.end'));
                    }

                    if(this.ruletype === 'orchestration') {
                        rule = rules.find('.filter-wrapper.orchestration:last');
                        contextNodeService.renderOrcPayloadSection.call(this, {
                            appName: data[i].app_name,
                            action: data[i].value,
                            data: data[i],
                            endEl: rule.find('.end'),
                            editMode: true
                        });
                    }

                    if (window.approvalGroupMigrationEnabled && data[i].name == 'send_approval_mail') {
                        if (data[i].group_name) {
                            rule = rules.find('.filter-wrapper.action:last');
                            rule.find('.end').before('<input type="hidden" name="group_name" value="' + data[i].group_name + '" />');
                        }
                    }
                }else{
                    $("#action_performed_on").val(this.editdata.performer|| "");
                    this.attachFilter();
                    $('.filter:last').closest('.controls').find('.end').before('<label class="filter-error">'+translate('invalid_filter')+'</label>');
                }
                if(obj.state === 2) {
                    //  Archived field
                    $('.filter:last').closest('.controls').find('.end').before('<label class="filter-error">'+translate('archived_error_message')+'</label>');
                }
            }
            if(this.ruletype == 'condition') {
                FilterMethods.fetchModuleSpecific();
                if(this.editdata.performer === 'exp'){
                    handleExpressionModal();
                }
            }
            if (this.ruletype == 'schedule') {
                obj = {context: this, page_type: 'edit', data: data};
                $(this.modal_body).find('#schedule_event_form').append(JST[this.templatepath['schedule']](obj));
            }

            if (this.shouldCheckApprovalConflictActions()) {
                this.handleApprovalConflictActions();
            }

            this.runPostLoop();
            this.editdata = null;

            // Copy rules
            if(is_copy_node){
                jQuery('#workflow-body #workflow-label').attr('value', function(){ return translate("copy_of") + this.value });
            }
            if(!current_opened_node.hasClass('copy-source-node')) // clear it for normal case
                workflowPristineData.cloned_node_data = null;

        },
        applySendEmailToOptions : function(select_element, choices, email_options) {
            select_element.select2({
                place_holder: translate('enter_or_select_placeholder'),
                closeOnSelect : false,
                multiple: true,
                allowClear: true,
                ajax: {
                    url: "/search/autocomplete/agents_and_requesters",
                    dataType: 'json',
                    data: function (term) {
                        return { q: term }
                    },
                    results: function(data){
                        _.filter(choices, function(item){
                            data.push({'id': item[0].toString(), 'name': item[1] });
                    });
                    data.push({'sep': true , 'text': translate('type_to_search_users')})
                    return {results: data};
                    }
                },
                initSelection : function (element, callback) {
                    var data = email_options && email_options.split(',') || [];
                    var options = [];
                    data && _.filter(choices, function(item){
                        if(data.indexOf(item[0].toString()) != -1){
                            options.push({'id': item[0].toString(), 'name': item[1] });
                        }
                    });
                    if(options!= null){
                      callback(options);
                    }
                },
                formatResult: this.reqOptions,
                formatSelection: this.reqOptions
            });
        },
        applySendEmailToOptionsChanges : function(select_element, choices, email_options, additionalData) {
            var modName = this.module;
            var additionalData = additionalData || [];
            var self = this;
            if (modName === 'ticket' && this.showLocalActions() && !isMspModule){
                var sr_fields = this.itemLookupFields;
                choices.push(sr_fields);
            }
            
            choices.push(['external_emails', translate('enter_text_placeholder'), 'multilevel'])

            select_element.multistageSelect2({
                place_holder: translate('enter_or_select_placeholder'),
                closeOnSelect : false,
                multiple: true,
                allowClear: true,
                ajax: {
                    type: 'get',
                    url: "/search/autocomplete/users_and_groups",
                    dataType: 'json',
                    contentType: 'application/json',
                    data: function (term) {
                        var params = {
                            q: term,
                            include_cab: (modName === "change"),
                            include_rg: true,
                            include_ag: modName != 'alert',
                        }
                        if( isMspModule ) {
                            params['include_workspaces'] = true
                            if (workflowModal.workspace_data.current !== workflowModal.workspace_data.global) {
                                params['belongs_to_workspace_id'] = workflowModal.workspace_data.current
                            }
                        }
                        return params;
                    },
                    results: function(data){
                        if(modName === 'alert') {
                            var agents_text = I18n.t('js_translations.group_agent.agents');
                            data = _.filter(data, function(obj) {
                                return obj.text.toLowerCase() === agents_text.toLowerCase();
                            });
                        }
                        _.filter(choices, function(item){
                            if(item[2] && item[2] == 'multilevel') {
                                data.push({
                                    'id': item[0].toString(),
                                    'name': item[1],
                                    'group': item[2],
                                    'fields': (item[4] == 'ticket_fields' || item[4] == 'change_fields') ? item[3] : contextNodeService.filterReaderFieldsOnTypes(item[3], self.dom && self.dom.data)
                                })
                            } else if( item[1] && item[1] === 'serviceItemLookup') {
                                data.push({
                                    'id': item[0].toString(),
                                    'name': item[0],
                                    'group': item[1]
                                });
                            } else {
                                data.push({'id': item[0].toString(), 'name': item[1] });
                            }
                        });
                        if(modName == "ticket"){
                            data.push({'sep': true , 'text': I18n.t('js_translations.type_to_search_send_email_ticket_v2')});
                        }
                        else if(modName == "change" || modName == "asset"){
                            data.push({'sep': true , 'text': I18n.t('js_translations.type_to_search_send_email_v2')});
                        }
                        else if(modName == 'alert') {
                            data.push({'sep': true , 'text': I18n.t('js_translations.autocomplete_text1')})
                        }
                        else if(modName === 'application_user') {
                            data.push({'sep': true , 'text': I18n.t('js_translations.type_to_search_software_user')})
                        }
                        return {results: data};
                    }
                },
                initSelection : function (element, callback) {
                    var options = [];
                    var email_field = element.attr('name');
                    email_options = additionalData[email_field];
                    additionalData.init_data = additionalData.init_data || {};
                    var initData = additionalData.init_data[email_field + '_info'];
                    if (typeof(email_options) === "object"){
                        var data = email_options || [];
                        // data - keys: user, rg_list, cab
                        Object.keys(data).forEach(function(value) {
                            var email_data = data[value].toString().split(",");
                            email_data && _.filter(choices, function(item){
                                if(email_data.indexOf(item[0].toString()) != -1){
                                    if(item[2] && item[2] == 'multilevel') {
                                        $.each(additionalData['readers'], function(i, field) {
                                            if((field.id == item[0] && !field.fieldName) || (field.fieldName == email_field && field.id == item[0] && email_data.indexOf(field.id) != -1)) {
                                                var opt = {
                                                    'type': value,
                                                    'name': field.name,
                                                    'id': item[0],
                                                    'group': item[2],
                                                    'fields': item[3],
                                                    'value': field.value
                                                }
                                                options.push(opt);
                                            }
                                        });
                                        // opt['text'] = additionalData['readers'][item[0]]['name'];
                                    } else {
                                        var additionalInitInfo = additionalData.init_data[value + '_info'];
                                        var initData = _.find(additionalInitInfo, info => info.id.toString() === item[0].toString()) || {};
                                        var opt = {'id': (value == "rg_list" || value == 'ag_list') ? item[0] : item[0].toString(),
                                               'name': item[1],
                                               'type': value,
                                               'belongs_to_workspaces': initData.belongs_to_workspaces,
                                               'workspace': initData.workspace
                                              };
                                        options.push(opt);
                                    }
                                } else if(item[1] && item[1] === 'serviceItemLookup' && value === 'sr_lookup_fields'){
                                    $.each(email_options.sr_lookup_fields, function(id, field){
                                        $.each(field, function(i, val){
                                          var additionalInitInfo = additionalData.init_data[value + '_info'];
                                          var initData = _.find(additionalInitInfo, ['id', item[0]]) || {};
                                            var opt = {
                                                'type': value,
                                                'name': val.name,
                                                'id': 'serviceItemLookup_'+id,
                                                'itemId': id,
                                                'group': 'serviceItemLookup',
                                                'value': val.value,
                                                'belongs_to_workspaces': initData.belongs_to_workspaces,
                                                'workspace': initData.workspace
                                            }
                                            options.push(opt);
                                        });
                                    });
                                } else if (item[2] && item[2] == 'multilevel' && item[4] && (item[4] == 'ticket_fields' || item[4] == 'change_fields') && email_options && email_options.lookup_data){
                                  $.each(email_options.lookup_data, function(i, val){
                                    options.push(val)
                                  });
                                }
                            });
                            if(value === 'external_emails' && data[value].length ) {
                                options.push({id: 'external_emails', type: 'external_emails', name: data[value]})
                            }
                        });
                    } else{
                        var data = email_options && email_options.split(',') || [];
                        data && _.filter(choices, function(item){
                            if(data.indexOf(item[0].toString()) != -1){
                                var initialData = _.find(initData, function(init_val) {
                                  return item[0].toString() === init_val.id.toString()
                                }) || {};
                                options.push({'id': item[0].toString(), 'name': item[1], 
                                  belongs_to_workspaces: initialData.belongs_to_workspaces,
                                  workspace: initialData.workspace,
                                 });
                            }
                        });
                    }
                    if(options!= null){
                      callback(options, additionalData);
                    }
                },
                formatResult: isMspModule ? this.reqOptionWithClentInfo.bind(this) : this.reqOptions,
                formatSelection: isMspModule ? WF_UTILS.selectedOptionWithClient : this.reqOptions,
                formatResultCssClass: this.setMultiOptionClass
            });
        },

        concatSrItemLookupChoice: function(choices) {
            if (this.module === 'ticket' && this.showLocalActions()){
                var srItemLookup = this.itemLookupFields;
                var alreadyExists = false;

                jQuery.each(choices, function(index, choice) {
                    if (choice[1] === srItemLookup[1]) {
                        alreadyExists = true;
                        return false;
                    }
                });

                if (!alreadyExists) {
                    choices.push(srItemLookup);
                }
            }
        },

        sendApprovalMailToSelect2Init: function(inputEl, choices, initSelection) {
            var staticData = [];
            var isChangeModule = this.module === 'change';

            if (window.isLoop) {
                const loopData = workflowModal.wfLoopConfig.data;
                if (loopData.type === 'for-each') {
                    const loopFields = [];
                    jQuery.extend(true, [], workflowModal.wfLoopConfig.nodeMeta.fields).each((field) => {
                        if (field.visible !== false && _.include(['agents', 'requesters', 'all_users'], field.data_source)) {
                            field.visible = true
                            loopFields.push(field);
                        }
                    });
                    if (loopFields.length) {
                        const loopPrefix = `${WORKFLOW_CONSTANTS.PREFIX_ID_NODE_MAP.LOOP_BLOCK}${loopData.prefix}`;
                        staticData.push({
                            id: loopPrefix,
                            name: `${loopPrefix} - ${loopData.name}`,
                            type: 'loop_data',
                            group: 'multilevel',
                            fields: loopFields
                        });
                    }
                }
            }

            _.each(choices, function(item) {
                if (item[1] === '<hr/>') {
                    return;
                }

                var entry = { id: item[0].toString(), name: item[1] };

                if (item[2] === 'multilevel') {
                    entry.group = item[2];
                    entry.fields = (item[4] === 'ticket_fields' || item[4] === 'change_fields') 
                        ? item[3] 
                        : contextNodeService.filterReaderFieldsOnTypes(item[3], this.dom && this.dom.data);
                } else if (item[1] === 'serviceItemLookup') {
                    entry.name = item[0];
                    entry.group = item[1];
                } else {
                    if (this.sendApprovalMailDefaultChoices) {
                        if (!item[2]) {
                            entry.id = 'cab.' + entry.id;
                        }
                        entry.type = this.sendApprovalMailDefaultChoices[entry.id].type;
                    } else {
                        entry.userType = (window.send_approval_mail_data && 
                            window.send_approval_mail_data.nested_choices && 
                            window.send_approval_mail_data.nested_choices[item[0]]) ? 'cab' : 'user';
                    }
                }

                staticData.push(entry);
            }, this);

            staticData.push({ 'sep': true, 'text': translate('type_to_search_users') });
            var userResultsTemplate = window.isSharedCatalog ? this.reqOptionWithClentInfo.bind(this) : this.reqOptions;

            inputEl.multistageSelect2({
                closeOnSelect : false,
                multiple: true,
                allowClear: true,
                ajax: {
                    type: 'get',
                    url: "/search/autocomplete/users_and_groups",
                    dataType: 'json',
                    contentType: 'application/json',
                    data: function (term) {
                        var params = {
                            q: term
                        }
                        if(window.isSharedCatalog ) {
                            params['include_workspaces'] = true;
                            if (workflowModal.workspace_data.current !== workflowModal.workspace_data.global) {
                                params['belongs_to_workspace_id'] = workflowModal.workspace_data.current;
                            }
                        }
                        return params;
                    },
                    results: function(data, page, query) {
                        var searchTerm = query.term ? query.term.toLowerCase() : null;

                        if (!searchTerm) {
                            return {
                                results: staticData
                            }
                        }

                        var filteredStaticResults = [];
                        var filteredResults = [];

                        if (isChangeModule) {
                            jQuery.each(data, function(i, item) {
                                if ((item.children || []).length > 0 && item.children[0].helpdesk_agent === true) {
                                    filteredResults.push(item);
                                }
                            });
                        } else {
                            filteredResults = data;
                        }

                        jQuery.each(staticData, function(index, item) {
                            if (item.name && item.name.toLowerCase().indexOf(searchTerm) > -1) {
                                filteredStaticResults.push(item);
                            }
                        });

                        return {
                            results: filteredResults.concat(filteredStaticResults)
                        }
                    }
                },
                initSelection : initSelection,
                formatResult: userResultsTemplate,
                formatSelection: userResultsTemplate,
                formatResultCssClass: this.setMultiOptionClass
            });
        },
        setSendApprovalMailDefaultChoices: function(choices) {
            if (!this.sendApprovalMailDefaultChoices) {
                var typeMap = {
                    const: 'const_users',
                    agent: 'user_data'
                };
                if (!choices) {
                    choices = this.getApprovalGroupFilter().choices;
                }
                this.sendApprovalMailDefaultChoices = choices.reduce(function(accumulator, current) {
                    if (!isNaN(current[0])) {
                        var id = current[0].toString();
                        if (window.approvalMailGroupEnabled && !current[2]) {
                            id = 'cab.' + current[0];
                        }
                        accumulator[id] = {
                            id: id,
                            name: current[1],
                            type: typeMap[current[2]] || 'cab_data'
                        }
                    }
                    return accumulator;
                }, {});
            }

        },
        initSendApprovalMailGroupToField: function(inputEl, choices, data) {
            this.setSendApprovalMailDefaultChoices(choices);
            this.concatSrItemLookupChoice(choices);
            
            var sendApprovalMailDefaultChoices = this.sendApprovalMailDefaultChoices;
            var usersMap = (data.init_data || []).reduce(function(accumulator, current) {
                accumulator[current.id] = current;
                return accumulator;
            }, {});

            this.sendApprovalMailToSelect2Init(
                inputEl, choices,
                function(element, callback) {
                    var options = [];
                    data.meta.cab_data = jQuery.grep(data.meta.cab_data || [], function(val) {
                        var cabOption = sendApprovalMailDefaultChoices['cab.' + val];
                        if (cabOption) {
                            options.push(cabOption);
                            return true;
                        }
                        return false;
                    });

                    var readerIdRegex = /R\d+/;
                    var subflowIdRegex = /S\d+/;
                    var readerMeta = {};
                    var lookupFields = {};
                    for (var i = 0; i < choices.length; i++) {
                        if (choices[i][2] === 'multilevel') {
                            var first = choices[i][0];
                            var fields = choices[i][3];
                            if (typeof first === 'string' && 
                                (
                                    readerIdRegex.test(first)||
                                    subflowIdRegex.test(first) ||
                                    (window.isSubflow && first == workflowModal.wfSubflowConfig.SUBFLOW_INPUT_PLACEHOLDER)
                                )
                            ) {
                                readerMeta[first] = {};
                                jQuery.each(fields, function(_, field) {
                                    readerMeta[first][field.name] = true;
                                });
                            } else {
                                jQuery.each(fields, function(_, field) {
                                    lookupFields[field.name] = true;
                                });
                            }
                        }
                    }

                    jQuery.each(data.value || [], function(i, val) {
                        var option;
                        switch(val.type) {
                            case 'const_users':
                                option = sendApprovalMailDefaultChoices[val.value];
                                break;
                            case 'user_data':
                                option = usersMap[val.value];
                                break;
                            case 'lookup_data':
                                if (lookupFields[val.value]) {
                                    var _data = data.meta.lookup_data[val.value];
                                    option = {
                                        name: _data.name,
                                        value: _data.value,
                                        parentID: 'lookup_data',
                                        id: _data.value
                                    };
                                }
                                break;
                            case 'sr_lookup_fields':
                                var path = val.value.split('.');
                                option = {
                                    id: val.value,
                                    itemId: path[0],
                                    name: data.meta.sr_lookup_fields[path[0]][path[1]].name,
                                    value: path[1],
                                    type: 'sr_lookup_fields'
                                };
                                break;
                            case 'readers':
                                var path = val.value.split('.');
                                if ((readerMeta[path[0]] || {})[path[1]]) {
                                    option = data.meta.readers[path[0]][path[1]];
                                    option.id = val.value;
                                }
                                break;
                            case 'cab_agents':
                                if (!data.cab_users) {
                                    data.cab_users = [];
                                }
                                data.cab_users.push(val.value);
                                break;
                            case 'loop_data':
                                var path = val.value.split('.');
                                option = data.meta.loop_data[path[0]][path[1]];
                                break;
                            default:
                                console.log('sendApprovalMailToSelect2Init other case', val);
                        }
                        option && options.push(option);
                    });
                      
                    if(options.length) {
                        callback(options, data);
                    }
                }
            );
        },

        setMultiOptionClass: function(state) {
            if(state.group && state.group == 'multilevel') {
                return 'multilevel multilevel-option';
            } else if(state.group && state.group === 'serviceItemLookup'){
                return 'serviceItemLookup multilevel-option'
            }
        },

        reqOptionWithClentInfo: function(state) {
            if(state.sep){
                return '<span class="muted">'+ state.text + '</span>'
            }
            if(!state.id) {
                return '<span class="cursor-default">'+ state.text + '</span>'
            }
            return JST[this.templatepath['dropdown_option_with_msp_client']]({ data: state });
        },

        reqOptions: function(state){
          if(state.sep){
            return '<span class="muted">'+ state.text + '</span>'
          }
          if(!state.id) {
            return '<span class="cursor-default">'+ state.text + '</span>'
          }
          else {
            return escapeHtml(state.name) + (state.email ? ' &lt;' + state.email + '&gt;' : '');
          }
        },

        getCabList: function (filter, data) {
            var childrens = filter.children();
            var cab_list = [];
            var values = childrens.toArray().map(function (val) {
                return jQuery(val).attr('value');
            }).filter(Boolean);
            for (var i = 0; i < values.length; i++) {
                if (data.nested_choices[values[i]]) {
                    cab_list.push(data.nested_choices[values[i]]);
                }
            }
            return cab_list;
        },
        
        handleCABApproval: function(filter, approval_section, choices, data , cab_values = false){
           // populate only if CAB has agents
           if(choices != undefined){
                var cab_data=[];
                var _multi_select = jQuery('<select id="cab_agents_'+ItilUtil.generateUniqueId()+'" class="required cab_agent_select" name="cab_agents" multiple />');
                var childrens;
                var values;
                if (cab_values) {
                    // values format for custom values = ["user", "user", "cab", "cab"]
                    values = cab_values
                }
                else{
                    childrens = filter.children();
                    values= childrens.toArray().map(function (val){
                        return jQuery(val).find('input').attr('userType');
                    }).filter(Boolean);
                }

                if(values.length != 0){
                    for(var i=0 ; i< choices.length; i++){
                        for(var j=0 ; j< choices[i].length; j++){
                            if(!cab_data.include(choices[i][j][0])){
                                cab_data.push(choices[i][j][0]);
                                _multi_select.append('<option value="'+choices[i][j][0]+'">'+choices[i][j][1]+'</option>');
                            }
                        }
                    }
                }
                else{
                    for(var i=0 ; i< choices.length; i++){
                        cab_data.push(choices[i][0]);
                        _multi_select.append('<option value="'+choices[i][0]+'">'+choices[i][1]+'</option>');
                    }
                }

                approval_section.find('.cab_agents_wrap').empty().append(_multi_select);
                approval_section.find('.cab_agent_select').select2({minimumResultsForSearch: 10});
                approval_section.find('.cab_agents_wrap').prepend('<div class="cab_members">'+ I18n.t('js_translations.workflows.cab_members') + '</div>');

                if(data != undefined){
                    _multi_select.select2('val', data.agents);
                    setTimeout(function(){ 
                        _multi_select.trigger('change'); 
                        approval_section.find('.cab_approval_choice_select').val(data.approval_type).trigger('change'); 
                    });
                }else{
                     _multi_select.select2('val', cab_data);
                    setTimeout(function(){ 
                        _multi_select.trigger('change'); 
                    });
                }

                approval_section.find('.approved_by_cab').addClass('hide').find('select.cab_approval_choice_select').removeAttr('name');
           }
           else{
                // Remove previously appended dropdown if no agents are available for currently selected CAB
                approval_section.find('.cab_agents_wrap').empty();
           }
        },
        addToHash: function (data){
            var options = new WF_UTILS.JSHashMap();
            data.each(function(option){
                options.set(option.name, option);
            });
            return options;
        },
        addToObj: function (arr, swap){
            if(arr != undefined && arr[0]){
                if(!Array.isArray(arr[0])){
                    return arr;
                }
            }
            var _temp = [];
            arr.each(function(el){
                _temp.push({
                    name: (swap && swap == true) ? el[1] : el[0],
                    value: (swap && swap == true) ? el[0] : el[1],
                    className: el[2],
                    info: el[3]
                });
            });
            return _temp;
        },
        getOperatorValue: function (type, value){
            var choices = this.operators.getObj()[type];
            var temp = '';
            choices.each(function(e){
                if(value == e.name){ 
                    temp = e; 
                    return false;
                }
            });
            return temp.value;
        },
        pluck: function (choices, value, initData = [], fieldName){
          if (isMspModule && value && _.include(['responder_id'], fieldName)) {
            var agent = this.store.entity_meta['agents'][value];
            if (agent)
              initData = [agent];
          }
          if (initData) {
              var initialValue = _.find(initData, function(item) {
                return item.id && item.id.toString() === value.toString()
              });
              if (initialValue){
                var selectedOption = WF_UTILS.getSelectedOptionByField(fieldName, initialValue);
                return initialValue.type ? [
                  value,
                  selectedOption,
                  initialValue.type
                ] : [
                  value,
                  selectedOption
                ];
              }
            }
            var temp;
            if(value == undefined){ value = ''; }

            if(choices) {
                choices.each(function(e){
                    if(value.toString() === e[0].toString()){ temp = e; }
                    else{ return value; } 
                });
            }
            return temp;
        },
        processOperators: function (types, list){
            var op = new WF_UTILS.JSHashMap();
            for (var key in types) {
                var listDrop = [];
                if (key == 'date') {
                    $.each(types[key], function(group_name, operators){
                        var value = { name : group_name, value : list[group_name] };
                        listDrop.push(value);
                        operators.each(function(operator_name){
                            value = { name : operator_name, value : list[operator_name] };
                            listDrop.push(value);
                        });
                    });
                } else {
                    var operatorslist = (key == 'date') ? [ "is" , "is_not", "greater_than", "less_than" ] : types[key];
                    operatorslist.each(function(pair){
                        var value = { name : pair, value : list[pair] };
                        listDrop.push(value);
                    });
                }
                op.set(key, listDrop);
            }
            return op;
        },
        attachFilter: function(e){
            var options, customView, addButton = $(this.modal_body).find('.cond-rules #add');
            if(this.ruletype == 'condition'){
                // options = this.store[this.ruletype][this.module]['options'];
                // Cond
                options = this.store.multilevel_conditions;
            }else if(this.ruletype == 'action'){
                var subtype = $('#action_performed_on').val();
                var associatedDropdown = this.store.associated_dropdown[this.module];
                if(associatedDropdown && associatedDropdown.length) {
                    customView = _.find(associatedDropdown, function(obj) {
                        return obj.custom_view && obj.name == subtype;
                    });
                }
                options = this.store[this.ruletype][subtype]['options'];
            }else if(this.ruletype == 'event'){
                options = FilterUtils.updatePerformerBasedEventFilterOptions(this);
            }else if(this.ruletype === 'orchestration'){
                options = $.extend([], this.store[this.ruletype][this.module]['options']);
            }

            ++this.counter;

            if(window.IS_WORKFLOW_CLIENT_RENDER && customView) {
                addButton.hide();
            }
            else {
                addButton.show();
            }

            if(this.ruletype == 'event'  && this.module !== 'change' && this.itil_modules.indexOf(this.module) >= 0 && (this.wf_node_id != 1 || (this.wf_node_id == 1 && $('.filter-selected[value="itil_action"]:visible').length == 1))){
                // remove itil created event if alreay present in modal when atttaching new filter or when node id is not 1
                options.splice(0, 1);
            }

            var obj = { ruletype: this.ruletype, module: this.module, options: options, multilevel: false };
            $('.filter-dropdown').removeClass('inline-block');
            var id = 'filter_'.concat(this.counter).concat('_').concat(Math.floor(Math.random()*10000));
            if (this.ruletype === "reader"){
                obj = { context: this, page_type: 'new', data: '', edit_data:'', meta_data: '', sr_meta_data:''};
                var sr_custom_fields = JST[this.templatepath['custom_fields']]({ placeholders: this.placeholders[this.module], context: this });
                $('.workflow-modal').find('#sr-custom-fields, #sr_fields').remove();
                $('.workflow-modal').prepend(sr_custom_fields);
                $(this.modal_body).html(JST[this.templatepath['reader']](obj));
                $(this.modal_title).html('<span class="wf-icon ficon-wf-'+this.ruletype+'"></span>'+I18n.t("js_translations.workflow_lookup.reader"));
            }
            else if (this.ruletype === 'parser'){
                obj = { context: this, page_type: 'new', data: ''};
                $(this.modal_body).html(JST[this.templatepath['parser']](obj));
                $(this.modal_title).html('<span class="wf-icon ficon-wf-'+this.ruletype+'"></span>'+I18n.t("js_translations.workflow_parser.parser"));
            } else if (this.ruletype === 'webrequest'){
                obj = { context: this, page_type: 'new', data: ''};
                $(this.modal_body).html(JST[this.templatepath['webrequest']](obj));
                $(this.modal_title).html('<span class="wf-icon ficon-wf-'+this.ruletype+'"></span>'+I18n.t("js_translations.wf_webrequest.webrequest"));
            } else if (this.ruletype === 'expression'){
                obj = { context: this, page_type: 'new', data: ''};
                $(this.modal_body).html(JST[this.templatepath['expression']](obj));
                $(this.modal_title).html('<span class="wf-icon ficon-wf-'+this.ruletype+'"></span>'+I18n.t("js_translations.wf_expression.title"));
                handleExpressionModal();
            } else if (this.ruletype == 'schedule') {
                obj = {context: this, page_type: 'new', data: ''};
                $(this.modal_body).find('#schedule_event_form').append(JST[this.templatepath['schedule']](obj));
            } else if (this.ruletype === 'timer'){
                obj = { context: this, page_type: 'new', data: ''};
                $(this.modal_body).html(JST[this.templatepath['timer']](obj));
                $(this.modal_title).html('<span class="wf-icon ficon-wf-'+this.ruletype+'"></span>'+I18n.t("js_translations.timer_node.timer"));
            } else if (customView){
                var data = jQuery.extend(true, {}, CUSTOM_VIEW_DATA[customView.name]);
                id = data.name.concat('_').concat(Math.floor(Math.random()*10000));
                $(this.modal_body).find('.rules').html('<div class="custom-wrapper"></div>');
                $(this.modal_body).find('.rules .custom-wrapper')
                .append('<input type="hidden" name="action" value="start" /><input type="hidden" name="name" value="' + data.name + '" />')
                .append(JST[this.templatepath[data.domtype]]({ context: this, obj: data, id:id }))
                .append('<input type="hidden" name="action" value="end" />');
                switch(customView.name) {
                    case 'send_email':
                        data.choices = [];
                        this.applySendEmailToOptionsChanges($(this.modal_body).find('.workflow-email').find('input.select-dropdown'), data.choices, [], data.init_data);
                        break;
                }
            }
            else {
                $(this.modal_body).find('.rules').append($('<div data-id="'+ id +'" class="control-group filter-wrapper '+ this.ruletype +'" />').append(JST[this.templatepath['rule']](obj)));    
                $('.filter:last')[0] && $('.filter:last')[0].scrollIntoView();
                $(this.modal_body).scrollTop($(this.modal_body).scrollTop() + 50);
            }
        },
        buildNewNestedField: function(type, data){
            var field = '';
            var _opts;
            if(workflowPristineData.lookup_feature && this.ruletype == 'action'){

                jQuery.each(workflowModal.store.multilevel_conditions, function(i, obj){
                    var nested_reader_options = [];
                    if(_.contains(['reader', 'subflow', 'input'], obj.type)) {
                        var child_choices = {};
                        var fieldType;
                        jQuery.each(obj.choices, function(j, child_obj){
                            // Set only the fields that are of nested types
                            fieldType =
                                (child_obj.is_enhanced_reader_field && child_obj.data_before_enhancements) ?
                                child_obj.data_before_enhancements.field_type : child_obj.field_type;

                            if(_.contains(["dependent_dd", "category_dep_dd"], fieldType)) {
                                child_choices[child_obj.name] = child_obj.value
                            }
                        });
                        if(!_.isEmpty(child_choices)) {
                            nested_reader_options.push(obj.name, obj.name, {child_choices});
                            data.choices.unshift(nested_reader_options);
                        }
                    }
                });
                var tree = new MultilevelNestedField(WF_UTILS.sanitizeNestedData(data.choices));
            }
            else {
                var tree = new NestedField(WF_UTILS.sanitizeNestedData(data.choices, this.module === 'alert'));
            }

            if(this.ruletype == 'event'){
                field = $(JST[this.templatepath['elements']]({ type: 'double_nested_field', context: this }));
                _opts = {category_name: data.name, initData: { value: '--', nested_rules: undefined }, nested_fields: data.nested_fields, type: 'filter'};
                field.find('[data-type="value1"]').nestedselect(tree, _opts, 'from', '');
                field.find('[data-type="value2"]').nestedselect(tree, _opts, 'to', '');
            }else{
                field = $(JST[this.templatepath['elements']]({ type: 'single_nested_field', context: this }));
                _opts ={ category_name: data.name, initData: { value: '--', nested_rules: undefined }, nested_fields: data.nested_fields, type: 'filter' };

                if(workflowPristineData.lookup_feature && this.ruletype == 'action')
                    field.find('[data-type="value"]').multilevel_nestedselect(tree, _opts, 'value', '');
                else
                    field.find('[data-type="value"]').nestedselect(tree, _opts, 'value', '');
            }

            // auto open the first nested select on adding
            setTimeout(function(){
                field.find('.select2-container').first().select2('open');
            }, 100);

            return field;
        },
        buildEditNestedField: function (obj,data,type){
            var nested = '';
            if(type == 'event'){

                var _from_data = { name: data.name, value: data.from, rule_type: 'nested_rule', nested_rules: data.from_nested_rules, field_type: data.field_type };
                var _to_data = { name: data.name, value: data.to, rule_type: 'nested_rule', nested_rules: data.to_nested_rules, field_type: data.field_type };

                obj['_from'] = {category_name: data.name, initData: _from_data, nested_fields: obj.nested_fields, type: 'filter', };
                obj['_to'] = {category_name: data.name, initData: _to_data, nested_fields: obj.nested_fields, type: 'filter', };

                nested = $(JST[this.templatepath['elements']]({ type: 'double_nested_field', context: this }));
            }else{

                var _opts = { category_name: data.name, initData: data, nested_fields: obj.nested_fields, type: 'filter' };

                obj['_opts'] = _opts;
                nested = $(JST[this.templatepath['elements']]({ type: 'single_nested_field', context: this }));
            }

            return nested.prop('outerHTML');
        },
        checkForSpecialField: function(node) {
            return node.target === this.dom.data.name
                && _.include(node.execute_for, this.dom.tail)
                && node.rule_type === this.ruletype
                && node.module === workflow_module
        },

        handleSpecialFields: function(actionType) {
            if(this.store.special_fields && this.store.special_fields.length) {
                this.store.special_fields.forEach(function(node) {
                    if(this.checkForSpecialField(node)) {
                        var isInsert = false;
                        var nodeValue ;
                        switch(node.name) {
                            case 'conditional_checkbox':
                                var elements = this.dom.parent.find('.filter-selected[data-type="value"] input');
                                // '4' refers to resolved and '5' refers to closed Status
                                isInsert = node.fieldVisibilityFor.includes(actionType) && !!elements.length && ['4', '5'].includes(elements[0].value);
                                nodeValue = node.defaultValue;
                                break;
                            case 'alert_frequency':
                                var values = this.dom.parent.find('.filter-selected[data-type="value"]');
                                isInsert = !!values.length;
                                break;
                        }
                        if(node.is_sibling && this.dom.parent) {
                            if(isInsert) {
                                this.dom.parent.find(node.template_wrapper).remove();
                                this.dom.parent.append(JST[node.template_path]({id: this.dom.data._id, value: nodeValue, nodeConfig: node}));
                            }
                            else {
                                this.dom.parent.find(node.template_wrapper).remove();
                            }
                        }
                    }
                    else {
                        this.dom.parent.find(node.template_wrapper).remove();
                    }
                }.bind(this));
            }
        },
        postPopulate: function(dropdown, type, _obj, $filter_selected_dom){
            if (this.ruletype === "reader"){ return; }
            var data = $.extend(true, {}, _obj);
            var dom = dropdown.closest('.filter-input');
            var end = dom.closest('.controls').find('.end');
            var key, nodeID, multilevel, nodeType, isCondition = false;

            var $filterSelectedDom = $filter_selected_dom || this.dom.target;

            if (this.shouldCheckApprovalConflictActions()
                && (data.name === 'approval_status' || data.name === 'request_for_approval')) {
                this.handleApprovalConflictActions();
            }

            // cleanup existing "send_approval_mail" field of same control
            if(data.name !== 'send_approval_mail') {
                var field = dom.closest('.controls').find('.workflow-email[data-id^=send_approval_mail]');
                field.length && field[0].remove();
            }

            if(type == 'name'){
                var options = $.extend([], this.filter_array);
                if(this.ruletype == 'event'
                    && this.itil_modules.indexOf(this.module) >= 0
                    && (this.wf_node_id != 1 || (this.wf_node_id == 1 && $('.filter-selected[value="itil_action"]:visible').length == 1))){
                    // before populating dropdown check if itil created event is present and perform accordingly
                    options.splice(0, 1);
                }

                if(this.ruletype == 'condition') {
                    key = $filterSelectedDom.attr('parent_key');
                    multilevel = true;
                    isCondition = true;
                    if (WF_UTILS.isPrefixedNode($filterSelectedDom.data('field_type'))) {
                        nodeID = $filterSelectedDom.attr('parent_key');
                        nodeType = WF_UTILS.getFieldType(nodeID);
                    } else if (key == window.SUBFLOW.NODE_RANGE_ID) {
                        nodeID = key;
                        nodeType = WF_UTILS.getFieldType(nodeID);
                    }
                }
                var _options = {
                    'name': key || this.dom.target.attr('multilevel'),
                    'label': this.dom.target[0].innerText.trim(),
                    'choices': JSON.stringify(options),
                    'multilevel_choice': key ? true : false,   // Condition to check if it's the subcondition(service catalog items subconditions)
                    'is_condition': isCondition,
                    'multilevel' : multilevel,
                    'nodeID' : nodeID,
                    'ruletype': this.ruletype,
                    'nodeType': nodeType
                };

                if (dropdown.multilevel_key !== undefined) {
                    _options['label'] = dropdown.multilevel_key;
                }

                if(this.dom.target[0].classList.contains('filter-selected')) {
                    _options['name'] = this.dom.target.attr('parent_key');
                    _options['label'] = this.dom.target.attr('multilevel_key');
                }

                dropdown.parent().html(JST[this.templatepath['dropdown']]({
                    options: _options,
                    type: type,
                    domtype: data.domtype,
                    ruletype: this.ruletype }));
                
                dom.find('ul li').filter('[name="-1"]').addClass('avoid');
            } else if (type == 'operator') {
                var effectiveOperatortype;
                if (data.operatortype == 'reader' && data.is_enhanced_reader_field) {
                    effectiveOperatortype = data.reader_operatortype == 'date_time' ? 'date' : data.reader_operatortype
                } else {
                    effectiveOperatortype = data.operatortype == 'date_time' ? 'date' : data.operatortype;
                }
                if (data.name == 'created_at') {
                    effectiveOperatortype =  data.operatortype;
                }
                if ($.inArray(this.dom.filter.find('.filter-selected[data-type="operator"]').attr('value'), workflowPristineData.op_types.date.relative_values) != -1) {
                    this.dom.filter.find('.filter-selected[data-type="operator"]').remove();
                    this.dom.filter.find('.filter-numeric').remove();
                }
                dropdown.parent().html(
                    JST[this.templatepath['dropdown']](
                        {
                            options: this.operators.get(effectiveOperatortype),
                            type: type,
                            domtype: data.domtype
                        }
                    )
                );
            } else if (type == 'value' || type == 'value1' || type == 'value2' || type == 'aggregate_condition') {
                var choices = data.choices, multilevel_data = false;
                var _operator = this.dom.target.attr('name') || this.dom.filter.find('.filter-selected[data-type=operator]').attr('value');
                var msTypes = ["custom_multi_select_dropdown", "custom_lookup_bigint", "custom_multi_lookup"];


                if (data.operatortype == 'reader') {
                    // support "is_empty" and "is_not_empty" operators for dropdown reader fields
                    var readerFieldOperator = this.dom.filter.find('.filter-selected[data-type="operator"]').attr('value');
                    if (data.reader_operatortype == 'reader_multi_select_choicelist' &&
                        (readerFieldOperator == 'is_empty' || readerFieldOperator == 'is_not_empty')) {
                        data.field_type = 'text';
                        data.domtype = 'text';
                    }
                     else if (!this.dom.filter.find('.filter-selected[data-type="operator"]').attr('value')) {
                        choices = null;
                    }
                }


                // If multilevel key is present, we fetch the choices for the particular readers
                // Dot walk component for Condition
                if(data.multilevel_key){
                    multilevel_data = _.find(data.choices[0][1], function(obj){ return obj.name == data.multilevel_key; });
                    choices = multilevel_data.choices;
                }  else if(((msTypes.include(data.field_type) && data.catalog_item_field) || data.field_type == 'custom_lookup_bigint' || data.name == "wf_requester_groups" || data.name == 'stage') && (_operator == "is_empty" || _operator == "is_not_empty")) {
                    data.domtype = "text";
                } else if (data.field_type == 'custom_multi_select_dropdown' && (this.module === 'ticket' || this.module === 'task' || this.module === 'change' || this.module === 'asset') && (_operator == "is_empty" || _operator == "is_not_empty")){
                    data.domtype = 'text';
                }

                if(FilterMethods.canShowCustomInputDropdown.call(this, data.field_type, data.name) && this.dom.filter.find('.filter-selected[data-type=value]').attr('value') != 'select_date') {
                    FilterMethods.setCustomInputCompChoice.call(this, data, choices);
                } 

                if(data.domtype == 'dependent_multiselect' && data.name == 'send_approval_mail' && this.module == 'change'){
                    var cab_list = this.getCabList(this.dom.parent.find('.cond-rule-filter'),this.dom.data);
                    if(cab_list.length != 0){
                        this.handleCABApproval(this.dom.parent.find('.cond-rule-filter'), this.dom.parent.find('.itil_send_approval_mail'), cab_list);
                    }
                }

                if (data.operatortype == 'reader') {
                    var enhancement_marker = this.dom.filter.parent().find('input[name="is_enhanced_reader_field"]');
                    var lookup_type_element = this.dom.filter.parent().find('input[name="lookup_type"]');
                    var bo_id_element = this.dom.filter.parent().find('input[name="bo_id"]');

                    if (!enhancement_marker.length && data.is_enhanced_reader_field) {
                        this.dom.filter.after(
                            JST[this.templatepath['elements']](
                                {
                                    type: 'reader_condition_enhancement',
                                    context: this,
                                }
                            )
                        );
                    } else if (enhancement_marker.length && !data.is_enhanced_reader_field) {
                        enhancement_marker.remove();
                    }

                    if (lookup_type_element && data.is_enhanced_reader_field) {
                        if (data.field_type == 'custom_lookup_bigint') {
                            lookup_type_element.val(data.lookup_type);
                            if (data.lookup_type == 'custom_object')
                                if (bo_id_element.length)
                                    bo_id_element.val(data.bo_id);
                            else
                                bo_id_element.remove();
                        } else {
                            lookup_type_element.remove();
                            bo_id_element.remove();
                        }
                    }
                }

                if(data.domtype == 'autocomplete_multiple_select'
                    || data.domtype == 'dropdown_blank'
                    || data.domtype == 'label'
                    || data.domtype == 'dropdown'
                    || data.domtype == 'choicelist'
                    || data.domtype == 'dependent_multiselect'
                    || data.domtype == 'multiple_select'
                    || data.domtype == 'multiple_select_subconditions'
                    || data.domtype === 'autocomplete_multiple_select_subconditions'
                    || data.domtype == 'dropdown_with_cls'
                    || data.domtype == 'single_select_subconditions'){
                    // handle observer dropdown options in from and to
                    if(type == 'value1' && data.domtype == 'dropdown'){
                        var value2 = this.dom.filter.find('.filter-selected[data-type="value2"]');
                        if(value2.length){
                            choices = $.grep(data.choices, function(e){ 
                                if((e[0] != value2.attr('value')) || e[0] == '--'){ 
                                    return e;
                                }
                            });
                        }
                    }

                    if(type === 'value' && data.domtype === 'choicelist' && data.node_type === 'parser'){ // Added for parser boolean choices
                        dropdown.parent().html(JST[this.templatepath['dropdown']]({options: this.addToObj(data.choices), type: 'value'}));
                    }

                    if (data.operatortype == 'reader' && data.field_type == "custom_lookup_bigint") {
                        var lookup_type_element = this.dom.filter.parent().find('input[name="lookup_type"]');
                        var bo_id_element = this.dom.filter.parent().find('input[name="bo_id"]');

                        if (!lookup_type_element.length && data.is_enhanced_reader_field) {
                            this.dom.filter.after(
                                JST[this.templatepath['elements']](
                                    {
                                        type: 'reader_condition_lookup_type',
                                        lookup_type: data.lookup_type,
                                        context: this,
                                    }
                                )
                            );
                        } else if (lookup_type_element.length && !data.is_enhanced_reader_field) {
                            lookup_type_element.remove();
                            bo_id_element.remove();
                        }

                        lookup_type_element = this.dom.filter.parent().find('input[name="lookup_type"]');
                        if (lookup_type_element.length && data.is_enhanced_reader_field)
                            if (data.lookup_type == 'custom_object')
                                if (!bo_id_element.length)
                                    this.dom.filter.after(
                                        JST[this.templatepath['elements']](
                                            {
                                                type: 'bo_id',
                                                bo_id: data.bo_id,
                                                context: this,
                                            }
                                        )
                                    );
                                else
                                    bo_id_element.val(data.bo_id);

                            else
                                bo_id_element.remove();
                    }

                    if(type == 'value2' && data.domtype == 'dropdown'){
                        var value1 = this.dom.filter.find('.filter-selected[data-type="value1"]');
                        if(value1.length){
                            choices = $.grep(data.choices, function(e){ 
                                if((e[0] != value1.attr('value')) || e[0] == '--'){
                                    return e;
                                }
                            });
                        }
                    }

                    if(data.domtype == 'multiple_select' || data.domtype == 'multiple_select_subconditions' || data.domtype === 'autocomplete_multiple_select_subconditions' || (data.domtype == 'dependent_multiselect')){
                        var operatorName = this.dom.filter.find('.filter-selected[data-type="operator"]').attr('value'),
                            value = this.dom.filter.find('.filter-selected[data-type="value"]').attr('value');
                        var selected = this.dom.filter.find('.filter-selected[data-type="value"]');
                        var selected_array = [];
                        var unique_array = [];
                        if((this.empty_condition_options.indexOf(operatorName)=== -1) && (this.empty_condition_options.indexOf(value) === -1)){
                            selected.each(function(i,e){ 
                                selected_array.push($(e).attr('value'));
                            });

                            $.each(data.choices, function(i, el){
                                if($.inArray(el[0].toString(), selected_array) === -1) unique_array.push(el);
                            });
                        }

                        if(workflow_module == 'change' && data.name == 'send_approval_mail' && unique_array[0][0] == -1){
                            unique_array.splice(0,1);
                        }

                        choices = unique_array;
                    }
                    if(data.name == 'send_approval_mail'){
                        var closest_filter = this.dom.filter.closest('.controls');
                        var selected = this.dom.filter.find('.filter-selected[data-type="value"]');
                        var selected_values = $(selected).map(function () {
                            return $(this).attr('value')
                        }).get();
                        if(data.domtype == 'multiple_select'){
                            if(this.module == 'ticket'){
                                if(selected.length >= 1 && closest_filter.find('.workflow-email').length == 0){
                                    var id = data.name.concat('_').concat(Math.floor(Math.random()*10000));
                                    closest_filter.find('.end').before(JST[this.templatepath['elements']]({ type: 'send_approval_mail_from', context: this, obj: data, id:id }).trim());
                                }
                                else if(selected.length == 0){
                                    closest_filter.find('.workflow-email').remove();
                                }
                            }
                            if(selected.length >= 2 && closest_filter.find('.send_approval_mail').length == 0){
                                closest_filter.find('.end').before(JST[this.templatepath['elements']]({ type: 'send_approval_mail', context: this }).trim());
                                closest_filter.find('.approval_choice_select').select2({minimumResultsForSearch: 10});
                            }else if(selected.length < 2){
                                closest_filter.find('.send_approval_mail').remove();
                            }
                        }
                        else if(data.domtype == 'dependent_multiselect'){
                            if(this.dom.parent.find('.select2-choices li').length-1 <= 1){
                                var reader_choice = false; 
                                for (var i = 0; i < data.choices.length; i++) {
                                    if (_.include(data.choices[i], jQuery(selected[0]).attr('multilevel_key')) || _.include(data.choices[i], jQuery(selected[0]).attr('data-id'))) {
                                        var reader_choice_data = data.choices[i][3];
                                        for (var j = 0; j < reader_choice_data.length; j++) {
                                            if (reader_choice_data[j].name === jQuery(selected[0]).attr('value') && reader_choice_data[j].source === "cab") {
                                                reader_choice = true
                                            }
                                        }
                                    }
                                }
                                var hasApprovalTypeDropdown = function(container) {
                                    return container.find('.send_approval_mail').length > 0 || container.find('.approved_by_cab:visible').length > 0;
                                };
                                if((reader_choice || selected.length >= 2 || selected_values.indexOf(WORKFLOW_CONSTANTS.OWNER_OF_IMPACTED_SERVICES) !== -1) && !hasApprovalTypeDropdown(closest_filter)){
                                    closest_filter.find('.end').before(JST[this.templatepath['elements']]({ type: 'send_approval_mail', context: this}).trim());
                                    closest_filter.find('.approval_choice_select').select2({minimumResultsForSearch: 10});
                                }else if(!reader_choice && selected.length < 2 && selected_values.indexOf(WORKFLOW_CONSTANTS.OWNER_OF_IMPACTED_SERVICES) === -1){
                                    closest_filter.find('.send_approval_mail').remove();
                                }
                            }
                        }
                    }

                    if(this.ruletype == 'event' && (this.dom.data.name == 'service_request' || this.dom.data.name == 'incident' || this.dom.data.name == 'major_incident' || this.dom.data.name == 'ticket_action' || this.dom.data.name == 'itil_action' || this.dom.data.name == 'asset_action' || this.dom.data.name == 'task_action')){
                        if(this.wf_node_id != '1' || (this.wf_node_id == '1' && $('.filter-selected[value="'+this.dom.data.name+'"]').next().is('[value="create"]'))){
                            choices = $.extend([], choices);
                            choices.splice(0,1);
                        }
                    }
                    // Setting the choices with aggregate conditions data, to list the aggregate options in dropdown
                    if (this.isAggregateCondnModule() && this.ruletype == 'condition' && type == 'aggregate_condition') {
                        var parentKeyNameDom = this.dom.filter.find('.filter-selected[data-type="name"]').attr('parent_key');
                        choices = window.workflowPristineData.aggregate_conditions[parentKeyNameDom];
                    }
                    if(choices && choices.length != 0){
                        if((data.name == 'send_approval_mail' && this.module == 'ticket') || ["set_requester", "set_request_for", "add_a_cc"].includes(data.name)){
                            // Check users data
                            var req_search_arr = [];
                            if (data.name == 'add_a_cc') {
                                req_search_arr = [].concat(choices);
                                var externalEmailsCount = this.dom.filter.find('.filter-selected[data-type="value"] > input[name="external_emails"]').length;
                                if(externalEmailsCount == 0){
                                    req_search_arr.push(['external_emails', translate('enter_text_placeholder'), 'multilevel'])
                                }
                            } else {
                                _.each(choices, function(item,index){
                                    if(_.include([translate('department_head'), translate('department_head_msp'), translate('reporting_manager')], choices[index][1]) || (choices[index][2] && choices[index][2] == 'multilevel')) {
                                        req_search_arr.push(choices[index]);
                                    }
                                });
                            }
                            this.includeApprovalLookupFields(data, req_search_arr);
                            var translateString = data.name == 'add_a_cc'
                                ? (isMspModule ? 'msp_type_to_search_send_email_ticket_v2' : 'type_to_search_send_email_ticket_v2')
                                : 'type_to_search_users';
                            dropdown.parent().html(JST[this.templatepath['dropdown']]({options: req_search_arr, type: (req_search_arr.length != 0 ? type : 'req_search')})).find('ul').append(WF_UTILS.mutedSearchItem(translate(translateString)));
                        }
                        else if(data.name === 'share_ticket_with' && this.module === 'ticket'){
                            // Check users data
                            var req_search_arr = [];
                            var _this = this;
                            _.filter(unique_array, function(item,index){
                                if(_this.shareTicketWithOptions.includes(choices[index][1]) || (choices[index][2] && choices[index][2] == 'multilevel'))
                                  req_search_arr.push(choices[index])
                                });
                            dropdown.parent().html(JST[this.templatepath['dropdown']]({options: req_search_arr, type: (req_search_arr.length != 0 ? type : 'req_search')})).find('ul').append(WF_UTILS.mutedSearchItem(translate('type_to_search_users')));
                        }
                        else{
                            if(_.include(['responder_id', 'add_watcher'], data.name) && this.module == 'ticket' && this.ruletype == 'action' && this.showLocalActions() && !isMspModule ){
                                choices.unshift(this.approvalLookupFields);
                            }
                            var options = choices;
                            if (this.ruletype == 'action' && data.field_type == 'custom_date') {
                                // To remove expression choices other than date and date time
                                options = _.filter(choices, function(item) { return !(item.length == 5 && item[4].node_type == 'expression' && item[3][0].domtype != 'date' && item[3][0].domtype != 'date_time') });
                            }
                           
                        if(data.name =="associated_journey"){ // Displaying grouped dropdown for associated_journey
                            if(selected_array){
                                options.forEach(function(group) {
                                    group[1] = group[1].filter(function(item) {
                                        return selected_array.indexOf(item[0] + '') === -1;
                                    });
                                });
                            }
                            dropdown.parent().html(JST[this.templatepath['group_dropdown']]({ options: options, type: type, name: data.name }));
                        }else{
                            dropdown.parent().html(JST[this.templatepath['dropdown']]({options: options, type: type, name: data.name, entityMeta: this.store.entity_meta }));
                        }
                      }
                    } else if (this.ruletype === 'action' && this.dom.data.name === 'generate_document') {
                        if (dropdown.closest('.filter-input').find('.filter-dropdown .doc-gen-service-items-label-container').length === 0) {
                            dropdown.closest('.filter-input').find('.filter-dropdown').prepend(JST[this.templatepath['doc_gen_dropdown_label']]());
                        }
                        dropdown.attr('data-type', type);
                        // fetch default service items options for generate document
                        this.service.autoCompleteWithDefaultOptions('', dropdown, this.dom.data.data_url, this.dom.data.name);
                        // validate for invalid service items selected
                        
                        this.validateGenerateDocumentData(this.dom.filter.closest('.controls'), false, this.lastAddedDocGenServiceItemId);
                        this.lastAddedDocGenServiceItemId = null;
                    }else{
                        dropdown.attr('data-type', type);
                        dropdown.children().remove();
                        if((data.name == 'send_approval_mail' || data.name == 'share_ticket_with') && this.module == 'ticket'){
                            dropdown.append(WF_UTILS.mutedSearchItem(translate('type_to_search_users')));
                        }

                        if(data.name == 'user_id' && this.module == 'asset'){
                            dropdown.append(WF_UTILS.mutedSearchItem(translate('search_a_user')));
                        }

                        if (data.operatortype == 'reader' && data.field_type == 'custom_lookup_bigint') {
                            dropdown.append(WF_UTILS.mutedSearchItem(translate('autocomplete_type_more')));
                            var operatorName = this.dom.filter.find('.filter-selected[data-type="operator"]').attr('value');
                            var value = this.dom.filter.find('.filter-selected[data-type="value"]').attr('value');
                            if (!operatorName && _.include(this.empty_condition_options, value)) {
                                this.dom.asi.parent().addClass('prevent');
                                return false;
                            }
                        }
                        if (_.include(['tag_names', 'alert_tags', 'associated_asset_ids', 'impacted_service_ids', 'contract', 'software_name', 'remove_tag'], data.name) || this.department_fields.indexOf(data.name) !== -1 || WF_UTILS.isServiceOrIntegration(data.name) || _.include(WORKFLOW_CONSTANTS.LOOKUP_FIELD_TYPES, data.field_type) || (isMspModule && (WORKFLOW_CONSTANTS.MSP.CONTACT_AUTOCOMPLETE_FIELDS.includes(data.name) || WORKFLOW_CONSTANTS.MSP.CLIENT_AUTOCOMPLETE_FIELDS.includes(data.name)))
                          || (isMspModule && data.name === 'department_id_value') || WF_UTILS.isWaasAssetAutocompleteField(data.name) || D42WorkflowUtils.isAssociatedAssetAutocompleteField(data.name)){
                            var operatorName = this.dom.filter.find('.filter-selected[data-type="operator"]').attr('value'),
                                value = this.dom.filter.find('.filter-selected[data-type="value"]').attr('value');
                            if (_.include(this.empty_condition_options, operatorName)){
                                dom.before(JST[this.templatepath['elements']]({ type: 'filter-text', field_type: 'text', domtype: 'text', context: this, id: data.name.concat('_').concat(Math.floor(Math.random()*10000)) }));
                                dropdown.find('li').addClass('hide');
                                this.dom.asi.parent().addClass('prevent');
                                return false;
                            }else if(_.include(this.empty_condition_options, value)){
                                this.dom.asi.parent().addClass('prevent');
                                return false;
                            }else if(this.department_fields.indexOf(data.name) !== -1){
                                dropdown.append(WF_UTILS.mutedSearchItem(I18n.t('js_translations.workflows.ph_search_departments')));
                            } else if (isMspModule && (WORKFLOW_CONSTANTS.MSP.CONTACT_AUTOCOMPLETE_FIELDS.includes(data.name) || WORKFLOW_CONSTANTS.MSP.CLIENT_AUTOCOMPLETE_FIELDS.includes(data.name))) {
                              dropdown.append(WF_UTILS.mutedSearchItem(I18n.t('js_translations.workflows.search_'+data.name)));
                            } else if (isMspModule && data.name === 'department_id_value'){
                              dropdown.append(WF_UTILS.mutedSearchItem(I18n.t('js_translations.workflows.ph_search_departments')));
                            }
                            else{
                                if(this.ruletype == 'event' && _.include(WORKFLOW_CONSTANTS.LOOKUP_FIELD_TYPES, data.field_type)) {
                                    var attrVal = I18n.t('js_translations.filter_component.placeholders.any');
                                    dropdown.append(jQuery('<li class="mso">').attr({
                                        name: '--',
                                        id: attrVal
                                    }).text(unescapeHtml(attrVal)));
                                }
                                dropdown.append(WF_UTILS.mutedSearchItem(translate('autocomplete_type_more'), data.name));
                            }
                        }
                    }
                    // When condition name changed from generate_document to other condition, show/hide the checklist impact info banner
                    if(this.ruletype === 'action' && this.dom.data.name !== 'generate_document') {
                        DocGenUtils.showHideChecklistImpactInfoBanner(this.docGenServiceItemsMap);
                    }
                }else{
                    var hasDOM = ['text', 'number', 'paragraph', 'decimal', 'single_email', 'phone_number','url', 'date', 'date_time', 'rich_text', 'attachment'];
                    var forms= WORKFLOW_CONSTANTS.TEMPLATE_FORMS;
                    var id = data.name.concat('_').concat(Math.floor(Math.random()*10000));
                    var isAbsDateOpr = false;

                    if(data.domtype == 'business_hours_dropdown'){
                        if(this.dom.asi_parent.prev().is('[data-type="value"]')){
                            dropdown.parent().html(JST[this.templatepath['dropdown']]({options: this.addToObj(data.business_hours_choices) , type: type, select: data.domtype }));
                        }else{
                            dropdown.parent().html(JST[this.templatepath['dropdown']]({options: this.addToObj(data.choices) , type: type, select: data.domtype }));    
                        }
                        return false;
                    }else if(data.domtype == 'multiple_select_subconditions' || data.domtype === 'autocomplete_multiple_select_subconditions'){
                        dropdown.parent().html(JST[this.templatepath['dropdown']]({options: data.choices, type: type, domtype: data.domtype }));
                    }else if(data.domtype == 'checkbox'){
                        dropdown.parent().html(JST[this.templatepath['dropdown']]({options: this.ruletype != 'condition' ? [['0',translate('not_selected')],['1',translate('selected')]] : [['not_selected',translate('not_selected')],['selected',translate('selected')]] , type: type, select: data.domtype }));    
                        return false;
                    }else if(data.domtype == 'autocomplete'){
                        var _nametype = {
                            'from_email': { placeholder: translate('search_an_email') },
                            'department_id': { placeholder: translate('search_a_department') },
                            'department_id_value': { placeholder: translate('search_a_department') },
                            'user_id': { placeholder: translate('search_a_user')},
                            'email': {placeholder: translate('search_an_email') },
                            'to_emails': { placeholder: translate('search_an_email') },
                            'integration_id': { placeholder: translate('search_an_integration') },
                            'service_id':  {placeholder: translate('search_an_integration')},
                            'contract': {placeholder: translate('search_a_contract')},
                            'software_name': {placeholder: translate('search_a_software')},
                            'physical_subtype': {placeholder: translate('search_a_physical_subtype')},
                            'service_level': {placeholder: translate('search_a_service_level')},
                            'device_alias': {placeholder: translate('search_a_device_alias')},
                            'building_name': {placeholder: translate('search_a_building_name')},
                            'customer_name': {placeholder: translate('search_a_customer_name')},
                            'storage_room_name': {placeholder: translate('search_a_storage_room_name')},
                            'asset_type': {placeholder: translate('search_a_asset_type')},
                            'vendor_name': {placeholder: translate('search_a_vendor_name')},
                            'rack_name': {placeholder: translate('search_a_rack_name')},
                        };

                        dom.before(JST[this.templatepath['elements']]({ type: 'filter-'.concat(data.domtype), context: this, domtype: data.domtype, id:id, ele_data: _nametype[data.name] }));

                        var operator_value = this.dom.filter.find('.filter-selected[data-type="operator"]').attr('value');
                        if(this.dom.data.operatortype && this.dom.data.operatortype == 'email' && (operator_value == 'is' || operator_value == 'is_not')){
                            this.dom.filter.find('.autocomplete').addClass('email');
                        }
                    }else if($.inArray(data.domtype, hasDOM) != -1 || ($.inArray(data.field_type, hasDOM) != -1 && data.application_user_field)){

                        if (this.dom.filter.find('.filter-selected[data-type="value"]').attr('value') == 'select_date') {
                            this.dom.filter.find('.filter-selected[data-type="value"]').hide();
                        }

                        var domtype = null, relative_operator_name = null;

                        if (data.operatortype == 'reader' && (data.field_type == 'date' || data.field_type == 'date_time')) {
                            domtype = 'date';
                        } else if(_operator == 'is_empty' || _operator == 'is_not_empty') {
                            domtype = 'text';
                        } else {
                            domtype = data.domtype;
                        }
                        if ($.inArray(_operator, workflowPristineData.op_types.date.dynamic_values) != -1 && (domtype == 'date' || domtype == 'date_time')) {
                            isAbsDateOpr = true;
                            dropdown.parent().html(JST[this.templatepath['dropdown']]({options: this.store.multilevel_conditions_date, type: type, select: 'single', ruletype: this.ruletype }));
                        } else {
                            if (domtype == 'date' || domtype == 'date_time') {
                                domtype = ($.inArray(_operator, workflowPristineData.op_types.date.relative_values) != -1) ? 'numeric' : 'date';
                                relative_operator_name = (domtype == 'numeric') ? this.dom.target.text().split("'x'")[1] : null;
                            }
                            
                            // assign the relative_operator_name to 'for' for workitems filter to show the 'for' operator in filter
                            if (domtype == 'text' && this.isAggregateCondnModule()) {
                                relative_operator_name = 'for';
                            }
                            if(data.application_user_field){
                                dom.before(JST[this.templatepath['elements']]({ type: 'filter-'.concat(data.field_type), field_type: data.field_type, domtype: data.field_type, context: this, id:id, relative_operator_name: relative_operator_name}));
                            }
                            else if (data.operatortype == 'reader'){
                                var operatorName = this.dom.filter.find('.filter-selected[data-type="operator"]').attr('value'),
                                    value = this.dom.filter.find('.filter-selected[data-type="value"]').attr('value'),
                                    isEmptyCondOperator = _.include(this.empty_condition_options, operatorName),
                                    isEmptyCondValue = _.include(this.empty_condition_options, value);

                                if(isEmptyCondOperator){
                                    dom.before(JST[this.templatepath['elements']]({ type: 'filter-text', field_type: 'text', domtype: 'text', context: this, id: data.name.concat('_').concat(Math.floor(Math.random()*10000)) }));
                                    dropdown.find('li').addClass('hide');
                                }
                                if (isEmptyCondOperator || isEmptyCondValue){
                                    this.dom.asi.parent().addClass('prevent');
                                    this.setLabel();
                                    return false;
                                } else {
                                    dom.before(JST[this.templatepath['elements']]({ type: 'filter-'.concat(domtype), field_type: data.field_type, domtype: data.domtype, context: this, id:id, relative_operator_name: relative_operator_name}));
                                }
                            }
                            else{
                                dom.before(JST[this.templatepath['elements']]({ type: 'filter-'.concat(domtype), field_type: data.field_type, domtype: data.domtype, context: this, id:id, relative_operator_name: relative_operator_name}));
                            }
                        }
                        if(data.name == 'subject' || data.name == 'description' || data.name == "note" || ['custom_paragraph', 'custom_rich_text'].includes(data.field_type)){
                            dom.parent().find('.filter-selected:last').addClass('filter-selected-block');
                        }

                        if(this.ruletype == 'condition'){
                            //code added to append validation classes to dom based on operator types
                            var operator_value = this.dom.filter.find('.filter-selected[data-type="operator"]').attr('value');
                            var operatortype =
                                (data.operatortype == 'reader' && data.is_enhanced_reader_field) ? data.reader_operatortype : this.dom.data.operatortype;

                            // if operator is not 'IS' or 'ISNOT' remove url class from dom
                            if(this.dom.data.domtype == 'url' && ($.inArray(operator_value, ['is', 'is_not']) == -1)){
                                this.dom.filter.find('.dom-value-input').removeClass('url');
                            }

                            if(operatortype == 'email' && (operator_value == 'is' || operator_value == 'is_not')){
                                this.dom.filter.find('.dom-value-input').addClass('email');
                            }
                            if((_.include(['text', 'reader', 'text_with_list'], operatortype)) && (operator_value === 'any_of' || operator_value === 'none_of')){
                                var filterRow = this.dom.filter;
                                var element = filterRow.find('.dom-value-input');
                                filterRow.find('.filter-text').addClass("filter-selected-block");
                                element.addClass("has-word").select2({tags: [], selectOnBlur: true,
                                    tokenSeparators: [","], dropdownCssClass: "s2-empty"}).select2("open");
                            }
                        }

                        if(this.dom.data.domtype == 'single_email' && this.dom.data.name == 'add_a_cc' && this.ruletype == 'action'){
                            this.dom.filter.find('.dom-value-input').addClass('email');
                        }

                    }else if($.inArray(data.domtype, forms) != -1){
                        if(data.name === "add_note" && this.module == 'ticket') {
                            var choices = data.choices;
                            if(this.showLocalActions() && !isMspModule)
                                choices.unshift(this.approvalLookupFields);
                            data.choices = choices;
                        }
                        if(data.domtype === 'webhook'){
                            data.domtype = 'new_webhook';
                        }
                        end.before(JST[this.templatepath[data.domtype]]({ context: this, obj: data, id:id }));
                        if(data.name == 'send_email_to'){
                            if(this.module == 'change' || this.module == 'ticket' || this.module =="task" || this.module === 'asset' || this.module === 'alert' || this.module === 'application_user'){
                              this.applySendEmailToOptionsChanges(end.prev('.workflow-email').find('input.select-dropdown'), data.choices, [], data.init_data);
                            }
                            else {
                                this.applySendEmailToOptions(end.prev('.workflow-email').find('input.select-dropdown'), data.choices, []);
                            }
                        }
                    }else if(data.domtype == 'nested_field'){
                        end.before(this.buildNewNestedField(type, data));
                    }else if(this.module === 'application_user' && data.operatortype === "multi_select_choicelist"){
                        dropdown.parent().html(JST[this.templatepath['dropdown']]({options: data.choices, type: type, domtype: data.domtype }))
                        isAbsDateOpr = true;
                    }
                    if (!isAbsDateOpr) {
                        dropdown.find('li').addClass('hide');
                        this.dom.asi.parent().addClass('prevent');
                        this.dom.filter.find('.dom-value-input').focus();
                        return false;
                    }
                }

            }else if(type == 'reset'){
                dropdown.find('li').remove();
                dropdown.attr('data-type', '');
                this.dom.asi.parent().addClass('prevent');
                return false;
            }else if(type == 'from' || type == 'to'){
                if(data.domtype == 'nested_field'){
                    end.before(this.buildNewNestedField(type, data));
                    dropdown.find('li').addClass('hide');
                    this.dom.asi.parent().addClass('prevent');
                    return false;
                }else{
                    var obj = { from: { name: 'from', value: translate('from').toLowerCase() }, to: { name: 'to', value: translate('to').toLowerCase() } };
                    dropdown.parent().html(JST[this.templatepath['dropdown']]({options: [obj[type]] , type: type, domtype: data.domtype }));
                }
            }
        },
        handleSpecialFieldHandling: function(elements, obj, type, index) {
            switch (type) {
                case 'conditional_checkbox':
                    var specialFieldNode = _.find(this.store.special_fields, function (node) { if (node.name === 'conditional_checkbox') return node })
                    var checkBoxApiKey = specialFieldNode && specialFieldNode.apiAttribute;
                    var checkBoxValue = null;
                    if (elements[index + 1].name === 'conditional_checkbox') {
                            checkBoxValue = elements[index + 1].value;
                    }
                    if(checkBoxApiKey)
                        obj.set(checkBoxApiKey, checkBoxValue === 'on');
                    break;
                case 'alert-frequency':
                    var alertFrequencyValue = null;
                    for (var i = index; i < elements.length; i++) {
                        if (elements[i].name === 'alert-frequency') {
                            alertFrequencyValue = elements[i].value;
                            break;
                        }
                    }
                    if (alertFrequencyValue) {
                        obj.set('additional_field', [
                            {
                                name: obj.get('name'),
                                operator: obj.get('operator'),
                                value: obj.get('value')
                            },
                            {
                                name: 'alert_frequency',
                                operator: 'is',
                                value: alertFrequencyValue
                            }
                        ]);
                    }
                    break;
            }
        },
        parseBlockForm: function(elements, isSubcondition){
            var serialHash = new WF_UTILS.JSHashMap();
            var tempConstruct;
            var flag = false; 
            var name = this.ruletype;
            var valueArr = false;
            var list = [], approvalObj = {}, emailObj = {}, addNoteObj = {}, responderObj={};
            var self = this;
            var noteLookupList = [], responderLookupList = [], approvalLookupList = [], watcherLookupList = [], sharerLookupList = [], requesterLookupList = [], addaccLookupList = [];
            var approvalGroupIndex;
            if(isSubcondition == true){
                name = 'subcondition';
            }
            elements.each(function(item, index){
                if(item.name == name || flag){
                    if(!serialHash.get(name)){
                        serialHash.set(name, []); 
                    }
                    if(item.value == 'start') {
                        tempConstruct = new WF_UTILS.JSHashMap();
                        flag = true;
                        list = [];
                        emailObj = {};
                        approvalObj = {};
                        addNoteObj = {};
                        responderObj = {};
                        noteLookupList = [];
                        responderLookupList = [];
                        approvalLookupList = [];
                        requesterLookupList = [];
                        addaccLookupList = [];
                        watcherLookupList = [];
                        sharerLookupList = [];
                    } else if (item.value == 'end'){
                        if(tempConstruct.size()){
                            var obj = tempConstruct.getObj();

                            if (obj && obj.hasOwnProperty('name')) {
                                var serialList = serialHash.get(name);

                                if (window.approvalMailGroupEnabled) {
                                    if (obj.name === 'request_for_approval') {
                                        obj.group = [];
                                        approvalGroupIndex = serialList.length;
                                        serialList.push(obj);
                                    } else if (obj.name === 'send_approval_mail') {
                                        serialList[approvalGroupIndex].group.push(obj);
                                    } else {
                                        serialList.push(obj);
                                    }
                                } else {
                                    serialList.push(obj);
                                }
                            }
                        }
                        if(elements[index+1] && elements[index+1].name === 'special_field') {
                            self.handleSpecialFieldHandling(elements, tempConstruct, elements[index + 1].value, index + 1)
                        }
                        flag = false;
                        valueArr = false;
                    }else if(item.name == "operator" && (item.value == "any_of" || item.value == "none_of") ) {
                        valueArr = true;
                        tempConstruct.set(item.name, item.value);
                    } else if(item.value === '-1' && item.name === 'credential_id'){
                        tempConstruct.set(item.name, item.value);
                    }else if(item.value != window.WORKFLOW_FILTER.NO_SELECTION_TEXTS[0] && item.value != 'select_date') {
                        if (valueArr && item.name == "value") {
                            tempConstruct.set(item.name, item.value.split(","));
                        } else {

                            // for webhooks params[key] split params and key
                            var split_words = item.name.match(/(.*)\[(.*)\]/m);

                            if (split_words != null) {

                                var hash_name = split_words[1];
                                var hash_key = split_words[2];
                                var currentHash = tempConstruct.get(hash_name) || {};
                                currentHash[hash_key] = item.value;
                                tempConstruct.set(hash_name, currentHash);

                            } else {
                                if(['approval_reader_data', 'set_requester_reader_data', 'set_request_for_reader_data', 'add_watcher_reader_data', 'add_a_cc_reader_data'].includes(item.name)) {
                                    list.push(JSON.parse(item.value))
                                    tempConstruct.set('readers', list);
                                }
                                if(item.name === 'service_item_lookup_data'){
                                    var val = JSON.parse(unescape(item.value));
                                    approvalObj[val.itemId] = (approvalObj[val.itemId] === undefined) ? [] : approvalObj[val.itemId];
                                    approvalObj[val.itemId].push({
                                        'name': val.name || val.text,
                                        'value': val.value,
                                    });
                                    tempConstruct.set('sr_lookup_fields', approvalObj);
                                }
                                if (item.name == 'send_approval_mail_lookup_data'){
                                  approvalLookupList.push(item.value);
                                  tempConstruct.set('lookup_data', approvalLookupList);
                                  if (!tempConstruct.get('value')){
                                    tempConstruct.set('value', []);
                                  }
                                }
                                else if (item.name == 'set_requester_lookup_data' || item.name == 'set_request_for_lookup_data'){
                                    requesterLookupList.push(item.value);
                                    tempConstruct.set('lookup_data', requesterLookupList);
                                  if (!tempConstruct.get('value')){
                                    tempConstruct.set('value', []);
                                  }
                                }
                                else if (item.name == 'add_a_cc_lookup_data' || item.name == 'rg_list' || item.name == 'ag_list') {
                                    if(item.name == 'add_a_cc_lookup_data'){
                                        addaccLookupList.push(item.value);
                                        tempConstruct.set('lookup_data', addaccLookupList);
                                    }
                                    if (!tempConstruct.get('value')) {
                                        tempConstruct.set('value', []);
                                    }
                                }
                                else if (item.name == 'add_watcher_lookup_data'){
                                  watcherLookupList.push(item.value);
                                  tempConstruct.set('lookup_data', watcherLookupList);
                                }
                                else if (item.name === 'share_ticket_with_lookup_data'){
                                  sharerLookupList.push(item.value);
                                  tempConstruct.set('lookup_data', sharerLookupList);
                                }
                                else if (item.name == 'responder_id_lookup_data' || item.name == 'owner_id_lookup_data'){
                                  tempConstruct.set('lookup_data', item.value);
                                }
                                if(item.name === 'responder_id_service_item_data'){
                                    var val = JSON.parse(item.value);
                                    responderObj[val.itemId] = {
                                        'name': val.name || val.text,
                                        'value': val.value
                                    }
                                    tempConstruct.set('sr_lookup_fields', responderObj);
                                }
                                if (item.name === 'custom_date_service_item_data') {
                                    var val = JSON.parse(unescape(item.value));
                                    responderObj[val.itemId] = {
                                        'name': val.name || val.text,
                                        'value': val.value
                                    }
                                    tempConstruct.set('sr_fields', responderObj);
                                }
                                if(item.name == 'send_email_data') {
                                    // unescape special characters then parse (escaped select2-data)
                                    try{
                                      var val = JSON.parse(unescape(item.value));
                                    } catch(e){
                                      return;
                                    }
                                    if (val.parentID && val.parentID == 'lookup_data'){
                                      noteLookupList.push(val.value); // add_note and send_email_to action tkt lookup
                                      tempConstruct.set('lookup_data', noteLookupList);
                                    }else if(val.parentID || (val.group && val.group == 'multilevel')) {
                                        var selectedNode = _.find(workflowModal.store.multilevel_conditions, function(data) {
                                            return (data.id == val.id || (val.parentID && data.id == val.parentID));
                                        });
                                        var selectedField = _.find(selectedNode.choices, function(choice) {
                                            return choice.name == val.value && choice.source;
                                        }) || {};
                                        var obj = {
                                            'node_id': selectedNode.node_id,
                                            'name': val.name || val.text,
                                            'value': val.value,
                                            'id': selectedNode.id,
                                            'parentID': selectedNode.id || val.parentID,
                                            'fieldName': val.fieldName
                                        }
                                        if(selectedField.source == 'group') {
                                            obj['type'] = 'group';
                                        }
                                        list.push(obj);
                                        tempConstruct.set('readers', list);
                                    }
                                }
                                if (item.name != 'name' && (tempConstruct.get(item.name) || tempConstruct.get(item.name) === '')) {
                                    var multiple_select = tempConstruct.get(item.name);
                                    if (multiple_select instanceof Array) {
                                        multiple_select.push(item.value);
                                    } else {
                                        multiple_select = [multiple_select, item.value];
                                    }
                                    tempConstruct.set(item.name, multiple_select);
                                } else if (item.name == "lookup_type") {
                                    tempConstruct.set(item.name, item.value);
                                } else {
                                    if (item.value != 'from' && item.value != 'to') {

                                        if (item.name == 'nested_rules' || item.name == 'to_nested_rules' || item.name == 'from_nested_rules') {
                                            if(typeof item.value === 'string'){
                                                item.value = JSON.parse((item.value).replace(/\\/g, '\\\\'));
                                            }
                                        }
                                        if (item.name != 'dummy') {
                                            if (item.name.indexOf('content') > -1) {
                                                // here the item name comes as: content_type_1987 => which gets converted to content_type and added to the Set
                                                item.name = (item.name.indexOf('content_type') > -1) ? 'content_type' : 'content_layout';
                                            }
                                            // Special Handling to add additional details for reader data
                                            if(item.name == 'parent_value' && (!['requester', 'requester_for', 'task', 'ticket', 'problem', 'change', 'release', 'system', 'asset', 'service_request_fields'].include(item.value))) {
                                                // Parent value will be set as node value
                                                if(item.value) {
                                                    tempConstruct.set('parent_type', WF_UTILS.getFieldType(item.value));
                                                } else {
                                                    tempConstruct.remove('parent_value');
                                                }
                                            }
                                            if(item.name == 'webhook_header_key'){
                                                var currentHash = tempConstruct.get('webhook_headers') || {};
                                                currentHash[item.value] = {};
                                                tempConstruct.set('webhook_headers', currentHash);
                                            }
                                            else if(item.name == 'webhook_header_val'){
                                                var tempHash = tempConstruct.get('webhook_headers');
                                                var lastElement = Object.keys(tempHash).last();
                                                // setting header_value to the last element(last header key) in hash
                                                tempHash[lastElement] = item.value;
                                                tempConstruct.set('webhook_headers', tempHash);
                                            }
                                            tempConstruct.set(item.name, item.value);
                                            tempConstruct.remove('send_email_data');
                                            tempConstruct.remove('approval_reader_data');
                                            tempConstruct.remove('set_requester_reader_data');
                                            tempConstruct.remove('set_request_for_reader_data');
                                            tempConstruct.remove('add_a_cc_reader_data');
                                            tempConstruct.remove('service_item_lookup_data');
                                            tempConstruct.remove('responder_id_service_item_data');
                                            tempConstruct.remove('custom_date_service_item_data');
                                            tempConstruct.remove('webhook_header_key');
                                            tempConstruct.remove('webhook_header_val');
                                            tempConstruct.remove('send_approval_mail_lookup_data');
                                            tempConstruct.remove('set_requester_lookup_data');
                                            tempConstruct.remove('set_request_for_lookup_data');
                                            tempConstruct.remove('add_a_cc_lookup_data');
                                            tempConstruct.remove('add_watcher_lookup_data');
                                            tempConstruct.remove('add_watcher_reader_data');
                                            tempConstruct.remove('share_ticket_with_lookup_data');
                                            tempConstruct.remove('responder_id_lookup_data');
                                            tempConstruct.remove('owner_id_lookup_data');
                                        }
                                    }
                                }

                            }
                        }
                    }
                }

            });
            return serialHash.get(name);
        },
        updateDomtype: function(filter_data, parent, field_type){
            if(this.ruletype === 'condition' && typeof parent !== undefined && filter_data){
                // select the parent wrapper irrespective of subcondition or not
                var evaluate_on = parent.closest('.filter-wrapper.condition');
                    evaluate_on = evaluate_on.find('[name="evaluate_on"]').val();

                if(evaluate_on){
                   if (field_type && WF_UTILS.isPrefixedNode(field_type) || field_type === undefined && WF_UTILS.isPrefixedNode(WF_UTILS.getFieldType(evaluate_on))) {
                        // updating dom type for choices to populate operators
                        var field_type = field_type || WF_UTILS.getFieldType(evaluate_on),
                            store_type = WORKFLOW_CONSTANTS.STORE_TYPES[field_type];
                        if (field_type === window.LOOP.NODE_NAMES.LOOP_BLOCK) {
                            this.pristine_condition_data = jQuery.extend(true, {}, this.addToHash(workflowModal.wfLoopConfig.nodeMeta.fields));
                        } else {
                            this.pristine_condition_data = jQuery.extend(true, {}, this.addToHash(workflowModal['store'][store_type][evaluate_on]['options']));
                        }
                    } else if (evaluate_on == window.SUBFLOW.NODE_RANGE_ID) {
                        this.pristine_condition_data = jQuery.extend(true, {}, this.addToHash(workflowModal['store']['current_input'][evaluate_on]['options']));
                    } else {
                        this.pristine_condition_data = jQuery.extend(true, {}, this.addToHash(workflowPristineData['conditions'][evaluate_on]));
                    }
                }

                var op_dom = parent.find('.filter-selected[data-type="operator"]');
                var name_dom_value = parent.find('.filter-selected[data-type="name"]').attr('value');
                var original_filter_data = jQuery.extend(true, {}, this.pristine_condition_data.get(name_dom_value));
                if(op_dom.length === 1){
                    var op_dom_value = op_dom.attr('value');
                    if (filter_data.operatortype == 'reader' && filter_data.field_type == 'custom_dropdown') {
                        filter_data.domtype = (_.include(this.include_condition_options, op_dom_value)) ? 'multiple_select' : 'dropdown';
                    } else if (window.isWaasAssetWorkflowEnabled && filter_data.operatortype == 'reader' && filter_data.field_type == 'custom_lookup_bigint') {
                        filter_data.domtype = (_.include(this.include_condition_options, op_dom_value)) ? 'autocomplete_multiple_select' : 'autocomplete';
                    } else if((_.include(this.include_condition_options, op_dom_value) && name_dom_value !=='requested_catalog_items') || (op_dom_value === 'does_not_include' && name_dom_value === 'requested_catalog_items')){
                        if(((department_search_enabled || isMspModule) && (this.department_fields.indexOf(name_dom_value) !== -1))|| (isMspModule && (WORKFLOW_CONSTANTS.MSP.CONTACT_AUTOCOMPLETE_FIELDS.includes(name_dom_value) || WORKFLOW_CONSTANTS.MSP.CLIENT_AUTOCOMPLETE_FIELDS.includes(name_dom_value))) || name_dom_value === 'associated_asset_ids' || name_dom_value === 'impacted_service_ids' || D42WorkflowUtils.isAssociatedAssetAutocompleteField(name_dom_value) || WF_UTILS.isServiceOrIntegration(name_dom_value)){
                            filter_data.domtype = 'autocomplete_multiple_select';
                        }else if(name_dom_value === 'user_id' && (this.module == 'asset' || (window.isWaasAssetWorkflowEnabled && ['problem', 'release'].includes(this.module)))){
                            filter_data.domtype = 'autocomplete_multiple_select';
                        }else if((name_dom_value === 'tag_names' || name_dom_value === 'alert_tags'    || name_dom_value === 'contract') && (this.module === 'ticket' || this.module === 'task' || this.module === 'alert' || this.module === 'application_user')){
                            filter_data.domtype = 'autocomplete_multiple_select';
                        }else if((name_dom_value === 'software_name') && (this.module === 'application_user')){
                            filter_data.domtype = 'autocomplete_multiple_select_subconditions';
                        }else if (WF_UTILS.isWaasAssetAutocompleteField(name_dom_value) ){
                            filter_data.domtype = 'autocomplete_multiple_select';
                        }
                        else if(window.isWaasBasedAssetWorkflow && name_dom_value === 'department_id'){
                            filter_data.domtype = 'autocomplete_multiple_select';
                        }   
                        else{
                            filter_data.domtype = 'multiple_select';
                        }
                    }else if((this.module === 'ticket' || this.module === 'alert') && WF_UTILS.isServiceOrIntegration(name_dom_value) && _.include(['is','is_not'], op_dom_value)) {
                        filter_data.domtype = 'autocomplete';
                    }else if(WF_UTILS.isWaasAssetAutocompleteField(name_dom_value) && _.include(['is','is_not'], op_dom_value)) {
                        filter_data.domtype = 'autocomplete';
                    }else if(this.module !== 'ticket' && evaluate_on !== 'ticket' && (name_dom_value === 'department_id' || (name_dom_value === 'user_id' && this.module == 'asset')) && _.include(['is','is_not'], op_dom_value)){
                        if(department_search_enabled || name_dom_value === 'user_id' || (name_dom_value=='department_id' && window.isWaasBasedAssetWorkflow)){
                            filter_data.domtype = 'autocomplete';
                        }else{
                            filter_data.domtype = 'dropdown';
                        }
                    }else if((this.module === 'ticket' || evaluate_on === 'ticket') && (_.include(['department_name', 'department_names', 'job_title'], name_dom_value)) && !_.include(this.include_condition_options, op_dom_value)){
                        filter_data.domtype = 'text';
                    // is requested items
                    }else if(parent.is('.sub-condition') && parent.parents('.filter-wrapper.condition').find('[data-type="name"]').first().attr('value') === 'requested_catalog_items'){
                        var sub_filter_data = jQuery.extend(true, [], subconditions_hash.get(parent.closest('.subcondition').attr('data-id')));
                        var sub_dom_data = jQuery.extend(true, {}, _.find(sub_filter_data, function(obj){ return obj.name === parent.find('.filter').find('[data-type="name"]').attr('value') }));
                        filter_data.domtype = sub_dom_data.domtype;
                    } else  {
                        filter_data.domtype = original_filter_data.domtype;
                    }
                }
                var isSubConditionFilter = parent.closest('.subcondition');
                var valueDomEl = parent.find('.filter-selected[data-type="value"]');
                if (this.isAggregateCondnModule(evaluate_on) && filter_data.domtype == 'text' && valueDomEl.length && !isSubConditionFilter.length) {
                    filter_data.domtype = 'single_select_subconditions';
                }
            }
            return filter_data;
        },
        
        validateFilters: function(){
            var that = this;
            var ruletype = that.ruletype;
            var _hash = that.store[ruletype];
            var rules = $('.rules');
            var filters = rules.find('.filter:not(.approval-group)');
            var custom_input_box = $('.multi-input[type="number"]');
            rules.find('label.error, .filter-error').remove();
            filters.removeClass('error');

            var action_performed_on = $('#action_performed_on').val();

            if(custom_input_box.length){ // prevent skipping validation
                custom_input_box.closest('ul').find('.pill-nav').trigger('click');
            }
            for(var z = 0; z < filters.length; z++){
                var obj = null;
                var valid;

                var value = $(filters[z]).find('.filter-selected[data-type="name"]').attr('value');
                var parent = $(filters[z]).closest('.controls');

                if(ruletype == 'condition'){
                    var fieldType = $(filters[z]).find('.filter-selected[data-type="name"]').data('field_type');
                    var sub_rule = parent.closest('.subcondition');
                    if(sub_rule.length != 0){
                        obj = that.addToHash(subconditions_hash.get(sub_rule.data('id'))).getObj(value);
                    }else{
                        if (fieldType && (WF_UTILS.isPrefixedNode(fieldType) || fieldType === 'input')) {
                            obj = that.store[WORKFLOW_CONSTANTS.STORE_TYPES[fieldType]][parent.find('input[name="evaluate_on"]').attr('value')].hash.get(value);
                        }
                        else if(this.isMultiCondModule){
                            // Check if the condition type is ticket/requester, if empty then set it to 'ticket' by default
                            var condType = parent.find('input[name="evaluate_on"]').attr('value') || this.module;
                            obj = _hash[condType] && _hash[condType].hash.get(value);
                            if (!obj && condType == window.SUBFLOW.NODE_RANGE_ID) {
                                obj = that.addToHash(workflowModal['store']['current_input'][condType]['options']).get(value);
                            }
                        }else{
                            obj = _hash[this.module].hash.get(value);
                        }
                    }
                }else if(ruletype == 'event'){
                    obj = _hash.hash.get(value);
                }else if(ruletype == 'action'){
                    obj = _hash[action_performed_on].hash.get(value);
                }else if(ruletype === 'orchestration'){
                    obj = _hash[this.module].hash.get(value)
                }

                if (window.approvalMailGroupEnabled && value === 'request_for_approval') {
                    var approvalStatusFilters = filters.find('.filter-selected[data-type="name"][value="approval_status"]');
                    if (approvalStatusFilters.length) {
                        toastr.error(I18n.t('js_translations.workflows.approval_conflict_action'));
                        // show error for Set Approval Status as
                        approvalStatusFilters.each(function () {
                            var approvalStatusParent = $(this).closest('.controls');
                            approvalStatusParent.find('.filter').addClass('error');
                            approvalStatusParent.append('<label class="filter-error"></label>');
                        });
                        // show error for Request for approval
                        parent.find('.filter').addClass('error');
                        parent.append('<label class="filter-error"></label>');
                    }
                    var approvalGroups = parent.find('.approval-groups-container .filter.approval-group');
                    if (approvalGroups.length) {
                        if (approvalGroups.length > window.approvalMailGroupLimit) {
                            parent.append('<label class="filter-error">'+ I18n.t('js_translations.workflows.approval_group_limit', { limit: window.approvalMailGroupLimit }) +'</label>');
                            approvalGroups.slice(window.approvalMailGroupLimit).addClass('error');
                        } else {
                            approvalGroups.each(function() {
                                var group = jQuery(this);
                                group.removeClass('error');
                                if (!group.find('input, select').valid()) {
                                    group.addClass('error');
                                }
                            });
                        }
                    } else {
                        parent.find('.filter').addClass('error');
                        parent.append('<label class="filter-error">'+ translate('incomplete_field') +'</label>');
                    }
                    continue;
                }

                valid = that.validateCurrentFilter(obj, ruletype, parent);
                if(!valid){
                    var errorMessage = obj.state === 2 ? translate('archived_error_message') : translate('incomplete_field');
                    parent.find('.filter').addClass('error');
                    parent.append('<label class="filter-error">'+ errorMessage +'</label>');
                } else if (ruletype === 'action' && obj.name === 'generate_document') {
                    // This will append error for invalid service items.
                    this.validateGenerateDocumentData(parent);
                }
            }
            if(ruletype === 'orchestration'){
                var configType = $('input[name=orch_config_type]:checked').val();
                if(configType === 'saved') {
                    $('.config-error').toggleClass('hide', $('.orch-saved-config option:selected').val() !== undefined);
                } else if(configType === 'dynamic') {
                    $('.config-error').toggleClass('hide', $('.orch-dynamic-config textarea').val() !== '');
                }
                $('.osr-config-error').toggleClass('hide', $('.osr_config').select2('data') !== null);
            }
            else if (ruletype === "reader"){
                if (this.module === 'task'){
                    $('#reader-filters ul[data-type="value"] li[name="title"]').remove();
                }
                $('#reader-filters').conditionFilter('validate');
            }
        },
        validateTimeValueForScheduledEvent: function(scheduleForm) {
            const timezoneOffset = scheduleForm.find('select[name=timezone]').find(`option[value='${scheduleForm.find('select[name=timezone]').val()}']`).text().slice(4, 10);
            const datetime = moment(`${scheduleForm.find('input[name=schedule_date]').val()} ${scheduleForm.find('select[name=time]').val()}`);
            const datetimeWithZone = moment()
                .zone(timezoneOffset)
                .set('year', datetime.get('year'))
                .set('month', datetime.get('month'))
                .set('date', datetime.get('date'))
                .set('hour', datetime.get('hour'))
                .set('minute', datetime.get('minute'));
            const currentDateTime = moment().zone(timezoneOffset);
            return datetimeWithZone.isAfter(currentDateTime)
        },
        validateScheduleData: function(schedule_form, form_json) {
            var schedule_type = form_json.schedule_type, result = false;
            switch(schedule_type) {
                case WORKFLOW_CONSTANTS.SCHEDULE_TYPE_HASH['daily']:
                    result = true;
                    break;
                case WORKFLOW_CONSTANTS.SCHEDULE_TYPE_HASH['weekly']:
                    if (!form_json['weekdays']) {
                        jQuery('#week-dropdown').find('select[name=weekdays]').parent().append('<label class="filter-error">'+ translation_keys['required_message'] +'</label>');
                    } else {
                        result = true;
                    }
                    break;
                case WORKFLOW_CONSTANTS.SCHEDULE_TYPE_HASH['monthly']:
                    if (!form_json['months']) {
                        jQuery('#month-dropdown').find('select[name=months]').parent().append('<label class="filter-error">'+ translation_keys['required_message'] +'</label>');
                    } else {
                        form_json['months'] = schedule_form.find('select[name=months]').val();
                        result = true;
                    }
                    break;
                case WORKFLOW_CONSTANTS.SCHEDULE_TYPE_HASH['once']:
                    if (window.subflowEnabled && !this.validateTimeValueForScheduledEvent(schedule_form)) {
                        jQuery('#time-and-timezone-section').append(`<label class="filter-error">${I18n.t('js_translations.wf_scheduled_event.schedule_time_invalid')}</label>`);
                    } else {
                        result = true;
                    }
                    break;
            }
            return result;
        },
        /** Used to determine whether a filter is complete or not
            based on the validity check the input placeholder is prevented from typing further
        */
        validateCurrentFilter: function(obj, ruletype, parent){
            var validity;
            var field_type;
            var selected = parent.find('.filter-selected');
            var evaluate_on = parent.closest('.filter-wrapper.condition').find('[name="evaluate_on"]').val();
            if(obj && obj.operatortype == 'reader' && !obj.is_non_reader) {
                obj = this.updateDomtype(obj, parent, obj.operatortype);
            } else {
                obj = this.updateDomtype(obj, parent);
            }
            if(ruletype == 'condition'){
                if(obj.domtype == 'autocomplete_multiple_select' || obj.domtype == 'multiple_select' || obj.domtype == 'multiple_select_subconditions' || obj.domtype === 'autocomplete_multiple_select_subconditions'){
                    validity = selected.filter('[data-type="value"]').length >= 1 ? true : false;
                }else if(obj.domtype == 'business_hours_dropdown'){
                    if(obj.business_hours_choices.length > 0){
                        validity = selected.filter('[data-type="value"]').length == 2 ? true : false;
                    } else {
                        validity = selected.filter('[data-type="value"]').length == 1 ? true : false;
                    }
                }else if(obj.domtype == 'date' || obj.domtype == 'date_time'){
                    validity = false;
                    var value = parent.find('.filter-selected[data-type="value"]').attr('value'),
                    operator = parent.find('[data-type=operator]').attr('value');
                    if (value == 'is_not_empty' || value == 'is_empty') {
                        validity = true;
                    } else if (_.include(workflowPristineData.op_types.date.dynamic_values, operator)) {
                        if (value == 'select_date' || parent.find('.hasDatepicker').length != 0) {
                            if (parent.find('.hasDatepicker').length != 0 && parent.find('.hasDatepicker').val() != '') {
                                validity = true;
                            } else {
                                validity = false;
                            }
                        } else {
                            validity = value != undefined && value.length > 0 ? true : false; 
                        }
                    } else if (_.include(workflowPristineData.op_types.date.relative_values, operator)) {
                        validity = selected.find('input[name=value]').val().length == 0 ? false : true; 
                    } else if (parent.find('.hasDatepicker').length != 0 && parent.find('.hasDatepicker').val() != '') {
                        validity = true;
                    }
                }else{
                    if(jQuery('#exp_body').is(':visible')){ // expression
                        validity = jQuery.trim(jQuery('#exp_body').val());
                    }
                    else {
                        var domtype = selected.filter('[data-type="value"]').attr('domtype');
                        if (domtype == 'date' || domtype == 'date_time') {
                            validity = selected.filter('[data-type="value"]').length > 0;
                        } else if (['single_select_subconditions', 'dropdown'].includes(obj.domtype) && this.isAggregateCondnModule(evaluate_on)) {
                            var valueDomExist = Boolean(selected.filter('[data-type="value"]').length);
                            var aggDomExist = Boolean(selected.filter('[data-type="aggregate_condition"]').length);
                            validity = valueDomExist && aggDomExist
                            if (selected.filter('[data-type="aggregate_condition"]').attr('value') == WORKFLOW_CONSTANTS.AGGREGATE_CONDITIONS.SPECIFIC_ITEMS) {
                                // Check whether the subcondition is added when specific workitems/pullrequest dropdown option is selected
                                var controlGroupEl = parent.parent();
                                var subConditionExist = Boolean(controlGroupEl.find('.subcondition').length);
                                validity = validity && subConditionExist;
                            }
                        } else {
                            validity = selected.filter('[data-type="value"]').length == 1;
                        }
                    }
                }
            }else if(ruletype == 'action'){
                if(parent.find('.filter-form').length){
                    validity = true;
                }else{
                  if (_.include(['multiple_select', 'autocomplete_multiple_select'], obj.domtype) || (obj.domtype == 'dependent_multiselect' && (workflow_module == 'change' || workflow_module == 'task' || workflow_module == 'asset'))){
                        validity = selected.filter('[data-type="value"]').length >= 1 ? true : false;
                    }else if(obj.type != undefined && obj.type == 0){
                        validity = selected.filter('[data-type="name"]').length == 1 ? true : false;
                    }else{
                        if (selected.filter('[data-type="value"]').attr('value') === 'select_date') {
                            validity = selected.filter('.filter-date').find('input').val().length == 0 ? false : true;
                        } else {
                            validity = selected.filter('[data-type="value"]').length == 1 ? true : false;   
                        }
                    }
                }
            }else if(ruletype == 'event'){
                if(obj.type == 0){
                    validity = selected.filter('[data-type="name"]').length == 1 ? true : false;
                }else if(obj.type == 1){
                    validity = selected.filter('[data-type="value1"]').length == 1 ? true : false;
                }else if(obj.type == 2){
                    validity = selected.filter('[data-type="value2"]').length == 1 ? true : false;
                }
            }else if(ruletype === 'orchestration'){
                validity = (selected.filter('[data-type="value"]').length == 1 && parent.find('.filter-form').length) ? true : false;
            }
            //  Check for archived fields
            validity = obj.state === 2 ? false : validity;
            return validity;
        },

        removePreviousDocGenLabels: function(parent) {
            parent.find('.filter.error').removeClass('error');
            parent.find('.filter-error, .filter-warning, .doc-temp-validation-loader').remove();
        },

        validateGenerateDocumentData: function(parent, showEmptyError, selectedItemId) {
            // After choices selection, custom blur event calls the validateGenerateDocumentData function again, so we need to return if the validation is in progress
            if($(this.modal).hasClass('is-modal-busy')) return;
            this.closeServiceItemsIssuesModal();
            const selected = parent.find('.filter-selected[data-type="value"]');
            const filterId = parent.closest('div.control-group').attr('data-id');
            let errorMessage = '';
            this.removePreviousDocGenLabels(parent);
            // throw error if selected service items are more than the limit
            const docGenLimit = window.DOC_GEN_CONSTANTS.SERVICE_ITEMS_LIMIT;
            if (selected.length > docGenLimit) {
                errorMessage = I18n.t('js_translations.workflows.doc_gen.limit_error', { limit_count: docGenLimit });
                parent.find('.filter').addClass('error');
                parent.append($('<label class="filter-error">'+ errorMessage +'</label>'));
                parent.find('.filter-input').addClass('prevent');
                parent.find('li').addClass('hide');
                return false;
            }
            // show deleted service items error in edit case
            if (showEmptyError && selected.length === 0) {
                errorMessage = I18n.t('js_translations.workflows.doc_gen.service_items_deleted');
                parent.find('.filter').addClass('error');
                parent.append($('<label class="filter-error">'+ errorMessage +'</label>'));
                return false;
            }
            const isChoiceAddition = !!selectedItemId;
            const templateId = selectedItemId && this.docGenServiceItemsMap[selectedItemId].templateId;

            const validateServiceItems = () => {
                const result = window.DocGenUtils.validateSelectedServiceItems(selected, this.docGenServiceItemsMap, this.docGenFieldsMap, isChoiceAddition, window.docListViewEnabled);
                this.docGenServiceItemsErrorsMap[filterId] = result.serviceItemsErrors;
                if (result.totalErrorCount === 0) return true;
                const descriptor = window.DocGenUtils.getServiceItemValidationMessageDescriptor(
                    result,
                    selected,
                    filterId,
                    {
                      workspaceId: workflowModal.workspace_data.current,
                      hasAccess: hasServiceCatalogPrivilege
                    }
                );
                const errorMessage = JST[this.templatepath[descriptor.templateName]](descriptor.data);
                parent.find('.filter').addClass('error');
                parent.append($('<label class="filter-error">'+ errorMessage + '</label>'));
                return false;
            }

            if(window.docListViewEnabled) {
                if(isChoiceAddition) {
                    if(!this.docGenFieldsMap[selectedItemId]) {
                        this.removePreviousDocGenLabels(parent);
                        parent.append(window.DocGenUtils.getServiceItemValidationLoader(selected));
                        $(this.modal).addClass('is-modal-busy');
                        this.service.getDocumentTemplateFields(templateId, {
                            success: (response) => {
                                this.docGenFieldsMap[selectedItemId] = response.fields;                                
                            },
                            complete: () => {
                                this.removePreviousDocGenLabels(parent);
                                validateServiceItems();
                                $(this.modal).removeClass('is-modal-busy');
                            }
                        });
                    } else {
                        validateServiceItems();
                    }
                } else {
                    validateServiceItems();
                }
            } else {
                validateServiceItems();
            }
        },

        renderServiceItemsErrors: function(filterId) {
            // remove the previous content
            $('.service-items-issues-modal').remove();
            var issuesModal = JST[this.templatepath['service_items_issues_modal']]({
                serviceItems: this.docGenServiceItemsErrorsMap[filterId],
                workspaceId: workflowModal.workspace_data.current,
                hasServiceCatalogAccess: hasServiceCatalogPrivilege
            });
            $(this.modal).prepend(issuesModal);
            $('.service-items-issues-modal').addClass('open');
        },

        openServiceItemsIssuesModal: function(event) {
            // close all the modals that are opened other than main workflow modal
            $('.workflow-modal .x_close').click();
            var filterId = event.target.getAttribute("data-filter-id");
            this.renderServiceItemsErrors(filterId);
        },

        closeServiceItemsIssuesModal: function() {
            $('.service-items-issues-modal').removeClass('open').empty();
        },
        
        parseEditData: function(_data, ruletype){
            var state = {},
                orch_data = [];
            state['label'] = _data.label;
            if(ruletype == 'event'){
                state['performer'] = _data.data.performer;
                state['data'] = _data.data.events; 
            }else if(ruletype == 'action'){
                if(_data.data.target == 'associated_successor_tickets' && this.employee_onboarding_enabled == false && this.employee_offboarding_enabled == false){
                    state['performer'] = 'ticket'
                    state['original_performer'] = 'associated_successor_tickets'
                } else if(_data.data.target === 'update_alert') {
                    // This will be handled later based on associate dropdown selection.
                    state['performer'] = 'alert';
                } else if(window.isWaasBasedAssetWorkflow  && ['device', 'resource', 'asset'].includes(_data.data.target)){
                    state['performer'] = 'asset';
                } else {
                    state['performer'] = _data.data.target;
                }
                state['data'] = _data.data.actions;    
            }else if(ruletype == 'orchestration'){
                orch_data.push(_data.data)
                state['performer'] = this.module;
                state['data'] = orch_data;
            }else{
                state['performer'] = Object.keys(_data.data)[0];
                state['data'] = _data.data[state['performer']];
            }

            return state;
        },
        fetchNodeItemsForEachStage : function(node_type, stageID, _this, prevNode, $node, currentNodeType){
            contextNodeService.contextPlaceholders(stageID, _this.module, prevNode, node_type, currentNodeType);
            var node_items = contextNodeService.dropdownItems.call(this, stageID, _this.module, $node, node_type, currentNodeType);
            this.store.multilevel_conditions = this.store.multilevel_conditions.concat(node_items);
            if (node_type == 'expression') {
                node_items = node_items.filter(function(item) { return item.choices[0].domtype == 'date' || item.choices[0].domtype == 'date_time'})
            }
            if (node_type !== window.LOOP.NODE_NAMES.LOOP_BLOCK) {
                this.store.multilevel_conditions_date = this.store.multilevel_conditions_date.concat(node_items);
            }
        },
        handleNodeFilterState: function(isNewNode) {
            if (this.ruletype === 'action') {
                // handle request_for_approval editable state
                var sendApprovalMailAction = this.getApprovalGroupFilter();
                if (window.approvalMailGroupEnabled) {
                    if (sendApprovalMailAction && this.nodePosition) {
                        // Show action only for leaf nodes.
                        // The logic here assumes that any node with a Horizontal or Vertical link is not a leaf node.
                        if (!isNewNode && (jQuery('#' + this.nodePosition + 'HLink').length || jQuery('#' + this.nodePosition + 'VLink').length)) {
                            sendApprovalMailAction.meta.filter.disabled = true;
                            sendApprovalMailAction.meta.filter.hidden = true;

                            var disabledFilterIndex = this.disabledFilters.fields.indexOf('request_for_approval');
                            if (disabledFilterIndex > -1) {
                                this.disabledFilters.fields.splice(disabledFilterIndex, 1);
                            }
                        } else {
                            // reset hidden state
                            sendApprovalMailAction.meta.filter.disabled = false;
                            sendApprovalMailAction.meta.filter.hidden = false;
                        }
                    }
                }
                else if (workflow_module == 'task' && sendApprovalMailAction && this.nodePosition){
                    //Any node with a Horizontal or Vertical link is not a leaf node and for non-leaf node, send_approval_mail option will be hidden from dropdown
                    if (jQuery('#' + this.nodePosition + 'HLink').length || jQuery('#' + this.nodePosition + 'VLink').length) {                        
                        sendApprovalMailAction.hidden = true;
                    }
                    else {
                        // reset hidden option
                        sendApprovalMailAction.hidden = false;
                    }
                }

                // reset disabled 'action - filters'
                if (this.disabledFilters.fields.length) {
                    var filterHash = this.store.action[this.disabledFilters.module].hash;
                    jQuery.each(this.disabledFilters.fields, function(index, field) {
                        if (field === 'request_for_approval') {
                            this.getApprovalGroupFilter().meta.filter.disabled = false;
                        } else {
                            filterHash.get(field).disabled = false;
                        }
                    }.bind(this));
                    this.disabledFilters.fields = [];
                }
            }
        },
        renderModal: function($node){
            var _this = this,
                is_new_node = $('#'.concat(this.grid_id)).attr('data-new') == 'true';

            this.nodePosition = $node.attr('id');
            this.handleNodeFilterState(is_new_node);

            // clear default options on modal open
            this.service.autoCompleteWithDefaultOptions.clear();

            // If the current node is a node attached to the approval action, it's stage id will be updated only after saving the data
            var currentNode = workflowEditor.grid[$node.attr('id')],
                prevNode = currentNode && workflowEditor.grid[currentNode.prev_connected_id],
                stageID = (prevNode && prevNode.type == 'approval') ?
                            Number($node.data('stage_id')) + 1 :
                            $node.data('stage_id');
            var isDoUntilCondition = window.isLoop && this.grid_id == window.LOOP.DO_UNTIL_GRID_ID;
            var currentNodeType = isDoUntilCondition && 'do-until' || '';

            if(is_new_node || this.wf_node_id == '1' || $node.hasClass('copy-source-node')){ // dont clear movingNodes from copy source node
                this.show_delete_node = false;
            }else{
                this.show_delete_node = true;
                window.workflowEditor.movingNodes = {}; // clear this obj for update
            }
            if (!(_.include(WORKFLOW_CONSTANTS.CUSTOM_FILTER_MODAL, this.ruletype))){
                // handle non-installed orchestration-app
                if(this.ruletype == 'orchestration' && this.editdata){
                    var orchestrationApp = this.store.orchestration[this.module].hash.get(this.editdata.data[0].app_name);
                    if(orchestrationApp.extension_id){
                        this.editdata.name = orchestrationApp.value;
                        this.editdata.extension_id = orchestrationApp.extension_id;
                        this.editdata.category_id = orchestrationApp.category_id;
                    }
                }
                if(!$node.hasClass('copy-source-node')) {
                    $(this.modal_body).html(JST[this.templatepath['rule_container']]({context: this}));
                    $(this.modal_type_text).text(translate('add_'.concat(this.ruletype)));
                }
            }
            var modal_header_translated_title;
            if(this.is_scheduled_primary_condition){
                modal_header_translated_title = translate('scheduled_condition');
            } else {
                modal_header_translated_title = translate(this.ruletype);
            }
            $(this.modal_title).html('<span class="wf-icon ficon-wf-'+this.ruletype+'"></span>'+modal_header_translated_title);
            if((this.grid_id == 'C1R1' || this.is_scheduled_primary_condition) && this.editdata == null ){
                $(this.modal_title).prev().addClass('hide');
            }else{
                $(this.modal_title).prev().removeClass('hide');
            }

            if (window.isLoop && this.grid_id === window.LOOP.DO_UNTIL_GRID_ID) {
                jQuery(this.modal).attr('data-node', 'do-until');
                jQuery(this.modal_title).html(`<span class="wf-icon ficon-wf-${this.ruletype}"></span>${I18n.t('js_translations.workflows.loop.config.exit_condition')}`);
                jQuery('.workflow-form.condition').prepend(`<p>${I18n.t('js_translations.workflows.loop.config.exit_condition_desc')}</p>`)
            } else {
                $(this.modal).attr('data-node', this.ruletype);
            }

            // Fetch Readers for the particular stage
            contextNodeService.displayStageLevelReaders(stageID, _this.module, $node, currentNodeType);
            if (window.loopNodeEnabled) {
                contextNodeService.displayStageLevelSubflows(stageID, $node, currentNodeType);
            }
            
            if ((currentNode || {}).block_type != 'EVENT') {
                const stageTypes = [
                    { 
                        type: 'ORCHESTRATION', 
                        condition: () => workflowModal.orchestration_feature, 
                        handler: (currentNodeType) => this.fetchNodeItemsForEachStage('orchestration', stageID, _this, prevNode, $node, currentNodeType) 
                    },
                    { 
                        type: 'PARSER', 
                        handler: (currentNodeType) => {
                            contextNodeService.contextPlaceholders(stageID, _this.module, prevNode, 'parser', currentNodeType);
                            const parser_items = contextNodeService.dropdownItems.call(this, stageID, _this.module, $node, 'parser', currentNodeType);
                            this.store.multilevel_conditions = this.store.multilevel_conditions.concat(parser_items);
                            this.store.multilevel_conditions_date = this.store.multilevel_conditions_date.concat(parser_items);
                        }
                    },
                    { 
                        type: 'WEBREQUEST', 
                        handler: (currentNodeType) => {
                            contextNodeService.contextPlaceholders(stageID, _this.module, prevNode, 'webrequest', currentNodeType);
                            const webrequest_details = contextNodeService.dropdownItems.call(this, stageID, _this.module, $node, 'webrequest', currentNodeType);
                            this.store.multilevel_conditions = this.store.multilevel_conditions.concat(webrequest_details);
                            this.store.multilevel_conditions_date = this.store.multilevel_conditions_date.concat(webrequest_details);
                        }
                    },
                    { type: 'EXPRESSION', handler: (currentNodeType) => this.fetchNodeItemsForEachStage('expression', stageID, _this, prevNode, $node, currentNodeType) },
                    { type: window.SUBFLOW.NODES[0], handler: (currentNodeType) => this.fetchNodeItemsForEachStage('input', stageID, _this, prevNode, $node) },
                    { type: window.SUBFLOW.NODE_TYPE, handler: (currentNodeType) => this.fetchNodeItemsForEachStage('subflow', stageID, _this, prevNode, $node, currentNodeType) }
                ];

                if (window.isLoop) {
                    // Loop canvas: skip WF_UTILS check, except for SUBFLOW.NODES[0]
                    stageTypes.forEach(({ type, handler, condition }) => {
                        if ((condition ? condition() : true) && (type !== window.SUBFLOW.NODES[0])) {
                            handler(currentNodeType);
                        }
                    });
                    if (!isDoUntilCondition && workflowModal.wfLoopConfig.data.type === 'for-each') {
                        this.fetchNodeItemsForEachStage('loop_block', stageID, _this, prevNode, $node, 'for_loop');
                    }
                } else {
                    // Parent canvas: always require WF_UTILS check
                    stageTypes.forEach(({ type, handler, condition }) => {
                        if ((condition ? condition() : true) && WF_UTILS.findNode('block_type', type)) {
                            handler();
                        }
                    });
                }
            }

            this.store.multilevel_conditions = $.merge(FilterMethods.constructMultilevelConditions.call(this), this.store.multilevel_conditions);
            this.store.multilevel_conditions_date = $.merge(FilterMethods.constructMultilevelConditionsForDateFields.call(this), this.store.multilevel_conditions_date);
            
            if(this.editdata == null && !$node.hasClass('copy-target-node')){
                this.attachFilter();
            }
            // new node modal
            else if(is_new_node && $node.hasClass('copy-target-node') && workflowPristineData.cloned_node_data){
                if (this.ruletype === 'event') {
                    const editEvents = (this.editdata && this.editdata.data) || [];
                    if (WF_UTILS.hasNonRepeatingEvent(workflow_module, editEvents)) {
                        workflowPristineData.cloned_node_data = null;
                        this.attachFilter();
                    } else {
                        this.populateEditData($node, true);
                    }
                } else {
                    this.populateEditData($node, true);
                }
            }
            else if(!$node.hasClass('copy-source-node')){
                this.populateEditData($node);
            }

            // after getting data from source node (without modal open), open new node to copy rules
            if($node.hasClass('copy-source-node')){
                $node.removeClass('copy-source-node open');
                jQuery('.copy-target-node .node-text').click();
            }
            else{
                setTimeout(function(){
                    if(!window.isSideLoadStoreEnabled || (window.isStoreDataFetched && !jQuery('#workflow-modal').data().modal.isShown)) {
                        jQuery('#workflow-modal').modal('show');
                        window.WfValidatorUtils.handleSubmitButtonState($node);
                    }

                    _this.clone_modal_body = jQuery('#workflow-body').text();
                    _this.modal_input_text = '';
                    jQuery('#workflow-body input.required[type="text"]:visible').each(function(){
                        _this.modal_input_text = _this.modal_input_text + jQuery(this).val();
                    })

                    _this.custom_label_check = '';

                    jQuery('.rules:first .controls:first select:visible').last().trigger('change', true);

                    var label = _this.custom_label_check !='' ? _this.custom_label_check : _this.genLabel();
                    if(jQuery.trim(label) != jQuery.trim(jQuery('#workflow-label').val()))
                        jQuery('#workflow-modal').addClass('has-custom-label');
                    else
                        jQuery('#workflow-modal').removeClass('has-custom-label');
                }, 300);
            }
        },
        setFilters: function (ruletype, subtype) {
            if (_.include(WORKFLOW_CONSTANTS.CUSTOM_FILTER_MODAL, this.ruletype)) { return; }

            // Additional to module data, we also include reader data
            var _data = $.extend({}, this.store[ruletype], this.store.current_readers, this.store.current_orchs, this.store.current_parser, this.store.current_webrequest, this.store.current_expression, this.store.current_input, this.store.current_subflow, this.store.current_loop);
            if(ruletype != 'event' && ruletype != 'schedule'){

                if(subtype == undefined){
                    subtype = this.module;
                }
                this.filter_array = _data[subtype]['options'];
                this.filter_hash = _data[subtype]['hash'];    
            }else{
                this.filter_array = _data['options'];
                this.filter_hash = _data['hash'];
            }       
        },
        setState: function(target, prepopulate, data){
            var node = target.parents('.node'), curr_val = '', reader_cnt_id = '';
            if(target.hasClass('copy-target-node')){
                node = target;
            }
            this.ruletype = node.attr('block-type').toLowerCase();
            this.grid_id = node.attr('id');
            this.is_scheduled_primary_condition = !window.isLoop && ('C2R1' == this.grid_id && 'schedule' == workflow_type);
            this.wf_node_id = node.attr('data-wf_node');
            this.label_id = node.attr("data-label_id") || 1 ;
            this.hasEditAccessForUsedPrivatePlaceholderInNode = this.hasPrivateFieldEditAccess(data);
            if(this.ruletype === 'event'){
              const events = (data && data.item && data.item.data && data.item.data.events) || [];
              if (WF_UTILS.hasNonRepeatingEvent(workflow_module, events)) {
                  // Hide the clone button if we open event node which has create or delete event
                  jQuery('#workflow_modal_container .copy-node-from-modal-btn').addClass('disabled');
              }
            }
            if (this.ruletype === 'orchestration' || this.ruletype === 'reader'){
                this.node_label_id = WF_UTILS.getPrefixLabel(this.ruletype, this.label_id);
            }

            if(window.SubflowUtils.hasNode(node.attr('block-type'))) {
                this.wfSubflowConfig.renderModal((data || {}).item);
                return;
            } else if(window.LOOP.NODE_NAMES[node.attr('block-type')]) {
                this.wfLoopConfig.renderModal();
                return;
            }
            
            if(prepopulate === true && data != null){
                if(target.parent('.node').hasClass('copy-source-node')){
                    workflowPristineData.cloned_node_data = data; // this contains source node data for copy rules
                }
                this.editdata = this.parseEditData(data.item, this.ruletype);
            }
            // insert saved data for copy node
            else if(target.parent('.node').hasClass('copy-target-node') && workflowPristineData.cloned_node_data){
                this.editdata = this.parseEditData(workflowPristineData.cloned_node_data.item, this.ruletype);
            }
            this.setFilters(this.ruletype);

            if (this.ruletype === 'action' || this.ruletype === 'condition'){
                var sr_custom_fields = JST[this.templatepath['custom_fields']]({ context: this });
                $('.workflow-modal').find('#sr-custom-fields, #sr_fields').remove();
                $('.workflow-modal').prepend(sr_custom_fields);
            }
            this.renderModal(node);
        },
        setCustomFilterModalData: function(target, prepopulate, data){
            // used for nodes that doesn't use workflow filter modals - reader/parser edit modal.
            workflowPristineData.cloned_node_data = data;
            var node = target.parents('.node');
            this.ruletype = node.attr('block-type').toLowerCase();
            this.grid_id = node.attr('id');
            this.wf_node_id = node.attr('data-wf_node');
            this.hasEditAccessForUsedPrivatePlaceholderInNode = this.hasPrivateFieldEditAccess(data);
            if(node.hasClass('copy-target-node')){
                this.label_id = node.attr('data-label_id');
                if(data && data.item){
                    data.item.label = translate("copy_of") + data.item.label;
                }
            }
            else{
                this.label_id = data.item.data.label_id;
            }
            this.edit_data = JSON.stringify(data.item.data);
            this.meta_data = JSON.stringify(data.item.data.meta_data);
            this.sr_meta_data = JSON.stringify(data.item.data.sr_meta_data);
            if($('#'.concat(this.grid_id)).attr('data-new') == 'true' || node.hasClass('copy-source-node')){
                this.show_delete_node = false;
            }else{
                this.show_delete_node = true;
                window.workflowEditor.movingNodes = {};
            }

            var currentNode = workflowEditor.grid[this.grid_id],
                 prevNode = workflowEditor.grid[currentNode.prev_connected_id], 
                 stageID = (prevNode && prevNode.type == 'approval') ? Number(node.data('stage_id')) + 1 : node.data('stage_id');

            if (this.ruletype === 'reader'){
                var sr_custom_fields = JST[this.templatepath['custom_fields']]({ placeholders: this.placeholders[this.module], context: this });
                var obj = { context: this, page_type: "edit", edit_data: this.edit_data, data: data, meta_data: this.meta_data };
                var node_name = I18n.t("js_translations.workflow_lookup.reader");
                $('.workflow-modal').find('#sr-custom-fields, #sr_fields').remove();
                $('.workflow-modal').prepend(sr_custom_fields);
                contextNodeService.displayStageLevelReaders(stageID, this.module, node);
            }
            else if(this.ruletype === 'parser'){
                var obj = { context: this, page_type: "edit", data: data };
                var node_name = I18n.t("js_translations.workflow_parser.parser");
                contextNodeService.contextPlaceholders(stageID, this.module, prevNode, 'parser');
                if(this.orchestration_feature){
                    contextNodeService.contextPlaceholders(stageID, this.module, prevNode, 'orchestration');
                }

                contextNodeService.contextPlaceholders(stageID, this.module, prevNode, 'webrequest');
                contextNodeService.contextPlaceholders(stageID, this.module, prevNode, 'expression');
                if (window.subflowEnabled) {
                    contextNodeService.contextPlaceholders(stageID, this.module, prevNode, window.isSubflow ? 'input' : 'subflow');
                }
                if (window.isLoop && workflowModal.wfLoopConfig.data.type === 'for-each') {
                    contextNodeService.contextPlaceholders(stageID, this.module, prevNode, 'loop_block', 'for_loop');
                }
                contextNodeService.displayStageLevelReaders(stageID, this.module, node);
                WF_UTILS.refreshPlaceholders(this);
            }
            else if(this.ruletype === 'webrequest'){
                var obj = { context: this, page_type: "edit", data: data };
                var node_name = I18n.t("js_translations.wf_webrequest.webrequest");
                contextNodeService.contextPlaceholders(stageID, this.module, prevNode, 'webrequest');
                if(this.orchestration_feature){
                    contextNodeService.contextPlaceholders(stageID, this.module, prevNode, 'orchestration');
                }
       
                contextNodeService.contextPlaceholders(stageID, this.module, prevNode, 'parser');
                contextNodeService.contextPlaceholders(stageID, this.module, prevNode, 'expression');
                if (window.subflowEnabled) {
                    contextNodeService.contextPlaceholders(stageID, this.module, prevNode, window.isSubflow ? 'input' : 'subflow');
                }
                if (window.isLoop && workflowModal.wfLoopConfig.data.type === 'for-each') {
                    contextNodeService.contextPlaceholders(stageID, this.module, prevNode, 'loop_block', 'for_loop');
                }
                contextNodeService.displayStageLevelReaders(stageID, this.module, node);
                WF_UTILS.refreshPlaceholders(this);
            }
            else if(this.ruletype === 'expression'){
                var obj = { context: this, page_type: "edit", data: data };
                var node_name = I18n.t("js_translations.wf_expression.title");
                contextNodeService.contextPlaceholders(stageID, this.module, prevNode, 'expression');
                if(this.orchestration_feature){
                    contextNodeService.contextPlaceholders(stageID, this.module, prevNode, 'orchestration');
                }
                contextNodeService.contextPlaceholders(stageID, this.module, prevNode, 'parser');
                contextNodeService.contextPlaceholders(stageID, this.module, prevNode, 'webrequest');
                if (window.subflowEnabled) {
                    contextNodeService.contextPlaceholders(stageID, this.module, prevNode, window.isSubflow ? 'input' : 'subflow');
                }
                if (window.isLoop && workflowModal.wfLoopConfig.data.type === 'for-each') {
                    contextNodeService.contextPlaceholders(stageID, this.module, prevNode, 'loop_block', 'for_loop');
                }
                contextNodeService.displayStageLevelReaders(stageID, this.module, node);
                WF_UTILS.refreshPlaceholders(this);
            }
            else if(this.ruletype === 'timer'){
                var obj = { context: this, page_type: "edit", data: data };
                var node_name = I18n.t("js_translations.timer_node.timer");
            }
            $(this.modal_body).html(JST[this.templatepath[this.ruletype]](obj));
            $(this.modal_title).html('<span class="wf-icon ficon-wf-'+this.ruletype+'"></span>'+node_name);
            $(this.modal).attr('data-node', this.ruletype);

            if(node.hasClass('copy-source-node')){ // open new node to copy rules
                node.removeClass('copy-source-node open');
                jQuery('.copy-target-node .node-text').click();
            }
            else{
                if(!window.isSideLoadStoreEnabled || (window.isStoreDataFetched && !$(this.modal).data().modal.isShown)) {
                    $(this.modal).modal('show');
                    window.WfValidatorUtils.handleSubmitButtonState(node);
                }
            }

            if (this.ruletype === 'reader'){
                if(this.orchestration_feature){
                    contextNodeService.dropdownItems.call(this, stageID, this.module, node, 'orchestration');
                }
                contextNodeService.dropdownItems.call(this, stageID, this.module, node, 'parser');
                contextNodeService.dropdownItems.call(this, stageID, this.module, node, 'webrequest');

                contextNodeService.contextPlaceholders(stageID, this.module, prevNode, 'parser');
                contextNodeService.contextPlaceholders(stageID, this.module, prevNode, 'webrequest');
                contextNodeService.dropdownItems.call(this, stageID, this.module, node, 'expression');
                contextNodeService.contextPlaceholders(stageID, this.module, prevNode, 'expression');
                if(this.orchestration_feature){
                    contextNodeService.contextPlaceholders(stageID, this.module, prevNode, 'orchestration');
                }
                if (window.subflowEnabled) {
                    contextNodeService.contextPlaceholders(stageID, this.module, prevNode, window.isSubflow ? 'input' : 'subflow');
                    contextNodeService.dropdownItems.call(this, stageID, this.module, node, window.isSubflow ? 'input' : 'subflow');
                }
                if (window.isLoop && workflowModal.wfLoopConfig.data.type === 'for-each') {
                    contextNodeService.contextPlaceholders(stageID, this.module, prevNode, 'loop_block', 'for_loop');
                }
                WF_UTILS.refreshPlaceholders(this);
            }
            else if(this.ruletype === 'expression'){
                handleExpressionModal();                
            }
        },

        hasPrivateFieldEditAccess: function(nodeData) {
            var hasEditAccessProp = nodeData && nodeData.item && nodeData.item.data && (nodeData.item.data.has_edit_access !== undefined);
            return hasEditAccessProp ? nodeData.item.data.has_edit_access : true;
        },

        handleMultiSelectValidation: function(){
            if(this.dom.data.domtype == 'autocomplete_multiple_select' || this.dom.data.domtype == 'multiple_select' || this.dom.data.domtype == 'multiple_select_subconditions' || (this.dom.data.domtype == 'dependent_multiselect' || this.dom.data.domtype === 'autocomplete_multiple_select_subconditions')){
                if (
                    (
                        (
                            ['associated_journey'].includes(this.dom.data.name)
                            && this.getNestedArray(this.dom.data.choices).length == this.dom.filter.closest('.controls').find('.filter-selected[data-type="value"]').length
                        )
                        ||
                        this.dom.data.choices.length == this.dom.filter.closest('.controls').find('.filter-selected[data-type="value"]').length
                    )
                    && (this.autocompleteOptions.indexOf(this.dom.data.name) == -1)
                    && !['add_watcher', 'associated_journey'].includes(this.dom.data.name)
                ) {
                    this.dom.asi_parent.addClass('prevent');
                    this.dom.dropdown.find('li').addClass('hide');
                } else {
                    this.dom.asi_parent.removeClass('prevent');
                    this.postPopulate(this.dom.dropdown, 'value', this.dom.data);
                    this.dom.dropdown.find('li').removeClass('hide');
                }
            }else if(this.dom.data.domtype == 'business_hours_dropdown' && this.ruletype == 'condition' && this.dom.data.business_hours_choices.length > 0){
                if(this.dom.filter.find('.filter-selected').length == 4){
                    this.dom.asi_parent.addClass('prevent');
                }
            }else{
                this.dom.asi_parent.addClass('prevent');
                this.dom.dropdown.find('li').addClass('hide');
            }
        },
        handleAggregateConditions: function(e) {
            FilterMethods.setCurrentTargetElements.call(this, e);
            var opDom = this.dom.filter.find('.filter-selected[data-type="operator"][value="for"]');
            var domTail = this.dom.tail;
            if (this.dom.tail == 'operator' && opDom.length) domTail = 'value';  // reset the type with default value incase of 'for' operator

            var type = FilterMethods.handleNodeType.call(this, '', domTail);
            if (type == 'reset') return;
            var select2El = this.dom.filter.find('.filter-selected[data-type="value"]').find('.select2-container').find('.select2-choices .select2-search-choice');

            // condition for operator any_of, none_of
            var multipleSelectValueCheck = select2El.length;

            // condition for operator is_empty, is_not_empty
            var emptyConditionsValueCheck = ['is_empty', 'is_not_empty'].includes(this.dom.filter.find('.filter-selected[data-type="operator"]').attr('value'));

            // condition for all operators except any_of, none_of, is_empty, is_not_empty
            var domInputValueCheck = this.dom.target.is('.dom-value-input') && this.dom.target.val();

            if (this.dom.data.domtype === 'single_select_subconditions' && (multipleSelectValueCheck || emptyConditionsValueCheck || domInputValueCheck)) {
                this.dom.asi_parent.removeClass('prevent');
                this.postPopulate(this.dom.dropdown, type, this.dom.data);

                // By default 'for' operator dom is added to the filter with hidden class, it displays only incase of blur event
                opDom.css({'display': 'inline-block'});
                var valueDom = this.dom.filter.find('.filter-selected[data-type="value"]');
                // By default select the first option from the aggregator conditions dropdown
                if (valueDom.length) {
                    this.dom.dropdown_parent.find('li:first').click();
                }
            }
        },
        
        genLabel: function(text){
            var _text = '';
            var _rule = $('.rules .filter:first');
            var _parent = _rule.closest('.controls')
            var _dom_type = _parent.find('.dom_type').val() || '';
            var _rule_selected = _rule.find('.filter-selected');
            var _reader_selected = jQuery('.reader-source option:selected').text();
            var _timer_value = jQuery('#timer_pause_for').val();
            var _timer_format_selected = jQuery('.pause_for_class option:selected').text();
            for (var i = 0; i < _rule_selected.length; i++) {
                var _filter_selected = $(_rule_selected[i]).not('.filter-dom').text().trim() || $(_rule_selected[i]).find(':input').val().trim() || $(_rule_selected[i]).find(':input.dom-value-input').val();

                if(_dom_type == 'autocomplete_multiple_select' || _dom_type == 'multiple_select' || _dom_type == 'multiple_select_subconditions' || _dom_type === 'autocomplete_multiple_select_subconditions'){
                    if(i >= (this.ruletype == 'action' ? 1:2) && i != (this.ruletype == 'action' ? 2:3) && _rule_selected.length > (this.ruletype == 'action' ? 2:3)){
                        _text = _text + _filter_selected + ', ';
                    }else{
                        _text = _text + _filter_selected + ' ';
                    }

                    if(i >= (this.ruletype == 'action' ? 2:3)){
                        _text += '...'
                        break;
                    }
                }else if(_dom_type == 'autocomplete' && this.module == 'asset' && ((this.ruletype == 'condition' && i == 2) || (this.ruletype == 'action' && i == 1))){
                    _text = _text + _parent.find('.autocomplete').val() + ' ';
                }else if(window.isWaasBasedAssetWorkflow && (_dom_type == 'text' || _dom_type == 'number' || _dom_type == 'date')) {
                    _text = _text + _filter_selected + ' '
                } else {
                    if (!parseInt(_filter_selected)) {
                        _text = _text + _filter_selected + ' ';
                    }
                }
            }
            if(_dom_type == 'nested_field'){
                if(text){
                    _text += text.trim();
                }else{
                    var _selects = this.ruletype == 'event' ? _parent.find('.nested_field[data-type="value2"] .select2-container:visible') : _parent.find('.event_nested_field .select2-container:visible');
                    _text += this.genText(_selects, this.ruletype == 'event' ? 'to ' : '');
                }
            }

            if (this.ruletype === 'reader' && _reader_selected){
                _text = I18n.t("js_translations.workflow_lookup.read_from")+' '+ _reader_selected;
            }
            else if(this.ruletype == 'orchestration'){
                _text = jQuery.trim(_rule_selected.last().text());
            }
            else if(this.ruletype == 'expression' || (this.ruletype == 'condition' && jQuery('#exp_body').is(':visible'))){
                _text = jQuery.trim(jQuery('#exp_body').val()).replace( /(<([^>]+)>)/ig, '');
            }
            else if(this.ruletype == 'timer' && _timer_value && _timer_format_selected){
                _text = I18n.t("js_translations.timer_node.node_label", {unit: _timer_value, format: _timer_format_selected});
            }
            return _text.toLowerCase().fs_capitalize().substring(0,255);
        },
        toggleRuleNote: function(ruleName, pCont, display) {
            pCont = pCont || this.dom.parent;
            display = display === undefined ? true : display;
            if ( !pCont ) { return }
            if ( this.filterRuleNote[ruleName] && display ) {
                if ( !pCont.find(this.filterRuleNoteSelector).length ) {
                    var $ruleInfo = $('<div/>')
                        .addClass(this.filterRuleNoteSelector.slice(1))
                        .html(this.filterRuleNote[ruleName]);
                    pCont.append($ruleInfo);             
                }
            } else {
                pCont.find(this.filterRuleNoteSelector).remove();
            }
        },
        setLabel: function(text){
            if($('.workflow-modal').is(':visible')){
                var label = this.modal_label;
                if($('.workflow-modal').is(':visible') && !$(label).hasClass('touched')){
                    $(label).val(unescapeHtml(DOMPurify.sanitize(this.genLabel(text))).toString());
                }
            }
        },
        genText: function (selects, text){
            for(var i=0; i < selects.length; i++){
                if($(selects[i]).prev().is('select') || $(selects[i]).prev().is('input')){
                    text += ' -> ';
                }

                if($(selects[i]).select2('val') == ''){
                    text += 'none ';
                }else if($(selects[i]).select2('val') == '--'){
                    text += 'any value ';
                }else{
                    var multilevel_key = $(selects[i]).siblings('[name="multilevel_key"]');

                    if(workflowPristineData.lookup_feature && multilevel_key.length && multilevel_key.val())
                        text += multilevel_key.val() + '.' + $(selects[i]).select2('val') + ' ';
                    else {
                        var effectiveValue = $(selects[i]).select2('val');
                        if (
                            this.ruletype == 'condition' &&
                            this.dom && this.dom.data &&
                            this.dom.data.is_enhanced_reader_field
                        ) {
                            var select2Data = $(selects[i]).select2('data');
                            effectiveValue = select2Data.text;
                        }
                        text += effectiveValue + ' ';
                    }
                }
            }

            return text;
        },
        processSubConditionPostData: function(obj){
            var sub_obj;
            var msTypes = ["custom_multi_select_dropdown", "custom_lookup_bigint", "custom_multi_lookup"];
            for(var key in obj.subconditions){
                for(var i = 0; i < obj.subconditions[key].length; i++){
                    sub_obj = obj.subconditions[key][i];
                    // This field type will be extended further for multiselect as well.
                    if(msTypes.include(sub_obj.field_type)) {
                        sub_obj.getter = sub_obj.getter || this.filter_hash.get(sub_obj.name).getter;
                        sub_obj.data_source = sub_obj.data_source || this.filter_hash.get(sub_obj.name).data_source;
                    } else {
                        delete sub_obj.getter;
                        delete sub_obj.data_source;
                    }
                    if(typeof sub_obj.value === "string" && _.include(this.include_condition_options, sub_obj.operator)){
                        sub_obj.value = [sub_obj.value];
                    }
                    // BE needs these extra keys for the Audit logs purpose
                    if (this.isAggregateCondnModule(obj.evaluate_on)) {
                        sub_obj.evaluate_on = obj.evaluate_on;
                        sub_obj.multilevel_key = obj.multilevel_key;
                        sub_obj.multilevel_label = obj.multilevel_key + '.' + sub_obj.name;
                    }
                }
            }
        },
        getApplicationUserGetter: function(data){
            return workflowPristineData.conditions[data.evaluate_on].find(function(ele){
                return ele.name===data.name
            }).getter
        },
        processSendApprovalMailGroup: function(data, domIndex) {
            var value = [];
            var meta = {
                readers: {},
                lookup_data: {},
                sr_lookup_fields: {},
                cab_data: []
            };
            var uniqueCheckMap = {}; // key: type|value

            var inputEl = jQuery('[data-id^="send_approval_mail_to_filter_"]').eq(domIndex);
            var readerIdRegex = /R\d+/;
            var subflowIdRegex = /S\d+/;
            var loopDataPrefix = window.isLoop && `${WORKFLOW_CONSTANTS.PREFIX_ID_NODE_MAP.LOOP_BLOCK}${workflowModal.wfLoopConfig.data.prefix}`;
            
            // Initialize readerNodeIdMap if required
            if (readerIdRegex.test(data.value) && workflowEditor.readerNodes && !this.readerNodeIdMap) {
                this.readerNodeIdMap = {};
                jQuery.each(workflowEditor.readerNodes, function(index, current) {
                    this.readerNodeIdMap[current.id] = { id: current.id, node_id: current.node_id };
                }.bind(this));
            }

            // Iterate over each selected data item
            jQuery.each(inputEl.select2('data'), function(index, _data) {
                var _value, _type;

                switch(true) {
                    case (_data.parentID === 'lookup_data'):
                        _value = _data.value;
                        _type = 'lookup_data';
                        meta.lookup_data[_data.value] = {
                            name: _data.name,
                            value: _data.value
                        };
                        break;

                    case (_data.type === 'sr_lookup_fields'):
                        _value = _data.itemId + '.' + _data.value;
                        _type = 'sr_lookup_fields';
                        if (!meta.sr_lookup_fields[_data.itemId]) {
                            meta.sr_lookup_fields[_data.itemId] = {};
                        }
                        meta.sr_lookup_fields[_data.itemId][_data.value] = {
                            name: _data.name,
                            value: _data.value
                        };
                        break;

                    case (_data.parent === 'reader'):
                    case (typeof _data.parentID === 'string' && readerIdRegex.test(_data.parentID)):
                        var reader = this.readerNodeIdMap[_data.id.split('.')[0]];
                        if (reader) {
                            _value = reader.id + '.' + _data.value;
                            _type = 'readers';
                            if (!meta.readers[reader.id]) {
                                meta.readers[reader.id] = {};
                            }
                            meta.readers[reader.id][_data.value] = {
                                id: reader.id,
                                node_id: reader.node_id,
                                name: _data.name,
                                value: _data.value,
                                parent: 'reader'
                            };
                        }
                        break;

                    case (_data.parent === 'subflow'):
                    case (typeof _data.parentID === 'string' && subflowIdRegex.test(_data.parentID)):
                        var subflow = workflowModal.store.multilevel_conditions.find(function(item) {
                            return (item.id == _data.id || item.id == _data.id.split('.')[0]);
                        });
                        if (subflow) {
                            _value = subflow.id + '.' + _data.value;
                            _type = 'readers';
                            if (!meta.readers[subflow.id]) {
                                meta.readers[subflow.id] = {};
                            }
                            meta.readers[subflow.id][_data.value] = {
                                id: subflow.id,
                                node_id: subflow.node_id,
                                name: _data.name,
                                value: _data.value,
                                parent: 'subflow'
                            };
                        }
                        break;

                    case (_data.parent === 'input'):
                    case (window.isSubflow && _data.parentID === workflowModal.wfSubflowConfig.SUBFLOW_INPUT_PLACEHOLDER):
                        var inputData = workflowModal.store.multilevel_conditions.find(function(item) {
                            return (item.type == 'input');
                        });
                        if (inputData) {
                            _value = inputData.id + '.' + _data.value;
                            _type = 'readers';
                            if (!meta.readers[inputData.id]) {
                                meta.readers[inputData.id] = {};
                            }
                            meta.readers[inputData.id][_data.value] = {
                                id: inputData.id,
                                node_id: inputData.node_id,
                                name: _data.name,
                                value: _data.value,
                                parent: 'input'
                            };
                        }
                        break;

                    case (_data.parent === 'loop_data'):
                    case (loopDataPrefix && _data.parentID === loopDataPrefix):
                        _value = loopDataPrefix + '.' + _data.value;
                        _type = 'loop_data';

                        if (!meta.loop_data) {
                            meta.loop_data = {};
                            meta.loop_data[loopDataPrefix] = {};
                        }

                        if (!meta.loop_data[loopDataPrefix]) {
                            meta.loop_data[loopDataPrefix] = {};
                        }
                        meta.loop_data[loopDataPrefix][_data.value] = {
                            id: loopDataPrefix,
                            node_id: workflowModal.wfLoopConfig.nodeMeta.wfNode,
                            name: _data.name,
                            value: _data.value,
                            parent: 'loop_data'
                        };
                        break;

                    case (_data.type === 'cab_data'):
                        meta.cab_data.push(+_data.id.split('.')[1]);
                        break;

                    case !isNaN(_data.id):
                        _value = +_data.id;
                        _type = (this.sendApprovalMailDefaultChoices[_data.id] || { type: 'user_data' }).type;
                        break;

                    default:
                        console.log('sendApprovalMailData other types', _data);
                }

                if (typeof _value !== 'undefined') {
                    var uniqueKey = _type + '|' + _value;
                    if (!uniqueCheckMap[uniqueKey]) {
                        uniqueCheckMap[uniqueKey] = true;
                        value.push({
                            type: _type,
                            value: _value
                        });
                    }
                }
            }.bind(this));

            if (meta.cab_data.length) {
                var cabAgents = inputEl.closest('.email-config').find('[name="cab_users"]').select2('val');
                if (cabAgents.length) {
                    jQuery.each(cabAgents, function(index, _data) {
                        value.push({
                            type: 'cab_agents',
                            value: +_data
                        });
                    });
                    delete data.cab_users;
                }
            } else {
                delete meta.cab_data;
            }

            // Remove empty meta values
            for (var key in meta) {
                if (JSON.stringify(meta[key]) === '{}') {
                    delete meta[key];
                }
            }

            if (data.default_template == '0') {
                data.default_template = 0;
                delete data.email_subject;
                delete data.email_body;
            } else {
                data.default_template = 1;
            }

            if (typeof data.approval_type !== 'undefined') {
                data.approval_type = +data.approval_type;
            }

            if (typeof data.email_from !== 'undefined') {
                data.email_from = +data.email_from;
            }

            data.value = value;
            data['meta'] = meta;
        },
        getAssetWaasDateFields: function() {
            var dateFields = [];
            var assetType = window.workflowAssetType;
            
            if (!assetType || !ASSET_CONDITIONS_MAPPING || !ASSET_CONDITIONS_MAPPING[assetType]) {
                return dateFields;
            }
            
            var mapping = ASSET_CONDITIONS_MAPPING[assetType];
            for (var field in mapping) {
                if (mapping.hasOwnProperty(field) && mapping[field].domtype === 'date') {
                    dateFields.push(field);
                }
            }
            
            return dateFields;
        },
        processPostdata: function(block_data){
            var s =0;
            var sendApprovalMailDomIndex =0;
            var migrateApprovalMailGroup = false;
            var assetDateFields = window.isD42Enabled && this.module === 'asset' ? this.getAssetWaasDateFields() : [];
            
            for(var i=0; i < block_data.length; i++){
                var obj = block_data[i];
                
                if (window.isD42Enabled && this.ruletype === 'condition' && obj.evaluate_on === 'asset' && assetDateFields.length > 0 && _.include(assetDateFields, obj.name) && obj.value) {
                    obj.value = FilterMethods.padDateValueForD42(obj.value);
                }

                if (obj.name == 'request_for_approval') {
                    for(var j = 0; j < obj.group.length; j++){
                        this.processSendApprovalMailGroup(obj.group[j], j);
                    }
                    var chainRule = +jQuery('[name="approval_chain_rule"]').val();
                    if (chainRule) {
                        obj['approval_chain_rule'] = chainRule;
                    }
                    obj['proceed_when'] = +jQuery('[name="proceed_when"]').val();
                    continue;
                }

                if (window.approvalGroupMigrationEnabled && obj.name == 'send_approval_mail') {
                    migrateApprovalMailGroup = true;
                    block_data[i] = this.transformApprovalGroupDataOld2NewFormat(obj, sendApprovalMailDomIndex);
                    sendApprovalMailDomIndex++;
                    continue;
                }

                if(_.include(['asset', 'ticket', 'task', 'change'], this.module)){
                  var asset_type_add_props = this.filter_hash.get(block_data[i].name);
                  if(this.ruletype === 'condition' && asset_type_add_props.getter){
                    block_data[i].getter =  asset_type_add_props.getter;
                  }
                  if(this.ruletype === 'action' && asset_type_add_props.setter){
                    block_data[i].setter = asset_type_add_props.setter;
                  }
                }

                if(this.module === 'application_user' && this.ruletype === 'condition'){
                    block_data[i].getter = this.getApplicationUserGetter(block_data[i])
                }

                if(obj.name == 'workspace_id' && workflowModal.workspace_data && workflowModal.workspace_data.current != WORKFLOW_CONSTANTS.GLOBAL_WORKSPACE_ID){
                    obj.from = '--';
                    obj.to = workflowModal.workspace_data.current.toString();
                }

                if(obj.hasOwnProperty('to_nested_rules') || obj.hasOwnProperty('from_nested_rules') || obj.hasOwnProperty('nested_rules')) {
                    obj['field_type'] = (!_.include(['reader', 'loop_block'], obj.parent_type) && obj.name == 'category') ? 'default_category' : 'nested_field';

                    if(this.ruletype == 'action'){
                        obj['category_name'] = obj.name;
                        obj['name'] = window.IS_WORKFLOW_CLIENT_RENDER ? obj.name : 'set_nested_fields';

                        // send reader params for nested rules
                        if(workflowPristineData.lookup_feature && obj.hasOwnProperty('nested_rules')){
                            var selectedNode = obj.multilevel_key && _.find(workflowModal.store.multilevel_conditions, function(data) {
                                return (data.name == obj.multilevel_key);
                            });
                            if(selectedNode){
                                obj.parent_value = selectedNode.node_id;
                                obj.parent_type = selectedNode.type;
                            }
                        }
                    }
                }

                if(obj.name == 'add_task'){
                    obj['add_task'+i] = obj.title;
                    obj['identity'] = 'add_task'+i;
                }

                else if(obj.name == 'add_note'){
                    obj['value_add_note'+i] = obj.value_add_note;
                    obj['body_html_add_note'+i]= obj.body_html_add_note;
                    if(workflow_module === 'change' && this.is_rfc_enabled) {
                        if(obj.private_add_note) {
                            obj['private_add_note'+i] = obj.private_add_note;
                        }else {
                            obj['public_add_note'+i] = 'true';
                            obj['public_add_note'] = 'true';
                        }
                    }else {
                        obj['private_add_note'+i]= obj.private_add_note;
                    }
                    obj['identity'] = 'add_note'+i;
                    delete obj['value_add_note'];
                    delete obj['body_html_add_note'];
                    delete obj['title'];
                }

                else if (obj.name === 'add_fr_project') {
                    var user_uuids = [];

                    if (obj.user_uuids.indexOf(',') !== -1) {
                        jQuery.each(obj.user_uuids.split(','), function (index, uuid) {
                            if (uuid !== '') {
                                user_uuids.push(uuid);
                            }
                        });
                    }
                    obj.user_uuids = user_uuids;
                }

                else if(obj.name == 'Integrations::RuleActionHandler'){
                    obj.value = 'slack_trigger';
                }
                if(obj.name == 'send_approval_mail' &&  this.associated_module == 'parent_change' && obj.cab_agents){
                    var _temp = obj.value;
                    obj.value = {}    
                    obj.value[_temp] = {};
                    obj.value[_temp] = obj.cab_agents;                    
                    
                    delete obj.cab_agents;
                }

                if (obj.name == 'send_approval_mail' && this.module == 'change' && (_.intersection(Object.keys(obj),this.changeApprovalKeys).length !== 0)) {
                    obj.value = {};
                    this.changeApprovalKeys.forEach(function (key) { 
                        if (obj[key] != undefined) { 
                            obj.value[key] = obj[key];
                            delete obj[key];
                        } 
                    });
                }

                if(obj.name == 'send_email_to' && (this.module == 'change' || this.module == 'ticket' || this.module == "task" || this.module == 'asset' || this.module == 'alert' || this.module === 'application_user')){
                    var email_fields = ['email_to', 'email_cc', 'email_bcc'];
                    for (var m = 0; m < email_fields.length; m++) {
                        var email_field = email_fields[m];
                        var attendees = $(`input[name="${email_field}"]`).eq(s).siblings('.attendees-email').select2('data');
                        var lookup_data = {},
                            tkt_lookup_data = [];
                        var list = {'user':[], 'rg_list':[], 'sr_lookup_fields':[], 'external_emails': [], 'ag_list':[] };

                        if(this.module=='change' || this.associated_module == 'parent_change') {
                            list['cab']  = [];
                        }
                        for(var k = 0; k < attendees.length; k++){
                            var key = attendees[k].type ? attendees[k].type : "user"
                            if (key === 'sr_lookup_fields'){
                                lookup_data[attendees[k].itemId] = (lookup_data[attendees[k].itemId] === undefined) ? [] : lookup_data[attendees[k].itemId];
                                lookup_data[attendees[k].itemId].push({
                                    'name': attendees[k].name,
                                    'value': attendees[k].value
                                });
                            }else if (attendees[k].parentID && attendees[k].parentID == 'lookup_data'){
                            tkt_lookup_data.push(attendees[k].value);
                            } else if(attendees[k].id === 'external_emails') {
                                list[key] = attendees[k].name;
                            } else{
                                list[key].push(attendees[k].id);
                            }
                        }
                        obj[email_field] = list;
                        obj[email_field]["sr_lookup_fields"] = lookup_data;
                        obj[email_field]['lookup_data'] = tkt_lookup_data;
                    }
                    delete obj['lookup_data'];
                    s++;
                }

                if (this.ruletype === 'orchestration'){
                    var app = _.find(this.store.orch_apps, function(app){ return app.name === obj.name; }) || {};
                    obj["app_name"] = obj.name;
                    obj["name"] = "trigger_app";
                    obj['label_id'] = this.label_id;
                }

                // handle data when operator is includes or does not includes
                else if(this.ruletype === 'condition'){
                    if (_.include(this.include_condition_options, obj.operator)) {
                        var field_type = WF_UTILS.getFieldType(obj.evaluate_on);
                        var store_type = WORKFLOW_CONSTANTS.STORE_TYPES[field_type];
                        var actual_obj_data;
                        if ( WF_UTILS.isPrefixedNode(field_type) ) {
                            actual_obj_data = this.addToHash(
                                workflowModal['store'][store_type][obj.evaluate_on]['options']
                            );
                        } else {
                            var conditionData = this.store.condition[obj.evaluate_on];
                            actual_obj_data = conditionData && conditionData.hash.get(obj.name);
                        }

                        if(typeof obj.value === "string"){
                            obj.value = [obj.value];
                        }

                        // handle department data in ticket module
                        if((obj.name == 'department_name' || obj.name == 'department_names') && (this.module == 'ticket' || obj.evaluate_on == 'ticket') && !department_search_enabled && actual_obj_data){                        
                            obj.value = _.filter(actual_obj_data.choices, function(dep){
                                return _.include(obj.value, dep[0].toString()); 
                            }).map(function(dep){
                                return dep[1];
                            });
                        }
                        if (window.isLoop) {
                            if (obj.parent_type === window.LOOP.NODE_NAMES.LOOP_BLOCK) {
                                const loopFieldConfig = workflowModal.wfLoopConfig.data.config;
                                if (loopFieldConfig) {
                                    if (loopFieldConfig.parent_type === 'sr_lookup_fields') {
                                        obj['item_id'] = loopFieldConfig.item_id;
                                        obj['module'] = 'service_catalog';
                                    } else {
                                        obj['module'] = window.LOOP.ASSOCIATED_MODULE_MAP[loopFieldConfig.name];
                                    }
                                }
                            }
                        }
                    }

                    // handle single value as an array if operator is multi select in subconditions
                    if("subconditions" in obj){
                        this.processSubConditionPostData(obj);
                    }
                    if (window.isLoop) {
                        // handle associated_asset_ids inside loop blocks
                        // rename 'associated_asset_ids' → 'id' before saving. the asset field is internally represented as 'id' for evaluation
                       if (obj.parent_type === window.LOOP.NODE_NAMES.LOOP_BLOCK &&
                           (obj.field_type === 'associated_asset_ids' || D42WorkflowUtils.isAssociatedAssetAutocompleteField(obj.field_type))) {
                           obj['name'] = 'id';
                       }
                    }
                } else if(window.IS_WORKFLOW_CLIENT_RENDER && this.ruletype === 'action' && obj.field_type == 'default_category' && !obj.multilevel_label) {
                    //For category type custom field, since it loads as a simple dropdown, rule-dropdown-option.jst does not get executed, thus 
                    //multilevel_label by default is not added when we select the value from category dropdown. Hence, added extra param for BE to consume
                    obj.multilevel_label = obj.multilevel_key.split('-')[0].trim() + '.' + obj.value;
                }
            }
            if (this.readerNodeIdMap) {
                delete this.readerNodeIdMap;
            }

            if (migrateApprovalMailGroup) {
                var migratedData = [];
                var groupData = null;

                function isLastApprovalMail(index) {
                    for (var j = index + 1; j < block_data.length; j++) {
                        if (block_data[j].name === 'send_approval_mail') {
                            return false;
                        }
                    }
                    return true;
                }

                for (var i = 0; i < block_data.length; i++) {
                    var item = block_data[i];

                    if (item.name === 'send_approval_mail') {
                        if (!groupData) {
                            groupData = {
                                name: 'request_for_approval',
                                group: [item]
                            };
                        } else {
                            groupData.group.push(item);
                            groupData['proceed_when'] = 1;
                        }

                        if (isLastApprovalMail(i)) {
                            migratedData.push(groupData);
                            groupData = null;
                        }
                    } else {
                        migratedData.push(item);
                    }
                }
                return migratedData;
            }
            return block_data;
        },
        postData: function(block_data){
            if (this.ruletype === 'output') {
                this.grid_id = 'C1R1';
            }

            var self = this;
            var label = $(this.modal_label).val();
            var _NODE = WF_UTILS.getNodeAttrs($('#'.concat(this.grid_id)));
            var formData = {};
            var data = {};
            var prev_node_type, prev_connected_id = (window.workflowEditor.grid[this.grid_id] || {}).prev_connected_id,
            prev_connected_node = window.workflowEditor.grid[prev_connected_id];
            if(prev_connected_id){
                prev_node_type = prev_connected_node.type;
            }
            if(window.Prototype) {
                delete Array.prototype.toJSON;
            }
            var cr_obj = window.workflowEditor.getCandR(parseInt(_NODE.left), parseInt(_NODE.top));
            data = {
                label: label,
                wf_node: parseInt(_NODE.wf_node),
                c: cr_obj.c,
                r: cr_obj.r,
                token: workflow_token
            };
            // process data as per backend requirement before sending
            if (this.ruletype != 'schedule') {
                block_data = this.processPostdata(block_data);
            }
            
            function handleFormPerformer(formData) {
              var eventPerformed = $('#event_performed_on').val();
              formData['performer'] = {
                type: eventPerformed
              };

              if (eventPerformed == '1' && $.inArray('--', $('#performing_agents').select2('val')) == -1) {
                formData['performer']['members'] = $('#performing_agents').select2('val');
              } else if (eventPerformed == '0') {
                formData['performer']['members'] = $('#exclude-performing_agents').select2('val');
              }
            }

            if(this.ruletype == 'event'){
                formData = {}
                if(!this.system_trigger && this.module === 'ticket'){
                    handleFormPerformer(formData);
                }

                if(this.system_trigger){
                    if ($('#userCheckbox').is(':checked')) {
                        if (_.include(['ticket', 'change'], this.module)) {
                            handleFormPerformer(formData);
                        } else {
                            formData['performer'] = { type: 3 };
                        }
                    }
                    if ($('#systemCheckbox').is(':checked')) {
                           if (!formData['performer']) formData['performer'] = {};
                           formData.performer['system_type'] = [ this.system_trigger_constant ];
                        }
                }
                formData['events'] = (block_data == false || block_data.length == 0) ? [] : block_data;
                data['data'] = JSON.stringify(formData);

                if(_NODE.wf_node == '1'){
                    this.service.createEvent(data, this.grid_id);    
                }else{
                    data['prev_stage_id'] = parseInt(_NODE.prev_stage_id);
                    data['prev_node'] = { id: parseInt(_NODE.prev_node_id) };

                    if(_NODE.next_node_id != undefined){
                        data['next_node'] = { id: parseInt(_NODE.next_node_id) };
                    }

                    if(!$.isEmptyObject(window.workflowEditor.movingNodes)){
                        data['m_nodes'] = window.workflowEditor.movingNodes;
                        if(Object.keys(data['m_nodes']).include(data['wf_node'])){
                            this.service.outOfSync(translate('out_of_sync'));
                            return;
                        }
                    }

                    this.service.createEvent(data, this.grid_id);
                }
                
            }else if(this.ruletype == 'schedule'){
                formData['schedule_data'] = (block_data == false || block_data.length == 0) ? [] : block_data;
                data['data'] = JSON.stringify(formData);
                this.service.createEvent(data, this.grid_id);
            }else if(_.include(WORKFLOW_CONSTANTS.CREATE_NODE_DATA, this.ruletype) || _.include(['subflow', 'loop_block'], this.ruletype)){
                var is_insertion_node = false;

                if (this.ruletype === 'condition'){
                    var match_key;
                    if($("#choose_condition_expr input[type='radio']:checked").val() === "exp"){
                            match_key = "exp";                            
                    }
                    else if (this.is_scheduled_primary_condition){
                      match_key = 'all';
                    }
                    else
                        match_key = $('.match-group select').val();

                    formData[match_key] = (block_data == false || block_data.length == 0) ? [] : block_data;

                    $.extend(data, {
                        data: JSON.stringify(formData),
                        stage_id: parseInt(_NODE.stage_id),
                        prev_node: { id: parseInt(_NODE.prev_node_id) }
                    });
                }
                else if (_.include(WORKFLOW_CONSTANTS.CUSTOM_FILTER_MODAL, this.ruletype) || _.include(['subflow', 'loop_block'], this.ruletype)){
                    if (!block_data) {
                        block_data = {};
                    }
                    formData = block_data;
                    formData['label_id'] = this.label_id;

                    if (this.ruletype === 'subflow') {
                        const mappings = this.wfSubflowNode.getFormData();

                        if (!mappings) {
                            jQuery('.subflow-preview-tab [href="#input-tab"]').trigger('click');
                            return false;
                        }

                        formData['mappings'] = mappings;
                    }

                    $.extend(data, {
                        data: JSON.stringify(formData),
                        stage_id: parseInt(_NODE.stage_id),
                        prev_node: { id: parseInt(_NODE.prev_node_id) }
                    });
                    data['prev_stage_id'] = parseInt(_NODE.prev_stage_id);
                    if(this.ruletype == 'parser'){
                        data['is_output_updated'] = window.output_updated === true;
                    }
                }
                if(_NODE.prev_node_condition != undefined){
                    data['prev_node']['condition'] = parseInt(_NODE.prev_node_condition);
                }

                if(_NODE.next_node_id != undefined){
                    is_insertion_node = true;
                    data['next_node'] = {
                        id: parseInt(_NODE.next_node_id)
                    };
                }
                if (_NODE.next_node_condition !== undefined && this.ruletype === 'condition'){
                    data['next_node']['condition'] = parseInt(_NODE.next_node_condition);
                }
                if(!$.isEmptyObject(window.workflowEditor.movingNodes)){
                    data['m_nodes'] = window.workflowEditor.movingNodes;
                    if(Object.keys(data['m_nodes']).include(data['wf_node'])){
                        this.service.outOfSync(translate('out_of_sync'));
                        return;
                    }
                }
                if (this.ruletype === 'subflow') {
                    data['subflow_id'] = this.wfSubflowNode.getSubflowId();
                } else if (this.ruletype === window.LOOP.NODE_NAMES.LOOP_BLOCK) {
                    data['subflow_id'] = this.wfLoopConfig.getSubflowId();
                }
                if(prev_node_type != undefined){
                    if(prev_connected_node.hidden_stage_id){
                        //Either approve/reject node
                        data.prev_node.id = data.stage_id;
                        this.service.createNode(data, this.grid_id, prev_connected_node.wf_node);
                    }
                    else{
                        if(is_insertion_node || !this.is_new_node){
                            this.service.createNode(data, this.grid_id);
                        }
                        else{
                            this.service.createSpecialNode(data, this.grid_id, is_insertion_node, prev_node_type);
                        }
                    }
                }
                else{
                    if (window.isLoop && this.grid_id === window.LOOP.DO_UNTIL_GRID_ID && this.ruletype === 'condition') {
                        workflowModal.wfLoopConfig.saveUntilCondition(data);
                    } else {
                        this.service.createNode(data, this.grid_id);
                    }
                }
            }else if(this.ruletype == 'action'){         
                var  is_insertion_node = false, current_node, current_node_type;
                formData['target'] = window.isWaasBasedAssetWorkflow ? window.workflowAssetType :  $('#action_performed_on').val();
                formData['actions'] = (block_data == false || block_data.length == 0) ? [] : block_data;

                $.extend(data, {
                    data: JSON.stringify(formData),
                    stage_id: parseInt(_NODE.stage_id),
                    prev_node: { id: parseInt(_NODE.prev_node_id) }
                });

                this.service.updateNodeType(data, this.grid_id);
                current_node = window.workflowEditor.grid[this.grid_id];
                current_node_type = current_node.type;

                if(_NODE.prev_node_condition != undefined){
                    data['prev_node']['condition'] = parseInt(_NODE.prev_node_condition);
                }

                if(_NODE.next_node_id != undefined){
                    data['next_node'] = { id: parseInt(_NODE.next_node_id) };
                    //Insertion case                    
                    var next_node = WF_UTILS.findNode("wf_node", _NODE.next_node_id);
                    is_insertion_node = true;    
                    if(next_node.block_type !== "EVENT"){
                        var isApproval = (current_node_type === "approval");
                        if(current_node_type && isApproval){
                            var node = WF_UTILS.findNode("id", self.grid_id);
                            data.next_node.condition = 1;                        
                            if(node.is_vertical) {
                                data.next_node.condition = (isApproval ? 2 : '');
                            }
                        }                                                   
                    }                                                            
                }

                if(!$.isEmptyObject(window.workflowEditor.movingNodes)){
                    data['m_nodes'] = window.workflowEditor.movingNodes;
                    if(Object.keys(data['m_nodes']).include(data['wf_node'])){
                        this.service.outOfSync(translate('out_of_sync'));
                        return;
                    }
                }
                if(current_node_type == "approval"){
                    data.type = "approval";         
                }
                if(prev_connected_node.hidden_stage_id)
                    data.prev_node.id = data.stage_id; 
                if(next_node && next_node.block_type == "EVENT" || !this.is_new_node) {
                    this.service.createNode(data, this.grid_id);
                }
                else if(_.include(WORKFLOW_CONSTANTS.HIDDEN_NODES, prev_node_type)) {
                    if(prev_connected_node.hidden_stage_id && !is_insertion_node ) {         // second branch creation case (one branch already present)
                        this.service.createNode(data, this.grid_id, prev_connected_node.wf_node);
                    }
                    else if((current_node_type == "approval") && is_insertion_node) {
                         this.service.createSpecialNode(data, this.grid_id, is_insertion_node, 'approval');
                    }                                                     
                    else if(!is_insertion_node || data.type == "approval" || data.type == "timer") {                 // first branch creation case
                        //TODO: This case has to be checked
                        this.service.createSpecialNode(data, this.grid_id, is_insertion_node, prev_node_type);
                    }
                    else {
                        this.service.createNode(data, this.grid_id);
                    }
                }
                else if((current_node_type == "approval") && is_insertion_node) {  // inserting approval node into existing tree - always create_spl_node
                    this.service.createSpecialNode(data, this.grid_id, is_insertion_node, current_node_type);
                }
                else {
                    this.service.createNode(data, this.grid_id);
                }
            } else if(_.include(WORKFLOW_CONSTANTS.ORCH_WEB_NODES, this.ruletype)) {
                var formData = block_data[0] || block_data, 
                    is_insertion_node = false, osr_config = '';
                if(this.ruletype !== 'timer'){
                    osr_config = $('.osr_config').select2('data');
                    if ((osr_config !== undefined || osr_config !== '') && osr_config !== null){
                        if (osr_config && osr_config['parentID'] !== undefined){
                            var reader = _.find(workflowEditor.readerNodes, function(field) {
                                return (field.id == osr_config.id || field.id == osr_config.parentID);
                            });
                            osr_config['node_id'] = reader.node_id;
                            formData['osr_config'] = osr_config;
                        }else{
                            formData['osr_config'] = {'name': osr_config['name']};
                        }
                    }
                }
                if(this.ruletype === 'orchestration'){
                  // deleting keys in payload if it doesn't have value for orch node.
                  delete formData['test_value'];
                  Object.keys(formData.params).forEach(function(key){ (!formData.params[key] && formData.params[key] !== undefined) && delete formData.params[key] })

                }
                // deleting keys in payload if it doesn't have value for webrequest node.
                if(this.ruletype === 'webrequest' || (this.ruletype === 'timer')){
                     formData['label_id'] = this.label_id;
                     Object.keys(formData).forEach(function(key){ (!formData[key] && formData[key] !== undefined) && delete formData[key] })
                }
               
                $.extend(data, {
                    data: JSON.stringify(formData),
                    stage_id: parseInt(_NODE.stage_id),
                    prev_node: { id: parseInt(_NODE.prev_node_id) }
                });

                this.service.updateNodeType(data, this.grid_id);
                current_node = window.workflowEditor.grid[this.grid_id];
                current_node_type = current_node.type;

                if(_.include(WORKFLOW_CONSTANTS.ORCH_WEB_NODES, current_node_type)){
                    data.type = current_node_type;
                }

                data['prev_stage_id'] = parseInt(_NODE.prev_stage_id);

                if(_NODE.prev_node_condition !== undefined){
                    data['prev_node']['condition'] = parseInt(_NODE.prev_node_condition);
                }

                if(_NODE.next_node_id != undefined){
                    data['next_node'] = { id: parseInt(_NODE.next_node_id) };
                    is_insertion_node = true;
                    //Insertion case  
                    var next_node = WF_UTILS.findNode("wf_node", _NODE.next_node_id);
                }

                if(!$.isEmptyObject(window.workflowEditor.movingNodes)){
                    data['m_nodes'] = window.workflowEditor.movingNodes;
                    if(Object.keys(data['m_nodes']).include(data['wf_node'])){
                        this.service.outOfSync(translate('out_of_sync'));
                        return;
                    }
                }
                if(next_node && next_node.block_type == "EVENT" || !this.is_new_node) {
                   this.service.createNode(data, this.grid_id);
                }
                else if (prev_node_type !== undefined){
                    if (prev_connected_node.hidden_stage_id && !is_insertion_node){
                        this.service.createNode(data, this.grid_id, prev_connected_node.wf_node); // second branch
                    }
                    else if (_.include(WORKFLOW_CONSTANTS.ORCH_WEB_NODES, data.type) && !is_insertion_node){
                        this.service.createSpecialNode(data, this.grid_id, is_insertion_node, prev_node_type);
                    }
                    else if (_.include(WORKFLOW_CONSTANTS.ORCH_WEB_NODES, current_node_type) && is_insertion_node){
                        this.service.createSpecialNode(data, this.grid_id, is_insertion_node, current_node_type);
                    }
                    else{
                        this.service.createNode(data, this.grid_id);
                    }
                }
                else if(_.include(WORKFLOW_CONSTANTS.ORCH_WEB_NODES, data.type) && is_insertion_node){
                    this.service.createSpecialNode(data, this.grid_id, is_insertion_node, data.type);
                }
                else{
                    this.service.createNode(data, this.grid_id);
                }
            } else if(window.SubflowUtils.hasNode(this.ruletype.toUpperCase())) {
                 const newData = this.wfSubflowConfig.getFormData(this.ruletype);
                if (!newData) {
                    return false;
                }

                data['data'] = JSON.stringify(newData);
                const prevData = (this.wfSubflowConfig.getData() || {})[this.ruletype + '_data'] || [];
                const actionType = prevData.length && 'data_updated' || 'data_added'; // Data is new or updated (based on previous input/output data)

                this.service.createSubflowNode(data, this.grid_id, (res) => {
                    toastr.success(I18n.t(`js_translations.workflows.subflows.config.${this.ruletype}.${actionType}`));
                    this.wfSubflowConfig.setData(res);
                    // Whenever input data updates, refresh placeholders for configurations
                    if (this.ruletype === 'input') {
                        contextNodeService.populateSubflowHash();
                    }
                });
            }
            $(this.modal_save).addClass('disabled');
            return false;
        },

        eventBinders: function(){
            $(document).off('.filter');

            if(this.state != 'uneditable'){
                FilterEvents.formEvents.call(this);
                FilterEvents.mouseEvents.call(this);
                FilterEvents.keyboardEvents.call(this);
                FilterEvents.focusEvents.call(this);

                $(document).on('keydown.filter', $.proxy(function(e){
                    if (e.which == this.keys.ESCAPE) {
                        if($(this.modal).is(':visible')){
                            var modal_input_text = '';
                            jQuery('#workflow-body input.required[type="text"]:visible').each(function(){
                                modal_input_text = modal_input_text + jQuery(this).val();
                            });
                            if(this.clone_modal_body != jQuery('#workflow-body').text() || modal_input_text != this.modal_input_text){
                                $(this.modal_esc).removeClass('hide');
                            }
                            else
                                $(this.modal_close).trigger('click');
                        } else if (jQuery('#select-subflow-modal').is(':visible')) {
                            workflowEditor.deleteNode(true);
                        }
                    }
                },this));

            }else{
                FilterEvents.inactiveEvents.call(this);
            }

            $(document).off('.filterEvent');
            FilterEvents.modalEvents.call(this);
        },
        showLocalActions: function(){
            return window.isSharedCatalog || workflowModal.workspace_data.current != workflowModal.workspace_data.global;
        },

        includeApprovalLookupFields: function(context, options) {
            if (
                (
                    (context.name === 'set_requester' || context.name === 'set_request_for') &&
                    (isMspModule || this.module === 'change')
                ) ||
                (
                    context.name === 'add_a_cc' && ( isMspModule || this.module === 'task')
                )
            ) {
                return;
            }

            if (!this.showLocalActions()) {
                return;
            }

            options.push(this.approvalLookupFields);
        },

        init: function(){
            if(window.isSideLoadStoreEnabled){
                WF_UTILS.refreshPlaceholders(this);
            }
            else{
                $(this.modal_container).html(JST[this.templatepath['modal']]({ placeholders: this.placeholders[this.module], state: this.state, context: this, workflow_type: workflow_type })).appendTo('body');
            }
            this.eventBinders();
        },
        populateNodeDetails(targetNode, workflow_type) {
            var target = jQuery(targetNode);
            var node = target.parents('.node'),
            node_type = node.attr('block-type').toLowerCase();

            jQuery(this.modal_save).removeClass('disabled');

            this.editdata = null;
            if(node.attr('data-new') == 'true'){
                if(_.include(WORKFLOW_CONSTANTS.CUSTOM_FILTER_MODAL, node_type) && node.hasClass('copy-target-node')){
                    this.setCustomFilterModalData(target, false, workflowPristineData.cloned_node_data);
                }
                else if(node.attr('block-type').toLowerCase() === 'parser'){
                    this.setState(target, false, null);
                }
                else{
                   this.setState(target, false, null);
                }

                this.is_new_node = true;
            } else {
                if(node.attr('block-type').toLowerCase() == 'event' || node.attr('block-type').toLowerCase() == 'schedule'){
                    this.service.getEventNode(target, this.setState.bind(this));
                }
                else if(_.include(WORKFLOW_CONSTANTS.CUSTOM_FILTER_MODAL, node_type)){
                    this.service.getNode(target, this.setCustomFilterModalData.bind(this));
                }
                else{
                    this.service.getNode(target, this.setState.bind(this));
                }
                this.is_new_node = false;
            }

            if (_.include(WORKFLOW_CONSTANTS.DYNAMIC_PLACEHOLDER, node_type)){
                // prepending placeholders to support dynamic placeholder-list(orc, parser, reader, webrequest).
                WF_UTILS.refreshPlaceholders(this);
            }

            var clone_btn = jQuery('.copy-node-from-modal-btn');
            if(workflow_type !== "schedule" && !window.isSoftDeleted) {
                clone_btn.removeClass('hide');
            } 
            if( (workflow_module=='alert' || window.isWaasBasedAssetWorkflow) && node_type=='event') {
                //Hide the clone button if we open event node of alert module or if a waas asset workflow
                clone_btn.addClass('hide');
            }
            clone_btn.toggleClass('disabled', this.is_new_node);
        },
        enableOrDisableResponderGroupInputField: function (action) {
            var responder = jQuery('.workflow-form').find(".filter-selected[value='add_responder_group']");
            var filterSelected = responder.siblings(".filter-selected[data-type='value']");
            var autoSuggest = responder.siblings('.filter-input').children('.filter-autosuggest');
            if (this.ruletype == 'action') {
                if (action === 'enable' && filterSelected.length < WORKFLOW_CONSTANTS.MAX_RESPONDER_GROUPS) {
                    autoSuggest.removeAttr('disabled');
                }
                else if (action === 'disable' && filterSelected.length === WORKFLOW_CONSTANTS.MAX_RESPONDER_GROUPS) {
                    autoSuggest.attr('disabled', 'disabled');
                }
            }
        },
        getTranslatedNodeName(node) {
            return I18n.t('js_translations.workflow_apps.wf_node_label.'+node);
        },
        renderDeletionModal() {
            var isSpecialNode = WORKFLOW_CONSTANTS.DYNAMIC_PLACEHOLDER.includes(this.ruletype);
            var parentDeletionModal = $(this.modal_delete).find("#delete-condition-msg");
            var existingHeader = parentDeletionModal.find('h3');
            var translatedNodeName = this.getTranslatedNodeName(this.ruletype);
            if(isSpecialNode) {
                $(this.modal).find('.modal-delete-desc').text(translate('modal_del_description', {node_type: translatedNodeName}));
            }
            else {
                $(this.modal).find('.modal-delete-title').text(translate('modal_del_a', {node_type: translatedNodeName}));
            }
            $(this.modal).find('.modal-delete-header').text(translate('delete_special_node', {node_type: translatedNodeName}));
            parentDeletionModal.toggleClass("dynamic-modal", isSpecialNode);
            existingHeader.toggleClass("delete-header", isSpecialNode);
            parentDeletionModal.find('.dynamic-node-delete-info').toggle(isSpecialNode);
            parentDeletionModal.find('.modal_delete').toggleClass('workflow-delete-footer', isSpecialNode);
            parentDeletionModal.find('#workflow-delete-close').toggleClass("btn-danger", isSpecialNode);
            parentDeletionModal.find('.delete-info').toggle(!isSpecialNode);
            parentDeletionModal.find("#workflow-delete-cancel").toggleClass("delete-cancel-btn", isSpecialNode);   
        }
    };

})(jQuery);