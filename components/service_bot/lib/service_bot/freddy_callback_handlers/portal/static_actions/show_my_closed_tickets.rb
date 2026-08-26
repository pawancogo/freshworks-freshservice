# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Portal
      module StaticActions
        class ShowMyClosedTickets < ShowTicketsBase
          private

          def scope
            :resolved_and_closed_tickets
          end

          def status
            :resolved
          end
        end
      end
    end
  end
end
