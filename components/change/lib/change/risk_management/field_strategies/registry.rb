# frozen_string_literal: true

module Change
  module RiskManagement
    module FieldStrategies
      class Registry
        STORAGE = Struct.new(:strategies).new

        class << self
          def strategy_for(context_type)
            strategy_map.fetch(context_type) do
              known = strategy_map.keys.sort.join(', ')
              raise ArgumentError, "Unknown context_type: #{context_type}. Supported types: #{known}"
            end
          end

          def register(context_type, strategy_class)
            validate_strategy_class!(strategy_class)
            strategy_map[context_type] = strategy_class
          end

          def registered_types
            strategy_map.keys
          end

          def registered?(context_type)
            strategy_map.key?(context_type)
          end

          def reset!
            STORAGE.strategies = nil
            strategy_map
          end

          private

          def strategy_map
            STORAGE.strategies ||= default_strategy_map
          end

          def default_strategy_map
            {
              Constants::CONTEXT_TYPE_PROFILE => ProfileStrategy,
              Constants::CONTEXT_TYPE_POLICY => PolicyStrategy
            }
          end

          def validate_strategy_class!(strategy_class)
            return if strategy_class < Base

            raise ArgumentError, "Strategy class must inherit from " \
                                 "Change::RiskManagement::FieldStrategies::Base"
          end
        end
      end
    end
  end
end
