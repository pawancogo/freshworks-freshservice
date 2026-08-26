# frozen_string_literal: true
module ServiceCatalog
  module ServiceObjects
    class BackgroundUpdateField < ::ReferenceForm::ServiceObjects::BackgroundUpdateField
      private

      def workspace_form_association
        :service_catalog_reference_form
      end

      def conflict_hash(form)
        super.merge(category_name: form.category.name)
      end

      def get_csv_entry(conflict_form)
        [conflict_form[:form_name], conflict_form[:category_name]]
      end

      def get_csv_header
        "#{I18n.t('sr_shared_fields.email.link.failure.service_item_header')}, #{I18n.t('sr_shared_fields.email.link.failure.category_header')}\n"
      end

      def write_to_error_file(string)
        create_file('csv', string, 'update_sr_shared_field', "#{@field.id}_update_sr_shared_field_#{Time.zone.now.strftime("%Y%m%d%H%M%S")}")
      end

      def get_email_subject(type)
        (type == :success) ? I18n.t('sr_shared_fields.email.label_update.success.subject') : I18n.t('sr_shared_fields.email.label_update.failure.subject')
      end

      def field_update_mailer_class
        ServiceCatalog::FieldUpdateMailer
      end
    end
  end
end
