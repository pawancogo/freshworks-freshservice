# frozen_string_literal: true

module Central
  module Sync
    module Models
      class RequesterAccess < Base
        FILTER_ATTRIBUTES = {}

        def initialize(args)
          super(args)
        end

        private

        def association
          :requester_accesses
        end
      end
    end
  end
end
