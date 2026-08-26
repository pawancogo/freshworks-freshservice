/**
 *
 * CSAT v4 Questionnaire
 * Supported Behaviour Settings: ['mandatory', 'multiplechoice', 'score', 'emoticon']
 *
 */

(function ($){
    $.fn.questionnaire = function(config) {
        var translations = {
                clone: I18n.t('js_translations.clone'),
                delete: I18n.t('js_translations.delete'),
                addChoice: I18n.t('js_translations.survey.questions_and_choices.add_choice'),
                mb: I18n.t('js_translations.survey.questions_and_choices.mb'),
                kb: I18n.t('js_translations.survey.questions_and_choices.kb'),
                choiceBased: I18n.t('js_translations.survey.questions_and_choices.choice_based'),
                shortText: I18n.t('js_translations.survey.questions_and_choices.short_text'),
                rating: I18n.t('js_translations.survey.questions_and_choices.rating'),
                thankyouMessage: I18n.t('js_translations.survey.questions_and_choices.thankyou_message'),
                star: I18n.t('js_translations.survey.questions_and_choices.rating_star'),
                behaviorTexts: {
                    multiplechoice: I18n.t('js_translations.survey.questions_and_choices.allow_multiple_choice'),
                    mandatory: I18n.t('js_translations.survey.questions_and_choices.mark_as_mandatory'),
                    score: I18n.t('js_translations.survey.questions_and_choices.assign_scores'),
                    emoticon: I18n.t('js_translations.survey.questions_and_choices.show_emoticons'),
                    attachimage: I18n.t('js_translations.survey.questions_and_choices.attach_image')
                }
            },
            options = {
                container: $(this),
                questionCategories: {
                    choice: {
                        text: translations.choiceBased,
                        questionTypes: [
                            {
                                type: 1,
                                multi_select: false
                            }, {
                                type: 2,
                                multi_select: true
                            }
                        ],
                        settings: {
                            'question-type': true,
                            behavior: ['mandatory', 'score', 'emoticon']
                        },
                        emoticon: {
                            options: [302, 301, 201, 102, 101],
                            migration: {
                                3: { // 3 choices (emoji)
                                    from: 301,
                                    to: 302
                                },
                                2: {
                                    from: 301,
                                    to: 302
                                }
                            }
                        }
                    },
                    text: {
                        text: translations.shortText,
                        questionTypes: [
                            {
                                type: 3
                            }
                        ],
                        settings: {
                            'question-type': true,
                            behavior: ['mandatory']
                        }
                    },
                    rating: {
                        text: translations.rating,
                        questionTypes: [
                            {
                                type: 4,
                                style: 'star',
                                text: translations.star
                            }
                        ],
                        choiceCounts: [3, 4, 5],
                        settings: {
                            'question-type': true,
                            'choice-style': true,
                            'choice-count': true,
                            behavior: ['mandatory', 'score']
                        }
                    }
                },
                thankyou: {
                    text: translations.thankyouMessage,
                    settings: {
                        behavior: ['attachimage']
                    }
                },
                min: {
                    question: 1,
                    choice: 2,
                    score: 0
                },
                max: {
                    question: 30,
                    choice: 5,
                    fileSize: 2097152, // Bytes => 2 MB
                    fileSizeInMB: 2 + translations.mb,
                    score: 100
                },
                questionOperations: [
                    {
                        type: 'clone',
                        text: translations.clone
                    }, {
                        type: 'delete',
                        text: translations.delete
                    }
                ],
                data: undefined,
                page: 'edit',
                readOnly: false,
                postResponse: false
            };

        var container = options.container,
            selectOptionFormat = function(option) {
                return '<span class="csat-icon ' + jQuery(option.element).data('icon') + '"></span>' + option.text;
            },
            selectConfig = {
                formatResult: selectOptionFormat,
                formatSelection: selectOptionFormat,
                minimumResultsForSearch: -1
            },
            settingsCardMeta = {
                position: '',
                type: '',
                enabled: true
            },
            csatInputs = {
                id: 'input[name="survey_questions[][id]"]',
                type: 'input[name="survey_questions[][question_type]"]',
                question: 'input[name="survey_questions[][question]"]',
                mandatory: 'input[name="survey_questions[][mandatory]"]',
                position: 'input[name="survey_questions[][position]"]',
                deleted: 'input[name="survey_questions[][deleted]"]',
                score: 'input[name="survey_questions[][score]"]',
                emoticon: 'input[name="survey_questions[][emoticon]"]',
                thanksMsg: 'input[name="thanks_msg"]',
                thanksImg: 'input[name="thanks_img"]',
                choiceCount: 'input[name="survey_questions[][choice_count]"]',
                choiceId: 'input[name="survey_questions[][survey_question_choices][][id]"]',
                choiceRating: 'input[name="survey_questions[][survey_question_choices][][rating]"]',
                choiceDeleted: 'input[name="survey_questions[][survey_question_choices][][deleted]"]',
                choiceOption: 'input[name="survey_questions[][survey_question_choices][][option]"]',
                choicePosition: 'input[name="survey_questions[][survey_question_choices][][position]"]',
                choiceEmoticon: 'input[name="survey_questions[][survey_question_choices][][emoticon]"]'
            },
            csatInput = function(inputContainer, inputKey) {
                return inputContainer.find(csatInputs[inputKey]);
            },
            keys = ItilUtil.KEYS,
            templates = HBSUtils.getTemplates('csat/config/'),
            emoticonDropdownMarkup = templates['emoticons']({
                                            emoticons: options.questionCategories.choice.emoticon.options
                                        });

        /*----------  Init Questionnaire  ----------*/

        options = $.extend(options, config);
        var hasID = (options.page !== 'clone');

        init();

        if(options.data) {
            settingsCardMeta.enabled = false;
            setData();
        }

        /*----------  event handler  ----------*/

        function attachEvents() {
            /*----------  toggle question type dropdown  ----------*/
            var addQuesBtn = container.find('.add-question'),
                quesTypeDropdown = addQuesBtn.find('.ques-type');

            addQuesBtn.on('click',function(event) {
                if (event.target !== event.currentTarget) return;
                if (!quesTypeDropdown.is(':visible')) {
                    quesTypeDropdown.removeClass('bottom-positioned');
                    if (addQuesBtn.offset().top > window.innerHeight / 2) {
                        quesTypeDropdown.addClass('bottom-positioned');
                    }
                }
                quesTypeDropdown.toggleClass('hide');
            });
            if(!((options.data || {}).survey_questions || []).length) addQuesBtn.trigger('click');

            /*----------  choose question type  ----------*/
            container.on('click.questionnaire', '.choose-question', function(event) {
                addQuestion(jQuery(this));
                quesTypeDropdown.toggleClass('hide');
            });

            /*----------  input blur  ----------*/
            container.on('blur.questionnaire', 'input[type=text]', function(event) {
                var element = jQuery(this);
                if (element.hasClass('question-input')) {
                    element.closest('.card').find('.question-text').find('.text').text(element.val());
                } else {
                    setTimeout(function() {
                        updateQuestionSettings();
                    }, 100);
                }
            });
            
            /*----------  add choice ----------*/
            container.on('click.questionnaire', '.add-choice', function(event) {
                addChoice(jQuery(this));
            });

            /*----------  remove choice ----------*/
            container.on('click.questionnaire', '.remove-choice', function(event) {
                removeChoice(jQuery(this));
            });

            /*----------  reverse choices ----------*/
            container.on('click.questionnaire', '.reverse-choices', function(event) {
                event.stopPropagation();
                reverseChoices(jQuery(this));
            });

            /*----------  card click handler ----------*/
            container.on('click.questionnaire', '.questions .card:not(.add)', function(event) {
                event.stopPropagation();
                handleActiveQuestionMeta(jQuery(this));
            });

            /*----------  choose emoticon ----------*/
            container.on('click.questionnaire', '.questions .change-emoticon', function(event) {
                if (event.target === event.currentTarget) {
                    toggleEmoticonDropdown(jQuery(this));
                }
            });
            container.on('click.questionnaire', '.questions .choose-emoticon', function(event) {
                event.stopPropagation();
                changeEmoticon(jQuery(this));
            });

            /*----------  toggle more options dropdown ----------*/
            container.on('click.questionnaire', '.questions .action.more', function(event) {
                event.stopPropagation();
                if (event.target === event.currentTarget) {
                    var element = jQuery(this);
                    element.addClass('active');
                    element.find('.more-actions').toggleClass('hide');
                }
            });

            /*----------  delete question ----------*/
            container.on('click.questionnaire', '.questions .delete-question', function(event) {
                if(options.page == 'clone') {
                    jQuery('#clone_warning').trigger('click', true);
                } else {
                    jQuery('#csat-form').data('changed', true);
                    event.stopPropagation();
                    var question = jQuery(this).closest('.card'),
                        questionType = csatInput(question, 'type').val(),
                        question_id = csatInput(question, 'id').val();
                    if (question_id != null && config.data && (config.data.csat_link_question == question_id ||
                        (jQuery('input[name=survey_link_content]:checked').val() === 'csat_link_question' && jQuery('#csat_link_question').val() == question_id))) {
                        jQuery('#csat-form').data('changed', false);
                        ItilUtil.showToastr(I18n.t("js_translations.survey.widget_qn_delete_body"),'error');
                        return;
                    }
                    if (questionType) {
                        var currentPosition = csatInput(question, 'position').val(),
                            nextQuestions = question.nextAll('.card:not(.add, .thankyou, .hide)');
                        if (nextQuestions.length) updateQuestionPositions(+currentPosition, nextQuestions);
                    } else {
                        // hanlde - removing thankyou question
                        container.find('.ques-types li.divider, .ques-types li:last-child').show();
                    }
                    csatInput(question, 'deleted').val(true);
                    if(csatInput(question, 'id').val()) {
                        question.addClass('hide');
                    } else {
                        question.remove();
                    }
                    container.find('.questionnaire-wrapper').removeClass('has-config');
                    handleMaxQuestionnaire('question');
                }

            });

            /*----------  clone question ----------*/
            container.on('click.questionnaire', '.questions .clone-question', function(event) {
                jQuery('#csat-form').data('changed', true);

                jQuery(this).closest('.action').removeClass('active');
                container.find('.csat-dropdown').addClass('hide');
                
                var question = jQuery(this).closest('.card');
                var clonedQuestion = question.clone().insertAfter(question);

                csatInput(clonedQuestion, 'id').remove();
                csatInput(clonedQuestion, 'choiceId').remove();

                if (clonedQuestion.hasClass('limited-operation')) {
                    clonedQuestion.find('.reverse-choices, .delete-question, .add-choice, .remove-choice').removeClass('hide');
                    clonedQuestion.find('.change-emoticon-disabled').addClass('change-emoticon').removeClass('disabled change-emoticon-disabled');
                    clonedQuestion.removeClass('limited-operation');
                }
                
                var currentPosition = +(csatInput(question, 'position').val()),
                    nextQuestions = question.nextAll('.card:not(.add, .thankyou)');

                updateQuestionPositions(++currentPosition, nextQuestions);
                handleMaxQuestionnaire('question');

                var card = container.find('.questions .card').eq(currentPosition - 1);
                card.trigger('click');
                csatInput(card, 'question').focus();
            });

            /*----------  close - question settings ----------*/
            container.on('click.questionnaire', '.settings .close', function(event) {
                event.stopPropagation();
                container.find('.questionnaire-wrapper').removeClass('has-config');
                handleActiveQuestionMeta();
            });

            /*---------- settings - change ----------*/
            container.on('change.questionnaire', '.setting-input', function(event) {
                event.stopPropagation();
                var question = container.find('.questions .card.active');

                if (jQuery.isNumeric(this.value)) {
                    var element = jQuery(this);

                    // score value change
                    if (element.hasClass('score-value')) {
                        var option = +element.data('score-for-option');
                        csatInput(question.find('.choices .choice').eq(option), 'choiceRating').val(this.value);

                    // rating - choice style change
                    } else if (element.hasClass('choice-style')) {
                        var type = this.value,
                            config = options.questionCategories.rating,
                            exisingStyleClass = (question.data('question-style')),
                            newStyle;

                        config.questionTypes.each(function(questionType) {
                            if (questionType.type === +type) {
                                newStyle = questionType.style;
                            }
                        });

                        question.attr('data-question-style', newStyle);
                        csatInput(question, 'type').val(type);
                        question.find('.choices .csat-icon').removeClass(exisingStyleClass + 'grey').addClass(newStyle + 'grey');

                        var hasScore = (csatInput(question, 'score').val() || '') === 'true';
                        if (hasScore) {
                            setTimeout(function() {
                                updateQuestionSettings();
                            }, 100);
                        }
                    } else if (element.hasClass('choice-count')) {
                        var latestCount = +this.value,
                            choices = question.find('.choices .choice:visible'),
                            existingCount = choices.length,
                            setRating = function(choiceToUpdate) {
                                csatInput(choiceToUpdate, 'choiceRating').val(+(csatInput(choiceToUpdate.prev(), 'choiceRating').val() || 0) + 1);
                            };


                        csatInput(question, 'choiceCount').val(latestCount);

                        if (existingCount < latestCount) {
                            while(existingCount < latestCount) {
                                existingCount++;
                                var existingChoice = question.find('.choice.' + existingCount);
                                if (existingChoice.length) {
                                    csatInput(existingChoice, 'choiceDeleted').val(false);
                                    setRating(existingChoice);
                                    existingChoice.show();
                                } else {
                                    question.find('.choices').append(choices.last().clone());
                                    var latestChoice = question.find('.choice:visible').eq(existingCount - 1);
                                    csatInput(latestChoice, 'choiceOption').val(existingCount);
                                    setRating(latestChoice);
                                    csatInput(latestChoice, 'choiceId').remove();
                                    latestChoice.find('.score').html(existingCount);
                                }
                            }
                        } else {
                            while(existingCount > latestCount) {
                                existingCount--;
                                var existingChoice = jQuery(choices[existingCount]);
                                existingChoice.addClass(csatInput(existingChoice, 'choiceOption').val());
                                csatInput(existingChoice, 'choiceDeleted').val(true);
                                existingChoice.hide();
                            }
                        }

                        setTimeout(function() {
                            updateQuestionSettings();
                        }, 100);
                    }
                } else {
                    switch(this.value) {
                        // behavior
                        case 'multiplechoice':
                            csatInput(question, 'type').val(this.checked ? 2 : 1);
                            if(this.checked) {
                                container.find('.setting [value="emoticon"]').closest('label').hide();
                                if(container.find('.setting [value="emoticon"]').is(":checked")) {
                                    container.find('.setting [value="emoticon"]').prop('checked', false).trigger('change');
                                }
                                container.find('.setting [value="score"]').closest('label').hide();
                                if(container.find('.setting [value="score"]').is(":checked")) {
                                    container.find('.setting [value="score"]').prop('checked', false).trigger('change');
                                }
                            } else {
                                container.find('.setting [value="emoticon"]').closest('label').show();
                                container.find('.setting [value="score"]').closest('label').show();
                            }
                            
                            
                            break;
                        
                        case 'mandatory':
                            csatInput(question, 'mandatory').val(this.checked);
                            question.find('.asterisk').toggle();
                            break;
                        case 'emoticon':
                            var hasEmoticons = this.checked;
                            csatInput(question, 'emoticon').val(hasEmoticons);
                            question.find('.add-choice').toggleClass('push-left');
                            question.find('.choices .choice:visible').each(function(index, choice) {
                                if (hasEmoticons) {
                                    var emoticonPlaceholder = getMarkup('emoticon');
                                    csatInput(jQuery(choice), 'choiceOption').before(emoticonPlaceholder);
                                    
                                } else {
                                    jQuery(choice).find('.change-emoticon').remove();
                                }
                            });
                            break;

                        case 'score':
                            csatInput(question, 'score').val(this.checked);
                            if (this.checked) {
                                question.find('.choices .choice:visible').each(function(index, choice) {
                                    var ratingInputMarkup = '<input class="score-hidden required" type="hidden" name="survey_questions[][survey_question_choices][][rating]" data-value-type="number" value="' + index + '">';
                                    csatInput(jQuery(choice), 'choiceOption').after(ratingInputMarkup);
                                });

                                setTimeout(function() {
                                    updateQuestionSettings();
                                    container.find('.settings .scores .score-value').eq(0).focus();
                                }, 100);
                            } else {
                                container.find('.setting.score').remove();
                                csatInput(question.find('.choices'), 'choiceRating').remove();
                            }
                            break;

                        case 'attachimage':
                            if (this.checked) {
                                question.append(getMarkup('thanks-img'));
                            } else {
                                var removeAttachment = container.find('.remove-attachment');
                                if (removeAttachment.length) {
                                    removeAttachment.trigger('click', true);
                                } else {
                                    question.find('.thanks-img-container').remove();
                                }
                            }
                            break;

                        // question type
                        case 'choice':
                        case 'text':
                        case 'rating':
                            var category = question.data('question-category');
                            if (category !== this.value) {
                                changeQuestionType(question, this.value);
                            }
                            break;
                    }
                }
            });

            /*---------- thankyou image - change/upload/remove ----------*/
            container.on('change.questionnaire', '.thanks-img', function(event) {
                var element = jQuery(this),
                    file = this.files[0],
                    reader = new FileReader(),
                    thankyouImageContainer = container.find('.thanks-img-container');

                if (file.size > options.max.fileSize) {
                    element.after('<label for="thanks_img" class="error">' + I18n.t('js_translations.survey.questions_and_choices.thankyou_image_size_validation', { size: options.max.fileSizeInMB }) + '</label>');
                    return;
                }

                element.attr('disabled', true);
                thankyouImageContainer.find('label.error').remove();

                reader.addEventListener('load', function () {
                    var loader = thankyouImageContainer.find('.thanks-img-loader'),
                        imgInput = thankyouImageContainer.find('.thanks-img-label'),
                        preview = thankyouImageContainer.find('.preview');
                        fileLastModifiedAt = ItilUtil.getLastFileModifiedTime(file.lastModified);
                    loader.addClass('processing');
                    imgInput.hide();
                    preview.hide();
                    privateApiAjax({
                        type: 'POST',
                        url: API_V2_PATH + '/attachments',
                        contentType: 'application/json',
                        data: ItilUtil.protoJSONStringify({
                            'content'                : reader.result,
                            'content_updated_at'     : fileLastModifiedAt,
                            'content_file_name'      : file.name,
                            'content_file_size'      : file.size,
                            'content_content_type'   : file.type
                        }),
                        success: function(data) {
                            preview.html(getMarkup('thanks-img-preview', data)).show();
                        }, error: function(err) {
                            imgInput.show();
                            handleErrorMessages(err);
                        }, complete: function(data) {
                            element.attr('disabled', false);
                            loader.removeClass('processing');
                        }
                    });
                }, false);

                if (file) reader.readAsDataURL(file);
            });

            container.on('click.questionnaire', '.remove-attachment', function(event, removeInput) {
                event.stopPropagation();
                var attachmentId = jQuery(this).data('id');
                var preview = container.find('.thanks-img-container .preview'),
                    loader = container.find('.thanks-img-loader');

                preview.hide();
                loader.addClass('processing deleting');

                privateApiAjax({
                    type: 'DELETE',
                    url: API_V2_PATH + '/attachments/' + attachmentId,
                    contentType: 'application/json',
                    success: function(data) {
                        container.find('.thanks-img-container').remove();
                        if (!removeInput) {
                            container.find('.questions .card.thankyou').append(getMarkup('thanks-img'));
                        }
                    }, error: function(err) {
                        handleErrorMessages(err);
                        if (preview) {
                            // to reset attachimage settings
                            preview.trigger('click');
                        }
                    }, complete: function(data) {
                        preview.show();
                        loader.removeClass('processing deleting');
                    }
                });
            });

            container.on('change.questionnaire', 'input', function(event) {
                jQuery("#csat-form").data("changed",true);
            });

            /*----------  outerclick handle  ----------*/
            jQuery(document).mouseup(function(event) {
                // remove active question class
                var questionCard = container.find('.card');
                if (!(questionCard.is(event.target) || jQuery('[class^="select2-"]')) && questionCard.has(event.target).length === 0) {
                    container.find('.questions .card.active').removeClass('active');
                    container.find('.questionnaire-wrapper').removeClass('has-config');
                }

                // hide dropdown
                var element = jQuery(event.target);
                if (!(element.hasClass('csat-dropdown-container') || element.hasClass('csat-dropdown') || element.closest('.csat-dropdown').length)) {
                    container.find('.action.csat-dropdown-container').removeClass('active');
                    container.find('.csat-dropdown').addClass('hide');
                }
            });
            
            /*----------  ENTER keypress handle  ----------*/
            container.on('keydown.questionnaire', '.add-choice-trigger', function(event) {
                var input = $(this),
                    addChoiceBtn = input.closest('.card').find('.add-choice');
                if(event.keyCode == keys.ENTER && addChoiceBtn.is(":visible")) {
                    event.preventDefault();
                    addChoiceBtn.trigger('click');
                }
            });

            /*----------  rules  ----------*/
            if(options.readOnly) return;

            jQuery(document).off('click.surveyConfig', '.add-rule');
            jQuery(document).on('click.surveyConfig', '.add-rule', function(e) {
                formRulesWidget(false);
                e.stopImmediatePropagation();
            });

            jQuery(document).on('click.surveyConfig', '.condition-widget .add-filter-row', function() {
                jQuery(this).hide();
            });

            jQuery(document).on('cf.remove', '.condition-widget', function(e) {
                jQuery(this).find('.add-filter-row').show();
            });

            // hide condition-question @ action block
            jQuery(document).on('cf.change', '.condition-widget', function(e, condition) {
                if (condition.type === 'name') {
                    var ruleBlock = jQuery(this).closest('.rules_block');
                    
                    ruleBlock.attr('data-question', condition.name)
                    ruleBlock.find('style').replaceWith('<style>.rules_block[data-question="' + condition.name + '"] .rules_action [name="' + condition.name + '"]{ display: none; }</style>');
                    ruleBlock.find('.filter-selected[value="' + condition.name + '"]').remove();
                }
            });
        }

        /*----------  Methods  ----------*/

        function init() {
            var wrapper = templates['wrapper']({data: options});

            container.append(wrapper);
            container.off('.questionnaire');
            attachEvents();
        }

        function derivePosition(type, question) {
            if (type === 'question') {
                return container.find('.questions .card:not(.add):not(.thankyou):not(.hide)').length + 1;
            } else if (type === 'choice') {
                return question.find('.choices .choice:visible').length + 1;
            }
        }

        function updateQuestionPositions(currentPosition, nextQuestions) {
            nextQuestions.each(function(index, question) {
                var position = currentPosition + index;
                    question = jQuery(question);
                    
                csatInput(question, 'position').val(position);
                question.find('.position-text').text(position + '.');
            });
        }

        function updateChoicePositions(currentPosition, nextChoices) {
            nextChoices.each(function(index, choice) {
                csatInput(jQuery(choice), 'choicePosition').val(currentPosition + index);
            });
        }

        function getMarkup(markupType, meta, question, existingPosition) {
            var markup = '';

            switch(markupType) {
                case 'question':
                    markup += templates['question']({
                                    category: meta,
                                    type: question,
                                    position: existingPosition || derivePosition('question'),
                                    meta: options.questionCategories[meta],
                                    operations: options.questionOperations,
                                    readOnly: options.readOnly
                                });
                    break;

                case 'initiate-answer':
                    markup += '<div class="choices">';
                    switch(meta) {
                        case 'choice':
                            markup += '<a href="javascript:void(0)" class="add-choice"><span class="hyphen">-</span> ' + translations.addChoice + '</a>'
                            break;

                        case 'text':
                            markup += '<textarea name="text" disabled></textarea>'
                            break;

                        case 'rating':
                            markup += getMarkup('rating-choices', meta, question, existingPosition)
                            break;
                    }
                    markup += '</div>';
                    break;

                case 'rating-choices':
                    var card, style;

                    if (existingPosition) {
                        card = container.find('.questions .card').eq(existingPosition - 1);
                    } else {
                        card = container.find('.questions .card.active');
                    }

                    options.questionCategories[meta].questionTypes.each(function(_question) {
                        if (_question.type === +question) {
                            style = _question.style;
                        }
                    });

                    card.attr('data-question-style', style);

                    markup += templates['rating_choices']({
                                    choices: _.range(1, +csatInput(card, 'choiceCount').val() + 1),
                                    style: style,
                                    hasScore: (csatInput(card, 'score').val() || '') === 'true',
                                    hasID: hasID && !settingsCardMeta.enabled
                                });
                    break;

                case 'emoticon':
                    markup += templates['emoticon']({emoticon: meta});
                    break;

                case 'score':
                    var choices = [],
                        style;

                    if (meta.category === 'rating') {
                        style = question.data('question-style');
                        question.find('.choices .choice:visible').each(function(index, choice) {
                            var count = index + 1;

                            choices.push({
                                rating: csatInput(jQuery(choice), 'choiceRating').val(),
                                option: count,
                                counts: _.range(count)
                            });
                        });
                    } else {
                        question.find('.choices .choice:visible').each(function(index, choice) {
                            var choice = jQuery(choice);

                            choices.push({
                                rating: csatInput(choice, 'choiceRating').val() || '',
                                option: csatInput(choice, 'choiceOption').val() || ''
                            });
                        });
                    }

                    markup += templates['score']({
                                    choices: choices,
                                    position: meta.position,
                                    style: style,
                                    min: options.min.score,
                                    max: options.max.score
                                });
                    break;

                case 'behavior':
                    var behaviors = [];

                    meta.settings.behavior.each(function(behavior) {
                        behaviors.push({
                            label: translations.behaviorTexts[behavior],
                            value: behavior,
                            state: getBehaviourCheckedState(behavior, meta, question)
                        });
                    });

                    markup += templates['behavior']({
                                    behaviors: behaviors
                                });

                    break;

                case 'thanks-img':
                    markup += templates['thanks_img']({ size: options.max.fileSizeInMB });
                    break;

                case 'thanks-img-preview':
                    container.find('.thanks-img-label').hide();
                    csatInput(container, 'thanksImg').val(meta.id);
                    meta.size = fileSize(meta.size);

                    markup += templates['thanks_img_preview']({
                        file: meta
                    });
                    break;
            }   

            return markup;
        }

        function handleActiveQuestionMeta(currentCard) {
            var activeCard = container.find('.questions .card.active');
            if (activeCard) activeCard.removeClass('active');
            if (currentCard) {
                currentCard.addClass('active');
                container.find('.questionnaire-wrapper').addClass('has-config');
                updateQuestionSettings();
            }
        }

        function initiateAnswerBlock(category, type, position) {
            var activeCard;

            if (position) {
                activeCard = container.find('.questions .card').eq(position - 1);
            } else {
                activeCard = container.find('.questions .card.active');
                if (category !== 'text') {
                    csatInput(activeCard, 'score').val(true);
                }
            }

            var answerBlock = getMarkup('initiate-answer', category, type, position);
            activeCard.find('.card-header').after(answerBlock);

            if (category === 'choice' && !position) {
                var addChoiceBtn = activeCard.find('.add-choice');

                for(var count = 1; count <= options.min.choice; count++) {
                 addChoiceBtn.trigger('click');
                }
                csatInput(activeCard, 'question').focus();
            }
        }

        function focusInput(type, question) {
            if (type === 'question') {
                container.find('.questions .card.active .card-header input').focus();
            } else if (type === 'choice') {
                question.find('.choice').last().find('input').focus();
            }
        }

        function handleMaxQuestionnaire(type, element, question) {
            if (type === 'question') {
                var count = container.find('.questions .card:not(.add):not(.thankyou):not(.hide)').length,
                    addQuestionEl = container.find('.questions .card.add'),
                    hasThankyouMessage = container.find('.questions .card.thankyou').length;

                if (count >= options.max[type]) {
                    container.find('.questions .clone-question').hide();
                    if (!hasThankyouMessage) {
                        if (!addQuestionEl.is(":visible")) {
                            addQuestionEl.show();
                        }
                        container.find('.questions .card .ques-types li:not(:last-child)').hide();
                    } else {
                        container.find('.questions .card.add').hide();
                    }
                } else {
                    container.find('.questions .clone-question').show();
                    if (!addQuestionEl.is(":visible")) {
                        addQuestionEl.show();
                    }
                    if (!addQuestionEl.find('.ques-types li:first-child').is(":visible")) {
                        addQuestionEl.find('.ques-types li').show();
                    }
                    if (hasThankyouMessage) {
                        container.find('.ques-types li.divider, .ques-types li:last-child').hide();
                    }
                }
            } else if (type === 'choice') {
                var count = csatInput(question.find('.choice').last(), 'choicePosition').val();
                if (count >= options.max[type]) {
                    element.hide();
                } else if (!element.is(":visible")) {
                    element.show();
                }
            }
        }

        function addQuestion(question, type, category, position) {
            var markup,
                type = type || question.data('question-type'),
                category = category || question.data('question-category');

            if (type === 'thankyou') {
                markup = templates['question']({
                                category: type,
                                operations: options.questionOperations
                            });
                container.find('.ques-types li.divider, .ques-types li:last-child').hide();
            } else {
                markup = getMarkup('question', category, type);
                setTimeout(function() {
                   initiateAnswerBlock(category, type, position); 
                });
            }

            handleActiveQuestionMeta();
            setTimeout(function() {
                !position && updateQuestionSettings();
            });
            var thankyouQuestion = container.find('.questions .card.thankyou');
            if (thankyouQuestion.length) {
                thankyouQuestion.before(markup)
            } else {
                container.find('.questions .card.add').before(markup)
            }

            if (!position) {
                focusInput('question');
                handleMaxQuestionnaire('question');
            }

            container.find('.questionnaire-wrapper').addClass('has-config');
        }

        function changeQuestionType(question, category) {
            var position = csatInput(question, 'position').val(),
                type =  options.questionCategories[category].questionTypes[0].type,
                markup = getMarkup('question', category, type, position);

            question.replaceWith(markup);
            initiateAnswerBlock(category, type);
            focusInput('question');
            updateQuestionSettings();
        }

        function addChoice(element) {
            var question = element.closest('.card'),
                hasScore = (csatInput(question, 'score').val() || '') === 'true',
                lastChoice = csatInput(question.find('.choices'), 'choiceRating').last(),
                choice = templates['choice']({
                                position: derivePosition('choice', question),
                                hasEmoticon: (csatInput(question, 'emoticon').val() || '') === 'true',
                                hasScore: hasScore,
                                score: hasScore ? (lastChoice.length ? (+(lastChoice.val() || 0) + 1) : 0) : null,
                                hasID: hasID && !settingsCardMeta.enabled
                            });

            element.before(choice);
            focusInput('choice', question);
            handleMaxQuestionnaire('choice', element, question);
        }

        function removeChoice(element) {
            var choice = element.closest('.choice'),
                question = choice.closest('.card')
                currentPosition = csatInput(choice, 'choicePosition').val(),
                nextChoices = choice.nextAll('.choice');

            if (nextChoices.length) updateChoicePositions(+currentPosition, nextChoices);
            csatInput(choice, 'choiceDeleted').val(true);
            choice.addClass('deleted');

            //handling soft delete if choice already present in db
            if(csatInput(choice, 'choiceId').val()) {
                choice.hide();
            } else {
                choice.remove(); 
            }
            handleMaxQuestionnaire('choice', question.find('.add-choice'), question);
        }

        function reverseChoices(element) {
            var question = element.closest('.card'),
                choicesContainer = question.find('.choices'),
                choices = choicesContainer.find('.choice');

            if (choices.length > 1) {
                choicesContainer.prepend(choices.get().reverse());
                updateChoicePositions(1, choicesContainer.find('.choice'));
            }
        }

        function toggleEmoticonDropdown(element) {
            container.find('.emoticon-type:visible').addClass('hide');
            var emoticonTypeDropdown = element.find('.emoticon-type');
            if(emoticonTypeDropdown.length) {
                emoticonTypeDropdown.toggleClass('hide');
                return;
            }
            element.append(emoticonDropdownMarkup);
        }

        function changeEmoticon(element) {
            var code = element.data('emoticon-code'),
                update = getMarkup('emoticon', code);

            element.closest('.change-emoticon').replaceWith(update);
        }

        function updateQuestionSettings() {
            if (!settingsCardMeta.enabled) return;
            var question = container.find('.questions .card.active'),
                category = question.data('question-category'),
                meta = options[category] || options.questionCategories[category],
                type = csatInput(question, 'type').val(),
                position = csatInput(question, 'position').val(),
                // setting blocks
                header, questionType, choiceStyle, choiceCount, behavior, score;

            if (!meta) return;

            // header block
            meta = $.extend(meta, { 
                category: category,
                type: type,
                position: position
            });
            header = templates['setting_header']({
                            category: category,
                            icon: (category === 'rating' ? meta.questionTypes[0].style : category),
                            position: position
                        });

            // setting - question type
            if (meta.settings['question-type']) {
                questionType = templates['setting_select']({
                                    name: 'question-type',
                                    translation: 'question_type',
                                    types: options.questionCategories,
                                    type: category
                                });
            }

            // setting - choice style
            if (meta.settings['choice-style']) {
                choiceStyle = templates['setting_select']({
                                    name: 'choice-style',
                                    translation: 'choice_style',
                                    styles: meta.questionTypes,
                                    type: +type
                                });
            }

            // setting - choice count
            if (meta.settings['choice-count']) {
                choiceCount = templates['setting_select']({
                                    name: 'choice-count',
                                    translation: 'choice_count',
                                    counts: meta.choiceCounts,
                                    count: +csatInput(container.find('.questions .card.active'), 'choiceCount').val()
                                });
            }

            // setting - behavior
            behavior = getMarkup('behavior', meta, question);

            // setting - score
            var hasScore = csatInput(question, 'score').val();
            if (hasScore === 'true') {
                score = getMarkup('score', meta, question);
            }

            if (settingsCardMeta.position === position && settingsCardMeta.type === type) {
                /*----------  block level update to retain scroll & position  ----------*/
                
                // choice-style
                if (choiceStyle) {
                    container.find('#choice-style').closest('.setting').replaceWith(choiceStyle)
                }

                // choice-style
                if (choiceCount) {
                    container.find('#choice-count').closest('.setting').replaceWith(choiceCount)
                }

                // behavior
                if (behavior) {
                    container.find('.setting.behavior').replaceWith(behavior)
                }

                // score
                if (score) {
                    var scoreContainer = container.find('.setting.score');
                    if (scoreContainer.length) {
                        scoreContainer.replaceWith(score);
                    } else {
                        container.find('.setting.behavior').after(score);
                    }
                }
                
            } else {
                container.find('.settings').html('<div class="card ' + meta.category + ' active">'
                                        +header
                                        +(questionType || '')
                                        +(choiceStyle || '')
                                        +(choiceCount || '')
                                        +behavior
                                        +(score || '')
                                    +'</div>');
            }

            settingsCardMeta.position = position;
            settingsCardMeta.type = type;

            // setting - select2 init
            container.find("#question-type, #choice-style").select2(selectConfig);
            container.find("#choice-count").select2({minimumResultsForSearch: -1});

            if (container.find('.setting [value="multiplechoice"]').is(":checked")) {
                container.find('.setting [value="emoticon"]').closest('label').hide();
                container.find('.setting [value="score"]').closest('label').hide();
            }

            if (csatInput(question, 'id').val() && (options.postResponse || options.data.migrated_survey)) {
                container.find('[value="score"], .select2-container, .score-value, [value="emoticon"], [value="multiplechoice"]').attr('disabled', true);
                container.find("#question-type, #choice-style, #choice-count").prop("disabled", true);
            }
        }

        function getBehaviourCheckedState(option, meta, question) {
            var state = '',
                setChecked = function(condition) {
                    if (condition) state = 'checked';
                };

            switch(option) {
                case 'multiplechoice':
                    setChecked(+meta.type === 2);
                    break;
                case 'mandatory':
                    var mandatory = csatInput(question, 'mandatory').val();
                    setChecked(mandatory && mandatory === 'true');
                    break;
                case 'score':
                    var hasScore = csatInput(question, 'score').val();
                    setChecked(hasScore === 'true');
                    break;
                case 'emoticon':
                    var hasEmoticon = csatInput(question, 'emoticon').val();
                    setChecked(hasEmoticon === 'true');
                    break;
                case 'attachimage':
                    setChecked(csatInput(question, 'thanksImg').length);
                    break;
            }

            return state;
        }

        function fileSize(size) {
            var unit = 'kb',
                unitSize = size / 1024;
            if (unitSize > 999) {
                unit = 'mb';
                unitSize /= 1024;
            }
            return parseFloat(unitSize).toFixed(1) + ' ' + translations[unit];
        }

        /*----------  set data  ----------*/
        function getCategory(type) {
            var category;
            $.each(options.questionCategories, function(_category, config) { 
                config.questionTypes.each(function(questionType) {
                    if (questionType.type == type) {
                        category = _category;
                    }
                });
            });
            return category;
        }

        function setData() {
            // populate Questions
            options.data.survey_questions.each(function(question, index) {
                var type = +question.question_type,
                    category = getCategory(type),
                    position = index + 1;

                addQuestion(question, type, category, position);

                var card = container.find('.questions .card').eq(position - 1);
                
                if (hasID) {
                    card.append('<input type="hidden" name="survey_questions[][id]" value="' + question.id + '" data-value-type="number">');
                }

                csatInput(card, 'type').val(type);
                csatInput(card, 'question').val(question.question);
                card.find('.question-text').find('.text').text(question.question);
                card.find('.view_question_id').val(question.id);
                csatInput(card, 'deleted').val(question.deleted);

                if (question.mandatory == true) {
                    csatInput(card, 'mandatory').val(true);
                    card.find('.asterisk').show();
                }

                if (question.score !== undefined) {
                    csatInput(card, 'score').val(question.score);
                }

                if (question.emoticon !== undefined) {
                    csatInput(card, 'emoticon').val(question.emoticon);
                }

                if (category === 'rating') {
                    csatInput(card, 'choiceCount').val(question.survey_question_choices.length);
                }
            });

            // populate Question Choices & thankyou message
            setTimeout(function() {
                options.data.survey_questions.each(function(question, index) {
                    var position = index + 1,
                        questionCard = container.find('.questions .card').eq(position - 1),
                        choices = question.survey_question_choices || [],
                        category = questionCard.data('question-category');

                    choices.each(function(choice, index) {
                        if (category === 'choice') {
                            questionCard.find('.add-choice').trigger('click');
                        }

                        setTimeout(function(choicePosition, question) {
                            var choiceEl = questionCard.find('.choices .choice').eq(choicePosition - 1);
                            
                            if (hasID) {
                                csatInput(choiceEl, 'choiceId').val(choice.id);
                            }

                            if (choice.emoticon !== undefined) {
                                var modified_emoticon = choice.emoticon,
                                    migration = options.questionCategories.choice.emoticon['migration'][question.survey_question_choices.length];
                                if (options.data.migrated_survey &&
                                    options.data.primary_question_id == question.id &&
                                    migration && choice.emoticon == migration.from) {
                                    modified_emoticon = migration.to;
                                }
                                choiceEl.find('.emoticon-placeholder').replaceWith('<span class="small_csat_' + modified_emoticon + ' w-16"></span>');
                                csatInput(choiceEl, 'choiceEmoticon').val(choice.emoticon);
                            }

                            if (choice.option !== undefined) {
                                csatInput(choiceEl, 'choiceOption').val(choice.option);
                            }

                            if (choice.position !== undefined) {
                                csatInput(choiceEl, 'choicePosition').val(choice.position);
                            }

                            if (choice.deleted !== undefined) {
                                csatInput(choiceEl, 'choiceDeleted').val(choice.deleted);
                            }

                            if (choice.rating !== undefined) {
                                csatInput(choiceEl, 'choiceRating').val(choice.rating);
                            }
                        }(index + 1, question));
                    });

                    // question limited operations - update
                    if (options.postResponse || options.data.migrated_survey) {
                        questionCard.find('.reverse-choices, .delete-question, .add-choice, .remove-choice').addClass('hide');
                        questionCard.find('.change-emoticon').addClass('disabled change-emoticon-disabled').removeClass('change-emoticon');
                        questionCard.addClass('limited-operation');
                    }
                });

                if (options.data.thanks_msg) {
                    addQuestion('question', 'thankyou', 'thankyou');
                    csatInput(container, 'thanksMsg').val(options.data.thanks_msg);
                    container.find('.questions .card.thankyou .question-text span').html(options.data.thanks_msg);

                    if (!options.readOnly && options.data.thanks_img) {
                        container.find('.questions .card.thankyou').append(getMarkup('thanks-img'));
                        container.find('.thanks-img-container .preview').html(getMarkup('thanks-img-preview', options.data.thanks_img_meta));
                    }
                }

                if(!options.readOnly && options.data.rule_data) {
                    options.data.rule_data.each(function(data){
                        formRulesWidget(data);
                    });
                }

                setTimeout(function() {
                    container.find('.questionnaire-wrapper').removeClass('has-config');
                    container.find('.card').removeClass('active');

                    if (options.readOnly) {
                        container.find('.questionnaire-wrapper').addClass('read-only');
                        container.find('.card.add, .setting-input, .actions, .add-choice, .remove-choice').remove();
                        container.find('input, textarea').addClass('setting-input');
                        container.find(':focus').trigger('blur');
                        jQuery('.questionnaire-preview').scrollTop(0);

                    } else {
                        container.find('.questions .card').removeClass('active');
                        settingsCardMeta.enabled = true;
                    }

                    jQuery('html, body').scrollTop(0);
                    jQuery(".csat-loader").hide();
                }, 100);
            }, 1500);
        }

        /*----------  rules ----------*/

        function formConditionWidget(rules_block, setData) {
            var condition_id = 'csat-rules-filter'.concat('_').concat(Math.floor(Math.random()*10000))
            rules_block.find('#csat-rules-filter').replaceWith('<div id='+condition_id+' class="condition-widget"></div>');
            rules_block.find('#'+condition_id).conditionFilter({
                'fieldsJSON': options.rule_source_data.question_data, 
                'add_new_label': I18n.t('js_translations.business_rules.add_condition'),
                'ops_list': {
                    'choicelist': ['is', 'is_not', 'includes', 'does_not_include', 'is_empty', 'is_not_empty'],
                    'no_value': ['is_empty', 'is_not_empty'],
                    'multiselect_choicelist': ['includes', 'does_not_include', 'is_empty', 'is_not_empty']
                },
                'no_value_ops_list': ['is_empty', 'is_not_empty'],
                'set_data': setData
            });
        }

        function formActionWidget(rules_block, setData) {
            var action_id = 'csat-rules-action'.concat('_').concat(Math.floor(Math.random()*10000))
            rules_block.find('#csat-rules-action').replaceWith('<div id='+action_id+' class="action-widget"></div>');
            rules_block.find('#'+action_id).conditionFilter({
              'fieldsJSON': options.rule_source_data.action_data,
              'field_type': 'no_operator',
              'set_data': setData,
              'add_new_label': I18n.t('js_translations.business_rules.add_action'),
            });
        }

        function formRulesWidget(rule_data) {
            var editConditionData = [];
            var editActionData =[];
            if (rule_data) {
                editConditionData = rule_data.condition;
                editActionData = rule_data.action;
            }
            jQuery('.rules_wrap').append(HBSUtils.getTemplate('csat/csat_rule_block'));
            var rules_block = jQuery('#csat-rules').find('.rules_block:last');
            rules_block.find('#condition_type').select2({ minimumResultsForSearch: -1 });
            formConditionWidget(rules_block, editConditionData);
            formActionWidget(rules_block, editActionData);
            if (!rule_data) {
                // open condition block if new add rule block - & scroll bottom
                jQuery('.rules_block:last-child .rules_condition .add-filter-row').trigger('click');
                jQuery('html, body').scrollTop(document.body.scrollHeight);
            } else if (editConditionData.length) {
                rules_block.find('.condition-widget .add-filter-row').hide()
            }     
        }

        /*----------  public utilities ----------*/
        return {
            applyQuestionPositions: function() {
                updateQuestionPositions(1, container.find('.questions .card:not(.add):not(.thankyou)'));
                updateQuestionSettings();
            },

            validate: function() {
                var form = container.closest('form'),
                    valid =  form.valid(),
                    questions = container.find('.questions .card:not(.add):not(.thankyou):not(.hide)'),
                    question, type, category, choices, choiceInput,
                    hasEmoticon, hasScore,
                    uniqueChoices, errorInput;

                questions.each(function() {
                    question = jQuery(this);
                    type = csatInput(question, 'type').val();
                    category = getCategory(+type);

                    if (category !== 'text') {
                        choices = question.find('.choices .choice:not(.deleted)');

                        // emoticon error check
                        hasEmoticon = (csatInput(question, 'emoticon').val() || '') === 'true';
                        if (hasEmoticon) {
                            var emoticonInput;
                            choices.each(function() {
                                emoticonInput = csatInput(jQuery(this), 'choiceEmoticon');
                                if (emoticonInput.hasClass('error')) {
                                    emoticonInput.closest('.change-emoticon').addClass('error');
                                }
                            });
                        }

                        // score error check
                        hasScore = (csatInput(question, 'score').val() || '') === 'true';
                        if (hasScore) {
                            var scoreInput;
                            choices.each(function(index, choice) {
                                choice = jQuery(choice);
                                scoreInput = csatInput(choice, 'choiceRating');

                                if (!scoreInput.val()) {
                                    question.trigger('click');
                                    setTimeout(function() {
                                        form.valid();
                                    });
                                    valid = false;
                                    return false;
                                }                                
                            });
                        }

                        // min choices count check
                        if (valid && choices.length < options.min.choice) {
                            question.find('.add-choice').trigger('click');
                            valid = false;
                            return false;
                        }

                        // choice uniqueness check
                        uniqueChoices = [];
                        choices.each(function() {
                            choiceInput = csatInput(jQuery(this), 'choiceOption');

                            if (_.include(uniqueChoices, choiceInput.val())) {
                                choiceInput.addClass('error');
                                valid = false;
                            } else {
                                uniqueChoices.push(choiceInput.val());
                            }
                        });
                    }
                });

                // min questions count check
                if (valid && questions.length < options.min.question) {
                    jQuery(".add-question").trigger('click');
                    return false;
                }
                if (!valid) {
                    // navigate to questionnaire tab
                    if (window.location.hash != '#questionnaire') {
                        jQuery('.tabs [data-target="#questionnaire"]').tab('show');
                    }
                    // focus error input (especially score input @ settings)
                    errorInput = jQuery('#questionnaire input.error');
                    if (errorInput.hasClass('score-hidden')) {
                        errorInput.closest('.card').trigger('click');
                        form.valid();
                        container.find('.settings .score-value.error').eq(0).focus();
                    } else {
                        container.find('input.error:visible').eq(0).focus();
                    }
                }
                return valid;
            }
        }
    }
}(jQuery));
