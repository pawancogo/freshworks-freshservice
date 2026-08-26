import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';
import { task } from 'ember-concurrency';
import TimeUtil from 'freshservice/utils/time-util';
import extendForMSP from 'freshservice/decorators/extend-for-msp';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { URLS } from 'freshservice/constants/app-constants';

export default class RequesterProfileSlider extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service dateTimeFormats;
	@service moment;
	@service flashMessages;
	@service exceptionHandler;
	@service currentAccount;

	@reads('args.requester') requester;

	@tracked recentTicketsCount;
	@tracked documents = [];
	@tracked documentsTotalCount;
	@tracked canLoadMoreDocuments;

	documentsPage = 1;

	constructor() {
		super(...arguments);
		this.fetchDocuments.perform();
		this.fetchRecentTicketsCount.perform();
	}

	get tabs() {
		if (this.documentsTotalCount >= 0 && this.recentTicketsCount >= 0) {
			const tabs = [];
			if (this.currentAccount.hasTempFeature('esm_req_profile_timeline')) {
				tabs.push({
					name: 'timeline',
					component: 'app-components/requester-info/requester-profile-timeline',
				});
			}
			tabs.push(
				{
					name: 'recent_tickets',
					component: 'app-components/requester-info/recent-tickets',
					count: this.recentTicketsCount,
				},
				{
					name: 'documents',
					component: 'app-components/requester-info/documents',
					count: this.documentsTotalCount,
				},
			);
			return tabs;
		}
		return [];
	}

	@extendForMSP()
	get profileLink() {
		return this.intl.formatMessage(URLS.USER_PROFILE_URL, {
			user: this.requester.id,
		});
	}

	getDate(date) {
		const dateFormat =
			this.dateTimeFormats.getFormat['dateWithoutDayFormatted'];
		return date ? TimeUtil.formatDate(date, dateFormat, this.moment) : '';
	}

	@task(function* () {
		const params = {
			page: 1,
			per_page: 1,
			filter: 'new_and_my_open',
			include: 'stats',
			query_hash: JSON.stringify([
				{
					value: [{ id: this.requester.id, name: this.requester.name }],
					condition: 'requester_id',
					operator: 'is_in',
					type: 'default',
				},
			]),
			workspace_id: GLOBAL_WORKSPACE_DISPLAY_ID,
		};
		const queryString = new URLSearchParams(params).toString();

		yield this.fetch
			.request(`tickets?${queryString}`)
			.then((response) => {
				const { meta } = response;
				this.recentTicketsCount = meta.count > 0 ? meta.count - 1 : 0;
			})
			.catch((e) => {
				this.recentTicketsCount = 0;
				this.exceptionHandler.handleException(e);
			});
	})
	fetchRecentTicketsCount;

	@task(function* () {
		yield this.fetch
			.request(
				`users/${this.requester.id}/requested-documents?page=${this.documentsPage}`
			)
			.then((response) => {
				const { requested_documents, meta } = response;
				let createdAt;
				const requestedDocuments = requested_documents.map((requestedDocument) => {
					createdAt = requestedDocument.created_at;
					return {
						...requestedDocument,
						formatted_created_at: this.getDate(createdAt),
					};
				});
				this.documents = this.documents.concat(requestedDocuments);
				this.canLoadMoreDocuments = this.documents.length < meta.total_entries;
				this.documentsPage = this.documentsPage + 1;
				this.documentsTotalCount = meta.total_entries;
			})
			.catch((e) => {
				this.documentsTotalCount = 0;
				this.exceptionHandler.handleException(e);
			});
	})
	fetchDocuments;
}
