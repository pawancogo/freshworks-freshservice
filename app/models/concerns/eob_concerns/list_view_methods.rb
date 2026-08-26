# frozen_string_literal: true
module EobConcerns
  module ListViewMethods
    extend ActiveSupport::Concern

    included do
      def exclude_custom_fields(fields)
        fields.select { |field| !excluded_field_type?(field.type) && !actor_field?(field.name) }
      end

      def actor_field?(field_name)
        field_name.starts_with?('actor_')
      end

      def excluded_field_type?(field_type)
        [ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph], ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text], ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment]].include?(field_type)
      end

      def get_request_field_value(field, lookup_values)
        lookup_value = lookup_values[field[:name]]
        Rails.logger.info "fetch_request_fields :: lookup_value :: #{lookup_value.inspect}"
        return fetch_lookup_value_name(lookup_value) if lookup_value.is_a?(Hash)
        value = []
        lookup_value.each do |val|
          value << fetch_lookup_value_name(val) if val.present?
        end
        value
      end

      def fetch_lookup_value_name(lookup_value)
        return ([:first_name, :last_name] - lookup_value.keys).empty? ? "#{lookup_value[:first_name]} #{lookup_value[:last_name]}" : lookup_value[:name] || lookup_value[:value]
      end

      def fetch_nested_field(hash, field, position, selected)
        nf_hash = format_nested_field_hash(field, selected, position)
        hash[:nested] << nf_hash
        nested_fields = exclude_custom_fields(field.fields)
        nested_fields.each do |nf|
          position = @selected_columns[nf.name.to_sym]
          selected = !!position
          fetch_nested_field(hash , nf, position, selected)
        end
      end

      def format_nested_field_hash(field, selected, position)
        nf_hash = { name: field.name, label: field.label, selected: selected, position: position, field_type: ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[field.type], frozen: frozen?(field.name) }
        nf_hash[:key] =  "custom_fields.#{field.name}"
        nf_hash
      end

      def fetch_actor_id(field)
        if field.name.starts_with?('actor_')
          field.name.gsub('actor_', '').to_i
        else
          fetch_actor_id(field.root_field)
        end
      end
    end
  end
end
