# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module InstanceManagement
      class ProblemBusinessRuleExport < ItilBusinessRule::Services::InstanceManagement::BusinessRuleExportBase
        include ItilBusinessRule::Services::InstanceManagement::ProblemBusinessRuleHelper

        def transform_status_value(field_value)
          status = problem_interface.problem_status_by_key(find_by_key: :status_id, status_value: field_value)
          marker_id = add_sandbox_marker(status, :ProblemFieldStatusConfiguration)
          status_marker_obj = business_rule.sandbox_data[:api_markers].detect { |marker| marker_id.include?(marker[:marker_id]) }
          status_marker_obj[:filter_conditions] = { custom_field_type: status.custom_field_type }
          marker_id
        end
      end
    end
  end
end
