# frozen_string_literal: true

module TimeTracking
  module Transformers
    module TimeEntry
      class PrivateIndexTransformer < TimeTracking::Transformers::TimeEntry::PrivateShowTransformer
        private

        def load_objects
          @time_entries = response.dig(:time_entries) || []
        end

        def got_tt_resp?
          @time_entries.present?
        end

        def cleanup_objects
          @time_entries = @time_entries.each_with_object([]) do |time_entry, array|
            cleaned_entry = super(time_entry)
            array << cleaned_entry
          end
        end

        def append_associations
          @time_entries = @time_entries.each_with_object([]) do |time_entry, array|
            time_entry = append_task(time_entry, false)
            time_entry.delete(:task_id)
            array << time_entry
          end
        end

        def frame_response
          {
            "#{options[:root]}": @time_entries,
            meta: response.dig(:meta)
          }
        end
      end
    end
  end
end
