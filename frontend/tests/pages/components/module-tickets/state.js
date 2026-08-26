import { create, isVisible, text } from 'ember-cli-page-object';


export default create({
    stateWrapperExists: isVisible('[data-test-id="ticket-state-wrapper"]'),
    overdueStateText: text('[data-test-id="ticket-state-overdue"]'),
    newStateText: text('[data-test-id="ticket-state-new"]'),
    customerRespondedStateValueExists: isVisible('.state-value'),
    customerRespondedStateText: text('[data-test-id="ticket-state-customer_responded_overdue"]'),
    elapsedStateStatusText: text('[data-test-id="ticket-state-elapsed"]'),
    customerRespondedStatusText: text('[data-test-id="ticket-state-customer_responded"]'),
    emptyStateExists: isVisible('[data-test-id="ticket-state-"]')
})