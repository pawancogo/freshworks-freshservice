# frozen_string_literal: true

module Communication
  class CommunicationPathValidation < ApiValidation
    include Constants
    include ZoomConstants
    attr_accessor :channel_type, :per_page, :page

    validates :channel_type, required: true, data_type: { rules: String }, custom_inclusion: { in: CHANNEL_HANDLERS.keys }
    validates :page, custom_numericality: { only_integer: true, greater_than: 0, force_allow_string: true }
    validates :per_page, custom_numericality: { only_integer: true, greater_than: 0, force_allow_string: true,
                                                less_than_or_equal_to: ZOOM_NON_DELETED_MEETINGS_LIMIT, custom_message: :per_page_invalid,
                                                message_options: { max_value: ZOOM_NON_DELETED_MEETINGS_LIMIT } }
  end
end
