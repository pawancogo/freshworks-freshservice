import moment from 'moment';

const FILTER_DATE_OPTIONS = {
    'today'         : moment().locale('en').startOf('day').format(),
    'yesterday'     : moment().locale('en').clone().add(-1, 'days').startOf('day').format(),
    'tomorrow'      : moment().locale('en').clone().add(1, 'days').startOf('day').format(),
    'week'          : moment().locale('en').weekday(0).format(),
    'month'         : moment().locale('en').startOf('month').format(),
    'year'          : moment().locale('en').startOf('year').format(),
    'one_month'     : moment().locale('en').clone().add(-1, 'months').format(),
    'two_months'    : moment().locale('en').clone().add(-2, 'months').format(),
    'six_months'    : moment().locale('en').clone().add(-6, 'months').format(),
    'last_month'    : moment().locale('en').clone().add(-1, 'months').format(),
    'last_week'     : moment().locale('en').clone().add(-6, 'days').format(),
    'one_week'      : moment().locale('en').clone().add(-6, 'days').format(),
    'one_year'      : moment().locale('en').clone().add(-1, 'years').format(),
    'one_day'       : moment().locale('en').clone().add(-1, 'days').format()
};

const FILTER_IN_THE_NEXT_OPTIONS = {
    'one_day'       : moment().locale('en').clone().add(1, 'days').format(),
    'one_week'      : moment().locale('en').clone().add(6, 'days').format(),
    'one_month'     : moment().locale('en').clone().add(1, 'months').format(),
    'two_months'    : moment().locale('en').clone().add(2, 'months').format(),
    'six_months'    : moment().locale('en').clone().add(6, 'months').format(),
    'one_year'      : moment().locale('en').clone().add(1, 'years').format(),
};

const OPERATOR_MAPPING = {
	'is': '===',
	'is_not': '!==',
	'is_greater_than_or_equal': '>=',
	'is_less_than_or_equal': '<='
};

export { 
    FILTER_DATE_OPTIONS,
    FILTER_IN_THE_NEXT_OPTIONS,
    OPERATOR_MAPPING
}
