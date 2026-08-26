# frozen_string_literal: true

module Central
  module Sync
    module Models
      class CmdbSourceMapping < Base
        attr_reader :id

        FILTER_ATTRIBUTES = {
          between: {
            created_at: 'cmdb_source_mappings',
            updated_at: 'cmdb_source_mappings'
          },
          in: {
            id: 'cmdb_source_mappings'
          }
        }.deep_freeze

        def initialize(args)
          super(args)
          @id = args[:id]
        end

        private

        def association
          :cmdb_source_mappings
        end
      end
    end
  end
end
