# frozen_string_literal: true
module ReferenceForm
  module ServiceObjects
    class SanitizeField
      include FormService::Attachment::Utils

      attr_reader :attributes, :level_two_field, :level_three_field, :field_to_update

      def initialize(attributes, field_to_update = nil)
        @attributes = attributes
        @field_to_update = field_to_update
      end

      def call
        sanitize_attributes
        attributes
      end

      private

      def sanitize_attributes
        parse_field
        parse_dependent_fields if dependent_field?
      end

      def parse_field(field = attributes)
        field[:field_type] = 'custom_dropdown' if field[:field_type] && field[:field_type].to_sym == :nested_field
        field[:type] = ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[field[:field_type].to_sym] if field[:field_type]
        merge_field_options(field) if field[:field_options].present? && field_to_update.present?
        sanitize_strings(field)
      end

      def merge_field_options(field)
        update_field = field_to_update.dependent? ? fetch_level_field(field) : field_to_update
        field[:field_options] = update_field.field_options.merge(field[:field_options]) if update_field.present?
      end

      # field_to_update will always be the first level field. field function param can be either of first, second or third level field.
      def fetch_level_field(field)
        # field[:id] would be blank when 3rd level field is getting created as part of nested field update call.
        return nil if field[:id].blank?
        return field_to_update if field_to_update.id == field[:id]
        level_two_field = field_to_update.fields.first
        return level_two_field if level_two_field&.id == field[:id]
        level_three_field = level_two_field&.fields&.first
        return level_three_field if level_three_field&.id == field[:id]
        nil
      end

      def sanitize_strings(field)
        %i[label placeholder].each do |attribute|
          field[attribute] = RailsFullSanitizer.sanitize(field[attribute])
        end unless (field_to_update&.type || field[:type]) == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]
        sanitize_field_specific(field)
      end

      def sanitize_field_specific(field)
        case field[:type] || field_to_update&.type
        when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]
          sanitize_content_field(field)
        when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment]
          sanitize_attachment_types(field)
        when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]
          sanitize_lookup_field(field)
        end
      end

      def sanitize_content_field(field)
        field[:label] = CGI.escape_html(Helpdesk::HtmlSanitizer.clean(CGI.unescape_html(field[:label]))).strip if field[:label].present?
        field[:field_options][:content_name] = RailsFullSanitizer.sanitize(field[:field_options][:content_name])
      end

      def sanitize_lookup_field(field)
        conditions = field.dig(:field_options, :conditions)
        field[:field_options][:conditions] = (conditions.instance_of?(Array) || conditions.is_a?(Hash)) ? conditions.to_json : [].to_json
        if LookupFields::Constants::ITAM_LINK_BY_DATA_SOURCE_ID.key?(field[:field_options][:data_source].to_s)
          field[:field_options][:link] = LookupFields::Constants::ITAM_LINK_BY_DATA_SOURCE_ID[field[:field_options][:data_source].to_s]
        else
          field[:field_options][:link] = LookupFields::Constants::LOOKUP_LINK
        end
      end

      def dependent_field?(field = attributes)
        field.dig(:field_options, :dependent) || (field_to_update&.dependent?)
      end

      def parse_dependent_fields(field = attributes)
        parse_level_fields(field)
        populate_choice_ids(field)
      end

      def parse_level_fields(field)
        @level_two_field = field[:fields]&.first
        parse_field(level_two_field) if level_two_field.present?
        @level_three_field = (level_two_field[:fields].present? ? level_two_field[:fields].first : nil) if level_two_field.present?
        parse_field(level_three_field) if level_three_field.present?
        set_name_for_nested_child_fields if field_to_update.present? && field_to_update.fields.present?
      end

      # This is a temp fix for name not being sent in the Update API call for nested child fields.
      def set_name_for_nested_child_fields
        level_two_field[:name] = field_to_update.fields.first.name if level_two_field.present? && field_to_update.fields.present?
        level_three_field[:name] = field_to_update.fields.first.fields.first.name if level_three_field.present? && field_to_update.fields.first.fields.present?
      end

      def populate_choice_ids(field)
        lvl_three_uid_hash = @level_three_field.present? ? populate_dependent_choice_ids(@level_three_field[:choices]) : {} # Level 3
        lvl_two_uid_hash = @level_two_field.present? ? populate_dependent_choice_ids(@level_two_field[:choices], lvl_three_uid_hash) : {} # Level 2
        populate_dependent_choice_ids(field[:choices], lvl_two_uid_hash) # Level 1
      end

      def populate_dependent_choice_ids(choices, nested_uid_hash = {})
        return if choices.blank?

        choices.each_with_object({}) do |choice_hash, uid_hash|
          set_dependent_ids(choice_hash, nested_uid_hash) if choice_hash[:dependent_ids][:choice].present?
          next if choice_hash[:data_temp_id].nil?
          uid_hash[choice_hash[:data_temp_id]] = choice_hash[:id] = SecureRandom.uuid
        end
      end

      def set_dependent_ids(choice_hash, uid_hash)
        choice_hash[:dependent_ids][:choice] = choice_hash[:dependent_ids][:choice].map { |dep| uid_hash.key?(dep) ? uid_hash[dep] : dep }
      end
    end
  end
end
