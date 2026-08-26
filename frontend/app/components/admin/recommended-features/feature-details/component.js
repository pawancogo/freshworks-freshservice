import Component from "@glimmer/component";

import { action } from '@ember/object';

import { FEATURE_DETAILS } from "freshservice/constants/recommended-features";

export default class AdminRecommendedFeaturesFeatureDetailsComponent extends Component {

    featureDetailConstant = FEATURE_DETAILS;
    intitialPercentageBenchmark = 0;

    get selectedFeature() {
        return this.args.featureInfo.selectedFeature.name;
    }

    @action
    setActiveTab(index) {
        this.args.setPopularUsecaseTabIndex(index);
    }

}