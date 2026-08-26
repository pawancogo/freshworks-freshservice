import Route from '@ember/routing/route';

export default class InsightsRoute extends Route {

    model(params, transition) {
        let language = transition.to.queryParams.language;
		return {language: language};
	}
}
