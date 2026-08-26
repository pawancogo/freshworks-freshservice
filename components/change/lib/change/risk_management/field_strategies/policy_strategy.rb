# frozen_string_literal: true

module Change
  module RiskManagement
    module FieldStrategies
      class PolicyStrategy < Base
        def included_categories
          POLICY_CATEGORIES
        end

        def include_risk_assessment_fields?
          false
        end

        def context_type
          CONTEXT_TYPE_POLICY
        end

        def after_populate(response)
          service.send(:apply_narrow_policy_filter!, response)
        end
      end
    end
  end
end
