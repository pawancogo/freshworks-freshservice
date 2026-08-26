# frozen_string_literal: true
module ServiceCatalog
  module ServiceObjects
    class LinkUnlinkField < ::ReferenceForm::ServiceObjects::LinkUnlinkField
      private

      def workspace_form_association
        :service_catalog_reference_form
      end

      def failure_link_hash(item, linked_field)
        super.merge(category_name: item.category.name)
      end

      def generate_failure_reason(linked_field)
        if linked_field.errors.any? { |e| e.type.match?(/attribute 'name' - '([^']+)' already exists/) }
          I18n.t('sr_shared_fields.email.link.failure.duplicate_name', field_name: linked_field.label_value)
        elsif linked_field.errors.any? { |e| e.options[:message] == 'Max custom fields reached' }
          I18n.t('sr_shared_fields.email.link.failure.field_limit_reached', field_type: linked_field.field_type)
        else
          Rails.logger.info "Linking failed for Service item: #{linked_field._parent_form.id}, Reference form: #{form.id}, Field: #{field.id} due to #{linked_field.errors.messages}"
          I18n.t('sr_shared_fields.email.link.failure.linking_failed')
        end
      end

      def get_csv_entry(failure_link)
        [failure_link[:item_name], failure_link[:category_name], failure_link[:failure_reason]]
      end

      def get_csv_header
        "#{I18n.t('sr_shared_fields.email.link.failure.service_item_header')}, #{I18n.t('sr_shared_fields.email.link.failure.category_header')}, #{I18n.t('sr_shared_fields.email.link.failure.failure_header')}\n"
      end

      def write_to_error_file(string)
        create_file('csv', string, 'link_sr_shared_field', "#{@field.id}_link_sr_shared_field_#{Time.zone.now.strftime("%Y%m%d%H%M%S")}")
      end

      def get_email_subject(success, action, total_count)
        success ? I18n.t("sr_shared_fields.email.#{action}.success.subject", count: total_count) : I18n.t("sr_shared_fields.email.#{action}.failure.subject", count: total_count)
      end

      def link_mailer_class
        ServiceCatalog::FieldLinkMailer
      end

      def unlink_mailer_class
        ServiceCatalog::FieldUnlinkMailer
      end
    end
  end
end
