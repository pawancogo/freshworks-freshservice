!function($) {
    $(document).ready(function(){
        // dynamic-banner based class to handle layout position & height
        jQuery(window).on('bannerLoaded',function() {
            if (jQuery('.dynamic-banner-container.has-content').html().length) {
                jQuery('body.survey-enhanced').addClass('has-banner');
            }
        });

        var csatForm = jQuery('#csat-form'),
            questionnaireInstance,
            ruleSourceData,
            csatTemplates = HBSUtils.getTemplates('csat/'),
            csat_criteria_template = csatTemplates['csat_criteria'],
            CONDITION_OPERATORS = {
                'text': ['is', 'is_not', 'contains', 'does_not_contain', 'starts_with', 'ends_with', 'is_empty', 'is_not_empty'],
                'paragraph': ['is', 'is_not', 'contains', 'does_not_contain', 'starts_with', 'ends_with'],
                'choicelist': ['is', 'is_not', 'includes', 'does_not_include', 'is_empty', 'is_not_empty'],
                'nestedlist': ['is', 'is_not', 'includes', 'does_not_include', 'is_empty', 'is_not_empty'],
                'numeric': ['is', 'is_not', 'greater_than', 'less_than', 'greater_than_or_eql', 'less_than_or_eql', 'is_empty', 'is_not_empty'],
                'date': ['is_in_the_range'],
                'checkbox': ['is'],
                'multiselect_choicelist': ['includes', 'does_not_include', 'is_empty', 'is_not_empty'],
                'ws_operator_list': ['includes', 'does_not_include']
            },
            sourceData,
            initialRuleData,
            editData = [],
            metaData = [],
            isNewOrClone = ((typeof surveyId === undefined) || (surveyId === 'new') || (page === 'clone')),
            CSAT_CONSTANTS = {
                redirect_link: ESM_UTILS.url_generator(current_workspace_id, '/admin/surveys')
            };

        var csatUtils = {
            setTitle: function(title) {
                var titleEl = jQuery('.header-opt-menu .title');
                titleEl.find('.title-text').html(title);
                csatForm.find('input[name="survey_name"]').val(title);
                // enable tooltip to see full title
                if (jQuery('.csat-top-bs').width() - titleEl.width() <= 550) {
                    titleEl.addClass('tooltip-enabled').attr('data-title', title);
                } else {
                    titleEl.removeClass('tooltip-enabled');
                }
            },

            initialize: function(data, refresh) {
                var postResponse = data.survey.has_response;
                    metaData = data.meta || {};
                    ruleSourceData = csatUtils.formRuleDataSource(data.survey.survey_questions);

                if (!refresh) {
                    var title = DOMPurify.sanitize(data.survey.name, {ALLOWED_TAGS: []});
                    if(page === 'clone') {
                        title = I18n.t('js_translations.survey.copy_of_survey') + ' ' + title;
                        // question position quick fix; TODO: cleanup this, with proper position handling in questionnaire()
                        data.survey.survey_questions = _.sortBy(data.survey.survey_questions, 'position');
                        csatUtils['startingPosition'] = data.survey.survey_questions[0].position;
                    }
                    csatUtils.setTitle(title);
                    csatForm.find('input[name="position"]').val(data.survey.position);
                    if(data.survey.survey_questions.length === 0 || page === 'clone') {
                        jQuery("#csat-preview").addClass("disabled").prop("disabled", true);
                    }
                    if(data.survey.primary_question_id) {
                        csatForm.find('input[name="primary_question_id"]').val(data.survey.primary_question_id);
                        csatForm.find('input[name="followup_map"]').data(data.survey.followup_map);
                    } else {
                        csatForm.find('input[name="primary_question_id"]').remove();
                        csatForm.find('input[name="followup_map"]').remove();
                    }

                    if (data.survey.active && page === 'edit') {
                        jQuery('#toggle_active').prop('checked', true).trigger('change', true);
                    }

                    if(postResponse && page === 'edit') {
                        csatForm.addClass('has-response');
                    }

                    // criteria data init
                    var condition_data = data.survey.condition_data;
                    if(data.survey.survey_trigger_event) {
                        jQuery('input[name=survey_trigger_event]').each(function (index, element) {
                            if (jQuery(element).val() == data.survey.survey_trigger_event) {
                                jQuery(element).attr('checked', 'checked').change();
                            }
                         });
                    } else {
                        jQuery('input[name=survey_trigger_event]').eq(0).attr('checked', 'checked').change();
                    }
                    jQuery('.update_email_widget').show();
                    jQuery('.display-text').hide();
                    var regulateCount = data.survey.regulate_count;
                    var regulateExpiry = data.survey.regulate_expiry;

                    jQuery('input[name=regulate_count]').val(regulateCount);
                    jQuery('input[name=regulate_expiry]').val(regulateExpiry);
                    var isEmpty = function(obj){
                      return (typeof (obj) == 'undefined' || obj == null || obj == '');
                    };
                    if(!isEmpty(regulateCount) && !isEmpty(regulateExpiry)){
                      jQuery('#regulate_checkbox').prop('checked', true);
                      jQuery('.csat_regulate_config').show();
                    }

                    if(condition_data && condition_data['all'] !== undefined){
                        jQuery("#all_radio").attr('checked', 'checked');
                    } else{
                        jQuery("#any_radio").attr('checked', 'checked');
                    }
                    var savedCond = condition_data && (condition_data['all'] || condition_data['any']) || [];
                    savedCond.each(function(condition) {
                        editData.push({'name': condition.name, 'operator': condition.operator, 'value': condition.value, 'parent_name': condition.evaluate_on});
                    });

                    csatUtils.setCriteriaCondition(data.survey);
                }
                // Flag check for question widget
                var csat_link_text = data.survey.csat_link_text,
                    csat_link_question = data.survey.csat_link_question,
                    element = jQuery("#csat_link_question_radio");

                jQuery('.update_email_widget').show();
                jQuery('.display-text').remove();
                if(data.survey.widget_questions.length) {
                    element.parent('label').removeClass('drop-disabled');
                    element.removeClass('disabled').removeAttr('disabled');
                    var qWidgetElement = jQuery('#csat_link_question');
                    qWidgetElement.val(data.survey.widget_questions[0].id);
                    qWidgetElement.select2({
                        minimumResultsForSearch: -1, data: {results: data.survey.widget_questions},
                        formatResult: csatUtils.reqOptions, formatSelection: csatUtils.reqOptions
                    });
                    qWidgetElement.on("change", function (e) {
                        var selectedValue = jQuery(this).val(), containerEle = jQuery("#link_question-part"),
                            inputEle = containerEle.find('.view_question_id[value="'+selectedValue+'"]'),
                            parentEle = inputEle.parents('.questions');
                        parentEle.find('.card').removeClass('card-highlight');
                        var cardEle = inputEle.parent('.card').addClass('card-highlight');
                        if(cardEle[0] != undefined) {
                            cardEle[0].scrollIntoView({ behavior: 'smooth', block: 'center' });
                        }
                    });
                } else {
                    element.parent('label').addClass('drop-disabled');
                    element.addClass('disabled').attr('disabled', 'disabled');
                    jQuery("#csat_link_text_radio").trigger('click');
                }
                if(csat_link_question !== null) {
                    jQuery("input[name=survey_link_content][value=csat_link_question]").trigger('click');
                    jQuery('#csat_link_question').select2("val", csat_link_question);
                } else {
                    jQuery("input[name=survey_link_content][value=csat_link_text]").trigger('click');
                    if(csat_link_text != null) {
                        jQuery('#csat_link_text').val(csat_link_text);
                    }
                }

                jQuery('.rule-wrapper').html(csatTemplates['csat_rules']);

                // questionnaire init
                questionnaireInstance = jQuery('#questionnaire').questionnaire({data: data.survey, page: page, rule_source_data: ruleSourceData, postResponse: postResponse});

                jQuery('.questionnaire-wrapper .questions').sortable({
                    containment: 'parent',
                    handle: '.reorder',
                    items: '.card:not(.add):not(.thankyou)',
                    revert: true,
                    stop: function(ev) {
                        if(page == 'clone') {
                            jQuery('#clone_warning').trigger('click', true);
                            jQuery(this).sortable("cancel");
                        }
                        questionnaireInstance.applyQuestionPositions()
                    }
                });

                jQuery('#question-part').questionnaire({data: data.survey, readOnly: true, page: page, rule_source_data: ruleSourceData});
                jQuery('#link_question-part').questionnaire({data: data.survey, readOnly: true, page: page, rule_source_data: ruleSourceData});

            },
            reqOptions: function(state){
                return '<span class="ml10 select2-question">'+state.question+'</span>'
            },
            renderEditById: function(surveyId, page) {
                privateApiAjax({
                    type: 'GET',
                    contentType: 'application/json',
                    url: ESM_UTILS.url_generator(current_workspace_id, '/surveys/' + surveyId, true),
                    success: function (data, status, xhr) {
                        initialRuleData = data.survey.rule_data;
                        csatUtils.initialize(data);
                         if(!data.survey.workspace_id){
                            ESM_UTILS.disable_survey_show_page();
                         }
                            
                    }
                })

            },

            handleErrorMessages: function(err){
                if(err.status=='404'){
                   ItilUtil.handleCommonAjaxErrorsHbs(err.status);
                }
                var restext = {};
                try {
                    restext = jQuery.parseJSON(err.responseText);
                } catch (error) {
                    restext.message = I18n.t('js_translations.survey.unknown_error');
                }
                if (typeof (restext.message) == 'undefined') {
                    var error = restext.errors[0];
                    var message = (error.field === 'name') ? I18n.t("js_translations.survey.name_error") : error.message;
                    ItilUtil.showToastr(message,'error');
                } else {
                    ItilUtil.showToastr(restext.message,'error');
                }
            },

            hideCsatSaveAlertModal: function() {
                var csatSaveAlertModal = jQuery('.csat-save-alert.in');
                if (csatSaveAlertModal) {
                    csatSaveAlertModal.find('.btn').removeClass('disabled');
                    csatSaveAlertModal.modal('hide');
                }
            },

            saveSurvey: function(type, activate, changeTab) {
                if (questionnaireInstance.validate() &&
                    csatUtils.validateEmailLink() && csatUtils.validateRegulateSurvey() &&
                    csatUtils.validateRules()) {
                    var url, message, method,
                        csatSaveBtnGroup = jQuery('.csat-save');

                    csatSaveBtnGroup.addClass('disabled');
                    
                    if (type === 'preview') {
                        method = 'PUT';
                        url = ESM_UTILS.url_generator(current_workspace_id, '/surveys/' + surveyId + '/preview', true);
                        message = 'js_translations.survey.survey_preview_success';
                    } else if (type === 'clone') {
                        method = 'POST';
                        url = ESM_UTILS.url_generator(current_workspace_id, '/surveys/' + surveyId + '/clone', true);
                        message = 'js_translations.survey.survey_clone_success';
                    } else {
                        method = 'PUT';
                        url = ESM_UTILS.url_generator(current_workspace_id, '/surveys/' + surveyId, true);
                        message = 'js_translations.survey.survey_update_success';
                    }

                    var surveyObj = csatUtils.createSurveyObject(activate);
                    privateApiAjax({
                        type: method,
                        contentType: 'application/json',
                        data: ItilUtil.jsonStringifyWrapper(surveyObj),
                        url: url,
                        success: function (data, status, xhr) {
                            if (type === 'clone') {
                                window.location.href = ESM_UTILS.url_generator(current_workspace_id, '/admin/surveys/' + data.survey.id + '/edit');
                            } else if (type === 'edit') {
                                ItilUtil.showToastr(I18n.t(message), 'success');
                                if (changeTab) {
                                    csatUtils.hideCsatSaveAlertModal();
                                    csatSaveBtnGroup.removeClass('disabled');
                                    jQuery('.questionnaire-wrapper').remove();

                                    // survey data manipulation
                                    if (!data.survey.rule_data) {
                                        data.survey['rule_data'] = initialRuleData;
                                    }
                                    data.survey.survey_questions = _.filter(data.survey.survey_questions, function(question) {
                                                                        return !question.deleted
                                                                    });

                                    csatUtils.initialize(data, true);
                                    csatForm.data('changed', false);
                                    jQuery('.tabs [data-target="#' + changeTab + '"]').tab('show');
                                } else {
                                    window.location.href = ESM_UTILS.url_generator(current_workspace_id, '/admin/surveys');
                                }
                            } else {
                                csatSaveBtnGroup.removeClass('disabled');
                                ItilUtil.showToastr(I18n.t(message), 'success');
                                if (type !== 'preview') {
                                    window.location.href = ESM_UTILS.url_generator(current_workspace_id, '/admin/surveys');
                                }
                            }

                        },
                        error: function (err) {
                            csatUtils.hideCsatSaveAlertModal();
                            csatSaveBtnGroup.removeClass('disabled');
                            csatUtils.handleErrorMessages(err);
                        }
                    });
                } else {
                    csatUtils.hideCsatSaveAlertModal();
                }
            },

            createSurveyObject: function(activate) {
                jQuery('#regulate_checkbox').addClass('setting-input');
                jQuery('#condition-wrap input, #condition-wrap textarea').addClass('setting-input'); // to exclude filter-component direct inputs @serialize
                jQuery('#csat-rules input').addClass('setting-input');
                var formData = jQuery('#csat-form :not(.setting-input)').serializeJSON({ parseBooleans: true });
                var linkValue = jQuery('input[name=survey_link_content]:checked').val();
                if(linkValue === "csat_link_text") {
                    delete formData['csat_link_question'];
                } else if(linkValue === "csat_link_question") {
                    delete formData['csat_link_text'];
                }
                // question position quick fix; TODO: cleanup this, with proper position handling in questionnaire()
                if (page === 'clone' && csatUtils['startingPosition'] == 0) {
                    formData.survey_questions.each(function(question) {
                        question.position -= 1;
                    });
                }
                formData['name'] = formData['survey_name'];
                delete formData['survey_name'];
                var followup_map_data = csatForm.find('input[name="followup_map"]').data();
                if(followup_map_data) {
                    formData["followup_map"] = ItilUtil.protoJSONStringify(followup_map_data);
                }
                formData['condition_data'] = csatUtils.getConditionData();
                formData['rule_data'] = csatUtils.getRuleData();
                formData['regulate_count'] = jQuery('#regulate_checkbox').is(':checked') ? jQuery('input[name=regulate_count]').val() : null;
                formData['regulate_expiry'] = jQuery('#regulate_checkbox').is(':checked') ? jQuery('input[name=regulate_expiry]').val() : null;
                if(activate) {
                    formData['active'] = true;
                }
                return formData;
            },

            setCriteriaCondition: function(survey) {
                privateApiAjax({
                    type: 'GET',
                    contentType: 'application/json',
                    url: ESM_UTILS.url_generator(current_workspace_id, '/surveys/filter_component_source_data', true),
                    data: { modules: ['ticket'], item_workspace_id: survey.workspace_id },
                    success: function (data) {
                        sourceData = data;
                        csatUtils.formCoditionData(sourceData);
                    }
                });
            },

            formCoditionData: function(data) {
                var lookupFields = _.find(data, function(obj){ return obj.name == 'ticket'}).lookup_fields || {},
                    searchableFields = ['department_id', 'email', 'responder_id'].concat(Object.keys(lookupFields));
                metaData.lookupFields = lookupFields;
                metaData.current_workspace_id = current_workspace_id;
                jQuery('#csat_filter').replaceWith('<div id="csat_filter"></div>');
                jQuery('#csat_filter').conditionFilter({
                    'fieldsJSON': data, 
                    'add_new_label': I18n.t('js_translations.business_rules.add_condition'),
                    'ops_list' : CONDITION_OPERATORS,
                    'no_value_ops_list': ['is_empty', 'is_not_empty'],
                    'set_data': editData,
                    'searchable_fields': searchableFields,
                    'search_urls':  {
                        'department_id' : '/search/autocomplete/departments?q=',
                        'email': '/search/autocomplete/requesters?q=',
                        'responder_id': '/search/autocomplete/requesters?q='
                    },
                    'meta_data': metaData
                });
            },

            getConditionData: function() {
                var conditionData = jQuery('#csat_filter').conditionFilter({
                    'get_data': true,
                    'fieldsJSON': sourceData
                });

                if (conditionData.length) {
                    var type = jQuery('#condition_choicelist :checked').val(),
                        saveData = {},
                        condData;

                    saveData[type] = [];
                    conditionData.each(function(condition) {
                        condData = {
                            'name': condition.name,
                            'operator': condition.operator,
                            'value': condition.value,
                            'evaluate_on': condition.parent_name,
                            'getter': condition.getter
                        }
                        if (condition.data_source !== undefined && condition.field_type !== undefined){
                            condData['data_source'] = condition.data_source,
                            condData['fieldtype'] = condition.field_type
                        }
                        saveData[type].push(condData);
                    });

                    return saveData; 
                } else {
                    return {};
                }
            },

            validateForNegative: function(element, minNumber, maxNumber, decimalAllowed){
              var value =  element.val();
              var isDecimalValue = (value % 1 != 0);

              if (value == '' || value == null || value < minNumber || value > maxNumber || (isDecimalValue && !decimalAllowed)){
                element.addClass('error');
                return false;
              } else if (element.hasClass('error')) {
                element.removeClass('error');
              }
              return true;
            },

            validateRegulateSurvey: function(){
              if (jQuery('#regulate_checkbox').is(':checked')){
                var validCount = csatUtils.validateForNegative(jQuery('input[name=regulate_count]'), 1, 100, false);
                var validExpiry = csatUtils.validateForNegative(jQuery('input[name=regulate_expiry]'), 0.5, 366, true);
                return validCount && validExpiry;
              }
              return true;
            },

            toggleSurveyActiveState: function(mode) {
                privateApiAjax({
                    type: 'PUT',
                    contentType: 'application/json',
                    url: ESM_UTILS.url_generator(current_workspace_id, '/surveys/' + surveyId + '/' + mode, true),
                    success: function (data, status, xhr) {
                        if (mode === 'activate') {
                            ItilUtil.sessionStorage.set('csat-toast-succmsg', 'activate');
                        }
                        ItilUtil.showToastr(I18n.t('js_translations.survey.survey_' + mode + '_success'), 'success');
                        jQuery('#toggle_active').trigger('change', true);
                    },
                    error: function (err) {
                        jQuery('#toggle_active').prop('checked', mode !== 'activate').trigger('change', true);
                        csatUtils.handleErrorMessages(err);
                    }
                });
            },

            formRuleDataSource: function(survey_questions) {
                var question_data = [],
                    action_q = {},
                    increementer = 1,
                    q_data, c_data, q_label;
                survey_questions.each(function(q){
                    q_data = {};
                    c_data = {};
                    q_label = increementer++ + ". " + q.question;

                    action_q[q.id] = q_label;
                    q.survey_question_choices.each(function(c){
                        c_data[c.id] = c.option;
                    });
                    q_data["name"] = q.id.toString();
                    q_data["label"] = q_label;
                    q_data["field_type"] = csatUtils.get_field_tye(q.question_type);
                    q_data["choices"] = c_data;
                    question_data.push(q_data);
                });
                var action_data = [{
                        name: "hide",
                        label: I18n.t("js_translations.surveys.hide"),
                        field_type: "no_operator",
                        choices: action_q
                    },
                    {
                        name: "show",
                        label: I18n.t("js_translations.surveys.show"),
                        field_type: "no_operator",
                        choices: action_q
                    },
                    {
                        name: "jump_to",
                        label: I18n.t("js_translations.surveys.jump_to"),
                        field_type: "no_operator",
                        choices: action_q
                    }];
                return { "question_data": question_data, "action_data": action_data }
            },

            get_field_tye: function(question_type) {
                if(question_type == 3) {
                    return 'no_value';
                }
                else if(question_type == 2) {
                    return 'multiselect_choicelist';
                }
                else {
                    return 'choicelist';
                }
            },

            getRuleData: function() {
                var ruleData = [],
                    questionAndActionData;
                jQuery('.rules_block').each(function(){
                    questionAndActionData = {action: []};
                    questionAndActionData['condition'] = jQuery(this).find('.condition-widget')
                                                            .conditionFilter({
                                                                'get_data': true,
                                                                'fieldsJSON': ruleSourceData.question_data
                                                            });

                    jQuery(this).find('.action-widget')
                        .conditionFilter({
                            'get_data': true,
                            'fieldsJSON': ruleSourceData.action_data
                        })
                        .each(function(action) {
                            questionAndActionData.action.push({
                                "name": action.name, "value": action.value
                            });
                        });

                    ruleData.push(questionAndActionData);
                });
                return ruleData;
            },

            validateRules: function() {
                var validRule = true,
                    rulesBlock = jQuery('.rules_block'),
                    rule, ruleConditionBlock, ruleActionBlock;
                    
                rulesBlock.find('.rule-error-text').remove();
                rulesBlock.removeClass('rule-block-error');
                rulesBlock.each(function() {
                    rule = jQuery(this);
                    ruleConditionBlock = rule.find('.condition-widget');
                    ruleActionBlock = rule.find('.action-widget');
                    ruleConditionBlock.conditionFilter('validate');
                    ruleActionBlock.conditionFilter('validate');

                    if (rule.find('.filter-error').length || rule.find('.filter').length < 2) {
                        rule.addClass('rule-block-error');
                        if (!ruleConditionBlock.find('.filter:not(.error)').length || !ruleActionBlock.find('.filter:not(.error)').length) {
                            rule.append('<span class="rule-error-text">' + I18n.t('js_translations.surveys.rule_validation') + '</span>');
                        }
                        validRule = false;
                    }
                });
                return validRule;
            },

            validateTabChange: function(tabName) {
                if (csatForm.data('changed') || page === 'clone') {
                    jQuery('.tabs [data-target="#questionnaire"]').tab('show');
                    jQuery('#'+tabName+'_warning').trigger('click', true);
                } else if (!questionnaireInstance.validate()) {
                    jQuery('.tabs [data-target="#questionnaire"]').tab('show');
                }
            },

            validateEmailLink: function() {
                var widgetFeature = jQuery('input[name="survey_link_content"]').length > 0;
                if(widgetFeature) {
                    var emailLinkType = jQuery('input[name="survey_link_content"]:checked').val();
                    var emailLinkInput = jQuery('input[name="' + emailLinkType + '"]'),
                        emailLinkValue = emailLinkInput.val();
                    if (!emailLinkValue || emailLinkValue == '') {
                        jQuery('.tabs [data-target="#criteria"]').tab('show');
                        emailLinkInput.addClass('error');
                        return false;
                    }
                    return true;
                }
                return true;
            }
        };

        handleErrorMessages = csatUtils.handleErrorMessages;

        /*----------  edit title  ----------*/

        var edit_title_modal_template_options = {
                modal_id: 'edit_title_modal',
                classes: 'small-modal',
                modal_title: I18n.t('js_translations.survey.edit_survey_title'),
                cancel_button_class: 'btn',
                submit_button_class: 'btn btn-primary',
                cancel_button_id: 'survey_edit_title_cancel',
                submit_button_id: 'survey_edit_title_submit',
                cancel_text: I18n.t('js_translations.cancel'),
                submit_text: I18n.t('js_translations.save')
            },
            csat_edit_title_template = csatTemplates['csat_create_edit_title'],
            survey_modal_template = HBSUtils.getTemplate('components/hbs_modal');


        edit_title_modal_template_options.modal_body_content = csat_edit_title_template();
        jQuery('body').append(survey_modal_template(edit_title_modal_template_options));

        var edit_title_modal = jQuery('#edit_title_modal'),
            csatTitleForm = edit_title_modal.find('#csat-title-form'),
            csatTitleFormSubmitBtn = jQuery("#survey_edit_title_submit"),
            titleInput = csatTitleForm.find('input[name="survey_name"]');

        // set title
        edit_title_modal.on('show.bs.modal', function () {
            titleInput.val(jQuery('.header-opt-menu .title .title-text').html());
        });

        // submit form
        var sanitizeTitle = function() {
            if (titleInput.valid()) {
                var _sanitizedTitle = DOMPurify.sanitize(titleInput.val(), {ALLOWED_TAGS: []});
                if (!_sanitizedTitle) {
                    titleInput.val('').valid();
                    return null;
                };
                return _sanitizedTitle;
            }
            return null;
        };
        csatTitleFormSubmitBtn.on('click.surveyConfig', function(event) {
            event.preventDefault();
            if(page == 'clone') {
                var titleText = sanitizeTitle();
                if (titleText) {
                    csatUtils.setTitle(titleText);
                    edit_title_modal.modal('hide');
                }
            } else {
                csatTitleForm.submit();
            }
            
        });

        csatTitleForm.submit(function(event) {
            event.preventDefault();
            if (csatTitleFormSubmitBtn.hasClass('disabled')) return;

            var titleText = sanitizeTitle();
            if (titleText) {
                csatTitleFormSubmitBtn.addClass('disabled');
                privateApiAjax({
                    url: ESM_UTILS.url_generator(current_workspace_id, '/surveys/' + surveyId + '/update_name', true),
                    type: 'POST',
                    data: ItilUtil.protoJSONStringify({name: titleText}),
                    success: function(data) {
                        csatUtils.setTitle(titleText);
                        edit_title_modal.modal('hide');
                        ItilUtil.showToastr(I18n.t('js_translations.surveys.success.title_update'), 'success');
                        csatTitleFormSubmitBtn.removeClass('disabled');
                    }, error: function(data) {
                        var resp = JSON.parse(data.responseText),
                            error = resp.errors[0];
                        // handle unique field error
                        if(error.code === 'duplicate_value') {
                            titleInput.addClass('error');
                            var message = I18n.t("js_translations.survey.name_error");
                            titleInput.after('<label id="' + error.field + '-error" class="error" for="' + error.field + '">' + message + '</label>');
                        } else {
                            ItilUtil.showToastr(I18n.t('js_translations.common.something_went_wrong'), 'error');
                        }
                        csatTitleFormSubmitBtn.removeClass('disabled');
                    }
                });
            }
        });

        /*----------  End of edit title  ----------*/


        jQuery('#criteria').append(csat_criteria_template);
        jQuery('input[name=send_while]').eq(0).attr('checked', 'checked').change();
        jQuery('#toggle_active').itoggle().change(function(event, setState) {
            if (setState) {
                jQuery('.csat-main').toggleClass('active-survey');
            } else {
                csatUtils.toggleSurveyActiveState(jQuery(this).prop('checked') ? 'activate' : 'deactivate');
            }
        });


        if (page == 'edit' || page === 'clone') {
            csatUtils.renderEditById(surveyId, page);
        }

        jQuery('input[name=survey_trigger_event]').on('change',function(){
            var selected_val = jQuery(this).val();
            if(selected_val == 'Ticket Resolution' || selected_val == 'Ticket Closure' ){
                jQuery('.regulate_section').show();
                privateApiAjax({
                    type: 'GET',
                    contentType: 'application/json',
                    url: ItilUtil.format(ESM_UTILS.url_generator(current_workspace_id, '/surveys/notification?send_while={0}', true), selected_val),
                    success: function (data, status, xhr) {
                        if(Object.fs_values(data.notification)[0] || (current_workspace_id == 1)){
                            jQuery('.surveyActionSection .highlight_message').hide();
                        }
                        else{
                            var ticket_state = Object.keys(data.notification)[0];
                            jQuery('.surveyActionSection .highlight_message').html(I18n.t('js_translations.survey.esm_' + ticket_state) + '<a href="'+ESM_UTILS.url_generator(current_workspace_id, '/admin/email_notifications')+'" target="_blank" data-reason="'+ticket_state.split('_')[1]
+'">'+I18n.t('js_translations.survey.here')+ '</a>').show();
                        }
                    },
                    error: function (err) {
                        csatUtils.handleErrorMessages(err);
                    }
                });
            }
            else{
                jQuery('.surveyActionSection .highlight_message').hide();
                jQuery('#regulate_checkbox').prop('checked', false);
                jQuery('.regulate_section').hide();
            }
        });

        jQuery('input[name=survey_link_content]').on('click',function(){
            var selected_val = jQuery(this).val();
            if(selected_val === 'csat_link_text') {
                jQuery(".link-button-text").show();
                jQuery(".link-question-text").hide()
            } else if(selected_val === 'csat_link_question') {
                jQuery(".link-button-text").hide();
                jQuery(".link-question-text").show();
            }
        });

        jQuery('#csat-save').off('click.surveyConfig').on('click.surveyConfig', function (event) {
            event.preventDefault();
            csatUtils.saveSurvey(page);
        });

        jQuery('#csat-save-activate').off('click.surveyConfig').on('click.surveyConfig', function (event) {
            event.preventDefault();
            csatUtils.saveSurvey(page, 'activate');
        });

        jQuery('#csat-preview').off('click.surveyConfig').on('click.surveyConfig', function (event) {
            event.preventDefault();
            csatUtils.saveSurvey('preview');
        });

        jQuery(document).on('click.surveyConfig', '.csat-save-alert .btn-primary', function(e) {
            event.preventDefault();
            var csatSaveAlertModal = jQuery('.csat-save-alert.in'),
                alertFor = csatSaveAlertModal.attr('id').split('_')[1];

            jQuery('.csat-save-alert.in .btn').addClass('disabled');
            if (alertFor == 'clone') {
                csatSaveAlertModal.modal('hide');
                alertFor = 'rule';
            }
            csatUtils.saveSurvey(page, null, alertFor);
        });

        jQuery(document).on('click.surveyConfig', '.csat-save-alert .btn:not(.btn-primary)', function(e) {
            jQuery('.tabs [data-target="#questionnaire"]').tab('show');
        });

        jQuery(document).on('click.surveyConfig', '.rules_block .icon-trash', function(e) {
            event.target.closest('.rules_block').remove();
        });

        jQuery(document).on('click.surveyConfig', '#regulate_checkbox', function(e) {
          var checked = jQuery(this).is(':checked');
          if(checked){
            jQuery('.csat_regulate_config').show();
            jQuery('input[name=regulate_count]').val(jQuery('input[name=regulate_count]').val() || 5);
            jQuery('input[name=regulate_expiry]').val(jQuery('input[name=regulate_expiry]').val() || 30);
          }
          else{
            jQuery('.csat_regulate_config').hide();
          }
        });

        jQuery(document).on('click.surveyConfig', '#rules-tab', function(e) {
            csatUtils.validateTabChange('rules');
        });
        jQuery(document).on('click.surveyConfig', '#criteria-tab', function(e) {
            var widgetFeature = jQuery('input[name="survey_link_content"]').length > 0;
            if(widgetFeature) {
                jQuery('#csat_link_question').trigger('change');
                return csatUtils.validateTabChange('criteria');
            } else {
                return true;
            }

        });


        jQuery(document).on('click.surveyConfig', '#criteria-tab, #questionnaire-tab', function(e) {
            if (!csatUtils.validateRules()) {
                jQuery('#rules-tab').trigger('click');
            }
        });

        jQuery(document).on('click.surveyConfig', '.post-response-warning .close', function(e) {
            csatForm.removeClass('has-response');
        });
    });
}(window.jQuery);  