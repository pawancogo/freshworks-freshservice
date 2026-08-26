const DATE_OPTIONS = [
	{ name: 'any_time',      	key: 'fs.common.any_time'				},
	{ name: 'today', 		 	key: 'fs.common.date.today'				},
	{ name: 'yesterday', 	 	key: 'fs.common.date.yesterday'			},
	{ name: 'last_24_hours', 	key: 'fs.common.date.last_24_hours'		},

	{ name: 'week',          	key: 'fs.common.date.this_week'			},
	{ name: 'last_week',     	key: 'fs.common.date.last_week'			},
	{ name: 'last_7_days',   	key: 'fs.common.date.last_7_days'		},

	{ name: 'month', 	     	key: 'fs.common.date.this_month'		},
	{ name: 'last_month', 	 	key: 'fs.common.date.last_month'		},
	{ name: 'last_30_days',  	key: 'fs.common.date.last_30_days'		},

	{ name: 'two_months',    	key: 'fs.common.date.last_two_months'	},
	{ name: 'six_months',    	key: 'fs.common.date.last_six_months'	}
];

const CUSTOM_DATE_OPTIONS = [
	{ name: 'any_time',         key: 'fs.common.any_time'				},
	{ name: 'today',            key: 'fs.common.date.today'				},
	{ name: 'yesterday',        key: 'fs.common.date.yesterday'			},
	{ name: 'last_24_hours',    key: 'fs.common.date.last_24_hours'		},

	{ name: 'week',        		key: 'fs.common.date.this_week'			},
	{ name: 'last_week',        key: 'fs.common.date.last_week'			},
	{ name: 'last_7_days',      key: 'fs.common.date.last_7_days'		},

	{ name: 'month',       		key: 'fs.common.date.this_month'		},
	{ name: 'last_month',       key: 'fs.common.date.last_month'		},
	{ name: 'next_month',       key: 'fs.common.date.next_month'		},

	{ name: 'last_30_days',     key: 'fs.common.date.last_30_days'		},
	{ name: 'next_30_days',     key: 'fs.common.date.next_30_days'		},

	{ name: 'two_months',       key: 'fs.common.date.last_two_months'	},
	{ name: 'next_two_months',  key: 'fs.common.date.next_two_months'	},

	{ name: 'six_months',       key: 'fs.common.date.last_six_months'	},
	{ name: 'next_six_months',  key: 'fs.common.date.next_six_months'	}
];

const CHECK_BOX_OPTIONS = [
	{ name: 'any',      key: 'fs.common.any'        },
	{ name: true,       key: 'fs.common.selected'   },
	{ name: false,      key: 'fs.common.unselected' }
];

const LIST_VIEW_CHECK_BOX_OPTIONS = [
	{ label: 'fs.common.selected', value: true },
	{ label: 'fs.common.unselected', value: false }
];

const TICKET_ARCHIVED_VIEW_CREATE_AT_OPTIONS = intl => {
	return [
		{
			id: 'six_months',
			label: intl.t('fs.module_admin.data_archival.ticket_archival_options.six_months')
		},
		{
			id: 'one_year',
			label: intl.t('fs.module_admin.data_archival.ticket_archival_options.one_year')
		},
		{
			id: 'one_and_half_year',
			label: intl.t('fs.module_admin.data_archival.ticket_archival_options.one_and_half_year')
		},
		{
			id: 'two_years',
			label: intl.t('fs.module_admin.data_archival.ticket_archival_options.two_years')
		},
		{
			id: 'three_years',
			label: intl.t('fs.module_admin.data_archival.ticket_archival_options.three_years')
		},
		{ 
			id: 'created_at_time_period', 
			label: intl.t('fs.common.date.time_period'), 
			dependentIds: { field: ['created_at_date_range'] } 
		}
	]
}

const CUSTOM_DATE_OPERATORS = {
	greater_than: 'is_greater_than',
	last: 'in_the_last',
	next: 'in_the_next',
	between: 'is_between',
	with_in: 'with_in',
}

const CUSTOM_DATE_FIELDS = [
	{ id: '-1', label: 'fs.common.any' },
	{ id: 'today', label: 'fs.common.date.today' },
	{ id: 'yesterday', label: 'fs.common.date.yesterday' },
	{ id: 'tomorrow', label: 'fs.common.date.tomorrow' },
	{ id: 'week', label: 'fs.common.date.this_week' },
	{ id: 'month', label: 'fs.common.date.this_month' }
];

const PCR_DATE_FIELD_CHOICES = [
	{ id: 'today', label: 'fs.common.date.today' },
	{ id: 'week', label: 'fs.common.date.this_week' },
	{ id: 'month', label: 'fs.common.date.this_month' },
	{ id: 'two_months',	label: 'fs.common.date.last_two_months'	},
	{ id: 'six_months',	label: 'fs.common.date.last_six_months'	}
];

const CUSTOM_DATE_ONLY_TIME_FIELDS = [
	{ id: 'one_day', label: 'fs.common.date.one_day' },
	{ id: 'one_week', label: 'fs.common.date.one_week' },
	{ id: 'one_month', label: 'fs.common.date.one_month' },
	{ id: 'two_months', label: 'fs.common.date.two_months' },
	{ id: 'six_months', label: 'fs.common.date.six_months' }
];

const CUSTOM_DATE_TIME_FIELDS = [
	{ id: '5', label: 'fs.common.date.five_minutes' },
	{ id: '15', label: 'fs.common.date.fifteen_minutes' },
	{ id: '30', label: 'fs.common.date.thirty_minutes' },
	{ id: '60', label: 'fs.common.date.one_hour' },
	{ id: '240', label: 'fs.common.date.four_hours' },
	{ id: '720', label: 'fs.common.date.twelve_hours' },
	{ id: 'one_day', label: 'fs.common.date.one_day' },
	{ id: 'one_week', label: 'fs.common.date.one_week' },
	{ id: 'one_month', label: 'fs.common.date.one_month' },
	{ id: 'two_months', label: 'fs.common.date.two_months' },
	{ id: 'six_months', label: 'fs.common.date.six_months' }
];

const CUSTOM_DROPDOWN_UNASSIGNED = { id: '-1', label: 'fs.common.empty_option', value: '-1' };

export const getCustomDropdownLocationUnassigned = (intl) => {
	return { id: '-1', name: intl.t('fs.common.empty_option'), level: 0 };
}

export const getCustomLookupUnassigned = (intl) => {
	const emptyFilterText = intl.t('fs.common.empty_option');
	return { id: -1, value: emptyFilterText, name: emptyFilterText };
}

export const getCustomDropdownUnassigned = (intl) => {
	return { id: -1, label: intl.t('fs.common.empty_option'), value: '-1' };
}

const FILTER_OPTIONS_NONE = [
	{ name: 'fs.common.none',		key: 'none', 	value: 'fs.common.none',	id:'NULL' }
];

// <account_id><user_id>
const LIST_QP_LOCAL_STORE_KEY = `qp:%@:%@`;
const LIST_COL_CUST_LOCAL_STORE_KEY = `cols:%@:%@`;

export {
	DATE_OPTIONS,
	CUSTOM_DATE_OPTIONS,
	CHECK_BOX_OPTIONS,
	FILTER_OPTIONS_NONE,
	LIST_QP_LOCAL_STORE_KEY,
	LIST_COL_CUST_LOCAL_STORE_KEY,
	LIST_VIEW_CHECK_BOX_OPTIONS,
	CUSTOM_DATE_FIELDS,
	CUSTOM_DATE_ONLY_TIME_FIELDS,
	CUSTOM_DATE_TIME_FIELDS,
	CUSTOM_DATE_OPERATORS,
	CUSTOM_DROPDOWN_UNASSIGNED,
	TICKET_ARCHIVED_VIEW_CREATE_AT_OPTIONS,
	PCR_DATE_FIELD_CHOICES
}
