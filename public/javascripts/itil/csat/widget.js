(function ($){
    $.fn.populateQuestionWidget = function(survey) {
        var questionCategories = { 1: "choice", 3: "text", 4: "rating"};
        var container = $(this);
        var templates = HBSUtils.getTemplates('csat/question_widget/');
        populateWidget();

        function populateWidget() {
            var question = survey.survey_questions.find(function (item, index){
                return item.id === parseInt(survey.csat_link_question);
            });
            if(question) {
                if (survey.migrated_survey && survey.primary_question_id === question.id) {
                    var choices = question.survey_question_choices;
                    var choiceLength = choices.length;
                    if(choiceLength === 2 || choiceLength === 3) {
                        $.each(choices, function(index, choice) {
                            if(choice.emoticon === 301) { choice.emoticon = 302; }
                        });
                    }
                }
                var wrapper = templates['wrapper']({q_id: question.id});
                container.html(wrapper);
                var category = questionCategories[question.question_type];
                var widget = templates[category]({question: question})
                container.find('.question_title').append(question.question);
                container.find('.widget_data').append(widget);
            } else {
                var wrapper = templates['wrapper'];
                container.html(wrapper);
                var widget = templates['survey_button']({name: survey.name, csat_link_text: "Take the survey"})
                container.find('.widget_data').append(widget);
            }
        }
    }
}(jQuery));
