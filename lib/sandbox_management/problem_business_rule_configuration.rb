# frozen_string_literal: true
module SandboxManagement
  class ProblemBusinessRuleConfiguration < SandboxManagement::Configuration
    include ItilBusinessRule::InstanceManagement::Concerns::ConfigExportConcern
    include ItilBusinessRule::InstanceManagement::Concerns::ConfigImportConcern
    include ItilBusinessRule::Services::InstanceManagement::ProblemBusinessRuleHelper

    def resolve_status_value(field_value)
      problem_interface.problem_status_by_key(find_by_key: :id, status_value: field_value).try(:status_id) || field_value
    end
  end
end
