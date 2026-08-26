import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import RSVP from 'rsvp';
import { resolveStatusFilter, applyStatusFilterParams } from 'freshservice/utils/modules/solution-article/article-filter-params';

export default class IndexRoute extends Route {
	@service solutions;
	@service flashMessages;

	queryParams = {
		dir: { refreshModel: true },
		sort_by: { refreshModel: true },
		page: { refreshModel: true },
		status: { refreshModel: true },
		review_status: { refreshModel: true },
		included_workspaces: { refreshModel: true },
		excluded_workspaces: { refreshModel: true }
	};

	model(params, transition) {
		if(this.solutions.hasMultiLingual) {
			Object.assign(params, transition.to.queryParams);
		}
		this.solutions.setCurrentRelationship(this.paramsFor.bind(this));

		const { filterApplied } = resolveStatusFilter(params);

		return RSVP.hash({
			articles             : this.store.query('article', this.mergeParams(params)),
			category             : this.store.findRecord('category', params.category_id),
			isStatusFilterApplied: filterApplied
		}).catch((e) => {

			if (e.errors && e.errors[0].status === '500') {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			} else {
				if (this.solutions.isDefaultLanguage)
					this.transitionTo('solutions.index.all_articles', 'all_articles');
				else
					this.transitionTo('solutions.index.all_articles', 'untranslated');
				this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
			}

		});
	}

	resetController(controller, isExiting) {
		if (isExiting) {
			controller.setProperties({
				status: null,
				review_status: null
			});
		}
	}

	mergeParams(params) {
		let serializedParams = {}
		delete params.folder_id;
		if(this.solutions.hasMultiLingual && params.language !== this.solutions.defaultLang) {
			serializedParams['language'] = params.language;
		}

		serializedParams['page'] = params.page || 1;
		serializedParams['category_id'] = params.category_id;
		if (params.sort_by) {
			serializedParams['sort_by'] = params.sort_by;
			serializedParams['dir'] = params.dir;
		}
		if(params.included_workspaces) {
			serializedParams['included_workspaces'] = params.included_workspaces;
		}

		if(params.excluded_workspaces) {
			serializedParams['excluded_workspaces'] = params.excluded_workspaces;
		}

		applyStatusFilterParams(serializedParams, params);

		return serializedParams;
	}

	setupController(controller) {
		super.setupController(...arguments);
		controller.set('searchText', '');
	}
}
