import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import InfinityModel from 'ember-infinity/lib/infinity-model';

import { SERVICE_REQUEST_TICKET_PREFIX } from "freshservice/constants/app-constants";
import { SR_TYPES, SR_TYPE_IDS, TICKET_TYPE_MAPPING } from 'freshservice/constants/ticket';
import {
    SR_STARTINGPAGE,
    SR_PERPAGE,
    TICKETSTATUSCODE,
    FILTERS_LABELS
 } from 'freshservice/constants/purchase-orders/details';

//SR => Service Request
const SR_TICKET_CUSTOM_MODEL = 'service-request-custom-model';
const MIN_SR_SEARCH_INPUT_LEN = 2;

const ExtendedInfinityModel = InfinityModel.extend({
  canLoadMore: true,
  afterInfinityModel(tickets) {
    let loadedAny = tickets.get('length') > 0;
    this.set('canLoadMore', loadedAny);
  }
});

export default class PoAssociations extends Component {
    @service intl;
    @service store;
    @service fetch;
    @service router;
    @service infinity;
    @service currentUser;
    @service flashMessages;
    @service ticketField;
    @service emberInfinityCustomStore;
    @service currentAccount;

    @tracked deleteAssociatedServiceRequestModal = false;
    @tracked deleteAssociatedServiceRequestObj = null;
    @tracked noServiceRequestToAssociate = false;
    @tracked noTicketsSelected = false;
    @tracked serviceRequestList =  null;
    @tracked toggleModal = false;
    @tracked searchResults = [];
    @tracked associatedSRList = [];
    @tracked searchTerm = '';
    @tracked statusMap = null;

    defaultFilter = 'active';
    @tracked currentFilterStatusOption = this.defaultFilter;
    filters = FILTERS_LABELS;

    currentPage = SR_STARTINGPAGE;
    serviceRequestTicketPrefix = SERVICE_REQUEST_TICKET_PREFIX;
    ticket_ids = [];
    ticketStatusMapping = TICKETSTATUSCODE;

    statusActions = this.args.model.purchaseOrder.statusActions;
    workspaceId = this.args.model.purchaseOrder.workspaceId;

    get noAssociatedSR() {
        return !this.associatedSRList.length && !this.toggleModal;
    }

    constructor() {
        super(...arguments);
        this.fetchAssosiatedSRTicket.perform();
        this.getStatus();
    }

    async getStatus() {
        this.statusMap = await this.ticketField.getStatus();
    }

    closeModelAndResetProperty() {
        this.noTicketsSelected = false;
        this.toggleModal = false;
        this.searchTerm = '';
        this.ticket_ids = [];
    }

    get hasTicketArchivalFeature() {
        return this.currentAccount.hasTempFeature('ticket_archival');
    }

    get canAssociate() {
        return (this.currentUser.hasAbilities(['create_and_edit_purchase_orders'], this.workspaceId)
            && this.currentUser.hasAbilities(['manage_tickets']))
            && this.statusActions.associations;
    }

    _getTicketPrefix(ticketType) {
        const mapping = TICKET_TYPE_MAPPING[ticketType];
        return mapping ? `#${mapping.prefix}-` : SERVICE_REQUEST_TICKET_PREFIX;
    }

    /**
     * Transform the response and use only required fields
     * @param {Array} serviceRequestTickets;
     */
    transformSRTicketsData(serviceRequestTickets) {
        return serviceRequestTickets.map((serviceRequestTicket) => {
            const ticketType = serviceRequestTicket.ticket_type || serviceRequestTicket.type;
            return {
                id: serviceRequestTicket.display_id || serviceRequestTicket.id,
                subject: serviceRequestTicket.subject,
                status: serviceRequestTicket.status,
                type: ticketType,
                ticketPrefix: this._getTicketPrefix(ticketType)
            }
        });
    }

    // Filter unassociated service request tickets
    filterServiceRequestTickets(associatedSRList, ServiceRequestTickets) {
        return ServiceRequestTickets.filter(ticket => {
            return associatedSRList.every(associatedSR => associatedSR.display_id != ticket.display_id);
        });
    }

    setWorkspace(tickets) {
        if (this.currentAccount.isMultiWorkspaceMode) {
            tickets.forEach(ticket => {
                if (ticket.workspace_id) ticket['workspace'] = this.store.peekRecord('workspace', ticket.workspace_id);
            });
        }
    }

    @(task(function*() {
        let type = this.currentFilterStatusOption;
        let response =  yield this.args.model.purchaseOrder.getAssosiatedSRTickets({page: 1, per_page: 100, type});
        response.tickets.forEach(ticket => {
            ticket.ticketPrefix = this._getTicketPrefix(ticket.ticket_type);
        });
        this.setWorkspace(response.tickets);
        this.associatedSRList = response.tickets;
    }).drop()) fetchAssosiatedSRTicket;

    @(task(function*(url) {
        let response,
            ticketsList = [],
            isPublicUrl = false,
            options = {
                method: 'GET',
            };

        this.currentPage = SR_STARTINGPAGE;
        do {
            let tickets;
            response = yield this.fetch.request(url, options, isPublicUrl);
            response = response.tickets || response;
            tickets = this.filterServiceRequestTickets(this.associatedSRList, response);
            ticketsList = [...ticketsList, ...tickets];
            url = url.replace(`page=${this.currentPage}` , `page=${this.currentPage + 1}`);
        } while (response.length == SR_PERPAGE && ticketsList.length < SR_PERPAGE && this.currentPage++);

        let transformedData = this.transformSRTicketsData(ticketsList);
        this.emberInfinityCustomStore.flushRecords(SR_TICKET_CUSTOM_MODEL);
        this.emberInfinityCustomStore.pushRecords(SR_TICKET_CUSTOM_MODEL, transformedData);

        let serviceRequestList = yield this.infinity.model(
            SR_TICKET_CUSTOM_MODEL, {
                perPage: SR_PERPAGE,
                startingPage: SR_STARTINGPAGE,
                store: this.emberInfinityCustomStore,
            }, ExtendedInfinityModel);

        if(!this.toggleModal) {
            this.toggleModal= true;
            this.noServiceRequestToAssociate = !serviceRequestList.length;
        }
        this.setWorkspace(serviceRequestList);
        this.serviceRequestList = serviceRequestList;
    }).restartable()) loadServiceRequestModel;


    @action
    async loadMoreServiceRequest(serviceRequest) {
        let url;
        let options = {
            method: 'GET',
        };
        if(this.searchTerm) {
            url = `search/tickets_global_search?query="ticket_type_id:${SR_TYPE_IDS.join(',')}"&search_term="${this.searchTerm}"&page=${this.currentPage + 1}&per_page=${SR_PERPAGE}`
        } else {
            url = this._constructServiceRequestUrl('tickets', this.currentPage + 1, SR_PERPAGE);
        }
        let isPublicUrl = false;
        let response = await this.fetch.request(url, options, isPublicUrl);
        let transformedData = this.transformSRTicketsData(response.tickets || response);

        this.emberInfinityCustomStore.pushRecords(SR_TICKET_CUSTOM_MODEL, this.filterServiceRequestTickets(this.associatedSRList, transformedData));
        this.infinity.infinityLoad(serviceRequest);
        this.currentPage = this.currentPage + 1;
    }

    @action
    applyFilter(filter, dropdown) {
        this.currentFilterStatusOption = filter;
        dropdown.actions.close();
        this.fetchAssosiatedSRTicket.perform();
    }

    @action
    openLegacyUrl(displayId) {
        if(this.currentUser.hasAbilities(['manage_tickets'])) {
            this.router.transitionTo('tickets.show.index', displayId);
        }
    }

    @action
    onClickSRCheckbox(serviceRequestId, targetElm) {
        if(this.noTicketsSelected) this.noTicketsSelected = false;
        if(targetElm.target.checked) {
            this.ticket_ids.push(serviceRequestId);
        } else {
            this.ticket_ids = this.ticket_ids.filter((id) => id != serviceRequestId)
        }
    }

    @action
    async associateServiceRequest() {
        if(!this.ticket_ids.length) {
            this.noTicketsSelected = true;
            return;
        }
        try {
            let response  = await this.args.model.purchaseOrder.assosiateSRTickets({ "ticket_ids": this.ticket_ids});
            response.tickets.forEach(ticket => {
                ticket.ticketPrefix = this._getTicketPrefix(ticket.ticket_type);
            });
            this.setWorkspace(response.tickets);
            if (this.hasTicketArchivalFeature && this.currentFilterStatusOption !== this.defaultFilter) {
                //  If the user is on archived filter view, view needs to be updated to default
                this.currentFilterStatusOption = this.defaultFilter;
                this.fetchAssosiatedSRTicket.perform();
            } else {
                this.associatedSRList = [...response.tickets, ...this.associatedSRList];
            }
            this.flashMessages.success(this.intl.t('fs.purchase_orders.details.associations_tab.sr_associated'));
            this.closeModelAndResetProperty();
        } catch(err) {
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        }
    }

    @action
    removeAssociation(associatedServiceRequest) {
        this.deleteAssociatedServiceRequestModal = true;
        this.deleteAssociatedServiceRequestObj = associatedServiceRequest;
    }

    @action
    async deleteAssociatedServiceRequest() {
        let params = this.router.currentRoute.params
        let poId = params["po_id"];
        let options = {
            method: 'DELETE',
        };
        let url = `purchase_orders/${poId}/tickets?ticket_ids=${this.deleteAssociatedServiceRequestObj.display_id}`;
        let isPublicUrl = false;
        try {
            await this.fetch.request(url, options, isPublicUrl);
            this.associatedSRList = this.associatedSRList.filter(sr => sr.display_id != this.deleteAssociatedServiceRequestObj.display_id);
            this.flashMessages.success(this.intl.t('fs.purchase_orders.details.associations_tab.sr_dissociated'));
        } catch {
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        } finally {
            this.deleteAssociatedServiceRequestModal = false;
        }
    }

    _constructServiceRequestUrl(endPoint, page = SR_STARTINGPAGE, perPage = SR_PERPAGE, searchText = '') {
        const queryParams = {
            page,
            'per_page': perPage
        };
        if (endPoint === 'tickets') {
            queryParams['query_hash'] = `[{"value":${JSON.stringify(SR_TYPES)},"condition":"ticket_type","operator":"is_in","type":"default"}]`;
        }
        else if (endPoint === 'search/tickets_global_search') {
            queryParams['query'] = `"ticket_type_id:${SR_TYPE_IDS.join(',')}"`;

            if (searchText && searchText.length >= MIN_SR_SEARCH_INPUT_LEN) {
                queryParams['search_term'] = `"${searchText}"`;
            }
            else {
                return;
            }
        }
        const queryString = Object.keys(queryParams)
          .map(key => `${key}=${queryParams[key]}`)
          .join("&");
        return `${endPoint}?${queryString}`;
    }




    @action
    async openSRModal() {
        const url = this._constructServiceRequestUrl('tickets');
        this.loadServiceRequestModel.perform(url);
    }

    @action
    modalCloseCallBack() {
        this.closeModelAndResetProperty();
    }

    @action
    triggerSearch(searchText) {
        let url;
        if(this.noTicketsSelected) this.noTicketsSelected = false;
        if(searchText === this.searchTerm) return;
        let endPoint = searchText ? 'search/tickets_global_search' : 'tickets';
        url = this._constructServiceRequestUrl(endPoint, SR_STARTINGPAGE, SR_PERPAGE, searchText);
        if(url) {
            this.loadServiceRequestModel.cancelAll();
            this.loadServiceRequestModel.perform(url);
            this.searchTerm = searchText;
            this.ticket_ids = [];
        }
    }

    @action
    handleClearOut() {
        this.triggerSearch('');
    }
}