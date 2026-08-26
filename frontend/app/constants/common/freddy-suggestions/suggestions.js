import { FREDDY_SIMILAR_SUGGESTIONS_CONFIG as TICKETS_FREDDY_SIMILAR_SUGGESTIONS_CONFIG} from 'freshservice/constants/tickets/details';
import { SUMMARY_MODAL_CHANGE_CONFIG } from 'freshservice/constants/changes/common';
import { generateAssociationsConfig as generateChangeAssociationsConfig, generateAssociationsPermissions as generateChangeAssociationsPermissions, LINKED_ASSOCIATIONS as LINKED_ASSOCIATIONS_FOR_CHANGE } from 'freshservice/constants/changes/associations';
import { generateAssociationsConfig as generateTicketAssociationsConfig, generateAssociationsPermissions as generateTicketAssociationsPermissions } from 'freshservice/constants/tickets/associations';

const FREDDY_SUGGESTIONS_CONFIG_BY_MODULE = {
	ticket: TICKETS_FREDDY_SIMILAR_SUGGESTIONS_CONFIG
};

const SUMMARY_MODAL_CONFIG_BY_MODULE = {
    change: SUMMARY_MODAL_CHANGE_CONFIG
};

const generateAssociationsConfig = {
    change: generateChangeAssociationsConfig,
    ticket: generateTicketAssociationsConfig
};

const generateAssociationsPermissions = {
    change: generateChangeAssociationsPermissions,
    ticket: generateTicketAssociationsPermissions
};

const LINKED_ASSOCIATIONS = {
    change: LINKED_ASSOCIATIONS_FOR_CHANGE
};

const AUTO_TRANSLATE_OPTED_IN = 'auto_translate_opted_in';
const AUTO_TRANSLATE_OPTED_OUT = 'auto_translate_opted_out';

export {
    FREDDY_SUGGESTIONS_CONFIG_BY_MODULE,
    SUMMARY_MODAL_CONFIG_BY_MODULE,
    generateAssociationsConfig,
    generateAssociationsPermissions,
    LINKED_ASSOCIATIONS,
    AUTO_TRANSLATE_OPTED_IN,
    AUTO_TRANSLATE_OPTED_OUT,
}