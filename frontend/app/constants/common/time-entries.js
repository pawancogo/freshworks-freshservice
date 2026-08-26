const NON_TIME_TRACKING_PLANS = ['Sprout', 'BlossomFeb2018', 'Starter'];

const MODULE_CONFIG = {
	module: "timeEntry"
}

const TIME_ENTRY_FIELD_MAP = {
	dropdown_blank: 'power-select-field',
	text: 'text-field',
	paragraph: 'textarea-field',
	checkbox: 'checkbox-field',
	date: 'date-time-field',
	big_number: 'number-field',
	decimal: 'number-field',
	url: 'url-field'
}

const DATA_TYPES = {
	dropdown_blank: 'string',
	text: 'string',
	paragraph: 'string',
	checkbox: 'boolean',
	date: 'iso-date',
	big_number: 'number',
	decimal: 'string',
	url: 'string'
}

const API_URLS = {
	fetchFields: 'time_sheet_fields',
	fetchAllTimeEntries: 'time_entries',
	toggleTimer: 'toggle-timer',
	mkpToggleTimer: `tickets/{ticketId}/time_entries/{timeEntryId}/toggle-timer` //this api will be used to fire toggleTimer api through marketplace apps
}

export {
	NON_TIME_TRACKING_PLANS,
	MODULE_CONFIG,
	TIME_ENTRY_FIELD_MAP,
	DATA_TYPES,
	API_URLS
}
