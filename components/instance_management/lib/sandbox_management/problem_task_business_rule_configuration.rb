# frozen_string_literal: true
module SandboxManagement
  class ProblemTaskBusinessRuleConfiguration < SandboxManagement::Configuration
    include ItilBusinessRule::InstanceManagement::Concerns::ConfigExportConcern
    include ItilBusinessRule::InstanceManagement::Concerns::ConfigImportConcern
    include ItilBusinessRule::Services::InstanceManagement::TaskBusinessRuleHelper

    def module_name(_type = nil)
      :problem_task
    end
  end
end
