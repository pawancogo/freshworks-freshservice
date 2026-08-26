# frozen_string_literal: true

module Central
  module Sync
    module Models
      class CmdbConfigItemSource < Source
        private

        def association
          :cmdb_config_item_sources
        end
      end
    end
  end
end
