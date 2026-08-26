# frozen_string_literal: true

module Change
  module RiskManagement
    module FieldStrategies
      class Base
        include Constants

        attr_reader :service

        def initialize(service:)
          @service = service
        end

        def included_categories
          raise NotImplementedError, "#{self.class}#included_categories must be implemented"
        end

        def include_risk_assessment_fields?
          raise NotImplementedError, "#{self.class}#include_risk_assessment_fields? must be implemented"
        end

        def include_field?(field_data)
          return true if field_data[:category].blank?

          included_categories.include?(field_data[:category])
        end

        def context_type
          raise NotImplementedError, "#{self.class}#context_type must be implemented"
        end

        def before_populate; end

        def after_populate(response)
          response
        end

        protected

        def account
          service.send(:account)
        end

        def workspace
          service.send(:workspace)
        end
      end
    end
  end
end
