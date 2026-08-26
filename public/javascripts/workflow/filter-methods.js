// Contains all the functions for filter modal
// Note: this keyword in this file refers to WorkFlowFilter

var FilterMethods = (function($) {
    var methods = {};
    var allowCustomInputDropDownFor = {
      fieldNames: ["add_tag", "subject"],
      fieldTypes: ["custom_text", "custom_paragraph"],
    };
    /** Determines the next type [name, operator, value, value1, value2, from, to] */
    methods.handleNodeType = function(value, type){
        if(this.ruletype == 'condition'){ 
            return FilterMethods.handleCondition.call(this, value, type, this.dom.data);
        }
        else if(this.ruletype == 'event'){
            return FilterMethods.handleEvent.call(this, value, type, this.dom.data);
        }
        else if(this.ruletype == 'action' || this.ruletype === 'orchestration'){
            return FilterMethods.handleAction.call(this, value, type, this.dom.data);
        }
        else{
            return '';
        }
    }

    methods.handleCondition = function(value, type, data, has_multilevel){
        var _condition = data;
        if(type == 'name'){
            if(_condition.domtype == 'checkbox'){ type = 'value'; }
            else if(has_multilevel){ type = 'name'; }
            else{ type = 'operator'; }
            
        }else if(type == 'operator'){ type = 'value';
        }else if(type == 'value'){
            if(['autocomplete_multiple_select', 'multiple_select', 'multiple_select_subconditions', 'autocomplete_multiple_select_subconditions'].includes(_condition.domtype)){
                type = 'value';
                this.dom.asi[0].scrollIntoView();
                FilterMethods.handleOffsetScrollTopBottomForMultiSelect.call(this);

                if(this.dom.dropdown.children().length === 0 && _condition.domtype !== 'autocomplete_multiple_select' && _condition.domtype !== 'autocomplete_multiple_select_subconditions'){
                    this.dom.asi.parent().addClass('prevent');
                }
            }else if(_condition.domtype == 'business_hours_dropdown'){
                if(_condition.business_hours_choices.length == 0){
                    if(this.dom.filter.find('.filter-selected[data-type="value"]').length == 1){
                        type = 'reset';
                    }
                }else{
                    if(this.dom.filter.find('.filter-selected[data-type="value"]').length == 2){
                        type = 'reset';
                    }else{
                        type = 'value';
                    }
                }
            }
            else if (this.isAggregateCondnModule()) {
                type = 'aggregate_condition';
            } else if(_condition.multilevel_key && _condition.choices[0][0] == "choices"){
                type = 'value';
            } else if(type == 'value' && value == 'select_date') {
                type = 'value'; // setting type as value again to replace select date placeholder with datepicker element
            }else{
                type = 'reset';
            }
        }else if(value == 'date' && this.dom.filter.find('.filter-selected').length == 3) {
            type = 'reset'; // setting type as reset once filter equation is configured in filter component
        } else if (type == 'aggregate_condition') {
            type = 'reset'; // Setting the type as reset once the filter equation is configured with aggregator condition
        }

        return type;
    }
    
    methods.handleEvent = function(value, type, data){
        if(data.type == 2){

            if(type == 'name'){ type = 'from'; }
            else if(type == 'from'){ type = 'value1'; }
            else if(type == 'value1'){ type = 'to'; }
            else if(type == 'to'){ type = 'value2'; }
            else if(type == 'value2'){ type = 'reset'; }

        }else if (data.type == 1){

            if(type == 'name'){ type = 'value1'; }
            else if(type == 'value1'){ type = 'reset'; }

        }else if(data.type == 0){

            if(type == 'name'){ type = 'reset'; }
        }

        return type;
    }
    
    methods.handleAction = function(value, type, data){
        if(type == 'name'){
            if(data.domtype != undefined){ type = 'value'; }
            else { type = 'reset'; }
        }else if(type == 'value'){

            if(data.domtype == 'multiple_select' || data.domtype == 'autocomplete_multiple_select' || (data.domtype == 'dependent_multiselect')){
                type = 'value';
                this.dom.asi[0].scrollIntoView();
                FilterMethods.handleOffsetScrollTopBottomForMultiSelect.call(this);

                if(this.dom.dropdown.children().length == 0 && data.domtype != 'autocomplete_multiple_select'){
                    this.dom.asi.parent().addClass('prevent');
                }
            }else if(data.domtype == 'date' && this.dom.filter.find('.filter-selected').length < 2) { 
                type = 'value'; // setting type as value again inorder select placeholders from dropdown field
            }else if(data.domtype == 'date' && this.dom.filter.find('.filter-selected[data-type=value]').attr('value') == 'select_date' && this.dom.filter.find('.filter-selected').length == 2) {
                type = 'value'; // setting type as value again to replace select date placeholder with datepicker element
            }
            else{ type = 'reset'; }
        }

        return type;
    }

    methods.addSubCondition = function(target){
        var parent_wrapper = target.closest('.filter-wrapper');
        var isApplicationUser =  this.module === 'application_user',
        val = isApplicationUser ? target.attr('id') : target.attr('name');
        var obj = { ruletype: 'subcondition', module: this.module, options: subconditions_hash.get(val) };
        var sub_condition_parent = '#subcondition_'+val;
        var item_id = val;
        var condType = target.closest('.filter-wrapper').find('.controls input[name="evaluate_on"]').attr('value');

        if (this.module == 'ticket' || isApplicationUser) {
            target.parent().addClass('hide');
            $('.filter-dropdown').removeClass('inline-block');
        }

        // Setting the item_id with 'all', since all the sub conditions of work_item/pull_request filter are with 'AND' condition
        if (this.isAggregateCondnModule(condType)) {
            item_id = 'all';
        }
        
        if(parent_wrapper.find(sub_condition_parent).length == 0){
            var sub_div = $('<div class="subcondition" data-id="'+val+'" id="subcondition_'+val+'" data-item-id="'+item_id+'"></div>');
            if (this.module == 'ticket' || isApplicationUser) {
                sub_div = sub_div.append('<p class="subcondition_name">'+target.html()+'</p>');
            }
            parent_wrapper.find('.sub_conditions_rules').append(sub_div);
        }
    
        parent_wrapper.find(sub_condition_parent).append($('<div />').addClass('control-group filter-wrapper sub-condition').append(JST[this.templatepath['rule']](obj)));

        var _rule = parent_wrapper.find(sub_condition_parent).find('.filter:last');

        if(parent_wrapper.find(sub_condition_parent).find('.sub-condition').length > 1){
            _rule.prev().append('<span class="and">'+translate('text_and')+'</span>');
        }
        _rule[0].scrollIntoView();
        $(this.modal_body).scrollTop($(this.modal_body).scrollTop() - 50);
        setTimeout(function(){
            _rule.find('.filter-autosuggest').focus(); 
        }, 100);
    }

    methods.searchDropdownOptions = function(dropdown, term, type){
        dropdown.find('.nope').remove();
        var list = dropdown.find('li'),
            has_custom_text_input = dropdown.find('.multi-input').length;
        
        term = term.toUpperCase();

        if(term != '' && !has_custom_text_input){
            list.removeClass('hover matched');
            list.each(function(i,e) {

                if(e.classList.contains('view-all') || e.classList.contains('group-dropdown-header')) { 
                    $(e).removeClass('hide');
                    // For group dropdown, view all options and group header label should not be filtered
                    return;
                }

                var el_text = $(e).text().trim();
                
                if(el_text.toUpperCase().indexOf(term) >= 0){
                    $(e).removeClass('hide');
                }else{
                    $(e).addClass('hide');
                }
            });
            list.not('.hide, .avoid').first().addClass('hover');

            if(type === 'group'){
                dropdown.parent().attr('data-searchValue', term);
                $('.group-dropdown-header').each(function() {
                    var siblings = $(this).siblings('.group-dropdown-child:visible');

                    if (siblings.length > WORKFLOW_CONSTANTS.ACCORDION_PILLS.MAX_ITEM_SHOW_COUNT) {
                        // show view all if visible elements are more than 3
                        siblings.each(function(i, e){
                            if(i > WORKFLOW_CONSTANTS.ACCORDION_PILLS.HIDE_ITEM_COUNT) {
                                $(e).addClass('hide matched');
                            } else {
                                $(e).removeClass('hide');
                            }
                        })
                        $(this).siblings('.view-all').removeClass('hide');
                    } else if(siblings.length <= WORKFLOW_CONSTANTS.ACCORDION_PILLS.MAX_ITEM_SHOW_COUNT && Math.sign(siblings.length) === 1) {
                        // if the visible elements are less than 3 hide the view all
                        $(this).siblings('.view-all').addClass('hide');
                    } else if (!siblings.length) {
                        // if no visible elements hide the view all and hide the header
                        $(this).addClass('hide');
                        $(this).siblings('.view-all').addClass('hide');
                    }
                });
            }

            if(dropdown.find('li:visible').length == 0){
                if(type == 'group'){
                    dropdown.eq(0).append($('<p class="nope" />').text(translate('no_results_found')));
                } else {
                    dropdown.append($('<p class="nope" />').text(translate('no_results_found')));
                }
            }

            if(this.dom.data.domtype == 'dropdown_with_cls'){
                list.addClass('level');
            }

        }else{
            list.removeClass('hide matched');
            if(type === 'group'){ 
                dropdown.parent().removeAttr('data-searchValue');
                $('.group-dropdown-header').each(function() {
                    var siblings = $(this).siblings('.group-dropdown-child:visible');

                    if (siblings.length > WORKFLOW_CONSTANTS.ACCORDION_PILLS.MAX_ITEM_SHOW_COUNT) {
                        // show view all if visible elements are more than 3
                        siblings.each(function(i, e){
                            $(e).toggleClass('hide', i > WORKFLOW_CONSTANTS.ACCORDION_PILLS.HIDE_ITEM_COUNT)
                        })
                        $(this).siblings('.view-all').removeClass('hide');
                    } else if(siblings.length < WORKFLOW_CONSTANTS.ACCORDION_PILLS.MAX_ITEM_SHOW_COUNT && Math.sign(siblings.length) === 1) {
                        // if the visible elements are less than 3 hide the view all
                        $(this).siblings('.view-all').addClass('hide');
                    }
                });
            }
            if(this.dom !== null && this.dom.data.domtype == 'dropdown_with_cls'){
                list.removeClass('level');
            }
        }
    }

    methods.reCalculateDropdownPos = function(){
        var updateDropdownPosition = function(){
            var top = Math.ceil(this.dom.asi.position().top) + this.dom.asi.outerHeight();
            var left = Math.ceil(this.dom.asi.position().left);
            var dropdownWidth = this.dom.dropdown_parent.outerWidth();
            var viewportWidth = $(window).width();
            var padding = 10;

            var inputViewportLeft = this.dom.asi.offset().left;
            var dropdownRightInViewport = inputViewportLeft + dropdownWidth;

            if(dropdownRightInViewport > viewportWidth - padding){
                var overflow = dropdownRightInViewport - (viewportWidth - padding);
                left = left - overflow;

                if(left < 0){
                    left = 0;
                }
            }

            this.dom.dropdown_parent.css({
                top: top,
                left: left
            });
        };
        updateDropdownPosition.call(this);

        $('.multi-input').closest('.filter-dropdown.inline-block').removeClass('inline-block');

        var _temp_func = function(){ 
            // Condition to position the dropdown when the action name is longer
            if(this.dom.data && 
                FilterMethods.canShowCustomInputDropdown.call(this, this.dom.data.field_type, "") &&
                this.dom.parent.find('.filter-selected:first').width() + 320 > this.dom.parent.width()) {
                this.dom.dropdown_parent.closest('.filter-input').addClass('block');
                updateDropdownPosition.call(this);
            } else {
                this.dom.dropdown_parent.closest('.filter-input').removeClass('block');
            }
            
            if(this.dom.data.name === 'add_responder_group') {
                var responder = $('.workflow-form').find(".filter-selected[value='add_responder_group']");
                if(responder.siblings(".filter-selected").length === WORKFLOW_CONSTANTS.MAX_RESPONDER_GROUPS) {
                    responder.siblings('.filter-input').children('.filter-dropdown').removeClass('inline-block');
                } else {
                    this.dom.dropdown_parent.addClass('inline-block').find('li').filter('[name="-1"]').addClass('avoid');
                }
            } else if(this.dom.data.name === 'generate_document') {
                // Prevent choices dropdown from opening if the document generation service item validation is in progress
                if($(this.modal).hasClass('is-modal-busy')) {
                    this.dom.parent.find('.filter-autosuggest').trigger('blur');
                    return;
                }
                this.dom.dropdown_parent.addClass('inline-block').find('li').filter('[name="-1"]').addClass('avoid');
            } else {
                const dropdownParent = this.dom.dropdown_parent.addClass('inline-block');
                if(!(this.dom.data && this.dom.data.field_type == "custom_dropdown")) {
                    dropdownParent.find('li').filter('[name="-1"]').addClass('avoid');
                }
            }
        };
        setTimeout(_temp_func.bind(this));
    }

    methods.handleOffsetScrollTopBottomForMultiSelect = function(){
        var scrollable_height = $(this.modal_body)[0].scrollHeight - $(this.modal_body).height();
        var scroll_top = $(this.modal_body).scrollTop();
        if(scroll_top != scrollable_height){
            $(this.modal_body).scrollTop(scroll_top - 150);
        }else if(this.dom.asi.position().top < 150 && scroll_top == scrollable_height){
            $(this.modal_body).scrollTop(this.dom.asi.offset().top);
        }
    }

    methods.setCurrentTargetElements = function(e){
        var target = $(e.target);
        if (target.hasClass('selected-option-with-client') || target.hasClass('option-error-icon')) {
          target = target.closest('.filter-selected');
        }
        var filter = target.closest('.filter');
        var head = filter.find('.filter-selected[data-type="name"]:visible');
        var parent = filter.closest('.filter-wrapper');
        var field_type = head.data('field_type');   // For reader-cond, to identify the reader data
        var type;
        if(!target.is('.close-pill') || !target.is('.ficon-date')){
            var parent_sub_condition = target.closest('.subcondition');
            if(this.ruletype == 'condition' && target.parents('.sub_conditions_rules').length && parent_sub_condition.length){
                var id = parent_sub_condition.data('id');
                var options = jQuery.extend(true, [], subconditions_hash.get(id));
                this.filter_array = options;
                this.filter_hash = this.addToHash(options);
            }else{
                if(this.ruletype == 'condition'){

                   if (field_type && WF_UTILS.isPrefixedNode(field_type)) {
                        type = head.attr('parent_key');
                        this.setFilters(this.ruletype, type);
                    } else if(this.module == 'ticket') {
                        type = head.attr('parent_key');
                        this.setFilters(this.ruletype, _.contains(['ticket', 'requester', 'requested_for', 'alert', 'workspace', String(window.SUBFLOW.NODE_RANGE_ID)], type) ? type : 'ticket');
                    }
                    else {
                        this.setFilters(this.ruletype, head.attr('parent_key') || this.module);
                    }
                    var evaluate_on = head.attr('parent_key') || parent.find('input[name="evaluate_on"]').val();
                    parent.closest('.filter-wrapper.condition').find('[name="evaluate_on"]').val(evaluate_on);
                }else if(this.ruletype == 'action'){
                    var associated_dropdown = this.store.associated_dropdown[this.module];
                    var associated_dropdown_selected = $('#action_performed_on').val();
                    
                    if(associated_dropdown_selected == this.module){
                        this.setFilters(this.ruletype, this.module);
                    }else if(associated_dropdown && associated_dropdown[1] != undefined && associated_dropdown_selected != this.module){
                        this.setFilters(this.ruletype, associated_dropdown_selected);
                    }
                }else{
                    this.setFilters(this.ruletype);
                }
            }
        }

        var filterHash = this.filter_hash.get(head.attr('value'));
        if (window.approvalMailGroupEnabled && !filterHash) {
            var filterHashKey = head.attr('value');
            if (filterHashKey === 'request_for_approval') {
                filterHash = this.filter_hash.get('send_approval_mail').meta.filter;
            }
        }

        this.dom = {
            data: (_.include(WORKFLOW_CONSTANTS.CUSTOM_FILTER_MODAL, this.ruletype)) ?
                    "" :  this.updateDomtype(filterHash, parent, field_type),
            id: parent.attr('data-id'),
            target: target,
            filter: filter,
            // tail stores the last data type including dom element(input, textarea)
            tail: filter.find('.filter-selected:last').data('type'),
            // etail stores the last data type excluding dom element(input, textarea) 
            // useful in edit case or once a filter is valid because in both the cases the dropdown data-type is set to ''
            etail: filter.find('.filter-selected').not('.filter-dom').last().data('type'),
            asi: filter.find('.filter-autosuggest'),
            asi_parent: filter.find('.filter-input'),
            dropdown: filter.find('.filter-dropdown ul'),
            dropdown_parent: filter.find('.filter-dropdown ul').parent(),
            parent: parent
        };
    }

    methods.openSelectedFilter = function (){
        var selected = this.dom.target;
        this.dom.asi_parent.addClass('detached').detach().insertBefore(this.dom.target);
        this.dom.target.hide();
        this.dom.asi_parent.removeClass('prevent');
        if(this.ruletype == 'condition' && this.empty_condition_options.indexOf(this.dom.target.attr('value')) != -1) {
            this.postPopulate(this.dom.dropdown, 'operator', this.dom.data);
        }
        else {
            this.postPopulate(this.dom.dropdown, this.dom.target.data('type'), this.dom.data);
        }

        this.dom.asi.focus();
        var li_selected = this.dom.dropdown.children().removeClass('hover').filter('[name="'+selected.attr('value')+'"]');
        li_selected.addClass('hover');
        if(li_selected[0] != undefined){
            setTimeout(function(){ li_selected[0].scrollIntoView() }, 100);
        }
    }

    // Function to check if the custom input component can be rendered
    methods.canShowCustomInputDropdown = function(fieldType, name) {
        if (name == 'filter-date') return false;
        else if (name == 'multilevel') return true;

        var self = this;
        return (self.ruletype === 'action') && (self.hasChoice(fieldType, self.custom_field_types) ||  (name && _.include(allowCustomInputDropDownFor.fieldNames, name)));
    }

    // Function to construct input box for multilevel key
    methods.constructCustomInputDropdown = function(domtype, parent, selected, val) {
        var placeholder, type, value;
        if (_.include(['text', 'paragraph'], domtype)){
            placeholder = translate('enter_text_placeholder');
        }else if (domtype == 'number'){
           placeholder = translate('enter_number_placeholder');
           type = "text";
           value = val.trim();
        }

        if(domtype == "text")
            var $input = '<input class="multi-input insert-placeholder-target" value="'+val.trim()+'" type="text" data-type="value" custom-type="custom-multi-input" name="text-value" placeholder="'+ placeholder +'" class="required '+ domtype+ ' dom-value-input"/>';
        else if(domtype == "number")
            var $input = '<input class="multi-input insert-placeholder-target" value="'+value+'" type="'+type+'" data-type="value" custom-type="custom-multi-input" name="num-value" placeholder="'+ placeholder +'" class="required '+ domtype+ ' dom-value-input"/>';
        else if (domtype == "paragraph")
            var $input = '<textarea class="multi-input insert-placeholder-target" custom-type="custom-multi-input" name="value" data-type="value" placeholder="'+ placeholder +'" class="required '+ domtype+ ' dom-value-input">'+ val.replace(/^\s+/g, '') +'</textarea>';
        
        var $ul = jQuery('<ul class="pill-list"></ul>'),
            $top = parent.closest('.filter-dropdown'),
            parentTitle = selected.text().trim(),
            multilevelKey = selected.data('node_id') || selected.attr('multilevel'),
            li = '',
            $head = jQuery('<li class="pill-nav"><i class="ficon-arrow-left mr8"></i>'+parentTitle+'</li>');
        
        $ul.append($head);
        li += '<li class="pill-input">'+$input+'<a class= "l_placeholder">'+translate('insert_placeholder')+'</a>'+'</li>';
        li += '<li class="pill-submit btn btn-primary">'+ translate('submit') +'</li>';
        $ul.append(li);
        parent.hide();
        $top.append($ul);
    }

    // Function to set choices to support custom input component
    methods.setCustomInputCompChoice = function(data, choices) {
        if(_.include(allowCustomInputDropDownFor.fieldTypes, data.field_type) || _.include(allowCustomInputDropDownFor.fieldNames, data.name)){
            FilterMethods.removeNoneFromList(choices);
            choices.unshift(["",translate('enter_text_placeholder'), "multilevel"]);
            data.domtype = 'dropdown';
        }
        else if(data.field_type == 'custom_number'){
            FilterMethods.removeNoneFromList(choices);
            choices.unshift(["", translate('enter_number_placeholder'), "multilevel"]);
            data.domtype = 'dropdown';
        }
        else if(data.field_type == 'custom_date' && this.ruletype == 'action') {
            FilterMethods.removeNoneFromList(choices);
            FilterMethods.constructDateInputChoices(choices)
            // NOTE: System date field dropdown functionality is not implemented for Alert and Asset Inventory.
            // We are hiding only the System dropdown for Alert and Asset Inventory until the functionality is implemented.
            if (workflow_module !== 'alert' && !window.isWaasBasedAssetWorkflow) {
                choices.unshift(["system", translate('system'), "multilevel"]);
            }
            choices.unshift(["select_date", translate('enter_date_placeholder'), "multilevel-select-date"]);
            data.domtype = 'dropdown';
        }
    }

    methods.constructDateInputChoices = function(choices) {
        switch (workflow_module) {
            case 'ticket':
                if (!isMspModule && workflowModal.showLocalActions()) {
                    choices.unshift(["sr_fields", translate('sr_fields'), "serviceItemLookup multilevel"]);
                }
                if (!_.isEmpty(workflowModal.store.multilevel_conditions_date.filter(function(item) { return item.name === 'requester' }))) {
                    if (!isMspModule) {
                        choices.unshift(["requested_for", translate('requested_for_fields'), "multilevel"]);
                    }
                    choices.unshift(["requester", translate('requester_fields'), "multilevel"]);
                }
                choices.unshift(["ticket", translate('ticket_fields'), "multilevel"]);
                break;
            case 'problem':
                choices.unshift(["problem", translate('problem_fields'), "multilevel"]);
                break;
            case 'change':
                if (!_.isEmpty(workflowModal.store.multilevel_conditions_date.filter(function(item) { return item.name === 'requester' }))) {
                    choices.unshift(["requester", translate('requester_fields'), "multilevel"]);
                }
                choices.unshift(["change", translate('change_fields'), "multilevel"]);
                break;
            case 'release':
                choices.unshift(["release", translate('release_fields'), "multilevel"]);
                break;
            case 'task':
                var parent_entity = workflowPristineData.task_parent_entity;
                if ($('#action_performed_on').val() === 'task') {
                    choices.unshift(["task", translate('task_fields'), "multilevel"]);
                }
                choices.unshift([parent_entity, translate(parent_entity + "_fields"), "multilevel"]);
                break;
            case 'asset':
                choices.unshift(["asset", translate(window.isWaasBasedAssetWorkflow ? `inventory_fields` : 'asset_fields'), "multilevel"]);
                break;
            case 'alert':
                choices.unshift(["alert", translate('alert_fields'), "multilevel"]);
                break;
        }
    }

    methods.removeNoneFromList = function(choices) {
        $.each(choices, function(index, choice) {
            if(choice && choice[0] == '') {
                choices.splice(index, 1);
            }
        })
    }

    // Function to construct fields as pills for multilevel key(dot walk component)
    methods.constructNestedWindow = function(options, parent, selected, $parentID, $nodeID, node_type, ruletype) {
        var $ul = node_type == 'parser' ? jQuery('<ul class="pill-list pill-parser"></ul>') : jQuery('<ul class="pill-list"></ul>'),
            $top = parent.closest('.filter-dropdown'),
            parentTitle = selected.text().trim(),
            multilevelKey = selected.data('node_id') || selected.attr('multilevel'),
            $parentID = $parentID || "",
            $nodeID = $nodeID || '',
            li = '',
            $head = jQuery('<li class="pill-nav"><i class="ficon-arrow-left mr8"></i>' + parentTitle + '</li>');
        $ul.append($head);
        if (node_type == 'parser') {
            $.each(options, function(k, v) {
                var f_value = '';
                var translated_type =  I18n.t('js_translations.workflow_parser.json_table.type_list.'+v.type);
                if (ruletype == 'condition' && _.include(WORKFLOW_CONSTANTS.PARSER_COLLECTION_TYPES, v.type)) {
                    f_value = 'avoid parser_parent disabled';
                }
                li += '<li class="pill parser multilevel-opt ' + f_value + '" data-parent-value="' + $nodeID + '"data-parser_type=" '+ translated_type + '"data-path=" '+ v.name + '" data-parent-key="' + $parentID + '" multilevel=true multilevel_key="' + parentTitle + '" key="' + parentTitle + '" name="' + v.name + '" type="' + multilevelKey + '" style="margin-left:' + (v.indent) * 20 + 'px">' + DOMPurify.sanitize(v.value) + '</li>';
            });
        } else {
            $.each(options, function(k, v) {
                if (v.value == "<hr/>") {
                    li += '<li class="avoid" name="' + v.name + '">' + DOMPurify.sanitize(v.value) + '</li>';
                }else if(v.name == 'workspace_id' && workflowModal.workspace_data.current !== workflowModal.workspace_data.global){
                    return;
                } else {
                    var webreq_class = '', domtype = v.domtype;
                    if(node_type === 'webrequest' && ruletype === 'condition' && v.name !== 'status_code'){
                         webreq_class = 'avoid webreq_resp disabled';
                    } else if (node_type === 'reader' && ruletype === 'condition' && v.id === 'custom_fields') {
                        webreq_class = ' avoid reader_json_resp '
                    } else if(v.name == 'sr_custom_fields') {
                        webreq_class = 'serviceItemLookup';
                    } else if (v.operatortype == 'date' && v.effective_domtype) {
                        domtype = v.effective_domtype;
                    } else if (v.operatortype == 'reader') {
                        domtype = v.domtype;
                    }
                    //  Archived fields excluded
                    if(v.state !== 2) {
                        li += '<li class="pill multilevel-opt ' + (v.disabled ? 'disabled ' : '') + webreq_class + '" data-parent-value="' + $nodeID + '" data-parent-key="' + $parentID + '" multilevel=true multilevel_key="' + parentTitle + '" key="' + parentTitle + '" name="' + v.name + '" type="' + multilevelKey + '" domtype="' + domtype + '">' + DOMPurify.sanitize(v.value) + '</li>';
                    }
                }
            })
        }
        $ul.append(li);
        parent.hide();
        $top.append($ul);
    }

    // Constructing multilevel fields(dot walk component for Condition)
    methods.constructMultilevelConditions = function() {
        var self = this,
            options = [];
        $.each(this.store.condition, function(k, v) {
            /* For WAAS Asset Workflow, the label  should be device or resource or asset based on the workflowAssetType */
            var labelKey=window.isWaasBasedAssetWorkflow ? window.workflowAssetType : k; 
            var _option = {
                'name': k,
                'multilevel': true,
                'label': translate(labelKey+ '_fields') ||  (labelKey + ' fields').toLowerCase().fs_capitalize(),
                'choices': self.store['condition'][k]
            };
            options.push(_option);
        });
        return options
    }

    methods.constructMultilevelConditionsForDateFields = function() {
        var self = this,
            options = [
                { 'name': 'select_date', 'multilevel': false, 'label': translate('enter_date_placeholder') }
            ];

        // NOTE: System date field dropdown functionality is not implemented for Alert and Asset Inventory.
        // We are hiding only the System dropdown for Alert and Asset Inventory until the functionality is implemented.
        if (workflow_module !== 'alert' && !window.isWaasBasedAssetWorkflow) {
            options.push({ 'name': 'system', 'multilevel': true, 'label': translate('system'), 'choices': {'options': [{'name': 'current_date', 'value': translate('current_date'), 'domtype': 'date'}]}})
        }
        
        if (workflow_module == 'ticket' && !isMspModule && workflowModal.showLocalActions()) {
            options.push({ 'name': 'sr_fields', 'multilevel': false, 'label': translate('sr_fields') });
        }

        $.each(this.store.condition, function(k, _v) {
            var choices = _.filter(self.store['condition'][k].options, function(option) { return option.domtype == 'date' || option.domtype == 'date_time' || option.name == -1});
            if (workflowModal.workload_management_enabled  && workflow_module == 'ticket') {
                // In condition node, ticket due by is currently saved as 'Hours since ticket overdue', this can be removed after updating it to 'Due date'
                choices.push({ name: 'due_by', value: translate('ticket_due_date'), domtype: 'date_time', operatortype: 'date', effective_domtype: 'date_time' });
            }
            if (choices) {
                var isPresent = false;

                for (var i = 0; i < choices.length; i++) {
                    if (choices[i].domtype == 'date' || choices[i].domtype == 'date_time') {
                        isPresent = true;
                        break;
                    }
                }
                if (isPresent) {
                    var date_condition = { options: choices };
                    var labelKey=window.isWaasBasedAssetWorkflow?'inventory':k; 
                    var _option = {
                        'name': k,
                        'multilevel': true,
                        'label': translate(labelKey + '_fields') ||  (labelKey + ' fields').toLowerCase().fs_capitalize(),
                        'choices': date_condition
                    };
                    options.push(_option);
                }
            }
        });
        return options
    }

    // Constructing webrequest node details
    methods.formatWebReqData = function(form_json, forTestParams){
         var webreq = jQuery('.webrequest');
         form_json['request_type'] = parseInt(form_json['request_type']);
         if(webreq.find('.credential-select').length > 1){
            form_json['credential_id'] = form_json.credential_id;
            form_json['credential_display_name'] = webreq.find('#credential_id').select2('data')['name'];
         }
         form_json['authentication'] = {}
         if(form_json.credential_id === '-1'){
            form_json['authentication']['auth_type'] = parseInt(form_json['auth_type']);
            if(form_json['auth_type'] == '1' || form_json['auth_type'] == '2'){
                form_json['authentication']['auth_key'] = form_json['auth_key'];
                form_json['authentication']['auth_value'] = form_json['auth_value'];
            }
         }
         WORKFLOW_CONSTANTS.WEBREQUEST_KEYS_DELETION.each(function(key){
            delete form_json[key];
         });
         var headersHash = {};
         webreq.find('.list-header-rows .header_data_row').each( function(index, element){
              headersHash[jQuery(element).find('.header_key_specific').val()] = jQuery(element).find('.header_value_specific').val();
         });
         form_json['headers'] = headersHash;
         FilterMethods.formatTestParamData(form_json, forTestParams);
         delete form_json.authenticity_token;
    }

     // Constructing timer node details
    methods.formatTimerData = function(form_json){
        var timer = jQuery('.workflow-form.timer');
        form_json['evaluate_on'] = workflow_module;
        form_json['name'] = 'time_node';
        form_json['time'] = {};
        form_json['time']['value'] = parseInt(timer.find('#timer_pause_for').val());
        form_json['time']['format'] = form_json['pause_for_format'];
        var based_on = form_json['based_on'];
        form_json['based_on'] = {};
        form_json['based_on']['value'] = based_on;
        if(based_on === WORKFLOW_CONSTANTS.TIMERNODE['based_on']['business_hours']){
            form_json['based_on']['type'] = form_json['based_on_type'];
            if(form_json['based_on_type'] === WORKFLOW_CONSTANTS.TIMERNODE['based_on_type']['manual_bh']){
                form_json['based_on']['type_id'] = form_json['based_on_id'];
            }
        }
        delete form_json['pause_for_format'];
        delete form_json['based_on_type'];
        delete form_json['based_on_id'];
        delete form_json.authenticity_token;
    }
    // Constructing expression node details
    methods.formatExpNodeData = function(form_json, node_type, forTestParams){
         FilterMethods.formatTestParamData(form_json, forTestParams);
         if(node_type == 'condition'){
            form_json.output_type = 3;
         }
         delete form_json.authenticity_token;
    }

    methods.formatTimeInfo = function(form_json) {
        var time_service = new WFTIMEService();
        formatted_time = time_service.toTwentyFourHrFormat(form_json.time);
        formatted_time = formatted_time.split(':');
        form_json['hour'] = parseInt(formatted_time[0]);
        form_json['minute'] = parseInt(formatted_time[1]);
    }

    methods.formatDateInfo = function(form_json) {
        var date = new Date(form_json['schedule_date']);
        form_json['date'] = date.getDate();
        form_json['month'] = date.getMonth() + 1;
        form_json['year'] = date.getFullYear();
    }

    methods.formatSchData = function(form_json, keys) {
        Object.entries(form_json).each(function(pair) {
            var key = pair[0];
            if (!keys.include(key)) {
                delete form_json[key];
            }
        });
    }

    methods.formatScheduleNodeData = function(schedule_form, form_json) {
        var schedule_type = form_json.schedule_type, schedule_keys = ['type', 'hour', 'minute', 'timezone'];
        form_json['type'] = parseInt(form_json['schedule_type']);
        switch(schedule_type) {
            case WORKFLOW_CONSTANTS.SCHEDULE_TYPE_HASH['daily']:
                break;
            case WORKFLOW_CONSTANTS.SCHEDULE_TYPE_HASH['weekly']:
                schedule_keys = schedule_keys.concat(['weekdays']);
                form_json['weekdays'] = schedule_form.find('select[name=weekdays]').val();
                form_json['weekdays'] = form_json['weekdays'].map(function(val) { return parseInt(val) });
                break;
            case WORKFLOW_CONSTANTS.SCHEDULE_TYPE_HASH['monthly']:
                schedule_keys = schedule_keys.concat(['months', 'date']);
                form_json['date'] = parseInt(form_json['day_of_month']);
                form_json['months'] = schedule_form.find('select[name=months]').val();
                form_json['months'] = form_json['months'].map(function(val) { return parseInt(val) });
                break;
            case WORKFLOW_CONSTANTS.SCHEDULE_TYPE_HASH['once']:
                schedule_keys = schedule_keys.concat(['date', 'month', 'year']);
                methods.formatDateInfo(form_json);
                break;
        }
        
        methods.formatTimeInfo(form_json);
        methods.formatSchData(form_json, schedule_keys);
    }

    // helper to unwrap "[Lx.counter]" → "Lx.counter"
    methods.unwrapLoopCounter = function(str) {
        if (typeof str !== 'string' || str.indexOf('[') === -1) return str;
        return str.replace(/\[\s*(L\d+\.counter)\s*\]/g, '$1');
    }

    // recursive replacer, skips "title" and "test_params", in-place mutation
    methods.deepUnwrapLoopCounter = function(obj, keys) {
        var allowedIds = {};
        for (var k = 0; k < keys.length; k++) {
            var keyStr = keys[k];
            var idMatch = keyStr.match(/L(\d+)\.counter/);
            if (idMatch) allowedIds[idMatch[1]] = true;
        }

        function unwrapInplace(o) {
            if (Array.isArray(o)) {
                for (var i = 0; i < o.length; i++) {
                    o[i] = unwrapInplace(o[i]);
                }
            } else if (o !== null && typeof o === 'object') {
                Object.keys(o).forEach(function(k) {
                    if (!['title', 'test_params'].includes(k)) {
                        const keyHasPlaceholder = k.indexOf('{{') !== -1;
                        if (keyHasPlaceholder) {
                            o[unwrapInplace(k)] = unwrapInplace(o[k]);
                            delete o[k];
                        } else {
                            o[k] = unwrapInplace(o[k]);
                        }
                    }
                });
            } else if (typeof o === 'string' && o.indexOf('{{') !== -1 && /\[\s*L\d+\.counter\s*\]/.test(o)) {
                o = o.replace(/\[\s*L(\d+)\.counter\s*\]/g, function(match, id) {
                    return allowedIds[id] ? ('L' + id + '.counter') : match;
                });
            }
            return o;
        }

        return unwrapInplace(obj);
    }

    methods.formatTestParamData = function(form_json, forTestParams) {
        var params = {};
        var loopCounterKeys = [];
        jQuery('#test-params').find('tbody tr').each(function(index, element) {
            var el = jQuery(element);
            var key = el.find('.test_specific_key').val();

            // remove brackets for test flows if window.isLoop and key matches pattern
            if (window.isLoop && forTestParams && /\[L\d+\.counter\]/.test(key)) {
                loopCounterKeys.push(key);
                key = methods.unwrapLoopCounter(key);
            }
            params[key] = el.find('.test_specific_value').val();
        });
        form_json['test_params'] = params;
        // deep unwrap only if keys exist
        if (loopCounterKeys.length > 0) {
            methods.deepUnwrapLoopCounter(form_json, loopCounterKeys);
        }
    }

    methods.fetchModuleSpecific = function() {
        var moduleVals = {};
        jQuery('.module-specific-ids').each(function(index, ele) {
            var moduleValue = jQuery(ele).data('module-specific');
            var moduleContent = moduleValue.split('-');
            var moduleName = moduleContent[0];
            var moduleVal = moduleContent[1];
            if(!moduleVals[moduleName]) {
                moduleVals[moduleName] = {};
            }
            moduleVals[moduleName][moduleVal] = true;
        });
        var moduleIds = Object.keys(moduleVals);
        moduleIds.forEach(function(module) {
            var moduleArrIds = Object.keys(moduleVals[module]);
            if(moduleArrIds.length) {
                jQuery.ajax({
                    type: 'GET',
                    url: WORKFLOW_CONSTANTS.AUTOCOMPLETE_URL_MAP[module] + '?ids=' + moduleArrIds.join(","),
                    success: function(result) {
                        var data = result[module.split('_')[0] + 's'];
                        if(module === 'service_id') {
                            data = _.map(data, function(service) {
                                return {
                                    id: service.display_id,
                                    name: service.name
                                };
                            });
                        }
                        if(data.length) {
                            data.forEach(function(value) {
                                var parentEle = jQuery('.module-specific-ids[data-module-specific="' + module + '-' + value.id + '"]');
                                parentEle.find('.module-value').text(value.name);
                                parentEle.find('.module-input-value').val(value.name);
                            })
                        }
                    }
                })
            }
        });
    }

    methods.updateCustomFieldDomMeta = function(dom, ruletype) {
        var controls = dom.filter.closest('.controls');
        var domData = dom.data;

        controls.find('.dom_type').val(domData.domtype || '');
        if (domData.field_type !== undefined && (ruletype !== 'action' || domData.domtype !== 'date' || workflow_module === 'alert')) {
            controls.find('.custom_field_type').attr('name', 'field_type').val(domData.field_type);
            return;
        } 
        controls.find('.custom_field_type').attr('name', '').val('');
    }

    methods.padDateValueForD42 = function(dateValue) {
        if (!dateValue || typeof dateValue !== 'string') return dateValue;
        
        var dateFormats = [
            { input: 'D MMM, YYYY', output: 'DD MMM, YYYY' },
            { input: 'MMM D, YYYY', output: 'MMM DD, YYYY' },
            { input: 'YYYY, MMM D', output: 'YYYY, MMM DD' }
        ];
        
        for (var i = 0; i < dateFormats.length; i++) {
            var parsedDate = moment(dateValue, dateFormats[i].input, true);
            if (parsedDate.isValid()) {
                return parsedDate.format(dateFormats[i].output);
            }
        }
        
        return dateValue;
    }

    return methods;
})(jQuery);