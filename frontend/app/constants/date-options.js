// Used in alerts list filters
const ALERT_FILTER_DATE_OPTIONS = [
	{ name: 'today', 			   key: 'fs.common.date.today' 			     },
	{ name: 'yesterday', 	   key: 'fs.common.date.yesterday' 	     },
	{ name: 'last_24_hours', key: 'fs.common.date.last_24_hours'   },

	{ name: 'this_week',     key: 'fs.common.date.this_week' 		   },
	{ name: 'last_week',     key: 'fs.common.date.last_week' 		   },
	{ name: 'last_7_days',   key: 'fs.common.date.last_7_days' 	   },

	{ name: 'this_month', 	 key: 'fs.common.date.this_month'  	   },
	{ name: 'last_month', 	 key: 'fs.common.date.last_month'  	   },
	{ name: 'last_30_days',  key: 'fs.common.date.last_30_days'	   },

	{ name: 'two_months',    key: 'fs.common.date.last_two_months' },
	{ name: 'six_months',    key: 'fs.common.date.last_six_months' }
];

export {
	ALERT_FILTER_DATE_OPTIONS
}
