# frozen_string_literal: true
module Itil
  class AssociationFilterValidation < FilterValidation
    attr_accessor :filter

    validates :filter, custom_inclusion: { in: Itil::ApiItilConstants::FILTER_VALUES }
    validates :per_page, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param,
      less_than_or_equal_to: Itil::ApiItilConstants::MAX_ASSOCIATIONS_LIMIT, custom_message: :per_page_invalid,
      message_options: { max_value: Itil::ApiItilConstants::MAX_ASSOCIATIONS_LIMIT } }
  end
end
