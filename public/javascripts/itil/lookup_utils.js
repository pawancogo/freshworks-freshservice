var FETCH_LOCATIONS_URL = API_V2_PATH + '/locations/hierarchy_list';

var LookupUtils = (function($) {
    var methods = {};

    methods.handleLookUpAutoComplete = function(elem, multiple, placeholder, fieldHashOptions, customLookupFlag) {
        lookupOption = function(entity) {
            if (entity.value) {
                return "<div class='select2-result-lookup clearfix'>" + "<span class='select2-result-agent-meta'></span>" + "<span class='option-lookup-email'>" + LookupUtils.escape_tags(entity.value) + "</span></div>";
            }
        }

        lookupOptionResult = function(entity) {
            //Below change is for showing Asset Tag and Serial Number in Asset Lookup Fields
            if (entity.asset_tag || entity.serial_number) {
                return "<div class='select2-result-lookup clearfix'>" + "<span class='select2-result-agent-meta'></span>" + "<span class='option-lookup-email'>" + LookupUtils.escape_tags(entity.value) + "</span> <div><span class=''>" + I18n.t('js_translations.cmdb.asset_tag') + "</span>: <span class='option-lookup-email'>" + LookupUtils.escape_tags(entity.asset_tag || '-') + "</span> <span class=''>" + I18n.t('js_translations.cmdb.serial_number') + "</span>: <span class='option-lookup-email'>" + LookupUtils.escape_tags(entity.serial_number || '-') + "</span> </div></div>";
            } else if (entity.value) {
                return "<div class='select2-result-lookup clearfix'>" + "<span class='select2-result-agent-meta'></span>" + "<span class='option-lookup-email'>" + LookupUtils.escape_tags(entity.value) + "</span></div>";
            }
        }
        var lookupAutoCompleteUrl = '/lookup_choices';
        var lookup_field_value = JSON.parse(elem.attr('lookup_value'));
        var input_too_short = elem.attr('input_short_message');
        elem.select2({
            dropdownCssClass: 'lookup-search',
            containerCssClass: 'lookup-search-container',
            minimumInputLength: 2,
            formatInputTooShort: input_too_short,
            ajax: {
                url: lookupAutoCompleteUrl,
                quietMillis: 250,
                dataType: 'json',
                data: function(params) {
                    var searchParam = {
                        q: params, // search term
                        field_name: this.attr('data-field-name'),
                        module: this.attr('data-module-name')
                    }, dataFieldSource = this.attr('data-field-source');

                    if (dataFieldSource == 'assets'){
                        searchParam['workspace_id'] = this.attr('data-ws-id')
                    }

                    var autoCompleteQueryParamsByWorkspaceStrategy = {};
                    if (window.WorkspaceStrategiesUtils && window.WorkspaceStrategiesUtils.getAutoCompleteQueryParams && this.attr('data-is-scoped-to-workspace') === 'true') {
                        autoCompleteQueryParamsByWorkspaceStrategy = window.WorkspaceStrategiesUtils.getAutoCompleteQueryParams({
                            strategy: (window.account_attributes && window.account_attributes.mode) || null,
                            entity: dataFieldSource,
                            workspaceId: this.attr('data-ws-id')
                        });
                    }

                    Object.assign(searchParam, autoCompleteQueryParamsByWorkspaceStrategy);

                    //checking the field is custom object lookup field
                    //currently, it is available for both tickets and changes.
                    if(customLookupFlag && dataFieldSource.includes('bo_')) {
                        var moduleFormJsonData = this.closest('form').serializeJSON(), 
                            conditionAddedInFields ={}, moduleFormCustomFields ={}, 
                            //conditions added in bo lookup field
                            fieldConditions = this.attr('data-condition').split(',');

                        //modifying schedular custom object lookup fields query hash 
                        if("itil_schedule" in moduleFormJsonData) {
                            moduleFormJsonData = moduleFormJsonData.itil_schedule.handler_attributes.handler_data.helpdesk_ticket;
                        }
                        //modifying form templates custom object lookup fields query hash 
                        else if("itil_form_template" in moduleFormJsonData) {
                            moduleFormJsonData = moduleFormJsonData.template_data;
                        } 
                        //modifying v1 portal custom object lookup fields query hash 
                        else if("helpdesk_ticket" in moduleFormJsonData) {
                            moduleFormJsonData = moduleFormJsonData.helpdesk_ticket;
                        }
                        // modifying change custom object lookup query hash
                        else if("itil_change" in moduleFormJsonData) {
                            moduleFormJsonData = moduleFormJsonData.itil_change;
                        }

                        moduleFormCustomFields = moduleFormJsonData && (moduleFormJsonData.custom_field || moduleFormJsonData.custom_field_attributes) || {};

                        fieldConditions.forEach( (field) => {
                          if (moduleFormJsonData[field]) {
                            conditionAddedInFields[`field_hash[${field}]`] = moduleFormJsonData[field]
                          } else if(moduleFormCustomFields[field]) {
                            conditionAddedInFields[`field_hash[${field}]`] = moduleFormCustomFields[field]
                          } else if(fieldHashOptions && fieldHashOptions[field]) {
                            /**
                             * This block exclusively handles ticket updates
                             * As the form lacks requester/subject information, if there are any conditions in the custom object lookup, this block is necessary to display the correct custom object.
                             */
                            conditionAddedInFields[`field_hash[${field}]`] = fieldHashOptions[field]
                          }
                        });                    
                        Object.assign(searchParam, conditionAddedInFields);
                    }
                    return searchParam;
                },

                results: function(data) {
                    var filteredData = data.results;
                    if (window.businessRulesFormValidator !== undefined) {
                        var fieldName = jQuery('.select2-dropdown-open').next('.autocomplete_dropdown').attr('data-field-name');
                        filteredData = window.businessRulesFormValidator.applyPopulateRemoveOnAjaxResponse(fieldName, filteredData);
                    }
                    return {
                        results: filteredData
                    };
                }
            },
            placeholder: placeholder,
            multiple: multiple,
            allowClear: true,
            closeOnSelect: true,
            triggerChange: true,
            initSelection: function(element, callback) {
                var lookup_field_value = JSON.parse(element.attr('lookup_value'));
                if (multiple && lookup_field_value && Array.isArray(lookup_field_value)) {
                    callback(lookup_field_value);
                } else if (lookup_field_value && typeof lookup_field_value == 'object') {
                    callback({ id: lookup_field_value.id, value: lookup_field_value.value });
                }
            },
            escapeMarkup: function(markup) {
                return markup;
            },
            formatSelection: lookupOption,
            formatResult: lookupOptionResult,
        }).select2('val', []);
    };

    methods.handleLocLookUpAutoComplete = function(elems, options) {
        elems.each(function() {
            var elem = jQuery(this);

            elem.append(options);
            elem.select2(
                jQuery.extend({ minimumResultsForSearch: 10, dropdownOffset: true }, elem.data())
            ).select2('val', JSON.parse(elem.attr('lookup_value')))
            if(!elem.hasClass('change_filter')){
                elem.trigger('change');
            }
        });
    };

    methods.lookupAutocompleteChoices = function(ticketCustomLookupFlag, fieldHashOptions) {
      var $inputLookupAutocomplete = jQuery("input.lookup-autocomplete").not('.search-enabled');
      var $inputMultiLookupAutocomplete = jQuery("input.lookup-autocomplete-multiple").not('.search-enabled');
      var moduleName = ($inputLookupAutocomplete || $inputMultiLookupAutocomplete || {}).attr('data-module-name')
      var customLookupFlag = (moduleName === 'ticket' && ticketCustomLookupFlag) || moduleName === 'change'
      $inputLookupAutocomplete.length && LookupUtils.handleLookUpAutoComplete($inputLookupAutocomplete, false, '...', fieldHashOptions, customLookupFlag);
      $inputMultiLookupAutocomplete.length && LookupUtils.handleLookUpAutoComplete($inputMultiLookupAutocomplete, true, '', fieldHashOptions, customLookupFlag);
      jQuery("input.lookup-autocomplete, input.lookup-autocomplete-multiple").addClass('search-enabled');
      var $inputLocLookupAutocomplete = jQuery("select.select2.location_lookup").not('.search-enabled, .lookup-initiated');
      if ($inputLocLookupAutocomplete.length) {
          $inputLocLookupAutocomplete.addClass('search-enabled lookup-initiated');
          LookupUtils.initLocLookupAutocompleteChoices($inputLocLookupAutocomplete);
      }
    };

    methods.escape_tags = function(element){
      return element.replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;')
    };

    methods.initLocLookupAutocompleteChoices = function(elems) {
        if (!window.locationLookupOptions) {
            jQuery.ajax({
                url: FETCH_LOCATIONS_URL,
                contentType: 'application/json',
                beforeSend: function(jqXHR, settings){
                  if((window.APP_ENV === 'development') || (typeof portal !== 'undefined' && portal.app_env === 'development')){
                    settings.crossDomain = true;
                    settings.xhrFields = { withCredentials: true }
                  }
                },
                type: 'GET',
                success: function(cmdbLocations) {
                    var locations = cmdbLocations.locations.map(function(loc) {
                        return { id: loc.id, text: loc.name, depth: loc.level };
                    });
                    var options = "";

                    for(var i = 0; i < locations.length; i++) {
                        options += '<option value="' + locations[i].id + '" class="level' + locations[i].depth + '">' + locations[i].text + '</option>';
                    }

                    window.locationLookupOptions = options;
                    LookupUtils.handleLocLookUpAutoComplete(elems, options);
                }
            });
        } else {
            LookupUtils.handleLocLookUpAutoComplete(elems, window.locationLookupOptions);
        }
    };

    return methods;
})(jQuery);
