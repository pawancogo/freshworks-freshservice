# frozen_string_literal: true
module Central
  module Sync
    module Models
      class EmployeeOnboarding < Base
        attr_reader :id

        FILTER_ATTRIBUTES = {
            between: {
                created_at: 'onboarding_requests',
                updated_at: 'onboarding_requests'
            },
            in: {
              id: 'onboarding_requests'
            }
        }.deep_freeze

        def initialize(args)
          super(args)
          @id = args[:id]
        end

        private

        def association
          :employee_onboardings
        end

        def push_to_central_v2(options = nil)
          central_options = construct_central_options('onboarding_request')
          ::Account.current.employee_onboardings.each do |onb_req|
            onb_req.send(:push_to_central_v2, onb_req.collect_properties_v2(central_options))
          end
        end
      end
    end
  end
end