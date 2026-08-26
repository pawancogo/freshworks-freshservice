# frozen_string_literal: true

module Central
  module Sync
    module Models
      class TimeOffRequest < Base
        attr_reader :id

        FILTER_ATTRIBUTES = {
          between: {
            created_at: 'time_off_requests',
            updated_at: 'time_off_requests'
          },
          in: {
            id: 'time_off_requests'
          }
        }.deep_freeze

        def initialize(args)
          super(args)
          @id = args[:id]
        end

        private

        def association
          :time_off_requests
        end
      end
    end
  end
end
