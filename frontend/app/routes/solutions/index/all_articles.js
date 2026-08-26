import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import RSVP from 'rsvp';
import { set } from '@ember/object';
import { resolveStatusFilter } from 'freshservice/utils/modules/solution-article/article-filter-params';

export default class AllArticlesRoute extends Route {
	@service solutions;
	@service currentUser;
	@service store;
	queryParams = {
		dir: {
			refreshModel: true
		},
		sort_by: {
			refreshModel: true
		},
		page: {
			refreshModel: true
		},
		status: {
			refreshModel: true
		},
		review_status: {
			refreshModel: true
		},
		included_workspaces: {
			refreshModel: true
		},
		excluded_workspaces: {
			refreshModel: true
		},
	};

	model(params, transition) {
		Object.assign(params, transition.to?.queryParams || {});

		const { filterApplied } = resolveStatusFilter(params);

		params = this.mergeParams(params);

		set(this, 'solutions.selectedCategoryId', '');
		set(this, 'solutions.selectedFolderId', '');

		return RSVP.hash({
			articles            : this.store.query('article', params),
			isStatusFilterApplied: filterApplied
		});
	}

  resetController (controller, isExiting, /*transition*/) {
    // let from = transition.from.params.filter_type;
    // let to = transition.to.params.filter_type;

    if (isExiting) {
      // isExiting would be false if only the route's model was changing
      controller.setProperties({
        dir: 'asc',
        sort_by: null,
        status: null,
        review_status: null,
        page: 1
      });
    }
  }

	/**
	 * When the URL already has `status` (single or comma-separated) on Drafts or Published,
	 * merge the tab default (drafts → 1, published → 2), deduped (Set preserves first-seen order).
	 */
	mergeArticleStatusWithPrimaryTab(statusFromUrl, filterType) {
		if (filterType !== 'drafts' && filterType !== 'published') {
			return statusFromUrl;
		}
		const statusIds = statusFromUrl.split(',')
			.map((segment) => parseInt(String(segment).trim(), 10))
			.filter((id) => !Number.isNaN(id));
		if (filterType === 'drafts') {
			statusIds.push(1);
		} else {
			statusIds.push(2);
		}
		return [...new Set(statusIds)].join(',');
	}

	mergeParams(params) {
		let serializedParams = {}
		serializedParams['page'] = params.page || 1;

		if (params.sort_by) {
			serializedParams['sort_by'] = params.sort_by;
			serializedParams['dir'] = params.dir;
		}

		const { statusFromUrl, hasExplicitStatus, hasReviewDateFilter, filterApplied } = resolveStatusFilter(params);

		if (filterApplied) {
			serializedParams['status_filter'] = true;
		}

		if (hasReviewDateFilter) {
			serializedParams['review_status'] = params.review_status;
		}

		if(params.included_workspaces) {
			serializedParams['included_workspaces'] = params.included_workspaces;
		}

		if(params.excluded_workspaces) {
			serializedParams['excluded_workspaces'] = params.excluded_workspaces;
		}

		// Explicit `status` from URL/modal, merged with Drafts/Published tab id (1 / 2) when that tab is active.
		if (hasExplicitStatus) {
			serializedParams['status'] = this.mergeArticleStatusWithPrimaryTab(statusFromUrl, params.filter_type);
		} else if (!filterApplied && params.filter_type === 'drafts') {
			serializedParams['status'] = 1;
		} else if (!filterApplied && params.filter_type === 'published') {
			serializedParams['status'] = 2;
		} else if (!filterApplied && params.filter_type === 'all_articles') {
			delete params.filter_type;
		}

		if (this.solutions.hasMultiLingual) {
			return this.multilingualParams(serializedParams, params);
		}

		return serializedParams;
	}

	multilingualParams(serializedParams, params) {
		if (params.language !== this.solutions.defaultLang) {
			serializedParams['language'] = params.language;
		}

		if(params.filter_type === 'untranslated') {
			serializedParams['filter'] = 'untranslated';
		}
		else if(params.filter_type === 'outdated') {
			serializedParams['outdated'] = 1;
		}
		return serializedParams;
	}
}
