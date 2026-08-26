(function ($) {
  $.fn.populateSurveyServWidget = function (ss_survey, transactionId, userId) {
    $LAB.script(ss_survey.cdn_domain);

    $('#survey-serv-details').on("click", ".ss-take-survey-btn", function () {
      window.SurveyWidget && window.SurveyWidget.init({
        type: "default",
        backdrop_enabled: false,
        delay: 0,
        include_unsubscribe: false,
        survey_id: ss_survey.survey_id,
        survey_collector_id: ss_survey.survey_collector_id,
        transaction_id: transactionId,
        force_take_survey: true,
        region: ss_survey.region,
        contact: {
          id: userId
        }
      });
    });
  }
}(jQuery));
