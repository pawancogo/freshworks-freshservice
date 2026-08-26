import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { task, all } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { A } from '@ember/array';
import { run } from '@ember/runloop';
import { jsonStringify } from 'freshservice/utils/common';
import { LIST_ITEMS_PER_PAGE } from 'freshservice/constants/services/common';

export default class AmsServicesDetailsAssociationsIncidentComponent extends Component {

	perPageRecords = LIST_ITEMS_PER_PAGE;
	timeLimitQueryTwoMonths = { "condition": "created_at", "operator": "is_greater_than", "value": "two_months", "type": "default" };
	statusQuery = { "condition": "status", "operator": "is_in", "value": [0], "type": "default" };

	@service flashMessages;
	@service intl;
	@service('ticket-field') ticketFieldsService;
	@service currentAccount;

	@tracked associatedIncidentList = [];
	@tracked incidentTotalCount = 0;
	@tracked page = 1;
	@tracked ticketFormFields = A([]);

	get queryHash() {
		const filterArr = [this.timeLimitQueryTwoMonths];
		if (this.args.onlyUnresolved) {
			filterArr.push(this.statusQuery)
		}
		return jsonStringify(filterArr);
	}

	getParams(page) {
		return {
			order_by: this.args.orderBy || 'created_at',
			order_type: this.args.orderType || 'desc',
			include: 'stats,responder,requester,ticket_states,ticket_status,group,department',
			query_hash: this.queryHash,
			page,
			per_page: this.args.perPage || this.perPageRecords
		};
	}

	constructor() {
		super(...arguments);
		this.fetchIncidentList.perform(this.getParams(1));
		this.loadTicketFormFields.perform();
	}

	@task(function* () {
		yield this.ticketFieldsService.fetchTicketFields().then(() => {
			this.ticketFormFields = this.ticketFieldsService.ticketFields;
		})
	}).drop() loadTicketFormFields;

	@task(function* (params) {
		const queryParam = { filter: 'all_tickets', ...params };
		try {
			[this.associatedIncidentList, this.incidentTotalCount] = yield all([
					this.args.model.associatedTickets(queryParam),
					this.args.model.associatedTickets({ filter: 'all_tickets', query_hash: this.queryHash, only: 'count'})
			]);
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop() fetchIncidentList;

	@action
	setIncidentPageNav(page) {
		this.page = page;
		this.fetchIncidentList.perform(this.getParams(page));
		run.later(() => window.scrollTo({ top: 0, behavior: 'smooth' }), 100);
	}
}
