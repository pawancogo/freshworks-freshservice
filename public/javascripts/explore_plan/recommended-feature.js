jQuery(function($){
    var featureName;
    var changeBanner = JSON.parse(localStorage.getItem("change_banner_continously"));
    function getMostRecommendedFeature() {
        var featureData, segment, agentBucket, percentage, usageValue, goal, $suggestionBanner, $featureInfo;
        privateApiAjax({
            url: API_V2_PATH + '/explore-plan/feature-recommendations/most-recommended',
            type: 'GET',
            dataType: 'json',
            success: function (data) {
                if(data.feature_recommendation && data.feature_recommendation.name) {
                    featureData = data.feature_recommendation;
                    featureName = featureData.name;
                    segment = featureData.segment.replace(/ /g,"_");
                    agentBucket = featureData.agent_bucket;
                    goal = featureData.goal;
                    if (changeBanner) {
                        updateFeatureBannerPreference(featureName, 'check_later', false);
                    }
                    if(featureName != 'business_rules') {
                        usageValue = featureData.percentile_benchmarks[PERCENTILE_BENCHMARKS[0]];
                        percentage = FEATURE_DETAILS[featureName]['percentage'][agentBucket][segment];
                    }
                    $suggestionBanner = $('#suggestion-banner');
                    $featureInfo = $suggestionBanner.find('.feature-info');
                    $suggestionBanner.find('.skip-feature-confirmation').text(I18n.t('js_translations.recommended_features.'+featureName+'.confirmation_message'));
                    $suggestionBanner.find('#other-features').html(I18n.t('js_translations.recommended_features.other_features', {'total_features': featureData.total_recommended_features}));
                    $suggestionBanner.find('#feature-cta').text(I18n.t('js_translations.recommended_features.'+featureName+'.feature_cta')).attr('href', FEATURE_DETAILS[featureName]['cta']);
                    $suggestionBanner.find('#other-features-cta').attr('href', '/a/admin/recommended-features?goal=' + goal + '&feature='+featureName);
                    switch(featureName) {
                        case 'workflows': {
                            // binary flag denotes the feature percentile_benchmarks has value 0 or 1 in the ranges
                            if(featureData.binary) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.workflows.banner_info_binary'));
                            } else if((segment == SEGMENTS[1] && agentBucket == AGENT_BUCKETS[0]) || (segment == SEGMENTS[2] && agentBucket == AGENT_BUCKETS[1])) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.workflows.banner_info_2', {'feature_value': usageValue, 'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            } else if((segment == SEGMENTS[3] && agentBucket == AGENT_BUCKETS[3]) || (segment == SEGMENTS[3] && agentBucket == AGENT_BUCKETS[4])) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.workflows.banner_info_3', {'feature_value': usageValue, 'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            } else {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.workflows.banner_info_1', {'feature_value': usageValue, 'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            }
                            break;
                        }
                        case 'canned_responses': {
                            if(featureData.binary) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.canned_responses.banner_info_binary'));
                            } else if(segment == SEGMENTS[0] && [AGENT_BUCKETS[0], AGENT_BUCKETS[1]].indexOf(agentBucket) != -1) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.canned_responses.banner_info_1', {'feature_value': usageValue, 'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            } else if((segment == SEGMENTS[1] && agentBucket == AGENT_BUCKETS[0]) || (segment == SEGMENTS[3] && [AGENT_BUCKETS[3], AGENT_BUCKETS[4]].indexOf(agentBucket) != -1)) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.canned_responses.banner_info_3', {'feature_value': usageValue, 'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            } else if((segment == SEGMENTS[1] && agentBucket == AGENT_BUCKETS[2]) || segment == SEGMENTS[2] && [AGENT_BUCKETS[1], AGENT_BUCKETS[3]].indexOf(agentBucket) != -1){
                                $featureInfo.html(I18n.t('js_translations.recommended_features.canned_responses.banner_info_4', {'feature_value': usageValue, 'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            } else {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.canned_responses.banner_info_2', {'feature_value': usageValue, 'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            }
                            break;
                        }
                        case 'service_items': {
                            if(featureData.binary) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.service_items.banner_info_binary'));
                            } else if(segment == SEGMENTS[0] && [AGENT_BUCKETS[2], AGENT_BUCKETS[4]].indexOf(agentBucket) != -1) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.service_items.banner_info_2', {'feature_value': usageValue, 'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            } else if((segment == SEGMENTS[1] && [AGENT_BUCKETS[1], AGENT_BUCKETS[3]].indexOf(agentBucket) != -1) || (segment == SEGMENTS[2] && agentBucket == AGENT_BUCKETS[1]) || (segment == SEGMENTS[3] && agentBucket == AGENT_BUCKETS[2])) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.service_items.banner_info_3', {'feature_value': usageValue, 'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            } else if((segment == SEGMENTS[3] && [AGENT_BUCKETS[0], AGENT_BUCKETS[1], AGENT_BUCKETS[4]].indexOf(agentBucket) != -1) || (segment == SEGMENTS[2] && agentBucket == AGENT_BUCKETS[0])) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.service_items.banner_info_4', {'feature_value': usageValue}));
                            } else if(segment == SEGMENTS[3] && agentBucket == AGENT_BUCKETS[3]) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.service_items.banner_info_5', {'feature_value': usageValue, 'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            } else {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.service_items.banner_info_1', {'feature_value': usageValue, 'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            }
                            break;
                        }
                        case 'orchestration_apps_integrated': {
                            if((segment == SEGMENTS[1] && [AGENT_BUCKETS[0], AGENT_BUCKETS[1]].indexOf(agentBucket) != -1) || (segment == SEGMENTS[2] && agentBucket == AGENT_BUCKETS[0])) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.orchestration_apps_integrated.banner_info_2'));
                            } else if((segment == SEGMENTS[1] && agentBucket == AGENT_BUCKETS[2]) || (segment == SEGMENTS[3] && agentBucket == AGENT_BUCKETS[3])) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.orchestration_apps_integrated.banner_info_3', {'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            } else if((segment == SEGMENTS[3] && agentBucket == AGENT_BUCKETS[0])) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.orchestration_apps_integrated.banner_info_4', {'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            } else {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.orchestration_apps_integrated.banner_info_1', {'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            }
                            break;
                        }
                        case 'round_robin': {
                            if((segment == SEGMENTS[0] && agentBucket == AGENT_BUCKETS[1]) || (segment == SEGMENTS[1] && agentBucket == AGENT_BUCKETS[4]) || (segment == SEGMENTS[2] && agentBucket == AGENT_BUCKETS[4])) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.round_robin.banner_info_2', {'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            } else if(segment == SEGMENTS[1] && agentBucket == AGENT_BUCKETS[2]) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.round_robin.banner_info_3', {'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            } else {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.round_robin.banner_info_1', {'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            }
                            break;
                        }
                        case 'ticket_templates': {
                            if(featureData.binary) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.ticket_templates.banner_info_binary'));
                            } else if((segment == SEGMENTS[1] && [AGENT_BUCKETS[0],AGENT_BUCKETS[1]].indexOf(agentBucket) != -1) || ([SEGMENTS[2], SEGMENTS[3]].indexOf(segment) != -1 && agentBucket == AGENT_BUCKETS[0])) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.ticket_templates.banner_info_2', {'feature_value': usageValue}));
                            } else if((segment == SEGMENTS[1] && agentBucket == AGENT_BUCKETS[2]) || (segment == SEGMENTS[3] && agentBucket == AGENT_BUCKETS[3])) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.ticket_templates.banner_info_3', {'feature_value': usageValue, 'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            } else {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.ticket_templates.banner_info_1', {'feature_value': usageValue, 'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            }
                            break;
                        }
                        case 'scenario_automations': {
                            if(featureData.binary) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.scenario_automations.banner_info_binary'));
                            } else if(([SEGMENTS[0], SEGMENTS[1]].indexOf(segment) != -1 && [AGENT_BUCKETS[0], AGENT_BUCKETS[2]].indexOf(agentBucket) != -1) || (segment == SEGMENTS[2] && agentBucket == AGENT_BUCKETS[2]) || (segment == SEGMENTS[3] && agentBucket == AGENT_BUCKETS[3])) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.scenario_automations.banner_info_1', {'feature_value': usageValue, 'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            } else if(segment == SEGMENTS[1] && agentBucket == AGENT_BUCKETS[1]) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.scenario_automations.banner_info_3', {'feature_value': usageValue, 'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            } else {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.scenario_automations.banner_info_2', {'feature_value': usageValue, 'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            }
                            break;
                        }
                        case 'solution_articles': {
                            if(featureData.binary) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.solution_articles.banner_info_binary'));
                            } else if((segment == SEGMENTS[0] && agentBucket == AGENT_BUCKETS[1]) || segment == SEGMENTS[2] && [AGENT_BUCKETS[1], AGENT_BUCKETS[4]].indexOf(agentBucket) != -1) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.solution_articles.banner_info_2', {'feature_value': usageValue}));
                            } else if((segment == SEGMENTS[0] && agentBucket == AGENT_BUCKETS[2]) || (segment == SEGMENTS[1] && agentBucket == AGENT_BUCKETS[0])) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.solution_articles.banner_info_3', {'feature_value': usageValue, 'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            } else if(([SEGMENTS[0], SEGMENTS[3], SEGMENTS[1]].indexOf(segment) != -1 && agentBucket == AGENT_BUCKETS[4]) || (segment == SEGMENTS[2] && [AGENT_BUCKETS[0], AGENT_BUCKETS[2], AGENT_BUCKETS[3]].indexOf(agentBucket) != -1)) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.solution_articles.banner_info_4', {'feature_value': usageValue, 'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            } else if(segment == SEGMENTS[3] && [AGENT_BUCKETS[0],AGENT_BUCKETS[1]].indexOf(agentBucket) != -1) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.solution_articles.banner_info_5', {'feature_value': usageValue, 'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            } else {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.solution_articles.banner_info_1', {'feature_value': usageValue, 'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            }
                            break;
                        }
                        case 'employee_onboarding': {
                            if(segment == SEGMENTS[1] && [AGENT_BUCKETS[0],AGENT_BUCKETS[1]].indexOf(agentBucket) != -1) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.employee_onboarding.banner_info_2'));
                            } else if(([SEGMENTS[2], SEGMENTS[3]].indexOf(segment) != -1 && agentBucket == AGENT_BUCKETS[0]) || (segment == SEGMENTS[1] && agentBucket == AGENT_BUCKETS[2])) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.employee_onboarding.banner_info_3', {'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            } else if(segment == SEGMENTS[3] && agentBucket == AGENT_BUCKETS[3]) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.employee_onboarding.banner_info_4', {'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            } else {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.employee_onboarding.banner_info_1', {'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            }
                            break;
                        }
                        case 'response_suggestions': {
                            if(segment == SEGMENTS[1] && [AGENT_BUCKETS[2], AGENT_BUCKETS[3]].indexOf(agentBucket) != -1) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.response_suggestions.banner_info_2', {'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            } else if(segment == SEGMENTS[2] && [AGENT_BUCKETS[0], AGENT_BUCKETS[3]].indexOf(agentBucket) != -1) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.response_suggestions.banner_info_3', {'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            } else if(segment == SEGMENTS[3] && agentBucket == AGENT_BUCKETS[4]) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.response_suggestions.banner_info_4'));
                            } else {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.response_suggestions.banner_info_1', {'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            }
                            break;
                        }
                        case 'virtual_agent': {
                            if((segment == SEGMENTS[0] && agentBucket == AGENT_BUCKETS[2]) || (segment == SEGMENTS[2] && agentBucket == AGENT_BUCKETS[3])) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.virtual_agent.banner_info_2', {'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            } else if(segment == SEGMENTS[1] && agentBucket == AGENT_BUCKETS[3]) {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.virtual_agent.banner_info_3', {'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            } else {
                                $featureInfo.html(I18n.t('js_translations.recommended_features.virtual_agent.banner_info_1', {'feature_percentage': '<span class="usage-percentage">'+percentage+'</span>'}));
                            }
                            break;
                        }
                        case 'business_rules': {
                            $featureInfo.html(I18n.t('js_translations.recommended_features.business_rules.banner_info_1'));
                        }
                    }
                    // banner illustration logic
                    switch(featureData.goal) {
                        case 'enhance_end_user_experience':
                            $suggestionBanner.find('#enhance-user-exp').removeClass('hide');
                            $suggestionBanner.find('#improve-agent-productivity, #ticket-resolution').addClass('hide');
                            break;
                        case 'improve_agent_productivity':
                            $suggestionBanner.find('#improve-agent-productivity').removeClass('hide');
                            $suggestionBanner.find('#enhance-user-exp, #ticket-resolution').addClass('hide');
                            break;
                        case 'resolve_tickets_faster':
                            $suggestionBanner.find('#ticket-resolution').removeClass('hide');
                            $suggestionBanner.find('#enhance-user-exp, #improve-agent-productivity').addClass('hide');
                            break;
                    }
                    $suggestionBanner.removeClass('hide');
                    
                } else {
                    $('#suggestion-complete-banner').removeClass('hide');
                    localStorage.removeItem("change_banner_continously");
                }
            },
            error: function(err) {}
        });
    }
    
    getMostRecommendedFeature();
    
    var $mainContentAndSkipFeatureSection = $('.main-content, .skip-feature-confirm');
    $('#skip-recommendation, .back-to-main-content').on('click', function(){
        $mainContentAndSkipFeatureSection.toggleClass('hide');
    });
    
    $('#not-needed, #check-later').click(function(e){
        var type = $(this).attr('id') == 'not-needed' ? 'skipped' : 'check_later';
        updateFeatureBannerPreference(featureName, type, true);
    });
    function updateFeatureBannerPreference(featureName,type,getRecommended){
        privateApiAjax({
            url: API_V2_PATH + '/explore-plan/feature-recommendations/not-interested',
            type: 'POST',
            dataType: 'json',
            data: ItilUtil.jsonStringifyWrapper({ feature_name: featureName, type: type }),
            success: function () {
                if (getRecommended) {
                    getMostRecommendedFeature();
                    $mainContentAndSkipFeatureSection.toggleClass('hide');
                }
            }
        });
    }
});
