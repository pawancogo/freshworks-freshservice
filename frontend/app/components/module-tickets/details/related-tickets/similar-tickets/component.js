import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { action, set, setProperties } from '@ember/object';
import { A } from '@ember/array';
import { inject as service } from '@ember/service';
import { getOwner } from '@ember/application';

import { SIMILAR_TICKETS_TABS, similarTicketActions, CHILD_TICKET, PARENT_TICKET } from 'freshservice/constants/tickets/details';
import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import { MERGE_SEARCH_ENTITIES } from 'freshservice/constants/tickets/merge-tickets';
import { generateAssociationsConfig, generateAssociationsPermissions } from 'freshservice/constants/tickets/associations';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';

const RECENT_TICKETS_DAYS = 7;
const PROBLEM_CONFIG_SUB_MODULE = 'problem';
const SIMILAR_TICKETS_ACTIONS = {
  ADD_TO_CHILD: 'add_as_child',
  ADD_AS_CHILD_TICKET: 'add_as_child_ticket',
  ADD_AS_PARENT_TICKET: 'add_as_parent_ticket',
  ASSOCIATE_PROBLEM: 'associate_problem',
  REASSIGN: 'reassign',
  MERGE: 'merge'
}

export default class ModulesTicketDetailsRelatedTicketsSimilarTicketsComponent extends Component {
    @service currentAccount;
    @service store;
    @service flashMessages;
    @service intl;
    @service similarTickets;
    @service router;
    @service moment;
    @service currentUser;
    @service currentAccount;
    @service('project') projectService;
    @service marketplaceAdapter;
    @service fetch;
    @service('freddy/freddy-feedback') freddyFeedback;
    @service('freddy.addon') freddyAddons;

    @tracked currentTab = SIMILAR_TICKETS_TABS.unresolved;
    @tracked tabs = [];

    @tracked unresolvedSimilarIncidents = [];
    @tracked resolvedSimilarIncidents = [];
    @tracked showOnlyRecentUnresolved = false;

    /** 
     * Unresolved tab has recent & older tickets. On page load, if there's 0 recent tickets, we auto show older tickets
     * Since downvote removes tickets from the list, if all recent tickets are downvoted, fetchSimilarTickets auto shows older tickets
     * This var tracks when the last unresolved recent ticket is downvoted & removed,
     * so we keep showing the currentIncidents section, with "Show older tickets", even if the list of currentIncidents shown is empty
     */
    @tracked isLastRecentTicketDownvoted = false;

    @tracked selectedList = A([]);
    @tracked isAllSelected = false;
    @tracked showCreateProblemModal = false;
		@tracked mergeEntitiesModal = false;
		moduleConfig = MODULE_CONFIG;
		mergeSearchEntities = MERGE_SEARCH_ENTITIES;
		hasTicketEditPermission = this.currentUser.hasScopedAbilities(['edit_ticket_properties'], this.ticketModel);
    SIMILAR_TICKETS_TABS = SIMILAR_TICKETS_TABS;
    similarTicketActionsConstants = SIMILAR_TICKETS_ACTIONS;

    successErrorMessages = {
      add_as_child: {
        successMsg: this.intl.t('fs.tickets.similar_tickets.similar_tickets_associated'),
      },
      add_as_child_ticket: {
        successMsg: this.intl.t('fs.tickets.similar_tickets.similar_tickets_associated'),
      },
      add_as_parent_ticket: {
        successMsg: this.intl.t('fs.tickets.similar_tickets.parent_ticket_added'),
      },
      associate_problem: {
        successMsg: '',
      },
      merge: {
        successMsg: '',
      },
    }

    reassignError = {};
    isParentTicketAssociationEnabled = this.currentAccount.hasTempFeature('itsm_parent_association');

    constructor() {
        super(...arguments);
        if (this.args.similarTicketSuggestions) this.fetchSimilarTickets.perform();
    }

    get ticketModel() {
        return this.args.ticketModel;
    }

    get currentTabIncidents() {
      if (this.currentTab === SIMILAR_TICKETS_TABS.unresolved) {
        if (this.showOnlyRecentUnresolved) {
          return this.getRecentTickets(this.unresolvedSimilarIncidents);
        } else {
          let recentUnresolved = this.getRecentTickets(this.unresolvedSimilarIncidents);
          let unresolvedNotRecent = this.unresolvedSimilarIncidents.filter(ticket => !recentUnresolved.includes(ticket));
          return [...recentUnresolved, ...unresolvedNotRecent];
        }
      } else {
        return this.resolvedSimilarIncidents;
      }
    }

    /**
     * If current tab has tickets, show tickets
     * Or in unresolved tab, if the last recent ticket was removed, but there's older tickets left still,
     * stay in unresolved tab and show the "Show older options" button
     * Else show exception
     */
    get showCurrentTabIncidents() {
      return (
				this.currentTabIncidents?.length ||
				(this.currentTab === this.SIMILAR_TICKETS_TABS.unresolved &&
					this.isLastRecentTicketDownvoted &&
					this.unresolvedSimilarIncidents.length)
			);
    }

    /**
     * In unresolved tab, if there's any tickets displayed, show bulk actions
     * But don't show if the last recent ticket was just downvoted (exception condition)
     */
    get shouldShowSimilarTicketActions() {
      return (
          this.currentTab === this.SIMILAR_TICKETS_TABS.unresolved &&
          this.similarTicketActions?.length > 0 &&
          !this.isLastRecentTicketDownvoted
      );
    }

    /** 
     * In unresolved tab, when last recent ticket is removed, show below exception
     */
    get shouldShowRecentsRemovedException() {
      return (
        this.currentTab === this.SIMILAR_TICKETS_TABS.unresolved &&
        this.isLastRecentTicketDownvoted
      );
    }

    get selectAllState() {
        return {
            value: this.selectedList.length === this.currentTabIncidents.length,
            indeterminate: this.selectedList.length >= 1 && this.selectedList.length < this.currentTabIncidents.length
        };
    }

    get similarTicketActions() {
      const listActions = [];
      const ticketActions = similarTicketActions();

      if (this.isParentTicketAssociationEnabled && this.args.showAddParentTktBtn && ![CHILD_TICKET.hierarchy, PARENT_TICKET.hierarchy].includes(this.ticketModel.hierarchy)) {
        const addToParentAction = ticketActions.find(action => action.name === SIMILAR_TICKETS_ACTIONS.ADD_AS_PARENT_TICKET);
        listActions.push({ ...addToParentAction, disable: this.selectedList.length > 1 });
      }

      if (this.args.showAddChildTktBtn && this.ticketModel.hierarchy !== CHILD_TICKET.hierarchy) {
        const addToChildAction = ticketActions.find(action => action.name === SIMILAR_TICKETS_ACTIONS.ADD_TO_CHILD);
        if (this.isParentTicketAssociationEnabled) addToChildAction.name = SIMILAR_TICKETS_ACTIONS.ADD_AS_CHILD_TICKET;
        if (this.args.brAddChildTicket.editable === false) {
          addToChildAction.disable = true;
        }
        listActions.push(addToChildAction);
      }

      if (this.problemConfig.canShowInDropdown) {
        const createProblemAction = ticketActions.find(action => action.name === SIMILAR_TICKETS_ACTIONS.ASSOCIATE_PROBLEM);
        listActions.push(createProblemAction);
      }

      if (this.currentUser.hasAbility('edit_ticket_properties')) {
        const assignToAction = ticketActions.find(action => action.name === SIMILAR_TICKETS_ACTIONS.REASSIGN);
        listActions.push(assignToAction);
      }

      if (this.currentUser.hasAbility('merge_or_split_ticket')) {
        const mergeAction = ticketActions.find(action => action.name === SIMILAR_TICKETS_ACTIONS.MERGE);
        listActions.push(mergeAction);
      }

      return listActions;
    }

    /**
     * Actions to show in the "More" dropdown: from index 4 onwards, excluding Re-assign
     * (Re-assign stays in the primary row as AssignTo). Used to avoid showing an empty dropdown
     * when the only action beyond the first 3 is Re-assign.
     */
    get moreDropdownActions() {
      return this.similarTicketActions
        .slice(3)
        .filter((action) => action.name !== SIMILAR_TICKETS_ACTIONS.REASSIGN);
    }

    get noSuggestedTickets() {
        return this.unresolvedSimilarIncidents.length === 0 && this.resolvedSimilarIncidents.length === 0;
    }

    get isCopilotSidebarEnabled() {
      return this.currentUser.isCopilotSidebarEnabled(this.ticketModel);
    }

    @action
    selectAllRows() {
        let isAllSelected = this.selectAllState.value;
        this.selectedList = A([]);
        if (isAllSelected) {
            this.currentTabIncidents.forEach(item => {
                set(item, 'selected', false);
            });
        } else {
            this.currentTabIncidents.forEach((item) => {
                this.selectedList.pushObject(item);
                set(item, 'selected', true);
            });
        }
    }

    @action
    showRemainingUnresolved() {
        this.showOnlyRecentUnresolved = false;
        this.isLastRecentTicketDownvoted = false;
    }

    @action
    onTabSelect(oldTab, newTab) {
      const payload = this.freddyAddons.getTicketMetricsPayload(this.ticketModel.id, 'similar_incident_suggester', `${newTab.name}_tab_clicked`);
      this.freddyAddons.logMetricsApi.perform({ path: '/similar_incident_suggester/click', payload });
      this.currentTab = newTab.name;
    }

    preSelectRelatedTicketsTab() {
      if (this.router.currentRoute?.queryParams?.similar_tickets_tab === 'resolved') {
        this.currentTab = SIMILAR_TICKETS_TABS.resolved;
        this.router.replaceWith({ queryParams: { similar_tickets_tab: null } });
      }
    }

    get showTicketCardCheckBox() {
      if (this.currentTab === this.SIMILAR_TICKETS_TABS.unresolved && this.similarTicketActions.length) {
        return true;
      }
      return false
    }

    @action
    onTicketSelect(item) {
        if (item.selected) {
            this.selectedList.removeObject(item);
            set(item, 'selected', false);
        } else {
            this.selectedList.pushObject(item);
            set(item, 'selected', true);
        }
    }

    @action
    resetSelectedList() {
      this.selectedList = A([]);
      this.currentTabIncidents.forEach(item => {
        set(item, 'selected', false);
      });
    }

    @(task(function* () {
        const similarTicketSuggestions = this.args.similarTicketSuggestions;
        let allSimilarIncidents = [
            ...similarTicketSuggestions.resolved,
            ...similarTicketSuggestions.unresolved
        ];

        if (!allSimilarIncidents.length) {
          this.unresolvedSimilarIncidents = [];
          this.resolvedSimilarIncidents = [];
					return;
				}

        try {
          let response = yield this.similarTickets.getSimilarTicketDetails(this.ticketModel, { ticket_ids: allSimilarIncidents.join() });
            let similarTickets = this.transformRelatedTicketsData(response);

            /** Once fetched, fetch upvote/downvote value for all similar tickets present */
            
            const allTicketIds = similarTickets.map(ticket => ticket.id);
            this.freddyFeedback.fetchFeedbacksForIds(allTicketIds, this.ticketModel.id);
            

            this.unresolvedSimilarIncidents = similarTickets.filter((t) => similarTicketSuggestions.unresolved.includes(t.id));
            this.resolvedSimilarIncidents = similarTickets.filter((t) => similarTicketSuggestions.resolved.includes(t.id));

            let unresolvedRecentCount = this.getRecentTickets(this.unresolvedSimilarIncidents).length;
            if (unresolvedRecentCount > 0 && unresolvedRecentCount !== this.unresolvedSimilarIncidents.length) {
                // If there are no unresolved tickets from the last 7 days, show all the unresolved tickets
                // If there are some unresolved tickets from the last 7 days, initially list only those, show remaining when "show older tickets" is clicked
                // If all the unresolved tickets are from the last 7 days, show all the unresolved tickets
                this.showOnlyRecentUnresolved = true;
            }

            this.tabs = [
                { name: SIMILAR_TICKETS_TABS.unresolved, count: this.unresolvedSimilarIncidents.length },
                { name: SIMILAR_TICKETS_TABS.resolved, count: this.resolvedSimilarIncidents.length }
            ];

            /** On page load, if no unresolved tickets, autoswitch to resolved tab. On downvote, if last ticket removed, don't autoswitch tabs */
            if (this.freddyFeedback.lastDownvotedEntityId === null) {
              this.currentTab = this.unresolvedSimilarIncidents.length === 0 ? SIMILAR_TICKETS_TABS.resolved : SIMILAR_TICKETS_TABS.unresolved;
              this.preSelectRelatedTicketsTab();
            }
        } catch (error) {
          this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        }
    }).drop()) fetchSimilarTickets;

    @(task(function* (updatedIds) {
      let response = yield this.ticketModel.similarIncidentsInfo({ ticket_ids: updatedIds.join() });
      let updatedSimilarTickets = this.transformRelatedTicketsData(response);
      updatedSimilarTickets.forEach(ticket => {
        let ticketToUpdate = this.unresolvedSimilarIncidents.find((s) => s.id === ticket.id);
        setProperties(ticketToUpdate, { ...ticket })
      });
    }).drop()) fetchUpdatedSimilarTickets;

    /**
     * Update Similar Tickets
     */
    @action
    updateSimilarTickets() {
      let updatedIds = this.selectedList.map((ticket) => ticket.id);
      this.fetchUpdatedSimilarTickets.perform(updatedIds);
    }

    @action
    onDownvote() {
      if (this.currentTab === SIMILAR_TICKETS_TABS.unresolved) {
        const unresolvedRecentTickets = this.getRecentTickets(
          this.unresolvedSimilarIncidents
        );
        this.isLastRecentTicketDownvoted =
          unresolvedRecentTickets.length === 1 &&
          unresolvedRecentTickets[0].id ===
            this.freddyFeedback.lastDownvotedEntityId;
      }

      this.args.onDownvoteTicket?.();
			this.fetchSimilarTickets.perform();
    }

    transformRelatedTicketsData(similarTickets) {
        return similarTickets.map((similarTicket) => {
            let responderName = '';
            if (similarTicket.responder_id) {
                responderName = this.store.peekRecord('agent', similarTicket.responder_id)?.name;
            }
            return {
                id: similarTicket.id,
                displayId: similarTicket.id, // For TicketSummaryModal
                archived: similarTicket.archived,
                humanDisplayId: similarTicket.human_display_id,
                subject: similarTicket.subject,
                dueBy: similarTicket.due_by,
                requester: similarTicket.requester,
                status: similarTicket.status,
                priority: similarTicket.priority,
                state: similarTicket.state,
                createdAt: similarTicket.created_at,
                workspaceId: similarTicket.workspace_id,
                responderName: responderName,
                slaPaused: similarTicket.status_stop_sla_timer,
                relatedTicketsCount: similarTicket.related_tickets_count,
                problemsCount: similarTicket.problems_count,
            }
        });
    }

  /**
   * Click handler for the Similar tickets Actions
   * @param {Object} action Similar Ticket Action
   */
  @action clickSimilarTicketAction(action) {
    switch (action.name) {
      case SIMILAR_TICKETS_ACTIONS.ADD_TO_CHILD:
      case SIMILAR_TICKETS_ACTIONS.ADD_AS_CHILD_TICKET:
      case SIMILAR_TICKETS_ACTIONS.ADD_AS_PARENT_TICKET:
        this.performSimilarTicketAction(action, this.successErrorMessages[action.name].successMsg);
        break;
      case SIMILAR_TICKETS_ACTIONS.ASSOCIATE_PROBLEM: {
        const isTicketsHasProblemAssociated = [...this.selectedList].every(ticket => ticket.problemsCount > 0);
        if (isTicketsHasProblemAssociated) {
          const errMsg = this.selectedList.length === 1 ? 'fs.bulk_actions.error_heading.single_incident_association_exists' : 'fs.bulk_actions.error_heading.multiple_incident_association_exists';
          this.flashMessages.danger(this.intl.t(errMsg));
        } else {
          this.showCreateProblemModal = true;
        }
        break;
      }
      case SIMILAR_TICKETS_ACTIONS.MERGE:
				this.mergeEntitiesModal = true;
        break;
    }
  }

  /**
   * Performs the asynchronous calls based on similar tickets actions
   * @param {Object} action Similar Ticket Action
   * @param {string} successMsg Success Message
   * @param {string} url
   * @param {Function} cb Callback Function
   */
  async performSimilarTicketAction(action, successMsg, url = '', cb = false) {
    try {
      const res = await this.fetchActionResponse(action, url);
      if (res?.success === 'partial') {
        this.args.handlePartialSuccess(res.errors, res.failed_count, [...this.selectedList, this.ticketModel], false);
      } else {
        successMsg && this.flashMessages.success(successMsg);
      }
      cb && cb(res);
      this.updateSimilarTickets();
      this.resetSelectedList();
    } catch (error) {
      const errorObj = error?.errors && error.errors[0];
      if (errorObj?.code === 'invalid_value') {
        this.flashMessages.danger(error.errors[0].message);
      } else if (errorObj?.status == HTTP_STATUS_CODES.InternalServerError) {
        this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
      } else {
        this.flashMessages.danger(this.intl.t('fs.errors.not_allowed_to_perform_action'));
      }
    }
  }

  /**
   * To fetch the Async function to based on action
   * @param {Object} action Similar Ticket Action
   * @param {string} url
   * @returns Returns the async function to handle the actions
   */
  async fetchActionResponse(action, url) {
    switch (action.name) {
      case SIMILAR_TICKETS_ACTIONS.ADD_TO_CHILD:
      case SIMILAR_TICKETS_ACTIONS.ADD_AS_CHILD_TICKET:
        return this.args.associateSimilarTickets(this.selectedList, false);
      case SIMILAR_TICKETS_ACTIONS.ADD_AS_PARENT_TICKET:
        return this.args.associateSimilarTickets(this.selectedList, true);
      case SIMILAR_TICKETS_ACTIONS.ASSOCIATE_PROBLEM: {
        const body = { item_ids: [...this.selectedList.map(ticket => +ticket.id), +this.ticketModel.id], handle_partial_failure: true };
        return this.fetch.request(url, { method: 'PUT', body });
			}
      case SIMILAR_TICKETS_ACTIONS.MERGE:
        // create Merge code goes here
        break;
    }
  }

  get consolidatedTicketListIds() {
    return [...this.selectedList, this.ticketModel].map(ticket => +ticket.id);
  }

  /**
   * Callback from AssignTo component: `bulkFailedItemsInfo` & `bulkSelectedItems` is passed here
   */
  @action
  onReassignFailureUpdate(...params) {
    this.reassignError[params[0]] = params[1];
  }

  /**
   * Callback from AssignTo component: triggered when ticket link on error toaster is clicked
   */
  @action
  showReassignPartialError() {
    let failedTicketsListData = {};
    this.reassignError.bulkFailedItemsInfo.forEach(errorInfo => {
      let ticketsList = [];
      errorInfo.ids.forEach(ticketId => {
        let failedTicket = this.reassignError.bulkSelectedItems.find((t) => t.id === ticketId);
        ticketsList.push(failedTicket)
      });
      const errorHeading = this.intl.t(`fs.bulk_actions.error_heading.${errorInfo.code}`, {count: errorInfo.ids.length});
      failedTicketsListData[errorHeading] = ticketsList;
    });
    this.args.openFailedTicketsSlider(failedTicketsListData);
  }

  /**
   * Finding tickets created in last 7 days
   */
  getRecentTickets(tickets) {
    let cutoffDate = new Date();
    cutoffDate.setDate(cutoffDate.getDate() - RECENT_TICKETS_DAYS);
    return tickets.filter(item => {
      let createdAtDate = new Date(item.createdAt);
      return createdAtDate >= cutoffDate;
    });
  }

  @action
  updateModal(...params) { // [attr, value]
    set(this, params[0], params[1]);
  }

  get mergeTicketsList() {
    const mergeTicketsList = [];
    // mergeTicketsList should be in model format to support multiworkspace icon render
    this.selectedList.forEach(ticket => mergeTicketsList.push(this.store.peekRecord('ticket', ticket.id)));
    return A([this.ticketModel, ...mergeTicketsList]);
  }

  @action
  mergeSuccessCallback(primaryTicketId) {
    if(primaryTicketId !== this.ticketModel.displayId) {
      this.router.transitionTo('tickets.show.index', primaryTicketId);
    } else {
      this.showMergeTicketsSlider = false;
      getOwner(this).lookup('route:tickets.show.index').refresh();
    }
	}

  get associationPermissions() {
    return generateAssociationsPermissions({
      parentModel: this.args.ticketModel,
      currentAccount: this.currentAccount,
      currentUser: this.currentUser,
      projectService: this.projectService
    });
  }

  get problemConfig() {
    const associationConfigs =  generateAssociationsConfig({
      intl: this.intl,
      parentModel: this.args.ticketModel,
      permissions: this.associationPermissions,
      moment: this.moment,
      currentAccount: this.currentAccount,
      currentUser: this.currentUser,
      projectService: this.projectService
    });
    const problemConfig = associationConfigs.find(config => config.subModuleName === PROBLEM_CONFIG_SUB_MODULE );
    return problemConfig;
  }

  /**
   * Handle Custom Association for associating multiple tickets to a single problem
   * @param {Object} problemModel Problem Model
   * @param {boolean} isExisting Whether the association is from New problem/Existing Problem list
   */
  @action async handleCustomAssociation(problemModel, isExisting) {
    const successMsg = isExisting
      ? this.intl.t(`fs.common.modules.associations.link_message_${PROBLEM_CONFIG_SUB_MODULE}`)
      : this.intl.t(`fs.common.modules.associations.${PROBLEM_CONFIG_SUB_MODULE}_created_and_linked`);
    if (isExisting) {
      const cb = (response) => {
        this.store.pushPayload(response);
        this.updateAssociatedItemsList(problemModel, response);
      }
      const url = `problems/${problemModel.id}/tickets/associate`;
      const problemAction = this.similarTicketActions.find(item => item.name === SIMILAR_TICKETS_ACTIONS.ASSOCIATE_PROBLEM);
      this.performSimilarTicketAction(problemAction, successMsg, url, cb);
    } else {
      successMsg && this.flashMessages.success(successMsg);
      this.updateAssociatedItemsList(problemModel, {});
      this.updateSimilarTickets();
      this.resetSelectedList();
    }
  }

  @action
  updateAssociatedItemsList(problemModel, response) {
    let isMainTicketProblemAssFailed;
    if (response?.success === 'partial') {
      response.errors.forEach(errorInfo => {
        errorInfo.ids.includes(+this.ticketModel.id) ? isMainTicketProblemAssFailed = true : isMainTicketProblemAssFailed = false;
      })
    }
    if (this.args.additionalOps?.associationCallbacks?.linkAssociateItem && !isMainTicketProblemAssFailed) {
      this.args.additionalOps.associationCallbacks.linkAssociateItem(this.problemConfig.subModuleName, problemModel, this.problemConfig);
    }
    this.showCreateProblemModal = false;
  }
}

