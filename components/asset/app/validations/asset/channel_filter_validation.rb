# frozen_string_literal: true
module Asset
  class ChannelFilterValidation < ApiValidation # to be used for index actions only which are overridden for Device42 channel API
    attr_accessor :per_page, :page, :offset, :order_type

    validates :page, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
    validates :per_page, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param,
      less_than_or_equal_to: Asset::RelationshipConstants::MAX_RELATIONSHIPS_PER_PAGE, custom_message: :per_page_invalid,
      message_options: { max_value: Asset::RelationshipConstants::MAX_RELATIONSHIPS_PER_PAGE } }
    validates :order_type, custom_inclusion: { in: ApiConstants::ORDER_TYPE }
  end
end
