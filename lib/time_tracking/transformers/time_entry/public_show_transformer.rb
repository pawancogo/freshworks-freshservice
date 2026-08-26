# frozen_string_literal: true

module TimeTracking
  module Transformers
    module TimeEntry
      class PublicShowTransformer < TimeTracking::Transformers::TimeEntry::PrivateShowTransformer
        private

        def append_associations
          # associations not needed for public v2 API.
        end
      end
    end
  end
end
