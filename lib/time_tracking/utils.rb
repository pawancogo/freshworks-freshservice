# frozen_string_literal: true

module TimeTracking
  module Utils
    def default_translated_label(field_name)
      I18n.t(::Helpdesk::TimeSheetFormField::FIELD_NAME_TO_TRANSLATION[field_name])
    end

    def default_field?(field)
      field[:default] || field[:is_default_field]
    end
  end
end
