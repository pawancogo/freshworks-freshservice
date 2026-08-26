# frozen_string_literal: true

module TimeTracking
  module Transformers
    module TimeEntryForm
      class PrivateApiTransformer < ApplicationService
        include TimeTracking::Constants::TimeEntryForm
        include TimeTracking::Utils

        attr_accessor :response, :options

        def initialize(response = nil, options = {})
          @response = response
          @options = options
        end

        def call
          transform
        end

        private

        def transform
          load_objects
          cleanup_objects
          frame_response
        end

        def load_objects
          @time_entry_fields = response.dig(:time_tracking_form, :fields) || []
        end

        def cleanup_objects
          @time_entry_fields = @time_entry_fields.each_with_object([]) do |time_entry_field, array|
            # Ignore unnecessary LEGO fields
            next unless valid_field?(time_entry_field)

            # Necessary cleanup
            time_entry_field.slice!(*allowed_keys)

            # Add necessary field keys -> FS
            time_entry_field = append_field_keys(time_entry_field)

            # Update field keys -> LEGO to FS
            time_entry_field = update_keys(time_entry_field)

            # Add custom translation label value
            time_entry_field = apply_translations(time_entry_field)

            array << time_entry_field
          end
        end

        def append_field_keys(time_entry_field)
          time_entry_field[:custom] = !time_entry_field[:default]
          time_entry_field
        end

        def update_keys(time_entry_field)
          time_entry_field[:name] = 'task_id' if time_entry_field[:name].eql?('workable_id')

          remove_default_date_keys(time_entry_field)
        end

        def remove_default_date_keys(time_entry_field)
          return time_entry_field if time_entry_field[:field_options].blank?

          time_entry_field[:field_options].delete(:created_at)
          time_entry_field[:field_options].delete(:updated_at)
          time_entry_field
        end

        def valid_field?(time_entry_field)
          time_entry_field[:visible] && !time_entry_field[:deleted]
        end

        def allowed_keys
          COMMON_FIELD_KEYS + PRIVATE_FIELD_KEYS
        end

        def apply_translations(time_entry_field)
          # LEGO to FS translated label
          time_entry_field[:label] = default_translated_label(time_entry_field[:name].to_sym) if default_field?(time_entry_field)

          # FS custom translations
          time_entry_field[:label] = CustomTranslate.get_translated_val(time_entry_field[:label])

          if time_entry_field[:type].eql?(DROP_DOWN_FIELD)
            time_entry_field[:choices].each do |choice|
              choice[:translated_value] = default_translated_choice(choice[:value]) if default_field?(time_entry_field) && DEFAULT_FIELD_CHOICES.include?(choice[:value])
              choice[:translated_value] = CustomTranslate.label(choice[:translated_value] || choice[:value])
            end
          end

          time_entry_field
        end

        def default_translated_choice(value)
          I18n.t("helpdesk.time_sheets.form.choices.#{value.parameterize.underscore}")
        end

        def field_limit_by_type_meta
          {
            field_limit_by_type: response.dig(:meta, :field_limit_by_type) || {}
          }
        end

        def frame_response
          {
            "#{options[:root]}": @time_entry_fields,
            meta: field_limit_by_type_meta
          }
        end
      end
    end
  end
end
