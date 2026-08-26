# frozen_string_literal: true
module Change
  class AssociationFilterValidation < FilterValidation
    attr_accessor :filter, :module_type

    validates :filter, custom_inclusion: { in: Itil::ApiItilConstants::CHANGE_FILTER_VALUES }
    validates :module_type, custom_inclusion: { in: Itil::ApiItilConstants::CHANGE_LINK_MODULE_TYPES }
    validates :per_page, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param,
      less_than_or_equal_to: Itil::ApiItilConstants::MAX_ASSOCIATIONS_LIMIT, custom_message: :per_page_invalid,
      message_options: { max_value: Itil::ApiItilConstants::MAX_ASSOCIATIONS_LIMIT } }
  end
end
