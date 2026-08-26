var API_LOOKUP_UTILS = (function($) {
    var methods = {};

    methods.formEvents = function() {

        $('#rest_config_btn').on('click', function() {
            $('.api-auth').select2('destroy');
            $('.api-auth').select2({
                minimumResultsForSearch: -1
            });
            $('#rest_config').removeClass('hide');
            $('#Commitfieldtype').addClass('disabled');
        });
        // incase of No auth and Credential value hide the authentication types.
        if ($('.api-auth').val() !== 3 && $('.credential-select').val() == -1) {
            $('.auth-type').removeClass('hide');
        }

        $('#add_header').on('click', function() {
            $('.list-header-rows').append(JST['workflow/templates/forms/webhook_custom_headers']({
                edit: false,
                webrequest_headers: true
            }));
        });

        $('.auth-container').html(JST['workflow/templates/forms/credential_auth']({}));

        $(document).on('blur', '#rest_api_container .insert-placeholder-target', function() {
            var val_arr = [],
            api_container_form = jQuery('#rest_api_container');
            $('.list-header-rows .header_data_row').each(function(index, element) {
                val_arr.push($(element).find('.header_key_specific').val() + $(element).find('.header_value_specific').val());
            });
            val_arr.push($('input[name|="end_point"]').val());
            target_values = val_arr.join(' ')
            WF_UTILS.addPlaceholderForTestParams(target_values, api_container_form, 'requested_for');
        });

        $(document).on('click', '.header_row_icon_minus', function(e) {
            $('#rest_api_container .insert-placeholder-target').blur();
        });

        $(document).on('click', '#rest_api_container .l_placeholder', function(ev) {
            ev.preventDefault();
            $('.l_placeholder.active').removeClass('active');
            $(this).prev().focus();
            $(this).addClass('active');
            $('#requested_for-place-dialog').show();
        });

        $(document).on('focus', '.ph-input', function(e) {
            $('#rest_api_container .l_placeholder.active').removeClass('active');
            $('#requested_for-place-dialog').hide();
        });

        $('#requested_for-placeholder-close').on('click', function(ev) {
            ev.preventDefault();
            $('#rest_api_container .l_placeholder.active').removeClass('active');
            $('#requested_for-place-dialog').hide();
        });

        $('#test-api').on('click', function() {
            $('#Commitfieldtype').addClass('disabled');
            $('.test_status_code').text('');
            $('.test_status_code').removeClass('error success');
            $('.preview_value').removeClass('disabled');
            $('#rest-response').hide();
            $('.json-input').val('');
            var formInput = $('fieldset#api-form').serializeJSON(),
                headersHash = {},
                testParams = {};
            $('.list-header-rows .header_data_row').each(function(index, element) {
                headersHash[$(element).find('.header_key_specific').val()] = $(element).find('.header_value_specific').val();
            });
            $('#test-params').find('tbody tr').each(function(index, element) {
                testParams[$(element).find('.test_specific_key').val()] = $(element).find('.test_specific_value').val();
            });
            var formBody = {
                'method': 'get',
                'domain': formInput.end_point,
                'type': 'credentials',
                'test_params': testParams,
                'headers': headersHash
            };
            if (formInput.credential == -1) {
                formBody['username'] = formInput.auth_key;
                formBody['password'] = formInput.auth_value;
            } else {
                formBody['credential_id'] = formInput.credential;
            }
            $.ajax({
                url: '/process_http_request',
                type: 'POST',
                dataType: 'JSON',
                data: ItilUtil.jsonStringifyWrapper(formBody),
                contentType: 'application/json',
                success: function(ajaxResponse) {
                    var jsonResp, statusText,
                        statusCode = ajaxResponse.status;

                    if (WF_UTILS.isValidJSON(ajaxResponse.text)) {
                        jsonResp = JSON.parse(ajaxResponse.text);
                    } else {
                        toastr.error(I18n.t('js_translations.credentials.invalid_json'));
                        jsonResp = '';
                        statusCode = 400;
                    }
                    if (statusCode >= 200 && statusCode < 399) {
                        statusText = 'success';
                        $('.json-input').val(WF_UTILS.prettifyJSON(ItilUtil.jsonStringifyWrapper(jsonResp)));
                        API_LOOKUP_UTILS.extRespPaths();
                        $('#Commitfieldtype').removeClass('disabled');
                        API_LOOKUP_UTILS.fetchUserFields();
                        API_LOOKUP_UTILS.previewSelect();
                        $('.resp-dropdown').show();
                    } else {
                        statusText = 'error';
                        $('.json-input').val(WF_UTILS.prettifyJSON(ItilUtil.jsonStringifyWrapper(jsonResp)));
                        $('.resp-dropdown').hide();
                    }
                    $('.test_status_code').addClass(statusText).text(I18n.t('js_translations.common.status') + ": " + statusCode);
                    $('.response-container').show();
                    $('#rest-response').show();
                },
                error: function(ajaxResponse) {
                    $('#rest-response').hide();
                }
            });
        });
        API_LOOKUP_UTILS.credentialSelect({});
        API_LOOKUP_UTILS.authenticationEvents();
    };

    methods.authenticationEvents = function() {
        $('#change_secret').on('click', function(e) {
            $(this).hide();
            var apiAuthContainer = $('.api_auth_value');
            apiAuthContainer.find('#inp-auth-value').val('')
            apiAuthContainer.show();
        });

        $('.api-auth').on('change', function(e) {
            $('.auth-type').addClass('hide');
            var currentType = $(this).val(),
                authSection = $('.auth-type');
            if (currentType == '1') {
                authSection.find('.auth_key').text(I18n.t('js_translations.wf_webrequest.api_key'));
                authSection.find('.auth_value').text(I18n.t('js_translations.wf_webrequest.api_value'));
                $('#change_secret').text(I18n.t('js_translations.wf_webrequest.change_api_value'));
            } else if (currentType == '2') {
                authSection.find('.auth_key').text(I18n.t('js_translations.wf_webrequest.username'));
                authSection.find('.auth_value').text(I18n.t('js_translations.wf_webrequest.password'));
                $('#change_secret').text(I18n.t('js_translations.wf_webrequest.change_password'));
            } else if (currentType == '3') {
                $('#change_secret').hide();
                $('input#inp-auth-key, input#inp-auth-value').val('');
            }
            if (currentType !== '3') {
                // hide authsection incase of No Auth and show change secret link in edit
                if (authSection.find('.auth_value').hasClass('hide') || (e && e.removed && e.removed.id == '3')) {
                    $('#change_secret').show();
                }
                if ($('input#inp-auth-value').val() == ''){
                    $('#change_secret').click();
                }
                authSection.removeClass('hide');
            }
        });

        $('.credential-select').on('change', function(e) {
            if($('.filter-error').length > 0){
                $('.filter-error').remove();
            }
            if ($(this).val() == '-1') {
                $('.auth-type :input').val('');
                $('.authentication-type').show();
                $('.auth-type').removeClass('hide');
            } else {
                $('.authentication-type').hide();
                $('.auth-type').addClass('hide');
            }
            $('#change_secret').click();
        });
    };

    methods.initRequestedfor = function(options) {
        $('#requested_for_config').data('raw_data', options.requested_for_data);
        $('#requested_for_config').on('click', function(e) {
            var field = {
                "custom": false,
                "editable": false,
                "deleted": false,
                "required": false,
                "visible": true,
                "nodegroup_skip": false,
                "validatable": true,
                "builder": true,
                "internal": true,
                "name": "requested_for",
                "module": 'catalog_item',
                "label": I18n.t('js_translations.business_rules.filter_component.requested_for'),
                "type": 501,
                "choices": [],
                "fields": [],
                "regex": {},
                'field_options': {
                    'visible_in_agent_portal': 'true',
                    'visible_in_portal': 'true',
                    'visible_in_public': 'false',
                    'data_source': options.requested_for_data.data_source || 5,
                    'override_config': options.requested_for_data.override_config
                }
            };
            if (options.requested_for_data.conditions !== undefined) {
                var conditionsData = options.requested_for_data.conditions;
                field['field_options']['conditions'] = API_LOOKUP_UTILS.isValidJSON(conditionsData) ? JSON.parse(conditionsData) : conditionsData;
            } else {
                field['field_options']['conditions'] = [];
            }
            var rawData = $('#requested_for_config').data('raw'),
                fieldOpts;
            if (rawData !== undefined) {
                if (rawData.field_options.conditions !== undefined) {
                    var conditionArr = rawData.field_options.conditions;
                    field['field_options']['conditions'] = API_LOOKUP_UTILS.isValidJSON(conditionArr) ? JSON.parse(conditionArr) : conditionArr;
                    field['field_options']['override_config'] = rawData.field_options.override_config;
                }
                if (rawData.field_options.api_config && Object.keys(rawData.field_options.api_config).length !== 0) {
                    fieldOpts = {
                        'edit_view': true,
                        'api_lookup': true,
                        'api_config': rawData.field_options.api_config || {},
                        'override_config': rawData.field_options.override_config,
                        'meta': {
                            'fs_user_fields': rawData.field_options.api_config && rawData.field_options.api_config.fs_map_attr,
                            'external_map_attr': rawData.field_options.api_config && rawData.field_options.api_config.external_map_attr,
                            'display_attr': rawData.field_options.api_config && rawData.field_options.api_config.display_attr,
                            'credentials': {
                                'id': rawData.field_options.api_config && rawData.field_options.api_config.credential_id,
                                'name': rawData.field_options.api_config && rawData.field_options.api_config.credential_display_name
                            }
                        }
                    }
                }
            } else if (options.requested_for_data.api_config && Object.keys(options.requested_for_data.api_config).length !== 0) {
                fieldOpts = {
                    'conditions': [],
                    'api_lookup': 'true',
                    'api_config': options.requested_for_data.api_config || {},
                    'meta': {
                        'fs_user_fields': options.requested_for_data.api_config && options.requested_for_data.api_config.fs_map_attr,
                        'external_map_attr': options.requested_for_data.api_config && options.requested_for_data.api_config.external_map_attr,
                        'display_attr': options.requested_for_data.api_config && options.requested_for_data.api_config.display_attr,
                        'credentials': {
                            'id': options.requested_for_data.api_config && options.requested_for_data.api_config.credential_id,
                            'name': options.requested_for_data.api_config && options.requested_for_data.api_config.credential_display_name,
                        }
                    }
                }
            }
            if (fieldOpts !== undefined) {
                $.extend(field['field_options'], fieldOpts);
            }
            $('#requested_for_config').data({
                'raw': field
            });

            $('#requested-for-msg').fsBanner({
                content: I18n.t("js_translations.requested_for_lookup.requested_for_info"),
                canClose: false,
                type: 'info',
                multiple: false
            });
            $('.api-rest-btn').show();
            options.customFieldDialog.showFieldDialog($('#requested_for_config'));
        });
    };

    methods.editEvents = function(options) {
        options.container.addClass('requested-for-dialog');
        options.container.find('#cf_behavior').addClass('requested-for-behaviour');
        options.container.find(".requested-for-helptext, .requested-for-override").show();
        options.container.find("#FieldLabels, #test-exp-wrap").hide();
        options.container.find(".agent_required, .visible_in_portal, .data-source, input[name|='customlabel']").addClass('disabled');
        $('.resp-dropdown').find('#display_values, #resp_fields, #user_fields').addClass('required');
        if (options.sourceData.field_options.api_lookup && (options.sourceData.field_options.conditions && options.sourceData.field_options.conditions.length == 0)) {
            options.container.find('#rest_api_container, #rest_config_btn, #rest-response, #rest_config, .api-rest-btn').show();
            options.container.find('input[name|="end_point"]').val(options.sourceData.field_options.api_config.domain);
            API_LOOKUP_UTILS.extRespPaths({
                'display_attr': options.sourceData.field_options.api_config.display_attr
            });
            API_LOOKUP_UTILS.extRespPaths({
                'resp_fields': options.sourceData.field_options.api_config.external_map_attr
            });
            API_LOOKUP_UTILS.fetchUserFields(options.sourceData.field_options.meta.fs_user_fields);
            $('#s2id_display_values').select2('data', options.sourceData.field_options.meta.display_attr);
            $('#s2id_resp_fields').select2('data', options.sourceData.field_options.meta.external_map_attr);
            $('#s2id_user_fields').select2('data', options.sourceData.field_options.meta.fs_user_fields);
            options.container.find('.api-auth').select2({
                minimumResultsForSearch: -1
            });
            API_LOOKUP_UTILS.credentialSelect(options.sourceData.field_options.meta && options.sourceData.field_options.meta.credentials);
            $('.preview_value').addClass('disabled');
            API_LOOKUP_UTILS.previewSelect();
            $('.credential-select').trigger('change');
            if(options.sourceData.field_options.meta && options.sourceData.field_options.meta.credentials && options.sourceData.field_options.meta && options.sourceData.field_options.meta.credentials.id && options.sourceData.field_options.meta && options.sourceData.field_options.meta.credentials.name === ''){
                $('input.credential-select').after('<label class="filter-error">'+I18n.t('js_translations.filter_component.placeholders.invalid_filter')+'</label>');
            }
            options.container.find('.response-container').hide();
            if (options.sourceData.field_options.api_config.credential_id == "-1") {
                $('.api-auth').val(options.sourceData.field_options.api_config.authentication.auth_type).trigger('change');
                options.container.find('input[name|="auth_key"]').val(options.sourceData.field_options.api_config.authentication.auth_key);
                options.container.find('input[name|="auth_value"]').val(options.sourceData.field_options.api_config.authentication.auth_value);
                options.container.find('.api_auth_value').hide();
                // authtype - 3 no auth.
                if (options.sourceData.field_options.api_config.authentication.auth_type !== '3') {
                    options.container.find('#change_secret').show();
                }
            }
            if (options.sourceData.field_options.api_config.headers) {
                $('.list-header-rows').children('div.header_data_row').remove();
                $.each(options.sourceData.field_options.api_config.headers, function(key, value) {
                    $('.list-header-rows').append(JST['workflow/templates/forms/webhook_custom_headers']({
                        header_key: key,
                        header_val: value,
                        edit: true,
                        webrequest_headers: true
                    }));
                });
            }
        } else {
            $('.resp-dropdown').find('#display_values, #user_fields, #resp_fields').removeClass('required');
        }
        if (options.sourceData.field_options.override_config) {
            var overrideConfig = options.container.find('input[name|="override_config"]');
            overrideConfig.prop('checked', true);
            overrideConfig.next('a.toggle-button').addClass('active');
        }
        $(document).on('click', '#condition-criteria_btn', function() {
            $('#Commitfieldtype').removeClass('disabled');
            $('#rest_api_container').hide();
            $('#rest_api_container :input').val('').select2('val', '')
            $('.resp-dropdown').find('#display_values, #user_fields, #resp_fields').removeClass('required');
        });

        $(document).on('click', '#rest_config_btn', function() {
            $('.lookup-conditions .filter-list ').empty();
            $('#rest_api_container').show();
            if (!($('#Commitfieldtype').hasClass('disabled'))) {
                $('#Commitfieldtype').addClass('disabled');
            }
            $('.resp-dropdown').find('#display_values, #user_fields, #resp_fields').addClass('required');
        });

        $('input[name|="override_config"]').on('change', function() {
            if ($(this).is(':unchecked')) {
                $('.ui-dialog-form').hide();
                $('#confirm-toggle').show();
            }
        });

        $('#override-cancel, #override-submit').on('click', function(e) {
            if (e.currentTarget.id == 'override-cancel') {
                $('input[name|="override_config"]').trigger('click')
            }
            $('#confirm-toggle').hide();
            $('.ui-dialog-form').show();
        });
    };

    methods.credentialSelect = function(credentialData, workflowForm, searchUrl) {
        var credInput =  $('.credential-select');
        // Fetch element from form of webrequest node and webhook action
        if(workflowForm !== undefined){
            credInput = workflowForm.find('.credential-select')
        }
        credInput.select2({
            multiple: false,
            placeholder: I18n.t('js_translations.catalog.items.type_to_search_credential'),
            ajax: {
                type: 'get',
                contentType: 'json',
                url: searchUrl || (API_V2_PATH + '/credentials/search'),
                dataType: 'json',
                transport: privateApiAjax,
                data: function(term) {
                    return {
                        q: term
                    }
                },
                results: function(res) {
                    data = res['credentials'] || [];
                    data.unshift({
                        'id': -1,
                        'name': I18n.t('js_translations.catalog.items.inline_credential')
                    })
                    return {
                        results: data
                    };
                },
            },
            formatNoMatches: function() {
                return I18n.t('js_translations.catalog.items.no_results_found');
            },
            initSelection: function(element, callback) {
                if (credentialData !== undefined) {
                    callback(credentialData)
                    $(element).val(credentialData.id);
                }
            },
            formatResult: function(result, container, query) {
                var display_result;
                if (result && result.id && result.id != -1) {
                    display_result = "<span>" + result.name + "<p class='disabled cred-type pl8' style='display:inline-block;'>" + result.credential_type_value + "</p></span>";
                } else {
                    display_result = "<span>" + result.name + "</span>";
                }
                return display_result;
            },
            formatSelection: function(result, container, query) {
                return result.name;
            },
            specialFormatting: true,
            escapeMarkup: function(m) {
                return m;
            }
        }).select2('val', []);
    };

    methods.previewSelect = function() {
        $("#preview_value").select2({
            minimumInputLength: 2,
            multiple: false,
            allowClear: true,
            ajax: {
                type: 'POST',
                contentType: 'json',
                url: '/requested_for_test_request',
                dataType: 'json',
                data: function(term) {
                    var jsonResp = $('.json-input').val(),
                        displayAttr = $('input.display_values').select2('data')['text'],
                        respAttr = $('input.resp_fields').select2('data')['text'];
                    if (jsonResp !== undefined && displayAttr !== undefined && respAttr !== undefined) {
                        return {
                            q: term,
                            json_resp: jsonResp,
                            display_val: displayAttr,
                            resp_map_attr: respAttr
                        };
                    }
                },
                results: function(res) {
                    var data = [];
                    if (res && res.results !== undefined) {
                        $.each(res.results, function(index, value) {
                            data.push(value.display_attr);
                        });
                    }
                    return {
                        results: data
                    };
                },
            },
            formatNoMatches: function() {
                return I18n.t('js_translations.catalog.items.no_results_found');
            },
            id: function(e) {
                return e;
            },
            formatResult: function(state) {
                return state;
            },
            formatSelection: function(result) {
                return result;
            }
        });
    };

    methods.extRespPaths = function(initData) {
        var jsonBody = {
            json_resp: $('.json-input').val()
        };
        $.ajax({
            url: '/fetch_paths',
            type: 'POST',
            dataType: 'json',
            data: ItilUtil.jsonStringifyWrapper(jsonBody),
            contentType: 'application/json',
            success: function(ajaxResponse) {
                if ((initData && initData['display_attr'] !== undefined) || ajaxResponse.length !== 0) {
                    API_LOOKUP_UTILS.displayValues(initData, ajaxResponse);
                }
                if ((initData && initData['resp_fields'] !== undefined) || ajaxResponse.length !== 0) {
                    API_LOOKUP_UTILS.respValues(initData, ajaxResponse)
                }
            },
            error: function(ajaxResponse) {
                $('#rest-response').hide();
            }
        });
    };

    methods.displayValues = function(initData, ajaxResponse) {
        $('.display_values').select2({
            placeholder: I18n.t('js_translations.select'),
            data: ajaxResponse,
            formatResult: API_LOOKUP_UTILS.formatResponse,
            formatSelection: API_LOOKUP_UTILS.formatResponse,
            initSelection: function(element, callback) {
                if (initData && initData['display_attr'] !== undefined) {
                    callback(initData['display_attr']);
                }
            }
        }).select2('val', []);
    };

    methods.respValues = function(initData, ajaxResponse) {
        $('.resp_fields').select2({
            placeholder: I18n.t('js_translations.select'),
            data: ajaxResponse,
            formatResult: API_LOOKUP_UTILS.formatResponse,
            formatSelection: API_LOOKUP_UTILS.formatResponse,
            initSelection: function(element, callback) {
                if (initData && initData['resp_fields'] !== undefined) {
                    callback(initData['resp_fields']);
                }
            }
        }).select2('val', []);
    };

    methods.fetchUserFields = function(initData) {
        privateApiAjax({
            url: API_V2_PATH + '/requester_fields',
            type: 'GET',
            dataType: 'json',
            contentType: 'application/json',
            success: function(res) {
                var resData = [],
                    fieldMapping = {
                        'email': 'primary_email',
                        'phone': 'work_phone_number',
                        'mobile': 'mobile_phone_number',
                        'reporting_manager': 'reporting_manager_id'
                    };
                if (res && res.requester_fields !== undefined) {
                    _.filter(res.requester_fields, function(item) {
                        var id;
                        if (item.default && fieldMapping[item.name] !== undefined) {
                            id = fieldMapping[item.name];
                        } else if (!item.default) {
                            id = item.name.replace('cf_', '');
                        } else {
                            id = item.name;
                        }
                        if (!_.include(['time_format', 'address', 'department_head', 'vip_user', 'department'], item.name) && !_.include(['custom_url', 'custom_checkbox', 'custom_paragraph', 'custom_date'], item.type)) {
                            resData.push({
                                'id': id,
                                'text': item.label,
                                'field_type': item.type
                            });
                        }
                    });
                }
                $('.user_fields').select2({
                    placeholder: I18n.t('js_translations.select'),
                    data: resData,
                    formatResult: function(result, container, query) {
                        return "<span>" + result.text + "</span>";
                    },
                    formatSelection: function(result, container, query) {
                        return result.text;
                    },
                    initSelection: function(element, callback) {
                        if (initData != undefined) {
                            callback(initData);
                        }
                    }
                }).select2('val', []);
            },
            error: function(ajaxResponse) {
                $('#rest-response').hide();
            }
        });
    };

    methods.formatResponse = function(state) {
        if (!state.id) return state.text;
        return "<div>" + state.id + "<span class='disabled cred-type pl8' style='display:inline-block;'>" + state.text + "</span></div>";
    };

    methods.isValidJSON = function(jsonInput) {
        try {
            var inputObj = JSON.parse(jsonInput);
            return (inputObj !== undefined);
        } catch (e) {
            return false;
        }
    };

    methods.requestedForResponse = function(item) {
        var response = {
            name: item.value,
            id: item.id,
            value: item.details || item.value,
            email: item.email
        };
        var objectKeys = Object.keys(item);
        if (objectKeys.length == 3 && objectKeys.includes('display_attr')) {
            var apiResponse = {
                name: item.display_attr,
                id: item.display_attr,
                value: item.display_attr,
                email: item.display_attr,
                ext_lookup: true,
                fs_map_attr: fsMapAttr,
                ext_map_val: item.ext_map_attr,
                field_type: item.field_type
            }
            $.extend(response, apiResponse);
        }
        return response;
    };

    methods.requestedForOnSelect = function(event, ui) {
        var ele = "#" + $(event.target).attr("id"),
            hidden_ele = ele + "_id";
        if (ui.item.ext_lookup) {
            $("input#requested_for, input#ticket_edit_requested_for").removeClass('requester onlySuggestedRequester');
            var queryString;
            if (_.include(['custom_number', 'default_reporting_manager', 'default_location_id'], ui.item.field_type)) {
                queryString = ui.item.fs_map_attr + ":" + ui.item.ext_map_val;
            } else {
                queryString = ui.item.fs_map_attr + ":" + "'" + ui.item.ext_map_val + "'";
            }
            $.ajax({
                type: 'GET',
                url: API_V2_PATH + '/ext_lookup_search/index?include_agents=true&query=' + queryString,
                beforeSend: function(jqXHR, settings) {
                    if (window.APP_ENV === "development") {
                        settings.crossDomain = true;
                        settings.xhrFields = {
                            withCredentials: true
                        }
                    }
                },
                success: function(res) {
                    if (res.requesters && res.requesters.length !== 0) {
                        ui.item.id = res.requesters[0].id;
                        ui.item.email = res.requesters[0].primary_email;
                        API_LOOKUP_UTILS.assignRequestforValue(hidden_ele, ele, ui);
                    } else {
                        API_LOOKUP_UTILS.unassignRequestedfor(hidden_ele, ele);
                    }
                },
                error: function(err) {
                    API_LOOKUP_UTILS.unassignRequestedfor(hidden_ele, ele);
                }
            });
        } else {
            API_LOOKUP_UTILS.assignRequestforValue(hidden_ele, ele, ui);
        }
    };

    methods.assignRequestforValue = function(hidden_ele, ele, ui) {
        $(ele).val(ui.item.value);
        $(ele).attr('data-field-value', ui.item.value);
        if (ui.item.email !== undefined) {
            $(ele).attr('data-email-value', ui.item.email)
        }
        $(ele).data({
            "initial-requester": ui.item.value,
            "initial-requesterid": ui.item.id
        });
        $(hidden_ele).val(ui.item.id);
    };

    methods.unassignRequestedfor = function(hidden_ele, ele) {
        $(ele).data('');
        $(ele).val('');
        $(hidden_ele).val('');
    };

    return methods;
})(jQuery);
