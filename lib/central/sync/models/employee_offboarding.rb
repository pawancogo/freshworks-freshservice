# frozen_string_literal: true
module Central
  module Sync
    module Models
      class EmployeeOffboarding < Central::Sync::Models::Base
        attr_reader :id

        FILTER_ATTRIBUTES = {
            between: {
                created_at: 'offboarding_requests',
                updated_at: 'offboarding_requests'
            },
            in: {
              id: 'offboarding_requests'
            }
        }.deep_freeze

        def initialize(args)
          super(args)
          @id = args[:id]
        end

        private

        def association
          :offboarding_requests
        end

        def push_to_central_v2(options = nil)
          central_options = construct_central_options('offboarding_request')
          ::Account.current.offboarding_requests.each do |offb_req|
            offb_req.send(:push_to_central_v2, offb_req.collect_properties_v2(central_options))
          end
        end
      end
    end
  end
end
