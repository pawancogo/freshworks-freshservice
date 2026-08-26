# frozen_string_literal: true

module InstanceManagement
  module Modules
    module Utils
      module Formserv
        module Fields
          class Base
            attr_reader :filter_conditions, :field_key, :field_value

            def initialize(filter_conditions: {}, field_key:, field_value:)
              @filter_conditions = filter_conditions
              @field_key = field_key
              @field_value = field_value
            end

            def fetch_entity
              raise NotImplementedError, 'Subclasses must define fetch_entity'
            end
          end
        end
      end
    end
  end
end
