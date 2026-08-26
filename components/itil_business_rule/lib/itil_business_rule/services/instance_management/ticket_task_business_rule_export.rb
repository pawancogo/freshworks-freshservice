# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module InstanceManagement
      class TicketTaskBusinessRuleExport < ItilBusinessRule::Services::InstanceManagement::BusinessRuleExportBase
        include ItilBusinessRule::Services::InstanceManagement::TaskBusinessRuleHelper

        def module_name(_type = nil)
          :ticket_task
        end
      end
    end
  end
end
