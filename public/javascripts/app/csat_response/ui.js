var CSAT_CONSTANTS = {
    RESPONSE_URL: API_V2_PATH + '/csat_response',
};
var csatResponseMethods = {
    getResponseData: function(id, surveyEnhanced, showScore){
        privateApiAjax({
            url: CSAT_CONSTANTS.RESPONSE_URL + '/' + id,
            type: 'GET',
            success: function (data) {
                var respPage = HBSUtils.getTemplate('csat_response/response_data'),
                    resultData;

                if (surveyEnhanced) {
                    resultData = respPage({
                        survey_enhanced: true,
                        response_time: data.survey_result.updated_at,
                        show_score: showScore,
                        score: data.survey_result.score
                    });

                    jQuery('#survey-enhanced-feedback .modal-body').append(resultData);
                    jQuery('#survey-enhanced-feedback .csat-response-wrapper')
                        .questionnaireResponse(
                            data.survey_result.survey,
                            true, // readOnly
                            data.survey_result.response_data,
                            true // timelineView
                        );

                } else {
                    resultData = respPage(data.survey_result);
                    jQuery('#resp-data').append(resultData);
                }
            }
        });
    }
};