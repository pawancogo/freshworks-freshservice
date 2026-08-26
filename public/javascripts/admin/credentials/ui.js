// FIXME: 
// Everything in this file are in GLOBAL / WINDOW scope. !!! Not recommended.
// Recommendation: To create a Class construct for this and contain the scope with functions.

window.credentials = {};

var credentialTable, currentWorkspace_id, credentialPoller = {};
    
var mkp_app_data;
var credential_type = Object.assign({}, CREDENTIALS_CONSTANTS.CREDENTIAL_TYPES, is_devops_platform_enabled ?  CREDENTIALS_CONSTANTS.CREDENTIAL_TYPES_FOR_DEVOPS : {});
var MapAppMappingKeys = { 'github_devops': github_devops, 'azure_devops': azure_devops, 'jira_devops': jira_devops };
var updatedDevopsAppMapping = changeAppMappingKeys(CREDENTIALS_CONSTANTS.APP_MAPPING_DEVOPS, MapAppMappingKeys);
var app_mapping = Object.assign({}, CREDENTIALS_CONSTANTS.APP_MAPPING, is_devops_platform_enabled ?  updatedDevopsAppMapping : {});

var devopsApps = [github_devops, azure_devops, jira_devops]
var credentials_type_app_map = is_devops_platform_enabled ?  (CREDENTIALS_CONSTANTS.CREDENTIALS_TYPE_APP_MAP["..."] = [1, 2, 3, 4, 5], CREDENTIALS_CONSTANTS.CREDENTIALS_TYPE_APP_MAP)  : CREDENTIALS_CONSTANTS.CREDENTIALS_TYPE_APP_MAP;
var urlParamsObject = ItilUtil.getURLParamsObject(window.location.href);
// This is invoked within document.ready from the parent template `app/views/admin/credentials/_index.html.erb`
window.credentials.init = function(table_id, workspace_ids, workspace_type, current_workspace_id) {
    var pageNum = 0;
    currentWorkspace_id = current_workspace_id;
    credentialTable = jQuery(table_id).dataTable({
        "bFilter": false,
        "bLengthChange": false,
        "iDisplayLength": 15,
        "sPaginationType": "ellipses", // using custom plugin
        "bServerSide": true,
        "bProcessing": true,
        "sDom": '<"mt20 mr10"<"credential_table_paging pull-right mb10">i>tpr',
        "oLanguage": {
            "sProcessing": I18n.t('js_translations.loading'),
            "sInfo": I18n.t("js_translations.common.showing") + " _START_ - _END_ " + I18n.t('js_translations.common.of') + " _TOTAL_"
        },
        "sAjaxSource": ESM_UTILS.url_generator(currentWorkspace_id, CREDENTIALS_CONSTANTS.API_URL_LIST.INDEX, true),
        "sAjaxDataProp": "credentials",
        "fnServerData": function (sSource, data, fnCallback, oSettings) {
            jQuery('#credential-loader').show();
            if(workspace_type !== 'local'){
                jQuery('#credentials-list').hide();
            }
            pageNum = (data[3].value / 15) + 1;
            oSettings.jqXHR = privateApiAjax({
                url: sSource,
                "data": {
                    "workspace_id": workspace_ids && workspace_ids[workspace_type],
                    "page": pageNum,
                    "per_page": 15
                },
                success: function(res) {
                    tableSuccessHandler(res, fnCallback, table_id, workspace_type);
                },
                error: function (err) {
                    jQuery('#credential-loader').hide();
                    jQuery('#credentials-list').hide();
                    jQuery('#no-credentials').show();
                    if(err.status == '403') {
                        window.location.href= "/support/login";
                    }
                }
            });
        },
        "fnInitComplete": function (oSettings, json) {
            if (urlParamsObject['app_name'] != "" && urlParamsObject['app_name'] != undefined && orchestrationFeaturePresent) {
                jQuery("#connector-create").trigger('click');
            }
            if(!isSingleWsMode && workspace_type === 'global' && workspace_ids && workspace_ids.local){ // load local workspace table after global is fetched
                setTimeout(function(){
                    credentials.init('#credentials-table-local', workspace_ids, 'local', workspace_ids.local);
                }, 100);
            }
        },
        "aaSorting": [],
        "aoColumns": [
            {
                "bSortable": false,
                "sDefaultContent": '',
                "fnRender": function (row_data) {
                    return '<a class="credentials-name" data-classes="side-modal" rel="freshdialog" data-backdrop="static" data-target="#credential-edit-modal" data-item-id="' + row_data.aData.id + '" data-workspace-id="' + row_data.aData.workspace_id + '">' + row_data.aData.name + '</a>';
                }
            },
            {
                "bVisible": orchestrationFeaturePresent,
                "bSortable": false,
                "sDefaultContent": '',
                "fnRender": function (row_data) {
                    return '<a class="app-name" data-target="#" data-app-id=' + row_data.aData.credential_data.app_name + '>' + getAppName(row_data.aData.credential_data.app_name) + '</a>';
                }
            },
            {
                "bSortable": false,
                "sDefaultContent": '',
                "fnRender": function (row_data) {
                    return row_data.aData.credential_type_value;
                }
            },
            {
                "bSortable": false,
                "sDefaultContent": '',
                "fnRender": function (row_data) {
                    return row_data.aData.active ? I18n.t("js_translations.text_yes") : I18n.t("js_translations.text_no");
                },
            },
            {
                "bSortable": false,
                "sDefaultContent": '',
                "fnRender": function (row_data) {
                    return "<span>" + ItilUtil.getDateTime(row_data.aData.created_at, "filter_format", true) + "</span>";
                }
            },
            {
                "bSortable": false,
                "sDefaultContent": '',
                "fnRender": function (row_data) {
                    return "<span>" + ItilUtil.getDateTime(row_data.aData.updated_at, "filter_format", true) + "</span>";
                }
            },
            {
                "bSortable": false,
                "sDefaultContent": '',
                "fnRender": function (row_data) {
                    return '<a class="small user-detail" target="_blank" href=' + "/users/" + row_data.aData.last_updated_user.id + '>' + row_data.aData.last_updated_user.name + '</a>';
                }
            }
        ]
    });
};

function changeAppMappingKeys(devopshash, keyMap) {
    const newdevopshash = {};
    for (const key in devopshash) {
        if (devopshash.hasOwnProperty(key)) {
            const newKey = keyMap[key] || key;
            newdevopshash[newKey] = devopshash[key];
        }
    }
    return newdevopshash;
}

function tableSuccessHandler(res, fnCallback, table_id, workspace_type){
    var has_credentials = false;

    if(workspace_type === 'local'){ // to handle empty state when both the tables are empty
        has_credentials = jQuery('#credentials-list .dataTables_empty').length === 0;
        jQuery('#local-credentials').removeClass('hide');
    }
    if (res.credentials && res.credentials.length == 0 && !has_credentials) { // no records state
        jQuery('#credential-loader').hide();
        jQuery('#credentials-list').hide();
        jQuery('#no-credentials').show();
    }
    // to show local table with empty rows, when global table has some rows
    else if ((res.credentials && res.credentials.length > 0) || workspace_type === 'local' && has_credentials) {
        jQuery('#credential-loader').hide();
        jQuery('#credentials-list').show();
        jQuery('#no-credentials').hide();
        jQuery('.workspace-accordion[data-target="'+table_id+'_wrapper"] span').text(res.meta.total_items);
    }
    if (res.meta.total_items > 15) {
        jQuery(table_id+'_wrapper .dataTables_paginate').show();
    } else {
        jQuery(table_id+'_wrapper .dataTables_paginate').hide();
    }

    res.iTotalRecords = res.meta.total_items;
    res.iTotalDisplayRecords = res.meta.total_items;
    mkp_app_data = res.mkp_data;
    fnCallback(res);
}

function constructObj(object, token_obj) {
    var data = {
        "name": object.name,
        "credential_type": parseInt(object.credential_type),
        "active": Boolean(object.active)
    };
    data["credential_data"] = {};
    // No need to add grant_type and req_type in payload if cred type is no auth or devops app is selected
    if (object.credential_type !== "3" || !devopsApps.includes(object.app_name)) {
        data["credential_data"]["credentials"] = {
            "grant_type": parseInt(object.grant_type),
            "req_type": parseInt(object.req_type)
        };
    }
    var credentials = data["credential_data"]["credentials"];
    if (credentials != undefined) {
        credentials["app_name"] = object.app_name
    }
    if (object.credential_type == "2") {
        credentials["username"] = object.username,
            credentials["password"] = object.password
    } else if (object.credential_type == "1") {
        credentials["api_key"] = object.api_key,
            credentials["api_value"] = object.api_value
    } else if(object.credential_type == "5"){
        credentials["personal_access_token"] = object.personal_access_token
    }
    else if (object.credential_type == "4") {
        if (token_obj) {
            data["credential_data"]["token"] = token_obj;
            data["oauth_token"] = token_obj;
        }
        if (object.grant_type == "1") {
            credentials["auth_url"] = object.auth_url;
        }
        credentials["token_url"] = object.token_url,
            credentials["client_id"] = object.client_id,
            credentials["client_secret"] = object.client_secret,
            credentials["scope"] = object.grant_type === "2" && object.scope ? object.scope.replace(/,/g, ' ') : object.scope;
    }
       
    return data;
}

function parseErrorMsg(err) {
    var errorRes = JSON.parse(err.responseText),
        errorMsg = errorRes.errors && errorRes.errors[0];
    if(errorMsg !== undefined && errorMsg.field == 'credentials'){
        errorMsg.field = 'name';
    }
    if (errorRes !== undefined && errorMsg !== undefined && errorMsg.code == "duplicate_value") {
        toastr.error(I18n.t("js_translations.credentials.duplicate_field", {
            field: I18n.t("js_translations.credentials." + errorMsg.field)
        }));
        return false;
    } else if (errorRes !== undefined && errorMsg && errorMsg.message && errorMsg.message.includes('it can have maximum of 255 characters')) {
        toastr.error(I18n.t("js_translations.credentials.name_max_limit", {
            field: I18n.t("js_translations.credentials." + errorMsg.field)
        }))
        return false;
    }
    toastr.error(I18n.t("js_translations.common.something_went_wrong"));
}

function addRequiredClass(target) {
    jQuery("." + target).removeClass('hide');
    jQuery("." + target).find('input.required_field').addClass('required');
    jQuery('#' + target).parent().addClass('hide');
}

function createCredential(token_obj) {
    var object = jQuery(".new-connector-form").serializeObject(),
        data = constructObj(object, token_obj);
    privateApiAjax({
        type: "POST",
        url: ESM_UTILS.url_generator(currentWorkspace_id, CREDENTIALS_CONSTANTS.API_URL_LIST.CREATE, true),
        data: ItilUtil.jsonStringifyWrapper(data),
        success: function(res) {
            credentialTable.fnDraw();
            jQuery(".modal .close").click();
            toastr.success(I18n.t("js_translations.credentials.create_success"));
        },
        error: function(err) {
            parseErrorMsg(err);
        }
    });
}

function updateCredential(token_obj) {
    var objectID = jQuery("#edit-connector-form").data("id"),
        object = jQuery("form.edit-connector-form").serializeObject(),
        data = constructObj(object, token_obj);
    privateApiAjax({
        type: "PUT",
        url: ESM_UTILS.url_generator(currentWorkspace_id, CREDENTIALS_CONSTANTS.API_URL_LIST.UPDATE.replace('{id}', objectID), true),
        data: ItilUtil.jsonStringifyWrapper(data),
        success: function(res) {
            credentialTable.fnDraw();
            jQuery(".modal .close").click();
            toastr.success(I18n.t("js_translations.credentials.update_success"));
        },
        error: function(err) {
            parseErrorMsg(err);
        }
    });
}

function responsePoller(response) {
    var newWindow = window.open("", "_blank"),
        intervalCounter = 0;
    newWindow.location.href = response.redirect_url;
    credentialPoller.previewCall = setInterval(function() {
        intervalCounter++;
        if (intervalCounter >= 6) {
            clearInterval(credentialPoller.previewCall);
        }
        privateApiAjax({
            type: "POST",
            url: ESM_UTILS.url_generator(currentWorkspace_id, CREDENTIALS_CONSTANTS.API_URL_LIST.POLLER, true),
            data: ItilUtil.jsonStringifyWrapper({
                preview_code: response.preview_code
            }),
            success: function(res) {
                if (res.resp_code == "found") {
                    newWindow.close();
                    clearInterval(credentialPoller.previewCall);
                    if (credentialPoller.edit_page) {
                        updateCredential(res.data);
                    } else {
                        createCredential(res.data);
                    }
                    credentialTable.fnDraw();
                    jQuery(".modal .close").click();
                }
            },
            error: function(err) {
                clearInterval(credentialPoller.previewCall);
                jQuery('#oauth-loader').hide();
                if (credentialPoller.edit_page) {
                    jQuery("#edit-connector-form").show();
                } else {
                    jQuery("#new-connector-form").show();
                }
                toastr.error(I18n.t("js_translations.common.something_went_wrong"));
            }
        });
    }, 6000);
}

function formatAppname(state) {
    if (state.id != "...") return '<div class = "app_selected wf-icon wf-app-icon '+state.id+'">' +state.text+'</div>';
    return state.id;
}

function scopeTags() {
    var $scopeInput = jQuery("input[name='scope']");
    var currentValue = $scopeInput.val();

    // Split existing value by comma or space to create initial tags
    var initialTags = currentValue ? currentValue.trim().split(/[,\s]+/) : [];

    $scopeInput.select2({
        tags: [],
        tokenSeparators: [",", " "],
        formatNoMatches: function() {
            return "  ";
        }
    });

    // Set the initial value as Select2 tags if they exist
    if (initialTags.length > 0) {
        $scopeInput.select2('val', initialTags);
    }
}

function getCredentialTypeByApp(app_name){
    if (CREDENTIALS_CONSTANTS.ORCH_API_KEY_AND_OAUTH_APPS_LIST.includes(app_name)){
      return CREDENTIALS_CONSTANTS.CREDENTIAL_TYPES_FOR_OAUTH_AND_INLINE;
    }
    return credential_type
}


function getAppName(app_name) {
    var display_name = "";
    if (app_name != "..." && app_name != undefined && Object.keys(mkp_app_data).length !== 0) {
        display_name = mkp_app_data[app_name]['display_name']
    }
    return display_name;

}

function getAppData(){
    var appData = { '...': '...' };
    for(key in mkp_app_data){
       appData[key] = mkp_app_data[key]['display_name'];
    }
   return appData;
}

function setToOauth(){
    var credentialType = jQuery("#credential_type").val();
    // Setting Type dropdown to Oauth 2.0 using value 4
    if(credentialType != 4){
        var changedType = jQuery('.auth-type.type-'+credentialType);
        changedType.find('input').val('');
        changedType.addClass('hide').children().find('input.required_field').removeClass('required');
        jQuery('#credential_type').val(4).trigger('change.select2');
        jQuery('.auth-type.type-4').removeClass('hide').children().find('input.required_field').addClass('required');
        jQuery('#connector-save').addClass('hide');
        jQuery('#authenticate-connection').removeClass('hide');
    }

}

function setToPersonalAccessToken(){
    var credentialTypeElement = jQuery("#credential_type");
    var patOption = jQuery("#credential_type option[value='5']");
    if(!patOption.length) {
        var option = new Option(CREDENTIALS_CONSTANTS.CREDENTIAL_TYPES_FOR_DEVOPS[5], 5);
        credentialTypeElement.append(option);
    }
    credentialTypeElement.select2('val', 5, true);
    var credentialType = credentialTypeElement.val();
    // Setting Type dropdown to Oauth 2.0 using value 4
    if(credentialType != 5){
        var changedType = jQuery('.auth-type.type-'+credentialType);
        changedType.addClass('hide').children().find('input.required_field').removeClass('required');
        jQuery('#credential_type').val(5).trigger('change.select2');
        jQuery('.auth-type.type-5').removeClass('hide').children().find('input.required_field').addClass('required');
        jQuery("#connector-save").removeClass("hide");
        jQuery("#authenticate-connection").addClass("hide");
        jQuery('#grant_type').select2('val', 2, true);
        
    }
}

function setDevopsAppAuthTypeText(appName) {
    var authTypeKey = appName === MapAppMappingKeys.jira_devops 
                        ? "js_translations.credentials.app_auth_type_basic_auth"
                        : "js_translations.credentials.app_auth_type_pat"
    jQuery('.devops_app_auth_type').text(I18n.t(authTypeKey)).show();
}

function setFilteredCredentialsTypes(credentials_type_array){
    var credentialTypeElement = jQuery("#credential_type");
    credentialTypeElement.find('option').remove();
    jQuery.each(credentials_type_array, function(_index, type) {
        var option = new Option(credential_type[type], type, true, true);
        credentialTypeElement.append(option);
    });
    credentialTypeElement.select2('val', 1, true);
}

jQuery(function ($) {
    
    var _credentialTemplates = HBSUtils.getTemplates('credentials/');
    var credentialTemplatesForm = _credentialTemplates["form"];
    var credentialTemplatesFooter = _credentialTemplates["credential_footer"];

    // create events
    $(document).on('click', '#create_new_record', function() {
        $('#connector-create').trigger('click');
    });

    $(document).on('click', '#connector-create', function() {
        $("#new-connector-container-content").html(credentialTemplatesForm({
            page: 'new',
            credential_type: getCredentialTypeByApp(urlParamsObject['app_name']),
            app_mapping: app_mapping,
            grant_type: CREDENTIALS_CONSTANTS.GRANT_TYPES,
            req_types: CREDENTIALS_CONSTANTS.REQUEST_TYPES,
            app_name: urlParamsObject['app_name'],
            auth_type: urlParamsObject['auth_type'],
            app_data : getAppData(),
            orchestrationFeaturePresent: orchestrationFeaturePresent
        }));
        $('#new-connector-container .modal-footer').html(credentialTemplatesFooter({
            page: 'new',
            credential_type: credential_type,
            grant_type: CREDENTIALS_CONSTANTS.GRANT_TYPES,
            req_types: CREDENTIALS_CONSTANTS.REQUEST_TYPES
        }));
        $('.app_text').hide();
        $('.app_type_text').hide();
        $('.devops_app_auth_type').hide();
        $('.auth-type.hide').children().find('input.required_field').removeClass('required');
        $('.grant_type_specific_1.hide').find('input.required_field').removeClass('required');
        jQuery(" #new-connector-container #app_name").select2({
            formatResult: formatAppname,
            formatSelection: formatAppname
        });
        // From mkp page
        if(urlParamsObject['auth_type'] === '4'){
            var changedType = $('.auth-type.type-1');
            changedType.find('input').val('');
            changedType.addClass('hide').children().find('input.required_field').removeClass('required');
            $('.auth-type.type-4').removeClass('hide').children().find('input.required_field').addClass('required');
            $('#connector-save').addClass('hide');
            $('#authenticate-connection').removeClass('hide');
            $('#app_name').addClass('disabled');
            if (CREDENTIALS_CONSTANTS.ORCH_OAUTH_ONLY_APPS_LIST.includes($('#new-connector-form #app_name').val())){
                $('.credential_type').addClass('disabled');
                $('.app_type_text').show();
            }else{
                $('.app_type_text').hide();
            }
            $('.app_text').show();
        }
        scopeTags();
    });

    $(document).on('shown.bs.modal', '#new-connector-container', function(){
        jQuery(" #new-connector-container #app_name").select2({
            formatResult: formatAppname,
            formatSelection: formatAppname
        });
    });

    // create event for non oauth autentication
    $(document).on('click', '.connector-save-new', function() {
        if ($('.new-connector-form').valid()) {
            createCredential(false);
            $("#connector-create").removeAttr('data-classes');
        }
    });
    // update event for non oauth autentication
    $(document).on('click', '.connector-save-edit', function() {
        if ($('.edit-connector-form').valid()) {
            updateCredential(false);
        }
    });

    // show/edit connection events
    $(document).on('click', '.credentials-name', function(e) {
        e.stopPropagation();
        $("#credential-edit-modal-content").html("<div class='sloading loading-block'></div>");
        var objectID = $(this).data('itemId'),
            workspaceID = $(this).data('workspaceId');
        privateApiAjax({
            url: ESM_UTILS.url_generator(workspaceID, CREDENTIALS_CONSTANTS.API_URL_LIST.SHOW.replace('{id}', objectID), true),
            type: 'GET',
            success: function(res) {
                var app_name;
                if (res.credential.credential_data.hasOwnProperty('app_name')) {
                    app_name = res.credential.credential_data.app_name;
                }
                $("#credential-edit-modal-content").html(credentialTemplatesForm({
                    item: res.credential,
                    page: 'edit',
                    app_mapping: app_mapping,
                    credential_type: getCredentialTypeByApp(app_name),
                    grant_type: CREDENTIALS_CONSTANTS.GRANT_TYPES,
                    req_types: CREDENTIALS_CONSTANTS.REQUEST_TYPES,
                    app_name: "",
                    auth_type: "",
                    app_data : getAppData(),
                    orchestrationFeaturePresent: orchestrationFeaturePresent

                }));
                $('#credential-edit-modal .modal-footer').html(credentialTemplatesFooter({
                    item: res.credential,
                    page: 'edit',
                    credential_type: credential_type,
                    grant_type: CREDENTIALS_CONSTANTS.GRANT_TYPES,
                    req_types: CREDENTIALS_CONSTANTS.REQUEST_TYPES
                }));
                $('.app_text').hide();
                $('.app_type_text').hide();
                jQuery("#credential-edit-modal #app_name").select2({
                    formatResult: formatAppname,
                    formatSelection: formatAppname
                });
                if(devopsApps.includes(app_name)) {
                    $('.credential_type').addClass('disabled');
                    setDevopsAppAuthTypeText(app_name);
                    
                    if(app_name === MapAppMappingKeys.jira_devops) {
                        $('.auth-type.type-2 label.basic-auth-password-label').text(I18n.t('js_translations.credentials.api_token'));
                        $('.auth-type.type-2 #change-password').text(I18n.t('js_translations.credentials.change_api_token'));
                    }
                }
                else {
                    $('.auth-type.type-2 label.basic-auth-password-label').text(I18n.t('js_translations.wf_webrequest.password'));
                    $('.auth-type.type-2 #change-password').text(I18n.t('js_translations.wf_webrequest.change_password'));
                }
                if (CREDENTIALS_CONSTANTS.ORCH_API_KEY_AND_OAUTH_APPS_LIST.includes(app_name)) {
                    $("#edit-connector-form input[name='api_key']").addClass('disabled');
                }
                if (CREDENTIALS_CONSTANTS.ORCH_OAUTH_ONLY_APPS_LIST.includes($('#edit-connector-form #app_name').val())){
                    $('.credential_type').addClass('disabled');
                    $('.app_type_text').show();
                    $('.app_text').show();
                    setToOauth();
                }else{
                    $('.app_type_text').hide();
                }
                $('.auth-type:visible').find('.secret.hide').find('input.required_field').removeClass('required')
                $('.auth-type.hide').children().find('input.required_field').removeClass('required');
                $('.grant_type_specific_1.hide').find('input.required_field').removeClass('required');
                scopeTags();

                // disable global workspace details
                if(res.credential.workspace_id && workspace_ids && res.credential.workspace_id === workspace_ids.global && workspace_ids.local !== undefined){
                    $("#credential-edit-modal-content").find('input, select, button').addClass('disabled').attr('disabled', 'disabled');
                    $('#credential-edit-modal .modal-footer .btn-primary').hide();
                }
            },
            error: function(err) {
                toastr.error(I18n.t("js_translations.common.something_went_wrong"));
            }
        });
    });

    $(document).on('change', '.grant_type', function(e) {
        var removedType = jQuery('.grant_type_specific_' + e.removed.id),
            addedType = jQuery('.grant_type_specific_' + e.added.id);
        if (removedType) {
            removedType.find('input.required_field').removeClass('required');
            removedType.hide();
        }
        if (addedType) {
            addedType.find('input.required_field').addClass('required');
            addedType.show();
        }
    });

    $(document).on('click', '.app-name', function(event){
        event.stopPropagation();
        var elm = $(this);
        app_name = elm.attr('data-app-id');
        if(app_name != '...'){
            app_id = mkp_app_data[app_name]['id'];
            category_id = mkp_app_data[app_name]['category_id'];
            openMKPAppModal(app_id, category_id);
        }
    });

    $(document).on('change', '.credential_type', function(e) {
        var changedType;
        if (typeof e.removed.id !== 'undefined'){
            changedType = $('.auth-type.type-' + e.removed.id);
        }else if(typeof e.added.id !== 'undefined'){
            changedType = $('.auth-type.type-' + e.added.id);
        }
        changedType.find('input').val('');
        changedType.addClass('hide').children().find('input.required_field').removeClass('required');
        $('.auth-type.type-' + e.added.id).removeClass('hide').children().find('input.required_field').addClass('required');
        var form_id = $(this).closest("form").attr('class');
        if (e.added.id == "4") {
            $('#connector-save').addClass('hide');
            $('#authenticate-connection').removeClass('hide');
            if(orchestrationFeaturePresent){
                var app_name = $('#'+form_id+' #app_name').val();
                $("#"+form_id+" input[name='auth_url']").val(app_mapping[app_name]['auth_url']);
                $("#"+form_id+" input[name='token_url']").val(app_mapping[app_name]['token_url']);
                $("#"+form_id+" input[name='scope']").val(app_mapping[app_name]['scope']);
                if(app_name != "..."){
                     $('.app_text').show();
                }else{
                    $('.app_text').hide();
                } 
                if (!CREDENTIALS_CONSTANTS.ORCH_OAUTH_ONLY_APPS_LIST.includes(app_name)){
                    $('.app_type_text').hide();
                }
                if (!devopsApps.includes(app_name)){
                    $('.devops_app_auth_type').hide();
                }
            }
            scopeTags();
        } else {
            $('#authenticate-connection').addClass('hide');
            $('#connector-save').removeClass('hide');
        }
        if (e.added.id == '1') {
            if (orchestrationFeaturePresent) {
                var app_name = $('#' + form_id + ' #app_name').val();
                if (CREDENTIALS_CONSTANTS.ORCH_API_KEY_AND_OAUTH_APPS_LIST.includes(app_name)) {
                    $("#" + form_id + " input[name='api_key']").val("x");
                    $("#" + form_id + " input[name='api_key']").addClass('disabled');
                }
            }
            addRequiredClass('change-api-value');
        } else if (e.added.id == '2') {
            addRequiredClass('change-password');
        } else if (e.added.id == '4') {
            addRequiredClass('change-client-secret');
        } else if (e.added.id == '5') {
            addRequiredClass('change-pat');
        }
    });

    $(document).on('change', '#edit-connector-form #app_name, #new-connector-form #app_name', function(e) {
        var form_id = $(this).closest("form").attr('class');
        var app_name = $(this).val();
        if(app_name === "..."){
            if (orchestrationFeaturePresent) {
                $("#" + form_id + " input[name='api_key']").val(" ").removeClass('disabled');
            }
            $('.app_text').hide();
        }else{
            $('.app_text').show();
        }

        if (CREDENTIALS_CONSTANTS.ORCH_OAUTH_ONLY_APPS_LIST.includes(app_name)){
            setToOauth();
            $('.credential_type').addClass('disabled');
            $('.app_type_text').show();
            $('.devops_app_auth_type').hide();  
        }
        else if (devopsApps.includes(app_name)){
            if(app_name === MapAppMappingKeys.jira_devops) {
                var basicAuthOption = $("#credential_type option[value='2']");
                if(!basicAuthOption.length) {
                    var credentialTypeElement = $("#credential_type"); 
                    var option = new Option(CREDENTIALS_CONSTANTS.CREDENTIAL_TYPES[2], 2);
                    credentialTypeElement.append(option);
                }
                $('#credential_type').select2('val', 2, true);
                $('.auth-type.type-2 label.basic-auth-password-label').text(I18n.t('js_translations.credentials.api_token'));
            }
            else {
                setToPersonalAccessToken();
            }
            $('.credential_type').addClass('disabled');
            $('.app_type_text').hide();
            setDevopsAppAuthTypeText(app_name)
        }
        else{
            $('.app_type_text').hide();
            $('.devops_app_auth_type').hide();
            $('.credential_type').removeClass('disabled');
            $('.auth-type.type-2 label.basic-auth-password-label').text(I18n.t('js_translations.wf_webrequest.password'));
        }
        $("#"+form_id+" input[name='auth_url']").val(app_mapping[app_name]['auth_url']);
        $("#"+form_id+" input[name='token_url']").val(app_mapping[app_name]['token_url']);
        $("#"+form_id+" input[name='scope']").val(app_mapping[app_name]['scope']);
        $("a.doc_link").attr('href', app_mapping[app_name]['document']);
        scopeTags();
        if (CREDENTIALS_CONSTANTS.ORCH_API_KEY_AND_OAUTH_APPS_LIST.includes(app_name)) {
            setFilteredCredentialsTypes(credentials_type_app_map[app_name]);
        }
        else if(app_name ==='...'){
            setFilteredCredentialsTypes(credentials_type_app_map['...']);
        }
    });

    $(document).on('click', "#new-connector-container .close", function() {
        if(window.location.href.split('?')[1] != undefined){
            window.location.href = window.location.href.split('?')[0];
        }
    });

    $(document).on('click', '.credentials-row', function() {
        $(this).find('.credentials-name').trigger('click');
    });
    // authentication for oauth2.0 authentication

    $(document).on('click', '#authenticate-connection', function(e) {
        e.stopPropagation();
        var form = $(".new-connector-form");
        if (form.length == 0) {
            form = $(".edit-connector-form");
            var connector_id = $("#edit-connector-form").data("id");
            credentialPoller.edit_page = true;
        }

        if (form.valid()) {
            var object = form.serializeObject(),
                data = constructObj(object, false);
            data['id'] = connector_id;
            if (data['credential_data'] && data['credential_data']['credentials'] && data['credential_data']['credentials']['scope'] !== undefined){
                data['credential_data']['credentials']['scope'] = data['credential_data']['credentials']['scope'].replace(/,/g, ' ');
            }
            if(data.credential_type == CREDENTIALS_CONSTANTS.OAUTH_CRED_TYPE_ID) {
                var changeClientSecret = jQuery(".change-client-secret");
                if (changeClientSecret.hasClass('hide')) {
                    changeClientSecret.find('input.required_field').val('');
                    addRequiredClass("change-client-secret");
                    form.valid();
                    return;
                }
            }
            form.hide();
            $('#oauth-loader').show();
            privateApiAjax({
                type: "POST",
                url: ESM_UTILS.url_generator(currentWorkspace_id, CREDENTIALS_CONSTANTS.API_URL_LIST.AUTHENTICATE, true),
                data: ItilUtil.jsonStringifyWrapper(data),

                success: function(res) {
                    if (res.type == 2) {
                        if (credentialPoller.edit_page) {
                            updateCredential(res.data);
                        } else {
                            createCredential(res.data);
                        }
                    } else if (res.type == 1) {
                        responsePoller(res);
                    }
                },
                error: function(err) {
                    $('#oauth-loader').hide();
                    form.show();
                    toastr.error(I18n.t("js_translations.common.something_went_wrong"));
                }
            });
        }
    });

    $(document).on('click', "#change-password, #change-api-value, #change-client-secret, #change-pat", function(e){
        jQuery("."+e.target.id).removeClass('hide');
        jQuery("."+e.target.id).find('input.required_field').val('').addClass('required');
        e.currentTarget.parentElement.addClassName('hide')
    });


    // destroy connection events
    $(document).on('click', '#connector-delete-cancel', function() {
        $('#connector-delete').hide();
        $('#edit-connector-form').show();
        $("#credential-edit-modal .modal-footer").show();
    });

    $(document).on('click', '#connector-cancel', function() {
        $(".modal .close").click();
    });

    $(document).on('click', '#delete-credential', function() {
        $('#edit-connector-form').hide();
        $("#credential-edit-modal .modal-footer").hide();
        $('#connector-delete').show();
    });

    $(document).on('click', '#connector-delete-submit', function() {
        var objectID = $("#edit-connector-form").data("id");
        privateApiAjax({
            type: 'DELETE',
            url: ESM_UTILS.url_generator(currentWorkspace_id, CREDENTIALS_CONSTANTS.API_URL_LIST.DELETE.replace('{id}', objectID), true),
            success: function(res) {
                credentialTable.fnDraw();
                $(".modal .close").click();
                toastr.success(I18n.t("js_translations.credentials.destroy_success"));
            },
            error: function(err) {
                $(".modal .close").click();
                toastr.error(I18n.t("js_translations.common.something_went_wrong"));
            }
        });
    });

    $(document).on('click', '.workspace-accordion', function(){
        ESM_UTILS.accordion($(this), $(this).data('target'));
    });
});
