# frozen_string_literal: true

module Cache
  module Memcache
    module TaskForm
      include MemcacheKeys

      def fetch_task_form_fields
        return {} if service_form_id.blank?

        journey_form
      end

      def clear_task_form_fields
        MemcacheKeys.delete_from_cache(key)
      end

      private

      def key
        MemcacheKeys.key(:task_form_fields, task_id)
      end

      def journey_form
        # removed caching for now, as it was causing issues with the task form fields are expected to be dynamic
        # form = MemcacheKeys.get_from_cache(key)
        # return form if form.present?

        begin
          form = ::Journeys::ApiHelper.fetch_data(:task_form_fields, { task_id: task.display_id })
          # MemcacheKeys.cache(key, form, 15.minutes.to_i) if form.present?
          form.presence || {}
        rescue StandardError => e
          Rails.logger.error("Error while fetching task form fields for task: #{task_id} : #{task.display_id} with error: #{e.message}")
          {}
        end
      end
    end
  end
end
