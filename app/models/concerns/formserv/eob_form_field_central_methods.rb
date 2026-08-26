# frozen_string_literal: true
module Formserv
  module EobFormFieldCentralMethods
      extend ActiveSupport::Concern

      included do
        include ::Formserv::FormFieldCentralMethods

        # Overriding formserv gem method. Before updating the fields during field create or update event, store old field data to compare for changes in field and then push events accordingly.
        def update_field(field_id, field_details, save_flag = true)
          store_old_fields
          super(field_id, field_details, save_flag)
          @send_payload = true
        end

        def bulk_update_fields(attributes, destroy = false)
          return super(attributes) unless destroy
          mark_deleted_fields(attributes)
          store_old_fields
          super(attributes)
          @send_payload = true
        end

        def extract_field_names(data)
          data.flat_map do |hash|
            fields = hash.fetch('fields', [])
            [hash['name'], *extract_field_names(fields)].compact.select { |name| name.start_with?('cf_') } # actor fields are ignored
          end
        end

        def mark_deleted_fields(attributes)
          all_fields = extract_field_names(attributes.dig(:fields))
          mark_lookup_nonlookup_fields( all_fields, non_lookup_fields)
          mark_lookup_nonlookup_fields( all_fields, lookup_fields)
        end

        def mark_lookup_nonlookup_fields(all_fields, existing_fields)
          existing_fields.each do |field|
            next if field.name.blank? || field.name.start_with?('actor')
            field.deleted = true unless all_fields.include?(field.name)
          end
        end

        def push_field_to_central(field, operation)
          return if [ ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]].include?(field.type) || field.name.start_with?('actor_')
          super(field, operation)
        end

        def field_central_operation(field)
          return if !@send_payload
          return :destroy if deleted || field.deleted
          return :create if field_labels[field.id].blank?
          return :update if field_labels[field.id] != field.label
        end

      end
  end
end
