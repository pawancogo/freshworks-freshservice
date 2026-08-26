# frozen_string_literal: true
module Catalog::AttachmentValidation
  extend ActiveSupport::Concern
  included do
    # Attachment validations
    validates :attachments,
      data_type:
        { rules: Array, allow_nil: true },
      array:
        { data_type: { rules: Integer, allow_nil: false } }, if: :private_api?

    validates :attachments,
      data_type: { rules: Array, allow_nil: true },
      array: {
        data_type: { rules: ApiConstants::UPLOADED_FILE_TYPE, allow_nil: false }
      },
      file_size: {
        max: proc { AccountConstants.max_attachment_size_bytes },
        base_size: proc { |x| ValidationHelper.attachment_size(x.item) }
      }, unless: :private_api?

    validates :cloud_attachments, data_type: {
      rules: Array,
      allow_nil: true
    },
    array: {
      data_type: {
        rules: Hash,
        allow_nil: false
      }
    }
  end
end
