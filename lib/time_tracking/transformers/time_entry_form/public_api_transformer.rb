# frozen_string_literal: true

module TimeTracking
  module Transformers
    module TimeEntryForm
      class PublicApiTransformer < TimeTracking::Transformers::TimeEntryForm::PrivateApiTransformer
        private

        def allowed_keys
          COMMON_FIELD_KEYS + PUBLIC_FIELD_KEYS
        end

        def append_field_keys(time_entry_field)
          time_entry_field.merge({
            created_at: get_field_value(time_entry_field, :created_at),
            updated_at: get_field_value(time_entry_field, :updated_at)
          })
          time_entry_field
        end

        def update_keys(time_entry_field)
          time_entry_field = super(time_entry_field)
          time_entry_field[:is_default_field] = time_entry_field.delete(:default)
          time_entry_field[:mandatory] = time_entry_field.delete(:required)
          time_entry_field.delete(:field_options)
          time_entry_field
        end

        def get_field_value(time_entry_field, key_name)
          time_entry_field.dig(:field_options, key_name)
        end

        def frame_response
          {
            "#{options[:root]}": @time_entry_fields
          }
        end
      end
    end
  end
end
