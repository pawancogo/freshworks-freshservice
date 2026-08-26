// Contains all the events inside filter modal
// Note: this keyword in this file refers to WorkFlowFilter

var FilterEvents = (function($) {
    var methods = {};
    var DROPDOWN_BLANK_AUTOCOMPLETE_FIELDS = ['department_id_value', 'department_id'];
    var destroyApprovalMailGroupWrapper = function() {
        this.getApprovalGroupFilter().meta.filter.disabled = false;
        var requestForApprovalIndex = this.disabledFilters.fields.indexOf('request_for_approval');
        if (requestForApprovalIndex > -1) {
            this.disabledFilters.fields.splice(requestForApprovalIndex, 1);
        }
    }

    methods.formEvents = function(){
        $(document).on('change.filter', '.date', $.proxy(function(e){
            this.dom && this.dom.asi.trigger('blur');
        }, this));

        //added this for task checkbox change
        $(document).on('change.filter', '.workflow-task .task-custom-checkbox', function() {
            $(this).val(this.checked);
        });

        $(document).on('change.filter', '.cab_agent_select', $.proxy(function(e){
            var target = $(e.target);
            var approved_by_cab = target.parents('.itil_send_approval_mail').find('.approved_by_cab');
            var filter = target.closest('.itil_send_approval_mail').siblings('.cond-rule-filter');
            var choices_selected = filter.find(".filter-selected[data-type='value']");
            if(target.parents('.itil_send_approval_mail').siblings('.send_approval_mail').find('.approval_choice_select').length == 0) {
                if (target.val() != null && (target.val().length > 1 || choices_selected.length >1)) {
                    approved_by_cab.removeClass('hide');
                    approved_by_cab.find('select').attr('name', 'approval_type');
                } else {
                    approved_by_cab.addClass('hide');
                    approved_by_cab.find('select').removeAttr('name');
                }
            }
        }, this));

        $(document).on("change.filter",'.filter-form.event_nested_field select', $.proxy(function(e, is_trigger){
            if(this.is_new_node || !jQuery('#workflow-modal').hasClass('has-custom-label')){
                var _nested_text = '';
                if(this.ruletype == 'event'){
                    var _to_selects = $(e.target).closest('.event_nested_field').find('.nested_field[data-type="value2"]').find('.select2-container').filter(':visible');
                    _nested_text += this.genText(_to_selects, 'to ');
                }else{
                    var _selects = $(e.target).parents('.filter-form').find('.select2-container').filter(':visible');
                    _nested_text += this.genText(_selects, '');
                }
                
                this.custom_label_check = jQuery.trim(this.genLabel(_nested_text));

                if(this.is_new_node)
                    this.setLabel(_nested_text);
            }
            if(!jQuery('#workflow-modal').hasClass('has-custom-label') && !is_trigger)
                this.setLabel();
        }, this));

        // Node deletion handler - show warning text, image, cancel-delete buttons
        $(document).on('click.filter', this.delete_node, $.proxy(function(e){
            e.preventDefault();
            var current_grid = workflowEditor.grid[this.grid_id];
            var hasBothBranches = current_grid.target != null && current_grid.target[0]!= null && current_grid.target[1]!= null;

            /**
             * Prepares deletion warning modal content based on the given type
             * @param _options : { "section" : [ "condition" | "approval" | "orchestration" ], "showNonTexts" : [ true | false ] }
             */
            function setModalContent(_options) {
                var opts = _options || {}, value;
                var $deletionModal = $(this.modal_delete),
                    ruleName = this.ruletype === 'orchestration' ? 'app action' : this.ruletype;
                var visibilityFns = {
                    condition         : opts["section"] === "condition"         ? "show" : "hide",
                    approval          : opts["section"] === "approval"          ? "show" : "hide",
                    orchestration     : opts["section"] === "orchestration"     ? "show" : "hide"
                };
                var activeDeletionModal =  $deletionModal.find('#delete-condition-msg > div');
                var isSpecialNode = WORKFLOW_CONSTANTS.DYNAMIC_PLACEHOLDER.includes(this.ruletype);
                $deletionModal.find(".approval-warning-msg, .delete-approval-bg")[visibilityFns.approval]().end()   // warning text
                              .find(".condition-warning-msg, .delete-condition-bg")[visibilityFns.condition]().end()
                              .find(".orchestration-warning-msg, .delete-orchestration-bg")[visibilityFns.orchestration]().end();
                if (isSpecialNode) {
                    activeDeletionModal.removeClass("active").addClass("delete-dynamic-node-active").find(".modal-ruletype").show();
                } else {
                    if (opts["setNonTextsActive"]) {
                        activeDeletionModal.removeClass("delete-dynamic-node-active").addClass("active").find(".modal-ruletype").show();
                    } else {
                        activeDeletionModal.removeClass("active").removeClass("delete-dynamic-node-active").find(".modal-ruletype").hide();
                    }
                }
                    this.renderDeletionModal();

                if(opts["section"] === "approval"){
                    value = "NO";                                       // Reset to Rejected/Failure branch
                } else if(opts["section"] === "condition" || opts['section'] === 'orchestration') {
                    value = "YES";                                      // Reset to YES branch
                }
                $deletionModal.find('input[name="toggle-' + opts["section"] + '"][value=' + value + ']').prop('checked', true);
            }

            if(wfStatus != workflowStatusList["draft"]) {
                if(window.IS_WORKFLOW_CLIENT_RENDER) {
                    return;
                } 
                jQuery('.workflow_close').trigger('click');
                setTimeout(function () {
                    ItilUtil.createConfirmModal({
                        title: translate("open_draft"),
                        classes: 'itil_new_dialog custom_modal modal-medium',
                        content: '<p>'+translate("draft_create_msg")+'</p>',
                        confirmCallback: editWorkflow
                    });
                }, 500);
                return false;
            }
            else if((this.ruletype === "action" || this.ruletype === 'orchestration') && current_grid.target
                    && typeof current_grid.target !== "string" && hasBothBranches){ // action/orc has both branches
                var section = current_grid.type;
                setModalContent.call(this, { section: section, setNonTextsActive: false });
            }
            else if(this.ruletype === "condition" && hasBothBranches){       // condition has both branches
                setModalContent.call(this, { section: this.ruletype, setNonTextsActive: false });
            }
            else {                                                                  // nodes have single or no branches
                setModalContent.call(this, { section: "all", setNonTextsActive: true });
            }
            $(this.modal_delete).removeClass('hide');
        }, this));

        // Node deletion - cancellation handler
        $(document).on('click.filter', '#workflow-delete-cancel', $.proxy(function(e){
            e.preventDefault();
            $(this.modal_delete).addClass('hide');
        }, this));

        // Node deletion - confirmation handler
        $(document).on('click.filter', '#workflow-delete-close', $.proxy(function(e){
            e.preventDefault();
            var branch = false, // delete NO nodes
                current_grid = workflowEditor.grid[this.grid_id];
            if(this.ruletype == 'condition' || this.ruletype == 'action' || this.ruletype === 'orchestration'){
                branch = jQuery('#delete-condition-msg input[value="YES"]:visible').is(':checked'); // delete YES nodes
                // has only V nodes
                if(!jQuery('#delete-condition-msg input').is(':visible') && current_grid.target && typeof current_grid.target != "string" && 
                    current_grid.target[0]!= undefined && current_grid.target[0]){
                    branch = true; // delete YES nodes
                }
            }
            window.workflowEditor.setParamsForDelete(this.grid_id, branch);
            var url;
            var _NODE = WF_UTILS.getNodeAttrs($('#'.concat(this.grid_id)));
            var prev_node = workflowEditor.grid[current_grid.prev_connected_id];      
            var prev_node_target = prev_node.target;
            var current_node_target = current_grid.target;
            var data = {
                wf_node: parseInt(_NODE.wf_node),
                prev_node: { id: parseInt(_NODE.prev_node_id) },
                next_node: { id: parseInt(_NODE.next_node_id) },
                stage_id: parseInt(_NODE.stage_id),
                token: workflow_token
            };
            if(this.ruletype == 'condition' || this.ruletype == 'action' || this.ruletype === 'orchestration'){
                if(branch)
                    data['toggle'] = branch; // to delete YES branch
            }
            if(this.module !== 'alert'){
                const options = {
                    event: "Node Deletion",
                    currentNode: data
                  },
                 isValid = window.gridValidator.validateWorkflowNodes(workflowEditor.clonednodes, options);
                if(!isValid)
                    return
            }
            if(!$.isEmptyObject(window.workflowEditor.movingNodes)){
                data['m_nodes'] = window.workflowEditor.movingNodes;
                if(Object.keys(data['m_nodes']).include(data['wf_node']) || workflowEditor.hasInValidMovingNodes()){
                    this.service.outOfSync(translate('out_of_sync'));
                    return;
                }
            }

            if(_NODE.prev_node_condition != undefined){
                data['prev_node']['condition'] = parseInt(_NODE.prev_node_condition);
            }

            if(_NODE.next_node_id != undefined){
                data['next_node'] = {
                    id: parseInt(_NODE.next_node_id)
                };
                if(_NODE.next_node_condition != undefined){
                    data['next_node']['condition'] = parseInt(_NODE.next_node_condition);
                }                                    
            }

            if((this.ruletype == 'condition' || _.include(WORKFLOW_CONSTANTS.ORCH_WEB_NODES, this.ruletype)) && window.workflowEditor.deletedEvents.length != 0){
                data['d_events'] = window.workflowEditor.deletedEvents;
            }                                          

            var onlyOnePrevNodeTargetExists = ((prev_node_target[1] && prev_node_target[0] == null)
                                                    || (prev_node_target[0] && prev_node_target[1] == null));

            if(this.ruletype == 'event'
                && (!prev_node.hidden_stage_id || (prev_node.hidden_stage_id && (onlyOnePrevNodeTargetExists || current_node_target != null)))){
                data['prev_stage_id'] = parseInt(_NODE.prev_stage_id);
                this.service.deleteEvent(data, this.grid_id);
            }
            else{
                var is_current_node_leaf = (current_grid.target === null);

                var approval_node_condition = (current_grid.hidden_stage_id || current_grid.block_type === "CONDITION")
                                    && prev_node.hidden_stage_id && current_node_target && !current_node_target[1];

                var app_node_condition = (current_grid.branching || current_grid.block_type === "CONDITION")
                                    && prev_node.branching && current_node_target && !current_node_target[1];

                var any_prev_node_target_exists = prev_node_target && (prev_node_target[0] != null || prev_node_target[1] != null);

                var prev_node_target_check = prev_node_target
                                            && ((!prev_node_target[1] && prev_node_target[0] == null)                /* {0: null} */
                                                    || (prev_node_target[1] == null && !prev_node_target[0]));       /* {1: null} */

                if(window.workflowEditor.deletedEvents.length > 0) {
                    data['d_events'] = window.workflowEditor.deletedEvents;
                }
                if(current_grid.hidden_stage_id && _.include(WORKFLOW_CONSTANTS.HIDDEN_NODES, current_grid.type)){ // deletion of special node
                    data.hidden_stage = {wf_node: current_grid.hidden_stage_id, flow: "next"};  
                    var paths = ESM_UTILS.workspacePathArray(['admin', workflow_module+'_automators', workflow_id, 'delete_special_node'], workflowModal);              
                    url = ItilUtil.createUrl.apply(this, paths);
                    this.service.deleteNode(data, this.grid_id, url);
                }
                else if(approval_node_condition && any_prev_node_target_exists){
                    this.service.deleteNode(data, this.grid_id);
                }
                else if(app_node_condition && any_prev_node_target_exists){
                    this.service.deleteNode(data, this.grid_id);
                }
                else if(is_current_node_leaf && prev_node.hidden_stage_id && (prev_node_target_check || _.include(WORKFLOW_CONSTANTS.ORCH_WEB_NODES, prev_node.type))){
                    //Leaf node special case(prev_node is already updated with the target before actual deletion)
                    data.hidden_stage = {wf_node: workflowEditor.grid[current_grid.prev_connected_id].hidden_stage_id, flow: "prev"};
                    data.stage_id = prev_node.stage_id;
                    data.prev_node.id = prev_node.wf_node;
                    delete data.prev_node.condition;
                    var paths = ESM_UTILS.workspacePathArray(['admin', workflow_module + '_automators', workflow_id, 'delete_special_node'], workflowModal);             
                    url = ItilUtil.createUrl.apply(this, paths);                    
                    this.service.deleteNode(data, this.grid_id, url);
                }
                else if(is_current_node_leaf && prev_node.branching && prev_node_target_check){
                    this.service.deleteNode(data, this.grid_id, null, true); // prev.node is app node
                }
                else {
                    this.service.deleteNode(data, this.grid_id);
                }
            }
            $(this.modal_delete).addClass('hide');
        }, this));

        $(document).on('click.filter', '#workflow-esc-cancel', $.proxy(function(e){
            e.preventDefault();
            $(this.modal_esc).addClass('hide');
        }, this));

        $(document).on('click.filter', '#workflow-esc-save', $.proxy(function(e){
            e.preventDefault();
            $(this.modal_esc).addClass('hide');
            var saveBtn = $('#workflow-footer').find('.btn-primary:visible');
            if (saveBtn.length) {
                saveBtn.trigger('click');
            } else {
                $(this.modal_save).trigger('click');
            }
        }, this));

        $(document).on('click.filter', '#back-to-workflow-node', $.proxy(function(e){
            e.preventDefault();
            $(this.modal_deprecated).addClass('hide');   
        }, this));

        // back to update V1 endpoint to V2
        $(document).on("click.filter", this.v2_proceed_save, $.proxy(function (e) {
            e.preventDefault();
            $(this.modal_deprecated).addClass("hide");
        }, this)
        );

        $(document).on('click.filter', this.v1_proceed_save, $.proxy(function (e) {
            e.preventDefault();
            $(this.modal_deprecated).addClass("hide");
            $(this.modal_save).trigger("click", true);
        }, this));

        // Node deletion handler in warning/conflict case
        $(document).on('click.filter', '.delete-node', $.proxy(function(e){
            var elm = jQuery(e.target).closest('.link'),
                has_down_class = elm.hasClass('down');

            var grid_id = elm.attr('id').substring(0, elm.attr('id').indexOf(has_down_class ? 'VLink' : 'HLink'), true);

            window.workflowEditor.removeElseNodes(grid_id, has_down_class ? true : false, true);

            var _NODE = WF_UTILS.findNode("id", grid_id);
            var data = {
                wf_node: _NODE.hidden_stage_id,
                token: workflow_token,
                prev_stage_id: _NODE.stage_id,
                prev_node: { id: _NODE.wf_node },
                branch: has_down_class ? 1 : (_NODE.block_type === 'ORCHESTRATION') ? 0 : 2,
                d_events: window.workflowEditor.deletedEvents
            };
            this.service.deleteEvent(data, grid_id, true, _NODE.wf_node, has_down_class);
        }, this));

        // when requester private placeholder is clicked set the flag to true to show warning message
        $(document).on('click.filter', '.workflow-placeholder-info .private-fg .ph-item', $.proxy(function() {
            /* 
                Using variable active_email_body from this file public/javascripts/workflow/templates/forms/placeholder.jst.ejs
                to check if private placeholder is used in target field
            */ 
            if(active_email_body) {
                this.showPrivatePlaceholderUsageWarning = true;
            }
        }, this));

        // On cancel hide the warning message and enable the save button
        $(document).on('click.filter', '#pp-cancel-save', $.proxy(function() {
            $('#private-placeholder-warning').hide();
            $(this.modal_save).removeClass('disabled');
        }, this));

        $(document).on('click.filter', '#pp-proceed-to-save', $.proxy(function(e) {
            var proccedButton = $(e.target);
            // Save hidden doc gen placeholder mapping modal
            this.showPrivatePlaceholderUsageWarning = false;
            proccedButton.addClass('disabled');
            setTimeout(function() {
                proccedButton.removeClass('disabled');
            },4000)
            $(this.modal_save).removeClass('disabled').click();
        }, this));


        $(document).on('hidden.bs.modal.filter', '#workflow-modal', $.proxy(function() {
            /*
                While hiding the modal, reset the flag because if private placeholder was used previously and if it was not saved,
                then the flag was still be true and upon clicking save it will show the warning message
                even if we did not use private placeholder in the current mapping.
            */
            $('#private-placeholder-warning').hide();
            this.showPrivatePlaceholderUsageWarning = false;
            // remove below class added while hiding the modal, to reset the modal state
            $(this.modal).removeClass('inaccessble-pp-used, is-modal-busy');
        }, this));

        $(document).on('click.filter', this.modal_save, $.proxy(function (e, custom_param) {
            e.preventDefault();
            if($(this.modal_save).hasClass('disabled')){return} // Blocks multiple form submissions triggered by rapid user actions (e.g., pressing Enter multiple times in a text field)
            this.validateFilters();
            var error_filters = $('.filter.error');
            if(error_filters.length != 0){
                if(this.ruletype === "reader"){
                    var custom_input_box = $('.filter-pill-input:visible');
                    if(custom_input_box.length){ // prevent showing unwanted errors
                        custom_input_box.closest('.filter-dropdown').hide();
                    }
                    $(this.modal_body).animate({ scrollTop: $('.filter-error').eq(-1).closest('.filter-row').offsetTop - 70}, 500);
                }
                else{
                    error_filters.first()[0].scrollIntoView();
                    $(this.modal_body).scrollTop(error_filters.first()[0].offsetTop - 70);
                }
            } 
            var label = this.modal_label;
            if(error_filters.length == 0 && !(window.SubflowUtils.hasNode(this.ruletype.toUpperCase()) || this.ruletype === window.LOOP.NODE_NAMES.LOOP_BLOCK) && $(label).val().length == 0){
                $(label)[0].scrollIntoView(); 
            }

            var is_valid_orch_rule = true;
            if (this.ruletype === 'orchestration' && error_filters.length){
                is_valid_orch_rule = false;
            }

            if (this.ruletype == 'schedule') {
                jQuery('#month-dropdown').find('.filter-error').remove();
                jQuery('#week-dropdown').find('.filter-error').remove();
            }

            if($(e.target).attr('id') == 'workflow-submit'  && this.grid_id != '' && $(this.form).find('.filter-error').length == 0 && is_valid_orch_rule && this.ruletype === 'schedule') {
                var schedule_form = jQuery('.workflow-form.schedule');
                var form_json = schedule_form.serializeObject();

                var result = this.validateScheduleData(schedule_form, form_json);
                
                if ( $(label).val().length > 0 && result) {
                    FilterMethods.formatScheduleNodeData(schedule_form, form_json);
                    this.postData(form_json);
                    // scheduled workflow - mandatory condition node - call another method to add the condition node.
                    if(jQuery('#C2R1').attr('data-new') == 'true'){ setTimeout(function(){ jQuery('#C2R1 div').click() }, 1000) }
                    return false;
                }
                $(this.form).valid();
            }else if($(e.target).attr('id') == 'workflow-submit'  && this.grid_id != '' && $(this.form).valid() && $(this.form).find('.filter-error').length == 0 && is_valid_orch_rule){
                if (this.ruletype === 'reader'){
                    var form_json = getReaderFiltersData();

                   function addNodesToReaderFilter(node_type) {
                        function findParentNode(nodes, parentValue) {
                            if (!nodes || !nodes.length) return null;
                            return _.find(nodes, function(obj) {
                                if (node_type === 'input') {
                                    const input_label = workflowModal.wfSubflowConfig.SUBFLOW_INPUT_PLACEHOLDER;
                                    return parentValue === input_label && obj.block_type == node_type.toUpperCase();
                                }
                                return WF_UTILS.getPrefixLabel(node_type, obj.label_id + ' - ' + obj.label) === parentValue;
                            });
                        }
                        $.each(form_json.all, function(index, filter_row) {
                            var node = null;
                            if (filter_row.parent_value) {
                                node = findParentNode(workflowEditor.nodes, filter_row.parent_value);
                                if (window.isLoop && !node) {
                                    node = findParentNode(workflowEditor.parentWorkflowNodes || [], filter_row.parent_value);
                                }
                            }
                            if (node) {
                                filter_row.parent_node_id = node.wf_node;
                                filter_row.parent_type = node_type;
                            }
                        });
                    }

                    if (window.subflowEnabled) {
                        if (window.isSubflow) addNodesToReaderFilter.call(this, 'input');
                        else addNodesToReaderFilter.call(this, 'subflow');
                    }

                    addNodesToReaderFilter.call(this, 'reader');
                        // add expression node info in reader filters
                    addNodesToReaderFilter.call(this, 'expression');

                    if (this.orchestration_feature) { // add orch node info in reader filters
                        addNodesToReaderFilter.call(this, 'orchestration');
                    }
                    addNodesToReaderFilter.call(this, 'parser');
                    addNodesToReaderFilter.call(this, 'webrequest');
                }
                else if(this.ruletype === 'parser'){
                    var form_json = jQuery('.workflow-form.parser').serializeObject();
                    var isJsonValid = false;
                    if (WF_UTILS.isValidJSON(form_json['json_payload'])){
                        form_json['json_payload'] = JSON.parse(form_json['json_payload']);
                        if(!WorkflowUtils.hasMaliciousKeys(form_json['json_payload'])) {
                            isJsonValid = true;
                        }
                    }
                    
                    if(!isJsonValid) {
                       toastr.error(I18n.t('js_translations.workflow_parser.enter_valid_json'));
                       return false;
                    }
                    delete form_json.authenticity_token;

                    form_json['output_data'] = PARSER_TABLE.getOutputData();
                    if((jQuery('#output_json_table tbody > tr').length <= 1) || jQuery('#output_json_table:visible').length === 0 || (jQuery('#output_json_table input:visible').length != 0 && !jQuery('#output_json_table input:visible').valid())){
                        toastr.error(I18n.t('js_translations.workflow_parser.enter_valid_output'));
                        return false;
                    }
                }
                else if(this.ruletype === 'webrequest'){
                    var form_json = jQuery('.workflow-form.webrequest').serializeObject();
                    if (api_v1_deprecated_wf_feature && !custom_param) {
                        var deprecated_dialog = jQuery('.request-form').find('.api-deprecation-dialog');
                        var api_response = false;
                        var data = {
                            type: 'webrequest',
                            data: {
                                url: form_json['url']
                            }
                        }
                        jQuery.ajax({
                            url: "/admin/workflows/validate_v1_url",
                            type: 'POST',
                            data: data,
                            dataType: 'JSON',
                            async: false,
                            success: function (res) {
                              api_response = res.status;
                            },
                            error: function(error){
                                var res = JSON.parse(error.responseText);
                                api_response = false;

                                jQuery('.endpoint_text').html(res.recommended_url[0].v2_url)
                            }
                        });

                        if (has_v1_api_enabled && !api_response) {
                            jQuery('.endpoint').addClass('endpoint_v1_deprecated_error');
                            deprecated_dialog.addClass('error-background');
                            deprecated_dialog.removeClass('hide');
                            return false;
                        } else if (!has_v1_api_enabled && !api_response) {
                            $(this.modal_deprecated).removeClass('hide');
                            return false;
                        }else {
                            deprecated_dialog.addClass('hide')
                        }
                    }
                    delete form_json['test_value'];
                    FilterMethods.formatWebReqData(form_json);
                }
                else if(this.ruletype === 'expression'){
                    var expr_form = jQuery('.workflow-form.expression'),
                        form_json = expr_form.serializeObject();
                    if(form_json.exp_body.length == 0){
                        $('.expr-content .mentiony-popover').after('<label class="exp-body-error error">'+ translate('required_message') +'</label>');
                        return false;
                    }
                    var _this = this;
                    WF_UTILS.validateExpression(form_json, _this, expr_form);
                }else if(this.ruletype === 'timer'){
                    var timer = jQuery('.workflow-form.timer');
                    var pause_for = timer.find('#timer_pause_for').val();
                    var pause_for_format = timer.find('select.pause_for_class').val();
                    if(isNaN(pause_for)){
                        timer.find('.pause_for').parent().append('<label class="filter-error">'+I18n.t('js_translations.timer_node.invalid_time')+'</label>');
                        return false;
                    }else {
                        var workflowData = window.IS_WORKFLOW_CLIENT_RENDER ? jQuery.extend(true, {}, window.workflowPristineData) : workflowStore();
                        var limit = workflowData.timer_limit[pause_for_format],
                            pause_for_value = parseInt(pause_for);
                        if(pause_for_value < limit['min']) {
                            timer.find('.pause_for').parent().append('<label class="filter-error">'+I18n.t('js_translations.timer_node.min_delay_limit',{min: limit['min'], units: limit['unit']})+'</label>');
                            return false;
                        }else if(pause_for_value > limit['max']){
                            timer.find('.pause_for').parent().append('<label class="filter-error">'+I18n.t('js_translations.timer_node.max_delay_limit',{max: limit['max'], units: limit['units']})+'</label>');
                            return false; 
                        }
                    }
                    var form_json = timer.serializeObject();
                    FilterMethods.formatTimerData(form_json);
                }
                else{
                    // append select2-data as form hidden-input to serialize
                    var select2SerializeHelper = function(select2Element) {
                        // escape special characters
                        var selectData = select2Element.data('select2-data');
                        var select2Data = select2Element.parents('.attendees-email').data('select2');
                        selectData['fieldName'] = select2Data && select2Data.opts.element.attr('name');
                        var inputName = (select2Element.hasClass('sr_lookup_option') || selectData && selectData.type === 'sr_lookup_option' ? 'service_item_lookup_data' : 'send_email_data');
                        var el = "<input type='hidden' name='"+inputName+"' value='"+escape(JSON.stringify(selectData))+"'/>";
                        select2Element.append(el);
                    };

                    $.each($(this.form).find('.workflow-email'), function(i, field) {
                        if($(field).find('.select2-container.attendees-email').length >= 1) {
                            $.each($(field).find('.select-dropdown.attendees-email .select2-search-choice'), function(i, e) {
                                select2SerializeHelper($(e));
                            })
                        } else if($(field).find('.email-to .select2-choice').length >= 1){
                            select2SerializeHelper($(field).find('.email-to .select2-choice'));
                        }
                     });

                    $.each($(this.form).find('.workflow-note'), function(i, field) {
                        if($(field).find('.select2-choices').length >= 1) {
                            $.each($(field).find('.select2-choices .select2-search-choice'), function(i, e) {
                                select2SerializeHelper($(e));
                            })
                        }
                    });

                  if ((workflow_module == 'change' || workflow_module == 'task') && this.ruletype == 'action' && (jQuery(this.form).find(".filter-selected[value='send_approval_mail']").length > 0)){
                        $(this.form).find('.filter-selected input[usertype]').each(function () {
                            var field = $(this).closest('.filter-selected');
                            if(field.attr('data-type') != 'name'){
                                if($(this).attr('usertype') == 'cab'){
                                    var el = "<input type='hidden' name='cab_data' value = "+JSON.stringify($(this).attr('value'))+"/>";
                                    field.append(el);
                                }
                                else if($(this).attr('usertype') == 'reader'){
                                    var el = "<input type='hidden' name='reader_data" + "' value = "+JSON.stringify($(this).attr('value'))+"/>";
                                    field.append(el);
                                }
                                else if($(this).attr('usertype') == 'user'){
                                    var el = "<input type='hidden' name='user_data' value = "+JSON.stringify($(this).attr('value'))+"/>";
                                    field.append(el);
                                }
                            }
                        });
                    
                        var form_elements = WF_UTILS.serializeArray($(this.form).find(':input'));
                        for(var a=0; a < form_elements.length; a++){
                            if(form_elements[a].name == "approval_type" && form_elements[a-1].name == "approval_type" ){
                                form_elements.splice(a-1, 1);
                            }
                        }
                        var form_json = this.parseBlockForm(form_elements, false);
                    }else if(this.ruletype == 'action' && (jQuery(this.form).find(".filter-selected[value='trigger_webhook']").length > 0)){
                        $(this.form).find("input.credential-select").each(function () {
                            if($(this).val() !== ''){
                                var field = $(this).closest('.credential_webhook');
                                var el = "<input type='hidden' name='credential_display_name' value = '"+$(this).select2('data')['name']+"'/>";
                                field.append(el);
                            }
                        });
                        var webhooks_elements = jQuery('#workflow-modal .workflow-form').find(".filter-wrapper");
                        var form_elements = WF_UTILS.serializeArray($(this.form).find(':input'));
                        var form_json = this.parseBlockForm(form_elements, false);
                        var _this = this;
                        var hook_actions = [];
                        var api_response = false;
                        if (api_v1_deprecated_wf_feature && !custom_param) {
                            form_json.each(function (_data, index) {
                                if (_data.name === "trigger_webhook") {
                                    hook_actions.push({
                                        url: _data.url,
                                        name: _data.name,
                                        id: index
                                    })
                                }
                            })

                            var data = {
                                data: JSON.stringify({
                                    actions: hook_actions
                                })
                            }
                            var api_response = false;
                            var err_res = [];
                            jQuery.ajax({
                                url: "/admin/workflows/validate_v1_url",
                                type: 'POST',
                                data: data,
                                dataType: 'JSON',
                                async: false,
                                success: function (res) {
                                    api_response = res.status;
                                },
                                error: function (error) {
                                    let res = JSON.parse(error.responseText);
                                    api_response = false;
                                    err_res = res.recommended_url
                                }
                            });
                            if (!api_response && !has_v1_api_enabled) {
                                $(this.modal_deprecated).removeClass('hide');
                                return false;
                            } else if (!api_response && has_v1_api_enabled) {
                                for (var i = 0; i < form_json.length; i++) {
                                    var deprecated_dialog = jQuery(webhooks_elements[i]).find('.webhook-api-deprecation-dialog');
                                    for (var j = 0; j < err_res.length; j++) {
                                        if (i === err_res[j].id) {
                                            var ele = jQuery(deprecated_dialog).prev();
                                            ele.find('.callbackUrl').addClass('endpoint_v1_deprecated_error');
                                            deprecated_dialog.removeClass('warning-background');
                                            deprecated_dialog.find('.endpoint_text').html(err_res[j].v2_url);
                                            deprecated_dialog.addClass('error-background display-flex');
                                            deprecated_dialog.removeClass('hide');
                                            return false;
                                        }
                                    }
                                }
                            }  
                        }
                        form_json.each(function(action_data){
                            if(action_data.name === 'trigger_webhook'){
                                action_data.need_authentication = "true";
                                if(action_data.credential_id && action_data.credential_id !== '-1'){
                                    WORKFLOW_CONSTANTS.WEBHOOK_KEYS_DELETION.each(function(key){
                                        action_data[key] = '';
                                    });
                                }else if(!action_data.credential_id){
                                    action_data.need_authentication = "false";
                                }
                            }
                        });
                    }
                    else if(this.ruletype === 'condition'){
                        var form_json = this.parseBlockForm(WF_UTILS.serializeArray($(this.form).find(':input')), false),
                            cond_form = jQuery('.workflow-form.condition'),
                            cond_elements = cond_form.find(':input').serializeObject();
                        if (cond_elements.match_type == 'exp') {
                            form_json = {exp_body: cond_elements.exp_body, output_type: WORKFLOW_CONSTANTS.EXPR_COND_RETURN_TYPE, eval_version: '2' };
                             if(form_json.exp_body.length == 0){
                                $('.expr-content .mentiony-popover').after('<label class="exp-body-error error">'+ translate('required_message') +'</label>');
                                return false;
                            }
                        var _this = this;
                        WF_UTILS.validateExpression(form_json, _this, cond_form);
                        }
                    }
                    else{
                        var form_json = this.parseBlockForm(WF_UTILS.serializeArray($(this.form).find(':input')), false);
                        if (this.ruletype === 'action' && this.module === 'alert') { 
                            var allOptions = this.store[this.ruletype].update_major_incident.options; // update major incident options contains all options including normal incident fields
                            form_json = _.map(form_json, function(field) {
                                var filterField = _.find(allOptions, function(item) {
                                    return item.name === field.name;
                                });
                                if (filterField) {
                                    field = $.extend(field, { field_type: filterField.field_type });
                                    if (filterField.hasOwnProperty('setter')) {
                                        field = $.extend(field, { setter: filterField.setter });
                                    }
                                }
                                return field;
                            });
                        }
                    }
                    var all_subconditions = $('.sub_conditions_rules');
                    if(all_subconditions.length >= 1){
                        var _this = this;
                        var final_subconditions_json = {};

                        for(var x=0; x < all_subconditions.length; x++){
                            var current_subconditions_json = {};
                            var current_subcondition_wrapper = $(all_subconditions[x]);
                            current_subcondition_wrapper.find('.subcondition').each(function(i,e){ 
                                current_subconditions_json[$(e).attr('data-item-id')] = _this.parseBlockForm(WF_UTILS.serializeArray($(e).find(':input')), true);
                            });
                            final_subconditions_json[x] = current_subconditions_json;
                        }

                        var final_subconditions_filters = $.grep(form_json, function(e){
                            // We need to send the subconditions filter data when the specific items is selected in aggregate condition dropdown for PRs or work item fields
                            if (_this.isAggregateCondnModule(e.evaluate_on)) return e.aggregate_condition == WORKFLOW_CONSTANTS.AGGREGATE_CONDITIONS.SPECIFIC_ITEMS; 
                            return (e.name === 'requested_catalog_items' || e.name === 'software_name') && e.operator === 'includes_any' 
                        });

                        for(var y=0; y < final_subconditions_filters.length; y++){
                            final_subconditions_filters[y]['subconditions'] = final_subconditions_json[y];
                        }
                    }
                }
                if(!(this.ruletype === 'expression' || (this.ruletype == 'condition' && cond_elements && cond_elements.match_type === 'exp'))){
                  this.postData(form_json);
                }
            }
            return false;
        },this));
    }

    methods.mouseEvents = function(){
        // hide dropdown when scrolling
        $(this.modal_body).on('scroll.filter',$.proxy(function(){
            $('.filter-input.detached').find('.filter-autosuggest').trigger('blur');
            $('.filter-dropdown, .autocomplete-dropdown, .sub_conditions_dropdown').removeClass('inline-block');
        }, this));

        $(document).on('click.filter , input.filter', '.expandable-redactor .redactor_editor , .expandable-textbox' , function () {
            this.style.height = 'auto';
            $(this).attr('style' , 'height: ' + (this.scrollHeight + 2) + 'px !important;')
        });

        // to prevent multiple hover
        $(document).on('mousemove.filter', $.proxy(function(){
            $('body').css('pointer-events','auto');
        }, this));

        $(document).on('click.filter', '.sub_rules_trigger', $.proxy(function(e){
            e.preventDefault();
            var menu = $(e.target).next();
            menu.removeClass('hide');
            var pos = $(e.target).position();
            if($(e.target).is('.sub_rules_trigger')){
                menu.css({top: pos.top + 25 });
                menu.toggleClass('inline-block');   
                menu.scrollTop(0);
                menu.find('.sub_conditions_search').focus();
            }
        }, this));

        $(document).on('click.filter', '.sub_filter_trigger', $.proxy(function(e){
            e.preventDefault();
            var target = $(e.target);
            var condType = target.closest('.filter-wrapper').find('.controls input[name="evaluate_on"]').attr('value');
            var options = workflowPristineData['conditions'][condType];

            var unSupportedSubConditionOptions = WORKFLOW_CONSTANTS.UNSUPPORTED_OPTIONS_SUB_CONDITION[condType];
            // Hide the option incase if it is not supported in sub condition dropdown
            if (unSupportedSubConditionOptions) {
                options = _.filter(options, function(option) { return !unSupportedSubConditionOptions.includes(option.name) });
            }

            // Setting the subconditions_hash object with the key 'work_item'/'pull_request' based on filter and options of that filter as value
            subconditions_hash.set(condType, options);

            // Reset Main Condition filter error
            var controlsEl = target.closest('.filter-wrapper').find('.controls');
            controlsEl.find('.filter').removeClass('error');
            controlsEl.find('.filter-error').remove();

            FilterMethods.addSubCondition.call(this, target.closest('.sub_filter_trigger'));
        }, this));

        $(document).on('click.filter', '.sub_conditions_dropdown li',$.proxy(function(e){
            e.preventDefault();
            var target = $(e.target);
            if(target.hasClass('disable_sub_condition')) return false;

            $('.sub_conditions_dropdown').removeClass('inline-block');
            $('.sub_conditions_dropdown input').val('').trigger('keyup');

            if(target.is('li') && !subconditions_hash.get(target.attr('name')).length){
                this.service.getSubConditionData(target, FilterMethods.addSubCondition.bind(this), workflow_module);   
            }else{
                FilterMethods.addSubCondition.call(this, target);
            }

            return false;
        }, this));

        $(document).on('mousedown.filter', '.filter-dropdown li', $.proxy(function(e){
            if(!$(e.target).hasClass('multi-input')) {
                e.preventDefault();
            }
        },this));

        $(document).on('select2-selecting', '#event_performed_on, #action_performed_on', $.proxy(function(e){
            if($('.filter').find('.filter-selected.disabled').length >= 1){
                $('#event_performed_on, #action_performed_on').select2('close');
                return false;
            }
        },this));

        // perform event on event handlers
        $(document).on('change.filter', '#event_performed_on, #action_performed_on', $.proxy(function(e){
            var agents = $('.agents');
            var exclude_agents = $('.performer-exclude');
            var target = $(e.target);
            if(target.attr('id') == 'event_performed_on'){
                agents.addClass('hide');
                agents.find('select').removeClass('required').select2('val', []);
                exclude_agents.hide();
                exclude_agents.find('select').removeClass('required').select2('val', []);
                if(target.val() == '1'){
                    agents.removeClass('hide');
                    agents.find('select').addClass('required').select2('val', '--');
                } else if(target.val() == '0') {
                    exclude_agents.show();
                    exclude_agents.find('select').addClass('required').select2('val', '');
                }
                FilterUtils.setPerformerBasedEventFilterOptions(this, target.val());
            }else if(target.attr('id') == 'action_performed_on'){
                this.handleNodeFilterState();

                // When action performed on value is changed, hide the checklist impact info banner
                if(this.ruletype == 'action') {
                    DocGenUtils.showHideChecklistImpactInfoBanner(this.docGenServiceItemsMap, true);
                }
                var targetValue = target.val();
                if(target.find('[value="' + targetValue + '"]').data('custom-view')) {
                    $('.cond-rules').show();
                    $('.rules .filter-wrapper, .rules .custom-wrapper').remove();
                    $('.x_close').trigger('click');
                    this.attachFilter();
                }
                else {
                    $('.cond-rules').show();
                    $('#action-error-label').addClass('hide');
                    $('.rules .filter-wrapper, .rules .custom-wrapper').remove();
                    $('.x_close').trigger('click');
                    this.attachFilter();
                    $('.filter:last .filter-autosuggest').focus();
                    var targetSplit = targetValue.split('_');
                    $('#place-dialog').remove();
                    var _target_module = targetSplit[1] ? targetSplit[targetSplit.length - 1].slice(0, -1) : this.module;
                    if(this.module == "ticket"){
                        this.associated_module = targetValue;
                        if(targetValue == 'associated_successor_tickets'){
                            var placeholderSelection = _target_module = 'associated_predecessor_tickets';
                        }
                    } else if("task" == this.module) {
                        this.associated_module = _target_module = this.module;
                    } else {
                        this.associated_module = _target_module;
                    }
                    $('#workflow-modal').data('module', placeholderSelection || this.associated_module);
                    var _placeholder = JST['workflow/templates/forms/placeholder']({ placeholders: this.placeholders[_target_module] || this.placeholders[this.module], context: this });
                    $('.workflow-modal').prepend(_placeholder);
                }
            }
        },this));

        $(document).on('click.filter','.association_action_performed_on', $.proxy(function(e) {
           var target = $(e.target);
           target.closest('#context-id').find('a').removeClass('active')
           target.addClass('active');
           $('#placeholder-context b').text(target.text().trim());
           var _target_module = target.data('context-value');
           jQuery('#placeholder-context').data('pl-type', _target_module);
           $('.placeholder-list').empty();
           var _placeholder_items = JST['workflow/templates/forms/placeholder_items']({ placeholders: this.placeholders[_target_module] || this.placeholders[this.module] })
           $('.placeholder-list').append(_placeholder_items);
           $('#placeholdersTabs a:first').tab('show');
        }, this));

        $(document).on('click.filter', this.addFilter, $.proxy(function(e){
            e.preventDefault();
            this.attachFilter(e);
            $('.filter:last .filter-autosuggest').focus();

            $('.webhook_static_content, .placeholder-info').removeClass('open');
            $('.x_close').trigger('click');
        },this));

        $(document).on("keyup", ".has-word .select2-input", $.proxy(function(e){
            var ele = $(e.target),
                filter_row =  ele.closest('.filter'),
                value = ele.val();
            if(e.which === this.keys.BACKSPACE) {
                if(ele.data("no-option") && ele.data("no-value")) {
                    ele.closest(".filter-selected").remove();
                    if (this.ruletype == 'condition' && this.isAggregateCondnModule()) {
                        // Clear the 'for' operator, aggregate value and subcondition on click of backspace for "any_of" & "none_of" operators flow
                        this.dom.filter.find('.filter-selected[value="for"]').remove();
                        this.dom.filter.find('.filter-selected[data-type="aggregate_condition"]').remove();
                        this.dom.parent.find('.filter-subconditions').remove();
                    }
                    filter_row.find('.filter-selected[data-type="operator"]').trigger('click');
                }
                ele.data("no-option", filter_row.find(".select2-search-choice").length === 0);
                ele.data("no-value", value.length === 0);
            } else if(e.keyCode === this.keys.ENTER && value !== "" && _.include(filter_row.find(":input.dom-value-input").select2("val"), value)) {
                ele.val("");
            }
        },this));

        $(document).on('click.filter','.filter', $.proxy(function(e){
            $(e.target).find('.filter-input').find('.filter-autosuggest').focus();
        },this));

        $(document).on('mousedown.filter', '.autocomplete-dropdown li', $.proxy(function(e){
            e.preventDefault();
        },this));

        $(document).on('click.filter', '.autocomplete-dropdown li', $.proxy(function(e){
            e.preventDefault();
            var target = $(e.target);
            var filter = target.closest('.filter');
            var dropdown = filter.find('ul');
            var val;

            if(dropdown.hasClass('inline-block')){
                if(_.include(DROPDOWN_BLANK_AUTOCOMPLETE_FIELDS, this.dom.data.name) || (this.dom.data.name == 'user_id' && this.module == 'asset') || (WF_UTILS.isServiceOrIntegration(this.dom.data.name) && (this.module == 'alert' || this.module == 'ticket'))){
                    val = target.attr('id');
                    filter.find('.autocomplete').val(target.text());
                    filter.find('.autocomplete_value').attr('data-real_value', target.text());
                } else if(isMspModule && WORKFLOW_CONSTANTS.MSP.AUTOCOMPLETE_EMAIL_FIELDS.includes(this.dom.data.name)) {
                    var optionTemplate = $(e.currentTarget).find(".custom-templatable-option");
                    val = optionTemplate.attr('data-selected-value');
                    filter.find('.autocomplete').val(val);
                    filter.find('.autocomplete_value').attr('data-real_value', val);

                } else if(['to_emails', 'from_email', 'email', 'user_email'].includes(this.dom.data.name)){
                    val = target.attr('email');
                    filter.find('.autocomplete').val(val);
                    filter.find('.autocomplete_value').attr('data-real_value', val);
                }else if(WF_UTILS.isWaasAssetAutocompleteField(this.dom.data.name)){
                   //NOTE : THIS IS HERE VALUE WILL BE SET CONDITION FIELD ON EDITING CONDITION
                    val = target.attr('id');
                    filter.find('.autocomplete').val(target.text());
                    filter.find('.autocomplete_value').attr('data-real_value', target.text());
                    filter.find('.autocomplete_value').attr('value', val);

                }
                filter.find('.filter-selected .autocomplete_value').val(val);
                dropdown.removeClass('inline-block');
            }
            
            return false;
        }, this));

        // Condition row item deletion handler - minus icon click
        $(document).on('click.filter', this.filter_delete, $.proxy(function(e){
            var target = $(e.target);
            var sub_condition_child = target.closest('.sub-condition');
            var sub_condition_parent = target.closest('.subcondition'),
            currentEmailRule = $(target).siblings('.workflow-email');

            if(target.parent().find('.filter-selected.disabled').length >= 1){
                return false;
            }

            target.parents('.control-group').find('.special-fields').remove();
            // reset to empty filter when filter count is one
            if(target.parents('.rules').find('.filter-wrapper').not('.sub-condition').length == 1 && !sub_condition_child.is('.sub-condition')){
                $('.x_close').trigger('click');
                var obj = { ruletype: this.ruletype, module: this.module };
                if(this.ruletype == 'condition'){
                    // obj['options'] = this.store[this.ruletype][this.module]['options'];
                    obj['options'] = this.store.multilevel_conditions;

                }else if(this.ruletype == 'action'){
                    obj['options'] = this.store[this.ruletype][$('#action_performed_on').val()]['options'];
                }else if(this.ruletype === 'orchestration'){
                    obj['options'] = this.store['orchestration'][this.module]['options']
                }else{
                    
                    // DELETE: remove created event if already present in filters
                    var options = $.extend([], this.store[this.ruletype]['options']);
                    if(this.ruletype == 'event' && this.itil_modules.indexOf(this.module) >= 0 && this.wf_node_id == 1 && $('.filter-selected[value="itil_action"]:visible').length == 1){
                        options.splice(0,1);
                    }
                    obj['options'] = options
                }

                // Remove the only condition row
                var parent = $(e.target).parents('.filter-wrapper');
                parent.find('.controls, .sub_conditions').remove();

                this.toggleRuleNote(null, parent, false);

                // Render options list
                var template = $(JST[this.templatepath['rule']](obj));
                parent.append(template);
                setTimeout(function(){ template.find('.filter-autosuggest').focus() }, 100);

            }else{
                if(sub_condition_child.length == 1){
                    if(sub_condition_parent.find('.sub-condition').length > 1){
                        sub_condition_child.remove();
                        sub_condition_parent.find('.sub-condition:first .icon-minus .and').remove();
                    }else{
                        sub_condition_parent.remove();
                    }
                }else{
                    if (window.approvalMailGroupEnabled) {
                        var uniqueFilter = target.attr('data-unique-filter');
                        if (uniqueFilter && this.ruletype === 'action') {
                            jQuery('.disabled[name="' + uniqueFilter + '"]').removeClass('disabled');
                            if (uniqueFilter === 'request_for_approval') {
                                destroyApprovalMailGroupWrapper.bind(this)();
                            } else {
                                this.store.action[this.module].hash.get(uniqueFilter).disabled = false;
                            }
                            var parent = target.closest('.rules').find('> .filter-wrapper');

                            // reset to empty filter when filter count is one
                            if (parent.length === 1) {
                                var obj = {
                                    ruletype: this.ruletype,
                                    module: this.module,
                                    options: this.store.action[this.module].options
                                };
                                var template = jQuery(JST[this.templatepath['rule']](obj));
                                parent.html(template);
                                setTimeout(function() {
                                    template.find('.filter-autosuggest').focus();
                                });
                                return;
                            }
                        } else if (target.attr('data-filter') === 'send-approval-mail-group') {
                            var approvalGroupRemoveBtn = jQuery('[data-filter="send-approval-mail-group"]');
                            if (approvalGroupRemoveBtn.length <= 2) {
                                if (approvalGroupRemoveBtn.length === 2) {
                                    approvalGroupRemoveBtn.addClass('disabled');
                                }
                            }
                            if (approvalGroupRemoveBtn.length <= window.approvalMailGroupLimit) {
                                jQuery('#add-approval-group').removeClass('hide');
                            }
                        }
                    }
                    target.closest('.filter-wrapper').remove();
                }
            }

            if (this.shouldCheckApprovalConflictActions()) {
                var filteredRemoved = target.siblings('.cond-rule-filter').find('.filter-selected').attr('value');
                if (filteredRemoved === 'approval_status' || filteredRemoved === 'request_for_approval') {
                    this.handleApprovalConflictActions();
                }
            }

            if(this.is_new_node){ this.setLabel() }
            if(!jQuery('#workflow-modal').hasClass('has-custom-label'))
                this.setLabel();

            $('.webhook_static_content, .placeholder-info').removeClass('open');
            $(this.addFilter).removeClass("custom_disabled");
            if(currentEmailRule && currentEmailRule.data('id')) {
                $('.select2-results[data-parent-id="' + currentEmailRule.data('id') + '"]').parent().remove();
                jQuery('#select2-drop-mask').addClass('select2-drop-mask').css('display', 'none');
            }
            $('.x_close').trigger('click');
            // During condition removal, check if 'Generate and send document for' condition is removed, so we need to show/hide the respective condition impact info banner
            DocGenUtils.showHideChecklistImpactInfoBanner(this.docGenServiceItemsMap);
        },this));

        $(document).on('click.filter','.close-pill', $.proxy(function(e){
            FilterMethods.setCurrentTargetElements.call(this, e);
            this.dom.asi_parent.removeClass('prevent');
            var selected = this.dom.target.parent();
            var parent_wrapper = this.dom.filter.closest('.filter-wrapper');
            $('.sub_conditions_dropdown').removeClass('inline-block');

            if(this.dom.data.domtype === 'multiple_select_subconditions' || this.dom.data.domtype === 'autocomplete_multiple_select_subconditions'){
                parent_wrapper.find('.sub_conditions_dropdown').find('li[name="'+selected.attr('value')+'"]').remove();    
            }

            if(this.dom.data.domtype == 'dependent_multiselect'){
                var cab_approval = this.dom.parent.find('.itil_send_approval_mail');
                cab_approval.find('.cab_agents_wrap').empty();
                cab_approval.find('.approved_by_cab').addClass('hide').find('.cab_approval_choice_select').removeAttr('name');
                selected.remove();
                this.postPopulate(this.dom.dropdown, selected.attr('data-type'), this.dom.data, selected);
                this.dom.dropdown_parent.find('ul li').not('.hide, .avoid').first().addClass('hover');
                FilterMethods.reCalculateDropdownPos.call(this);
            }

            // multiple items are present
            if((parent_wrapper.find('.filter-subconditions').length == 1) && selected.data('type') == 'value'){
                parent_wrapper.find('.sub_conditions_rules').find('.subcondition[data-id="'+ selected.attr('value') +'"]').remove();
                parent_wrapper.find('.sub_conditions_dropdown').find('li[name="'+ selected.attr('value') +'"]').remove();
            }

            // only one item is present
            if($(e.target).is('.close-pill') && ($(e.target).closest('.filter').find('.filter-selected[data-type="value"]').length == 1)){
                parent_wrapper.find('.filter-subconditions').remove();
            }

            selected.remove();
            this.dom.dropdown.find('li[name="'+ selected.attr('value') +'"]').removeClass('hide');
            this.postPopulate(this.dom.dropdown, 'value', this.dom.data);
            // this.dom.asi.focus();
            
            this.enableOrDisableResponderGroupInputField('enable');
        },this));

        $(document).on('click.filter', '.filter-selected', $.proxy(function(e){
            FilterMethods.setCurrentTargetElements.call(this, e);
            var target = $(e.target),
                empty_operator = this.dom.target.attr('data-type') == 'value' && this.empty_condition_options.indexOf(this.dom.target.attr('value')) !== -1,
                currentEmailRule = target.parent().siblings('.workflow-email');

            if(currentEmailRule && currentEmailRule.data('id')) {
                $('.select2-results[data-parent-id="' + currentEmailRule.data('id') + '"]').parent().css('display', 'none');
                jQuery('#select2-drop-mask').addClass('select2-drop-mask').css('display', 'none');
            }
            if(target.is('.filter-selected[data-type="name"]') && target.hasClass('disabled')){
                return false;
            }
            if(this.dom.data == false ||
                ((['multiple_select_subconditions', 'autocomplete_multiple_select_subconditions'].includes(this.dom.data.domtype)) && this.dom.target.is('.filter-selected[data-type="value"]')) ||
                ((this.dom.data.domtype == 'autocomplete_multiple_select' || this.dom.data.domtype == 'multiple_select') && this.dom.target.is('.filter-selected[data-type="value"]') && !((this.dom.data.name ==='tag_names' || this.dom.data.name ==='alert_tags' || WF_UTILS.isServiceOrIntegration(this.dom.data.name) || this.dom.data.name ==='department_names' || this.dom.data.name === 'associated_asset_ids' || this.dom.data.name === 'impacted_service_ids' || D42WorkflowUtils.isAssociatedAssetAutocompleteField(this.dom.data.name) || (WORKFLOW_CONSTANTS.LOOKUP_FIELD_TYPES.include(this.dom.data.field_type) ) || (this.dom.data.operatortype == 'reader' && this.dom.data.field_type == 'custom_lookup_bigint') ) && empty_operator)) ||
                this.dom.target.hasClass('close-pill') || this.dom.target.hasClass('ficon-date') || 
                this.dom.target.parent().hasClass('filter-dom') || $(e.target).is('.filter-dom'))
                { return false; }

            var scrollable_height = $(this.modal_body)[0].scrollHeight - $(this.modal_body).height();
            var scroll_top = $(this.modal_body).scrollTop();

            if(scroll_top == scrollable_height){
                $(this.modal_body).scrollTop(scroll_top - 50);
                setTimeout(FilterMethods.openSelectedFilter.bind(this), 100);
                return false;
            }

            FilterMethods.openSelectedFilter.call(this);
        },this));

        // prevent dropdown hide
        $(document).on('click.filter', $.proxy(function(e){
            var target = $(e.target);

            if(!target.is('.sub_rules_trigger') && !target.is('.sub_conditions_search')){
                $('.sub_conditions_dropdown').removeClass('inline-block');
            }

            if(!target.is('.autocomplete-li')){
                $('.autocomplete-dropdown').removeClass('inline-block');
            }

            if(target.parent().is('a#add') || target.is('.filter-autosuggest') || target.is('.filter-selected') || target.is('.filter') || target.parent().is('.condn-group-selection') || target.parents('.ph-item').is('.ph-item') || target.parents().is('.placeholder-list') || target.parent().is('#place-dialog')){
                return false; 
            }            
            $('.filter-dropdown').removeClass('inline-block');
        },this));

        $(document).on('click.filter', '.filter-dropdown li.multilevel-nav', function(event){
            event.stopPropagation();
            if($(this).hasClass('multilevel-nav')){
                $(this).closest('.cond-rule-filter').trigger('alter-rule.filter');
            }
        });

        $(document).on('click.filter', '.filter-dropdown .pill-parser', function(event){
            event.preventDefault();
            event.stopPropagation();

        });

        $(document).on('click.filter', '.filter-dropdown li .avoid-item, .orchestration .install-app', function(event){
            event.preventDefault();
            event.stopPropagation();
            var elm = $(this),
                extension_id = elm.attr('extension_id'),
                category_id = elm.attr('category_id');

            if(extension_id)
                openMKPAppModal(extension_id, category_id);
        });

        $(document).on('alter-rule.filter', '.cond-rule-filter', $.proxy(function(e){
            if ($('li.multilevel-nav.hover').hasClass('multilevel-nav')){
                var target = $('.cond-rule-filter.active');
                var filter = target.find('.filter-selected[data-type="name"]:visible');
                var type = filter.attr('parent_key');
                var parent = target.parents('.control-group');
                
                var obj = {
                    id: this.id,
                    ruletype: this.ruletype,
                    options: this.store.multilevel_conditions,
                    module: type,
                    evaluate_on: type
                };
                
                var template = JST[this.templatepath['rule']](obj);
                // Check this
                target.find('.filter-dropdown').removeClass('inline-block');
                $('.twipsy.above').remove();
                parent.find('.controls, .filter-subconditions').remove();
                parent.append(template);
                setTimeout(function(){ parent.find('.filter-autosuggest').focus(); }, 100);
            }
        },this));

        $(document).on('click.filter', '.filter-dropdown li.multilevel', $.proxy(function(e){
            e.stopPropagation();
            var multilevel = true,
                $el = jQuery(e.currentTarget),
                fieldName = $el.attr("name"),
                nodeID = $el.data('node_id'),
                $parentEl = $el.closest('ul'),
                type = $el.data('field_type'),
                ruleType = this.ruletype;

            if(fieldName == 'sr_fields') {
                return false;
            }
            if(ruleType === 'condition') {
                 if (type && WF_UTILS.isPrefixedNode(type)) {
                    var domtype = this.dom.filter.find('.filter-selected[data-type="name"]').attr('domtype');
                    var options = $.inArray(domtype, ['custom_date', 'custom_date_time', 'date', 'date_time']) != -1 ? this.store.multilevel_conditions_date : this.store.multilevel_conditions;

                    var opt = _.find(options, function(field) {
                        return field.node_id && field.node_id == nodeID
                    });
                    // for constructing window with orch, reader, parser choices for condition node
                    FilterMethods.constructNestedWindow(opt.choices, $parentEl, $el, opt.label, nodeID, type, ruleType);
                } else {
                    var options, domtype = this.dom.filter.find('.filter-selected[data-type="name"]').attr('domtype');
                    if ($.inArray(domtype, ['custom_date', 'custom_date_time', 'date', 'date_time']) != -1) {
                        var field = _.find(this.store.multilevel_conditions_date, function(itr) { return itr.name == fieldName});
                        options = field && field.choices && field.choices.options;
                    }
                    if (!options) {
                        if (type === 'input') {
                            options = _.find(this.store.multilevel_conditions, function(field) {
                                return field.node_id && field.node_id == nodeID
                            }).choices;
                        } else {
                            options = this.store[ruleType][fieldName] && this.store[ruleType][fieldName]["options"];
                        }
                    }
                    if (fieldName == 'select_date') {
                        var id = this.dom.data.name.concat('_').concat(Math.floor(Math.random()*10000));
                        this.dom.dropdown.closest('.filter-input').before(JST[this.templatepath['elements']]({ type: 'filter-'.concat(domtype), field_type: domtype, domtype: domtype, id: id}));
                    } else {
                        if (window.isSubflow && type === 'input') {
                            FilterMethods.constructNestedWindow(options, $parentEl, $el, '', nodeID, type, ruleType);
                        } else {
                            FilterMethods.constructNestedWindow(options, $parentEl, $el);
                        }
                    }
                }
            } 
            // If ruletype is action, construct multilevel pills for reader and orch dropdown items
            if(ruleType === 'action') {
                var dropdown_obj = _.find(workflowModal.store.multilevel_conditions, function(item){ return item.id == fieldName; }),
                    chList = [],
                    selectedOption = _.find(this.dom.data.choices, function(item) { return item[0] == fieldName });

                // Filter Reader fields based on Action RHS field types
                if(dropdown_obj == undefined && fieldName != 'sr_fields'){
                    // handling for ticket lookup fields pill component
                    if(selectedOption && selectedOption[4] && (selectedOption[4] == 'ticket_fields' || selectedOption[4] == 'change_fields') && _.include(['set_requester', 'set_request_for', 'send_approval_mail', 'add_a_cc', 'share_ticket_with', 'responder_id', 'add_watcher', 'owner_id'], this.dom.data.name)){
                        chList = selectedOption[3];
                        FilterMethods.constructNestedWindow(chList, $parentEl, $el, 'lookup_data', '', 'ticket_data', ruleType)
                      } else if (this.dom.data.domtype === 'date') {
                        var field = _.find(this.store.multilevel_conditions_date, function(itr) { return itr.name == fieldName});
                        FilterMethods.constructNestedWindow(field.choices.options, $parentEl, $el, fieldName, fieldName, type, ruleType);
                      } else {
                        var $inputEl = $el.closest('.filter').find('.filter-selected[parent_key="custom-multi-input"]');
                        // If the input element in user entered text/number, then set it inside the input in dropdown
                        var val = $inputEl && !$inputEl.attr('multilevel_key') && $inputEl.text() || '';
                        var domType = this.dom.data.domtype;
                        if(fieldName == 'external_emails' && this.dom.data.name == 'add_a_cc'){
                            domType = 'text';
                        }
                        FilterMethods.constructCustomInputDropdown.call(this, domType, $parentEl, $el, val);
                      }
                } else {
                    if (_.include(['reader', 'subflow', 'input'], dropdown_obj.type)) {
                        if (this.dom.filter.find('.filter-selected[data-type="name"]').attr('domtype') == 'date') {
                            chList = _.filter(dropdown_obj.choices, function(item) { return item.domtype == 'date' || item.domtype == 'date_time' });
                        } else {
                            chList = selectedOption[3];
                        }
                    } else {
                        chList = dropdown_obj.choices;
                    }
                    FilterMethods.constructNestedWindow(chList, $parentEl, $el, dropdown_obj.id, dropdown_obj.node_id, dropdown_obj.type, ruleType);
                }
            }
        },this));

        $(document).on('click.filter', '.filter-dropdown li.pill-nav', $.proxy(function(e){
            e.stopPropagation();
            var $el = jQuery(e.currentTarget),
                $parent = $el.closest('.filter-dropdown'),
                placeholderDialog = $("#place-dialog");
            if (placeholderDialog.hasClass('open')){
                $("#place-dialog").find('.x_close').trigger('click');
            }
            $el.closest('ul.pill-list').remove();
            $parent.find('ul').show();
        }, this));

        $(document).on('click.filter', '.filter-dropdown li.pill-input', $.proxy(function(e){
            e.stopPropagation();
            $(e.currentTarget).find(".multi-input").focus();
        }, this));

        $(document).on('click.filter', '.filter-dropdown li.pill-submit', $.proxy(function(e){
            e.stopPropagation();
            var $el = $(e.currentTarget).closest('.pill-list').find('.pill-input input, .pill-input textarea'),
                value = unescapeHtml(DOMPurify.sanitize($el.val().trim().replace(/"/g,''), { ALLOWED_TAGS: [] })).replace(/"/g, '\''),
                type = $el.attr('data-type'),
                parentID = $el.data('parent-key'),
                nodeID = $el.data('parent-value'),
                key = $el.attr('custom-type'),
                multilevel =  $el.hasClass('multilevel'),
                multilevel_opt = $el.hasClass('multilevel-opt');
            var $parentEl = $(e.currentTarget).closest('.filter').find('.filter-selected[parent_key="custom-multi-input"]'),
                placeholderDialog = $("#place-dialog");
            var dom = this.dom;
            var domAsiParent = dom.asi_parent;
            var domData = dom.data;
            var domDataFieldType = domData.field_type;

            if (placeholderDialog.hasClass('open')){
                $("#place-dialog").find('.x_close').trigger('click');
            }
            if (domDataFieldType !== undefined){
                $el.closest('.controls').find('.custom_field_type').attr('name', 'field_type').val(domDataFieldType);
            }
            if(!value) {
                if(!$el.closest('.pill-input').find('label').length) {
                    var error_text = $el.attr('type') == 'number' ? translate('enter_valid_number') : translate('required_message');
                    $el.addClass('error');
                    $el.closest('.pill-input').append('<label class="error">'+ error_text +'</label>');
                }
            } else {
                $el.removeClass('error');
                $el.closest('.pill-input').remove('label');
                if($parentEl.length) {
                   var $input = $parentEl.find('input[name="value"]').val(value);
                    $parentEl.remove();
                }
                domAsiParent.before(JST[this.templatepath['dropdown_options']]({ 
                    context: this,
                    ruletype: this.ruletype, 
                    type: type, 
                    value: value, 
                    text: value,
                    data: domData, 
                    dom_data: dom,
                    domtype: domData.domtype, 
                    tail: dom.filter.find('.filter-selected:last').data('type') || '', 
                    multilevel_type: false,
                    key: key, 
                    parentID: '', 
                    nodeID: '',
                    sr_field_type: undefined,
                    isSubConditionDisabled: false
                }));
                domAsiParent.prev().attr('data-type', 'value');
                this.postPopulate(dom.dropdown, type, domData);
                dom.asi.val('');
                $el.closest('.pill-list').remove();
                FilterMethods.reCalculateDropdownPos.call(this);
                // add_a_cc is multi select and for text placeholder, it can be added multiple times, so prevent class should not be added
                if(domData.name != 'add_a_cc'){
                    domAsiParent.addClass('prevent');
                } else {
                    if(dom.filter.find('input[name="external_emails"]').length == 1){
                        domAsiParent.find('li[name="external_emails"]').remove();
                    }
                    domAsiParent.find('.filter-dropdown ul').first().show();
                }

                // if the filter is add_a_cc, then remove the existing external_emails item if an email is already added

                this.setLabel();
                return;
            }
            
        }, this));

        $(document).on('click.filter', '.filter-dropdown li.pill, .filter-dropdown li.multilevel-select-date, .filter-dropdown li:not(.multilevel, .pill-nav, .pill-input, .pill-submit, .avoid-item, .serviceItemLookup)', $.proxy(function(e){
            // request_for_approval duplicate handling
            if (window.approvalMailGroupEnabled) {
                if (e.target.getAttribute('name') === 'request_for_approval') {
                    if (this.getApprovalGroupFilter().meta.filter.disabled) {
                        return false;
                    } else if (jQuery('.filter-selected[value="request_for_approval"]').length) {
                        return false;
                    }
                }
            }

            FilterMethods.setCurrentTargetElements.call(this, e);
            FilterMethods.reCalculateDropdownPos.call(this);
            var value = this.dom.target.attr('name'),
                type = this.dom.dropdown.attr('data-type'),
                parentID = this.dom.target.data('parent-key'),
                nodeID = this.dom.target.data('parent-value'),
                key = this.dom.target.attr('type'),
                multilevel =  this.dom.target.hasClass('multilevel'),
                multilevel_opt = this.dom.target.hasClass('multilevel-opt'),
                isSubConditionDisabled = this.dom.target.hasClass('disable_sub_cond'),
                fieldType = this.dom.data && this.dom.data.field_type;

            if((value == '-1' && fieldType != 'custom_dropdown') || value == window.WORKFLOW_FILTER.NO_SELECTION_TEXTS[0]) return false;
            $('.webhook_static_content, .placeholder-info').removeClass('open');
            $('.x_close').trigger('click');
            // insert selected option and remove item next to the current selected/remove forms which are present outside filter
            if(this.dom.asi_parent.length != 0 && !multilevel){
                this.dom.asi_parent.removeClass('detached').nextAll('.filter-selected').remove();
                
                if((['user_id', 'associated_asset_ids', 'impacted_service_ids'].includes(this.dom.data.name) || WF_UTILS.isServiceOrIntegration(this.dom.data.name)|| D42WorkflowUtils.isAssociatedAssetAutocompleteField(this.dom.data.name)) && type === 'value'){
                    value = this.dom.target.attr('id');
                }
                if(this.dom.data.name == 'send_approval_mail'){
                    type = 'req_search';
                }else if ((['tag_names', 'alert_tags', 'software_name', 'contract', 'impacted_service_ids', 'associated_asset_ids','asset' ].includes(this.dom.data.name) || WF_UTILS.isServiceOrIntegration(this.dom.data.name) ||  WORKFLOW_CONSTANTS.LOOKUP_FIELD_TYPES.include(this.dom.data.field_type) || WF_UTILS.isWaasAssetAutocompleteField(this.dom.data.name) || D42WorkflowUtils.isAssociatedAssetAutocompleteField(this.dom.data.name)) && type === '') {
                    type = 'value';
                }
                
                if(window.isWaasBasedAssetWorkflow && (WF_UTILS.isWaasAssetAutocompleteField(this.dom.data.name) || this.dom.data.name === 'department_id' || this.dom.data.name === 'user_id') && type === 'value'){
                    //NOTE : ACCESSNG ID VALUE FOR D42 FIELDS
                    value = this.dom.target.attr('id');
                 }
                var multilevel_key = this.dom.target.attr('multilevel_key');
                this.dom.multilevel_key = (multilevel_key === undefined) ? '' : multilevel_key.trim();
                // Send additional params to identify the reader/mulltilevel keys
                var field_type = this.dom.target.attr('domtype') || this.dom.data.domtype
                var text;
                if (WF_UTILS.getFieldType(nodeID) == 'parser') {
                    text = this.dom.target.attr('data-path');
                } else if ($.inArray(value, workflowPristineData.op_types.date.relative_values) != -1) {
                    text = this.dom.target.text().split("'x'")[0];
                } else if ($(e.currentTarget).find('.custom-templatable-option').length > 0) {
                    // if the option has custom template, read the value and text to be show in selected options
                    var optionTemplate = $(e.currentTarget).find('.custom-templatable-option');
                    text = optionTemplate.attr('data-selected-text');
                    value = optionTemplate.attr('data-selected-value');
                } else {
                    text = this.dom.target.text();
                }

                // Need to change the field type to 'text'- so that when the work item is selected, we always have the domtype text for operator field which is a default behaviour
                if(this.isAggregateCondnModule() && this.ruletype == 'condition' && type == 'operator') {
                    field_type = 'text';
                }
                
                if(["set_requester", "set_request_for"].includes(this.dom.target.attr('name'))){
                    field_type = 'dropdown';
                }

                if (this.ruletype === 'action' && this.dom.data.name === 'generate_document') {
                    this.docGenServiceItemsMap[value] = this.dom.target.data('docGenServiceItem');
                    this.lastAddedDocGenServiceItemId = value;
                }

               this.dom.asi_parent.before(JST[this.templatepath['dropdown_options']]({
                        context: this,
                        ruletype: this.ruletype,
                        type: type,
                        value: value,
                        text: text,
                        data: this.dom.data,
                        domtype: field_type,
                        dom_data: this.dom,
                        tail: this.dom.filter.find('.filter-selected:last').data('type') || '',
                        multilevel_type: multilevel_opt,
                        key: key,
                        parentID: (parentID || this.dom.multilevel_key),
                        nodeID: nodeID,
                        sr_field_type: this.dom.target.attr('sr_field_type'),
                        isSubConditionDisabled
                }));
                if(this.dom.data.name == 'send_approval_mail'){
                    type = 'value'
                }

                // clears the attr data-searchValue that is set in searchDropdownOptions method
                this.dom.dropdown.parent().attr('data-searchValue', null);

                var get_forms = this.dom.filter.closest('.controls').find('.filter-form');
                if(get_forms.length){
                    get_forms.remove();
                    if(this.ruletype === 'orchestration'){
                        $('#test-app-action, #test-app-preview').remove();
                    }
                }

                if(this.dom.dropdown.attr('data-type') == 'name'){
                    this.dom.filter.closest('.controls').find('.filter-form').remove();

                    var approvalGroupsContainer = this.dom.filter.closest('.controls').find('.approval-groups-container');
                    if (approvalGroupsContainer.length) {
                        destroyApprovalMailGroupWrapper.bind(this)();
                        approvalGroupsContainer.remove();
                    }

                    if(this.dom.data.name == 'send_approval_mail'){
                        this.dom.parent.find('.itil_send_approval_mail,.send_approval_mail').remove();
                    }
                }

                if (this.dom.filter.parent().find('.filter-info').length > 0 && ['update_ticket_due_by', 'planned_start_date', 'planned_end_date', 'planned_effort'].indexOf(this.dom.data.name) == -1) {
                    this.dom.filter.parent().find('.filter-info').remove();
                }

                if (this.dom.filter.parent().find('.date-condition-info').length > 0 && this.dom.filter.find('.filter-selected').length == 1) {
                    this.dom.filter.parent().find('.date-condition-info').remove();
                }

                if (this.ruletype == 'condition' && this.dom.filter.find('.filter-selected').length == 1 && ["date", "date_time", "custom_date"].includes(this.dom.target.attr('domType'))){
                    if (window.isWFTimezoneUIRepresentationEnabled) {
                        this.dom.filter.parent().append("<label class='date-condition-info'>" + I18n.t('js_translations.filter_component.placeholders.date_field_info') + "</label>");
                    } else if (['planned_start_date', 'planned_end_date'].indexOf(value) != -1) {
                        this.dom.filter.parent().append("<label class='filter-info'>" + I18n.t('js_translations.filter_component.placeholders.set_' + value + '_info') + "</label>");
                    }
                }

                if (this.dom.filter.find('.filter-selected').length == 1 && ['update_ticket_due_by', 'planned_effort'].indexOf(value) != -1) {
                    var translation_key = value == 'update_ticket_due_by' ? 'due_date' : value;
                    this.dom.filter.parent().append("<label class='filter-info'>" + I18n.t('js_translations.filter_component.placeholders.set_' + translation_key + '_info') + "</label>");
                }

                if (this.ruletype == 'action' && this.dom.filter.find('.filter-selected').length == 1 && ['planned_start_date', 'planned_end_date'].indexOf(value) != -1) {
                    this.dom.filter.parent().append("<label class='filter-info'>" + I18n.t('js_translations.filter_component.placeholders.set_' + value + '_info') + "</label>");
                }

                if (['name', 'operator'].includes(type) && ['multiple_select_subconditions', 'single_select_subconditions', 'autocomplete_multiple_select_subconditions'].includes(this.dom.data.domtype)) {
                    this.dom.parent.find('.filter-subconditions').remove();
                }
                FilterMethods.setCurrentTargetElements.call(this, e);

                // remove 'install non-installed app alert' on change
                if (this.ruletype === 'orchestration' && type == 'name') {
                    var appInstallationRequiredAlert = $(e.target).closest(this.form).find('.alert-install');
                    if (appInstallationRequiredAlert.length){
                        appInstallationRequiredAlert.remove();
                    }
                }
            }
            // Hack to add domtype to the Reader 
            if(this.dom.data.operatortype == 'reader' && !this.dom.data.is_enhanced_reader_field) {
                this.dom.data.domtype = 'text'
            }

            type = FilterMethods.handleNodeType.call(this, value, type);
            var isMultiSelectSubCond = this.dom.data.domtype === 'multiple_select_subconditions';
            var isAutoCompleteMultiSelectSubCond = this.dom.data.domtype === 'autocomplete_multiple_select_subconditions';
            if (isMultiSelectSubCond || (isAutoCompleteMultiSelectSubCond && !['software_name', 'includes_any', 'does_not_include'].includes(value))) {
                // template which has dropdown to add sub-conditions
                if(this.dom.tail == 'value' && this.dom.parent.find('.filter-subconditions').length == 0){
                    this.dom.parent.find('.controls input[value="end"]').after($(JST[this.templatepath['elements']]({ type: this.dom.data.domtype, context: this })));
                }

                // add options to the sub-condition dropdown once a service item is selected
                if(type == 'value' && $(e.target).attr('name') != 'includes_any'){
                    var $dropdownEle = $(e.target)
                    var $subCondDropdowncont = this.dom.parent.find('.filter-subconditions ul.sub_conditions_dropdown');
                    if($(e.target).hasClass('disable_sub_cond')){
                        var $disableCondTxt = $('<span></span>').text(translate('non_sass_user_app')).attr('class', 'disable_sub_condition_text');
                        $subCondDropdowncont.append($dropdownEle.attr('class', 'disable_sub_condition').clone().append($disableCondTxt));
                    }else{
                        $subCondDropdowncont.append($dropdownEle.attr('class', '').clone());
                    }
                }

                // send type as reset once all the options are selected
                if(this.dom.data.choices.length == this.dom.dropdown.closest('.controls').find('.filter-selected[data-type="value"]').length){
                    type = 'reset';
                }
            }

            // Add/remove the Add Filter button based on aggregation condition
            if (this.dom.tail == 'aggregate_condition') {
                var parent = $(e.target).closest('.filter-wrapper');
                var aggValue = parent.find('.filter-selected[data-type="aggregate_condition"]').attr('value');
                
                // Show Add Filter button if SPECIFIC_ITEMS is choosed in aggregate condition dropdown
                if (aggValue == WORKFLOW_CONSTANTS.AGGREGATE_CONDITIONS.SPECIFIC_ITEMS && this.dom.parent.find('.filter-subconditions').length == 0) {
                    var condType = parent.find('.controls input[name="evaluate_on"]').attr('value');
                    this.dom.parent.find('.controls').after($(JST[this.templatepath['elements']]({ type: 'single_select_subconditions', context: this, evaluate_on: condType })));
                }

                // Remove Add Filter button if selected aggregate condition is other than SPECIFIC_ITEMS
                if (aggValue != WORKFLOW_CONSTANTS.AGGREGATE_CONDITIONS.SPECIFIC_ITEMS) {
                    this.dom.parent.find('.filter-subconditions').remove();
                }
            }

            if(this.dom.data.domtype == 'multiple_select'){
                // send type as reset once all the options are selected
                if (this.dom.data.name != 'associated_journey'
                    && this.dom.data.choices.length == this.dom.dropdown.closest('.controls').find('.filter-selected[data-type="value"]').length 
                    && this.autocompleteOptions.indexOf(this.dom.data.name) == -1
            ){
                    if(_.include(['set_requester', 'set_request_for', 'send_approval_mail', 'add_a_cc'], this.dom.data.name) || _.include(['custom_lookup_bigint', 'custom_multi_lookup', 'custom_lookup'], this.dom.data.field_type) && _.include(['ticket', 'change', 'task', 'alert'], this.module)){
                        var translateString = this.dom.data.name == 'add_a_cc' ? (isMspModule ? 'msp_type_to_search_send_email_ticket_v2' : 'type_to_search_send_email_ticket_v2') : 'type_to_search_users';
                        this.dom.dropdown.parent().find('ul').append(WF_UTILS.mutedSearchItem(translate(translateString)));
                    }
                    else {
                        type = 'reset';
                    }
                } else if(
                        this.dom.data.name == 'associated_journey'
                        && this.getNestedArray(this.dom.data.choices).length == this.dom.dropdown.closest('.controls').find('.filter-selected[data-type="value"]').length
                        && this.autocompleteOptions.indexOf(this.dom.data.name) == -1
                    ){
                        type = 'reset';
                    }
            }

            if(this.dom.data.domtype == 'dependent_multiselect'){
                var approval_section_dom;
                if(type == 'value'){
                    if(this.dom.parent.find('.itil_send_approval_mail').length == 0){
                        approval_section_dom = $(JST[this.templatepath['elements']]({ type: 'itil_send_approval_mail', context: this }).trim());
                        this.dom.parent.find('.end').before(approval_section_dom);
                        this.dom.parent.find('.cab_approval_choice_select').select2({minimumResultsForSearch: 10});
                    }
                }
                this.handleCABApproval(this.dom.parent.find('.cond-rule-filter'), this.dom.parent.find('.itil_send_approval_mail'), this.dom.data.nested_choices[value]);

                if (this.dom.data.nested_choices[value]) {
                    var cab_list = this.getCabList(this.dom.parent.find('.cond-rule-filter'),this.dom.data);
                    this.handleCABApproval(this.dom.parent.find('.cond-rule-filter'), this.dom.parent.find('.itil_send_approval_mail'), cab_list);
                }
            }

            if(type == 'reset'){
                this.dom.asi.parent().addClass('prevent');
                this.dom.dropdown.find('li').remove();
                if(this.ruletype === 'orchestration'){
                    contextNodeService.renderOrcPayloadSection.call(this, {
                        appName: this.dom.data.name,
                        action: value,
                        endEl: this.dom.dropdown.closest('.filter-input').closest('.controls').find('.end')
                    });
                }
            }

            this.showOnboardingInfo(this.dom.data.name, this.dom.parent.find('.end'));
            this.toggleRuleNote(this.dom.data.name);

            this.postPopulate(this.dom.dropdown, type, this.dom.data);

            // Workitem/Pull Request Filter - Add 'for' operator to the filter and choose the first item from aggregate dropdown options
            var forOperatorDom = this.dom.filter.find('.filter-selected[value="for"]');
            if (this.ruletype == 'condition' && this.isAggregateCondnModule() && type == 'aggregate_condition' && !forOperatorDom.length) {
                var forOperatorEl = $('<div class="filter-selected pointer-events-none" data-type="operator" value="for" >' + workflowPristineData.op_list['for'] + '</div>');
                this.dom.asi_parent.before(forOperatorEl);
                this.dom.dropdown_parent.find('li:first').click();
            }

            if(type == 'from' || type == 'to' || type == 'operator' || (this.ruletype == 'event' && this.dom.data.name == 'requested_item_field')){
                var list_item = this.dom.dropdown_parent.find('ul').find('li');
                if(list_item.length == 1){
                    list_item.trigger('click');
                }
            }

            this.dom.asi.val('');
            FilterMethods.reCalculateDropdownPos.call(this);
            if(this.dom.data.name == 'send_approval_mail' && type == 'req_search'){
                this.dom.asi.trigger('blur').trigger('focus');
            }
            this.dom.dropdown_parent.find('ul li').not('.hide, .avoid').first().addClass('hover');
            if(this.ruletype == 'condition' && this.empty_condition_options.indexOf(value) != -1){
                // Incase of empty condition options - we need to remove the filter text element from the dom for workitem filter
                // And update the data-type for operator field with data-type 'value'
                if (this.isAggregateCondnModule()) {
                    this.dom.filter.find('.filter-selected.filter-text[data-type="value"]').remove();
                    this.dom.filter.find('.filter-selected[data-type="operator"]').first().attr('data-type', 'value');
                } else {
                    this.dom.asi_parent.prev().remove();
                    this.dom.asi_parent.prev().attr('data-type', 'value');
                }
                $(this.form).valid();
            }
            if(window.IS_WORKFLOW_CLIENT_RENDER) {
                var actionType = $('#action_performed_on').val();
                this.handleSpecialFields(actionType);
            }
            this.enableOrDisableResponderGroupInputField('disable');
        }, this));

        // Test Orch App inputs
        $(document).on('click.filter', '#test-app-btn', function(e){
            e.preventDefault();
            if(window.isWFCredFieldsEnabled && $('.toggle-credential:not(.hide)').length > 0) { 
                TestNodeService.interceptTestAppAction();
                $('.workflow-form.orchestration').valid();
            }else{
                TestNodeService.testAppAction();
                $('#place-dialog .x_close').trigger('click');
            }
        });

        $(document).on('click.filter', '#preview-result', function(e){
            e.preventDefault();
            TestNodeService.previewReaderResult();
            $('#place-dialog .x_close').trigger('click');
        });
        // Test Webrquest inputs
        $(document).on('click.filter', '.webrequest_test', function(e){
            e.preventDefault();
            // To require API value/password during test webrequest action.
            if(jQuery('.change_auth_value').is(":visible")){
              jQuery('.change_auth_value').click();
              jQuery("input[name='auth_value']").focus();
              return false;
            }
            TestNodeService.testWebreqAction();
            $('#place-dialog .x_close').trigger('click');
            if(!$('.table_script_btns').hasClass('hide')){
                $('.table_script_btns').addClass('hide');
            }
        });

        $(document).on('click.filter', '#hide-app-preview', function(e){
            e.preventDefault();
            jQuery('#test-app-preview').hide();
            clearInterval(workflowModal.previewCall);
        });

        $(document).on("select2-selecting", '#osr_config', function(e) {
            $('.osr-config-error').addClass('hide');
        });

        $(document).on('focus.filter', '.sr_lookup_close', function(e){
            var selected_val = this.closest('.sr_lookup_option');
            const selectInput = $(selected_val).closest('.filter-wrapper').find('input.select-dropdown.required');
            if (selected_val !== undefined){
                selected_val.remove();
                if (selectInput.length > 0) {
                    selectInput.valid();
                }
            }
        });

        // close service items issues modal
        $(document).on('click', '.service-items-issues-modal .x_close', $.proxy(this.closeServiceItemsIssuesModal, this));

        // open service items issues modal
        $(document).on('click', '.trigger-service-items-issues-modal', $.proxy(this.openServiceItemsIssuesModal, this));
    }

    methods.keyboardEvents = function(){
        // prevent typing when a filter is once complete
        $(document).on('input.filter', '.prevent', $.proxy(function(e){
            $(e.target).val('');
        },this));

        $(document).on('input.filter', '.filter-autocomplete .autocomplete', _.debounce(function(e){
            var context = $(e.target);
            var dropdown = $(context).parent().find('ul');
            var val = $('#'.concat(context.attr('id'))).val();
           
            if(val === '' && workflow_module === 'asset'){
              dropdown.find('.nope').remove();
              if(dropdown.find('li').length == 0){
                dropdown.append($('<p class="nope" />').text(translate('autocomplete_type_more')));
              }
              dropdown.append('<li class="nope block autocomplete-li" id="" >'+translate('none')+'</li>');                    
            }

            if(val != ''){
                dropdown.find('.nope').remove();
                if(dropdown.find('li').length == 0){
                    dropdown.append($('<p class="nope" />').text(translate('btn_searching')));
                }

                if(this.dom.data.data_url){
                    if (this.dom.data.name === 'department_id_value'){
                      this.service.autocompleteResults(val, this.dom.dropdown, this.dom.data.data_url, this.dom.data.name);
                    } else if (isMspModule && WORKFLOW_CONSTANTS.MSP.AUTOCOMPLETE_EMAIL_FIELDS.includes(this.dom.data.name)) {
                        this.service.autocompleteResults(val, dropdown, this.dom.data.data_url, this.dom.data.name);
                    } else if(WF_UTILS.isWaasAssetAutocompleteField(this.dom.data.name)){
                        this.service.autocompleteResults(val, dropdown, this.dom.data.data_url, this.dom.data.name);
                    } else {
                        this.service.autocompleteResults(val, dropdown, this.dom.data.data_url, ((this.module == 'ticket' || this.module == 'alert') && WF_UTILS.isServiceOrIntegration(this.dom.data.name)) ? this.dom.data.name : null, ((this.module == 'ticket' || this.module == 'alert') && WF_UTILS.isServiceOrIntegration(this.dom.data.name)));
                    }
                }
            }
        }, 300).bind(this));

        $(document).on('focus.filter', '.filter-autocomplete .autocomplete', _.debounce(function(e){
          var context = $(e.target);
            var dropdown = context.next();
            var filter = context.closest('.filter');
            if(workflow_module === 'asset'){
              dropdown.find('.nope').remove();
            }
            if(context.val() == '' && dropdown.find('li').length == 0){
                dropdown.find('.nope').remove();
                dropdown.append($('<p class="nope" />').text(translate('autocomplete_type_more')));
                
                if(workflow_module === 'asset'){
                  dropdown.append('<li class="nope block autocomplete-li hover" id="" >'+translate('none')+'</li>');
                }
              
                // IE has issue
                dropdown.css({ top: parseInt(filter.position().top) + filter.outerHeight() + 1, left: parseInt(dropdown.closest('.filter-autocomplete').offset().left) });
                dropdown.addClass('inline-block');
            }
        },this));

        $(document).on('click.filter', 'li.serviceItemLookup', function(e){
            e.stopPropagation();
            $(e.target).parents('.filter-input').addClass('sr_cust_fields');
            $('#wf-sr-fields').removeClass('hide');
        });

        $(document).on('keyup.filter', '.filter-autocomplete .autocomplete', _.debounce(function(e){
            var context = $(e.target);
            var dropdown = context.next();
            if(context.val() == '' && dropdown.find('li').length == 0){
                dropdown.find('.nope').remove();
                dropdown.append($('<p class="nope" />').text(translate('autocomplete_type_more')));
            }
        },this));

        $(document).on('keyup.filter', '.filter-autosuggest',_.debounce( $.proxy(function(e){
            if (_.include(['reader', 'output', 'subflow'], this.ruletype)) return;

            var isOperatorPresent = this.dom.filter.find('.filter-selected[data-type="operator"]').length;
            var isConditionRule = this.ruletype === 'condition';
            if(e.which == this.keys.UP || e.which == this.keys.DOWN || e.which == this.keys.ENTER){
                return false;
            }
            if(
                (['send_approval_mail', 'set_requester', 'set_request_for', 'add_a_cc', 'share_ticket_with', 'tag_names', 'alert_tags', 'contract', 'software_name', 'remove_tag', 'generate_document'].includes(this.dom.data.name) || WF_UTILS.isWaasAssetAutocompleteField(this.dom.data.name)) 
                && (['ticket','task','alert','application_user', 'asset'].includes(this.module)) 
                    || WF_UTILS.isServiceOrIntegration(this.dom.data.name) 
                    || (['set_requester', 'set_request_for'].includes(this.dom.data.name) && (this.module === 'change'))
                    || (this.dom.data.name == 'associated_asset_ids') 
                    || (this.dom.data.name === 'impacted_service_ids') 
                    || D42WorkflowUtils.isAssociatedAssetAutocompleteField(this.dom.data.name)
                    || (window.isWaasAssetWorkflowEnabled && this.dom.data.operatortype == 'reader' && this.dom.data.field_type == 'custom_lookup_bigint')
                    || ((
                ((this.department_fields.indexOf(this.dom.data.name) !== -1) && department_search_enabled && isOperatorPresent) ||
                (isMspModule && (WORKFLOW_CONSTANTS.MSP.CONTACT_AUTOCOMPLETE_FIELDS.includes(this.dom.data.name) || this.department_fields.includes(this.dom.data.name) || (WORKFLOW_CONSTANTS.MSP.CLIENT_AUTOCOMPLETE_FIELDS.includes(this.dom.data.name) && isConditionRule)) && (isOperatorPresent || this.ruletype !== 'condition')) || 
                (this.module == 'asset' && this.dom.data.name == 'user_id') ||
                (window.isWaasAssetWorkflowEnabled && this.dom.data.name == 'user_id' && ['problem', 'release'].includes(this.module))) && 
                (this.dom.data.domtype == 'autocomplete_multiple_select' || this.dom.data.domtype == 'dropdown')) ||
                (this.dom.data.name == 'wf_department_head' || this.dom.data.name =='wf_reporting_manager' || this.dom.data.name == 'reporting_manager_id' ||
                    ['custom_lookup_bigint', 'custom_multi_lookup'].include(this.dom.data.field_type) &&
                    this.isMultiCondModule)  && isOperatorPresent) {
                var context = $(e.target);
                var dropdown = $(context).parent().find('ul');
                var val = context.val(); //$('#'.concat(context.attr('id'))).val();
                if(val != '' && val.length > 1){
                    dropdown.find('.nope').remove();
                    if(dropdown.find('li').length == 0){
                        dropdown.append($('<p class="nope" />').text(translate('btn_searching')));
                    }

                    if (this.dom.data.operatortype == 'reader' &&
                        this.dom.data.field_type == 'custom_lookup_bigint') {
                        this.service.readerFieldLookup(dropdown, val, this.dom.data.data_url, this.dom.data.name, this.dom.data.field_type, this.dom.data.bo_id);
                    } else if (this.dom.data.name == 'send_approval_mail' ||
                                this.dom.data.name == 'set_requester' ||
                                this.dom.data.name == 'set_request_for' ||
                                this.dom.data.name == 'share_ticket_with' ||
                                this.dom.data.name == 'wf_department_head' ||
                                this.dom.data.name =='wf_reporting_manager' ||
                                this.dom.data.name =='reporting_manager_id') {
                        this.service.autocompleteResults(val, dropdown, "/search/autocomplete/agents_and_requesters", this.dom.data.name);
                    } else if (this.dom.data.name == 'add_a_cc') {
                        this.service.autocompleteResults(val, dropdown, "/search/autocomplete/users_and_groups", this.dom.data.name);
                    } else if ((this.department_fields.indexOf(this.dom.data.name) !== -1) || (isMspModule && (WORKFLOW_CONSTANTS.MSP.CONTACT_AUTOCOMPLETE_FIELDS.includes(this.dom.data.name) || WORKFLOW_CONSTANTS.MSP.CLIENT_AUTOCOMPLETE_FIELDS.includes(this.dom.data.name))) || ['user_id', 'tag_names', 'alert_tags', 'associated_asset_ids', 'impacted_service_ids', 'contract', 'software_name', 'remove_tag'].includes(this.dom.data.name) || WF_UTILS.isServiceOrIntegration(this.dom.data.name) || WF_UTILS.isWaasAssetAutocompleteField(this.dom.data.name) || D42WorkflowUtils.isAssociatedAssetAutocompleteField(this.dom.data.name)) {
                        this.service.autocompleteResults(val, dropdown, this.dom.data.data_url, this.dom.data.name);
                    } else if(["custom_lookup_bigint", "custom_multi_lookup"].include(this.dom.data.field_type)) {
                        var item_id = $(e.target).closest('.subcondition').attr('data-id'),
                            moduleName = 'service_catalog',
                            fieldName = this.dom.data.name;
                        if (item_id == undefined){
                          moduleName = this.module;
                          if (this.module === 'task') {
                            moduleName  = _.find(Object.keys(workflowPristineData.conditions), function(el){ return el != 'task' });
                          }
                          if (this.module === 'alert') {
                            moduleName = 'ticket';
                          }

                          if (window.isLoop) {
                            const filterNameEl = this.dom.filter.find('.filter-selected[data-type="name"]');

                            if (filterNameEl.length && filterNameEl.attr('data-field_type') === window.LOOP.NODE_NAMES.LOOP_BLOCK) {
                                const loopFieldConfig = workflowModal.wfLoopConfig.data.config;
                                if (!loopFieldConfig) return;
                                if (loopFieldConfig.parent_type === 'sr_lookup_fields') {
                                    item_id = loopFieldConfig.item_id;
                                    moduleName = 'service_catalog';
                                    this.dom.data.data_search_name = this.dom.data.field_name
                                } else if (['ticket_fields', 'change_fields'].includes(loopFieldConfig.parent_type)) {
                                    this.dom.data.data_search_name = this.dom.data.field_name
                                } else {
                                    moduleName = window.LOOP.ASSOCIATED_MODULE_MAP[loopFieldConfig.name] || moduleName;
                                }
                            }
                          }
                          fieldName = this.dom.data.data_search_name;
                        }
                        this.service.autocompleteLookup(val, dropdown, fieldName, item_id, this.dom.data.field_type, moduleName, this.dom.data.data_source, this.dom.data)
                    }
                }
                 if(val.length == 0 && e.which == this.keys.BACKSPACE){
                    context.trigger('blur').trigger('focus');
                    if(((this.dom.data.name == 'user_id' || (this.module === 'asset' && ! window.isWaasBasedAssetWorkflow )) || (['wf_department_head','wf_reporting_manager','reporting_manager_id','alert_tags'].includes(this.dom.data.name) || WF_UTILS.isServiceOrIntegration(this.dom.data.name) || WF_UTILS.isWaasAssetAutocompleteField(this.dom.data.name) || ['tag_names','contract','software_name'].includes(this.dom.data.name) && (this.isMultiCondModule))) && !isOperatorPresent){
                        this.postPopulate(this.dom.dropdown, 'operator', this.dom.data);
                    }
                    else{
                        this.postPopulate(this.dom.dropdown, 'value', this.dom.data);
                    }
                    this.dom.dropdown_parent.find('ul li').not('.hide, .avoid').first().addClass('hover');
                } else if (this.dom.data.name === 'generate_document') {
                    this.service.autoCompleteWithDefaultOptions(val, dropdown, this.dom.data.data_url, this.dom.data.name);
                }
            } else if (_.include(WORKFLOW_CONSTANTS.LOOKUP_FIELD_TYPES, this.dom.data.field_type) && _.include(['ticket', 'task', 'change', 'alert', 'asset'], this.module) && (isOperatorPresent || this.ruletype !== 'condition')){
                var context = $(e.target),
                    dropdown = $(context).parent().find('ul'),
                    val = context.val(),
                    moduleName = this.module,
                    lookupField = this.dom.data.data_search_name;
                if(val != '' && val.length > 1){
                    dropdown.find('.nope').remove();
                    if(dropdown.find('li').length == 0){
                      dropdown.append($('<p class="nope" />').text(translate('btn_searching')));
                    }
                    if(moduleName == 'task'){
                      moduleName = _.find(Object.keys(workflowPristineData.conditions), function(el){ return el != 'task' });
                    }
                    if (moduleName === 'alert') {
                      moduleName = 'ticket';
                      /**
                       * field_name is the original field name for lookup fields (Add/Remove options).
                       * Check for field_name in data, if not found, use data.name
                       * */
                      lookupField = this.dom.data.field_name || this.dom.data.name;
                    }

                    if (window.isLoop) {
                        const filterNameEl = this.dom.filter.find('.filter-selected[data-type="name"]');
                        if (filterNameEl.length && filterNameEl.attr('data-field_type') === window.LOOP.NODE_NAMES.LOOP_BLOCK) {
                            const loopFieldConfig = workflowModal.wfLoopConfig.data.config;
                            if (!loopFieldConfig) return;
                            moduleName = window.LOOP.ASSOCIATED_MODULE_MAP[loopFieldConfig.name] || moduleName;
                        }
                    }
                    this.service.autocompleteLookup(val, dropdown, lookupField, this.dom.data.id, this.dom.data.field_type, moduleName, this.dom.data.data_source, this.dom.data);
                }
                else if(val.length == 0 && e.which == this.keys.BACKSPACE){
                    var populateType;
                    if(this.ruletype == 'event'){
                      populateType = this.dom.target.parent('.filter-input').find('ul').attr('data-type');
                    }else if (this.ruletype == 'condition' && !isOperatorPresent){
                      populateType = 'operator';
                    }else{
                      populateType = 'value';
                    }
                    context.trigger('blur').trigger('focus');
                    this.postPopulate(this.dom.dropdown, populateType, this.dom.data);
                    this.dom.dropdown_parent.find('ul li').not('.hide, .avoid').first().addClass('hover');
                }
            }
            else {
              if (_.include(DROPDOWN_BLANK_AUTOCOMPLETE_FIELDS, this.dom.data.name) && this.dom.data.data_url) {
                var val = this.dom.asi.val(),
                  dropdown = this.dom.dropdown;
                if(val != '' && val.length > 1) {
                  dropdown.find('.nope').remove();
                  if(dropdown.find('li').length == 0) {
                    dropdown.append($('<p class="nope" />').text(translate('btn_searching')));
                  }
                  this.service.autocompleteResults(this.dom.asi.val(), this.dom.dropdown, this.dom.data.data_url, this.dom.data.name);
                }
              } else {
                var dropdownType = this.dom.data.name === 'associated_journey' ? 'group' : undefined;
                FilterMethods.searchDropdownOptions.call(
                    this, 
                    this.dom.dropdown, 
                    this.dom.asi.val(), 
                    dropdownType
                );
            }
              if(e.which == this.keys.BACKSPACE){
                  FilterUtils.toggleEventFilterOptions(this.dom.dropdown);
                  var list = this.dom.dropdown_parent.find('ul li');
                  list.removeClass('hover');
                  list.not('.hide, .avoid').first().addClass('hover');
              }
            }
        },this),300));

        $(document).on('keyup.filter', '.sub_conditions_search', $.proxy(function(e){
            if(e.which == this.keys.ENTER){
                e.preventDefault();
                return false;
            }
            FilterMethods.searchDropdownOptions.call(this, $(e.target).parent(), $(e.target).val());
        },this));

        $(document).on('keydown.filter', '.filter-form input', $.proxy(function(e){
            if(e.which == this.keys.ENTER || e.which == this.keys.ENTER && !e.shiftKey){
                e.preventDefault();
                return false;
            }
        },this));

        $(document).on('keydown.filter', 'li.pill-input input', $.proxy(function(e){
            if(e.which == this.keys.ENTER || e.which == this.keys.ENTER && !e.shiftKey){
                e.preventDefault();
                $(e.target).closest('.pill-list').find('.pill-submit').trigger('click');
                return false;
            }
        },this));

        $(document).on('click', '.wf-opt-img', function(e){
            this.parentElement.click();
            e.stopPropagation();
        });

        $(document).on('keydown.filter', '.dom-value-input.autocomplete', $.proxy(function(e){
            $('body').css('pointer-events','none');
            var target = $(e.target);
            var dropdown = target.next();
            var current_li = dropdown.find('li.hover');
            var adjacent_node;
            if(e.which == this.keys.DOWN){
                adjacent_node = current_li.nextAll().not('.hide, .avoid');
                if(adjacent_node.length != 0){
                    current_li.removeClass('hover');
                    adjacent_node.first().addClass('hover');
                    dropdown.find('li.hover')[0].scrollIntoView();
                }
            }

            if(e.which == this.keys.UP){
                adjacent_node = current_li.prevAll().not('.hide, .avoid')
                if(adjacent_node.length != 0){
                    current_li.removeClass('hover');
                    adjacent_node.first().addClass('hover');
                    dropdown.find('li.hover')[0].scrollIntoView();
                }
            }

            if(e.which == this.keys.ENTER  && !e.shiftKey){
                e.preventDefault(); 
                dropdown.find('li.hover').trigger('click');
            }
        },this));

        $(document).on('keydown.filter', '.filter-autosuggest, .dom-value-input', $.proxy(function(e){
            if (_.include(['reader', 'output', 'subflow'], this.ruletype)) return;
            
            $('body').css('pointer-events','none');
            FilterMethods.setCurrentTargetElements.call(this, e);
            var current_li = this.dom.dropdown.find('li.hover');
            var adjacent_node;

            if(e.which == this.keys.ENTER){
                if (
                    current_li.hasClass('group-dropdown-header') ||
                    (e.shiftKey && !$(e.target).is('textarea')) ||
                    current_li.hasClass('hidden')
                ) {
                    return false;
                }
    
                if(current_li.hasClass('view-all')){
                    e.preventDefault();
                    current_li.trigger('click');
                }
            }

            if($(e.target).is('.dom-value-input') && e.which == this.keys.ENTER && !e.shiftKey){
                e.preventDefault();
            }

            if($(e.target).is('.filter-autosuggest')){
                if(e.which == this.keys.ESCAPE){
                    this.dom.asi.trigger('blur');
                    if($(e.target).next('.filter-dropdown').find('li').length == 0)
                        $(this.modal_esc).removeClass('hide');
                    return false;
                }

                if(e.which != this.keys.TAB){
                    FilterMethods.reCalculateDropdownPos.call(this);
                }

                if(e.which == this.keys.DOWN && current_li.nextAll().not('.hide, .avoid').length != 0){
                    adjacent_node = current_li.nextAll().not('.hide, .avoid').first();
                    if(adjacent_node.length == 1){
                        current_li.removeClass('hover');
                        adjacent_node.addClass('hover');
                        this.dom.dropdown.find('li.hover')[0].scrollIntoView();
                    }
                    return false;
                }

                if(e.which == this.keys.UP && current_li.prevAll().not('.hide, .avoid').length != 0){
                    adjacent_node = current_li.prevAll().not('.hide, .avoid').first();
                    if(adjacent_node.length == 1){
                        current_li.removeClass('hover');
                        adjacent_node.addClass('hover');
                        this.dom.dropdown.find('li.hover')[0].scrollIntoView();
                    }
                    return false;
                }

                if(e.which == this.keys.ENTER && !e.shiftKey){ 
                    e.preventDefault();
                    // If the parent level and the multilevel dropdown are present, leave the function
                    if(this.dom.dropdown.length == 2) {
                        return false
                    }
                    if(!this.dom.asi.parent().hasClass('prevent')){
                        this.dom.dropdown.find('li.hover').not('.hide, .avoid, .disabled').trigger('click');
                    }
                    return false;
                }

                if(e.which == this.keys.TAB && this.dom.asi_parent.hasClass('detached')){
                    return false;
                }

                if(e.which == this.keys.BACKSPACE && this.dom.asi.val() == ''){
                    $('.x_close').trigger('click');
                    this.dom.parent.find('label.error').remove();
                    this.dom.asi_parent.removeClass('prevent');
                    var filter_selected = this.dom.asi_parent.prev();

                    if (window.isWFTimezoneUIRepresentationEnabled && this.dom.filter.find('.filter-selected').length == 1) {
                        this.dom.parent.find('.date-condition-info').remove();
                    }

                    if (this.dom.filter.find('.filter-selected').length == 1 && ['update_ticket_due_by', 'planned_start_date', 'planned_end_date', 'planned_effort'].indexOf(this.dom.data.name) != -1) {
                        this.dom.parent.find('.filter-info').remove();
                    }

                    this.dom.dropdown.multilevel_key = filter_selected.attr('multilevel_key')

                    if((['multiple_select', 'multiple_select_subconditions', 'autocomplete_multiple_select_subconditions'].includes(this.dom.data.domtype)) && this.dom.filter.find('.filter-selected').length > 2){
                        this.dom.asi[0].scrollIntoView();
                        FilterMethods.handleOffsetScrollTopBottomForMultiSelect.call(this);
                    }

                    if(this.dom.filter.find('.filter-selected').last().hasClass('disabled')){
                        return false;
                    }

                    if (this.ruletype == 'condition') {
                        // Remove both the operator, filter-text dom and subconditions when backspace is pressed at 'for' operator element
                        if (filter_selected.is('[data-type="operator"]') && filter_selected.attr('value') == 'for') {
                            this.dom.filter.find('.filter-selected[data-type="operator"]').remove();
                            this.dom.filter.find('.filter-selected[data-type="value"]').remove();
                            this.dom.parent.find('.filter-subconditions').remove();
                        }
    
                        // Remove the subconditions when aggregate condition is removed on click of backspace
                        if (filter_selected.is('[data-type="aggregate_condition"]') && filter_selected.attr('value')) {
                            this.dom.parent.find('.filter-subconditions').remove();
                        }
                    }


                    if(this.dom.data.domtype == 'dependent_multiselect'){
                        var cap_approval = this.dom.parent.find('.itil_send_approval_mail');
                        cap_approval.find('.cab_agents_wrap').empty();
                        cap_approval.find('.approved_by_cab').addClass('hide').find('.cab_approval_choice_select').removeAttr('name');
                    }

                    if(filter_selected.is('.filter-selected')){

                        // .dom are form templates, nested fields outside filter
                        var dom_el = filter_selected.closest('.control-group');
                        if(dom_el.find('.filter-form').length == 1){ 
                            dom_el.find('.filter-form').remove(); 
                        }

                        var approvalGroupsContainer = dom_el.find('.approval-groups-container');
                        if (approvalGroupsContainer.length) {
                            destroyApprovalMailGroupWrapper.bind(this)();
                            approvalGroupsContainer.remove();
                        }

                        // to remove options from sub conditions dropdown
                        if((dom_el.find('.filter-subconditions').length == 1) && filter_selected.data('type') == 'value' && this.dom.target.closest('.controls').parent().is('.condition')){
                            dom_el.find('.sub_conditions_rules').find('.subcondition[data-id="'+filter_selected.attr('value')+'"]').remove();
                            dom_el.find('.sub_conditions_dropdown').find('li[name="'+ filter_selected.attr('value') +'"]').remove();

                            // to remove subconditions when last value is removed
                            if(this.dom.filter.find('.filter-selected[data-type="value"]').length == 1 && filter_selected.data('type') == 'value'){
                                dom_el.find('.filter-subconditions').remove();
                            }
                        }

                        if(filter_selected.is('.filter-dom')){
                            filter_selected.prev().remove();
                            filter_selected.remove();

                            // etail is used in edit case when backspace is pressed from autosuggester.
                            this.postPopulate(this.dom.dropdown, this.dom.dropdown.data('type') || this.dom.etail, this.dom.data);
                            this.dom.dropdown_parent.find('ul li').not('.hide, .avoid').first().addClass('hover');
                            FilterMethods.reCalculateDropdownPos.call(this);
                            return false;   
                        }
                        // these are inline selected
                        this.dom.asi_parent.removeClass('detached').nextAll('.filter-selected').remove();

                        if(this.ruletype == 'event' && this.dom.data.type == 2 && (filter_selected.is('[data-type="to"]') || filter_selected.is('[data-type="from"]'))){
                            filter_selected.attr('data-type', filter_selected.prev().attr('data-type'));
                            filter_selected.prev().remove();
                            filter_selected.remove();
                        }else{
                            filter_selected.remove();
                        }
                        // remove added note
                        this.toggleRuleNote(null, null, false);
                    }
                    if(this.ruletype == 'condition' && this.empty_condition_options.indexOf(filter_selected.attr('value')) != -1){
                        filter_selected.attr('data-type', 'operator');
                    }
                    this.postPopulate(this.dom.dropdown, filter_selected.attr('data-type'), this.dom.data, filter_selected);
                    FilterUtils.toggleEventFilterOptions(this.dom.dropdown);
                    this.dom.dropdown_parent.find('ul li').not('.hide, .avoid').first().addClass('hover');
                    FilterMethods.reCalculateDropdownPos.call(this);
                    return false;
                }
            }

            if($(e.target).is('.dom-value-input') && e.which == this.keys.BACKSPACE && $(e.target).val() == ''){
                this.dom.target.parent().remove();
                this.dom.filter.find('.filter-selected:last').remove();
                var type = this.dom.dropdown.attr('data-type') || this.dom.etail;

                // Remove the operator dom from filter & sub conditions when the backspace is pressed at dom-value-input field and assign the type to 'operator' to populate the operators list dropdown  
                if (this.ruletype == 'condition' && this.isAggregateCondnModule()) {
                    this.dom.filter.find('.filter-selected[data-type="operator"]').remove();
                    this.dom.parent.find('.filter-subconditions').remove();
                    type = 'operator';
                }
                this.dom.asi_parent.removeClass('prevent');
                this.dom.parent.find('label.error').remove();
                // etail is used in edit case when backspace is pressed from input dom.
                this.postPopulate(this.dom.dropdown, type, this.dom.data);
                this.dom.dropdown_parent.find('ul li').not('.hide, .avoid').first().addClass('hover');
                // need to focus back to ASI
                this.dom.asi.focus();
                return false;
            }
            
        },this));
    }

    methods.focusEvents = function(){

        $(document).on('change.filter', 'input.select-dropdown.required', function (e) {
            const selectInput = $(e.target);
            selectInput.valid();
        });


        $(document).on('focus.filter', this.modal_label, $.proxy(function(e){
            $(e.target).addClass('touched');
        },this));

        $(document).on('focus.filter', '.filter-autosuggest, .dom-value-input', $.proxy(function(e){
            var target = $(e.target);
            if(target.is('.filter-autosuggest')){
                FilterMethods.setCurrentTargetElements.call(this, e);
                FilterMethods.reCalculateDropdownPos.call(this);

                if($(e.relatedTarget) && $(e.relatedTarget).hasClass('multi-input')){
                    e.preventDefault();
                }
                if(this.ruletype == 'event' && this.wf_node_id == '1' && (this.dom.data.name == 'service_request' || this.dom.data.name == 'incident'|| this.dom.data.name == 'major_incident' || this.dom.data.name == 'ticket_action' || this.dom.data.name == 'itil_action') && this.dom.dropdown.attr('data-type') == 'value1'){
                    if($('.filter-selected[value="'+this.dom.data.name+'"]').next().is('[value="create"]')){
                        if(this.dom.filter.find('.filter-selected[value="create"]').length){
                            this.dom.dropdown.children().removeClass('hover');
                            this.dom.dropdown.prepend('<li name="create" class="hover">'+translate('created')+'</li>');
                        }else{
                            this.dom.dropdown.find('li[name="create"]').remove();
                        }
                    }else if(this.dom.dropdown.find('li[name="create"]').length == 0){
                        this.dom.dropdown.children().removeClass('hover');
                        this.dom.dropdown.prepend('<li name="create" class="hover">'+translate('created')+'</li>');
                    }
                }

                // FOCUS: add when itil created event is not in dropdown and filters
                if(this.ruletype == 'event' && this.itil_modules.indexOf(this.module) >= 0 && this.wf_node_id == 1 && this.dom.dropdown.attr('data-type') == 'name'){
                    if(this.dom.dropdown.find('li[name="itil_action"]').length == 0 && $('.filter-selected[value="itil_action"]:visible').length != 1){
                        this.dom.dropdown.children().first().before('<li name="itil_action">'+ translate('module_'+this.module) + ' ' + translate('is') +'</li>');
                    }

                    if($('.filter-selected[value="itil_action"]:visible').length == 1 && this.module !== 'change'){
                        this.dom.dropdown.find('li[name="itil_action"]').remove();
                    }
                    if($('.filter-selected[value="itil_action"]:visible').length == 2 && this.module === 'change'){
                        this.dom.dropdown.find('li[name="itil_action"]').remove();
                    }
                }
                FilterUtils.toggleEventFilterOptions(this.dom.dropdown);
                var list = this.dom.dropdown.children();
                if(!list.filter('.hover').length){
                    list.not('.hide, .avoid').first().addClass('hover');
                }

                // fetch default service items options for generate document on focus
                if (this.dom.data.name === 'generate_document') {
                    this.service.autoCompleteWithDefaultOptions('', this.dom.dropdown, this.dom.data.data_url, this.dom.data.name);
                }
            }

            setTimeout(function(){ target.closest('.filter').addClass('active'); }, 100);
        },this));

        $(document).on('mouseenter.filter mouseleave.filter', '.filter-dropdown li, .autocomplete-dropdown li', $.proxy(function(e){
            var target = $(e.target);
            var elements = target.parent().find('li');
            if(!target.hasClass('avoid')){
                elements.filter('.hover').removeClass('hover');
                target.addClass('hover');
            }
        },this));

        $(document).on('blur.filter', '.dom-value-input.autocomplete', $.proxy(function(e){
            var target = $(e.target);
            var filterName = target.parents('.filter').find('.filter-selected:first').attr('value');
            if(WF_UTILS.isWaasAssetAutocompleteField(filterName)){
                  var autocomplete_input = target.prev();
                    var id=target.attr('id')
                    autocomplete_input.attr('id', id);
                    autocomplete_input.attr('data-real_value', target.val());
            }else if(filterName != 'department_id' && filterName != 'user_id' && filterName != 'integration_id' && filterName !='service_id'){
              var autocomplete_input = target.prev();
              autocomplete_input.val(target.val());
              autocomplete_input.attr('data-real_value', target.val());
            }else if(filterName == 'department_id' || filterName == 'user_id'){
              target.val(target.prev().attr('data-real_value'));
            }
            $('.autocomplete-dropdown').removeClass('inline-block');
            if(this.is_new_node){ this.setLabel() }
            if(!jQuery('#workflow-modal').hasClass('has-custom-label'))
                this.setLabel();
        },this));

        $(document).on('blur.filter', '.filter-autosuggest, .dom-value-input', $.proxy(function(e){
            var target = $(e.target);
            if (_.include(['output', 'subflow'], this.ruletype)) return;

            if (this.ruletype === "reader"){
                $('.filter').removeClass('active');
                if(!jQuery('#workflow-modal').hasClass('has-custom-label')){
                    this.setLabel();
                }
                return;
            }

            var relatedTarget = e.relatedTarget;
            if (relatedTarget === null) { relatedTarget = document.activeElement; }
            if($(relatedTarget) && $(relatedTarget).hasClass('multi-input')){
                return;
            }

            if(target.is('.filter-autosuggest')){
                target.val('');
                FilterMethods.searchDropdownOptions.call(this, this.dom.dropdown, '');
                if( !target.next('.filter-dropdown').find('.pill-parser').length > 0){
                    this.dom.dropdown_parent.removeClass('inline-block');
              }
            }

            FilterMethods.updateCustomFieldDomMeta(this.dom, this.ruletype);

            if(this.dom.asi_parent.hasClass('detached') && $(e.target).hasClass('filter-autosuggest')){
                var selected_filters = this.dom.filter.find('.filter-selected');
                this.dom.asi_parent.detach().insertAfter(selected_filters.last());
                selected_filters.show();
                this.dom.dropdown.children().addClass('hide');
                this.dom.asi_parent.removeClass('detached');

                if(this.validateCurrentFilter(this.dom.data, this.ruletype, this.dom.filter.closest('.controls'))){
                    this.handleMultiSelectValidation();
                    this.dom.dropdown.attr('data-type' ,'');
                }else{
                    // when ever filter-selected is clicked type changes and it is restored back as per flow
                    var type = FilterMethods.handleNodeType.call(this, '', this.dom.tail);
                    this.postPopulate(this.dom.dropdown, type, this.dom.data);
                    this.dom.dropdown_parent.find('ul li').not('.hide, .avoid').first().addClass('hover');
                }
                if (this.isAggregateCondnModule()) {
                    // Incase if the Aggregate condition is not selected, hide the 'for' operator & for textual domtype, hide the "filter-input"
                    var aggDomValue = this.dom.filter.find('.filter-selected[data-type="aggregate_condition"]').attr('value');
                    if (!aggDomValue && this.dom.data) {
                        this.dom.filter.find('.filter-selected[value="for"]').hide();
                        var that = this;
                        var evaluateOn = this.dom && this.dom.filter.find('.filter-selected[data-type="name"]').attr('parent_key');
                        var obj = jQuery.extend(true, {}, _.find(workflowPristineData.conditions[evaluateOn], function(filter) {
                            return filter.name === that.dom.data.name
                        }))
                        obj.domtype == 'text' && this.dom.asi_parent.addClass('prevent');
                    }
                }
            }
            // Handle aggregate conditions on blur event
            if (this.isAggregateCondnModule()) {
                this.handleAggregateConditions(e);
            }
            if(this.validateCurrentFilter(this.dom.data, this.ruletype, this.dom.filter.closest('.controls'))){
                this.handleMultiSelectValidation();
                this.dom.dropdown.attr('data-type' ,'');
                this.dom.filter.removeClass('error');
                this.dom.filter.closest('.controls').find('.filter-error').remove();

                if (this.ruletype === 'action' && this.dom.data.name === 'generate_document') {
                    this.dom.dropdown.attr('data-type' ,'value');
                    this.validateGenerateDocumentData(this.dom.filter.closest('.controls'));
                }

                if (this.dom.parent.find('label.error').length && this.dom.filter.find(".select2-search-choice").length) {
                    // Form valid check on blur event for any_of/none_of operator filters
                    $(this.form).valid();
                }
                if(this.is_new_node){ 
                    this.setLabel();
                }
            }
            $('.filter').removeClass('active');
            if(!jQuery('#workflow-modal').hasClass('has-custom-label'))
                this.setLabel();
        },this));

        // to handle XSS issues
         $(document).on('change.filter', this.modal_label + ', .dom-value-input, .workflow-email input[name="email_subject"], .workflow-task input.insert-placeholder-target, .parser textarea.source, #output_json_table .required_no_msg, .webrequest .request-form input, .webrequest .request-form textarea:not(.request_params)', $.proxy(function(e){
            var target = $(e.target);
            target.val(DOMPurify.sanitize(target.val(), { ALLOWED_TAGS: [] }).replace(/&amp;/g,'&')); // until here, direct script tags will be removed and < > will be converted to html code
            target.val(unescapeHtml(DOMPurify.sanitize(target.val(), { ALLOWED_TAGS: [] }))); // convert &lt; &gt; to < > symbols
            target.val(DOMPurify.sanitize(target.val(), { ALLOWED_TAGS: [] }).replace(/&amp;/g,'&').replace(/&lt;/g,'<').replace(/&gt;/g,'>')); // sanitize code and get safe string
        },this));

        $(document).on('click.filter', '.alert-frequency .step-up', function() {
            WF_UTILS.changeCounter(jQuery(this), true);
        });

        $(document).on('click.filter', '.alert-frequency .step-down', function() {
            WF_UTILS.changeCounter(jQuery(this));
        });

        // Generate Exp node label
        $(document).on('blur.filter', '.mentiony-content', $.proxy(function(){
            (this.is_new_node || (window.isLoop && this.grid_id === window.LOOP.DO_UNTIL_GRID_ID)) && this.setLabel();
        }, this));

        // Expression inside condition node
        $(document).on('change.filter', "#choose_condition_expr .match-group input:radio", function(e) {
            if(this.value == 'exp'){
                jQuery('.cond-rules').addClass('hide');
                jQuery('.exp-rules').removeClass('hide');
                handleExpressionModal();
                jQuery('.test-results-pane').addClass('hide');
                jQuery('#condition_type').prop("disabled", true);
                jQuery('.cond-rules .filter-wrapper').remove();
            }
            else{
                $('#workflow-modal').removeClass('expand has-test-results');
                jQuery('.cond-rules').removeClass('hide');
                jQuery('.exp-rules').addClass('hide');
                jQuery('#condition_type').prop("disabled", false);
                if (jQuery('.cond-rules .filter-wrapper').length < 1)
                    jQuery('.cond-rules #add').trigger('click');
            }
        });

        // Generate Timer node label
        $(document).on('blur.filter', '#timer_pause_for, .pause_for_class', $.proxy(function(){
            if(this.is_new_node || (!jQuery('#workflow-modal').hasClass('has-custom-label'))){
              this.setLabel();
            }
        }, this));
    }

    methods.modalEvents = function(){
        function getAddTaskDropdownOptionText(optionFor) {
            if (workflow_module === 'task') {
                var actionType = $('#action_performed_on').val();
                return translate(actionType.split('parent_')[1] + '_' + optionFor);
            }
            return translate(workflow_module + '_' + optionFor);
        }

        $(document).on('shown.filter', this.modal, $.proxy(function(e){
            var $node = $('#'+this.grid_id),
                isNew = $node.attr('data-new') == 'true',
                isCloned = $node.hasClass('copy-target-node');

            if(isNew && !isCloned && $(e.target).is('#workflow-modal')){
                setTimeout(function() {
                    $('.filter:last .filter-autosuggest').focus();
                }, 100);
            }
            $node.removeClass('copy-target-node');
            if(notOldSandbox) {
                // Make the node edit modal read-only if it contains private placeholders which was inaccessible to the user.
                var isNodeEdit = !this.is_new_node && this.state !== 'uneditable';
                if(isNodeEdit) {
                    var hasEditAccess = this.hasEditAccessForUsedPrivatePlaceholderInNode;
                    $(this.modal).toggleClass('inaccessble-pp-used', !hasEditAccess);
                    if(!hasEditAccess) {
                        $('#non-editable-node-warning').fsBanner({
                            content: I18n.t('js_translations.user_field_groups.banner.private_fields_access_warning'),
                            canClose: false,
                            type: 'warning'
                        });
                    }
                }
            }
        },this));

        $(document).on('click.filter', this.modal_close, $.proxy(function(){
            jQuery('.select2-drop.select2-drop-active').css('display', 'none');
            $('.webhook_static_content, .placeholder-info').removeClass('open');
            $('.x_close').trigger('click');
            $('body').css({'overflow':'auto'});

            var node;
            if (window.isSubflow && this.ruletype === 'output' && this.grid_id === 'C1R1') {
                node = jQuery('#canvas-container .node.open');
            } else {
                node = $('#'.concat(this.grid_id));
            }

            var is_new = node.attr('data-new') == 'true';

            if(is_new && this.grid_id == 'C1R1'){
                return false;
            }

            $(this.modal_confirm).addClass('hide');
            $(this.modal_delete).addClass('hide');
            $(this.modal_esc).addClass('hide');
            $(this.modal_deprecated).addClass('hide');

            node.removeClass('open');

            $(this.modal).modal('hide');
            $(this.modal).removeClass('expand has-test-results');
            jQuery('#place-dialog').css('top', '');
            
            if(is_new && node.attr('block-type') !== window.SUBFLOW.NODES[2]){
                if (this.is_scheduled_primary_condition) return;
                window.workflowEditor.movingNodes = {};
                workflowLogger.invoke({action: workflowLogger.undoInsertNode}); // Do not move after deleteNode()
                workflowEditor.deleteNode(true);
            }
            WF_UTILS.allowNodeActions(true);
            // reset serviceItemsErrors object
            this.docGenServiceItemsErrorsMap = {};
        },this));

        $(document).on('click.filter', this.trigger , $.proxy(function(e){
            var target = $(e.target);
            var node = target.parents(this.trigger),
                node_type = node.attr('block-type').toLowerCase();

            if(workflowEditor.hasInValidMovingNodes()){
                this.service.outOfSync(translate('out_of_sync'));
                return;
            }

            // prevent triggering normal node while cloning
            if(jQuery('.copy-source-node').length && (!node.hasClass('copy-source-node') || jQuery('.copy-source-node.open').attr('id') === node.attr('id'))){
                return;
            }

            if(target.hasClass('copy-target-node')){
                node = target;
            }

            this.prevPerformerValue = null;

            if(node.length == 0 || node == undefined || node.hasClass('open')){
                return false;
            }               

            $('body').css({'overflow':'hidden'});
            $(this.modal_save).removeClass('disabled');
            $(this.modal).find('.modal-header-btns').attr('data-node', node_type);
            this.editdata = null;

            if(node.attr('data-new') == 'true'){
                if(_.include(WORKFLOW_CONSTANTS.CUSTOM_FILTER_MODAL, node_type) && node.hasClass('copy-target-node')){
                    this.setCustomFilterModalData(target, false, workflowPristineData.cloned_node_data);
                }
                else if(node.attr('block-type').toLowerCase() === 'parser'){
                    this.setState(target, false, null);
                }
                else if(node.attr('block-type') === window.SUBFLOW.NODE_TYPE) {
                    if (node.hasClass('copy-target-node')) {
                        this.wfSubflowNode.showDetail(node);
                    } else {
                        this.wfSubflowNode.initSubflowSelection();
                    }
                }
                else{
                   this.setState(target, false, null);
                }

                this.is_new_node = true;
            }else{
                if(node.attr('block-type').toLowerCase() == 'event' || node.attr('block-type').toLowerCase() == 'schedule'){
                    this.service.getEventNode(target, this.setState.bind(this));
                }
                else if(_.include(WORKFLOW_CONSTANTS.CUSTOM_FILTER_MODAL, node_type)){
                    this.service.getNode(target, this.setCustomFilterModalData.bind(this));
                }
                else if(node.attr('block-type') === window.SUBFLOW.NODE_TYPE) {
                    const isSubflowCloneSource = node.hasClass('copy-source-node');
                    this.wfSubflowNode.showDetail(node);
                    // Subflow clone source node trigger — no further handling required
                    if (isSubflowCloneSource) return;
                }
                else if(window.LOOP.NODE_NAMES[node.attr('block-type')]) {
                    this.setState(target, false, null);
                }
                else{
                    if ((node.attr('id') === window.LOOP.DO_UNTIL_GRID_ID) && node.attr('block-type') === 'CONDITION') {
                        const exitCondition = jQuery.extend(true, {}, workflowModal.wfLoopConfig.data.config.condition);
                        this.setState(target, !jQuery.isEmptyObject(exitCondition), {
                            item: exitCondition
                        });
                    } else {
                        this.service.getNode(target, this.setState.bind(this));
                    }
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
                //Hide the clone button if we open event node of alert module or if  a waas asset workflow
                clone_btn.addClass('hide');
            }
            clone_btn.toggleClass('disabled', this.is_new_node);
            node.addClass('open');
            if(this.is_new_node){
                setTimeout(function(){
                    WF_UTILS.allowNodeActions(true);
                },1500);
            }
        }, this));

        $(document).on('click', ".fr-project-visibility li", function () {
            var ele = $(this),
                dropdown = ele.closest('.fr-project-visibility'),
                isPrivateProject = ele.data("filter") === "private";
            dropdown.find('input[type=checkbox]').prop("checked", isPrivateProject).trigger("change");
        });

        $(document).on('change', ".fr-project-visibility input[type=checkbox]", function () {
            var cur_elm = $(this),
                dropdown = cur_elm.closest('.fr-project-visibility'),
                dropdown_ul = dropdown.find("ul");
            var noteIconContainer = dropdown.find(".note-icon-container");
            var iconName = 'ficon-unlock-2';
            if (cur_elm.is(':checked')) {
                var selected_elm = dropdown.find("li[data-filter='private']");
                cur_elm.val(0);
                iconName = 'ficon-private';
                noteIconContainer.addClass('limited')
            } else {
                var selected_elm = dropdown.find("li[data-filter='public']");
                cur_elm.val(1);
                noteIconContainer.removeClass('limited')
            }
            dropdown_ul.find("li,li a").removeClass("active");
            selected_elm.addClass("active").find("a").addClass("active");
            dropdown.find(".project-visibility-label").text(selected_elm.find(".note_type").text());//Updates the selected text
            dropdown.find(".note-icon-container i").removeClass("ficon-private ficon-unlock-2").addClass(iconName);//Updates the selected icon
            dropdown.find("input[type=hidden]").val(cur_elm.val());
            var noteDescription = selected_elm.find('.note_desc').text();
            dropdown.find(".project-visibility-info").attr('title', noteDescription);
        });

        // Add Task rule
        $(document).on('change.filter', '.workflow-task select[name="group_belongs"]', function() {
            var group_id = $(this).val();
            var agent_select = $(this).parents('.workflow-task').find('[name="assign_to"]'),
                workspace_id = $(this).parents('.workflow-task').find('[name="workspace_id"]').val();
            if (workspace_id != 0){
                $.ajax({
                    type: 'GET',
                    data: {workspace_id: workspace_id},
                    url: ItilUtil.createUrl('helpdesk', 'commons', 'group_agents', group_id),
                    contentType: 'application/text',
                    success: function(data){
                        var value = agent_select.val();
                        agent_select.html(data);
                        agent_select.select2('val', value);
                    }
                });
            } else {
                data = '<option value="" class="dd-placeholder">...</option>\n      <option value="0">' + getAddTaskDropdownOptionText('agent') + '</option>\n'
                agent_select.html(data);
                var value = agent_select.parent().find('.task_assign_to').val();
                if(value) {
                    value = value.trim();
                }
                agent_select.select2('val', (value ? value :'none'));
            }
        });

        $(document).on('change.filter', '.workflow-task select[name="workspace_id"]', function(e, callbackFn) {
            var workspace_id = $(this).val();
            var group_select = $(this).parents('.workflow-task').find('[name="group_belongs"]');
            if (workspace_id != 0){
                $.ajax({
                    type: 'GET',
                    url: ItilUtil.createUrl('helpdesk', 'commons', 'workspace_groups', workspace_id),
                    contentType: 'application/text',
                    success: function(data){
                        group_select.html(data);
                        if (callbackFn){
                            callbackFn();
                        }
                        var value = group_select.val();
                        group_select.select2('val', value);
                        group_select.trigger('change');
                    }
                });
            } else {
                data = '<option value="" class="dd-placeholder">...</option>\n  <option value="0">' + getAddTaskDropdownOptionText('group') + '</option>\n'
                group_select.html(data);
                if (callbackFn){
                    callbackFn();
                }
                var value = group_select.val();
                if(value) {
                    value = value.trim();
                }
                group_select.select2('val', (value ? value :'none'));
                group_select.trigger('change');
            }
        });

        jQuery(document).on('click.filter', '.send-email-insert-placeholder', function(ev) {
            var evTarget = jQuery(ev.target),
                select2DropMask = evTarget.parents('.select2-drop-active').siblings('#select2-drop-mask');

            select2DropMask.toggleClass('select2-drop-mask', evTarget.hasClass('active'))
            evTarget.parent('.pill-input').find('.send-email-placeholder-input').focus();	
        })

        jQuery(document).on('click.filter', '.send-email-placeholder-submit', function(ev) {
            var dropdownParent = jQuery(ev.target).parent('.select2-results'),
                placeholderInput = dropdownParent.find('.send-email-placeholder-input'), 
                placeholderVal = placeholderInput.val(),
                emailElement, attendees;

            if(placeholderVal.length) {
                emailElement = dropdownParent.parent().data('select2').container,
                attendees = emailElement.select2('data'),
                attendees.push({id: 'external_emails', type: 'external_emails', name: placeholderVal})
                emailElement.select2('data', attendees);
                jQuery('#select2-drop-mask').addClass('select2-drop-mask');
                dropdownParent.find('.pill-nav').trigger('click');
                jQuery('.x_close').trigger('click');

                
                const parentId = dropdownParent.data('parent-id');
                // Logic to validate email_to field in send email action. When inserting placeholders, it should not allow to save empty email_to field.

                if (parentId) {
                    const parentInput = jQuery('input[data-id="' + parentId + '"]');
                    if(parentInput.hasClass('required')){
                        parentInput.valid();
                    }
                }

            } else if(!placeholderInput.hasClass('error')) {
                placeholderInput.addClass('error');
                jQuery('<label class="error">'+ translate('required_message') +'</label>').insertAfter(placeholderInput);
            }
        });
    }

    // This will gets called only when a node is opened before fetching workflow store data
    methods.openModalWithLoader = function() {
        $(document).on('click.filterEvent', '.node' , $.proxy(function(e){
            var target = $(e.target);
            var node = target.parents('.node');

            window.preOpenedNode = e.target; // used to populate node data, after store is fetched

            // prevent triggering normal node while cloning
            if(jQuery('.copy-source-node').length && (!node.hasClass('copy-source-node') || jQuery('.copy-source-node.open').attr('id') === node.attr('id'))){
                return;
            }

            if(target.hasClass('copy-target-node')){
                node = target;
            }

            if(node.length == 0 || node == undefined || node.hasClass('open')){
                return false;
            }               

            $('body').css({'overflow':'hidden'});

            jQuery('#workflow-modal').modal('show');

            node.addClass('open');
        }, this));
    }

    methods.inactiveEvents = function(){
        $(document).on('keydown', '.dom-value-input, .workflow-label, .filter-form input, .filter-form textarea, .filter-form .redactor_editor', $.proxy(function(e){
            if(e.which == this.keys.LEFT || e.which == this.keys.RIGHT){
                return true;
            }else{
                return false;
            }
        }, this));

        $(document).on('change.filter', '#event_performed_on', function(e){
            if($(e.target).val() == '1'){
                $('.agents').removeClass('hide');
            } else if($(e.target).val() == '0'){
                $('.performer-exclude').show();
            }
        }).trigger('change');

        $(document).on('change.filter', '.cab_agent_select', function(e){
            var el = $(e.target);
            setTimeout(function() {
                if(el.select2('val').length > 1){
                    var sendApprovalMailEl = el.closest('.controls').find('.send_approval_mail');
                    if (sendApprovalMailEl && sendApprovalMailEl.length) return;
                    el.parents('.itil_send_approval_mail').find('.approved_by_cab').removeClass('hide');
                }
            }, 500)
        }).trigger('change');

        $(document).on('keydown.filter', $.proxy(function(e){
            if($(this.modal).is(':visible') && e.which == this.keys.ESCAPE){
                $(this.modal_close).trigger('click');
            }
            if($('.itil_new_dialog').is(':visible') && e.which == this.keys.ESCAPE){
                $('.itil_new_dialog').modal('hide');
                $(this.modal).removeClass('expand has-test-results');
                jQuery('#place-dialog').css('top', '');
            }
        },this));

        // user should be able to see the doc gen errors and click the redirect links in non editable mode also
        // close service items issues modal
        $(document).on('click', '.service-items-issues-modal .x_close', $.proxy(this.closeServiceItemsIssuesModal, this));

        // open service items issues modal
        $(document).on('click', '.trigger-service-items-issues-modal', $.proxy(this.openServiceItemsIssuesModal, this));
    }

    return methods;
})(jQuery);