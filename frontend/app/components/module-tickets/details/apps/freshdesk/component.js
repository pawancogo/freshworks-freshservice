import Component from '@glimmer/component';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import InfinityModel from 'ember-infinity/lib/infinity-model';
import { PAGINATION } from 'freshservice/constants/tickets/conversation';
import { INTEGRATED_RESOURCE_PROPERTIES } from 'freshservice/constants/tickets/details';
import { FRESHDESK, WIDGET_ID_BY_NAME } from 'freshservice/constants/widgets-sidebar/common';
import { scrollToAccordionContainer } from 'freshservice/utils/common';

const ExtendedInfinityModel = InfinityModel.extend({
    canLoadMore: true,
    afterInfinityModel(notes) {
        let loadedAny = notes.get('length') > 0;
        this.canLoadMore = loadedAny;
    }
});

export default class ModuleTicketsDetailsAppsFreshdeskComponent extends Component {
    TICKET_PROPERTIES = INTEGRATED_RESOURCE_PROPERTIES;
    
    @service store;
    @service infinity;
    @service nativeIntegration;

    @tracked ticket = null;
    @tracked notes = (this.ticket.convVisibility === 'NONE') ? [] : null;
    @tracked toggleModal = false;
    @tracked showAllProperties = this.ticket.visibleFieldsLength > 4;
    scrollToContainer = scrollToAccordionContainer;

    constructor() {
		super(...arguments);
	}

	get freshdeskWidgetId() {
		return WIDGET_ID_BY_NAME[FRESHDESK];
	}

    @(task(function* () {
        this.ticket = yield this.store.findRecord('ticket-freshdesk', this.args.model.id);
        Object.assign(this.ticket.resolvedProperties, {responder_id: this.ticket.agent});
        if (!this.ticket.resolvedFieldsMap.subject.displayed_to_customers) {
            this.ticket.subject = '';
        }
    }).drop()) loadFreshDeskTicket;

    @(task(function * () {
        const params = {
            id: this.ticket.id,
            startingPage: PAGINATION.DEFAULT_PAGE,
            perPage: PAGINATION.RECORDS_PER_PAGE,
        };
        this.notes = yield this.infinity.model('ticket-freshdesk-conversation', params, ExtendedInfinityModel);
    })) loadFreshDeskTicketNotes;

    @action
    loadMoreNotes(notes) {
        if(notes.canLoadMore)
            this.infinity.infinityLoad(notes);
    }

    @action
    toggleModalValue() {
        !this.notes && this.loadFreshDeskTicketNotes.perform();
        this.toggleModal = !(this.toggleModal);
    }

    @action
    toggleShowAllProperties() {
        this.showAllProperties = false;
    }

    @action
    fetchFreshDeskTicket() {
        this.args.model.fdTicketId && !this.ticket && this.loadFreshDeskTicket.perform();
    }
}
