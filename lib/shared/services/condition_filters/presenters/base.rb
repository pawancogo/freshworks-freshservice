# frozen_string_literal: true
module Shared
  module Services
    module ConditionFilters
      module Presenters
        class Base
          attr_reader :field

          def initialize(field:, current_account: ::Account.current)
            @field = field
            @current_account = current_account
          end

          def name
            field.field_name
          end

          delegate :label, to: :field

          delegate :field_type, to: :field

          delegate :dom_type, to: :field
        end
      end
    end
  end
end
