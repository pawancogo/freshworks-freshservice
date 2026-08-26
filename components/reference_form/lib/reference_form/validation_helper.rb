# frozen_string_literal: true

module ReferenceForm
  module ValidationHelper
    def rte_field_unarchive_blocked?(field)
      field.rich_text_field? && !rte_fields_supported?
    end

    def rte_fields_supported?
      ::Account.current.features_included?(:rte_fields) &&
        ::Account.current.itsm_sr_new_fields? &&
        ::Account.current.support_v2?
    end
  end
end
