# frozen_string_literal: true

module Export::CustomReports::Constants::Operator
  MAP = {
    is_any: {
      "name": 'IS_ANY',
      "label": 'is any',
      "type": 'NO_VALUE',
      "inputs": 0
    },
    is_not_empty: {
      "name": 'IS_NOT_EMPTY',
      "label": 'is not empty',
      "type": 'NO_VALUE',
      "inputs": 0
    },
    only_is: {
      "name": 'IS',
      "label": 'is',
      "type": 'SINGLE',
      "inputs": 1
    },
    is: {
      "name": 'IS',
      "label": 'is',
      "type": 'SINGLE',
      "inputs": 1
    },
    is_not: {
      "name": 'IS_NOT',
      "label": 'is not',
      "type": 'SINGLE',
      "inputs": 1
    },
    in: {
      "name": 'INCLUDES',
      "label": 'includes',
      "type": 'LIST',
      "inputs": -1
    },
    is_in: {
      "name": 'INCLUDES',
      "label": 'includes',
      "type": 'LIST',
      "inputs": -1
    },
    not_in: {
      "name": 'DOES_NOT_INCLUDES',
      "label": 'does not include',
      "type": 'LIST',
      "inputs": -1
    },
    time_period_last: {
      "name": 'IN_THE_LAST',
      "label": 'in the last',
      "type": 'TIMEDURATION',
      "inputs": 2
    },
    time_period_next: {
      "name": 'IN_THE_NEXT',
      "label": 'in the next',
      "type": 'TIMEDURATION',
      "inputs": 2
    },
    date_range: {
      "name": 'IS_BETWEEN',
      "label": 'between',
      "type": 'RANGE',
      "inputs": 1
    },
    equal: {
      "name": 'EQUAL',
      "label": 'equal',
      "type": 'SINGLE',
      "inputs": 1
    },
    not_equal: {
      "name": 'NOT_EQUAL',
      "label": 'not equal to',
      "type": 'SINGLE',
      "inputs": 1
    },
    greater_than: {
      "name": 'GREATER_THAN',
      "label": 'greater than',
      "type": 'SINGLE',
      "inputs": 1
    },
    greater_than_or_eql: {
      "name": 'GREATER_THAN_OR_EQUAL',
      "label": 'greater than or equal to',
      "type": 'SINGLE',
      "inputs": 1
    },
    less_than: {
      "name": 'LESS_THAN',
      "label": 'less than',
      "type": 'SINGLE',
      "inputs": 1
    },
    less_than_or_eql: {
      "name": 'LESS_THAN_OR_EQUAL',
      "label": 'less than or equal to',
      "type": 'SINGLE',
      "inputs": 1
    },
    greater_date: {
      "name": 'AFTER',
      "label": 'after',
      "type": 'DATE',
      "inputs": 1
    },
    lesser_date: {
      "name": 'BEFORE',
      "label": 'before',
      "type": 'DATE',
      "inputs": 1
    },
    on_date: {
      "name": 'IS_BETWEEN',
      "label": 'between',
      "type": 'RANGE',
      "inputs": 1
    },
    selected: {
      "name": 'IS',
      "label": 'is',
      "type": 'SINGLE',
      "inputs": 1
    },
    not_selected: {
      "name": 'IS_NOT',
      "label": 'is not',
      "type": 'SINGLE',
      "inputs": 1
    },
    td_timer_text: {
      "name": 'IN_THE_NEXT',
      "label": 'in the next',
      "type": 'TIMEDURATION',
      "inputs": 2
    },
    td_equal: {
      "name": 'EQUAL',
      "label": 'equal',
      "type": 'TIMEDURATION',
      "inputs": 1
    },
    td_not_equal: {
      "name": 'NOT_EQUAL',
      "label": 'not equal to',
      "type": 'TIMEDURATION',
      "inputs": 1
    },
    td_greater_than: {
      "name": 'GREATER_THAN',
      "label": 'greater than',
      "type": 'TIMEDURATION',
      "inputs": 1
    },
    td_greater_than_or_eql: {
      "name": 'GREATER_THAN_OR_EQUAL',
      "label": 'greater than or equal to',
      "type": 'TIMEDURATION',
      "inputs": 1
    },
    td_less_than_or_eql: {
      "name": 'LESS_THAN_OR_EQUAL',
      "label": 'less than or equal to',
      "type": 'TIMEDURATION',
      "inputs": 1
    }
  }
end
