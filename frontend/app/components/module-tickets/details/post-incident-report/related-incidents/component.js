import Component from '@glimmer/component';
//	TODO: We should create a common component or entity that provides the fetching of 
//  child tickets and infinity loading based on passed type which is either 'active' or 'archived'.
//  FS Ticket: https://freshworks.freshrelease.com/ws/FS/tasks/FS-136866

import { tracked } from '@glimmer/tracking';

import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { task } from 'ember-concurrency';
import InfinityModel from 'ember-infinity/lib/infinity-model';

import { transformRelatedTicketsData } from 'freshservice/utils/ticket-details-util';

const CT_STARTPAGE = 1;
const CT_PERPAGE = 30;
const CT_CUSTOM_MODEL = 'ember-infinity-custom-model/child-ticket';
const FILTERS_OPTION = {
	DEFAULT: 'active',
};
class ExtendedInfinityModel extends InfinityModel {
  canLoadMore = true;
}

export default class AppComponentsPostIncidentReportRelatedIncidents extends Component {
	@service emberInfinityCustomStore;
	@service infinity;
	@service flashMessages;
	@service intl;
	@service('agents-groups') agentsGroups;

	@reads('args.ticketModel') ticketModel;

	@tracked childTicketsList = [];
	@tracked childTicketsCount = 0;

	constructor() {
		super(...arguments);
		this.fetchChildTickets.perform();
		this.fetchTicketTabs.perform();
	}

	@(task(function* () {
		let response = [];
		try {
			if (this.ticketModel.hierarchy == 1) {
				response = yield this.ticketModel.parentTicket();
				response = [response.parent_ticket];
			} else if (this.ticketModel.hierarchy == 2) {
				response = yield this.ticketModel.childTickets({
					page: 1,
					per_page: CT_PERPAGE,
					type: FILTERS_OPTION.DEFAULT,
				});
				response = response.child_tickets;
			}
			yield this.pushToStore.perform(response, CT_CUSTOM_MODEL);
		} catch (err) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop())
	fetchChildTickets;

	@(task(function* (response, model) {
		yield this.agentsGroups.taskInstance;
		let associatedChildTickets = transformRelatedTicketsData(
			response,
			this.agentsGroups
		);
		this.emberInfinityCustomStore.flushRecords(model);
		yield this.emberInfinityCustomStore.pushRecords(
			model,
			associatedChildTickets
		);
		yield this.updateList.perform(model);
	}).drop())
	pushToStore;

	@(task(function* (model) {
		let childTicketsList = yield this.infinity.model(
			model,
			{
				perPage: CT_PERPAGE,
				startingPage: CT_STARTPAGE,
				store: this.emberInfinityCustomStore,
			},
			ExtendedInfinityModel.extend()
		);
		this.childTicketsList = childTicketsList;
	}).drop())
	updateList;

	@(task(function* () {
		let response = yield this.ticketModel.fetchTabs().catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
		this.childTicketsCount = response?.find(
			(tab) => tab.name === 'related_tickets'
		)?.count;
	}).drop())
	fetchTicketTabs;

	@action
	async loadMoreChildTickets(childTicket) {
		let list = this.childTicketsList;
		let model = CT_CUSTOM_MODEL;
		let response = '';
		try {
			response = await this.ticketModel.childTickets({
				page: 1, // using offset to get next page tickets
				per_page: CT_PERPAGE,
				offset: list.length ?? 0,
				type: FILTERS_OPTION.DEFAULT
			});
		} catch (err) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
		let associatedChildTickets = transformRelatedTicketsData(
			response.child_tickets,
			this.agentsGroups
		);
		this.infinity.infinityLoad(childTicket);
		this.emberInfinityCustomStore.pushRecords(
			model,
			associatedChildTickets
		);
		let childTicketsArray = await this.emberInfinityCustomStore.queryAll(model);
		await this.infinity.replace(list, childTicketsArray);
	}
}
