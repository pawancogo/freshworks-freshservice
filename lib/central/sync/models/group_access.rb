# frozen_string_literal: true

module Central
  module Sync
    module Models
      class GroupAccess < Base

        FILTER_ATTRIBUTES = {}

        def initialize(args)
          super(args)
        end

        private

        def association
          :group_accesses
        end
      end
    end
  end
end
