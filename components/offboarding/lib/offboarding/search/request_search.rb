# frozen_string_literal: true
module Offboarding
  module Search
    module RequestSearch
      include ::Search::TicketSearch

      CREATED_WITHIN_VALUES = [
        [ :today,            'today',             "today" ],
        [ :this_week,        'seven_days',         "week" ],
        [ :this_month,       'thirty_days',       "month" ],
        [ :two_months,       'two_months',   "two_months" ],
        [ :six_months,       'six_months',   "six_months" ],
        [ :set_date,         'set_date',       "set_date" ]
      ]

      CREATED_AT_OPTIONS = CREATED_WITHIN_VALUES.map { |i| [i[2], i[1]] }

      def get_op_list(name)
        containers = Wf::Config.data_types[:offboarding_requests][name]
        container_klass = Wf::Config.containers[containers.first].constantize
        container_klass.operators.first
      end
    end
  end
end
