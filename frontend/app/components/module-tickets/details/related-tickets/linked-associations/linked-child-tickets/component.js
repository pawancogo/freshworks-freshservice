import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import InfinityModel from 'ember-infinity/lib/infinity-model';

import { PARENT_TICKET  } from 'freshservice/constants/tickets/details';

const CT_STARTPAGE = 1;
const CT_PERPAGE = 30;
const DEFAULT_FILTERS_OPTION = 'active';
const CT_CUSTOM_MODEL = 'ember-infinity-custom-model/child-ticket';

const ExtendedInfinityModel = InfinityModel.extend({
	canLoadMore: true,
	afterInfinityModel() {
		this.canLoadMore = true;
	},
});

export default class ModulesTicketDetailsRelatedTicketsLinkedChildTicketsComponent extends Component {
	@service workspaces;
	@service emberInfinityCustomStore;
	@service infinity;
	@service flashMessages;
	@service intl;
	@service store;
	@service('module-fields') moduleFieldsService;

	@tracked endOfChildTickets = false;
	@tracked linkedChildTicketsList = [];
	@tracked isTicketSummaryModalVisible = false;
	@tracked currentTicket;
	@tracked moduleFieldsTaskInstance = null;
	@tracked showInfinityLoader = false;

	constructor() {
		super(...arguments);
		this.fetchLinkedChildTickets.perform();
		let workspaceID = this.args.ticketModel.workspaceId ? this.args.ticketModel.workspaceId : null;
		this.moduleFieldsTaskInstance = this.moduleFieldsService.fetchModuleFields.perform('ticket', null, workspaceID);
	}

	@(task(function* () {
		let response = [];
		try {
			if (this.args.ticketModel.hierarchy === PARENT_TICKET.hierarchy) {
				response = yield this.args.ticketModel.childTickets({ page: 1, per_page: CT_PERPAGE, type: DEFAULT_FILTERS_OPTION });
				response = response.child_tickets;
			} else {
				response = yield this.args.ticketModel.parentTicket();
				response = [response.parent_ticket];
			}
			yield this.pushToStore.perform(response || [], CT_CUSTOM_MODEL);
		} catch (err) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop())
	fetchLinkedChildTickets;

	@(task(function* (response, model) {
		let linkedChildTickets = this.transformRelatedTicketsData(response);
		this.endOfChildTickets = linkedChildTickets.length === 0 || this.args.ticketModel.hierarchy !== PARENT_TICKET.hierarchy;
		this.emberInfinityCustomStore.flushRecords(model);
		yield this.emberInfinityCustomStore.pushRecords(model, linkedChildTickets);
		this.linkedChildTicketsList = yield this.infinity.model(
			model,
			{
				perPage: CT_PERPAGE,
				startingPage: CT_STARTPAGE,
				store: this.emberInfinityCustomStore,
			},
			ExtendedInfinityModel
		);
	}).drop())
	pushToStore;

	transformRelatedTicketsData(childTickets) {
		return childTickets.map((childTicket) => {
			let responderName = '';
			if (childTicket.responder_id) {
				responderName = this.store.peekRecord(
					'agent',
					childTicket.responder_id
				)?.name;
			}
			return {
				id: childTicket.id,
				displayId: childTicket.id,
				archived: childTicket.archived,
				humanDisplayId: childTicket.human_display_id,
				subject: childTicket.subject,
				dueBy: childTicket.due_by,
				requester: childTicket.requester,
				status: childTicket.status,
				priority: childTicket.priority,
				state: childTicket.state,
				createdAt: childTicket.created_at,
				workspaceId: childTicket.workspace_id,
				responderName: responderName,
				slaPaused: childTicket.status_stop_sla_timer,
			};
		});
	}

	@action
	async loadMoreLinkedChildTickets(childTicket) {
		if (this.endOfChildTickets) return;
		this.showInfinityLoader = true;
		let response = [];
		try {
			response = await this.args.ticketModel.childTickets({
				page: 1, // using offset to get next page tickets
				per_page: CT_PERPAGE,
				offset: this.linkedChildTicketsList.length ?? 0,
				type: DEFAULT_FILTERS_OPTION,
			});
		} catch (err) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
		this.showInfinityLoader = false;
		let linkedChildTickets = this.transformRelatedTicketsData(response?.child_tickets || []);
		if (linkedChildTickets.length === 0) {
			this.endOfChildTickets = true;
			return;
		}
		this.infinity.infinityLoad(childTicket);
		await this.emberInfinityCustomStore.pushRecords(CT_CUSTOM_MODEL, linkedChildTickets);
		let overAllTicketsList = await this.emberInfinityCustomStore.queryAll(CT_CUSTOM_MODEL);
		await this.infinity.replace(this.linkedChildTicketsList, overAllTicketsList);
	}

	get isModuleFieldFirstTaskRunning() {
		return this.moduleFieldsTaskInstance?.isRunning;
	}

	@action
	openModal(currentTicket) {
		this.isTicketSummaryModalVisible = true;
		this.currentTicket = currentTicket;
	}

	@action
	onClose() {
		this.isTicketSummaryModalVisible = false;
		this.args.onClose();
	}

	@action
	backButtonClickHandler() {
		this.isTicketSummaryModalVisible = false;
	}
}
