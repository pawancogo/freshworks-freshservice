var sandboxMethods = (function(){

    var methods = {};
    methods.prev_module_name = "";

    methods.performServerCall = function(options, SecureCall) {
        var PROMISE_TIMEOUT = 15000;
        var jsonAjax = {
            dataType: 'json',
            type: 'POST',
            beforeSend: function(jqXHR, settings){
                if(window.APP_ENV === "development"){
                    settings.crossDomain = true;
                    settings.xhrFields = { withCredentials: true }
                }
            }
        }

        for(var opt in options) {
            jsonAjax[opt] = options[opt];
        }

        if(jsonAjax.headers && !jsonAjax.headers['Content-Type'])
            jsonAjax.headers['Content-Type'] = 'application/json';

        return new Promise(function(resolve, reject) {
            if(!navigator.onLine) {
                reject({errorCode: "no_internet"});
            } else {
                var success = false;
                jsonAjax.success = function(data) {
                    success = true;
                    resolve(data);
                };
                jsonAjax.error = function(err,err2,err3) {
                    console.log('error');
                    reject(err);
                };

                setTimeout(function(){
                    if(!success)
                        reject({errorCode: "timeout"}); //Rejecting after PROMISE_TIMEOUT secs
                },PROMISE_TIMEOUT);

                if(SecureCall) {
                    jQuery.ajax(jsonAjax);
                } else{
                    delete jQuery.ajaxSettings.headers["X-CSRF-Token"];
                    jQuery.ajax(jsonAjax);
                    jQuery.ajaxSettings.headers["X-CSRF-Token"] = jQuery('meta[name="csrf-token"]').attr('content');
                }
            }
        });
    };

    methods.showNotSupportedModal = function(){
        ItilUtil.createConfirmModal({
            title: '',
            classes: 'center-modal hide-cancel-btn modal-medium',
            content: "<p>"+I18n.t("js_translations.sandbox.old_sandbox_not_supported_msg")+"</p>",
            submit_label: I18n.t('js_translations.common.got_it')
        });
    };

    methods.showDeprecatedModal = function(){
        ItilUtil.createConfirmModal({
            title: '',
            classes: 'center-modal modal-medium',
            content: "<p>"+I18n.t("js_translations.sandbox.old_sandbox_will_be_deprecated_msg", {expiry_date: window.sandbox_account_expiry_date})+"</p>",
            submit_label: I18n.t('js_translations.common.got_it'),
            confirmCallback: sandboxMethods.create_sandbox
        });
    };

    methods.create_sandbox = function() {
        sandboxMethods.performServerCall({
            type: 'POST',
            url: sandboxMethods.getURL(SANDBOX_CONSTANTS.URL_LIST.CREATE_SANDBOX_API_URL, true),
            contentType: "application/json"
        }, true).then(function(resp) {
            if(resp.is_sandbox_creation_cutoff_exceeded){
                sandboxMethods.showNotSupportedModal();
            }
            else if(resp["success"] == false) {
                window.location.reload();
            } else {
                jQuery('#create_sandbox_div').hide();
                jQuery('#create_sandbox_loading_div').show();
                sandboxMethods.checkStatus('create', sandboxMethods.getURL(SANDBOX_CONSTANTS.URL_LIST.CREATION_STATUS_API_URL, true));
            }
        }).catch(function(error){
            console.log("Error: ",error);
            if(error.status == 400){
                error_code = JSON.parse(error.responseText).errors[0].code;
                if(error_code == 'operation_not_allowed'){
                    toastr.error(JSON.parse(error.responseText).errors[0].message);
                }
            }
        });
    };

    methods.destroy_sandbox = function(){
        sandboxMethods.performServerCall({
            type: 'DELETE',
            url: sandboxMethods.getURL(SANDBOX_CONSTANTS.URL_LIST.DESTROY_SANDBOX_API_URL, true),
            contentType: "application/json"
        }, true).then(function(resp) {
            window.location.reload();
        }).catch(function(error){
            console.log("Error: ",error);
            if(error.status == 400){
                error_code = JSON.parse(error.responseText).errors[0].code;
                if(error_code == 'unauthorized' || error_code == 'restrict_destroy_sandbox'){
                    toastr.error(JSON.parse(error.responseText).errors[0].message);
                }
            }
        });

    };

    methods.regenerateDiff = function(){
        sandboxMethods.performServerCall({
            type: 'GET',
            url: sandboxMethods.getURL(SANDBOX_CONSTANTS.URL_LIST.REGENERATE_DIFF_API_URL, true),
            contentType: "application/json"
        }, true).then(function(resp) {
            if(resp["status"] === "diff_queued"){
                window.location.reload();
            }
        }).catch(function(error){
            if(error.status == 400 && JSON.parse(error.responseText).errors[0].code == "operation_not_allowed"){
                localStorage.setItem('sync_already_started', true);
                window.location.href = sandboxMethods.getURL(SANDBOX_CONSTANTS.URL_LIST.ADMIN_SANDBOX_URL, false);
            }
            console.log("Error: ",error);
        });
    }

    methods.syncChanges = function() {
        sandboxMethods.performServerCall({
            type: 'POST',
            url: sandboxMethods.getURL(SANDBOX_CONSTANTS.URL_LIST.SYNC_API_URL, true),
            data: "",
            contentType: "application/json"
        }, true).then(function(resp) {
            toastr.info(resp.message,'',{extendedTimeOut:0,timeOut:0});
            window.location.href = sandboxMethods.getURL(SANDBOX_CONSTANTS.URL_LIST.ADMIN_SANDBOX_URL, false);
        }).catch(function(error){
          if(error.status == 400){
            let apiError = JSON.parse(error.responseText).errors[0];
            if (apiError.code == "operation_not_allowed"){
              localStorage.setItem('sync_already_started', true);
              window.location.href = sandboxMethods.getURL(SANDBOX_CONSTANTS.URL_LIST.ADMIN_SANDBOX_URL, false);
            } else if (apiError.code == "diff_not_generated_error") {
              toastr.error(apiError.message);
            }
          }
            console.log("Error: ",error);
        });
    };

    methods.validateSync = function() {
        sandboxMethods.performServerCall({
            type: 'POST',
            url: sandboxMethods.getURL(SANDBOX_CONSTANTS.URL_LIST.VALIDATE_SYNC_API_URL, true),
            data: "",
            contentType: "application/json"
        }, true).then(function(resp) {
            jQuery('#test_sync_btn').addClass('hide');
            jQuery('#conflict_btn').addClass('hide');
            localStorage.setItem('show_dependency_toaster', true); 
            window.location.reload();
        }).catch(function(error){
          if(error.status == 400){
            let apiError = JSON.parse(error.responseText).errors[0];
            var message = apiError.message;
            let globalDependencyError = apiError.code == "operation_not_allowed" && message == I18n.t("js_translations.sandbox.global_dependency_msg")
            if (apiError.code == "diff_not_generated_error" || globalDependencyError) {
              toastr.error(message);
            } else if (apiError.code == "operation_not_allowed") {
              localStorage.setItem('test_sync_already_started', true);
              window.location.href = sandboxMethods.getURL(SANDBOX_CONSTANTS.URL_LIST.ADMIN_SANDBOX_URL, false);
            }
          }
          console.log("Error: ",error);
        });
    };

    methods.resolveConflict = function(conflict_data) {
        sandboxMethods.performServerCall({
            type: 'POST',
            url: sandboxMethods.getURL(SANDBOX_CONSTANTS.URL_LIST.RESOLVE_CONFLICT_URL, true),
            data: ItilUtil.protoJSONStringify(conflict_data),
            contentType: "application/json"
        }, true).then(function(resp) {
            window.location.reload();
        }).catch(function(error){
            console.log("Error: ",error);
        });
    };

    methods.isSyncStarted = function(){
        if(localStorage['sync_already_started']){
            jQuery('#sync_already_started').show().prev('p').hide();
            localStorage.removeItem('sync_already_started');
        }
    }

    methods.isTestSyncStarted = function(){
        if(localStorage['test_sync_already_started']){
            jQuery('#test_sync_already_started').show().prev('p').hide();
            localStorage.removeItem('test_sync_already_started');
        }
    }

    methods.updateStateFlow = function(state_flow){
        var elm = jQuery('.sandbox-state-flow li');

        jQuery.each(state_flow, function(order, state){
            elm.eq(order).attr('class', state);
        });
    };

    methods.resizeFixedHeader = function(table){
        jQuery('.FixedHeader_Cloned').remove();
        if(!jQuery(table).find('td.dataTables_empty').length) {
            new jQuery.fn.dataTable.FixedHeader(table);
        }
    };

    methods.updateProgressBar = function(progress) {
        if(!progress) progress = 0;
        jQuery('#sb-progress').html(progress+'%');
        jQuery('#sb-progress-bar').css('width', progress+"%");
    };

    methods.checkStatus = function(operation, url){
        var url_hit_interval = 10000;
        var interval = setInterval(function(){
            sandboxMethods.performServerCall({
                type: 'GET',
                url: url,
                contentType: "application/json"
            }, true).then(function(resp) {
                if(resp["status"] === "not queued" || resp["status"] === "completed" || resp["test_sync_status"] == "completed"){
                    clearInterval(interval);
                    sandboxMethods.updateProgressBar(resp["progress"]);
                    if(operation == 'diff' || operation == 'validate_sandbox'){
                        sandboxMethods.showDiffContent();
                    }
                    else if(operation == 'create' || operation == 'destroy'){
                        window.location.reload();
                    }
                }
                else if(resp["status"] == "error"){
                    clearInterval(interval);
                    window.location.reload();
                }
                else if(operation == 'sync' && resp["status"] === 'validation_error'){
                    window.location.href = sandboxMethods.getURL(SANDBOX_CONSTANTS.URL_LIST.DIFF_PAGE_URL, false);
                }
                else if((operation == 'create' || operation == 'diff' || operation == 'sync' || operation == 'validate_sandbox') && resp["status"] === 'in_progress')
                {
                    sandboxMethods.updateProgressBar(resp["progress"]);
                }
            }).catch(function(error){
                console.log("Error: ",error);
                if(error.status == 404) {
                    sandboxMethods.updateProgressBar(100);
                }
            });
        }, url_hit_interval);
    };

    methods.parseDeletedCABJSON = function(diff){
        var deleted_cabs = [];
        jQuery.each(diff.group.deleted, function(key, val){
            if(this.type == 'Itil::Cab')
                deleted_cabs.push(key); // file_id.txt
        });
        
        if(deleted_cabs.length){
            if(diff.cab == undefined){
                diff.cab = {};
                diff.cab.deleted = {};
            }
            else if(diff.cab.deleted == undefined){
                diff.cab.deleted = {}
            }
            
            jQuery.each(deleted_cabs, function(){
                diff.cab.deleted[this] = diff.group.deleted[this];
                delete diff.group.deleted[this];
            });
        }
    };

    methods.parseAddedCABJSON = function(diff){
        var added_cabs = [];
        jQuery.each(diff.group.added, function(key, val){
            if(this.type == 'Itil::Cab')
                added_cabs.push(key); // file_id.txt
        });
        
        if(added_cabs.length){
            if(diff.cab == undefined){
                diff.cab = {};
                diff.cab.added = {};
            }
            else if(diff.cab.added == undefined){
                diff.cab.added = {}
            }
            
            jQuery.each(added_cabs, function(){
                diff.cab.added[this] = diff.group.added[this];
                delete diff.group.added[this];
            });
        }
    };

    methods.isMSPColumn = function(module_key, column, msg){
        if(sandboxMethods.isMSP && jQuery.inArray(column, SANDBOX_CONSTANTS.MSP_COLUMN_LIST[module_key]) != -1)
            return msg + '_msp';
        
        return msg;
    };

    methods.showConflictAndErrorMsgs = function(){
        var conflict_count = jQuery('.label-conflict-esm').length,
            warningCount = jQuery('.label-warning').length,
            sync_error_count = jQuery('.label-sync_error').length,
            msg = '', warningMsg = '';
        var resolved_conflict = jQuery('.resolved-conflict').length;
        if((SANDBOX_CONSTANTS.CONFIRM_CHANGES == SANDBOX_CONSTANTS.CONFIRM_CHANGES_COMPLETED_STATUS) || (!conflict_count && !sync_error_count && !warningCount && SANDBOX_CONSTANTS.VALIDATION_STATUS == "completed")){
            if(SANDBOX_CONSTANTS.VALIDATION_DATA != undefined && SANDBOX_CONSTANTS.VALIDATION_DATA['global_dependency'] == true){

                jQuery('#global_dep_warning_msg').fsBanner({
                    content: '<b>' +  I18n.t("js_translations.sandbox.global_dependency_msg") + '</b>',
                    canClose: false,
                    type: 'warning',
                    multiple: false
                });
                if(localStorage.getItem('show_dependency_toaster') == true || localStorage.getItem('show_dependency_toaster') == 'true'){
                    localStorage.setItem('show_dependency_toaster', false); 
                    toastr.error(I18n.t("js_translations.sandbox.validate_sync_failure"));

                }
                return;

            }else if(SANDBOX_CONSTANTS.VALIDATION_DATA && !SANDBOX_CONSTANTS.VALIDATION_DATA.hasOwnProperty('cmdb/config_item')){
                jQuery('#warning_msg').fsBanner({
                    content: '<b>' +  I18n.t("js_translations.sandbox.validate_sync_success") + '</b>',
                    canClose: false,
                    type: 'success',
                    multiple: false
                });
            }else{
                jQuery('#conflict_btn').addClass('disabled hide');
            }
            return;
        }


        if (warningCount) {

            jQuery('#warning_msg').fsBanner({
                content: '<b>' +  I18n.t("js_translations.sandbox.warning_header", {warning_count: warningCount}) + '</b> <br />' +I18n.t("js_translations.sandbox.warning_msg"),
                canClose: false,
                type: 'warning',
                multiple: false
            });
            msg = '';
        }
        if(!sync_error_count && !conflict_count && resolved_conflict && SANDBOX_CONSTANTS.VALIDATION_STATUS !== 'completed' && sandboxMethods.is_sync_diff !== true)
        {
            var header = I18n.t("js_translations.sandbox.resolved_conflict_header");
            var desc = I18n.t("js_translations.sandbox.resolved_conflict_msg");
            jQuery('#conflict_msg').fsBanner({
                content: '<b>' +  header + '</b> <br />' + desc,
                canClose: false,
                type: 'success',
                multiple: false
            });
        }

        if(conflict_count || sync_error_count){
            jQuery('#conflict_btn').removeClass('disabled hide');
            jQuery('#sync_changes_btn').addClass('disabled hide');
            jQuery('#test_sync_btn').addClass('disabled hide');
        }else{
            jQuery('#conflict_btn').addClass('disabled hide');
            jQuery('#test_sync_btn').removeClass('disabled hide');
        }
        jQuery('#conflict_msg').empty();
        jQuery('#warning_msg').empty();
        if(SANDBOX_CONSTANTS.CONFIRM_CHANGES == SANDBOX_CONSTANTS.CONFIRM_CHANGES_COMPLETED_STATUS){
            jQuery('#conflict_btn').addClass('disabled hide');
            jQuery('#test_sync_btn').removeClass('disabled hide');
        }else if(SANDBOX_CONSTANTS.CONFIRM_CHANGES == SANDBOX_CONSTANTS.CONFIRM_CHANGES_ERROR_STATUS){
            jQuery('#test_sync_btn').addClass('disabled hide');
            jQuery('#conflict_btn').removeClass('disabled hide')
        }
    };

    methods.ignoreColumnData = function(module_key, column, value, data_obj){
        if(SANDBOX_CONSTANTS.IGNORE_COLUMNS.hasOwnProperty(module_key) && 
            SANDBOX_CONSTANTS.IGNORE_COLUMNS[module_key].indexOf(column) != -1){
            return true;
        }
        else if((value[0] === null || value[0] === '') && (value[1] === null || value[1] === '')){
            return true;
        }
        else if(column == 'signature_html' && value[0] === null && value[1] === '<p><br></p>\n'){
            return true;
        }
        else if(module_key == 'helpdesk/sla_policy' && column == 'name' && data_obj['deleted'] != undefined){
            return true;
        }
        else if(module_key == 'business_calendar' && column == 'name' && data_obj['deleted'] != undefined){
            return true;
        }
        // To do
        else if(module_key == 'helpdesk/ticket_field' && column == 'field_options' && jQuery.isEmptyObject(value[0])){
            return true;
        }
        else if(module_key == 'workflow/workflow_event' && column == 'flow'){
            return true;
        }
        else
            return false;
    };

    methods.getItemName = function(module_key, item_id, module_ui_text, data, sub_mod_key){
        if((module_key == 'agent' || module_key == 'agent_group') && data['user_id']!= undefined){
            item_id = data['user_id'];
            mapper_obj = 'user';
        }
        else if(module_key == 'user_role' && data['role_id']!= undefined){
            item_id = data['role_id'];
            mapper_obj = 'role';
        }
        else if(module_key == 'itil/change_field')
            mapper_obj = 'itil/custom_form_field';
        else if(module_key == 'itil/cab')
            mapper_obj = 'group';
        else if(module_key == 'service_catalog')
            mapper_obj = sub_mod_key;
        else if (jQuery.inArray(module_key, SANDBOX_CONSTANTS.ITIL_CUSTOM_FIELD_LIST) != -1)
            mapper_obj = "itil/custom_form_field";
        else if(module_key == 'cmdb/ci_type_field_values')
            mapper_obj = "cmdb/ci_type_field";
        else if(module_key == 'cmdb/picklist_value')
            mapper_obj = "cmdb/ci_type_field";
        else if (module_key === 'workflow/wf_base' &&  sub_mod_key === 'additional_config')
            mapper_obj = "cmdb/ci_type";    
        else
            mapper_obj = module_key;

        mapper_obj = SANDBOX_CONSTANTS.MAPPER_DATA[mapper_obj];

        if(mapper_obj!= undefined && mapper_obj[item_id] != undefined){
            module_ui_text = mapper_obj[item_id];
        }
        else if(module_key == 'user_role' && sub_mod_key == 'deleted'){
            module_ui_text = ((SANDBOX_CONSTANTS.DIFF_CONTENT.role.deleted && SANDBOX_CONSTANTS.DIFF_CONTENT.role.deleted[item_id+'.txt']) || {}).name || '-';
        }
        else if (module_key == 'itil/business_object' && data['title']){
            module_ui_text = data['title']
        }
        else
            module_ui_text = (data['name'] && data['name'].length != 2 && data['name']) || data['label'] || '-';
        
        if(module_key == 'user_role') {
            mapper_obj = SANDBOX_CONSTANTS.MAPPER_DATA['workspaces'];
            if(mapper_obj != undefined){
                ws_id = data['workspace_id'];
                if(ws_id != undefined){
                    module_ui_text = '<br/>' + module_ui_text + ' - ' + mapper_obj[ws_id]; 
                }
            }
        }

        return module_ui_text;
    };

    methods.getSyncSource = function (module_key, id, column) {
        var sync_source = null;
        if(SANDBOX_CONSTANTS.MAPPER_DATA['conflict_mapper']){
            if (module_key === 'service_catalog') {
                module_key = 'catalog/category'
            }
            if(module_key === 'catalog/item' && column === 'configs.requested_for'){
                column = 'configs'
            }
            conflict_hash = SANDBOX_CONSTANTS.MAPPER_DATA['conflict_mapper'][module_key]
            if(module_key === 'lego/lego_record' && column == undefined && conflict_hash && conflict_hash[id]){
                 if(conflict_hash[id] == 'sandbox' || conflict_hash[id] == 'production'){
                    sync_source = conflict_hash[id];
                 }
            }
            else if(Object.keys(SANDBOX_CONSTANTS.SYNC_SOURCE_COLUMN_MAP || {}).includes(module_key) && SANDBOX_CONSTANTS.SYNC_SOURCE_COLUMN_MAP[module_key].includes(column) && conflict_hash && conflict_hash[id]){
                var child_mod = SANDBOX_CONSTANTS.MAPPER_DATA['conflict_mapper'][column];
                if (child_mod){
                    mod_id = id.split(".")[0];
                    jQuery.each(child_mod, function(key, value){
                        if (key.startsWith(mod_id+"_")) {
                            if(Object.keys(value || {}).length > 0) {
                                sync_source = value[Object.keys(value || {})[0]];
                                return sync_source;
                            }
                        }
                    });
                }
            }
            else if ( conflict_hash && conflict_hash[id] ){
                if(module_key == 'workflow/wf_base'  && column === "workflow_states"){
                    column = "status"
                }else if(module_key == 'business_rule'  && column === "business_rule_states"){
                    column = "state"
                }
                sync_source = conflict_hash[id][column];
            }else if(module_key === 'catalog/item' && SANDBOX_CONSTANTS.MAPPER_DATA['conflict_mapper'][module_key]){
                mod_id = Number.isInteger(id) ? id : id.split(".")[0];
                if (SANDBOX_CONSTANTS.MAPPER_DATA['conflict_mapper'][module_key][mod_id])
                sync_source = SANDBOX_CONSTANTS.MAPPER_DATA['conflict_mapper'][module_key][mod_id][column];
            }else if(conflict_hash && (module_key == 'helpdesk/ticket_source'|| module_key == 'cmdb/ci_type_field')){
                if(SANDBOX_CONSTANTS.MAPPER_DATA['conflict_mapper'][module_key][id])
                    sync_source = SANDBOX_CONSTANTS.MAPPER_DATA['conflict_mapper'][module_key][id][column];
            }else if(module_key == 'lego/lego_record'){
                conflict_hash = SANDBOX_CONSTANTS.MAPPER_DATA['conflict_mapper']['itil/business_object'];
                if(conflict_hash && conflict_hash[id])
                    sync_source = conflict_hash[id][column];
            }
        }
        return sync_source;
    };

    methods.getFieldSyncSource= function (module, id, column, label, col_name) {
        var sync_source = null;
        if (col_name != undefined && SANDBOX_CONSTANTS.MAPPER_DATA['conflict_mapper'][module] && SANDBOX_CONSTANTS.MAPPER_DATA['conflict_mapper'][module][id] && SANDBOX_CONSTANTS.MAPPER_DATA['conflict_mapper'][module][id][column] && SANDBOX_CONSTANTS.MAPPER_DATA['conflict_mapper'][module][id]['fields'] && SANDBOX_CONSTANTS.MAPPER_DATA['conflict_mapper'][module][id]['fields'][label]){
            return SANDBOX_CONSTANTS.MAPPER_DATA['conflict_mapper'][module][id][column][label][col_name]
        }else if (SANDBOX_CONSTANTS.MAPPER_DATA['conflict_mapper'][module] && SANDBOX_CONSTANTS.MAPPER_DATA['conflict_mapper'][module][id] && SANDBOX_CONSTANTS.MAPPER_DATA['conflict_mapper'][module][id][column]){
            return SANDBOX_CONSTANTS.MAPPER_DATA['conflict_mapper'][module][id][column][label]
        }
        return sync_source;
    };

    methods.getColumnName = function (column) {
        if ( SANDBOX_CONSTANTS.COLUMN_MAPPING[column]){
            return SANDBOX_CONSTANTS.COLUMN_MAPPING[column];
        }
        return null;
    };

    methods.getValueChanges = function(column, value, module_key){
        switch(column){
            case 'location_id':
                value[0] = SANDBOX_CONSTANTS.MAPPER_DATA['cmdb/location'][value[0]];
                value[1] = SANDBOX_CONSTANTS.MAPPER_DATA['cmdb/location'][value[1]];
                break;
            case 'scoreboard_level_id':
                value[0] = SANDBOX_CONSTANTS.MAPPER_DATA['scoreboard_level'][value[0]];
                value[1] = SANDBOX_CONSTANTS.MAPPER_DATA['scoreboard_level'][value[1]];
                break;
            case 'business_calendar_id':
                value[0] = SANDBOX_CONSTANTS.MAPPER_DATA['business_calendar'][value[0]];
                value[1] = SANDBOX_CONSTANTS.MAPPER_DATA['business_calendar'][value[1]];
                break;
            case 'category_id':
                value[0] = SANDBOX_CONSTANTS.MAPPER_DATA['catalog/category'][value[0]];
                value[1] = SANDBOX_CONSTANTS.MAPPER_DATA['catalog/category'][value[1]];
                break;
            case 'status':
                if(module_key=='state_machine/state_flow'){
                    value[0] = SANDBOX_CONSTANTS.MAPPER_DATA['state_machine/state_flow'].status[value[0]];
                    value[1] = SANDBOX_CONSTANTS.MAPPER_DATA['state_machine/state_flow'].status[value[1]];
                }
                break;
            case 'user_id':
            case 'agent_id':
            case 'head_id':
            case 'prime_user_id':
            case 'last_updated_user_id':
                value[0] = SANDBOX_CONSTANTS.MAPPER_DATA['user'][value[0]];
                value[1] = SANDBOX_CONSTANTS.MAPPER_DATA['user'][value[1]];
                break;
            case 'license_type':
                value[0] = SANDBOX_CONSTANTS.MAPPER_DATA.model_constants["agent"].license_type[value[0]];
                value[1] = SANDBOX_CONSTANTS.MAPPER_DATA.model_constants["agent"].license_type[value[1]];
                break;
            case 'visibility':
                value[0] = SANDBOX_CONSTANTS.MAPPER_DATA.model_constants["catalog/item"].visibility[value[0]];
                value[1] = SANDBOX_CONSTANTS.MAPPER_DATA.model_constants["catalog/item"].visibility[value[1]];
                break;
            case 'item_type':
                value[0] = SANDBOX_CONSTANTS.MAPPER_DATA.model_constants["catalog/item"].item_type[value[0]];
                value[1] = SANDBOX_CONSTANTS.MAPPER_DATA.model_constants["catalog/item"].item_type[value[1]];
                break;
            case 'form_type':
                value[0] = SANDBOX_CONSTANTS.BUSINESSRULE_FORM_TYPE[value[0]];
                value[1] = SANDBOX_CONSTANTS.BUSINESSRULE_FORM_TYPE[value[1]];
                break;
            case 'user_type':
                value[0] = SANDBOX_CONSTANTS.BUSINESSRULE_USER_TYPE[value[0]];
                value[1] = SANDBOX_CONSTANTS.BUSINESSRULE_USER_TYPE[value[1]];
                break;
            case 'rule_type':
                if(value[0] == 1) {
                    value[0] = "Unselected";
                    value[1] = "Selected";
                } else {
                    value[0] = "Selected";
                    value[1] = "Unselected";
                }
                break;
            case 'flags':
                if(value[0] == 1) {
                    value[0] = "Selected";
                    value[1] = "Unselected";
                } else {
                    value[0] = "Unselected";
                    value[1] = "Selected";
                }
                break;
            case 'business_function':
                value[0] = SANDBOX_CONSTANTS.BUSINESS_FUNCTION_VALUES[value[0]];
                value[1] = SANDBOX_CONSTANTS.BUSINESS_FUNCTION_VALUES[value[1]];
                break;
            case "group_id":
                value[0] = SANDBOX_CONSTANTS.MAPPER_DATA["group"][value[0]];
                value[1] = SANDBOX_CONSTANTS.MAPPER_DATA["group"][value[1]];
                break;
            case "impact":
                asset_impacts =
                    SANDBOX_CONSTANTS.MAPPER_DATA["model_constants"]["cmdb/config_item"][
                    "impact"
                    ];
                value[0] = asset_impacts[value[0]];
                value[1] = asset_impacts[value[1]];
                break;
            case "department_id":
                value[0] = SANDBOX_CONSTANTS.MAPPER_DATA["itil/department"][value[0]];
                value[1] = SANDBOX_CONSTANTS.MAPPER_DATA["itil/department"][value[1]];
                break;
            case "depreciation_id":
                value[0] = SANDBOX_CONSTANTS.MAPPER_DATA["cmdb/finance/depreciation"][value[0]];
                value[1] = SANDBOX_CONSTANTS.MAPPER_DATA["cmdb/finance/depreciation"][value[1]];
                break;
            case "workspace_id":
                value[0] = SANDBOX_CONSTANTS.MAPPER_DATA["workspaces"][value[0]];
                value[1] = SANDBOX_CONSTANTS.MAPPER_DATA["workspaces"][value[1]];
                break;
        }
        return value;
    };
    methods.typeChanges = function(values, module_key, column, child_action_type){
        var message = '';
        jQuery.each(values, function(key, value){
            var trans_key = "js_translations.sandbox."+module_key+"."+column+".";
            if(value["enabled"] && value["value"]) {
                trans_key += (value["enabled"][1] ? 'enabled_rename_msg' : 'disabled_rename_msg');
                message += I18n.t(trans_key, {value: key, new_val: value["value"][1]})
            } else if (value["enabled"]) {
                trans_key += (value["enabled"][1] ? 'enabled_msg' : 'disabled_msg');
                message += I18n.t(trans_key, {value: key})
            } else if (value["value"]) {
                trans_key += 'rename_msg';
                message += I18n.t(trans_key, {value: key, new_val: value["value"][1]})
            }
            message += "<br>";
        });

        return message;
    };

    methods.customizedTicketOptions = function(values){
        var message = '';
        var value_translation = "value_change_message_new";
        jQuery.each(values, function(key, value){
            jQuery.each(value, function(id, choice){
                message += I18n.t("js_translations.sandbox."+value_translation, {
                    column: key == "agent_choices" ? "Agent choice" : "Requester choice", 
                    from_value: choice[0], 
                    to_value: choice[1] 
                   });
                   message += "<br><br>";
            });
        });
        return message;
    }

    methods.getValueChangesFromObject = function(values, module_key, column, child_action_type){
        var message = '', name = '', mapper_name = '', list = '', leader_list = '';
        var value_translation = "value_change_message_new";
        jQuery.each(values, function(key, value){
            if(module_key === 'itil/product' && column === 'itil/product_vendor' && (child_action_type === 'modified' || (child_action_type === 'conflict'))){
             
              for (var key in value) {

                if (value.hasOwnProperty(key)) {
                  var temp_to_value = value[key][1]  || I18n.t("js_translations.sandbox.none");
                  var temp_from_value = value[key][0] || I18n.t("js_translations.sandbox.none");
                  if(key === 'warranty'){
                    //appending months text if column in waranty
                    temp_to_value += ' '+ I18n.t("js_translations.sandbox.itil/product_vendor.months");
                  }
                  message += I18n.t("js_translations.sandbox."+value_translation, {
                    column: I18n.t("js_translations.sandbox." + column + "."+ key + "_msg"),
                    from_value: temp_from_value,
                    to_value: temp_to_value 
                  });
                  message += "<br>";
                }
              }
            }else if(module_key == 'workflow/wf_base' && (column == 'workflow/workflow_event' || column == 'workflow/workflow_node')){
                if(key == 'data' || key == 'additional_config'){
                    message += I18n.t("js_translations.sandbox." + module_key + "."+ column + "."+ key + "_msg");
                }
                else{
                    message += I18n.t("js_translations.sandbox."+value_translation, {
                        column: I18n.t("js_translations.sandbox." + module_key + "."+ column + "."+ key + "_msg"),
                        from_value: value[0] || I18n.t("js_translations.sandbox.none"),
                        to_value: value[1] || I18n.t("js_translations.sandbox.none")
                    });
                }
                message += "<br>";
              }else if (module_key == 'workflow/wf_base' && column === 'additional_config'){
                message += I18n.t("js_translations.sandbox."+value_translation, {
                    column: I18n.t("js_translations.sandbox." + module_key + "."+ column + "."+ key + "_msg"),
                    from_value: value[0].asset_type_id,
                    to_value: value[1].asset_type_id
                  });
            }
            else if(child_action_type == 'added' || child_action_type == 'deleted'){
                if(column == 'agent_group' || column == 'user_role'){
                    agent_name = (sandboxMethods.getItemName(column, key.replace('.txt',''), column, value, child_action_type));
                    list += ', ' + agent_name;
                    if(column === 'agent_group' && value['leader'] == true){
                        leader_list += ', ' + agent_name;
                    }
                }
                else if(column == 'user_email'){
                    list += ', ' + (value['email'] || list);
                }
                else if((column == 'helpdesk/nested_ticket_field') || (column == 'itil/nested_field')){
                    list += ', ' + (value['label'] || list);
                }
                else if(column == 'itil/product_vendor'){
                  list += ', ' + SANDBOX_CONSTANTS.MAPPER_DATA['itil/vendor'][value['vendor_id']];
                }else{
                    list += ', ' + (value['name'] || value['label'] || value['value']);
                }
            }else if (module_key == 'itil/credentials'){
                message = I18n.t("js_translations.sandbox." + module_key + ".secret_updated_msg");
            }
            else{
                if(value) {
                jQuery.each(value, function(name, val) {
                    mapper_name = sandboxMethods.getItemName(column, key.replace('.txt',''), column, val);

                    if(name == 'stop_sla_timer'){
                        var type = val[1] ? 'disabled' : 'enabled';
                        message += I18n.t("js_translations.sandbox." + module_key + "."+ column + "."+ name + "_msg", { name: mapper_name , type: I18n.t("js_translations.sandbox."+ type) });
                    }
                    else if (name == 'sla_timer') {
                        message += I18n.t("js_translations.sandbox." + module_key + "." + column + "." + name + "_msg", {name: mapper_name});
                    }
                    else if(name == 'deleted'){
                        message += I18n.t("js_translations.sandbox." + module_key + "."+ column + "."+ name + "_msg", { name: mapper_name });
                    }
                    else if(name == 'helpdesk/section_field' || name == 'itil/section_field' || (column == 'itil/nested_field' && name == 'description')){
                        message += I18n.t("js_translations.sandbox." + module_key + "."+ column + "."+ name + "_msg"); 
                    }
                    else if(column == 'helpdesk/section_field' && name == 'position'){
                        message += I18n.t("js_translations.sandbox." + module_key + "."+ column + "."+ name + "_msg"); 
                    }
                    else if(column == 'user_email' && name == 'primary_role'){
                        message += I18n.t("js_translations.sandbox." + module_key + "."+ name + "_msg");
                    }
                    else if (name == 'visible' && column == 'helpdesk/ticket_source'){
                         var state = val[1] ? "enabled" : "disabled"; 
                         message +=I18n.t("js_translations.sandbox." + module_key + "." + column + "." + state +"_msg", {name: mapper_name});
                    }
                    else if (name == 'choice_options' && column == 'helpdesk/field_choice_ws_mapping'){
                        message +=I18n.t("js_translations.sandbox." + module_key + "." + column + "." + name +"_msg");
                   }
                    else if (column === 'agent_group'){
                        if(name === 'observer'){
                            var translation_prefix = "js_translations.sandbox."+module_key+"."+ column + "_";
                            var user = sandboxMethods.getItemName(column, key.replace('.txt',''), column, value, child_action_type);
                            var from = I18n.t( translation_prefix + ( val[0] ? "observer" : "member"));
                            var to = I18n.t( translation_prefix + ( val[1] ? "observer" : "member"));
                            message += I18n.t(translation_prefix + name + "_modified_msg", {user: user, from:from, to:to});
                        }
                        if(name === 'leader'){
                            var granted_or_revoked = val[1] ? "added" : "deleted";
                            var user = sandboxMethods.getItemName(column, key.replace('.txt',''), column, value, child_action_type);
                            message += I18n.t("js_translations.sandbox." + module_key + "."+ column + "_leader_"+ granted_or_revoked + "_msg", { list: user });
                        }
                    }
                    else if (column === 'helpdesk/nested_ticket_field' && module_key === 'helpdesk/ticket_field' && name === 'state' && child_action_type === 'modified'){ //Skipping the description entries for nested_ticket_fields for a ticket_field
                        return;
                    }
                    else{
                        var column_text = I18n.t("js_translations.sandbox."+ module_key +"."+ column + "."+ name + "_msg", {name: mapper_name});

                        if(column == 'contact_field_data'){
                            column_text = name;
                        }

                        message += I18n.t("js_translations.sandbox."+value_translation, {
                            column: column_text,
                            from_value: val[0] || I18n.t("js_translations.sandbox.none"),
                            to_value: val[1] || I18n.t("js_translations.sandbox.none")
                        });
                    }
                        
                    message += "<br>";
                });
                }
            }
        });

        if(child_action_type == 'added' || child_action_type == 'deleted'){
            message += I18n.t("js_translations.sandbox." + module_key + "."+ column + "_"+ child_action_type + "_msg", { list: list.substr(2) });
            if (column === 'agent_group' && leader_list != ''){
                message += ("<br>" + I18n.t("js_translations.sandbox." + module_key + "."+ column + "_leader_"+ child_action_type + "_msg", { list: leader_list.substr(2) }));
            }
        }

        return message;
    };

    methods.createFieldList = function(value, column, module_obj, child_action_type, column_text){
        var fieldList = [], allFields = value.length;
        if(column == 'groups_visible'){
            module_obj = 'group';
        }
        for(var i=0; i<allFields; i++){
            if(module_obj == 'state_machine/state_flow'){
                if(SANDBOX_CONSTANTS.MAPPER_DATA['state_machine/state_flow']){
                    fieldList.push(SANDBOX_CONSTANTS.MAPPER_DATA['state_machine/state_flow'].state[value[i]]);
                }
            }else{
                fieldList.push(SANDBOX_CONSTANTS.MAPPER_DATA[module_obj][value[i]] || '');
            }
        }

        if(column == 'state_machine/state_transition'){
            column_text = I18n.t("js_translations.sandbox." + module_obj + "."+ column + "." + column_text , { list: fieldList.join(", "), from_status: child_action_type }); 
        }
        else if(module_obj == 'state_machine/state_flow'){
            column_text = I18n.t("js_translations.sandbox." + module_obj + "."+ column + "." + column_text , { list: fieldList.join(", ") });
        }else{
            column_text = I18n.t("js_translations.sandbox.service_catalog.catalog/item." + column + "." + column_text, { list: fieldList.join(", ") });
        }
        return column_text; 
      }

    methods.parseModuleDesc = function(column, column_text, value, module_key, child_action_type){
        var value_translation = "value_change_message_new";
        var column_name = column;
        if(module_key == 'state_machine/state_flow' && column == 'state_list' || column == 'state_properties' || column == 'state_machine/state_transition'){
            column_text = sandboxMethods.createFieldList(value, column, module_key, child_action_type, column_text);
            column = module_key;
        }
        else if(jQuery.inArray(module_key, SANDBOX_CONSTANTS.ITIL_CUSTOM_FIELD_LIST) != -1){
            module_key = 'itil/form_fields';
        }
        else if(module_key == 'itil/department' && column == 'members'){
            column = module_key;
            var allMembers = [];
            for(var i=0; i<value.length; i++){
                allMembers.push(SANDBOX_CONSTANTS.MAPPER_DATA["user"][value[i]]);
            }
            value = allMembers.join(", ");
        }
        else if((module_key == 'itil/department' || module_key == 'department_form') && ((value[0] == null || value[0] == true || value[0] == false) && (value[1] == true || value[1] == false))){
            column = module_key
        }
        else if(module_key == 'service_catalog'){
            if(column == 'configs'){
                if(value[0] == null)
                    value[0] = {"subject": ""};
                if(value[1] == null){
                    value[1] = {"subject": ""};
                }
                value = [value[0].subject, value[1].subject];
            }
            else if(column == 'additional_catalog_items' || column == 'groups_visible'){
                return sandboxMethods.createFieldList(value, column, 'catalog/item', '', column_text);
            }
            else if(column == 'fields'){
                if(column_text === 'lookup_conditions' ||column_text == 'visible_in_portal' || column_text == 'date_only' || column_text == 'field_options.visible_in_portal' || column_text == 'required' || column_text == 'choices' || column_text == 'section'){
                    column = module_key;
                    column_name = column_text;
                }
                column_text = I18n.t("js_translations.sandbox.service_catalog.custom_fields."+ column_text);
            }
            else if(column == 'quantity_visibility' || column == 'attachment_visibility' || column == 'create_child' || column == 'cost_visibility' || column == 'delivery_time_visibility'){
                column_text = I18n.t("js_translations.sandbox.service_catalog.catalog/item."+ column);
                column = module_key;
            }         
        }
        else if(module_key == 'itil/business_object'){
            var desc = '';
            jQuery.each(value, function(column, values) {
                if(column_text === 'required'){
                    var req_val = values[1] ? "enabled" : "disabled";
                    desc += I18n.t("js_translations.sandbox."+module_key+".required_msg", {type: I18n.t("js_translations.sandbox."+ req_val)})
                }else if(column_text === 'label'){
                    desc +=  I18n.t("js_translations.sandbox."+value_translation, {
                            column: I18n.t("js_translations.sandbox." + module_key +"."+column+"."+column_text),
                            from_value: values[0] || I18n.t("js_translations.sandbox.none"),
                            to_value: values[1] || I18n.t("js_translations.sandbox.none") });
                    desc += "<br><br>";
                }

                if (column == 'description' || column == 'title') {
                    desc +=  I18n.t("js_translations.sandbox."+value_translation, {
                            column: I18n.t("js_translations.sandbox." + module_key +"."+column),
                            from_value: values[0] || I18n.t("js_translations.sandbox.none"),
                            to_value: values[1] || I18n.t("js_translations.sandbox.none") });
                    desc += "<br><br>";
                }else if(column == 'lego/lego_record' || column === 'fields'){
                    var records_value = values;
                    if(column === 'lego/lego_record')
                        column = 'records';
                    if(records_value['modified_count'] > 0){
                        desc += records_value['modified_count'] +  ' ' + I18n.t('js_translations.sandbox.itil/business_object.' + column + '.modified');
                    }
                    if(records_value['added_count'] > 0){
                        desc += records_value['added_count'] +  ' ' +  I18n.t('js_translations.sandbox.itil/business_object.' + column + '.added');
                    }
                    if(records_value['deleted_count'] > 0){
                        desc += records_value['deleted_count'] +  ' ' +  I18n.t('js_translations.sandbox.itil/business_object.' + column + '.deleted');
                    }
                    if(records_value['conflict_count'] > 0){
                        desc += records_value['conflict_count'] +  ' ' + I18n.t('js_translations.sandbox.itil/business_object.' + column + '.modified');
                    }
                }
            });
            return desc;
        }else if (module_key == 'itil/credentials'){
            if(column == 'credential_type' && value[0] !== undefined && value[1] !== undefined){
                value = [CREDENTIALS_CONSTANTS.CREDENTIAL_TYPES[value[0]], CREDENTIALS_CONSTANTS.CREDENTIAL_TYPES[value[1]]]
            }else if (column == 'credential_data'){
                column = module_key;
            }else if(column == 'active'){
                var type = value[1] ? 'activated' : 'deactivated';
                return column_text + " " +I18n.t("js_translations.sandbox." + module_key + ".active_msg", { type: I18n.t("js_translations.sandbox."+ type) });
            }
        }else if ((jQuery.inArray(module_key, SANDBOX_CONSTANTS.SERVICE_FORM_MODULES) >= 0) && (column_name == 'required_for_closure' || column_name == 'required_for_create' || column_name == 'choices')){
            column = (column_text == SANDBOX_CONSTANTS.TASK_STATUS) ? 'task_status_generic' : 'service_form';
        }else if (jQuery.inArray(module_key, SANDBOX_CONSTANTS.SERVICE_FORM_MODULES) >= 0 && (jQuery.inArray(column_name, ['sdeleted', 'recovered', 'ola_enabled', 'ola_disabled', 'added']) >= 0 || child_action_type == 'added')){
                column = 'task_status';
        }else if (module_key == 'document_template') {
          if (column == 'description'){
            return  I18n.t("js_translations.sandbox."+value_translation, {
                            column: I18n.t("js_translations.sandbox." + module_key +"."+column),
                            from_value: value[0] || I18n.t("js_translations.sandbox.none"),
                            to_value: value[1] || I18n.t("js_translations.sandbox.none") });
            }else if (column == 'state'){
               var doc_state = { 0 : "inactive" , 1 : "active" };
               return  I18n.t("js_translations.sandbox."+ value_translation, {
                               column: I18n.t("js_translations.sandbox." + module_key +"."+ column),
                               from_value: I18n.t("js_translations.sandbox." + module_key +"." + doc_state[value[0]]) || I18n.t("js_translations.sandbox.none"),
                               to_value: I18n.t("js_translations.sandbox." + module_key +"."+ doc_state[value[1]]) || I18n.t("js_translations.sandbox.none") });
            }
        } else if (module_key === 'business_calendar_policy' && column === 'data') {
            column = 'condition_data';
        }


        switch (column){
            case 'service_catalog': 
                if(column_name == 'choices'){
                    return I18n.t("js_translations.sandbox."+module_key+".choices");
                }
                else if(column_name == 'section'){
                    return I18n.t("js_translations.sandbox."+module_key+".section");
                }
                else if (column_name === 'lookup_conditions') {
                    return I18n.t("js_translations.sandbox." + module_key + ".lookup_conditions");
                }
                else{
                    var type = JSON.parse(value[1]) ? 'enabled' : 'disabled';
                    return column_text + " " +I18n.t("js_translations.sandbox." + module_key + ".checkbox_value", { type: I18n.t("js_translations.sandbox."+ type) });
                }
            case 'state_machine/state_flow':
                return column_text;
            case 'itil/department':
            case 'department_form':
                if(column_name == 'members'){
                    return I18n.t("js_translations.sandbox."+module_key+"."+column_name + "_"+child_action_type + sandboxMethods.isMSPColumn(module_key, column_name, ""), {list: value}); 
                }
                else if(column_name == 'choices'){
                    return I18n.t("js_translations.sandbox."+module_key+".choices", { name: column_text });
                }else{
                    var type = value[1] ? 'enabled' : 'disabled';
                    return column_text + " " +I18n.t("js_translations.sandbox." + module_key + ".checkbox_value", { type: I18n.t("js_translations.sandbox."+ type) });
                }
            case 'ticket_assign_type':
            case 'observer_notification':
            case 'required_for_agent':
            case 'required_in_portal':
            case 'visible_in_portal':
            case 'editable_in_portal':
            case 'editable_in_signup':
            case 'required_for_closure':
            case 'visible_in_approvals_page':
            case 'populate_users':
            case 'required':
            case 'active':
            case 'restricted':
            case 'approval_required':
                if(module_key == 'helpdesk/sla_policy')
                    var type = value[1] ? 'activated' : 'deactivated';
                else
                    var type = value[1] ? 'enabled' : 'disabled';
                
                return I18n.t("js_translations.sandbox." + module_key + "."+ column + sandboxMethods.isMSPColumn(module_key, column, "_msg"), { type: I18n.t("js_translations.sandbox."+ type) });
            
            case 'occasional':
                var type = value[1] ? 'occasional' : 'full_time';
                return I18n.t("js_translations.sandbox." + module_key + "."+ column + "_msg", { type: I18n.t("js_translations.sandbox."+ type) });

            case 'workflow_states':
                var state = sandboxMethods.getItemName(column, value[1], column_text, '');
                return I18n.t("js_translations.sandbox." + module_key + "."+ column + "_msg", { state: state });

            case 'change_types':
                return sandboxMethods.typeChanges(value, module_key, column, child_action_type);
            case 'customized_ticket_options':
                return sandboxMethods.customizedTicketOptions(value);
            case 'helpdesk/ticket_status':
            case 'helpdesk/ticket_source':
            case 'helpdesk/field_choice_ws_mapping':
            case 'itil/status':
            case 'helpdesk/picklist_value':
            case 'itil/picklist_value':
            case 'helpdesk/nested_ticket_field':
            case 'itil/nested_field':
            case 'helpdesk/section':
            case 'helpdesk/section_field':
            case 'helpdesk/section_picklist_value_mapping':
            case 'contact_field_choice':
            case 'agent_group':
            case 'user_role':
            case 'workflow/workflow_node':
            case 'workflow/workflow_event':
            case 'cmdb/picklist_value':
            case 'itil/product_vendor':
            case 'cmdb/ci_type_field_values':
            case 'itil/credentials':
                return sandboxMethods.getValueChangesFromObject(value, module_key, column, child_action_type);
            case 'filter_data':
                return  I18n.t("js_translations.sandbox." + module_key + "."+column+"_updated_msg");
            case 'field_options':
                var updatedOption = value[0] && Object.keys(value[0] || {})[0];
                return I18n.t("js_translations.sandbox." + module_key + "."+ column +  "_msg." + updatedOption);
            case 'signature_html':
            case 'scopes':
            case 'privileges':
            case 'report_privileges':
            case 'business_time_data':
            case 'holiday_data':
            case 'assign_time':
            case 'escalate_to':
            case 'escalations':
            case 'conditions':
            case 'deleted':
            case 'helpdesk_agent':
            case 'ancestry':
            case 'helpdesk/sla_detail':
            case 'position':
            case 'rule_data':
            case 'condition_data':
            case 'description':
            case 'configs.requested_for':
                return I18n.t("js_translations.sandbox." + module_key + "."+ column + sandboxMethods.isMSPColumn(module_key, column, "_msg") );
            case 'additional_config':
                return I18n.t("js_translations.sandbox."+value_translation, {
                 column: column_text, 
                 from_value: I18n.t("js_translations.sandbox.cmdb/ci_type.all_assets"), 
                 to_value: SANDBOX_CONSTANTS.MAPPER_DATA['cmdb/ci_type'][value[1]] || I18n.t("js_translations.sandbox.none") 
                });
            case 'business_rule_states':
                if(value[1] == 3)
                    var type = "activated";
                else
                    var type = "deactivated";
                 return I18n.t("js_translations.sandbox." + module_key + "."+ column + "_msg", { type: type });
            case 'service_form':
              if(column_name == 'required_for_closure' || column_name == 'required_for_create'){
                var type = value[1] ? 'enabled' : 'disabled';
                return I18n.t("js_translations.sandbox.service_form." + column_name + "_msg", { type: I18n.t("js_translations.sandbox."+ type) });
              } else if(column_name == 'choices')  {
                 return I18n.t("js_translations.sandbox.service_form.choices", { name: column_text });
              }
            case 'task_status':
                var property = column_name.split('_')[0];
                var type = column_name.split('_')[1];
                if(type){
                    return I18n.t("js_translations.sandbox.task_status." + property + "_msg", { type: I18n.t("js_translations.sandbox."+ type), list: value.join(", ") });
                }else{
                    return I18n.t("js_translations.sandbox.task_status." + property + "_msg", { list: value.join(", ") });
                }
            case 'task_status_generic':
                return I18n.t("js_translations.sandbox.update_message", { column: I18n.t("js_translations.sandbox.state_machine/state_flow.status") });
            default:
                value = sandboxMethods.getValueChanges(column, value, module_key);
                if((jQuery.inArray(module_key, SANDBOX_CONSTANTS.FIELD_ARRAY) != -1) && (column == 'label_in_portal' || column == 'label')) {
                    column_text = I18n.t("js_translations.sandbox." + module_key + "." + column + sandboxMethods.isMSPColumn(module_key, column, "_msg"));
                }
                else if((jQuery.inArray(module_key, SANDBOX_CONSTANTS.FIELD_ARRAY) != -1) && (column == 'placeholder' || column == 'helptext' || column == 'level2_placeholder' || column == 'level3_placeholder')) {
                    column_text = I18n.t("js_translations.sandbox." + module_key + "." + column);
                }
                else if(module_key == 'state_machine/state_flow' && column == 'status' || column == 'last_updated_user_id'){
                    column_text = I18n.t("js_translations.sandbox." + module_key + "."+ column);
                }
                else if(module_key === 'helpdesk/ticket_field' && column === 'state'){
                    var action = sandboxMethods.getFieldState(value[1]);
                    return I18n.t('js_translations.sandbox.' + module_key + '.state.msg', { action: action });
                }
                else if(module_key === 'catalog/item' && column_text === 'parent_id'){
                   return I18n.t("js_translations.sandbox.update_message", {column: column_text});
                }else if(column == 'workspace_privilege' && module_key == 'agent'){
                    desc = "";
                    if(value[1].length > 0)
                        desc = I18n.t("js_translations.sandbox." + module_key + "." + column + '_added_msg', {list: value[1]}) + "<br>";
                    if(value[0].length > 0)
                        desc += I18n.t("js_translations.sandbox." + module_key + "." + column + '_deleted_msg', {list: value[0]});
                    return desc;
                }
                return I18n.t("js_translations.sandbox."+value_translation, {
                            column: column_text, 
                            from_value: value[0] || I18n.t("js_translations.sandbox.none"), 
                            to_value: value[1] || I18n.t("js_translations.sandbox.none") 
                        });
        }
    }

    methods.renderRowGroup = function(label, mod, icon, row_class){
        jQuery("#diff_body").append('<tr id="row_'+mod.replaceAll('/','_')+'" class="row-group-header row-header '+(row_class || '')+'"><td><span>'+label+'</span></td> <td></td><td></td><td></td><td></td></tr>');
        jQuery('.diff-nav ul').append("<li class='"+(row_class || '')+"'><a class="+icon+" href='#row_"+mod.replaceAll('/','_')+"'>" + label + "</a></li>");
    }

    methods.renderSyncsource = function(conflict_class, radio_name, sync_source){
        row_string = ""
        if(SANDBOX_CONSTANTS.CONFIRM_CHANGES == SANDBOX_CONSTANTS.CONFIRM_CHANGES_COMPLETED_STATUS && sync_source == undefined){
            conflict_class = 'resolved-conflict';
            sync_source = 'sandbox';
        }
        var prod_source = I18n.t("js_translations.sandbox.sync_source_production");
        var sandbox_source = I18n.t("js_translations.sandbox.sync_source_sandbox");
        if (conflict_class === 'resolved-conflict') {
            if (sync_source == 'production') {
                row_string += "<td class = 'resolved-conflict-radio sync-source-row'><span class= 'sync-source-label'><label> <input value='production' class='type_radio_1 radio-tick' name='" + radio_name + " 'type='radio' checked disabled/>" +
                prod_source + "</label></span><span class= 'sync-source-label'><label><input value='sandbox' class='type_radio_2 radio-tick' name='" + radio_name + " 'type='radio' disabled/>" + sandbox_source + "</label></span></td>" +
                "</tr>";
            } else if (sync_source == 'sandbox') {
                row_string += "<td class = 'resolved-conflict-radio sync-source-row'><span class= 'sync-source-label'><label> <input value='production' class='type_radio_1 radio-tick' name='" + radio_name + " 'type='radio' disabled/>" +
                prod_source + "</label></span><span class= 'sync-source-label'><label><input value='sandbox' class='type_radio_2 radio-tick' name='" + radio_name + " 'type='radio' checked disabled/>" + sandbox_source + "</label></span></td>" +
                "</tr>";
            }
        } else if (conflict_class === "label-conflict") {
            row_string += "<td class = 'sync-source-row'><span class= 'sync-source-label'><label> <input value='production' class='type_radio_1 radio-tick' name='" + radio_name + " 'type='radio'/>" +
             prod_source + "</label></span><span class= 'sync-source-label'><label><input value='sandbox' class='type_radio_2 radio-tick' name='" + radio_name + " 'type='radio'/>" + sandbox_source + "</label></span></td>" +
            "</tr>";
        }
        return row_string; 
    }

    methods.constructRow = function(row){
        var row_class = '', conflict_class = '';
        if ((jQuery.inArray(row.module_key, SANDBOX_CONSTANTS.FIELD_ARRAY) != -1) || row.module_key == 'department_form')  {
            row_class = 'group-by-rows';
        }
        var msg = row.action.msg;
        var desc = row.desc;
        var mod_info;
        if(row.action.type == 'conflict' || row.action.type == 'sync_error'){
            if(row.sync_source){
                var sync_source = row.sync_source;
            }else if(row.service_catalog_fields === true){
                var sync_source = this.getFieldSyncSource('catalog/item',parseInt(row.id), row.column, row.column_text);
            }else if(row.module_key === 'department_form'){
                var sync_source = this.getFieldSyncSource('department_form','0', 'fields', row.column_text);
            }else if(row.module_key === 'service_catalog' && row.module_url.indexOf("categories") === -1){
                var sync_source = this.getSyncSource('catalog/item', parseInt(row.id), row.column);
                var sync_source = this.getFieldSyncSource('service_form', SANDBOX_CONSTANTS.TASK_FORM_MODULE_MAPPING[row.module_key], 'fields', row.column_text);
            }else if(row.column == 'helpdesk/ticket_source'){
                var sync_source = this.getSyncSource(row.column, row.child_item_id[0] + ".txt", 'visible');
            }else if(row.column == 'cmdb/ci_type_field'){
                var sync_source = this.getSyncSource(row.column, row.parent_item_id + "_" + row.child_item_id + ".txt", 'label');
            }
            else{
                var sync_source = this.getSyncSource(row.module_key, row.id+".txt", row.column);
            }
        }
        if(SANDBOX_CONSTANTS.VALIDATION_DATA != undefined) {
            var validation_obj = SANDBOX_CONSTANTS.VALIDATION_DATA[row.module_key];
            if(row.module_key == "catalog/item" && row.column == "fields"){
                validation_obj = SANDBOX_CONSTANTS.VALIDATION_DATA["service_catalog"];
            } else if(row.module_key == "service_catalog" && !validation_obj){
                validation_obj = SANDBOX_CONSTANTS.VALIDATION_DATA['catalog_errors'];
            } else if(row.module_key === "itil/form_fields" && !validation_obj) {
                validation_obj = SANDBOX_CONSTANTS.VALIDATION_DATA['itil/custom_form_field'];
            }else if(row.module_key === "helpdesk/ticket_field") {
                if(row.column == 'helpdesk/ticket_source' && !validation_obj){
                    validation_obj = SANDBOX_CONSTANTS.VALIDATION_DATA['helpdesk/ticket_source'];
                    if(validation_obj){
                        tkt_src_values = validation_obj.uniq_error.map(function (id) { return "".concat(id, ".txt");}).filter(function (id) {return row.data[id];}).map(function (id) {return row.data[id].id ? row.data[id].value : row.data[id].value[1];}).join(',');
                    }
                }
                else if(row.column == 'helpdesk/ticket_status'){
                    validation_obj = SANDBOX_CONSTANTS.VALIDATION_DATA['helpdesk/ticket_status'];
                    if(validation_obj){
                        row.id = Object.values(row.data || {})[0].id;
                    }
                }
                else if(row.column == 'helpdesk/field_choice_ws_mapping'){
                    validation_obj = SANDBOX_CONSTANTS.VALIDATION_DATA['helpdesk/field_choice_ws_mapping'];
                    if(validation_obj){
                        row.id = Object.values(row.data || {})[0].id;
                    }
                }
            }else if(jQuery.inArray(row.module_key, SANDBOX_CONSTANTS.ITIL_CUSTOM_FIELD_LIST) !== -1
                && SANDBOX_CONSTANTS.VALIDATION_DATA['itil/status']) {
                mod_info = "itil_status";
                validation_obj = SANDBOX_CONSTANTS.VALIDATION_DATA['itil/status'];
            }else if(row.module_key === "itil/department" &&
                SANDBOX_CONSTANTS.VALIDATION_DATA['itil/department_user'] &&
                SANDBOX_CONSTANTS.VALIDATION_DATA['itil/department_user']["uniq_error"][row.id]){
                validation_obj = SANDBOX_CONSTANTS.VALIDATION_DATA['itil/department_user'];
                mod_info = "dept_users";
            }else if(row.module_key === "cmdb/ci_type") {
              validation_obj = SANDBOX_CONSTANTS.VALIDATION_DATA;
            }else if(!validation_obj && row.module_key == "agent"){
                mod_info = row.module_key;
                validation_obj = SANDBOX_CONSTANTS.VALIDATION_DATA['user'];
            }else if(!validation_obj && row.module_key == "user" && SANDBOX_CONSTANTS.VALIDATION_DATA['user_email']){
                mod_info = 'user_email';
                validation_obj = SANDBOX_CONSTANTS.VALIDATION_DATA['user_email'];
            }else if(!validation_obj && row.module_key == "itil/cab"){
                validation_obj = SANDBOX_CONSTANTS.VALIDATION_DATA['group'];
            }
        }
        if (row.module_key === 'cmdb/ci_type' && validation_obj != undefined)
        { 
            jQuery.each(validation_obj, function(key, values) {
                    var item_validation_data = validation_obj[key];
                    if (item_validation_data != undefined) {
                        for (var error_key in item_validation_data) {                        
                          if (error_key === 'uniq_error'){
                            if (item_validation_data[error_key] !== undefined) {
                            for(var i = 0; i<item_validation_data[error_key].length; i++){
                              var ciTypeId, ciTypeField, ciType, ciFileName, isValid;

                              if(key === 'cmdb/ci_type' ){
                                ciType = SANDBOX_CONSTANTS.MAPPER_DATA['cmdb/ci_type'][item_validation_data[error_key][i]];
                              }else if(key === 'cmdb/ci_type_field' ){
                                ciTypeId =  SANDBOX_CONSTANTS.MAPPER_DATA['ci_type_map'][item_validation_data[error_key][i]];
                                ciTypeField = SANDBOX_CONSTANTS.MAPPER_DATA['cmdb/ci_type_field'][item_validation_data[error_key][i]];
                                ciType = SANDBOX_CONSTANTS.MAPPER_DATA['cmdb/ci_type'][ciTypeId];
                              }else if(key === 'cmdb/ci_type_field_values' || key === 'cmdb/picklist_value' || key === 'cmdb/nested_field'){
                                ciFileName =  item_validation_data[error_key][i]+'.txt';
                                isValid = row.data && Object.keys(row.data || {}).indexOf(ciFileName) != -1;
                              }

                                if((isValid) || (row.module_key === 'cmdb/ci_type' && ciType === row.module_ui_text) || (key === 'cmdb/ci_type_field' && ciTypeField == row.column_text && ciType === row.module_ui_text) ){
                                  conflict_class = 'label-conflict';
                                  msg = I18n.t("js_translations.sandbox.validation_error");
                                  desc = I18n.t("js_translations.sandbox."+error_key+"_msg");
                                }
                            }    
                            }                          
                          }else if ((key === 'cmdb_ci_type' && error_key == row.module_ui_text) || ((key === 'cmdb_ci_type_field' || key === 'cmdb_nested_field') && error_key == row.column_text)) {
                              if(row.module_key === 'cmdb/ci_type'){
                                conflict_class = 'label-conflict';
                                msg = I18n.t("js_translations.sandbox.validation_error");
                                //Directly displaying the desc recieved, as it is translated in backend.
                              var erroMessageObj = item_validation_data[error_key];
                              desc = erroMessageObj[Object.keys(erroMessageObj || {})[0]];
                              }else{
                                conflict_class = 'label-conflict';
                                msg = I18n.t("js_translations.sandbox.validation_error");
                                desc = I18n.t("js_translations.sandbox."+error_key+"_msg");
                              }                                
                            } 
                        }
                    }                 
            });
        }else if (row.module_key == "department_form" && validation_obj != undefined)
        {
            jQuery.each(validation_obj, function(key, values) {
                var isUniqError = (key == "uniq_error") && values.hasOwnProperty("uniq_error");
                if(isUniqError){
                    conflict_class = 'label-warning';
                    msg = I18n.t("js_translations.sandbox.validation_warning");
                }
            });
        } else if ((row.module_key == "service_catalog" || (row.module_key == "catalog/item" && row.column == "fields")) && validation_obj != undefined) {
            jQuery.each(validation_obj, function(key, values) {
                var isUniqError = (key == row.module_ui_text && values.hasOwnProperty("uniq_error") && values["uniq_error"].includes(row.column_text));
                if(isUniqError){
                    conflict_class = "label-warning";
                    msg = I18n.t("js_translations.sandbox.validation_warning");
                    desc = I18n.t("js_translations.sandbox.uniq_error_msg");
                }
            });
            if (row.module_key == "service_catalog" && SANDBOX_CONSTANTS.VALIDATION_DATA['catalog_errors']){
                jQuery.each(SANDBOX_CONSTANTS.VALIDATION_DATA['catalog_errors'], function(key, values){
                    if(!values || values.length == 0){
                        return;
                    }
                    var isUniqError = (key == "uniq_error");
                    if(isUniqError && values.indexOf(parseInt(row.id)) != -1){
                        msg = I18n.t("js_translations.sandbox.validation_warning");
                        conflict_class = 'label-warning';
                        desc = I18n.t("js_translations.sandbox."+key+"_msg");
                    }
                });
            }
        }
        else if (row.module_key == "itil/business_object" && validation_obj){
            msg = I18n.t("js_translations.sandbox.validation_error");
            conflict_class = 'label-conflict';
            jQuery.each(validation_obj, function(key, values){
                desc = I18n.t("js_translations.sandbox."+key+"_msg");
            });
        }
        else if(validation_obj !== undefined && mod_info === "itil_status") {
                var values = validation_obj.uniq_error;
                var state_list = [];
                jQuery.each(values, function(index, v) {
                    state_list.push(SANDBOX_CONSTANTS.MAPPER_DATA["itil/status"][v]);
                });
                msg = I18n.t("js_translations.sandbox.validation_warning");
                conflict_class = 'label-warning';
                desc += "<br/>" + I18n.t("js_translations.sandbox.status_uniq_msg", {values: state_list.join(", ")});
        }
        else if(validation_obj !== undefined && mod_info === "dept_users") {
                var dept_map = validation_obj.uniq_error;
                if(dept_map && dept_map[row.id]) {
                    var user_list = [];
                    jQuery.each(dept_map[row.id], function(index, v) {
                        user_list.push(SANDBOX_CONSTANTS.MAPPER_DATA["user"][v]);
                    });
                    if(user_list && user_list.length) {
                        msg = I18n.t("js_translations.sandbox.validation_warning");
                        conflict_class = 'label-warning';

                        desc += "<br/>" + I18n.t("js_translations.sandbox.dept_user_msg", {user_list: user_list.join(", ")});
                    }
                }
        }
        else if(validation_obj !== undefined && (mod_info == "agent" || mod_info == "user_email")) {
            jQuery.each(validation_obj, function(key, values){
                if (values.indexOf(parseInt(row.id)) != -1) {
                    msg = I18n.t("js_translations.sandbox.validation_warning");
                    conflict_class = 'label-warning';
                    desc = I18n.t("js_translations.sandbox."+key+"_msg");
                }
            });
        }
        else if (validation_obj != undefined && SANDBOX_CONSTANTS.VALIDATION_DATA['helpdesk/ticket_source'] && window.tkt_src_values){
            tkt_src_values = '<span class="conflict-list">' + tkt_src_values + '</span>';
            msg = I18n.t("js_translations.sandbox.validation_error");
            conflict_class = 'label-conflict';
            jQuery.each(validation_obj, function(key, values){
                tkt_src_values += '<br>' + I18n.t("js_translations.sandbox."+key+"_msg");
            });
            desc += msg + ': ' + tkt_src_values;
        }
        else if (validation_obj != undefined && SANDBOX_CONSTANTS.VALIDATION_DATA['cmdb/config_item']){
            jQuery.each(validation_obj, function(key, values){
                if (row.id == key) {
                    msg = I18n.t("js_translations.sandbox.sync_error");
                    conflict_class = 'label-warning';
                    desc = I18n.t("js_translations.sandbox.config_item_msg", {validation_error: values});
                }
            });
        }
        else if (row.id != undefined && validation_obj != undefined) {
            jQuery.each(validation_obj, function(key, values){
                if (values.indexOf(parseInt(row.id)) != -1) {
                    msg = I18n.t("js_translations.sandbox.validation_warning");
                    conflict_class = 'label-warning';
                    desc = I18n.t("js_translations.sandbox."+key+"_msg");  
                }
            });
        }
        if ((row.action.type == 'conflict'  || row.action.type == 'sync_error') && sync_source != null) {
            conflict_class = 'resolved-conflict';
        } else if ((row.action.type == 'conflict' || row.action.type == 'sync_error') && sync_source == null) {
            conflict_class = 'label-conflict';
        }
        if (row.action.type == 'sync_error') {
            msg = I18n.t("js_translations.sandbox.conflict");
        }
        if(row.child_action == true){
            var radio_name = "dependent," + row.column + "," + row.parent_item_id + "," + row.column_text + "," + row.child_item_id;
        }
        else if (row.service_catalog_fields === true) {
            var radio_name = "parent," + row.module_key + "," + row.id + "," + row.column + "," + row.column_text + "," + row.label_name;
        } else if (row.module_key === 'catalog/item' && row.column === 'additional_catalog_items') {
          var item_system_id = SANDBOX_CONSTANTS.MAPPER_DATA[SANDBOX_CONSTANTS.DISPLAY_ID_MAPPER_KEY][row.module_key][row.id];
          var radio_name = "dependent,catalog/additional_item," + item_system_id + ",mandatory," + row.child_item_id;
        } else {
            mod_name = row.module_key;
            if (row.module_key === 'service_catalog' && row.module_url.indexOf("categories") !== -1) {
                mod_name = 'catalog/category';
            }
            var radio_name = "parent," + mod_name + "," + row.id + "," + row.column;
        }
        if (row_class.indexOf("group-by-rows") === -1) {
            row_class = row_class + " group-by-rows";
        }
        if(row.action.type === 'modified' && row.module_key === 'helpdesk/ticket_field' && row.column === 'helpdesk/nested_ticket_field' && desc === ""){ //Skipping the description rows where it is empty string for nested_ticket_fields
            return;
        }
        if(row.column === 'contact_field_data'){
          row.column_text = SANDBOX_CONSTANTS.MAPPER_DATA['contact_field'][row.column_text];
        }
        if(['modified', 'conflict'].includes(row.action.type) && row.module_key === 'catalog/item' && row.column === 'fields' && Object.keys(SANDBOX_CONSTANTS.MAPPER_DATA || {}).includes('catalog/item_field')){
          row.column_text = SANDBOX_CONSTANTS.MAPPER_DATA['catalog/item_field'][row.column_text];
        }
        if(row.column_text === ""){
            var mod_map = SANDBOX_CONSTANTS.MODULE_DETAILS_MAP[row.module_key] || SANDBOX_CONSTANTS.MODULE_DETAILS_MAP['none'];
            var ui_text = mod_map["ui_text"];
            var msp_column = sandboxMethods.isMSPColumn('modules', row.module_key, "");
            if(msp_column !== undefined && msp_column.length){
                ui_text = I18n.t("js_translations.sandbox." + row.module_key + "_msp");
            }
            if(row.module_key != 'contact_field' && jQuery.inArray(row.module_key, SANDBOX_CONSTANTS.FIELD_ARRAY) != -1){
                ui_text = I18n.t("js_translations.form_field")
            }
            row.column_text = ui_text;
        }
        var operation_class = conflict_class;
        var operation = msg;
        if((row.action.type == 'conflict' || row.action.type == 'sync_error')) {
            operation = I18n.t("js_translations.sandbox.modified");
            operation_class = conflict_class == 'label-conflict' ? 'label-conflict-esm' : operation_class
        }
        if(operation_class == "resolved-conflict" && row.module_key === "workflow/wf_base" && row.column == "sync_error" && row.invalid_update) {
            desc = I18n.t("js_translations.sandbox.workflow/wf_base.sync_error1");
            if (SANDBOX_CONSTANTS.VALIDATION_STATUS == 'completed'){
                operation = I18n.t("js_translations.sandbox.validation_warning");
                operation_class = 'label-warning';
            }
        }
        if(jQuery.inArray(row.module_key, SANDBOX_CONSTANTS.SERVICE_FORM_MODULES) >= 0 && row.id == SANDBOX_CONSTANTS.TASK_STATUS && row.column == "choices"){
            conflict_class = ''
        }
        var row_string = "<tr class=" + row_class + ">" +
            "<td></td>" +
            "<td><a id = 'item-column' href='" + row.module_url + "' target='_blank'><b>" + row.column_text + "</b></td>" +
            "<td><span class='" + operation_class + "'>" + operation + "</span></td>" +
            "<td>" + desc + "</td>";
        if (conflict_class === 'resolved-conflict') {
                row_string += sandboxMethods.renderSyncsource('resolved-conflict',radio_name,sync_source);
        } else if (conflict_class === "label-conflict" && sandboxMethods.is_sync_diff !== true) {
            row_string += sandboxMethods.renderSyncsource("label-conflict",radio_name);
        } else {
            row_string += "<td><span> </span><span> </span></td>" + "</tr>";
        }
        if (methods.prev_module_name != row.module_ui_text || methods.prev_module_name === "") {
            var td_elm = "<td><b> <span id = 'row-item-label'><i class='ficon-arrow-down fsize-16 ml8 mr12'></i>" + row.module_ui_text + "</span></b></td>";
            mod_ui_text = row.module_ui_text;
            if (mod_ui_text !== undefined && (mod_ui_text.length > 25)) {
                td_elm = "<td class = 'tooltip' title =" + row.module_ui_text + "><b> <span id = 'row-item-label'><i class='ficon-arrow-down fsize-16 ml8 mr12'></i>" + row.module_ui_text + "</span></b></td>";
            }
            methods.prev_module_name = row.module_ui_text;
            var row_string_head = "<tr class='row_item_header row-header'>" + td_elm + "<td></td><td></td><td></td><td></td></tr>";
            row_string = row_string_head + row_string;
        }

        return row_string;
    }

    methods.hasChildActionObjects = function(obj){
        return (obj.hasOwnProperty('modified') || obj.hasOwnProperty('conflict') || obj.hasOwnProperty('sync_error') || 
                obj.hasOwnProperty('added') || obj.hasOwnProperty('deleted'));
    }

    methods.parseChildActionData = function(data, column, column_text, module_key, module_url, module_ui_text, parent_action_type, item_id, parent_item_id){
        var row_html = '', child_action_type = parent_action_type, description = '', has_conflict = false, resolved_conflict_count = 0;
        jQuery.each(data, function(action_type, data_obj){ // each action type (modified: { 1.txt: {data} })

            if(action_type == 'conflict'){
                parent_action_type = 'conflict';
                has_conflict = true;
            }else{
                parent_action_type = 'modified';
            }

            if(['cmdb/nested_field', 'cmdb/ci_type_field', 'user_email', 'contact_field_data', 'lego/lego_record', 'helpdesk/field_choice_ws_mapping', 
                'cmdb/ci_level_0_field', 'cmdb/ci_level_1_field',  'cmdb/ci_level_2_field', 'cmdb/ci_level_3_field', 'cmdb/ci_level_4_field'].includes(column)
                || module_key === 'workflow/wf_base') {
                jQuery.each(data_obj, function(cf_file, cf_obj){ // { cf_str01: [a,b], cf_str02: [x,y]}
                    
                    child_item_id = cf_file.replace('.txt','');
                    column_text = (action_type == 'modified' ? 'visible' : column_text)
                    if(column == 'helpdesk/field_choice_ws_mapping'){
                        desc_obj = {};
                        desc_obj[cf_file] = cf_obj;
                        sync_source = sandboxMethods.getSyncSource(column, parent_item_id+'_'+child_item_id+'.txt', 'choice_options');
                        if(sync_source != null){
                            resolved_conflict_count++;
                        }
                        row_html += sandboxMethods.constructRow({
                            module_key: module_key,
                            module_url : module_url,
                            module_ui_text : module_ui_text,
                            column_text: column_text,
                            action: { msg: I18n.t("js_translations.sandbox." + parent_action_type), type: parent_action_type },
                            desc: sandboxMethods.parseModuleDesc(column, column_text, desc_obj, module_key, action_type),
                            data: data_obj,
                            id: item_id,
                            column: column,
                            child_action: true,
                            child_item_id: child_item_id,
                            parent_item_id: item_id,
                            sync_source: sync_source
                        });
                     }else if(module_key == 'workflow/wf_base'){

                        if(cf_obj['flow'])
                            delete cf_obj['flow'];
                        if(cf_obj['wf_event_id'])
                            delete cf_obj['wf_event_id'];

                        if(!jQuery.isEmptyObject(cf_obj)){
                            sync_source = sandboxMethods.getSyncSource(column, parent_item_id+'_'+child_item_id+'.txt', 'data');
                            if(sync_source != null){
                                resolved_conflict_count++;
                            }
                            column_text = sandboxMethods.getItemName(column, child_item_id, column_text, cf_obj)

                            if(parent_action_type == 'sync_error')
                                description = I18n.t("js_translations.sandbox."+ module_key + "."+ parent_action_type);
                            else if(action_type == 'added' || action_type == 'deleted')
                                description = I18n.t("js_translations.sandbox."+ module_key + "."+ column + "." + action_type);
                            else{
                                description = sandboxMethods.parseModuleDesc(column, column_text, cf_obj, module_key, action_type);
                            }

                            row_html += sandboxMethods.constructRow({
                                module_key: module_key,
                                module_url : module_url,
                                module_ui_text : module_ui_text,
                                column_text: column_text,
                                action: { msg: I18n.t("js_translations.sandbox." + parent_action_type), type: parent_action_type },
                                desc: description,
                                column: column,
                                id: item_id,
                                child_action: true,
                                child_item_id: child_item_id,
                                parent_item_id: parent_item_id,
                                sync_source: sync_source
                            });
                        }                            
                    }
                    else if(['contact_field_data', 'user_email', 'cmdb/ci_level_0_field', 'cmdb/ci_level_1_field', 'cmdb/ci_level_2_field', 'cmdb/ci_level_3_field', 
                        'cmdb/ci_level_4_field'].includes(column)) { // custom contact fields
                        jQuery.each(cf_obj, function(cf_key, cf_value){ // cf_str01: [a,b]
                            if(column == 'user_email' && sandboxMethods.ignoreColumnData(column, cf_key, [], {})){
                                return true;
                            }
                            sync_source = sandboxMethods.getSyncSource(column, parent_item_id+'_'+child_item_id+'.txt', sandboxMethods.getColumnName(cf_key) || cf_key);
                            if(sync_source != null){
                                resolved_conflict_count++;
                            }
                            column_text = cf_key == 'email' ? I18n.t("js_translations.sandbox.user.email") : cf_key;
                            if(column == 'user_email' && (action_type == 'added' || action_type == 'deleted')){
                                parent_action_type = action_type;
                                description = I18n.t("js_translations.sandbox.user.user_email_"+ action_type + "_msg", {list: cf_value});
                            }else{
                                var description_column_name = column_text;
                                if (column === 'contact_field_data') {
                                  description_column_name = SANDBOX_CONSTANTS.MAPPER_DATA['contact_field'][column_text];
                                }
                                description = sandboxMethods.parseModuleDesc(column, description_column_name, cf_value, module_key);
                            }
                            row_html += sandboxMethods.constructRow({
                                module_key: module_key,
                                module_url : module_url,
                                module_ui_text : module_ui_text,
                                column_text: column_text,
                                action: { msg: I18n.t("js_translations.sandbox." + parent_action_type), type: parent_action_type },
                                desc: description,
                                column: column,
                                id: item_id,
                                child_action: true,
                                child_item_id: child_item_id,
                                parent_item_id: parent_item_id,
                                sync_source: sync_source

                            });
                        });
                    }
                    else if( column == 'cmdb/ci_type_field' || column == 'cmdb/nested_field'){ // custom contact fields
                      var tmp_column_txt;
                      if(parent_action_type == 'sync_error')
                                description = I18n.t("js_translations.sandbox."+ module_key + "."+ parent_action_type);
                            else if(action_type == 'added' || action_type == 'deleted')
                                description = I18n.t("js_translations.sandbox."+ module_key + "."+ column + "." + action_type);
                            else{
                              description = '';
                              for (var key in cf_obj) {
                                if (cf_obj.hasOwnProperty(key)) {
                                  if(key === 'required'){
                                    var ciTypeFieldId = cf_file.replace('.txt','');
                                    tmp_column_txt = SANDBOX_CONSTANTS.MAPPER_DATA['cmdb/ci_type_field'][ciTypeFieldId];
                                    description += sandboxMethods.parseModuleDesc(key, cf_obj[key][1], cf_obj[key], module_key, action_type)+'<br>';  
                                  }
                                  else if(key === 'label'){
                                    tmp_column_txt = cf_obj[key][1];
                                    description += sandboxMethods.parseModuleDesc(column, cf_obj[key][1], cf_obj[key], module_key, action_type)+'<br>';
                                  }else{
                                    description += sandboxMethods.parseModuleDesc(column, column_text, cf_obj, module_key, action_type)+'<br>';
                                  }
                                  description += '<br>';
                                }
                              }   
                            }
                            row_html += sandboxMethods.constructRow({
                        module_key: module_key,
                        module_url : module_url,
                        module_ui_text : module_ui_text,
                        column_text: tmp_column_txt || cf_obj.label,
                        action: { msg: I18n.t("js_translations.sandbox." + parent_action_type), type: parent_action_type },
                        desc: description,
                        column: column,
                        id: item_id,
                        child_action: true,
                        child_item_id: child_item_id,
                        parent_item_id: parent_item_id
                    });                   
                  }
                  else if(column === 'cmdb/picklist_value' ){                   
                    if(parent_action_type == 'sync_error')
                              description = I18n.t("js_translations.sandbox."+ module_key + "."+ parent_action_type);
                          else if(action_type == 'added' || action_type == 'deleted'){
                            
                            description = I18n.t("js_translations.sandbox."+ module_key + "."+ column + "." + action_type);
                            description = sandboxMethods.parseModuleDesc(column, column_text, cf_obj, module_key, action_type);
                          }                         
                          else{
                              description = sandboxMethods.parseModuleDesc(column, column_text, cf_obj, module_key, action_type);
                          }
                          row_html += sandboxMethods.constructRow({
                      module_key: module_key,
                      module_url : module_url,
                      module_ui_text : module_ui_text,
                      column_text: cf_obj.label,
                      action: { msg: I18n.t("js_translations.sandbox." + parent_action_type), type: parent_action_type },
                      desc: description,
                      column: column,
                      id: item_id,
                      child_action: true,
                      child_item_id: child_item_id,
                      parent_item_id: parent_item_id
                  });                                    
                }
                else if (column == 'lego/lego_record'){
                    if (parent_action_type == 'conflict' || parent_action_type == 'modified' && action_type == 'conflict'){
                        sync_source = sandboxMethods.getSyncSource(column, parent_item_id+'_'+child_item_id+'.txt');
                        if(sync_source != null){
                            resolved_conflict_count++;
                        }
                        description = I18n.t("js_translations.sandbox."+ module_key + "."+ column + "." + action_type);
                        row_html += sandboxMethods.constructRow({
                            module_key: module_key,
                            module_url : module_url,
                            module_ui_text : module_ui_text,
                            column_text: I18n.t("js_translations.sandbox."+ module_key + "." + column + ".sync_error_record", {value: cf_obj["sandbox_data"].bo_display_id}),
                            action: { msg: I18n.t("js_translations.sandbox." + action_type), type: action_type },
                            desc: description,
                            column: column,
                            id: item_id,
                            child_action: true,
                            child_item_id: child_item_id,
                            parent_item_id: parent_item_id,
                            sync_source: sync_source
                        });      
                    }
                }
                });
            }else if(jQuery.inArray(module_key, SANDBOX_CONSTANTS.SERVICE_FORM_MODULES) >= 0 && parent_item_id === SANDBOX_CONSTANTS.TASK_STATUS && column === 'choices'){
                if (action_type === 'conflict'){
                    var conflicts = sandboxMethods.parseTaskCustomStatusConflict(data_obj);
                    jQuery.each(conflicts, function(operation, values){
                        switch(operation){
                            case 'status_value':
                                jQuery.each(values, function(status, value){
                                    var description = sandboxMethods.parseModuleDesc('', status, value, module_key)
                                    row_html += sandboxMethods.constructRow({
                                        module_key: module_key,
                                        module_url : module_url,
                                        module_ui_text : module_ui_text,
                                        column_text: I18n.t("js_translations.sandbox.state_machine/state_flow.status"),
                                        action: {msg: I18n.t("js_translations.sandbox." + action_type), type: action_type},
                                        desc: description,
                                        id: item_id,
                                        column: column
                                    });
                                });
                                
                                break;
                            case 'sdeleted':
                            case 'recovered':
                            case 'ola_enabled':
                            case 'ola_disabled':
                                var description = sandboxMethods.parseModuleDesc(operation, SANDBOX_CONSTANTS.TASK_STATUS, values, module_key)
                                row_html += sandboxMethods.constructRow({
                                    module_key: module_key,
                                    module_url : module_url,
                                    module_ui_text : module_ui_text,
                                    column_text: I18n.t("js_translations.sandbox.state_machine/state_flow.status"),
                                    action: {msg: I18n.t("js_translations.sandbox." + action_type), type: action_type},
                                    desc: description,
                                    id: item_id,
                                    column: column
                                });
                                break;
                        }
                    });
                } else if(action_type === 'added'){
                    var description = sandboxMethods.parseModuleDesc(action_type, SANDBOX_CONSTANTS.TASK_STATUS, data_obj, module_key, action_type);
                    row_html += sandboxMethods.constructRow({
                        module_key: module_key,
                        module_url : module_url,
                        module_ui_text : module_ui_text,
                        column_text: I18n.t("js_translations.sandbox.state_machine/state_flow.status"),
                        action: {msg: I18n.t("js_translations.sandbox." + action_type), type: action_type},
                        desc: description,
                        id: item_id,
                        column: column
                    });
                }
            }
            else{
                if(module_key == 'helpdesk/ticket_field' && column == 'helpdesk/ticket_source'){
                    child_item_id = Object.keys(data_obj || {});
                    sync_source = sandboxMethods.getSyncSource(column, child_item_id[0], 'visible');
                    child_item_id.forEach(function(name, index){
                        child_item_id[index] = name.replace('.txt','');
                    });
                    row_html += sandboxMethods.constructRow({
                        module_key: module_key,
                        module_url : module_url,
                        module_ui_text : module_ui_text,
                        column_text: column_text,
                        action: { msg: I18n.t("js_translations.sandbox." + parent_action_type), type: parent_action_type },
                        desc: sandboxMethods.parseModuleDesc(column, column_text, data_obj, module_key, action_type),
                        data: data_obj,
                        id: item_id,
                        column: column,
                        child_action: true,
                        child_item_id: child_item_id,
                        parent_item_id: item_id,
                        sync_source: sync_source
                    });
                }else{
                    if(module_key == 'contact_field' && column == 'contact_field_choice'){
                        child_item_id = Object.keys(data_obj || {});
                    }else{
                        child_item_id = Object.keys(parent_item_id["conflict"] || {});
                    }
                    child_item_id.forEach(function(name, index){
                        child_item_id[index] = name.replace('.txt','');
                    });
                    row_html += sandboxMethods.constructRow({
                        module_key: module_key,
                        module_url : module_url,
                        module_ui_text : module_ui_text,
                        column_text: column_text,
                        action: { msg: I18n.t("js_translations.sandbox." + parent_action_type), type: parent_action_type },
                        desc: sandboxMethods.parseModuleDesc(column, column_text, data_obj, module_key, action_type),
                        data: data_obj,
                        id: item_id,
                        column: column,
                        child_action: true,
                        child_item_id: child_item_id,
                        parent_item_id: item_id
                    });
                }
            }
        });
        if(has_conflict == false){
            resolved_conflict_count++;
        }
        return {row_html: row_html, resolved_conflict_count: resolved_conflict_count};
    }

    methods.parseLifeCycle = function(data, column, column_text, module_key, module_url, module_ui_text, action_type, value, item_id){
        var row_html = '';
        if(column == 'state_list' || column == 'state_properties'){
            jQuery.each(data[column], function(action,val){
               row_html += sandboxMethods.constructRow({
                        module_key: module_key,
                        module_url : module_url,
                        module_ui_text : module_ui_text,
                        column_text: "",
                        action: {msg: I18n.t("js_translations.sandbox." + action), type: action},
                        desc: sandboxMethods.parseModuleDesc(column, action, val, module_key),
                        column: column,
                        id: item_id
                    });
            
            });
        }
        else if(column == 'state_machine/state_transition'){
            jQuery.each(data['state_machine/state_transition'], function(action,states){
                jQuery.each(states, function(state_name, transition){
                    if(SANDBOX_CONSTANTS.MAPPER_DATA['state_machine/state_flow'].state){
                        column_text = SANDBOX_CONSTANTS.MAPPER_DATA['state_machine/state_flow'].state[state_name];
                        row_html += sandboxMethods.constructRow({
                            module_key: module_key,
                            module_url : module_url,
                            module_ui_text : module_ui_text,
                            column_text: column_text,
                            action: {msg: I18n.t("js_translations.sandbox." + action), type: action},
                            desc: sandboxMethods.parseModuleDesc(column, action, transition, module_key, column_text),
                            column: column,
                            id: item_id
                        });
                    }
                });
            });
        }
        else{
            if (!data['valid_sync_error'])
                value =  I18n.t("js_translations.sandbox." + module_key + ".updated");
            row_html += sandboxMethods.constructRow({
                        module_key: module_key,
                        module_url : module_url,
                        module_ui_text : module_ui_text,
                        column_text: '',
                        action: {msg: I18n.t("js_translations.sandbox.sync_error"), type: 'sync_error'},
                        desc: value,
                        column: column,
                        id: item_id,
                        invalid_update: data['invalid_update']
                    });
        }
        return row_html;
    }

    methods.parseDocumentTemplateAttachment = function (column, data, module_key, module_url, module_ui_text, item_id) {
        var row_html = '', conflict_count = 0;
        jQuery.each(data[column],function(action_type, val){
        var modifiedKeys = Object.keys(val || {});
        child_item_id = modifiedKeys[0].replace('.txt','');
             row_html += sandboxMethods.constructRow({
                module_key: module_key,
                module_url : module_url,
                module_ui_text : module_ui_text,
                column_text: I18n.t("js_translations.sandbox."+ module_key + "." + column + ".name"),
                action: { msg: I18n.t("js_translations.sandbox." + action_type), type: action_type },
                desc: I18n.t("js_translations.sandbox."+ module_key + "." + column + "." + action_type),
                data: val,
                id: item_id,
                column: column,
                child_action: true,
                child_item_id: child_item_id,
                parent_item_id: item_id,
                sync_source: sandboxMethods.getSyncSource(column, item_id + '_' + child_item_id +'.txt', 'attachment')
                        });
        });
    return {row_html: row_html, conflict_count: conflict_count};
    }

    methods.parseServiceCatalog = function(column, data, module_key, module_url, module_ui_text, item_id){
        var row_html = '', conflict_count = 0;
        var position_updated = [];
        if(column == 'additional_catalog_items' || column == 'groups_visible' || column == 'itil/attachment'){
            var new_module_key = 'catalog/item';
            jQuery.each(data[column],function(action,val){
                if(column == 'additional_catalog_items' && (action == 'modified' || (sb_new_arch && action == 'conflict'))){
                    var modifiedKeys = Object.keys(val || {});
                    if (modifiedKeys !== undefined) {
                      parent_item_id = SANDBOX_CONSTANTS.MAPPER_DATA[SANDBOX_CONSTANTS.DISPLAY_ID_MAPPER_KEY][new_module_key][item_id];
                    for(var i=0; i<modifiedKeys.length; i++){
                        child_item_id = modifiedKeys[i].replace('.txt','');
                        var item_system_id = SANDBOX_CONSTANTS.MAPPER_DATA[SANDBOX_CONSTANTS.DISPLAY_ID_MAPPER_KEY][new_module_key][item_id];
                        var additional_item_id = SANDBOX_CONSTANTS.MAPPER_DATA[SANDBOX_CONSTANTS.DISPLAY_ID_MAPPER_KEY][new_module_key][child_item_id];
                        var additional_item_system_id = SANDBOX_CONSTANTS.MAPPER_DATA[SANDBOX_CONSTANTS.MOD_MAP_KEY]['catalog/additional_item'][item_system_id + '_' + additional_item_id];
                        var fieldName = SANDBOX_CONSTANTS.MAPPER_DATA["catalog/item"][modifiedKeys[i]];
                        if (val[modifiedKeys[i]]['mandatory'] != undefined) {
                            var status = val[modifiedKeys[i]]['mandatory'][1] ? 'enable' : 'disable';
                            var des = I18n.t("js_translations.sandbox.service_catalog.catalog/item.additional_catalog_items.modified" + "." + status, {
                                name: fieldName
                            });
                            row_html += sandboxMethods.constructRow({
                                module_key: new_module_key,
                                module_url: module_url,
                                module_ui_text: module_ui_text,
                                column_text: I18n.t("js_translations.sandbox." + module_key + ".catalog/item." + column + ".name"),
                                action: {
                                    msg: I18n.t("js_translations.sandbox." + action),
                                    type: action
                                },
                                desc: des,
                                column: column,
                                parent_item_id: parent_item_id,
                                child_item_id: additional_item_system_id,
                                sync_source: sandboxMethods.getSyncSource('catalog/additional_item', parent_item_id + '_' + additional_item_system_id +'.txt', 'mandatory'),
                                id: item_id
                            });
                        }
                        if (val[modifiedKeys[i]]['position'] != undefined) {
                            position_updated.push(fieldName);
                        }
                    }
                    if (position_updated.length) {
                        row_html += sandboxMethods.constructRow({
                            module_key: new_module_key,
                            module_url: module_url,
                            module_ui_text: module_ui_text,
                            column_text: I18n.t("js_translations.sandbox." + module_key + ".catalog/item." + column + ".name"),
                            action: {
                                msg: I18n.t("js_translations.sandbox.modified"),
                                type: 'modified'
                            },
                            desc: I18n.t("js_translations.sandbox.service_catalog.catalog/item.additional_catalog_items.reordered"),
                            column: column,
                            id: item_id
                        });
                    }
                    }
                }else if( catalog_icon_enabled && column == 'itil/attachment' ){
                   var modifiedKeys = Object.keys(val || {});
                   if(modifiedKeys !== undefined){
                        child_item_id = modifiedKeys[0].replace('.txt','');
                        parent_item_id = SANDBOX_CONSTANTS.MAPPER_DATA['display_id_mapper'][new_module_key][item_id];
                        row_html += sandboxMethods.constructRow({
                            module_key: new_module_key,
                            module_url : module_url,
                            module_ui_text : module_ui_text,
                            column_text: I18n.t("js_translations.sandbox."+ module_key + ".catalog/item." + column + ".name"),
                            action: {msg: I18n.t("js_translations.sandbox." + action), type: action},
                            desc: I18n.t("js_translations.sandbox."+ module_key + ".catalog/item." + column + "." + action),
                            column: column,
                            id:  item_id,
                            parent_item_id: parent_item_id,
                            child_item_id: child_item_id,
                            child_action: true,
                            sync_source: sandboxMethods.getSyncSource(column, parent_item_id + '_' + child_item_id +'.txt', 'icon')
                        });
                   }
                }else{
                    row_html += sandboxMethods.constructRow({
                            module_key: new_module_key,
                            module_url : module_url,
                            module_ui_text : module_ui_text,
                            column_text: I18n.t("js_translations.sandbox."+ module_key + ".catalog/item." + column + ".name"),
                            action: {msg: I18n.t("js_translations.sandbox." + action), type: action},
                            desc: sandboxMethods.parseModuleDesc(column, action, val, module_key),
                            column: column,
                            id:  item_id
                        });
                }
            });
        }else if(column == 'fields'){
            jQuery.each(data.fields,function(action,val){
                if (val !== undefined) {
                for(var i=0;i<val.length;i++){  
                    if(action == 'added' || action == 'deleted'){
                        row_html += sandboxMethods.constructRow({
                            module_key: module_key,
                            module_url : module_url,
                            module_ui_text : module_ui_text,
                            column_text: val[i],
                            action: {msg: I18n.t("js_translations.sandbox." + action), type: action},
                            desc: I18n.t("js_translations.sandbox.service_catalog.custom_fields." + action),
                            column: column
                        });
                    }
                    else if(action == 'modified' || action == 'conflict'){
                        module_key = module_key === 'service_catalog' ? 'catalog/item' : module_key;
                        module_key_id = module_key === 'catalog/item' ? parseInt(item_id) : item_id+'.txt';
                        sync_source = sandboxMethods.getFieldSyncSource(module_key, module_key_id, column, Object.keys(val[i] || {})[0]);
                        if(Object.keys(val[i][Object.keys(val[i])]).length === 0){
                            label_name = Object.keys(val[i] || {})[0];
                            value = [label_name, label_name];
                            row_html += sandboxMethods.constructRow({
                                module_key: module_key,
                                module_url : module_url,
                                module_ui_text : module_ui_text,
                                column_text: Object.keys(val[i] || {}),
                                action: {msg: I18n.t("js_translations.sandbox." + action), type: action},
                                desc: sandboxMethods.parseModuleDesc(column, label_name, value, module_key),
                                column: column,
                                id: item_id,
                                service_catalog_fields: true,
                                label_name: label_name,
                                sync_source: sync_source
                            });
                        }else{
                            jQuery.each(val[i][Object.keys(val[i])], function(label_name,value){
                                if (sb_new_arch && Array.isArray(value) && (value[0] == null && value[1] == 'false') || (value[0] == 'false' && value[1] == null)) {
                                    return true;
                                }
                                sync_source = sandboxMethods.getFieldSyncSource(module_key, module_key_id, column, Object.keys(val[i] || {})[0], label_name);
                                row_html += sandboxMethods.constructRow({
                                    module_key: module_key,
                                    module_url : module_url,
                                    module_ui_text : module_ui_text,
                                    column_text: Object.keys(val[i]),
                                    action: {msg: I18n.t("js_translations.sandbox." + action), type: action},
                                    desc: sandboxMethods.parseModuleDesc(column, label_name, value, module_key),
                                    column: column,
                                    id: item_id,
                                    service_catalog_fields: true,
                                    label_name: label_name,
                                    sync_source: sync_source
                                });
                            });
                        }
                        if(action == 'conflict' && sync_source == null){
                            conflict_count++;
                        }
                    }
                }
                }
            });
        }
        return {row_html: row_html, conflict_count: conflict_count};
    }

    methods.parseRowData = function (renderData, action_type, mod_ui_text, mod_url, mod_key, sub_mod_key) {
        if(renderData == undefined) {
            return;
        }
        var row_html = '', conflict_count = 0;

        jQuery.each(renderData, function( file_name, data ) { // module obj
            var item_id = file_name.split(".")[0],
                module_url = mod_url.replace("{id}", item_id),
                module_ui_text = mod_ui_text,
                module_key = mod_key;

                if(module_key == 'cmdb/config_item'){
                    module_url = mod_url.replace("{id}", data['display_id']);
                }

                if(module_key == 'service_catalog'){
                if(sub_mod_key == "catalog/category")
                    module_url = module_url.replace("{form_type}", "categories");
                else
                    module_url = module_url.replace("{form_type}", "items");
            }
            if(jQuery.inArray(module_key, SANDBOX_CONSTANTS.FIELD_ARRAY) != -1 && jQuery.inArray(item_id,SANDBOX_CONSTANTS.PLANNING_FIELDS_ID_LIST) != -1){
                column_text = SANDBOX_CONSTANTS.PLANNING_FIELDS_MAPPING[item_id];
            }
            else if(jQuery.inArray(module_key, SANDBOX_CONSTANTS.FIELD_ARRAY) == -1 && module_key != 'department_form'){ // not for requester fields
                module_ui_text = sandboxMethods.getItemName(module_key, item_id, module_ui_text, data, sub_mod_key);
            }
            else{
                var column_text = sandboxMethods.getItemName(module_key, item_id, module_ui_text, data, sub_mod_key);
            }
            if(module_key == 'workflow/wf_base'){
              if(data.module_id == 5){
                module_url = module_url.replace('{module_name}', 'asset');
              }else{
                var mod_name = SANDBOX_CONSTANTS.MAPPER_DATA['mod_map'][module_key][item_id];
                mod_name = (mod_name == 'ittask' ? 'task' : mod_name) || 'ticket';
                module_url = module_url.replace('{module_name}', mod_name);
              }
                
            }
            if (module_key === 'business_rule') {
                var mod_name = SANDBOX_CONSTANTS.MAPPER_DATA['mod_map'][module_key][item_id];
                if (mod_name === 'ticket') {
                    mod_name = '';
                } else {
                    mod_name = mod_name + "_";
                }
                module_url = module_url.replace('{module_name}', mod_name);
            }
            if(module_key === 'helpdesk/sla_policy') {
                var mod_name = SANDBOX_CONSTANTS.MAPPER_DATA['mod_map'][module_key][item_id];
                if (!mod_name || mod_name === 'ticket') {
                    mod_name = '';
                } else {
                    mod_name = mod_name + "_";
                }
                module_url = module_url.replace('{module_name}', mod_name);
            }            
            if(jQuery.inArray(module_key, SANDBOX_CONSTANTS.SERVICE_FORM_MODULES) >= 0){
                module_ui_text = mod_ui_text;
            }
            if(action_type == "modified" || action_type == "conflict" || action_type == "sync_error") {
                jQuery.each(data, function (column, value) { // single item obj
                  var is_asset_wf_ci_type, tempAssetTypeIds = [];
                  if(Array.isArray(value) && value[0] && value[0].hasOwnProperty('asset_type_id')){                   
                   tempAssetTypeIds = value.map(function(a) {return a.asset_type_id;});
                   is_asset_wf_ci_type = !tempAssetTypeIds.every(function(item) {return item === tempAssetTypeIds[0]});
                  }
                  if(is_asset_wf_ci_type || !sandboxMethods.ignoreColumnData(module_key, column, value, data) ){
                        if(module_key == 'department_form'){
                            column_text = file_name
                        }
                        else if(module_key == 'itil/department'){
                            if(column == 'name' || column == 'description' || column == 'prime_user_id' || column == 'head_id'){
                                column_text = I18n.t("js_translations.sandbox." + module_key + "." + column + sandboxMethods.isMSPColumn(module_key, column, ""));
                            }
                            else if(column == 'members'){
                                column_text = I18n.t("js_translations.sandbox." + module_key + "." + column);
                            }
                            else{
                                column_text = column;
                            }
                        }

                        if(module_key === 'workflow/wf_base' && column === 'additional_config' ){
                          column_text = I18n.t("js_translations.sandbox." + module_key + ".asset_type");
                        }else if(  module_key === 'cmdb/ci_type' && column === 'cmdb/ci_type_field_values'){                        
                         var ci_type_id = SANDBOX_CONSTANTS.MAPPER_DATA.ci_type_map[item_id];
                         module_ui_text = sandboxMethods.getItemName(mod_key, ci_type_id, module_ui_text, data, sub_mod_key);
                         column_text = sandboxMethods.getItemName(column, item_id, module_ui_text, data, sub_mod_key);
                       }
                        else if(  module_key === 'cmdb/ci_type' && column === 'cmdb/ci_type_field'){
                            column_text = sandboxMethods.getItemName(module_key, item_id, module_ui_text, data, sub_mod_key);
                          }else if (module_key === 'cmdb/ci_type' && column === 'cmdb/picklist_value' || column === 'cmdb/nested_field'){
                            
                            column_text = sandboxMethods.getItemName(column, item_id, module_ui_text, data, sub_mod_key);
 
                          }else if(column == 'workspace_privilege' && module_key == 'agent'){
                            jQuery.each(value, function (operation, val) { // single item obj
                                column_text = I18n.t("js_translations.sandbox." + module_key + "." + column);
                            });
                        }else if(jQuery.inArray(module_key, SANDBOX_CONSTANTS.FIELD_ARRAY) == -1 && module_key != 'department_form' && module_key != 'itil/department' && module_key != 'service_catalog'){
                            column_text = I18n.t("js_translations.sandbox." + module_key + "." + column + sandboxMethods.isMSPColumn(module_key, column, ""));
                        }
                        if(module_key == 'helpdesk/sla_policy' && data['deleted'] != undefined){
                            module_ui_text = data['name'][0];
                            module_url = mod_url.split('{id}')[0];
                        }

                        if(module_key == 'state_machine/state_flow' && column == 'status' || column == 'last_updated_user_id'){
                            column_text = '';
                        }
                        if((module_key == 'state_machine/state_flow' || module_key == 'workflow/wf_base') && (column == 'valid_sync_error' || column == 'invalid_update')){
                            return;
                        }
                        if(module_key == 'state_machine/state_flow' && column == 'state_list' || column == 'state_machine/state_transition' || column == 'state_properties' || column == 'sync_error'){
                            row_html += sandboxMethods.parseLifeCycle(data, column, column_text, module_key, module_url, module_ui_text, action_type, value, item_id);
                        }
                        else if(module_key =='service_catalog' && column == 'additional_catalog_items' || column == 'fields' || column == 'groups_visible' || column == 'itil/attachment'){
                            var sc_row_data = sandboxMethods.parseServiceCatalog(column, data, module_key, module_url, module_ui_text, item_id);

                            row_html += sc_row_data.row_html;
                            conflict_count += sc_row_data.conflict_count;
                        }
                        else if(column == 'itil/document_template_attachment' && module_key == "document_template"){
                            var sc_row_data = sandboxMethods.parseDocumentTemplateAttachment(column, data, module_key, module_url, module_ui_text, item_id);
                            row_html += sc_row_data.row_html;
                            conflict_count += sc_row_data.conflict_count;
                        }
                        else if(sandboxMethods.hasChildActionObjects(data[column]) && column != 'privileges' && column != 'scopes'){ // {modified : {}}
                            if(column === 'cmdb/picklist_value' || column === 'cmdb/nested_field'){
                              var ci_type_id = SANDBOX_CONSTANTS.MAPPER_DATA['ci_type_map'][item_id];    
                              module_ui_text = sandboxMethods.getItemName(module_key, ci_type_id, column);
                              module_url = mod_url.replace("{id}", ci_type_id);
                            }
                            if(jQuery.inArray(module_key, SANDBOX_CONSTANTS.SERVICE_FORM_MODULES) >= 0 && item_id == SANDBOX_CONSTANTS.TASK_STATUS && column == 'choices'){
                                var description = sandboxMethods.parseModuleDesc(column, SANDBOX_CONSTANTS.TASK_STATUS, data, module_key);
                                row_html += sandboxMethods.constructRow({
                                    module_key: module_key,
                                    module_url : module_url,
                                    module_ui_text : module_ui_text,
                                    column_text: I18n.t("js_translations.sandbox.state_machine/state_flow.status"),
                                    action: {msg: I18n.t("js_translations.sandbox." + action_type), type: action_type},
                                    desc: description,
                                    column: column
                                });
                            }
                            if(module_key == 'agent'){
                              var parent_item_id =  data['user_id'];
                            }else{
                              var parent_item_id =  item_id;
                            }
                            var sc_row_data = sandboxMethods.parseChildActionData(data[column], column, column_text, module_key, module_url, module_ui_text, action_type, item_id, parent_item_id);
                            row_html += sc_row_data.row_html;
                            var resolved_conflict_count = sc_row_data.resolved_conflict_count;
                        }
                        else if(module_key === 'itil/business_object'){
                            if(SANDBOX_CONSTANTS.VISITED[module_key].indexOf(item_id) !== -1)
                                return;
                            SANDBOX_CONSTANTS.VISITED[module_key].push(item_id);
                            var field_prop = '';
                            if (column == 'description' || column == 'title'){
                                field_prop = I18n.t("js_translations.sandbox."+module_key+"."+column)
                            }
                            else if (column == 'lego/lego_record'){
                                field_prop = I18n.t("js_translations.sandbox."+module_key+"."+column+".object_record")
                            }
                        column_text = sandboxMethods.parseModuleDesc(column, column_text, data, module_key, '');
                           row_html += sandboxMethods.constructRow({
                                module_key: module_key,
                                module_url : module_url,
                                module_ui_text : SANDBOX_CONSTANTS.MAPPER_DATA['itil/business_object'][item_id],
                                column_text: field_prop,
                                action: {msg: I18n.t("js_translations.sandbox." + action_type), type: action_type},
                                desc: column_text,
                                column: column,
                                id: item_id
                            });
                        }
                        else{
                            if(module_key == 'service_catalog'){
                                column_text = I18n.t("js_translations.sandbox." + module_key + "." + sub_mod_key + "." + column);
                                if(column == 'configs')
                                    column_text = I18n.t("js_translations.sandbox." + module_key + "." + sub_mod_key + "." + column + ".subject");
                                if (sb_new_arch && Array.isArray(value) && (value[0] == null && value[1] == false) || (value[0] == false && value[1] == null)) {
                                    return true;
                                }
                            }else if(module_key == 'workflow/wf_base' && column == 'status'){
                                column = 'workflow_states';
                            }else if(module_key == 'business_rule' && column == 'state') {
                                column = 'business_rule_states';
                            }else if (module_key == 'itil/credentials' && column == 'credential_data'){
                                column_text = I18n.t("js_translations.sandbox."+module_key+".secret_key");
                            }
                            var description;
                            if(module_key == 'workflow/wf_base' && column === 'additional_config'){
                              description = sandboxMethods.parseModuleDesc(column, column_text, tempAssetTypeIds, module_key);                           
                            }else if(module_key == 'cmdb/ci_type' && column === 'disabled'){
                              var disabled_key = value[1] ? 'disabled' : 'enabled';
                              description = I18n.t("js_translations.sandbox." + module_key + "." + disabled_key +"_msg");  
                            }else if((column === 'status' || column === 'acq_mode') && mod_key=== 'itil/product'){
                              var statusMapping = [];
                              if (value !== undefined) {
                              for(var i=0; i < value.length; i++){                              
                                statusMapping.push(I18n.t("js_translations.sandbox." + module_key + "." + column + value[i]));
                              }
                              }
                              description = sandboxMethods.parseModuleDesc(column, column_text, statusMapping, module_key);                            
                            }else if(column === 'ci_type_id'  && mod_key=== 'itil/product'){
                              var assetTypeMapping = [];
                              if (value !== undefined) {
                              for(var i=0; i < value.length; i++){     
                                assetTypeMapping.push(SANDBOX_CONSTANTS.MAPPER_DATA['cmdb/ci_type'][value[i]]);
                              }
                              }
                              description = sandboxMethods.parseModuleDesc(column, column_text, assetTypeMapping, module_key);                            
                            }else if(jQuery.inArray(module_key, SANDBOX_CONSTANTS.SERVICE_FORM_MODULES) >= 0){
                                column_text = file_name;
                                description = sandboxMethods.parseModuleDesc(column, column_text, value, module_key);
                            }else if(column == 'field_options' && SANDBOX_CONSTANTS.TPCR_CUSTOM_FIELD_LIST.includes(module_key)){
                                description = value;
                            }else{
                              description = sandboxMethods.parseModuleDesc(column, column_text, value, module_key);
                            }
                            row_html += sandboxMethods.constructRow({
                                        module_key: ((module_key == 'service_catalog' && sub_mod_key != 'catalog/category') ? 'catalog/item' : module_key),
                                        module_url : module_url,
                                        module_ui_text : module_ui_text,
                                        column_text: column_text,
                                        action: {msg: I18n.t("js_translations.sandbox." + action_type), type: action_type},
                                        desc: description,
                                        id: item_id,
                                        column: column
                                    });
                        }

                        // Get conflict rows count

                        if (sub_mod_key === 'catalog/item'){
                            sync_source = sandboxMethods.getSyncSource('catalog/item', parseInt(item_id), column);
                        }else{
                            sync_source = sandboxMethods.getSyncSource(module_key, item_id+'.txt', column);
                        }
                        if((action_type == 'conflict' || action_type == "sync_error") && sync_source == null && !(module_key =='service_catalog' && column == 'fields')){
                            conflict_count++;
                        }
                        if(resolved_conflict_count && conflict_count > 0){
                            conflict_count -= resolved_conflict_count;
                            if(conflict_count < 0){
                                conflict_count = 0;
                            }
                        }
                    }
                });
            }
            
            else if(action_type == "added" || action_type == "deleted") {
                if(module_key == 'department_form' || jQuery.inArray(module_key, SANDBOX_CONSTANTS.SERVICE_FORM_MODULES) >= 0)
                    column_text = file_name;
                else if(jQuery.inArray(module_key, SANDBOX_CONSTANTS.FIELD_ARRAY) != -1){
                    column_text = data['label'];
                }
                else
                    column_text = '';

                if(action_type == 'deleted'){
                    if(module_key == 'workflow/wf_base')
                        module_url = mod_url.replace('{module_name}_','').split('{id}')[0];
                    else
                        module_url = mod_url.split('{id}')[0];
                }

                if(jQuery.inArray(module_key, SANDBOX_CONSTANTS.ITIL_CUSTOM_FIELD_LIST) != -1){
                    module_key = 'itil/form_fields';
                } else if(jQuery.inArray(module_key, SANDBOX_CONSTANTS.SERVICE_FORM_MODULES) >= 0) {
                    module_key = 'service_form'
                }

                var description = I18n.t("js_translations.sandbox."+ module_key + "." + action_type + sandboxMethods.isMSPColumn(module_key, action_type, ""));
                
                if(module_key == 'service_catalog'){
                    description = I18n.t("js_translations.sandbox."+ module_key + "." + sub_mod_key + "." + action_type);
                }

                row_html += sandboxMethods.constructRow({
                                module_key: module_key,
                                module_url : module_url,
                                module_ui_text : module_ui_text,
                                column_text: column_text,
                                action: {msg: I18n.t("js_translations.sandbox." + action_type), type: action_type},
                                desc: description,
                                id: item_id
                            });
            }
        });


        jQuery("#diff_body").append(row_html);
    };

    methods.showDiffContent = function (id, diff_type) {
        var url = (diff_type == "sync_diff") ? SANDBOX_CONSTANTS.URL_LIST.SYNC_DIFF_API_URL.replace("{id}", id) : SANDBOX_CONSTANTS.URL_LIST.DIFF_API_URL;
        url = sandboxMethods.getURL(url, true);
        sandboxMethods.performServerCall({
            type: 'GET',
            url: url,
            contentType: "application/json"
        }, true).then(function(resp) {
            if(resp["status"] === null) {
                // handle no diff msg here
                return;
            }
            if(resp["status"] === "diff_queued") {
                var url = sandboxMethods.getURL(SANDBOX_CONSTANTS.URL_LIST.DIFF_STATUS_API_URL, true);
                sandboxMethods.checkStatus('diff', url);
            }
            else if (resp["status"] === "diff_error") {
                jQuery("#create_sandbox_loading_div, .diff-content, #sync_changes_btn, .diff-header,.diff-header-new, #conflict_btn, #test_sync_btn").hide();
                jQuery("#diff_container, .diff-error, .sync-buttons").show();
                jQuery(".list-page").addClass("diff-error-container");
            } else if (resp["test_sync_status"] == "in_progress"){
                var url = sandboxMethods.getURL(SANDBOX_CONSTANTS.URL_LIST.VALIDATE_STATUS_API_URL, true);
                sandboxMethods.checkStatus('validate_sandbox', url);
            }
            else{
                if(diff_type == "sync_diff") { // set header before table call
                   jQuery("#sync_diff_header").html("<b>"+I18n.t('js_translations.sandbox.sync_log_header', {sync_date: resp.sync_time})+"</b>");
                }
                SANDBOX_CONSTANTS.MAPPER_DATA = resp.mapper_data;
                SANDBOX_CONSTANTS.DIFF_CONTENT = resp.diff_content;
                SANDBOX_CONSTANTS.VALIDATION_DATA = resp.validation_data;
                SANDBOX_CONSTANTS.VALIDATION_STATUS = resp.test_sync_status;
                SANDBOX_CONSTANTS.CONFIRM_CHANGES = resp.confirm_changes;
                var visited = {};
                visited['itil/business_object'] = [];
                SANDBOX_CONSTANTS.VISITED = visited;
                sandboxMethods.renderTableData(resp.diff_content);

                if(diff_type == "sync_diff") { // remove links after table is generated
                   jQuery("#diff_data_table a").removeAttr("href");
                }

                if(jQuery.isEmptyObject(SANDBOX_CONSTANTS.DIFF_CONTENT)){
                    jQuery('#test_sync_btn').hide();
                    jQuery('#sync_changes_btn').hide();
                    jQuery('#conflict_btn').hide();
                }
                // Validate Sync Temp Flag Check
                if(SANDBOX_CONSTANTS.VALIDATION_STATUS == "completed"){
                    jQuery('#conflict_btn').hide();
                    if (resp.validation_data.hasOwnProperty('business_agent')) {
                        jQuery('#warning_msg').fsBanner({
                            content: I18n.t("js_translations.sandbox.business_agent_limit_reached"),
                            canClose: false,
                            type: 'error',
                            multiple: false
                        });
                        jQuery('#test_sync_btn').remove();
                        jQuery('#sync_changes_btn').remove();
                        toastr.error(resp.validation_data.business_agent.limit_reached);
                    } else if (resp.validation_data.hasOwnProperty('copilot_agent')) {
                        jQuery('#warning_msg').fsBanner({
                            content: I18n.t("js_translations.sandbox.freddy_agent_limit_reached"),
                            canClose: false,
                            type: 'error',
                            multiple: false
                        });
                        jQuery('#test_sync_btn').remove();
                        jQuery('#sync_changes_btn').remove();
                        toastr.error(resp.validation_data.copilot_agent.limit_reached);
                    } else if (resp.validation_data.hasOwnProperty('cmdb/config_item')) {
                        jQuery('#test_sync_btn').remove();
                        jQuery('#sync_changes_btn').remove();
                        jQuery('#regenerate_btn').show();
                    } else if(Object.keys(SANDBOX_CONSTANTS.VALIDATION_DATA || {}).length === 0 || (SANDBOX_CONSTANTS.VALIDATION_DATA && SANDBOX_CONSTANTS.VALIDATION_DATA['global_dependency'] != true)){
                        jQuery('#sync_changes_btn').removeClass('disabled hide');
                        jQuery('#test_sync_btn').hide();
                    }
                }else{
                    jQuery('#sync_changes_btn').remove();
                }
                if(jQuery("#diff_body").find("tr").length <=1){
                    jQuery("#create_sandbox_loading_div, .diff-content, #sync_changes_btn, .diff-header,.diff-header-new, #test_sync_btn").hide();
                    jQuery("#conflict_btn").show();
                    jQuery("#conflict_btn").addClass('disabled');
                    jQuery("#diff_container, .no-changes, .sync-buttons").show();
                    jQuery(".list-page").addClass("diff-error-container");
                    jQuery('.FixedHeader_Cloned').remove();
                }
            }
            !sandboxMethods.is_sync_diff && !jQuery("#conflict_btn").is(":hidden") && methods.renderBulkSyncSource();
        }).catch(function(error){
            console.log("Error: ",error);
        });
    };

    methods.getSyncLog = function () {
        sandboxMethods.performServerCall({
            type: 'GET',
            url: sandboxMethods.getURL(SANDBOX_CONSTANTS.URL_LIST.SYNC_LOG_API_URL, true),
            contentType: "application/json"
        },true).then(function(resp) {
            var element = "",
                sync_diff_url,
                details = resp["sandbox_job"];
            if(details && details.length){
                jQuery.each(details, function(id, detail) {
                    sync_diff_url = SANDBOX_CONSTANTS.URL_LIST.SYNC_DIFF_URL.replace("{id}", detail["id"]);
                    sync_diff_url = sandboxMethods.getURL(sync_diff_url, false);
                    element += "<tr><td> <b><a href="+sync_diff_url+">"+ detail['updated_at']+"</a></b></td></tr>"
                });
                jQuery(".diff-history").html(element);
            }
            else{
                jQuery('.diff-details table').hide();
                jQuery('#no_sync_logs').show();
            }   
        }).catch(function(error){
            if(error.status == 403 && JSON.parse(error.responseText).code == "require_feature"){
                jQuery('.diff-details table').hide();
                jQuery('#no_sync_logs').show();
            }
            console.log("Error: ",error);
        });
    };

    methods.parseDepartmentFormJSON = function(data){
       data = data.modified ? data.modified : data.conflict;
       var file_name = Object.keys(data || {})[0];
       var department_form = {};
       jQuery.each(data[file_name], function(action_type, data){
        var obj = {};
        if( action_type == 'added' || action_type == 'deleted'){
            for(var i=0; i<data.length; i++) {
                obj[data[i]] = {"name": data[i]};
            } 
        }else if( action_type == 'modified' || action_type == 'conflict'){
            for(var i=0; i< data.length; i++){
                var key = Object.keys(data[i] || {})[0];
                obj[key] = data[i][key]; 
            }
        }
        department_form[action_type] = obj;
       });

       return department_form;
    }

    methods.callParseRowData = function(data, ui_text, url, module_key, sub_mod_key){
        sandboxMethods.parseRowData(data.sync_error, "sync_error", ui_text, url, module_key, sub_mod_key);
        sandboxMethods.parseRowData(data.conflict, "conflict", ui_text, url, module_key, sub_mod_key);
        sandboxMethods.parseRowData(data.modified, "modified", ui_text, url, module_key, sub_mod_key);
        sandboxMethods.parseRowData(data.added, "added", ui_text, url, module_key, sub_mod_key);
        sandboxMethods.parseRowData(data.deleted, "deleted", ui_text, url, module_key, sub_mod_key);
    }

    methods.returnFilteredKeys = function(srcObj, desObj){
        return srcObj.filter(function(val) {
          return desObj.indexOf(val) == -1;
        });
    }

    methods.parseChangeLifeCycleModified = function(data){
        var lifeCycleObj = {}, allDataKeys = Object.keys(data || {});
        for(var i=0; i<allDataKeys.length; i++){
            var changeObj = {};
            jQuery.each(data[allDataKeys[i]], function(key, obj){
                if(key == 'state_list'){
                    var state_obj = {};
                    var added_state = methods.returnFilteredKeys(obj[1], obj[0]);
                    var deleted_state = methods.returnFilteredKeys(obj[0], obj[1]);
                    if(!(added_state && added_state.length) && !(deleted_state && deleted_state.length)){
                        return true;
                    }
                    if(added_state && added_state.length){
                        state_obj.added = added_state; 
                    }
                    if(deleted_state && deleted_state.length){
                        state_obj.deleted = deleted_state;
                        /* if state delted then remove the stateProperty. it is being duplicate */
                        for(var j=0; j<deleted_state.length; j++){
                            if(data[allDataKeys[i]]['state_properties'] && data[allDataKeys[i]]['state_properties'][0]){
                                delete (data[allDataKeys[i]]['state_properties'][0].field_lock_config)[deleted_state[j]];
                            }
                            /* delete the all the transition which is inside the deleted state */
                            if(data[allDataKeys[i]]['state_machine/state_transition']){
                                var deleted_transition = data[allDataKeys[i]]['state_machine/state_transition'].deleted;
                                jQuery.each(deleted_transition, function(key, obj){ 
                                    if(deleted_state.indexOf(obj.from_state) !== -1){
                                        delete deleted_transition[key];
                                    }
                                });
                            }
                        }
                    }
                    obj = state_obj;
                }
                else if(key === 'state_properties'){
                    var prod_state_prop = {}, sandbox_state_prop = {}, statePropObj = {};
                    if(obj[0] == null){
                        statePropObj['modified'] = Object.keys(obj[1].field_lock_config || {});
                    }else{
                        prod_state_prop = Object.keys(obj[0].field_lock_config || {});
                        sandbox_state_prop = Object.keys(obj[1].field_lock_config || {});
                        // added and deleted state property added 
                        var modifyed_obj = (methods.returnFilteredKeys(prod_state_prop, sandbox_state_prop)).concat(methods.returnFilteredKeys(sandbox_state_prop, prod_state_prop));
                        // modified state property added
                        for(k=0; k<prod_state_prop.length; k++){
                            var prod_field_lock = obj[0].field_lock_config[prod_state_prop[k]];
                            var sand_field_lock = obj[1].field_lock_config[prod_state_prop[k]];
                            if(prod_state_prop[k] && sandbox_state_prop.indexOf(prod_state_prop[k]) != -1 && modifyed_obj.indexOf(prod_state_prop[k]) == -1){
                                if(prod_field_lock && ( !sand_field_lock || (sand_field_lock && prod_field_lock.length != sand_field_lock.length))){
                                   modifyed_obj.push(prod_state_prop[k]); 
                                }
                            }
                        }
                        if(!(modifyed_obj && modifyed_obj.length)){
                            return true; 
                        }else{
                            statePropObj['modified'] = modifyed_obj;
                        }
                    }
                    obj = statePropObj;
                }
                else if(key === 'state_machine/state_transition'){
                    //st belongs to state transaction
                    jQuery.each(obj, function(st_action, st_obj){
                            var trans_obj = {};
                            jQuery.each(st_obj, function(key, transObj){
                                if(trans_obj[transObj.from_state] == undefined){
                                    trans_obj[transObj.from_state] = [];
                                }
                                trans_obj[transObj.from_state].push(transObj.to_state);
                            });
                            obj[st_action] = trans_obj;
                    });
                }
                changeObj[key] = obj;
            });
            lifeCycleObj[allDataKeys[i]] = changeObj;
        }
        return lifeCycleObj;
    }

    methods.parseChangeLifeCycleConflict = function(data){
        var conflict_data = {};
        jQuery.each(data, function(key, value){
            if(jQuery.isArray(value["sync_error"])){
                conflict_data[key] = {"sync_error": I18n.t("js_translations.sandbox.state_machine/state_flow.sync_error2")};
            }else{
                conflict_data[key] = {"sync_error": I18n.t("js_translations.sandbox.state_machine/state_flow.sync_error1")};
            }
        });
        return conflict_data;
    }

    methods.parseBusinessObjectRecords = function(data){
        for(var key in data){
            var conflicts_count = 0;
            var ObjectRecords = data[key]['lego/lego_record'];
            if(ObjectRecords){
                ObjectRecords['modified_count'] = Object.keys(ObjectRecords['modified'] || {}).length;
                ObjectRecords['added_count'] = Object.keys(ObjectRecords['added'] || {}).length;
                ObjectRecords['deleted_count'] = Object.keys(ObjectRecords['deleted'] || {}).length;
                conflicts_count = Object.keys(ObjectRecords['conflict'] || {}).length;
                ObjectRecords['conflict_count'] = conflicts_count;
                if (conflicts_count > 0){
                    var conflicting_records = [];
                    for(var record in ObjectRecords['conflict']){
                        conflicting_records.push(ObjectRecords['conflict'][record]['prod_data']['bo_display_id'])
                    }
                    ObjectRecords['conflicting_record_ids'] = conflicting_records.join(', ');
                }
                delete ObjectRecords['added'];
                delete ObjectRecords['deleted'];
                delete ObjectRecords['modified'];
                delete ObjectRecords['conflict'];
            }
            var ObjectRecords = data[key]['fields'];
            if(ObjectRecords){
                if(ObjectRecords['conflict'])
                    ObjectRecords['modified_count'] = ObjectRecords['conflict'].length;
                if(ObjectRecords['added'])
                    ObjectRecords['added_count'] = ObjectRecords['added'].length;
                if(ObjectRecords['deleted'])
                    ObjectRecords['deleted_count'] = ObjectRecords['deleted'].length;
                delete ObjectRecords['added'];
                delete ObjectRecords['deleted'];
                delete ObjectRecords['modified'];
                delete ObjectRecords['conflict'];
            }
        }
    }

    methods.reorderJsonData = function(data){
        var jsonData = {},
            formFields = ["helpdesk/ticket_field"].concat(SANDBOX_CONSTANTS.ITIL_CUSTOM_FIELD_LIST, 'itil/shared_picklist_value');

        if (formFields !== undefined) {
        for(var i=0; i<formFields.length; i++){
            if(data[formFields[i]] != undefined){
                jsonData[formFields[i]] = data[formFields[i]];
                delete data[formFields[i]]; 
            }
        }
        }
        return jQuery.extend(SANDBOX_CONSTANTS.DIFF_CONTENT, jsonData, data);
    }

    methods.renderTableData = function(data) {
        data = sandboxMethods.reorderJsonData(data);
        if(data.department_form){
           data.department_form =  sandboxMethods.parseDepartmentFormJSON(data.department_form);   
        }
        SANDBOX_CONSTANTS.SERVICE_FORM_MODULES.forEach(function(task_form) {
            if(data[task_form]){
                data[task_form] = sandboxMethods.parseDepartmentFormJSON(data[task_form]);
            }
        });
        if(data.group){ // format CAB json from Groups
            if(data.group.deleted != undefined)
                sandboxMethods.parseDeletedCABJSON(data);

            if(data.group.added != undefined)
                sandboxMethods.parseAddedCABJSON(data);
        }
        if(data['state_machine/state_flow']){
            if(data['state_machine/state_flow'].modified){
                data['state_machine/state_flow'].modified = sandboxMethods.parseChangeLifeCycleModified(data['state_machine/state_flow'].modified);
            }
            if(data['state_machine/state_flow'].conflict){
                data['state_machine/state_flow'].conflict = sandboxMethods.parseChangeLifeCycleConflict(data['state_machine/state_flow'].conflict);
            }
        }
        if(data['itil/business_object']){
            sandboxMethods.parseBusinessObjectRecords(data['itil/business_object']['conflict']);
        }

        jQuery.each(data, function(module_key, data) {
            var mod_map = SANDBOX_CONSTANTS.MODULE_DETAILS_MAP[module_key] || SANDBOX_CONSTANTS.MODULE_DETAILS_MAP['none'],
                icon = mod_map["icon"],
                ui_text = mod_map["ui_text"],
                url = mod_map["url"];

            if(mod_map["url_esm"]) {
                url = mod_map["url_esm"].replace('{workspace_id}', current_workspace_id);
            }

            var is_msp_column = sandboxMethods.isMSPColumn('modules', module_key, "")
            if(is_msp_column && is_msp_column.length){
                ui_text = I18n.t("js_translations.sandbox." + module_key + "_msp");
            }
            
            if((module_key != 'contact_field' && jQuery.inArray(module_key, SANDBOX_CONSTANTS.FIELD_ARRAY) != -1) || (jQuery.inArray(module_key, SANDBOX_CONSTANTS.SERVICE_FORM_MODULES) >= 0)){
                sandboxMethods.renderRowGroup(I18n.t("js_translations.form_field"), module_key, icon, 'form-fields-elm');
            }
            else
                sandboxMethods.renderRowGroup(ui_text, module_key, icon);

            if(module_key == 'service_catalog'){
                if(SANDBOX_CONSTANTS.VALIDATION_DATA != undefined && (data['catalog/category'] || data['catalog/item'])) {
                    SANDBOX_CONSTANTS.VALIDATION_DATA['catalog_errors'] = { 'uniq_error' : [], 'count_error' : []};
                    var val_cat_err_obj = SANDBOX_CONSTANTS.VALIDATION_DATA['catalog_errors'];
                }
                if(data['catalog/category']){
                    var val_cat_obj = SANDBOX_CONSTANTS.VALIDATION_DATA && SANDBOX_CONSTANTS.VALIDATION_DATA['catalog/category'];
                    if(val_cat_obj && val_cat_err_obj){
                        if(val_cat_obj['uniq_error'])
                            SANDBOX_CONSTANTS.VALIDATION_DATA['catalog_errors']['uniq_error'] = (val_cat_err_obj['uniq_error']).concat(val_cat_obj['uniq_error']);
                        if(val_cat_obj['count_error'])
                            SANDBOX_CONSTANTS.VALIDATION_DATA['catalog_errors']['count_error'] = (val_cat_err_obj['count_error']).concat(val_cat_obj['count_error']);
                    }
                    methods.callParseRowData(data['catalog/category'], ui_text, url, module_key, 'catalog/category');
                }
                if(data['catalog/item']){
                    var val_cat_obj = SANDBOX_CONSTANTS.VALIDATION_DATA && (SANDBOX_CONSTANTS.VALIDATION_DATA['catalog/item'] || SANDBOX_CONSTANTS.VALIDATION_DATA['catalog/item_field']);
                    if(val_cat_obj && val_cat_err_obj){
                        if(val_cat_obj['uniq_error'])
                            SANDBOX_CONSTANTS.VALIDATION_DATA['catalog_errors']['uniq_error'] = (val_cat_err_obj['uniq_error']).concat(val_cat_obj['uniq_error']);
                        if(val_cat_obj['count_error'])
                            SANDBOX_CONSTANTS.VALIDATION_DATA['catalog_errors']['count_error'] = (val_cat_err_obj['count_error']).concat(val_cat_obj['count_error']);
                    }
                    methods.callParseRowData(data['catalog/item'], ui_text, url, module_key, 'catalog/item');
                }
            }
            else if(module_key == 'itil/shared_picklist_value'){
                jQuery('#diff_body').append(sandboxMethods.constructRow({
                    module_key: '',
                    module_url : url,
                    module_ui_text : I18n.t("js_translations.shared_picklist_value"),
                    column_text: I18n.t("js_translations.category_fields.name"),
                    action: {msg: I18n.t("js_translations.sandbox.modified"), type: 'modified'},
                    desc: I18n.t("js_translations.category_fields.desc")
                }));
            }
            else if(module_key == 'config/config'){
                var action_type = 'modified';
                var msg = "js_translations.sandbox.modified";
                if(data.sync_error){
                    action_type = 'sync_error';
                    msg = "js_translations.sandbox.sync_error";
                }
                if(data.conflict){
                    action_type = 'conflict';
                    msg = "js_translations.sandbox.conflict";
                }
                // just add values to modules array for upcoming closure rules
                var modules = [{ name: 'ticket', url: '#ticket_closure', text: 'ticket_closure_title', desc: 'ticket_closure_updated', enabled: false},
                    { name: 'problem', url: '#problem_closure', text: 'problem_closure_title', desc: 'problem_closure_updated', enabled: false},
                    {name: 'requested_for', url: '', text: 'requested_for_title', desc: 'requested_for_updated', enabled: false}]
                var keys = Object.keys(data.modified || {});
                keys.forEach(function(key) {
                    data.modified[key].config.forEach(function(configObj) {
                        var configKeys = Object.keys(configObj || {});
                        modules.forEach(function(moduleObj){
                            if (configKeys.indexOf(moduleObj.name) > -1) {
                                moduleObj.enabled = true
                            }
                        });
                    });
                });
                var keys = Object.keys(data.conflict || {});
                keys.forEach(function(key) {
                    data.conflict[key].config.forEach(function(configObj) {
                        var configKeys = Object.keys(configObj || {});
                        modules.forEach(function(moduleObj){
                            if (configKeys.indexOf(moduleObj.name) > -1) {
                                moduleObj.enabled = true;
                                moduleObj.id = key.replace('.txt','');
                            }
                        });
                    });
                });
                modules.forEach(function(moduleObj){
                    if (moduleObj.enabled) {
                        jQuery('#diff_body').append(sandboxMethods.constructRow({
                            module_key: 'config/config',
                            module_url : url + moduleObj.url,
                            module_ui_text : I18n.t("js_translations.sandbox.closure_rules."+ moduleObj.text),
                            column_text: I18n.t("js_translations.sandbox.closure_rules.config"),
                            action: {msg: I18n.t(msg), type: action_type},
                            id: moduleObj.id,
                            column: 'config',
                            desc: I18n.t("js_translations.sandbox.closure_rules."+ moduleObj.desc)
                        }));
                    }
                });
            }
            else{
                methods.callParseRowData(data, ui_text, url, module_key, '');
            }
        });

        // Group form fields
        if(jQuery('li.form-fields-elm').length){
            jQuery('li.form-fields-elm').eq(0).siblings('.form-fields-elm').hide();
            jQuery('tr.form-fields-elm').eq(0).siblings('.form-fields-elm').hide();
        }
        
        jQuery("#diff_container").show();
        jQuery("#create_sandbox_loading_div").hide();
        // Remove empty row group headers and links
        var row_groups = jQuery('#diff_body tr[id^="row_"]');
        row_groups.each(function(){
            var _this = jQuery(this);
            if(_this.next('tr').hasClass('row-group-header') || (_this.hasClass('row-group-header') && !_this.next('tr').length)){
                jQuery('.diff-nav a[href="#'+_this.attr('id')+'"]').parent('li').remove();
                _this.remove();
            }
        });

        sandboxMethods.showConflictAndErrorMsgs();

        var table = jQuery('#diff_data_table').dataTable({
            "bPaginate": false,
            "bFilter": false,
            "bInfo": false,
            "aaSorting": [],
            "aoColumns": [
                { "bSortable": false },
                { "bSortable": false },
                { "bSortable": false },
                { "bSortable": false },
                { "bSortable": false }]
        });
        var diff_nav = jQuery('.diff-nav');

        new jQuery.fn.dataTable.FixedHeader(table);

        jQuery(window).resize(function(){
            debounce(sandboxMethods.resizeFixedHeader(table), 250);
        });

        jQuery(window).on('bannerLoaded',function(){
            sandboxMethods.resizeFixedHeader(table);
        });
        jQuery("#diff-nav-icon").on("click",function(){
            var title = I18n.t("js_translations.railnav.collapse") ;
            jQuery(".diff-nav").toggleClass("hide");
            jQuery(".diff-nav-wrapper").toggleClass("diff-nav-closed diff-nav-opened");
            jQuery(this).toggleClass("ficon-arrow-left ficon-arrow-right");
            if( jQuery(this).hasClass('ficon-arrow-right')){
                title = I18n.t("js_translations.railnav.expand");
             }
            jQuery(this).attr('title', title);
            jQuery(".diff-details-new").toggleClass("details-min details-max")
            sandboxMethods.resizeFixedHeader(table);
        });
        jQuery(".diff-nav-wrapper").height(jQuery(".diff-details-new").height() + 28);

        diff_nav.find("li:first").addClass('active');
        jQuery(".sync-buttons").show();
        jQuery('.sandbox-info-container').remove();

        layoutResize(".diff-details", ".diff-nav");

        jQuery('body').scrollspy({target: ".diff-nav", offset: -140});
        
        // fixed nav
        jQuery(window).on('scroll.sandbox', function(){
            if(jQuery(this).scrollTop() > diff_nav.offset().top){
                diff_nav.addClass('fixed-nav');
                jQuery("#diff-nav-icon").addClass('fixed-icon');
                jQuery('#scroll-to-top').addClass('visible');
            }
            else{
                diff_nav.removeClass('fixed-nav');
                jQuery("#diff-nav-icon").removeClass('fixed-icon');
                jQuery('#scroll-to-top').removeClass('visible');
            }
        });

        // Scroll to row group name
        jQuery(document).on('click', '.tab-list-component a', function(event){
            event.preventDefault();
            var offset_top = jQuery('tr'+jQuery(this).attr('href')).offset().top;
            var active_module = this;
            setTimeout(function(){
                jQuery(active_module).parent('li').addClass('active').siblings().removeClass('active');
            }, 500);
            jQuery('html, body').animate({ scrollTop: offset_top - 80 }, 500);
        });

        // Remove fixed header
        jQuery(document).on("pjax:beforeSend", function() {
            if(jQuery('.sandbox-diff-page > .FixedHeader_Header').length){
                jQuery('.sandbox-diff-page > .FixedHeader_Header').remove();
            }
        });
    }

    methods.renderBulkSyncSource = function() {
        var sync_source_dd_td = jQuery("#diff_body").find('tr:first').find('td:last');
        sync_source_dd_td.addClass('sync_source_dd_td');
        sync_source_dd_td.append(methods.syncSourceDD());
        jQuery(".type_radio_2").each(function(){
            this.checked = 'checked';
        });
    }

    methods.syncSourceDD = function() {
        return '<div class="pull-left" id="sync-source-dd">' +
                    '<div class="dropdown-toggle" data-toggle="dropdown">' +
                        '<span id="src-selected">'+I18n.t("js_translations.sandbox.sync_source_dd.select_all") + I18n.t("js_translations.sandbox.sync_source_dd.sandbox")+'</span>' +
                        '<span class="ficon-caret-down">' +
                    '</div>' +
                    '<ul class="dropdown-menu" id="select_filter">' +
                        '<li><a id="src-production" value="production" action="production">'+I18n.t("js_translations.sandbox.sync_source_dd.production")+'</a></li>' +
                        '<li><a id="src-sandbox" value="sandbox" action="sandbox">'+I18n.t("js_translations.sandbox.sync_source_dd.sandbox")+'</a></li>' +
                    '</ul>' +
                '</div>';
    }
    methods.getFieldState = function(data) {
        return I18n.t("js_translations.sandbox.helpdesk/ticket_field.state." + (data === 1 ? "activated" : "archived"));
    }

    methods.getURL = function(url, api_v2_path) {
        return ESM_UTILS.url_generator(current_workspace_id, url, api_v2_path);
    }

    methods.parseTaskCustomStatusConflict = function(data){
        var status_value = {}, sdeleted = [], recovered = [], ola_enabled = [], ola_disabled = [], result = {};
        jQuery.each(data, function(_k, status_updates){
            jQuery.each(status_updates, function(status, operations_performed){
                jQuery.each(operations_performed, function(operator, value_diff){
                    switch(operator){
                        case 'ola_timer':
                            if (value_diff[0] == 'false' && value_diff[1] == 'true'){
                                ola_enabled.push(status);
                            }
                            else if(value_diff[0] == 'true' && value_diff[1] == 'false'){
                                ola_disabled.push(status);
                            }
                            break;
                        case 'value':
                            status_value[value_diff[0]] = value_diff;
                            break;
                        case 'deleted':
                            if (value_diff[0] == 'false' && value_diff[1] == 'true'){
                                sdeleted.push(status);
                            }
                            else if(value_diff[0] == 'true' && value_diff[1] == 'false'){
                                recovered.push(status);
                            }
                            break;
                    }
                });
            });
        });
        if (sdeleted.length > 0) {
            result.sdeleted = sdeleted;
        }
        if (recovered.length > 0) {
            result.recovered = recovered;
        }
        if (ola_enabled.length > 0) {
            result.ola_enabled = ola_enabled;
        }
        if (ola_disabled.length > 0) {
            result.ola_disabled = ola_disabled;
        }
        if(Object.keys(status_value || {}).length > 0){
            result.status_value = status_value;
        }
        return result;
    }

    return methods;

})();

jQuery(document).ready(function(){
    jQuery(document).on('click', '#create_sandbox',function(){
        if(window.is_test_env) {
            sandboxMethods.create_sandbox();
        } else {
            if(window.is_sandbox_creation_cutoff_exceeded){ // creating after Nov 5th
                sandboxMethods.showNotSupportedModal();
            }
            else{ // creating before Nov 5th
                sandboxMethods.showDeprecatedModal();
            }
        }
    });

    jQuery(document).on('click', '#contact_support',function(){
        jQuery("#freshchat-header-icon").click()
    });

    jQuery(document).on('click', '#destroy_sandbox_modal-submit', function(){
        sandboxMethods.destroy_sandbox();
    });
    
    jQuery(document).on('click', '#regenerate_diff_modal-submit, #sync_changes_modal-cancel',function(){
        sandboxMethods.regenerateDiff();
    });

    jQuery(document).on('click', '#test_sync_btn', function(){
        sandboxMethods.validateSync();
    });

    jQuery(document).on("click", "#sync_changes_modal-submit", function () {
        sandboxMethods.syncChanges();
    });

    jQuery(document).on("click", ".conflict-error-msg .btn-link, #conflict_msg .btn-link", function (event) {
        event.preventDefault();
        jQuery('#regenerate_btn').trigger('click');
    });

    jQuery(document).on("click", ".warning-error-msg .btn-link", function (event) {
        event.preventDefault();
        jQuery('#regenerate_btn').trigger('click');
    });

    jQuery(document).on('click', ".group-by-rows td", function () {
        if(jQuery(this).find('a').length === 0){
            jQuery(this).parent().find('a#item-column').trigger('click');
        }
    });

    jQuery(document).on("click", "#conflict_btn", function () {
        var resolved_conflict_count = jQuery('.resolved-conflict').length;
        var conflict_data = {production: [],sandbox: []}
        jQuery(".type_radio_2").each(function(){
            if (this.checked){
                conflict_data["sandbox"].push(this.name)
            }
        });
        jQuery(".type_radio_1").each(function(){
            if (this.checked){
                conflict_data["production"].push(this.name)
            }
        });
        if ((conflict_data["production"].length + conflict_data["sandbox"].length) === resolved_conflict_count)
        {
            toastr.error(I18n.t("js_translations.sandbox.resolve_conflict_error"));
        }
        else
        {
        sandboxMethods.resolveConflict(conflict_data);
        }
    });
    jQuery(document).on("click", "tr.row_item_header", function () {
        jQuery(this).nextUntil('tr.row-header').toggle();
        if(jQuery(this).hasClass('add-border') ===  true){
            jQuery(this).removeClass('add-border');
        }else{
            jQuery(this).addClass('add-border');
        }
        jQuery(".diff-nav-wrapper").height(jQuery(".diff-details-new").height() + 25);
        jQuery(this).find("td:first .ficon-arrow-down, td:first .ficon-arrow-right").toggleClass("ficon-arrow-down ficon-arrow-right");
    });

    jQuery(document).on("click", "#src-production", function(){
        jQuery(this).parent().siblings().children().removeClass('ficon-tickmark item-selection');
        jQuery(this).addClass('ficon-tickmark item-selection');
        jQuery("#src-selected").text(I18n.t("js_translations.sandbox.sync_source_dd.select_all") + I18n.t("js_translations.sandbox.sync_source_dd.production"));
        jQuery(".type_radio_1").each(function(){
            this.checked = 'checked';
        });
    });

    jQuery(document).on("click", "#src-sandbox", function(){
        jQuery(this).parent().siblings().children().removeClass('ficon-tickmark item-selection');
        jQuery(this).addClass('ficon-tickmark item-selection');
        jQuery("#src-selected").text(I18n.t("js_translations.sandbox.sync_source_dd.select_all") + I18n.t("js_translations.sandbox.sync_source_dd.sandbox"));
        jQuery(".type_radio_2").each(function(){
            this.checked = 'checked';
        });
    });
});
