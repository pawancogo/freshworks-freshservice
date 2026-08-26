var WF_UTILS = (function($) {
    var methods = {};
    
    // This method is also used in api_lookup_utils.js for requested_for in service request.
    methods.isValidJSON = function(jsonInput, allow_empty_obj) {
        try {
            var inputObj = JSON.parse(jsonInput);
            if (_.isObject(inputObj) && (Object.keys(inputObj).length !== 0 || allow_empty_obj)) {
                return true;
            } else {
                return false;
            }
        } catch (e) {
            return false;
        }
    };
    
    // This method is also used in api_lookup_utils.js for requested_for in service request.
    methods.prettifyJSON = function(jsonInput) {
        return ItilUtil.jsonStringifyWrapper(JSON.parse(jsonInput), null, 2);
    };

    methods.serializeArray = function(formElements){
        var rCRLF = /\r?\n/g,
            rinput = /^(?:color|date|datetime|datetime-local|email|hidden|month|number|password|range|search|tel|text|time|url|week)$/i,
            rselectTextarea = /^(?:select|textarea)/i;

        var nestedRulesTypes = ['nested_rules', 'to_nested_rules', 'from_nested_rules'];

        var finalObj = function(elem, val, nonArray) {
            if(nonArray && nestedRulesTypes.includes(elem.name)){
                return { name: elem.name, value: jQuery(elem).data('value') };
            }
            return { name: elem.name, value: val.replace( rCRLF, "\r\n" ) };
        }

        return formElements.map(function(){
            return this.elements ? jQuery.makeArray( this.elements ) : this;
        })
        .filter(function(){
            return this.name && !this.disabled &&
                ( this.checked || rselectTextarea.test( this.nodeName ) ||
                    rinput.test( this.type ) );
        })
        .map(function( i, elem ){
            var val = jQuery( this ).val();

            return val == null ?
                null :
                jQuery.isArray( val ) ?
                    jQuery.map( val, function( val, i ){
                        return finalObj(elem, val);
                    }) :
                    finalObj(elem, val, true);
        }).get();
    }

    // used in orch/parser placeholder input area
    methods.resizableTextArea = function() {
        $('.resize-ph-input').on('input.text focus.text', function(e) {
            var curr_target = e.target,
                curr_val = $(e.target).val(),
                new_lines = curr_val.split("\n").length;
            if (curr_val.length <= 32 && new_lines == 1) {
                curr_target.style.cssText = 'height:"32px"';
            } else {
                curr_target.style.cssText = 'height:' + curr_target.scrollHeight + 'px';
            }
        });
    };

    methods.getPrefixLabel = function(node_type, label, default_label) {
        if (node_type !== undefined && WORKFLOW_CONSTANTS.PREFIX_ID_NODE_MAP[node_type.toUpperCase()] !== undefined) {
            return WORKFLOW_CONSTANTS.PREFIX_ID_NODE_MAP[node_type.toUpperCase()] + label;
        } else {
            return default_label || label;
        }
    };


    methods.getDataType = function(value, get_value){
        var type = value == null ? 'string' :
                            (_.isArray(value) ? 'array' :
                                (_.isObject(value) ? 'object' : typeof value));

        if(get_value){
            return (type == 'array' || type == 'object') ? '-' : String(value);
        }
        return type;
    };

    methods.copyContent = function(element, $parent) {
        var text = jQuery.trim(element.text() || element.val());
        var fallbackCopy = function() {
            var $container = ($parent && $parent.length) ? $parent : jQuery("body");
            var $temp = jQuery("<textarea>").css('position', 'fixed');
            $container.append($temp);
            $temp.focus();
            $temp.val(text).select();
            document.execCommand("copy");
            $temp.remove();
       };
       if (navigator.clipboard && navigator.clipboard.writeText) {
           navigator.clipboard.writeText(text).catch(function() {
               fallbackCopy();
           });
       } else {
           fallbackCopy();
       }
    };

    // Used for generating selector pattern
    methods.indentPattern = function(indent) {
        var a = '';
        for (var i = 0; i <= indent; i++) {
            a = a + i + '_';
        }
        return a;
    };

    methods.isPrefixedNode = function(node_type) {
        if (node_type) {
            return _.include(WORKFLOW_CONSTANTS.PREFIX_ID_NODES, node_type.toUpperCase());
        } else {
        	return false;
        }
    };

    // Get the field type based on the node id -
    methods.getFieldType = function(nodeID) {
        var node_type = '';
        jQuery.each(WORKFLOW_CONSTANTS.NODE_RANGE_MAP, function (key, value)  {
            if(nodeID > value[0] && nodeID <= value[1]){
                node_type = key;
            }
         });
        return node_type;
    };

    methods.refreshPlaceholders = function(context){
        jQuery('.placeholder-list').empty();
        jQuery('#place-dialog').remove();
        jQuery('#workflow-modal').prepend(JST['workflow/templates/forms/placeholder']({ placeholders: context.placeholders[context.module], context: context }));
    };

    methods.placeholderHandler = function(target, mode) { // mode - override default toggle behaviour
        var placeholder_div = $('.workflow-placeholder-info'),
            $target = $(target),
            modal = $('#workflow-modal');
        if (mode ? mode === "close" : placeholder_div.hasClass('open')) {
            placeholder_div.removeClass('open');
            placeholder_div.data("click-src", "");
            window.location.hash = '';
            text = WF_UTILS.getPlaceholderText(target, "add");
            modal.css({
                left: '50%'
            });
        } else if (mode ? mode === "open" : !placeholder_div.hasClass('open')) {
            placeholder_div.addClass('open');
            placeholder_div.data("click-src", $target);
            placeholder_div.css({
                left: modal.width()
            });

            if (!$('.workflow-custom-app').is(':visible') || $('#placeholdersTabs li.active').length == 0)
                $('#placeholdersTabs a:first').tab('show');

            text = WF_UTILS.getPlaceholderText(target, "remove")
            modal.css({
                left: '30%'
            });
        }
        $('.workflow-custom-app .l_placeholder').removeClass('active');
        if ($(target).data("src") !== "placeholder-no-change-text") {
            $target.text(text);
        }
    };

    methods.getPlaceholderText = function(target, mode) {
        var placeholderText = (mode === "add") ? I18n.t('js_translations.insert_placeholder') : I18n.t('js_translations.hide_placeholder');
        return (WF_UTILS.isCustomApp(target) || $(target).data("target")) ? "{+}" : placeholderText;
    }

    methods.hidePlaceholderDialog = function() {
        var placeholderDialog = $("#place-dialog");
        if (placeholderDialog.hasClass('open')){
            placeholderDialog.find('.x_close').trigger('click');
        }
    }

    methods.isCustomApp = function(el) { return ($(el).data("src") === "custom-app-payload"); };

    // Returns a node object based on key value
    methods.findNode = function(key, value){
        return _.find(workflowEditor.nodes, function(obj){                        
            return obj[key] == value;
        });
    };

    /* Only minimal implementation of prototype $H() to remove prototype.js dependency */
    methods.JSHashMap = function() {
        //private object
        var obj = {};

        var set = function(name, value) { 
            if(name != undefined && value != undefined ) { 
                obj[name] = value; return true; 
            } else { 
                return false; 
            } 
        };

        var size = function(){
            var size = 0;
            for (var key in obj) {
                if(obj.hasOwnProperty(key)){
                    size++;
                }
            }
            return size;
        };

        var get = function(name) {
            return obj[name] != undefined ? obj[name] : false;
        };

        var remove = function(name){ 
            delete obj[name]; 
            return true; 
        };

        var getObj = function(){ 
            return obj;
        };

       //public methods
        return {
            set: set,
            get: get,
            remove: remove,
            getObj: getObj,
            size: size
        };
    };

    methods.normalizeValueForTemplates = function(value, notrim){
        return value ? (notrim ? value : value.trim()) : "";
    };

    methods.getNodeAttrs = function(node){            
        return {                
            wf_node: node.attr('data-wf_node'),
            prev_node_id: node.attr('data-prev_node_id'),
            next_node_id: node.attr('data-next_node_id'),
            stage_id: node.attr('data-stage_id'),
            prev_stage_id: node.attr('data-prev_stage_id'),
            left: node.css('left'),
            top: node.css('top'),
            prev_node_condition: node.attr('data-prev_node_condition'),
            next_node_condition: node.attr('data-next_node_condition')
        };
    };

    methods.mutedSearchItem = function(searchText, field_name){
        if (field_name) {
            if (field_name === 'associated_asset_ids') {
                searchText = I18n.t('js_translations.search_associated_assets');
            } else if (D42WorkflowUtils.isAssociatedAssetAutocompleteField(field_name)) {
                var entityType = field_name.replace('associated_d42_', '').replace('_ids', '');
                var key='js_translations.search_associated_d42_'+entityType
                var searchText = I18n.t(key);
            } else if (field_name === 'impacted_service_ids') {
                searchText = I18n.t('js_translations.search_associated_services');
            }
        }
        return "<li class='avoid muted' name='-1'>" + searchText + "</li>";
    };

    methods.getCopyTarget = function(elm, target, $parent = null){
        WF_UTILS.copyContent(target, $parent);

        elm.attr("title", I18n.t('js_translations.common.copied'));
        if (elm[0]._tippy) {
            elm[0]._tippy.setContent(I18n.t('js_translations.common.copied'));
            elm[0]._tippy.show();
        }
        setTimeout(function() {
            elm.attr("title", I18n.t('js_translations.common.copy'));
            elm[0]._tippy.setContent(I18n.t('js_translations.common.copy'));
        }, 2000);
    };

    // This method is also used in api_lookup_utils.js for requested_for in service request.
    methods.addPlaceholderForTestParams = function(inputText, parent, node_type){
        var $test_body = parent.find('#test-params tbody'), test_value = '', placeholder = '',
            formData = parent.serializeObject(), requestUrl;
        FilterMethods.formatTestParamData(formData, false);
        test_params = formData['test_params'] || {};
        function onSuccessPlaceholder(res) {
            if (res && res.placeholders !== undefined){
                $test_body.empty();
                jQuery.each(res.placeholders.uniq(), function(_index, expr) {
                    placeholder = test_params && test_params['{{'+expr+'}}'];
                    test_value = placeholder ? placeholder : '';
                    $test_body.append('<tr>'+
                                '<td title="{{'+expr+'}}" class="tooltip"><input type="text" name="test_key" class="test_specific_key" disabled value=\'{{'+expr+'}}\'></td>'+
                                '<td><input type="text" name="test_value" class="test_specific_value" placeholder='+I18n.t('js_translations.enter')+' autocomplete="off" value="'+test_value+'"></td>'+
                            '</tr>');
                });
                if($test_body.find('tr').length){
                    if(node_type == 'expression'){
                        parent.find('.test-exp-btn').addClass('test-exp-new-btn');
                        if(parent.find('#test-params').hasClass('hide'))
                            parent.find('#test-params').removeClass('hide');
                    }
                    parent.find('#test-exp-wrap').show();
                }else{
                     if(node_type == 'expression'){
                        parent.find('.test-exp-btn').removeClass('test-exp-new-btn');
                        if(!parent.find('#test-params').hasClass('hide'))
                            parent.find('#test-params').addClass('hide');
                    }
                    else{
                     parent.find('#test-exp-wrap').hide();
                    }
                }
            }
        }
        if(window.IS_WORKFLOW_CLIENT_RENDER) {
            var PLACEHOLDER_REGEX = /{{([^}}]+)}/g;
            var placeholderArray = [], curMatch;
            while(curMatch = PLACEHOLDER_REGEX.exec(inputText)) {
                placeholderArray.push(curMatch[1]);
            }
            onSuccessPlaceholder({placeholders: placeholderArray});
        }
        else {
            if(node_type == 'requested_for'){
                requestUrl = ItilUtil.createUrl('admin', 'automators','collect_placeholders');
            } else {
                var paths = ESM_UTILS.workspacePathArray(['admin', 'automators','collect_placeholders'], workflowModal);
                requestUrl = ItilUtil.createUrl.apply(this, paths);
            }
            jQuery.ajax({
                url: requestUrl,
                type: 'post',
                data: { body: inputText },
                success: function(res) {
                    onSuccessPlaceholder(res);
                }
            });
        }
    };

    methods.validateExpression = function(form_json, _this, expr_form){
        jQuery(_this.modal_save).addClass('disabled');
        form_json.validate = true;
        var test_error_result = expr_form.find('.test-expr-error-result'), error_code;
        var paths = ESM_UTILS.workspacePathArray(['admin', workflow_module + '_automators', workflow_id, 'test_expr_action'], workflowModal);
        jQuery.ajax({
            url: ItilUtil.createUrl.apply(this, paths),
            type: 'post',
            dataType: 'json',
            data: form_json,
            success: function(res) {
                jQuery(_this.modal_save).removeClass('disabled');
                if(res.success){
                  test_error_result.removeClass('hide');
                  error_code = res.response.code;
                  test_error_result.find('.error_message').text(I18n.t('js_translations.wf_expression.error_codes.error_'+error_code));
                  return false;                  
                }
                else{
                  delete form_json['test_value'];
                  delete form_json.authenticity_token;
                  delete form_json['validate'];
                  _this.postData(form_json);
                }
            },
            error: function() {
                jQuery(_this.modal_save).removeClass('disabled');
                return false;
            }
        });
    };

    methods.changeCounter = function(ele, isIncrement) {
        var input = ele.parent().find('input');
        var value = Number(input.val()) || 0;
        if(isIncrement) {
          input.val(value + 1);
        }
        else if(value > 0) {
          input.val(value - 1);
        }
    };

    methods.isServiceOrIntegration = function(fieldName) {
        return fieldName == 'integration_id' || fieldName == 'service_id';
    };

    methods.decodeHTMLEntities = function(str) {
        var txt = document.createElement('textarea');
        txt.innerHTML = str;
        return txt.value;
    };

    methods.sanitizeString = function(str) {
        var decodedString = WF_UTILS.decodeHTMLEntities(str);
        return DOMPurify.sanitize(decodedString);
    };

    methods.sanitizeNestedData = function(data, clean = false, index) {
        if (Array.isArray(data)) {
            // Recursively sanitize and clean arrays
            var sanitizedArray = data.map((item, i) => WF_UTILS.sanitizeNestedData(item, clean, i));
            if (clean) {
                return sanitizedArray.filter((item) => item !== null && item !== '');
            }
            return sanitizedArray;
        } else if (typeof data === 'object' && data !== null) {
            var cleanedObject = {};
            for (var key in data) {
                if (data.hasOwnProperty(key)) {
                    // Sanitize key and ensure it's not empty
                    var sanitizedKey = key !== '' ? WF_UTILS.decodeHTMLEntities(key) : key;
    
                    // Sanitize and clean the value recursively
                    var sanitizedValue = WF_UTILS.sanitizeNestedData(data[key], clean);
    
                    // Only add non-null and non-empty key-value pairs to the object
                    if (sanitizedValue !== null && sanitizedKey !== '') {
                        cleanedObject[sanitizedKey] = sanitizedValue;
                    }
                }
            }
            return cleanedObject;
        } else if (typeof data === 'string' && index === 1) { // convert display value and ignore db value
            // Sanitize strings and avoid empty strings
            var sanitizedString = WF_UTILS.sanitizeString(data);
            if (clean) {
                return sanitizedString !== '' ? sanitizedString : null;
            }
            return sanitizedString;
        } else {
            if (clean) {                
                return data !== '' ? data : null;
            }
            return data;
        }
    };

    methods.validateWebRequestEndpoint = function($el, warningClass) {
      var $input;
    // Backward compatibility (OLD behavior preserved)
       if (!$el) {
        $input = jQuery('#webrequest-endpoint');
        warningClass = 'invalid-chars-warning';
       }  else {
        $input = $el instanceof jQuery ? $el : jQuery($el);
        warningClass = warningClass || 'invalid-chars-warning';
    }

    if (!$input || !$input.length) return;

    var url = $input.val() || '';
    var domainMatch = url.match(/^\s*(?:[a-z][a-z0-9+\-.]*:\/\/)?([^\/?#]+)(?:[\/?#]|$)/i);
    var urlDomain = domainMatch ? domainMatch[1] : '';
    var existingWarning = $input.next('.' + warningClass);
    function clearValidationWarning() {
        $input.removeClass('error');
         if (existingWarning.length) {
              existingWarning.remove();
         }
    }

     if (urlDomain) {
        var placeholderPattern = /\{\{[^{}]*\}\}/g;
        var sanitizedUrl = urlDomain.replace(placeholderPattern, '');
        var invalidCharacters = ['_', '[', ']', '<', '>', '^', ';', '"', '$', '\\', '|', ' '];
        var containsInvalidCharacters = invalidCharacters.some(function(char) {
            return sanitizedUrl.indexOf(char) !== -1;
        });
         if (containsInvalidCharacters) {
            if (!existingWarning.length) {
                $input.addClass('error');
                $input.after(
                    '<div class="error ' + warningClass + '" role="alert">' +
                    I18n.t('js_translations.wf_webrequest.invalid_url_characters') +
                    '</div>'
                );
            }
         } else {
            clearValidationWarning();
         }
       } else {
       clearValidationWarning();
      }
   };

    methods.credToggleListener = function(selector, isSSH) {
        // The 'selector' parameter represents the 'key' value of an inline field from the orchestration app node.
        if(selector) {
            jQuery('#'+ selector +'-toggle').on('click', function() {
                WF_UTILS.credFieldToggle(selector);
                if(isSSH) {
                    WF_UTILS.setCredFieldUpdated(selector)
                }
            });
            WF_UTILS.setCredFieldRequiredStatus(jQuery('#'+ selector +'-field'));
        }
    };

    methods.credFieldToggle = function(selector,reverse) {
        var field = jQuery('#'+ selector +'-field');
        field[reverse ? 'addClass' : 'removeClass']('invisible');
        jQuery('#'+ selector +'-placeholder, #'+ selector +'-label')[reverse ? 'addClass' : 'removeClass']('hide');
        jQuery('#'+ selector +'-toggle')[reverse ? 'removeClass' : 'addClass']('hide');
        WF_UTILS.setCredFieldRequiredStatus(field);
    };

    methods.setCredFieldUpdated = function(selector) {
        var field = jQuery('#' +selector+ '-field');

        if (field.length) {
            var hiddenFieldName = 'is_' + selector + '_updated';
            var hiddenFieldId = selector + '-flag';
            if (jQuery('#' + hiddenFieldId).length === 0) {
                var hiddenInput = jQuery('<input>', {
                    type: 'hidden',
                    id: hiddenFieldId,
                    name: 'params[' + hiddenFieldName + ']',
                    value: 'true',
                    'data-params': hiddenFieldName
                });
                
                hiddenInput.insertBefore(field);
            } else {
                jQuery('#' + hiddenFieldId).val('true');
            }
        }

    };

    methods.setCredFieldRequiredStatus = function(field) {
        if(field.hasClass('invisible')) {
            field.removeAttr('required').removeClass('required');
        } else {
            if (field.data('is-required') == true) {
                field.attr('required', 'required').addClass('required');
            }
        }
    };

    methods.getDocGenServiceItem = function (serviceItem) {
        var configs = serviceItem.configs || {};
        if(window.docListViewEnabled) {
            return {
                id: serviceItem.id,
                name: serviceItem.name,
                displayId: serviceItem.display_id,
                autoGenDocument: !!configs.auto_gen_document,
                itemType: serviceItem.item_type,
                templateId: serviceItem.template_id,
                mappings: configs.template_field_mappings,
                hasChecklist: serviceItem.has_checklist,
            }
        } else {
            var docFieldMapping = configs.placeholder_mappings || {};
            var placeholdersMapped = Object.values(docFieldMapping).every(val => {
                if (Array.isArray(val)) {
                    var [value, isMandatory] = val;
                    return (value || !isMandatory);
                }
                return Boolean(val); // fallback for plain strings
            });
            return {
                id: serviceItem.id,
                name: serviceItem.name,
                displayId: serviceItem.display_id,
                autoGenDocument: !!configs.auto_gen_document,
                itemType: serviceItem.item_type,
                placeholdersMapped: placeholdersMapped,
                templateId: serviceItem.template_id
            }
        }
    }

    methods.closePopupIfOpen = function (containerSelector, closeButtonSelector) {
        var container = jQuery(containerSelector);
        if (container.hasClass('open')) {
            var closeButton = closeButtonSelector ? container.find(closeButtonSelector) : container.find('.x_close'); 
            if (closeButton.length) {
                closeButton.click();
            }
        }
    }

    methods.selectedOptionWithClient = function (data) {
        var additionalData;
        var name = escapeHtml(data.name);
        var workspace = _.first(data.belongs_to_workspaces || []) || data.workspace;
        var workspaceName = workspace && workspace.name;
        if (Array.isArray(data.email) && data.email.length > 0) {
            additionalData = data.email;
        } else {
            additionalData = data.email || data.phone;
        }
        if (additionalData || workspaceName) {
          var primaryInfo = additionalData ? ' &lt;' +escapeHtml(additionalData)+ '&gt;' : '(' + escapeHtml(workspaceName) +')';
          var clientInactiveIndicatorTemplate = workspace && workspace.state === 'inactive' ? '<i aria-label="'+I18n.t('js_translations.client_deactivated')+'" class="tooltip option-error-icon ficon-warning-circle" title="'+I18n.t("js_translations.client_deactivated")+'"></i>' : '';
          return '<span class="selected-option-with-client">'+ name + primaryInfo + clientInactiveIndicatorTemplate +'</span>';
        } else {
            return name ;
        }
    }

    methods.selectedClientOption = function(client) {
        if(!client) {
            return '';
        }
        var name = escapeHtml(client.name);
        var indicatorTemplate = client.state === 'inactive' ? '<i aria-label="'+I18n.t('js_translations.client_deactivated')+'" class="tooltip option-error-icon ficon-warning-circle" title="'+I18n.t("js_translations.client_deactivated")+'"></i>' : '';
        return '<span>' + name + indicatorTemplate + '</span>';
    }

    methods.getAgentFromEntityMeta = function (agentId, entityMeta) {
        return entityMeta && entityMeta.agents && entityMeta.agents[agentId];
    }

    methods.getSelectedOptionByField = function(fieldName, data) {
        var fieldToRendererMap = {
            workspace_id: methods.selectedClientOption,
            client_display_id: methods.selectedClientOption,
            default_render: methods.selectedOptionWithClient
        };
        var renderFn = fieldToRendererMap[fieldName] || fieldToRendererMap.default_render;
        return renderFn(data);
    }
    
    methods.outOfSync = function(err, disableModalClose){
        toastr.error(err +  '<a class="ml5 ficon-refresh" href="'+ window.location.pathname +'"></a>' , "", {extendedTimeOut : 0, timeOut : 0 });
        if(!disableModalClose){
            jQuery('.workflow_close').trigger('click');
        }
    }

    // Toggles the actions that allow users to insert a node.
    // Used to prevent additional actions while a node insertion is in progress.
    methods.allowNodeActions = function(toggle) {
        if(!window.isWfBlankFixEnabled) return;
        
        jQuery(".drag-source").toggleClass('no-drag', !toggle);   
        jQuery(".copy-node-btn").prop('disabled', !toggle); 
    }
    methods.hasNonRepeatingEvent = function(workflowModule, events){
        if (workflowModule === 'alert') return false;
        if (!Array.isArray(events)) return false;
        return events.some(event => event && WORKFLOW_CONSTANTS.NON_REPEATING_EVENTS.includes(event.value));
    }

    methods.isWaasAssetAutocompleteField = function(fieldName) {
        return window.isWaasBasedAssetWorkflow && WORKFLOW_CONSTANTS.WAAS_ASSET_WF_AUTOCOMPLETE_FIELDS.includes(fieldName);
    };
    return methods;
})(jQuery);
