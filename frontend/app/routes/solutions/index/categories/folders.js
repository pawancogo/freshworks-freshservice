import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { singularize } from 'ember-inflector';
import RSVP from 'rsvp';
import { PER_PAGE } from 'freshservice/constants/solutions/article-table';
import { resolveStatusFilter, applyStatusFilterParams } from 'freshservice/utils/modules/solution-article/article-filter-params';

export default class FoldersRoute extends Route {
	@service solutions;
	@service flashMessages;
	@service currentAccount;

	queryParams = {
		dir: { refreshModel: true },
		sort_by: { refreshModel: true },
		page: { refreshModel: true },
		status: { refreshModel: true },
		review_status: { refreshModel: true }
	};

	model(params, transition) {
		const isFolderHierarchy = this.currentAccount.isSolutionFolderHierarchyAllowed;
		this.solutions.hasMultiLingual && Object.assign(params, transition.to.queryParams);
		this.solutions.setCurrentRelationship(this.paramsFor.bind(this));

		const { filterApplied: isFilterApplied } = resolveStatusFilter(params);

		// When folder hierarchy is active but a status/review filter is applied, fall back to
		// the articles API (which the adapter routes to /articles/filter) instead of entities.
		const useArticleQuery = !isFolderHierarchy || isFilterApplied;
		const contentKey = useArticleQuery ? 'articles' : 'entities';

		return RSVP.hash({
			[contentKey]         : this.store.query(singularize(contentKey), this.mergeParams(params, isFilterApplied)),
			folder               : this.store.findRecord('folder', params.folder_id),
			isStatusFilterApplied: isFilterApplied
		}).catch(this.handleErrors.bind(this));
	}

	handleErrors(e) {
		// eslint-disable no-console
		console.error(e);
		if (e.errors && e.errors[0].status === '500') {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		} else {
			if (this.solutions.isDefaultLanguage)
				this.transitionTo('solutions.index.all_articles', 'all_articles');
			else
				this.transitionTo('solutions.index.all_articles', 'untranslated');
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
		}
	}

	resetController(controller, isExiting) {
		if (isExiting) {
			controller.setProperties({
				status: null,
				review_status: null
			});
		}
	}

	mergeParams(params, isFilterApplied = false) {
		let serializedParams = {}
		delete params.category_id;
		if(this.solutions.hasMultiLingual && params.language !== this.solutions.defaultLang) {
			serializedParams['language'] = params.language;
		}
		serializedParams['page'] = params.page || 1;
		serializedParams['folder_id'] = params.folder_id;
		if (params.sort_by) {
			serializedParams['sort_by'] = params.sort_by;
			serializedParams['dir'] = params.dir;
		}
		serializedParams['per_page'] = params.per_page || PER_PAGE;

		if (isFilterApplied) {
			applyStatusFilterParams(serializedParams, params);
		}

		return serializedParams;
	}

	setupController(controller) {
		super.setupController(...arguments);
		controller.set('searchText', '');
	}
}
