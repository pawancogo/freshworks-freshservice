# frozen_string_literal: true
module ServiceCatalog
  module Helper
    module ServiceItemHelper
      private

      def handle_exception_message(err_str = I18n.t('company_field.form_error'), form_error = @catalog_item.errors.messages)
        if form_error[:base].present?
          err_str = form_error[:base].join(',')
        elsif form_error[:fields].present?
          error_messages = form_error[:fields].first.is_a?(String) ? JSON.parse(form_error[:fields].first) : [form_error[:fields].first]
          error_messages.each do |error_message|
            err_str = custom_fields_errors(error_message)
          end
        end
        return err_str
      end

      def custom_fields_errors(error_message)
        if error_message.to_s =~ /'name'.*already exists/
          error_message = error_message.key?(:developerMessage) ? error_message : JSON.parse(error_message['errors'].first).symbolize_keys
          custom_field_name_uniqueness(error_message[:developerMessage].split(/'/)[-2])
        elsif error_message.to_s.include?("Max custom fields reached".freeze)
          field_key = error_message.keys.first
          return I18n.t('catalog.category.item.custom_fields.max_limit_reached', field_name: field_key.sub('cf_', ''))
        elsif error_message.to_s.include?("content_desc_limit")
          field_value = error_message.values.first.first
          return I18n.t('catalog.category.item.custom_fields.desc_content_limit', field_name: field_value)
        end
      end

      def custom_field_name_uniqueness(field_name)
        error_field = @catalog_item.flat_fields.detect { |field| field.name == field_name }
        error_field ||= @catalog_item.flat_fields.map(&:fields).flatten.detect { |field| field.parent_id.blank? && field.name == field_name }
        field_name = (error_field.content_field? ? error_field.field_options['content_name'] : error_field.try(:label)) if error_field
        return I18n.t('catalog.category.item.custom_fields.name_taken', field_name: field_name)
      end
    end
  end
end
