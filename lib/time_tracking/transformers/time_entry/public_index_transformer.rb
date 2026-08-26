# frozen_string_literal: true

module TimeTracking
  module Transformers
    module TimeEntry
      class PublicIndexTransformer < TimeTracking::Transformers::TimeEntry::PrivateIndexTransformer
        private

        def append_associations
          # associations not needed for public v2 API.
        end

        def frame_response
          {
            "#{options[:root]}": @time_entries
          }
        end
      end
    end
  end
end
