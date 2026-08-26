import Component from '@glimmer/component';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { action, computed } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import fieldsBuilder from 'freshservice/utils/fields-builder';
import { inject as service } from '@ember/service';
import { FORM_CALLBACKS } from 'freshservice/constants/common/form-callbacks/list';
import translatePaths from 'freshservice/utils/translate-path-value';
import InfinityModel from 'ember-infinity/lib/infinity-model';
import { transformRelatedTicketsData } from 'freshservice/utils/ticket-details-util';
import { task } from 'ember-concurrency';
import { jsonStringify } from "freshservice/utils/common";
import { GLOBAL_WORKSPACE_DISPLAY_ID, WORKSPACE_STATES } from 'freshservice/constants/workspace/common';
import { ALL_WORKSPACES_OPTION } from 'freshservice/constants/common/form-field-configs/default';
import { REQUEST_STATUSES } from 'freshservice/constants/employees/common';

const CT_CUSTOM_MODEL = 'ember-infinity-custom-model/child-ticket';
const CT_PERPAGE = 30;
const CT_STARTPAGE = 1;
const DEFAULT_PARAMS = {
	page: 1,
	per_page: CT_PERPAGE,
	type: 'active',
	orderType: 'asc'
};

class ExtendedInfinityModel extends InfinityModel {
  canLoadMore = true;
	afterInfinityModel() {
		this.canLoadMore = true;
	}
}

class ChildTicketFilter {
	id = 1;
	@tracked queryHash;
	changedAttributes = () => { return { queryHash: {} } }
}

export default class ProgressBarCellComponent extends Component {
	@service intl;
	@service currentUser;
	@service store;
	@service currentAccount;
	@service emberInfinityCustomStore;
	@service infinity;
	@service flashMessages;
	@service fetch;
	@service workspaces;

	@service('agents-groups') agentsGroupsService;
	@service('locations') locationsService;
	@service('module-fields') moduleFieldsService;

	@tracked modelSchema;
	@tracked showChildTicketsSidePane = false;
	@tracked selectedView = new ChildTicketFilter();
	@tracked filterFormSchema;
	@tracked ticketFormFields;
	@tracked childTicketsList;
	@tracked showFilter;
	@tracked isResetFilterVisible;
	@tracked endOfChildTickets;
	@tracked isFilterApplied;

	moduleConfig = {...MODULE_CONFIG, workspaceNotApplicable: false};
	formCallback = FORM_CALLBACKS['commonList'];

	constructor() {
		super(...arguments);
	}

  get parentTicket() {
    return this.args.row.parentTicket || {};
  }

	/**
	 * We show the child ticket progress bar only for the tickets that are being processed or closed
	 */
	get showProgressBar() {
		return [ REQUEST_STATUSES.BEING_PROCESSED, REQUEST_STATUSES.CLOSESD].includes(this.args.row.status);
	}

  get data() {
    return {
      progress: this.parentTicket.closed_child_tickets || 0,
      total: this.parentTicket.total_child_tickets || 0
    }
  }

  get options() {
    return {
      strokeWidth: 5,
      animation: false,
      backgroundColor: 'var(--color-boundary-border-0-3)',
      progressColour: 'var(--color-boundary-semantic-success)',
      strokeLinecap: 'round'
    }
  }

	get allWorkspace() {
		translatePaths(ALL_WORKSPACES_OPTION, this.intl);
		return ALL_WORKSPACES_OPTION;
	}

	// eslint-disable-next-line ember/require-computed-property-dependencies
	@computed('ticketFormFields.length')
	get sliderFilterFormFields() {
		const formFields = this.ticketFormFields;
		// Change Global workspace to All Workspaces
		if (this.currentAccount.isMultiWorkspaceMode) {
			let wsField = formFields.find(field => field.name === 'workspace_id');
			this.handleWorkspaceField(wsField);
		}

		let schema = fieldsBuilder(
			formFields,
			this.intl,
			this.currentAccount,
			this.currentUser,
			this.agentsGroupsService,
			this.locationsService,
			this.formCallback.bind(null, {
				module: this.module,
			})
		);
		translatePaths(schema, this.intl);
		// eslint-disable-next-line ember/no-side-effects
		this.filterFormSchema = { ...schema };
		return {
			fields: this.filterFormSchema.fields.filter((field) => {
				// Filter out only the fields that are required for the slider filter
				if (['workspace_id', 'status', 'responder_id'].includes(field.name)) {
					// We are handling it after the fields are built since the field builder callback resets the responder name to 'Agent'
					if (field.name === 'responder_id') {
						field['label'] = this.intl.t('fs.common.assigned_to');
					}
					return true;
				}
			})
		};
	}

	handleWorkspaceField(field) {
		let workspacesList = this.workspaces.allWorkspaces.map(ws => +ws.id);
		let allowedWorkspaceIds = workspacesList,
		workspaceChoices = field?.choices.filter(obj => (allowedWorkspaceIds?.includes(obj.id) && obj.state !== WORKSPACE_STATES.ARCHIVED) ||
																(obj.id === GLOBAL_WORKSPACE_DISPLAY_ID)),
		choiceIndex = workspaceChoices?.findIndex(obj => obj.id === GLOBAL_WORKSPACE_DISPLAY_ID); // global choice
		// move global workspace choice to first position
		if(workspaceChoices && choiceIndex !== -1){
			workspaceChoices[choiceIndex].name = this.allWorkspace.name; // rename global workspace
			workspaceChoices[choiceIndex].workspace_logo = this.allWorkspace.workspaceLogo;
			[workspaceChoices[choiceIndex], workspaceChoices[0]] = [workspaceChoices[0], workspaceChoices[choiceIndex]];
			field.choices = workspaceChoices;
		}
	}

	/**
	 * Loads the ticket form fields needed for the filter
	 */
	async getTicketFields() {
		await this.moduleFieldsService.fetchModuleFields.perform('ticket', null, null);
		this.ticketFormFields = this.moduleFieldsService.ticketFormFields;
	}

	/**
	 * Helper function to reset the filter queryHash, infinity store and childTicketsList
	 */
	reInitFilterAndQueryHash(queryHash = []) {
		this.endOfChildTickets = false;
		this.childTicketsList = [];
		this.emberInfinityCustomStore.flushRecords(CT_CUSTOM_MODEL);
		this.selectedView.queryHash = queryHash;
	}

	/**
	 * Helper function to generate the URL for fetching child tickets
	 */
	childTicketsFilterUrl(isFilterApplied = false) {
		let url = `tickets/${this.parentTicket.display_id}/child-tickets?page=${DEFAULT_PARAMS.page}&per_page=${DEFAULT_PARAMS.per_page}&type=${DEFAULT_PARAMS.type}&order_type=${DEFAULT_PARAMS.orderType}`;
		let params = [];
		this.selectedView.queryHash.forEach(query => {
			const queryObject = Object.assign({}, query);
			if (queryObject.condition === 'workspace_id' && this.currentAccount.hasTempFeature('msp_ws_multi_select')) {
				queryObject.value = [{ id: queryObject.value }];
				queryObject.operator = 'is_in';
			}
			params.push(queryObject);
		});
		if (isFilterApplied) {
			url += `&query_hash=${jsonStringify(params)}`;
		}
		return url;
	}


	@(task(function* (response = [], model) {
		yield this.agentsGroupsService.taskInstance;
		let associatedChildTickets = transformRelatedTicketsData(
			response,
			this.agentsGroupsService
		);

		if (associatedChildTickets.length === 0) {
			this.endOfChildTickets = true;
		}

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
		let response = [];
		try {
			let url = this.childTicketsFilterUrl();
			// append the query hash if the filter is applied
			if (this.selectedView.queryHash.length > 0) {
				url = this.childTicketsFilterUrl(true);
			}
			response = yield this.fetch.request(url);
			response = response.child_tickets;
			yield this.pushToStore.perform(response, CT_CUSTOM_MODEL);
		} catch (err) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop())
	fetchChildTickets;

  @action
  openChildTicketsPane() {
    if(this.parentTicket.id) {
			this.reInitFilterAndQueryHash();
			this.fetchChildTickets.perform();
			this.getTicketFields();
      this.showChildTicketsSidePane = true;
			this.showFilter = false;
			this.isFilterApplied = false;
    }
  }

	/**
	 * @param {Object} queryHash
	 * This function is called when the user applies the filter
	 */
	@action
	applyQueries(queryHash) {
		this.isFilterApplied = true;
		this.reInitFilterAndQueryHash(queryHash);
		this.fetchChildTickets.perform();
	}

	/**
	 * Callback from the view-query-form component which will update the selectedView queryHash
	 */
	@action
	async updateCallback(model) {
		this.selectedView.queryHash = model;
		this.isResetFilterVisible = true;
	}

	/**
	 * Resets the filter state to default and loads the child tickets
	 */
	@action
	resetFilter() {
		this.isFilterApplied = false;
		this.isResetFilterVisible = false;
		this.reInitFilterAndQueryHash();
		this.fetchChildTickets.perform();
	}

	/**
	 * Toggles the visibility of the child tickets filter subsection
	 */
	@action
	toggleFilter() {
		this.showFilter = !this.showFilter;
	}

	/**
	 * Infinity load callback to load more child tickets
	 * This method is called when the user scrolls to the bottom of the child tickets list to load more child tickets
	 */
	@action
	async loadMoreChildTickets(childTicket) {
		if (this.endOfChildTickets) {
			return;
		}
		let list = this.childTicketsList;
		let model = CT_CUSTOM_MODEL;
		let response = '';
		try {
			let url = this.childTicketsFilterUrl();
			if (this.selectedView.queryHash.length > 0) {
				url = this.childTicketsFilterUrl(true);
			}
			url += `&offset=${list.length ?? 0}`; // Add the offset for loading next set of data
			response = await this.fetch.request(url);
		} catch (err) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
		let associatedChildTickets = transformRelatedTicketsData(
			(response.child_tickets || []),
			this.agentsGroupsService
		);

		if (associatedChildTickets.length === 0) {
			this.endOfChildTickets = true;
		}

		this.infinity.infinityLoad(childTicket);
		this.emberInfinityCustomStore.pushRecords(
			model,
			associatedChildTickets
		);
		let childTicketsArray = await this.emberInfinityCustomStore.queryAll(model);
		await this.infinity.replace(list, childTicketsArray);
	}
}
