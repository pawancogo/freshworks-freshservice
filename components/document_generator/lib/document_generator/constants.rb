# frozen_string_literal: true
module DocumentGenerator
  module Constants
    FAILED = 'failed'
    PENDING = 'pending'
    COMPLETED = 'completed'
    ESIGN_LIMIT_REACHED = 'e_signature_limit_reached'
    ESIGN_EMAIL_VALIDATION_FAILED = 'e_signature_email_validation_failed'
    config = Psych::load_file(Rails.root.join('config/aspose.yml'))[Rails.env].deep_symbolize_keys!
    PRIVATE_KEY = config[:private_key].to_s
    PUBLIC_KEY = config[:public_key].to_s
    REQUESTER_ACTIONS = %w(template_properties fetch_draft_document generate_document document_preview fetch_update_preview)
    HALF_INCH_SPACING_SIZE = '360'
    TABLE_ROW_HEIGHT_SIZE = 1440
    TABLE_HEADER_ROW_HEIGHT_SIZE = 1440
    TABLE_CELL_WIDTH_SIZE = 2400
    TOTAL_TABLE_CELL_WIDTH_SIZE = 9160
    TABLE_BORDER_COLOR = 'eceff1'
    MAX_TABLE_ROW_SIZE = 30
    CUSTOM_FONTS_FOLDER_ASPOSE_CLOUD = 'custom-fonts'
    RTS_DOCUMENT_CHANNEL_NAME = 'fs_ticket_requested_item_'
    DOCUMENT_RTS_EVENT_CONTEXT_TYPE = 'esm_requested_item_rts'
  end
end
