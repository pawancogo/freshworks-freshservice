# frozen_string_literal: true

module Central
  module Sync
    module Models
      class HelpdeskAccess < Base
        attr_reader :id

        FILTER_ATTRIBUTES = {
          between: {
            created_at: 'helpdesk_accesses',
            updated_at: 'helpdesk_accesses'
          },
          in: {
            id: 'helpdesk_accesses'
          }
        }.deep_freeze

        def initialize(args)
          super(args)
          @id = args[:id]
        end

        private

        def association
          :accesses
        end
      end
    end
  end
end
