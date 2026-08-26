# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module InstanceManagement
      class ProblemTaskBusinessRuleExport < ItilBusinessRule::Services::InstanceManagement::BusinessRuleExportBase
        include ItilBusinessRule::Services::InstanceManagement::TaskBusinessRuleHelper

        def module_name(_type = nil)
          :problem_task
        end
      end
    end
  end
end
