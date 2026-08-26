/**
 *
 * CSAT v4 Questionnaire - Collect/View Response
 *
 */

(function ($){
    $.fn.questionnaireResponse = function(survey, readOnly, response, timelineView) {
        var questionCategories = {
                choice: {
                    questionTypes: [
                        {
                            type: 1,
                            multi_select: false
                        }, {
                            type: 2,
                            multi_select: true
                        }
                    ],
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
                    questionTypes: [
                        {
                            type: 3
                        }
                    ],
                    charLimit: 500,
                    rule: ['0', '-1'] // 0: not-answered, -1: answered
                },
                rating: {
                    questionTypes: [
                        {
                            type: 4,
                            style: 'star'
                        }
                    ]
                }
            },
            ruleCriteriaMap = {
                'not-answered': '0',
                'answered': '-1'
            },
            ruleTrace = {},
            container = $(this),
            form,
            total = 0,
            current = 0,
            templates = HBSUtils.getTemplates('csat/response/'),
            prevBtn, nextBtn, noResponse;

        /*----------  Init Questionnaire  ----------*/

        if (survey) init();

        /*----------  event handler  ----------*/

        function attachEvents() {
            container.on('click.questionnaireResponse', '.next', function(event) {
                event.preventDefault();
                if (!form.valid()) return;

                var question = container.find('.questionnaire .question').eq(current - 1);
                if (!question.hasClass('useless')) {
                    processRules((question.data('question-category') === 'text') && question.attr('id'));
                }
                updateProgressBar(question);

                if (current === 1) prevBtn.show();
                if (current < total) {
                    navigateQuestion(current, ++current, true);
                } else {
                    current++;
                    showSummary();
                }
            });

            container.on('click.questionnaireResponse', '.prev', function(event) {
                event.preventDefault();
                if (current > total) {
                    revertSummaryChanges();
                }
                if (current === 2) {
                    prevBtn.hide();
                    ruleTrace = {};
                }

                navigateQuestion(current--, current);
                processRules('revaluation');
                updateProgressBar();
            });

            container.on('focus.text-input input.text-input', 'textarea', function() {
                if (total === 1) {
                  submitBtn.prop('disabled', !this.value.trim().length);
                }
                var inputEl = jQuery(this),
                    inputLength = inputEl.val().length,
                    question = inputEl.closest('.question');

                question.find('.counter').text(questionCategories.text.charLimit - inputLength);
                if (inputLength) {
                    question.addClass('answered');
                } else {
                    question.removeClass('answered');
                }
            });

            // DOMPurify.sanitize on text-input change
            container.on('change.text-input', 'textarea', function() {
                var inputEl = jQuery(this),
                    inputValue = inputEl.val(),
                    purifiedValue = DOMPurify.sanitize(inputValue, {ALLOWED_TAGS: []});

                if (inputValue.length !== purifiedValue.length) {
                    inputEl.val(purifiedValue);
                };
            });

            container.on('click.questionnaireResponse', '.choice-input', function(event) {
                var inputEl = jQuery(this),
                    choice = inputEl.next('.choice'),
                    question = inputEl.closest('.question');
                
                if (inputEl.hasClass('rating')) {
                    question.addClass('answered');
                    choice.nextAll('.choice').removeClass('selected');
                    choice.addClass('selected');
                    choice.prevAll('.choice').addClass('selected');
                } else {
                    if (inputEl.is(':radio')) {
                        question.find('.choice').removeClass('selected');
                    }
                    if (this.checked) {
                        question.addClass('answered');
                        choice.addClass('selected');
                    } else {
                        if (!question.find('.choice-input:checked').length) {
                            question.removeClass('answered');
                        }
                        choice.removeClass('selected');
                    }
                }

                if (total === 1) {
                  submitBtn.prop('disabled', !this.checked);
                  return;
                }

                if (event.originalEvent !== undefined ) {
                    setTimeout(function(){
                        jQuery('.next').trigger('click');
                    },100);
                }
                processRules(inputEl.closest('.question').attr('id'));
            });

            $('.csat_survey_response_form').submit(function () {
              $('#submit-survey-btn').attr("disabled", true); 
            });

            // skip - default error placement
            form.validate({
                errorElement: 'label',
                errorPlacement: function(error, element) {
                    error.insertAfter(element.closest('.question').find('.question-text'));
                }
            });
        }

        /*----------  Methods  ----------*/

        function init(){
            var wrapper = templates['wrapper']({id: survey.id});
            container.html(wrapper);

            populateQuestionnaire();

            container.off('.questionnaireResponse');

            if (readOnly) {
                fillResponse();
                container.find('.questionnaire').addClass('summary read-only');
                container.find('.questionnaire .question:not(.answered)').remove();

                var answered = container.find('.questionnaire .question');
                answered.show();
                $.each(answered, function(questionIndex, question) {
                    jQuery(this).find('.question-index-value').html(++questionIndex);
                });
                
                container.find('.progress, .navigation, input').hide();
                if (timelineView) {
                    container.find('.questionnaire').addClass('timeline-view')
                } else {
                    answered.last().addClass('last-answered');
                }

                return;
            }
            form = container.closest('form');
            total = survey.survey_questions.length;
            current = 1;
            prevBtn = container.find('.navigation .prev');
            nextBtn = container.find('.navigation .next');
            submitBtn = container.find('.navigation .submit');
            noResponse = container.find('.questionnaire .no-response');
            if (total === 1) {
                nextBtn.hide();
                submitBtn.show();
            } else {
                ruleFormating();
            }
            navigateQuestion(0, current);
            attachEvents();
        }

        function initiateAnswerBlock(question, category) {
            var templateData = { question: question };
            switch(category) {
                case 'choice':
                    templateData['inputType'] = getChoiceInputType(question.question_type);
                    if (question.emoticon) {
                        templateData['emoticonClass'] = 'emoticon';
                        templateData['emoticonWidth'] = timelineView ? 16 : 24;
                    }
                    break;

                case 'text':
                    templateData['limit'] = questionCategories.text.charLimit;
                    break;

                case 'rating':
                    templateData['styleClass'] = getRatingStyle(question.question_type);
                    break;
            }

            container.find('#' + question.id + ' .question-text')
                .after(templates[category](templateData));
        }

        function getCategory(type) {
            var category;
            $.each(questionCategories, function(_category, config) {
                $.each(config.questionTypes, function(index, questionType) { 
                    if (questionType.type === type) {
                        category = _category;
                        return false;
                    }
                });
            });
            return category;
        }

        function getChoiceInputType(type) {
            var inputType = 'radio';
            $.each(questionCategories.choice.questionTypes, function(index, question) {
                if (question.type === type && question.multi_select) {
                    inputType = 'checkbox';
                }
            });
            return inputType;
        }

        function getRatingStyle(type) {
            var style;
            $.each(questionCategories.rating.questionTypes, function(index, question) {
                if (question.type === type) {
                    style = question.style;
                    return false;
                }
            });
            return style;
        }

        function navigateQuestion(active, next, forward) {
            container.find('.questionnaire .question').eq(active - 1).hide();
            if (next == total){
              nextBtn.text(I18n.t('js_translations.csat_response.proceed_to_summary'));
              nextBtn.addClass('summary-btn');
            } else if (nextBtn.hasClass('summary-btn')){
              nextBtn.removeClass('summary-btn');
              nextBtn.text(I18n.t('js_translations.csat_response.next'));
            }

            var nextQuestion = container.find('.questionnaire .question').eq(next - 1);
            if (nextQuestion.hasClass('useless')) {
                if (forward) {
                    if (current < total) {
                        nextBtn.trigger('click');
                    } else {
                        current++;
                        showSummary();
                    }
                } else {
                    prevBtn.trigger('click');
                }
            } else {
                nextQuestion.show();
            }
            var prevUseful = nextQuestion.prevAll('.question:not(.useless)').length;
            nextQuestion.find('.question-index-value').html(++prevUseful);
        }

        function updateProgressBar(question) {
            if (question) {
                question.addClass('completed');
            } else {
                container.find('.questionnaire .question').eq(current - 1).removeClass('completed');
            }

            var completed = container.find('.questionnaire .question.completed:not(.useless)').length,
                useful = container.find('.questionnaire .question:not(.useless)').length,
                percentage = (completed / useful) * 100;
            container.find('.progress .done').width(percentage + '%');
        }

        function populateQuestionnaire() {
            var category, questionMarkup, migration;
            $.each(survey.survey_questions, function(index, question) {
                category = getCategory(question.question_type);
                questionMarkup = templates['question']({
                                        question: question,
                                        category: category,
                                        readOnly: readOnly && !timelineView,
                                        timelineView: timelineView
                                    });

                container.find('.questionnaire').append(questionMarkup);

                migration = questionCategories.choice.emoticon['migration'][question.survey_question_choices.length];
                if (survey.migrated_survey &&
                    survey.primary_question_id == question.id && migration) {
                    $.each(question.survey_question_choices, function(index, choice) {
                        if(choice.emoticon == migration.from) {
                            choice.emoticon = migration.to; 
                        }
                    });
                }

                initiateAnswerBlock(question, category);
            });
        }

        function showSummary() {
            var answered = container.find('.questionnaire .question.answered:not(.useless)');
            $.each(answered, function(questionIndex, question) {
                jQuery(question).find('.question-index-value').html(++questionIndex);
            });
            answered.last().addClass('last-answered');

            container.find('.questionnaire').addClass('summary');
            container.find('.questionnaire .question').hide();
            container.find('.questionnaire .question.answered:not(.useless)').show();

            var textInputEl;
            $.each(container.find('.text-input'), function(index, textInput) {
                textInputEl = jQuery(this);
                var answerData = textInputEl.val().replace(/\n/g, "<br/>");
                textInputEl.closest('.question').find('.answer-text').html(answerData);
            });

            nextBtn.hide();
            prevBtn.text(I18n.t('js_translations.back'));
            container.find('.progress').hide();

            if (answered.length) {
                submitBtn.prop('disabled', false).show();
                noResponse.hide();
            } else {
                noResponse.show();
            }
        }

        function revertSummaryChanges() {
            noResponse.hide();
            container.find('.questionnaire').removeClass('summary');
            container.find('.questionnaire .question').hide().removeClass('last-answered');
            nextBtn.show();
            prevBtn.text(I18n.t('js_translations.csat_response.previous'));
            container.find('.progress').show();
            submitBtn.prop('disabled', true).hide();
        }

        function ruleFormating() {
            var ruleData = {};
            if (!survey.rules) survey['rules'] = {};
            $.each(survey.rules, function(choice, rule) {
                var ruleMeta = (''+choice).split('_');
                if (questionCategories.text.rule.indexOf(ruleMeta[1]) >= 0) {
                    ruleData[choice] = rule;
                    ruleData[choice]['question'] = ruleMeta[0];
                } else {
                    ruleData[ruleMeta[1]] = rule;
                    ruleData[ruleMeta[1]]['question'] = ruleMeta[0];
                }
            });
            survey.rules = ruleData;
        }

        function applyRule(rule, trace) {
            var uselessQuestion;

            $.each(rule.hide, function(index, quesId) {
                uselessQuestion = container.find('#' + quesId);
                
                uselessQuestion
                    .addClass('useless')
                    .find('.choice-input').prop('checked', false);

                uselessQuestion.find('.selected').removeClass('selected');
                uselessQuestion.find('.text-input').val('');
                if (trace) {
                    ruleTrace[current].hide.push(quesId);
                }
            });
            $.each(rule.show, function(index, quesId) {
                container.find('#' + quesId).removeClass('useless');
                if (trace) {
                    ruleTrace[current].show.push(quesId);
                }
            });
        }

        function processRules(revaluation) {
            var question = container.find('.questionnaire .question').eq(current - 1),
                category = question.data('question-category'),
                rule = {hide: [], show: [], question: null},
                ruleCriteria;

            if (revaluation) {
                // revaluate questionnaire using ruleTrace

                question.nextAll('.useless').removeClass('useless');

                for (var questionIndex = 1; questionIndex < current; questionIndex++) {
                    if (ruleTrace[questionIndex]) {
                        applyRule(ruleTrace[questionIndex]);
                    } 
                }

            }

            if (category === 'text') {
                ruleCriteria = question.find('.text-input').val().length ? 'answered' : 'not-answered';
            } else {
                var selected = question.find('.selected');
                if (category === 'rating') {
                    selected = selected.last();
                }

                // if selected choices then choice based rule
                if (selected.length) {
                    var matchingRule;
                    $.each(selected, function(index, choice) {
                        matchingRule = survey.rules[jQuery(choice).data('value')];
                        if (matchingRule) {
                            jQuery.merge(rule.hide, matchingRule.hide);
                            jQuery.merge(rule.show, matchingRule.show);
                            rule.question = matchingRule.question;
                        }
                    });
                    if (!rule.question) {
                        ruleCriteria = 'answered';
                    }
                } else {
                    ruleCriteria = 'not-answered';
                }
            }

            // criteria based rule (non selected choices; i.e., answered OR not-answered based)
            if (ruleCriteria) {
                var matchingRule = survey.rules[question.attr('id') + '_' + ruleCriteriaMap[ruleCriteria]];
                if (matchingRule) {
                    rule = matchingRule;
                }
            }

            ruleTrace[current] = {hide: [], show: []};
            applyRule(rule, 'trace');
        }

        function fillResponse() {
            var hanldeChoiceAnswer = function(inputEl) {
                inputEl.next('.choice').addClass('selected');
            };
            var questionIndex = 0;
            $.each(response, function(quesId, answer) {
                var question = container.find('#' + quesId),
                    category = question.data('question-category');

                switch(category) {
                    case 'text':
                        var answerData = DOMPurify.sanitize(answer).replace(/\n/g, "<br/>");
                        question.find('.answer-text').html(answerData);
                        break;
                    case 'rating':
                        var choice = question.find('.rating[value="' + answer + '"]').next('.choice');
                        choice.addClass('selected');
                        choice.prevAll('.choice').addClass('selected');
                        break;
                    case 'choice':
                        if (typeof answer !== 'object') {
                            question.find('.choice-input[value="' + answer + '"]').next('.choice').addClass('selected');
                        } else {
                            $.each(answer, function(index, _answer) {
                                var inputChoice = question.find('.choice-input[value="' + _answer + '"]').next('.choice');
                                inputChoice.addClass('selected')
                                if (index !== (answer.length - 1)) {
                                    inputChoice.addClass('has-next');
                                }
                            });
                        }
                        break;
                }
                question.addClass('answered');
            });
        }

        /*----------  public utilities ----------*/
        return {
            setRatingFromMail: function(rating) {
                var migration;
                $.each(survey.survey_questions, function(index, question) {
                    if (survey.primary_question_id == question.id) {
                        migration = questionCategories.choice.emoticon['migration'][question.survey_question_choices.length];
                        $.each(question.survey_question_choices, function(index, choice) {
                            // rating migration check
                            if(migration && rating == migration.from) {
                                rating = migration.to; 
                            }
                            // select rated
                            if(choice.emoticon == rating) {
                                jQuery('[value="'+ choice.id +'"]').prop('checked', true).trigger('change')
                            }
                        });
                    }
                });
            },
            prePopulateSelection: function(q_id, c_id) {
                jQuery('input:radio[name="questionnaire_data['+q_id+']"][value='+c_id+']')
                    .prop('checked', true).trigger('click');
            }
        }
    }
}(jQuery));
