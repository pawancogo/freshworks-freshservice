import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';

import ArticleTable from 'freshservice/components/module-solutions/article-table/component';
import { APPLICABILITY_FILTER_ENUM, APPLICABILITY_QUERY_PARAMS } from 'freshservice/msp/constants/solutions/article';

export default class MSPArticleTable extends ArticleTable {
	@tracked selectedApplicabilityFilter;
	@tracked applicabilityFilterSelectedClientName;
	canShowApplicableToFilter = true;

	constructor() {
		super(...arguments);
		// show only for all articles and categories and not for folders
		this.canShowApplicableToFilter = this.router.currentRouteName !== 'solutions.index.categories.folders';
		this.setInitialSelectedApplicabilityFilter();
	}

	setFilterTypeAndName(type, clientId) {
		this.selectedApplicabilityFilter = type;
		this.applicabilityFilterSelectedClientName = this.store.peekRecord('workspace', clientId)?.name;
	}

	setInitialSelectedApplicabilityFilter() {
		const urlQueryParams = this.router.currentRoute.queryParams;
		if(urlQueryParams[APPLICABILITY_QUERY_PARAMS[APPLICABILITY_FILTER_ENUM.APPLICABLE]]) {
			this.setFilterTypeAndName(APPLICABILITY_FILTER_ENUM.APPLICABLE, urlQueryParams[APPLICABILITY_QUERY_PARAMS[APPLICABILITY_FILTER_ENUM.APPLICABLE]]);
		} else if (urlQueryParams[APPLICABILITY_QUERY_PARAMS[APPLICABILITY_FILTER_ENUM.NOT_APPLICABLE]]) {
			this.setFilterTypeAndName(APPLICABILITY_FILTER_ENUM.NOT_APPLICABLE, urlQueryParams[APPLICABILITY_QUERY_PARAMS[APPLICABILITY_FILTER_ENUM.NOT_APPLICABLE]]);
		} else {
			this.selectedApplicabilityFilter = APPLICABILITY_FILTER_ENUM.ALL;
		}
	}

	@action
	setApplicableToFilter(filterType, client) {
		let queryParams;
		this.selectedApplicabilityFilter = filterType;
		queryParams = {
			[APPLICABILITY_QUERY_PARAMS[APPLICABILITY_FILTER_ENUM.APPLICABLE]]: null,
			[APPLICABILITY_QUERY_PARAMS[APPLICABILITY_FILTER_ENUM.NOT_APPLICABLE]]: null
		};
		if(filterType !== APPLICABILITY_FILTER_ENUM.ALL) {
			this.applicabilityFilterSelectedClientName = client.name;
			queryParams[APPLICABILITY_QUERY_PARAMS[filterType]] = client.id;
		}
		this.loadArticlesBasedOnQueryParams({
			queryParams
		});
	}
}
