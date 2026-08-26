# frozen_string_literal: true

module Central
  module Sync
    module Models
      class WorkspaceAccess < Base
        FILTER_ATTRIBUTES = {}

        def initialize(args)
          super(args)
        end

        private

        def association
          :workspace_accesses
        end
      end
    end
  end
end
