import Route from '@ember/routing/route';

import { inject as service } from '@ember/service';
import { loc } from '@ember/string';

import { GOALS, RECOMMENDED_FEATURES_URL } from 'freshservice/constants/recommended-features';

export default class RecommendedFeaturesRoute extends Route {
	@service fetch;

	queryParams = {
		goal: {
			refreshModel: true
		}
	};

	model(params) {
		const goal = params.goal || GOALS[0];
		return this.fetch.request(loc(RECOMMENDED_FEATURES_URL, goal))
			.then(response => response.feature_recommendation);
	}
}