# frozen_string_literal: true

module Support
  module V2
    module Journey
      # Helper methods to parse journey task custom form fields and collect
      # SERVICE_FORM multi-select choice ids for catalog item access gating.
      module TaskCatalogItemServiceFormHelper
        SERVICE_FORM_FIELD_CLASS = 'SERVICE_FORM'.freeze

        private

        def load_journey_task_service_form_choices!
          @journey_task_form_fields = @task.custom_form.fetch_task_form_fields
          @journey_task_service_form_choice_ids = journey_ms_service_form_choice_ids_from_payload(@journey_task_form_fields)
        end

        def catalog_item_id_allowed_by_journey_task_form?(requested_catalog_display_id, allowed_ids)
          return true if allowed_ids.blank?

          allowed_ids.map(&:to_s).include?(requested_catalog_display_id.to_s)
        end

        def journey_ms_service_form_choice_ids_from_payload(payload)
          return [] if payload.blank?

          fields = payload['fields'] || payload[:fields]
          ids = []
          Array.wrap(fields).each do |field|
            next unless journey_ms_service_form_root_field?(field)

            append_journey_ms_choice_ids_under_node!(field, ids)
          end
          ids.uniq
        end

        def append_journey_ms_choice_ids_under_node!(node, ids)
          return unless node.is_a?(Hash)

          merge_journey_ms_node_choice_ids!(node, ids)
          children = node['fields'] || node[:fields]
          Array.wrap(children).each { |child| append_journey_ms_choice_ids_under_node!(child, ids) }
        end

        def merge_journey_ms_node_choice_ids!(node, ids)
          choices = node['choices'] || node[:choices]
          Array.wrap(choices).each do |row|
            next unless row.is_a?(Hash)

            raw = row['id'] || row[:id]
            ids << raw.to_s if raw.present?
          end
        end

        def journey_ms_service_form_root_field?(field)
          field.is_a?(Hash) && (field['field_class'] || field[:field_class]).to_s == SERVICE_FORM_FIELD_CLASS
        end
      end
    end
  end
end
