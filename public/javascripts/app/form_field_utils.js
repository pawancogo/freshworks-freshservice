var FORM_FIELD_UTILS = (function($) {
    var methods = {};
    var D42_INVENTORY_OPTION = 'd42_inventory';

    methods.checkDuplicateChoices = function(dropdownModal) {
    dropdownModal.find("#PropsSubmitBtn").click(function(e) {
        var agentNameList = []
        var reqNameList = []
        var dupName = false;
        var emptyName = false;
        dropdownModal.find(".dropchoice").each(function(i, ele) {
            var choice_row = jQuery(ele);
            var choice_input = choice_row.find('input.field_maxlength');
            var name = jQuery.trim(choice_input.val());
            if(name === "" && choice_row.is(':visible') && !choice_input.hasClass('ticket-customizable-field')) {
                choice_input.addClass("error");
                choice_input.siblings("label.error").removeClass("hide").html(I18n.t("js_translations.change_lifecycle.empty_error"));
                emptyName = true;
            }
            if(name !== "" && !choice_input.hasClass('ticket-customizable-requester')) {
                if(jQuery.inArray(name, agentNameList) == -1) {
                    agentNameList.push(name);
                } else if(choice_row.is(':visible')){
                    choice_input.addClass("error");
                    choice_input.siblings("label.error").removeClass("hide").html(I18n.t("js_translations.change_lifecycle.name_error"));
                    dupName = true;
                }
            }
            if(name !== "" && choice_input.hasClass('ticket-customizable-requester')) {
                if(jQuery.inArray(name, reqNameList) == -1) {
                    reqNameList.push(name);
                } else if(choice_row.is(':visible')){
                    choice_input.addClass("error");
                    choice_input.siblings("label.error").removeClass("hide").html(I18n.t("js_translations.change_lifecycle.empty_error"));
                    emptyName = true;
                }
            }
            });
            if(dupName || emptyName)
                return false;
        });
   }

    methods.sortAlphabetical = function(choices, ascendingButton) {
        var sortedChoices = Array.from(choices).sort(function(inputChoiceA, inputChoiceB) {
            var choiceA = inputChoiceA.querySelector('input').value.toLowerCase();
            var choiceB = inputChoiceB.querySelector('input').value.toLowerCase();

            if(ascendingButton.classList.contains('disabled')){
                return choiceA.localeCompare(choiceB);
            } else {
                return choiceB.localeCompare(choiceA);
            }
        });
        return sortedChoices;
    }   

    methods.sortDropdownChoices = function(choicesContainer,ascendingButton) {
        var choices = choicesContainer.querySelectorAll('fieldset');
        var sortedChoices = FORM_FIELD_UTILS.sortAlphabetical(choices, ascendingButton);
        choices.forEach(choice => choice.remove());
        
        // Append sorted fieldsets back to the container
        sortedChoices.forEach(fieldset => {
            choicesContainer.appendChild(fieldset);
        });
    }

    methods.sortNestedOrder = function(choicesContainer,ascendingButton) {
        var lastelement = choicesContainer.querySelector('li:last-child');
        
        choicesContainer.removeChild(lastelement);
        var choices = choicesContainer.querySelectorAll('li.nested-option');
        var sortedChoices = FORM_FIELD_UTILS.sortAlphabetical(choices,ascendingButton);
       
        sortedChoices.push(lastelement);
        choicesContainer.innerHTML = '';
        sortedChoices.forEach(fieldset => {
           return choicesContainer.appendChild(fieldset);
        });
    }

    methods.toggleSortOrder = function(ascendingButton,descendingButton,sortbtn) {
        let tooltipText;
        // Adding class 'disabled' to ascending btn, when sort button is clicked initially
        if(ascendingButton.classList.contains("disabled") || descendingButton.classList.contains("disabled")) {
            tooltipText = ascendingButton.classList.contains("disabled") ? I18n.t('js_translations.sort_asc_order'): I18n.t('js_translations.sort_desc_order');
            ascendingButton.classList.toggle('disabled');
            descendingButton.classList.toggle('disabled');   
        } else {
            ascendingButton.classList.add('disabled');
            tooltipText = I18n.t('js_translations.sort_desc_order');
        }
        $(sortbtn).attr("title", tooltipText);
    
        if (sortbtn._tippy) {
            sortbtn._tippy.setContent(tooltipText);
            sortbtn._tippy.show();
        } else {
            // Fallback: reinitialize Tippy just in case (optional)
            tippy(sortbtn, {
                content: tooltipText,
                placement: "auto",
                trigger: "manual"
            });
            sortbtn._tippy.show();
        }
    }

    methods.toggleBulkDropdown = function(element) {
        $(element).toggleClass('hide');
        $("#addbulkchoice").toggleClass('hide');
        $('#removebulkchoice').toggleClass('hide');
        $('.bulk-choices').toggleClass('hide');
        $('.bulk-sub-content').toggleClass('hide');
        $('textarea#bulk-add').focus();
        $('.dropdown-wrapper').find('.dropdown-sort-btn-container').toggleClass('hide');
        $('#DropFieldChoices').find('.cf-sort-btn-container').toggleClass('hide');
    }

    methods.addBulkChoicePasteEvent = function(dialogContainer) {
        var $dialogContainer = $(dialogContainer);
        $dialogContainer.on('paste', "#bulk-add", _.debounce(function() {
            var choiceBox = $(this),
                choicesCount = choiceBox.val().split('\n').length;
            choiceBox.next().toggleClass('hide', choicesCount <= 5000);
        }, 200));
    }
    
    methods.changeLookup = function (dialogContainer, radio, fieldCountData) {
        var $dialogContainer = $(dialogContainer);
        if ($(radio).val() === "1") {
             $dialogContainer.find('input[name|="source"]').parent().find(":radio[value='1']").attr("checked",true);
             $dialogContainer.find('input[name|="source"]').parent().find(":radio[value='0']").attr("checked",false);
             $dialogContainer.find('.lookup-source').removeClass('hide');
             $dialogContainer.find('.dropdown-wrapper').addClass('hide');
        } else {
            $dialogContainer.find('input[name|="source"]').parent().find(":radio[value='0']").attr("checked",true);
            $dialogContainer.find('input[name|="source"]').parent().find(":radio[value='1']").attr("checked",false);
            $dialogContainer.find('.lookup-source').addClass('hide');
            $dialogContainer.find('.dropdown-wrapper').removeClass('hide');
        }

        if (fieldCountData.show_field_limit && field_type ==='custom_dropdown') {
            $dialogContainer.find('.field-count-msg').text(I18n.t('js_translations.fields_left', {'count': fieldCountData['fieldsMaxCount'][$(radio).val() === "1" ? 'custom_lookup': 'custom_dropdown']}));
            $dialogContainer.find('.type-count-info').toggleClass('hide', $(radio).val() === "1");
       }

    }

    methods.initLookupFilterBasedOnSubCategory = function($dialogContainer, editData, loadedFilters, isSRLookup, moduleName, moduleArgs, callback) {
        var subDataSourceVal = $dialogContainer.find("select.sub-data-source").val();

        if (typeof subDataSourceVal !== 'undefined') {
            if (typeof (loadedFilters.d42_inventory) !== 'undefined' && typeof (loadedFilters.d42_inventory[subDataSourceVal]) !== 'undefined') {
                FORM_FIELD_UTILS.loadFiltersByConditions(editData, loadedFilters.d42_inventory[subDataSourceVal], loadedFilters, $dialogContainer, isSRLookup, moduleName, moduleArgs);
                FORM_FIELD_UTILS.initConditionCriteria(loadedFilters, $dialogContainer, isSRLookup);
                callback && callback();
            } else {
                //fetch conditions only if its not already loaded
                var data = { module: moduleName };
                $.ajax({
                    url: '/lookup/filters/' + subDataSourceVal,
                    dataType: 'json',
                    data: data,
                    success: function (selectetFilters) {
                            FORM_FIELD_UTILS.loadFiltersByConditions(editData, selectetFilters, loadedFilters, $dialogContainer, isSRLookup, moduleName, moduleArgs);
                            FORM_FIELD_UTILS.initConditionCriteria(loadedFilters, $dialogContainer, isSRLookup);
                            callback && callback();
                    }
                })
            }
        }
    }


    methods.initLookupFiter = function($dialogContainer, editData, loadedFilters, moduleArgs, callback) {
        var is_sr_lookup = false;
        var moduleName = moduleArgs && moduleArgs.module;
        var fieldName = '', catalogItemId;
        if(moduleName === 'service_catalog'){
            is_sr_lookup = moduleArgs.is_sr_lookup;
           catalogItemId = moduleArgs.catalogItemId; 
           fieldName = moduleArgs.fieldName;
           is_sr_lookup = is_sr_lookup && fieldName !== 'requested_for';
        }
        var dataSourceVal = $dialogContainer.find("select.data-source").val();
        var dataSourcetype = $dialogContainer.find("select.data-source option:selected").data("type");
        $dialogContainer.find('.sub-data-source-container').hide();
        if(moduleName === "employee_onboarding" && dataSourcetype === "business_object"){
            var actor_id = jQuery(".actor-tab.active").attr('id');
            if(loadedFilters[dataSourceVal] !== undefined && loadedFilters[dataSourceVal]["eob_actor"] !== actor_id){
                delete loadedFilters[dataSourceVal];
            }
        }
        if(dataSourceVal === D42_INVENTORY_OPTION) {
            $dialogContainer.find('.sub-data-source-container').show();
            FORM_FIELD_UTILS.initLookupFilterBasedOnSubCategory($dialogContainer, editData, loadedFilters, is_sr_lookup, moduleName, moduleArgs, callback);
        } else {
            if (dataSourceVal && typeof dataSourceVal !== 'undefined') {
                if (typeof loadedFilters[dataSourceVal] !== 'undefined') {
                    FORM_FIELD_UTILS.loadFiltersByConditions(editData, loadedFilters[dataSourceVal], loadedFilters, $dialogContainer, is_sr_lookup, moduleName, moduleArgs, dataSourceVal);
                    FORM_FIELD_UTILS.initConditionCriteria(loadedFilters, $dialogContainer, is_sr_lookup);
                    callback && callback();
                } else {
                    //fetch conditions only if its not already loaded
                    var data = { type: dataSourcetype, module: moduleName };
                    if(typeof is_msp_mode !== 'undefined' && is_msp_mode && moduleName === 'ticket'  && moduleArgs.workspaceId) { data.workspace_id = moduleArgs.workspaceId }
                    if (moduleName === 'service_catalog') { data.item_id = catalogItemId }
                    else if(moduleName === "employee_onboarding" && dataSourcetype === "business_object") { data.actor_id = actor_id; }
                    //load only when data source has value 
                    $.ajax({
                        url: '/lookup/filters/' + dataSourceVal,
                        dataType: 'json',
                        data: data,
                        success: function (selectetFilters) {
                             FORM_FIELD_UTILS.loadFiltersByConditions(editData, selectetFilters, loadedFilters, $dialogContainer, is_sr_lookup, moduleName, moduleArgs, dataSourceVal);
                             FORM_FIELD_UTILS.initConditionCriteria(loadedFilters, $dialogContainer, is_sr_lookup);
                             callback && callback();
                        }
                    })
                }
            }
        }
    }

    methods.loadFiltersByConditions = function (editData, selectedFilters, loadedFilters, $dialogContainer, is_sr_lookup, moduleName, moduleArgs, dataSourceVal) {
            var selectedSource = $dialogContainer.find("select.data-source"),
                selectedSourceVal = dataSourceVal || selectedSource.val();
            if(selectedSourceVal === D42_INVENTORY_OPTION) {
                 if(!loadedFilters.d42_inventory) {
                    loadedFilters.d42_inventory = {};
                }
                var subDataSourceVal = $dialogContainer.find("select.sub-data-source").val();
                loadedFilters.d42_inventory[subDataSourceVal] = selectedFilters;
            } else {
                loadedFilters[selectedSourceVal] = selectedFilters;
            }
             FORM_FIELD_UTILS.dataSourcelinks = {};
             FORM_FIELD_UTILS.autocompleteEnabled = [];
             FORM_FIELD_UTILS.excludedFiltersWhenOneFromListSelected = [];
             if(selectedSourceVal === D42_INVENTORY_OPTION) {
                FORM_FIELD_UTILS.excludedFiltersWhenOneFromListSelected = ['type_id', 'physicalsubtype_id', 'virtualsubtype_id'];
             }
             if (selectedFilters.filters) {
                selectedFiltersList = selectedFilters.filters.map(function (e, i) {
                    e.nested_fields = []
                    e.default_field = true;
                    if (e.autocomplete) {
                        FORM_FIELD_UTILS.autocompleteEnabled.push(e.name);
                        FORM_FIELD_UTILS.dataSourcelinks[e.name] = e.link;
                        if(!e.field_option){
                            e.choices = [];
                        }
                    }
                    return e;
                })
            }else{
                selectedFiltersList=[];
            }
            var agentEditData = {};
            var reqEditData = {};
            if(!_.isEmpty(editData) && editData['agent'] !== undefined && editData['requester'] !== undefined){
                agentEditData = editData['agent'];
                reqEditData = editData['requester'];
            }else{
                agentEditData = editData || {};
                reqEditData = editData || {};
            }
            if (typeof (editData) !== 'undefined' && (agentEditData.length > 0 ||reqEditData.length > 0 ) ){
                var agentMetaOptions = {}, reqMetaOptions = {};
                if(agentEditData !== undefined || reqEditData !== undefined){
                    agentEditData.forEach(function (cond, i) {
                        var multiAgentValues = cond.multi_values && cond.multi_values.length > 0 && moduleArgs.isSharedCatalog;
                        if(multiAgentValues) {
                            agentMetaOptions[cond.name] = cond.multi_values;
                        }
                        else if (typeof (cond.display_name) !== 'undefined') {
                            agentMetaOptions[cond.name] = {};
                            agentMetaOptions[cond.name][cond.value] = cond.display_name;
                        }
                    });
                    agentEditData.metaoptions = agentMetaOptions;
                    reqEditData.forEach(function (cond, i) {
                        var multiReqValues = cond.multi_values && cond.multi_values.length > 0 && moduleArgs.isSharedCatalog;
                        if(multiReqValues) {
                            reqMetaOptions[cond.name] = cond.multi_values;
                        }
                        else if (typeof (cond.display_name) !== 'undefined') {
                            reqMetaOptions[cond.name] = {};
                            reqMetaOptions[cond.name][cond.value] = cond.display_name;
                        }
                    });
                    reqEditData.metaoptions = reqMetaOptions;
                }
            }
            var $conditionCriteria = selectedSource.closest('.lookup-source').find('#condition-criteria'),
                $reqConditionCriteria = selectedSource.closest('.lookup-source').find('#req-condition-criteria'),
                conditionOtions = {
                    'ignore_field_types': ['default_change_window', 'default_planned_start_date', 'default_planned_end_date', 'custom_date', 'default_requester', 'default_subject', 'default_description', 'custom_text', 'custom_paragraph'],
                    'fieldsJSON': selectedFiltersList,
                    'captureAutocompleteText': true,
                    'set_data': agentEditData,
                    'meta_data': agentEditData.metaoptions || {},
                    'nestedLocations': ['location_id', 'locations'],
                    'unique_selection': true,
                    'constructOptionsWithModuleInfo': moduleArgs.isSharedCatalog ? ItilUtil.constructOptionsWithClientInfo : null,
                    'getModuleStatusAndName': moduleArgs.isSharedCatalog ? ItilUtil.getclientStatusAndName: null,
                    'generateCustomLabelForSavedConditions': moduleArgs.isSharedCatalog ? ItilUtil.handleDeactivatedClient: null,
                    'searchableFieldsResultsKeyMap': moduleArgs.searchableFieldsResultsKeyMap,
                    'search_urls': FORM_FIELD_UTILS.dataSourcelinks,
                    'searchable_fields':  FORM_FIELD_UTILS.autocompleteEnabled,
                    'validateDeletedFields':  FORM_FIELD_UTILS.autocompleteEnabled,
                    'excluded_filters_when_one_from_list_selected': FORM_FIELD_UTILS.excludedFiltersWhenOneFromListSelected,
                    'multilevel_nested_field': true,
                    ops_list: {
                        'choicelist': moduleArgs.isSharedCatalog ? ['is', 'is_not', 'includes_any', 'does_not_include'] : ['is']
                    }
                }
            if(moduleName == 'ticket' && selectedSourceVal.includes('bo_') ){
                //restricting maximum condition limit to 8 for custom object lookup fields for tickets
                conditionOtions["maxLimit"] = 8;
            }
            $conditionCriteria.conditionFilter(conditionOtions);
            if (is_sr_lookup && $reqConditionCriteria.length > 0){
                $reqConditionCriteria.conditionFilter({
                    'fieldsJSON': selectedFiltersList,
                    'captureAutocompleteText':true,
                    'set_data': reqEditData,
                    'meta_data': reqEditData.metaoptions || {},
                    'nestedLocations': ['location_id', 'locations'],
                    'unique_selection':true,
                    'constructOptionsWithModuleInfo': moduleArgs.isSharedCatalog ? ItilUtil.constructOptionsWithClientInfo : null,
                    'getModuleStatusAndName': moduleArgs.isSharedCatalog ? ItilUtil.getclientStatusAndName: null,
                    'generateCustomLabelForSavedConditions': moduleArgs.isSharedCatalog ? ItilUtil.handleDeactivatedClient: null,
                    'searchableFieldsResultsKeyMap': moduleArgs.searchableFieldsResultsKeyMap,
                    'search_urls': FORM_FIELD_UTILS.dataSourcelinks,
                    'searchable_fields':  FORM_FIELD_UTILS.autocompleteEnabled,
                    'validateDeletedFields': FORM_FIELD_UTILS.autocompleteEnabled,
                    'excluded_filters_when_one_from_list_selected': FORM_FIELD_UTILS.excludedFiltersWhenOneFromListSelected,
                    'multilevel_nested_field': true,
                    ops_list: {
                        'choicelist': moduleArgs.isSharedCatalog ? ['is', 'is_not', 'includes_any', 'does_not_include'] : ['is']
                    }
                });
            }
    }

    methods.initConditionCriteria = function(loadedFilters, $dialogContainer, is_sr_lookup){
            var seletedSource = $dialogContainer.find("select.data-source"),
            selectedSourceVal = seletedSource.val(),
            sameAsAgent = seletedSource.closest('.lookup-source').find('#same-as-agent:checked'),
            mspContactsAndAllUsers = $('.msp_alluser_warning');
            mspContacts = $('.msp_contact_warning');
            mspLocation = $('.msp_location_warning');
            mspDepartment = $('.msp_department_warning');

            var isFiltersPresent = false;
            if(typeof loadedFilters[selectedSourceVal] !== 'undefined') {
                if(selectedSourceVal === D42_INVENTORY_OPTION) {
                    var subDataSourceVal = $dialogContainer.find("select.sub-data-source").val();
                    isFiltersPresent =  typeof loadedFilters.d42_inventory[subDataSourceVal] !== 'undefined' && loadedFilters.d42_inventory[subDataSourceVal].filters.length !== 0;
                } else {
                    isFiltersPresent =  loadedFilters[selectedSourceVal].filters.length;
                }
            }

			if (isFiltersPresent) {
				if(is_sr_lookup !== undefined && is_sr_lookup === true){
					jQuery("#same-as-agent-label, #req-title, #agent-title, #condition-criteria_btn,#condition-criteria,#req-condition-criteria_btn").show();
					(sameAsAgent.length > 0) ? jQuery("#req-condition-criteria").hide() : jQuery("#req-condition-criteria").show()
				}else{
					jQuery("#same-as-agent-label, #req-title, #agent-title, #req-condition-criteria").hide();
					jQuery("#condition-criteria_btn,#condition-criteria").show();
				}
			} else {
					jQuery("#same-as-agent-label, #req-title, #agent-title, #condition-criteria_btn,#condition-criteria,#req-condition-criteria_btn,#req-condition-criteria").hide();
            }
            if(mspContactsAndAllUsers.length) {
                mspContactsAndAllUsers.toggle(selectedSourceVal == lookUpdataSource['requesters'] || selectedSourceVal == lookUpdataSource['all_users'])
            }
            if(mspContacts.length) {
                mspContacts.toggle(selectedSourceVal == lookUpdataSource['requesters'])
                mspLocation.toggle(selectedSourceVal == lookUpdataSource['locations'])
                mspDepartment.toggle(selectedSourceVal == lookUpdataSource['departments'])
            }
    }

    methods.applyFormulaFieldConfigChanges = function (dialogContainer, sourceData, unescapeHtml, additionalProps) {
        dialogContainer.find('#formula_field_config').removeClass('hide');
        dialogContainer.find('#custom_fields_placeholder_container').hide();
        dialogContainer.find('#FieldLabels').show();
        dialogContainer.find('.agent_required, .requester_can_edit').hide();
        if(!additionalProps.hideDisplayToReqApprover) {
            dialogContainer.find('.displayed_to_requester, .displayed-to-approver').show()
        } 
    };

    methods.prepareFormulaFieldData = function (sourceData, sourceField, fieldTypeToOutputTypeMap) {
        var outputType = sourceData.type ? fieldTypeToOutputTypeMap[sourceData.type] : 'text';

        // If backend stores both date & datetime as the same field type, we use field_options.date_only
        // to decide which output_type to show in the formula UI.
        if (outputType === 'date' || outputType === 'date_time') {
            var isDateOnly = sourceData.field_options && sourceData.field_options.date_only === "true";
            outputType = isDateOnly ? 'date' : 'date_time';
        }
        var expressionData = {
            item: {
                data: {
                    output_type: outputType,
                    exp_body: sourceData.field_options.expr || '',
                    help_text: sourceData.field_options.help_text || ''
                },
                label: ''
            }
        };

        var pageType = $(sourceField).data('fresh') ? 'new' : 'edit';
        var isSavedField = sourceData.id && !$(sourceField).data('empty_id');

        var workspaceContext = {
            current: window.currentWorkspace.id
        };

        return {
            expressionData: expressionData,
            pageType: pageType,
            isSavedField: isSavedField,
            workspaceContext: workspaceContext
        };
    };

    methods.integrateExpressionBuilder = function (preparedData, formulaPlaceholders, workspaceContext, module) {
        var expressionData = preparedData.expressionData;
        var pageType = preparedData.pageType;
        var isSavedField = preparedData.isSavedField;

        $('#NewCustomFieldsDialog .slider-panel, [id$="-task-custom-fields-dialog"] .dialog-panel').addClass('expression-builder-modal');

        window.exprBuilderModal = {
            workspace_data: workspaceContext
        };

        jQuery('#formula_field_config').prepend(
            JST['itil/custom-form/template/expr_builder/templates/forms/placeholder']({
                placeholders: formulaPlaceholders,
                context: {
                    module: module || 'service_item',
                    workspace_data: workspaceContext
                }
            })
        );

        jQuery('#formula-expression-container').html(
            JST['itil/custom-form/template/expr_builder/templates/formula_field_expression']({
                node_data: expressionData && expressionData.item && expressionData.item.data,
                page_type: pageType,
                is_saved_field: isSavedField
            })
        );

        handleExpressionModal();
    };

    /**
     * Wrapper function to initialize formula field configuration
     * Orchestrates the three-step process: config changes, data preparation, and expression builder integration
     */
    methods.initializeFormulaFieldConfig = function (options) {
        var dialogContainer = options.dialogContainer;
        var sourceData = options.sourceData;
        var sourceField = options.sourceField;
        var fieldTypeToOutputTypeMap = options.fieldTypeToOutputTypeMap;
        var formulaPlaceholders = options.formulaPlaceholders;
        var unescapeHtml = options.unescapeHtml || window.unescapeHtml;
        var module = options.module || 'service_item';
        var additionalProps = {
            hideDisplayToReqApprover: module === 'task'
        }

        if (!dialogContainer || !sourceData) { return; }

        FORM_FIELD_UTILS.applyFormulaFieldConfigChanges(dialogContainer, sourceData, unescapeHtml, additionalProps);

        var formulaFieldData = FORM_FIELD_UTILS.prepareFormulaFieldData(
            sourceData,
            sourceField,
            fieldTypeToOutputTypeMap
        );

        FORM_FIELD_UTILS.integrateExpressionBuilder(
            formulaFieldData,
            formulaPlaceholders,
            formulaFieldData.workspaceContext,
            module
        );
    };

    methods.hideFormulaFieldConfig = function (dialogContainer) {
        dialogContainer.find('#formula_field_config').addClass('hide');
    };

   return methods;
})(jQuery);
