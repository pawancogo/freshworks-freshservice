# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Portal
      module StaticActions
        class ShowMyTickets < ShowTicketsBase
          private

          def scope
            :unresolved
          end

          def status
            :open
          end

          def enable_entity_filter?
            true
          end
        end
      end
    end
  end
end
