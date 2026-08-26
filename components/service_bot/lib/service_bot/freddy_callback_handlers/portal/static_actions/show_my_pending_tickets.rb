# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Portal
      module StaticActions
        class ShowMyPendingTickets < ShowTicketsBase
          private

          def scope
            :unresolved
          end

          def status
            :pending
          end
        end
      end
    end
  end
end
