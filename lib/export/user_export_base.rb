# frozen_string_literal: true
module Export
  class UserExportBase
    include ExportCsvUtil
    include Rails.application.routes.url_helpers
    include Export::Util

    private

    def formatted_value(field, record)
      val = record.public_send(field)
      return val if val.blank?
      field_obj = Account.current.contact_form.contact_fields_from_cache.find { |contact_field| contact_field.name == field.to_s }
      (field_obj&.field_type.to_s == 'custom_date') ? val.to_date.strftime('%Y-%m-%d') : val
    end
  end
end
