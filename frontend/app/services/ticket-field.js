import Service, { inject as service } from '@ember/service';
import { computed } from '@ember/object';
import { URLS } from 'freshservice/constants/ticket';
import { A } from '@ember/array';

/**
 * Deprecation Warning : Usage of `frontend/app/services/module-fields.js` is advised instead.
 */
export default class TicketFieldService extends Service {
    @service fetch;
	@service intl;
    @service flashMessages;
    @service('request-header') requestHeaderService;

    constructor() {
        super(...arguments);
        this.ticketFields = [];
    }
    
    async getStatus() {
        if (!this.ticketFields.length) {
            await this.fetchTicketFields();
            return this.statusMap;
        } else {
            return this.statusMap;
        }
    }

    async getField(fieldName) {
        if (!this.ticketFields.length) {
            await this.fetchTicketFields();
        }
        return A(this.ticketFields).findBy('name', fieldName );
    }

    /**
     * get status field based on ticketfield values
     */
    @computed('ticketFields')
    get status() {
        const statusField = this.ticketFields.find(ticketField => {
            return ticketField.name === 'status';
        });
        return (statusField && statusField.choices) || [];
    }

    /**
     * get statusmap field based on status values
     */
    @computed('status')
    get statusMap() {
        let statusMap = {};
        statusMap = this.status.reduce((accumulator, choice) => {
            accumulator[choice.id] = choice.value;
            return accumulator;
        }, {});
        return statusMap;
    }
    
    /**
     * Trigger API call to fetch ticket field
     */
    async fetchTicketFields() {
        try {
            let formFields = await this.fetch.request(URLS.TICKET_FORM_FIELDS, {
                method: 'GET',
                headers: this.requestHeaderService.headers
            }, true).then(res => res.json());
            this.ticketFields = formFields?.ticket_fields || null;
        } catch(error) {
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        }
        
    }
}