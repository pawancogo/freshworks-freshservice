import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from "@glimmer/tracking";

import { GOALS, SINGLE_USECASE_FETAURE, AGENT_BUCKETS, SEGMENTS, FEATURE_DETAILS, PERCENTILE_BENCHMARKS } from 'freshservice/constants/recommended-features';

export default class RecommendedFeaturesComponent extends Component {

	@service intl;

	@tracked activeTabIndex;

	get goal() {
		return this.args.goal || GOALS[0];
	}

	get features() {
		return this.args.features;
	}

	get selectedFeature() {
		return this.args.selectedFeature || this.featureNames[0];
	}

	get selectedFeatureDetails() {
		let selectedFeatureName = this.selectedFeature;
		this.activeTabIndex = 0;
		let featureDetails = this.getFeatureDetails(this.features[selectedFeatureName]);
		return featureDetails;
	}

	get featureNames() {
		return Object.keys(this.features);
	}

	getFeatureDetails(selectedFeature) {
		let featureUsageInfo;
		let usageValue;
		let featureName = selectedFeature.name;
		let featureConstant = FEATURE_DETAILS[featureName];
		let featureCta = featureConstant.cta;
		let tabBanners = featureConstant.tab_banners;
		let pointerPosition = 0;
		let hasBannerTabs = SINGLE_USECASE_FETAURE.includes(featureName);
		const segment = selectedFeature.segment.replace(/ /g,"_");
		const agentBucket = selectedFeature.agent_bucket;
		const percentage = featureConstant['percentage'][agentBucket][segment];
		const minPercentileValue = selectedFeature.percentile_benchmarks[PERCENTILE_BENCHMARKS[0]];
		const maxPercentileValue = selectedFeature.percentile_benchmarks[PERCENTILE_BENCHMARKS[1]];

        if(selectedFeature.current_value <= minPercentileValue) {
            pointerPosition = minPercentileValue > 0 ? (105 / minPercentileValue) * selectedFeature.current_value : 0;
        } else {
            pointerPosition = (selectedFeature.current_value > maxPercentileValue) ? 214 : ((105 / (maxPercentileValue - minPercentileValue)) * (selectedFeature.current_value - minPercentileValue)) + 110;
        }

		if(!selectedFeature.binary) {
			usageValue = selectedFeature.current_value > maxPercentileValue ? `${maxPercentileValue}+` : selectedFeature.current_value;
		}

		switch(featureName) {
			case 'workflows': {
				if (selectedFeature.binary) {
					featureUsageInfo = this.intl.t('fs.recommended_features.workflows.usage_info.banner_info_binary');
				} else if((segment == SEGMENTS[1] && agentBucket == AGENT_BUCKETS[0]) || (segment == SEGMENTS[2] && agentBucket == AGENT_BUCKETS[1])) {
					featureUsageInfo = this.intl.t('fs.recommended_features.workflows.usage_info.banner_info_2', {'feature_value': minPercentileValue, 'feature_percentage': `<span>${percentage}</span>`});
				} else if((segment == SEGMENTS[3] && agentBucket == AGENT_BUCKETS[3]) || (segment == SEGMENTS[3] && agentBucket == AGENT_BUCKETS[4])) {
					featureUsageInfo = this.intl.t('fs.recommended_features.workflows.usage_info.banner_info_3', {'feature_value': minPercentileValue, 'feature_percentage': `<span>${percentage}</span>`});
				} else {
					featureUsageInfo = this.intl.t('fs.recommended_features.workflows.usage_info.banner_info_1', {'feature_value': minPercentileValue, 'feature_percentage': `<span>${percentage}</span>`});
				}
				break;
			}
			case 'canned_responses': {
				if (selectedFeature.binary) {
					featureUsageInfo = this.intl.t('fs.recommended_features.canned_responses.usage_info.banner_info_binary');
				} else if(segment == SEGMENTS[0] && [AGENT_BUCKETS[0], AGENT_BUCKETS[1]].indexOf(agentBucket) != -1) {
					featureUsageInfo = this.intl.t('fs.recommended_features.canned_responses.usage_info.banner_info_1', {'feature_value': minPercentileValue, 'feature_percentage': `<span>${percentage}</span>`});
				} else if((segment == SEGMENTS[1] && agentBucket == AGENT_BUCKETS[0]) || (segment == SEGMENTS[3] && [AGENT_BUCKETS[3], AGENT_BUCKETS[4]].indexOf(agentBucket) != -1)) {
					featureUsageInfo = this.intl.t('fs.recommended_features.canned_responses.usage_info.banner_info_3', {'feature_value': minPercentileValue, 'feature_percentage': `<span>${percentage}</span>`});
				} else if((segment == SEGMENTS[1] && agentBucket == AGENT_BUCKETS[2]) || segment == SEGMENTS[2] && [AGENT_BUCKETS[1], AGENT_BUCKETS[3]].indexOf(agentBucket) != -1){
					featureUsageInfo = this.intl.t('fs.recommended_features.canned_responses.usage_info.banner_info_4', {'feature_value': minPercentileValue, 'feature_percentage': `<span>${percentage}</span>`});
				} else {
					featureUsageInfo = this.intl.t('fs.recommended_features.canned_responses.usage_info.banner_info_2', {'feature_value': minPercentileValue, 'feature_percentage': `<span>${percentage}</span>`});
				}
				break;
			}
			case 'service_items':{
				if (selectedFeature.binary) {
					featureUsageInfo = this.intl.t('fs.recommended_features.service_items.usage_info.banner_info_binary');
				} else if(segment == SEGMENTS[0] && [AGENT_BUCKETS[2], AGENT_BUCKETS[4]].indexOf(agentBucket) != -1) {
					featureUsageInfo = this.intl.t('fs.recommended_features.service_items.usage_info.banner_info_2', {'feature_value': minPercentileValue, 'feature_percentage': `<span>${percentage}</span>`});
				} else if((segment == SEGMENTS[1] && [AGENT_BUCKETS[1], AGENT_BUCKETS[3]].indexOf(agentBucket) != -1) || (segment == SEGMENTS[2] && agentBucket == AGENT_BUCKETS[1]) || (segment == SEGMENTS[3] && agentBucket == AGENT_BUCKETS[2])) {
					featureUsageInfo = this.intl.t('fs.recommended_features.service_items.usage_info.banner_info_3', {'feature_value': minPercentileValue, 'feature_percentage': `<span>${percentage}</span>`});
				} else if((segment == SEGMENTS[3] && [AGENT_BUCKETS[0], AGENT_BUCKETS[1], AGENT_BUCKETS[4]].indexOf(agentBucket) != -1) || (segment == SEGMENTS[2] && agentBucket == AGENT_BUCKETS[0])) {
					featureUsageInfo = this.intl.t('fs.recommended_features.service_items.usage_info.banner_info_4', {'feature_value': minPercentileValue});
				} else if(segment == SEGMENTS[3] && agentBucket == AGENT_BUCKETS[3]) {
					featureUsageInfo = this.intl.t('fs.recommended_features.service_items.usage_info.banner_info_5', {'feature_value': minPercentileValue, 'feature_percentage': `<span>${percentage}</span>`});
				} else {
					featureUsageInfo = this.intl.t('fs.recommended_features.service_items.usage_info.banner_info_1', {'feature_value': minPercentileValue, 'feature_percentage': `<span>${percentage}</span>`});
				}
				break;
			}
			case 'orchestration_apps_integrated':{
				if((segment == SEGMENTS[1] && [AGENT_BUCKETS[0], AGENT_BUCKETS[1]].indexOf(agentBucket) != -1) || (segment == SEGMENTS[2] && agentBucket == AGENT_BUCKETS[0])) {
					featureUsageInfo = this.intl.t('fs.recommended_features.orchestration_apps_integrated.usage_info.banner_info_2');
				} else if((segment == SEGMENTS[1] && agentBucket == AGENT_BUCKETS[2]) || (segment == SEGMENTS[3] && agentBucket == AGENT_BUCKETS[3])) {
					featureUsageInfo = this.intl.t('fs.recommended_features.orchestration_apps_integrated.usage_info.banner_info_3', {'feature_percentage': `<span>${percentage}</span>`});
				} else if((segment == SEGMENTS[3] && agentBucket == AGENT_BUCKETS[0])) {
					featureUsageInfo = this.intl.t('fs.recommended_features.orchestration_apps_integrated.usage_info.banner_info_4', {'feature_percentage': `<span>${percentage}</span>`});
				} else {
					featureUsageInfo = this.intl.t('fs.recommended_features.orchestration_apps_integrated.usage_info.banner_info_1', {'feature_percentage': `<span>${percentage}</span>`});
				}
				break;
			}
			case 'round_robin':{
				if((segment == SEGMENTS[0] && agentBucket == AGENT_BUCKETS[1]) || (segment == SEGMENTS[1] && agentBucket == AGENT_BUCKETS[4]) || (segment == SEGMENTS[2] && agentBucket == AGENT_BUCKETS[4])) {
					featureUsageInfo = this.intl.t('fs.recommended_features.round_robin.usage_info.banner_info_2', {'feature_percentage': `<span>${percentage}</span>`});
				} else if(segment == SEGMENTS[1] && agentBucket == AGENT_BUCKETS[2]) {
					featureUsageInfo = this.intl.t('fs.recommended_features.round_robin.usage_info.banner_info_3', {'feature_percentage': `<span>${percentage}</span>`});
				} else {
					featureUsageInfo = this.intl.t('fs.recommended_features.round_robin.usage_info.banner_info_1', {'feature_percentage': `<span>${percentage}</span>`});
				}
				break;
			}
			case 'ticket_templates':{
				if (selectedFeature.binary) {
					featureUsageInfo = this.intl.t('fs.recommended_features.ticket_templates.usage_info.banner_info_binary');
				} else if((segment == SEGMENTS[1] && [AGENT_BUCKETS[0],AGENT_BUCKETS[1]].indexOf(agentBucket) != -1) || ([SEGMENTS[2], SEGMENTS[3]].indexOf(segment) != -1 && agentBucket == AGENT_BUCKETS[0])) {
					featureUsageInfo = this.intl.t('fs.recommended_features.ticket_templates.usage_info.banner_info_2', {'feature_value': minPercentileValue});
				} else if((segment == SEGMENTS[1] && agentBucket == AGENT_BUCKETS[2]) || (segment == SEGMENTS[3] && agentBucket == AGENT_BUCKETS[3])) {
					featureUsageInfo = this.intl.t('fs.recommended_features.ticket_templates.usage_info.banner_info_3', {'feature_value': minPercentileValue, 'feature_percentage': `<span>${percentage}</span>`});
				} else {
					featureUsageInfo = this.intl.t('fs.recommended_features.ticket_templates.usage_info.banner_info_1', {'feature_value': minPercentileValue, 'feature_percentage': `<span>${percentage}</span>`});
				}
				break;
			}
			case 'scenario_automations':{
				if (selectedFeature.binary) {
					featureUsageInfo = this.intl.t('fs.recommended_features.scenario_automations.usage_info.banner_info_binary');
				} else if(([SEGMENTS[0], SEGMENTS[1]].indexOf(segment) != -1 && [AGENT_BUCKETS[0], AGENT_BUCKETS[2]].indexOf(agentBucket) != -1) || (segment == SEGMENTS[2] && agentBucket == AGENT_BUCKETS[2]) || (segment == SEGMENTS[3] && agentBucket == AGENT_BUCKETS[3])) {
					featureUsageInfo = this.intl.t('fs.recommended_features.scenario_automations.usage_info.banner_info_1', {'feature_value': minPercentileValue, 'feature_percentage': `<span>${percentage}</span>`});
				} else if(segment == SEGMENTS[1] && agentBucket == AGENT_BUCKETS[1]) {
					featureUsageInfo = this.intl.t('fs.recommended_features.scenario_automations.usage_info.banner_info_3', {'feature_value': minPercentileValue, 'feature_percentage': `<span>${percentage}</span>`});
				} else {
					featureUsageInfo = this.intl.t('fs.recommended_features.scenario_automations.usage_info.banner_info_2', {'feature_value': minPercentileValue, 'feature_percentage': `<span>${percentage}</span>`});
				}
				break;
			}
			case 'solution_articles':{
				if (selectedFeature.binary) {
					featureUsageInfo = this.intl.t('fs.recommended_features.solution_articles.usage_info.banner_info_binary');
				} else if((segment == SEGMENTS[0] && agentBucket == AGENT_BUCKETS[1]) || segment == SEGMENTS[2] && [AGENT_BUCKETS[1], AGENT_BUCKETS[4]].indexOf(agentBucket) != -1) {
					featureUsageInfo = this.intl.t('fs.recommended_features.solution_articles.usage_info.banner_info_2', {'feature_value': minPercentileValue});
				} else if((segment == SEGMENTS[0] && agentBucket == AGENT_BUCKETS[2]) || (segment == SEGMENTS[1] && agentBucket == AGENT_BUCKETS[0])) {
					featureUsageInfo = this.intl.t('fs.recommended_features.solution_articles.usage_info.banner_info_3', {'feature_value': minPercentileValue, 'feature_percentage': `<span>${percentage}</span>`});
				} else if(([SEGMENTS[0], SEGMENTS[3], SEGMENTS[1]].indexOf(segment) != -1 && agentBucket == AGENT_BUCKETS[4]) || (segment == SEGMENTS[2] && [AGENT_BUCKETS[0], AGENT_BUCKETS[2], AGENT_BUCKETS[3]].indexOf(agentBucket) != -1)) {
					featureUsageInfo = this.intl.t('fs.recommended_features.solution_articles.usage_info.banner_info_4', {'feature_value': minPercentileValue, 'feature_percentage': `<span>${percentage}</span>`});
				} else if(segment == SEGMENTS[3] && [AGENT_BUCKETS[0],AGENT_BUCKETS[1]].indexOf(agentBucket) != -1) {
					featureUsageInfo = this.intl.t('fs.recommended_features.solution_articles.usage_info.banner_info_5', {'feature_value': minPercentileValue, 'feature_percentage': `<span>${percentage}</span>`});
				} else {
					featureUsageInfo = this.intl.t('fs.recommended_features.solution_articles.usage_info.banner_info_1', {'feature_value': minPercentileValue, 'feature_percentage': `<span>${percentage}</span>`});
				}
				break;
			}
			case 'employee_onboarding':{
				if(segment == SEGMENTS[1] && [AGENT_BUCKETS[0],AGENT_BUCKETS[1]].indexOf(agentBucket) != -1) {
					featureUsageInfo = this.intl.t('fs.recommended_features.employee_onboarding.usage_info.banner_info_2');
				} else if(([SEGMENTS[2], SEGMENTS[3]].indexOf(segment) != -1 && agentBucket == AGENT_BUCKETS[0]) || (segment == SEGMENTS[1] && agentBucket == AGENT_BUCKETS[2])) {
					featureUsageInfo = this.intl.t('fs.recommended_features.employee_onboarding.usage_info.banner_info_3', {'feature_percentage': `<span>${percentage}</span>`});
				} else if(segment == SEGMENTS[3] && agentBucket == AGENT_BUCKETS[3]) {
					featureUsageInfo = this.intl.t('fs.recommended_features.employee_onboarding.usage_info.banner_info_4', {'feature_percentage': `<span>${percentage}</span>`});
				} else {
					featureUsageInfo = this.intl.t('fs.recommended_features.employee_onboarding.usage_info.banner_info_1', {'feature_percentage': `<span>${percentage}</span>`});
				}
				break;
			}
			case 'virtual_agent':{
				if((segment == SEGMENTS[0] && agentBucket == AGENT_BUCKETS[2]) || (segment == SEGMENTS[2] && agentBucket == AGENT_BUCKETS[3])) {
					featureUsageInfo = this.intl.t('fs.recommended_features.virtual_agent.usage_info.banner_info_2', {'feature_percentage': `<span>${percentage}</span>`});
				} else if(segment == SEGMENTS[1] && agentBucket == AGENT_BUCKETS[3]) {
					featureUsageInfo = this.intl.t('fs.recommended_features.virtual_agent.usage_info.banner_info_3', {'feature_percentage': `<span>${percentage}</span>`});
				} else {
					featureUsageInfo = this.intl.t('fs.recommended_features.virtual_agent.usage_info.banner_info_1', {'feature_percentage': `<span>${percentage}</span>`});
				}
				break;
			}
			case 'business_rules':{
				featureUsageInfo = this.intl.t('fs.recommended_features.business_rules.usage_info.banner_info_1');
				break;
			}
		}
		return {
			selectedFeature,
			featureCta,
			tabBanners,
			hasBannerTabs,
			featureUsageInfo,
			usageValue,
			pointerPosition
		}
	}

	@action
	setPopularUsecaseTabIndex(index) {
		this.activeTabIndex = index;
	}

}