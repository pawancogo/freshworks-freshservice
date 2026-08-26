const NOTE_TYPES = [
{
	id: 'private',
	value: 'fs.tickets.conversations.private_note',
	label: 'fs.tickets.conversations.add_private_note',
	optionLabel: 'fs.tickets.conversations.private_note',
	icon: 'lock-white',
	dropdown_icon: 'lock',
	icon_class: 'private-note',
	description: 'fs.tickets.conversations.private_note_subtext'
},
{
	id: 'public',
	value: 'fs.tickets.conversations.public_note',
	label: 'fs.tickets.conversations.add_public_note',
	optionLabel: 'fs.tickets.conversations.public_note',
	icon: 'globe-white',
	dropdown_icon: 'globe',
	icon_class: 'public-note',
	description: 'fs.tickets.conversations.public_note_subtext'
}
];

const SOURCE_ID_TYPE_MAP = {
	'reply'   : 0,
	'forward' : 6,
	'note'    : 2
} 

const EDITOR_LOCATIONS_MAP = {
	"card": {
		'reply'   : 'fs.tickets.conversations.send',
		'forward' : 'fs.tickets.conversations.forward',
		'note'    : 'fs.form.button.update'
	},
	"ticket": {
		'reply'   : 'fs.tickets.conversations.send',
		'forward' : 'fs.tickets.conversations.forward',
		'note'    : 'fs.tickets.conversations.add_note'
	}
};

const EVENT_INSERT_CANNED_RESPONSE = 'insertCannedResponse';
const EVENT_INSERT_SOLUTION_DATA = 'insertSolutionData';
const EVENT_FREDDY_SUMMARY = 'insertFreddySummary';
const EVENT_INSERT_SOLUTION_URL = 'insertSolutionUrl';
const EVENT_INSERT_TEMPLATE_AND_SIGNATURE = 'insertTemplateAndSignature';
const EVENT_INSERT_QUOTED_TEXT = 'insertQuotedText'; 
const EVENT_INSERT_TEMPLATE = 'insertTemplate';
const EVENT_INSERT_SIGNATURE = 'insertSignature';
const EVENT_INSERT_NATIVE_INTEGRATION_DATA = "insertNativeIntegrationData";
const EMAILS_LIMIT = 49;
const SEARCH_CONSTANTS = {
	SEARCH_DEBOUNCE_MS: 350,
	SEARCH_REQUEST_OPTIONS: { method: 'GET' },
	SEARCH_REQUESTER_URL: `search/autocomplete/requesters?q=%@&qf=name`,
	SEARCH_AGENT_URL: `search/autocomplete/agents?q=%@&qf=name`,
	MIN_SEARCH_LENGTH: 2
};

const EMAIL_REGEX = /(\b[-a-zA-Z0-9.'-_~!$&()*+;=:%+]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,15}\b)/;
const SPECIAL_CHARACTERS_REGEX = /(?=.*([\x20-\x2F]|[\x3A-\x40]|[\x5B-\x60]|[\x7B-\x7E]))/;
const DOUBLE_QUOTES_REGEX = /".+"/;

const PAGINATION = {
  DEFAULT_PAGE: 1,
  RECORDS_PER_PAGE: 3
};

const INTEGRATED_RESOURCE_CONVERSATION_SOURCE_MAPPING = {
  0: 'email',
  2: 'note',
  8: 'forward_email'
}

const SOURCE_TYPES = (currentAccount) => {
	return {
		0: 'email',
		1: 'form',
		2: 'note',
		3: 'status',
		4: 'meta',
		5: currentAccount?.hasTempFeature?.('csat_survey_serv') ? 'ss_feedback' : 'feedback',
		6: 'forward_email',
		7: 'document'
	}
}

const CONVERSATION_COMPONENTS_PATH_CONFIG = {
	0: 'module-tickets/details/conversation-cards/reply',
	2: 'module-tickets/details/conversation-cards/note',
	8: 'module-tickets/details/conversation-cards/note',
	5: 'module-tickets/details/conversation-cards/feedback',
	6: 'module-tickets/details/conversation-cards/forward',
	7: 'module-tickets/details/conversation-cards/document'
}

const CONVERSATION_ACTIONS_HASH = {
	"reply" : {
		"name"		: "reply",
		"actionName": 'replyNote',
		"icon"		: "reply-black",
		"title"		: "fs.tickets.conversations.reply"
	},
	"forward": {
		"name": "forward",
		"actionName": 'forwardNote',
		"icon": "forward-black",
		"title": "fs.tickets.conversations.forward"
	},
	"split": {
		"name": "split",
		"actionName": 'splitNote',
		"icon": "split",
		"title": "fs.tickets.conversations.split_note"
	},
	"edit": {
		"name": "edit",
		"actionName": 'editNote',
		"icon": "edit",
		"title": "fs.common.edit"
	},
	"delete": {
		"name": "delete",
		"actionName": 'deleteNote',
		"icon": "delete",
		"title": "fs.common.delete"
	}
}

const CONV_PER_PAGE = 30;
const CONV_FIRST_LOAD_PER_PAGE = 3;
const FEEDBACK_CONV_TYPE = 5;
const NOTE_SOURCE_ID = 2;
const CONTEXTUAL_COLLAB_NOTE_SOURCE_ID = 8;

const EVENT_DELAY = 300;

const EMPTY_PLACEHOLDER =  "<p><br /></p>";

const EDITOR_FIELD_SELECTOR = ".ticket-editor-field.{fieldType}-field-wrapper.{editorType}-editor input";
const CONV_CONTAINER_CLASS = 'ticket-conversation-card--desc-text';

// Freddy constants for conversation initiator types
const FREDDY_SUMMARY_CONVO_TYPE = 'freddy_ticket_summary';
const FREDDY_SOL_CONVO_TYPE = 'freddy_sol_summary';

export {
	NOTE_TYPES,
	SEARCH_CONSTANTS,
	EMAIL_REGEX,
	SOURCE_ID_TYPE_MAP,
	EDITOR_LOCATIONS_MAP,
	EVENT_INSERT_CANNED_RESPONSE,
	EVENT_INSERT_SOLUTION_DATA,
	EVENT_INSERT_SOLUTION_URL,
	EVENT_INSERT_TEMPLATE_AND_SIGNATURE,
	EVENT_INSERT_QUOTED_TEXT,
	EVENT_INSERT_TEMPLATE,
	EVENT_FREDDY_SUMMARY,
	EVENT_INSERT_SIGNATURE,
	EVENT_INSERT_NATIVE_INTEGRATION_DATA,
	SOURCE_TYPES,
	CONVERSATION_ACTIONS_HASH,
	CONV_PER_PAGE,
	CONV_FIRST_LOAD_PER_PAGE,
	FEEDBACK_CONV_TYPE,
	NOTE_SOURCE_ID,
	CONTEXTUAL_COLLAB_NOTE_SOURCE_ID,
	EVENT_DELAY,
	PAGINATION,
	EMPTY_PLACEHOLDER,
	EDITOR_FIELD_SELECTOR,
	INTEGRATED_RESOURCE_CONVERSATION_SOURCE_MAPPING,
	CONV_CONTAINER_CLASS,
	SPECIAL_CHARACTERS_REGEX,
	DOUBLE_QUOTES_REGEX,
	FREDDY_SUMMARY_CONVO_TYPE,
	FREDDY_SOL_CONVO_TYPE,
	EMAILS_LIMIT,
	CONVERSATION_COMPONENTS_PATH_CONFIG
}
