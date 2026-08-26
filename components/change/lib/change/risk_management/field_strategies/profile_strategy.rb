# frozen_string_literal: true

module Change
  module RiskManagement
    module FieldStrategies
      class ProfileStrategy < PolicyStrategy
        def context_type
          CONTEXT_TYPE_PROFILE
        end

        def include_risk_assessment_fields?
          true
        end

        def after_populate(response)
          response
        end
      end
    end
  end
end
