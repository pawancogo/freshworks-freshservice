import Component from '@glimmer/component';

import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

// Constants
import {
	DETAILS_MODAL_PROPERTIES
} from 'freshservice/constants/relationship-map';
import { interpolation } from 'freshservice/utils/string';
import { jsonStringify } from 'freshservice/utils/common';

export default class Tabs extends Component {

	timeLimitQueryOneMonth = { value: 'in_the_last_one_month', condition: 'updated_at', operator: 'in_the_last' };
	unresolved = { value: ["0"], condition: "status", operator: "is_in", type: "default" };
	includeParams = encodeURIComponent('stats,responder,requester,ticket_states,ticket_status,group,department');

	@service intl;
	@service fetch;
	@service router;
	@service currentAccount;

	@tracked issuesData = {};
	@tracked page = 1;
	@tracked isFetching = false;
	perPage = 10;

	constructor() {
		super(...arguments);
		this.isFetching = true;
		this.fetchIssues(this.page);
	}

	fetchIssues(page) {
		const ticketUrl = interpolation(DETAILS_MODAL_PROPERTIES.SERVICE_TICKETS_FETCH_URL, {
			id: this.args.nodeDetails.display_id,
			queryHash: encodeURIComponent(jsonStringify([this.timeLimitQueryOneMonth, this.unresolved])),
			include: this.includeParams,
			page: page,
			perPage: this.perPage
		});
		const changeUrl = interpolation(DETAILS_MODAL_PROPERTIES.SERVICE_CHANGES_FETCH_URL, {
			id: this.args.nodeDetails.display_id,
			queryHash: encodeURIComponent(jsonStringify([this.timeLimitQueryOneMonth])),
			page: page,
			perPage: this.perPage
		})
		const issueUrl = interpolation(DETAILS_MODAL_PROPERTIES.ISSUES_URL, {
			id: this.args.nodeDetails.display_id,
			module: this.args.issueTab.module,
			page: page,
			perPage: this.perPage
		});
		let url;
		if (this.router.currentRoute?.name === 'services.relationship-map') {
			url = this.module === 'tickets' ? ticketUrl : changeUrl;
		} else {
			url = issueUrl;
		}
		this.fetch.request(url).then((data) => {
			this.page = page;
			let count;
			if (this.router.currentRoute?.name === 'services.relationship-map') {
				count = { count: this.args.count };
			} else {
				count = data.meta;
			}
			this.issuesData = {
				meta: count,
				[this.module]: this.issueList ? [...this.issueList, ...data[this.module]] : data[this.module]
			}
			this.isFetching = false;
		});
	}

	get module() {
		return this.args.issueTab.module;
	}

	get issueList() {
		return this.issuesData[this.module];
	}

	get meta() {
		let totalPages = this.issuesData.meta
			? Math.ceil(parseInt(this.issuesData.meta.count) / this.perPage)
			: 0;
		return {
			...this.issuesData.meta,
			totalPages
		};
	}

	get cardComponent() {
		return `${DETAILS_MODAL_PROPERTIES.CARD_COMPONENT_PATH}/${this.args.issueTab.card}`
	}

	get hideViewMore() {
		return this.meta.totalPages === 0 || this.meta.totalPages === this.page
	}

	@action
	loadMore() {
		this.isFetching = true;
		this.fetchIssues(this.page+1);
	}

}
