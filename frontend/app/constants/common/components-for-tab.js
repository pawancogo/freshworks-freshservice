import { TICKET_DETAILS_TAB_COMPONENTS, TICKET_FREDDY_SUGGESTIONS_TAB_COMPONENTS, RELATED_TICKETS_TAB_COMPONENTS, APPROVALS, RESOLUTION_NOTES_TAB } from 'freshservice/constants/tickets/details';
import { CLIENT_DETAILS_TAB_COMPONENTS } from 'freshservice/constants/clients/details';
import { DETAILS_TAB_COMPONENTS } from 'freshservice/constants/common/details/tabs/main';

const COMPONENTS_FOR_TABS = {
    'problem-details': DETAILS_TAB_COMPONENTS('problem'),
    'change-details': DETAILS_TAB_COMPONENTS('change'),
    'release-details': DETAILS_TAB_COMPONENTS('release'),
    'ticket_details': TICKET_DETAILS_TAB_COMPONENTS,
    'ticket_freddy_suggestion': TICKET_FREDDY_SUGGESTIONS_TAB_COMPONENTS,
    'related_tickets': RELATED_TICKETS_TAB_COMPONENTS,
    'client_details': CLIENT_DETAILS_TAB_COMPONENTS,
}

const TAB_WITH_NOTIFICATION = {
    ticket_details: [APPROVALS, RESOLUTION_NOTES_TAB],
    'change-details': [APPROVALS]
};

export { COMPONENTS_FOR_TABS, TAB_WITH_NOTIFICATION };
