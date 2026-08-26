import Component from '@glimmer/component';
import { task } from 'ember-concurrency';
import { generateTicketsForContactQueryHash } from 'freshservice/utils/clients/common';
import { jsonStringify } from 'freshservice/utils/common';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import InfinityModel from 'ember-infinity/lib/infinity-model';
const CT_STARTPAGE = 1;
const CT_PERPAGE = 30;
const CT_CUSTOM_MODEL = 'ember-infinity-custom-model/child-ticket';

class ExtendedInfinityModel extends InfinityModel {
	canLoadMore = true;
}

// Function to extract the needed fields from the ticket object
// Todo: add getPriorityLabel? in moduleFields
function extractNeededFields(ticket, moduleFields, priorityChoices = []) {
	return {
		id: ticket.id,
		archived: ticket.archived,
		humanDisplayId: ticket.humanDisplayId,
		subject: ticket.subject,
		dueBy: ticket.dueBy,
		requester: ticket.requester,
		status: ticket.status,
		statusNameText: moduleFields.getStatusFieldLabel('ticket', ticket.status)
			?.value,
		priority: ticket.priority,
		priorityName: priorityChoices.find(
			(choice) => choice.id === ticket.priority
		)?.value,
		state: ticket.state,
		createdAt: ticket.createdAt,
		workspaceId: ticket.workspaceId,
		responderName: null,
		slaPaused: ticket.statusStopSlaTimer,
		predecessorTicket: ticket.predecessorTicket,
	};
}

export default class TicketsSectionComponent extends Component {
	@service store;
	@service emberInfinityCustomStore;
	@service infinity;
	@service flashMessages;
	@service moduleFields;

	@tracked contactTickets = [];
	@tracked page = 1;
	@tracked endInfiniteLoading = false;
    @tracked showInfinityLoader = false;

	constructor() {
		super(...arguments);
		this.moduleFields.fetchModuleFields.perform('ticket', null, this.args.clientId);
		this.getContactTickets.perform();
	}

	async fetchContactTickets(isLoadMore, modelRef) {
		const queryHash = generateTicketsForContactQueryHash({
			contactId: this.args.contactId,
			workspaceId: this.args.clientId,
            include: 'requester'
		});
		const result = await this.store.query('ticket', {
			query_hash: jsonStringify(queryHash),
			workspace_id: this.args.clientId,
			page: this.page,
			per_page: CT_PERPAGE,
		});

		if (!result?.meta?.has_next) {
			this.endInfiniteLoading = true;
		}
		await this.moduleFields['ticketFieldsFetchTaskInstance'];
		const processedResponse = result.map((ticket) =>
			extractNeededFields(ticket, this.moduleFields, this.priorityChoices)
		);
		if (isLoadMore) {
			this.infinity.infinityLoad(modelRef);
		} else {
			this.emberInfinityCustomStore.flushRecords(CT_CUSTOM_MODEL);
		}
		await this.emberInfinityCustomStore.pushRecords(
			CT_CUSTOM_MODEL,
			processedResponse
		);
		return processedResponse;
	}

	@task(function* () {
		yield this.fetchContactTickets();
		yield this.updateList.perform(CT_CUSTOM_MODEL);
	})
	getContactTickets;

	get priorityChoices() {
		return this.moduleFields.getFormField('priority', 'ticket').choices;
	}

	@action
	async loadMoreContactTickets(ticket) {
		if (this.endInfiniteLoading) {
			return;
		}
        this.showInfinityLoader = true;
		this.page = this.page + 1;
		await this.fetchContactTickets(true, ticket);
		let contactTicketsArray = await this.emberInfinityCustomStore.queryAll(
			CT_CUSTOM_MODEL
		);
		await this.infinity.replace(this.contactTickets, contactTicketsArray);
        this.showInfinityLoader = false;
	}

	@(task(function* (model) {
		this.contactTickets = yield this.infinity.model(
			model,
			{
				perPage: CT_PERPAGE,
				startingPage: CT_STARTPAGE,
				store: this.emberInfinityCustomStore,
			},
			ExtendedInfinityModel.extend()
		);
	}).drop())
	updateList;
}
