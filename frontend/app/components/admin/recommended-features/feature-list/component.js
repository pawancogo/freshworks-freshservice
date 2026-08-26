import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

import { FEATURE_ICON_MAPPING } from 'freshservice/constants/recommended-features';

// The number of features above which the expandable is shown
const minNoOfFeatureToBeShown = 3;
export default class FeaturListComponent extends Component {
	@service intl;

	@tracked isAllFeaturesShown = false;

	constructor() {
		super(...arguments);
		if (this.args.features.indexOf(this.args.selectedFeature) >= minNoOfFeatureToBeShown || this.args.features.length <= minNoOfFeatureToBeShown) {
			this.isAllFeaturesShown = true;
		}
	}

	get featureDetailList() {
		let featuresList = this.isAllFeaturesShown ? this.args.features : this.args.features.slice(0, minNoOfFeatureToBeShown);

		return featuresList.map(feature => {
			let translationNamespace = `fs.recommended_features.${feature}`;
			let featureTitle = this.intl.t(`${translationNamespace}.name`);
			let featureDesc = this.intl.t(`${translationNamespace}.feature_info`);
			let featureIcon = FEATURE_ICON_MAPPING[feature];
			return {
				feature,
				featureTitle,
				featureDesc,
				featureIcon
			}
		});
	}

	get remainingCount() {
		return this.args.features.length - minNoOfFeatureToBeShown;
	}

	@action
	showAllFeatures() {
		this.isAllFeaturesShown = true;
	}

	@action
	showOrHideExpandable() {
		this.isAllFeaturesShown = this.args.features.indexOf(this.args.selectedFeature) >= minNoOfFeatureToBeShown || this.args.features.length <= minNoOfFeatureToBeShown;
	}
}