import { create, isVisible, clickable, text } from 'ember-cli-page-object';

export default create({
    quickActionsMajorIncidentWrapperExists: isVisible('.major-incident-toggle'),
    promoteMajorIncidentButtonExists: clickable('[data-test-id="major-incident-toggle-button"]'),
    demoteButtonExists: clickable('[data-test-id="demote_major-incident-button"]'),
    promoteConfirmationText: text('.promote_demote_confirmation_message_box h2'),
    demoteConfirmationText: text('.promote_demote_confirmation_message_box h2'),
})