import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { get } from '@ember/object';

export default Route.extend({
	currentAccount: service(),
	solutions: service(),
	queryParams: {
		page: { refreshModel: true }
	},

	beforeModel() {
		if(!get(this, 'currentAccount').hasFeature('solution_approvals')) {
			get(this, 'flashMessages').danger(get(this, 'intl').t('fs.errors.generic_error'));
			this.transitionTo('solutions.index.all_articles', 'all_articles');
		}
	},

	model(params, transition) {
		if(this.solutions.hasMultiLingual) {
			Object.assign(params, transition.to.queryParams);
			params = this.mergeParams(params);
		}
		return get(this, 'store').query('article', params);
	},

	mergeParams(params) {
		let serializedParams = {
			page: parseInt(params.page),
			filter: params.filter
		};
		if (params.language !== this.solutions.defaultLang) {
			serializedParams['language'] = params.language;
		}
		return serializedParams;
	}
});
