# frozen_string_literal: true

module Channel
  module Device42
    class AttachmentsValidation < ApiValidation
      attr_accessor :attachable_type, :attachable_id

      validates :attachable_type, presence: true, inclusion: { in: Constants::ALLOWED_ATTACHABLE_TYPES, message: :invalid_attachable_type, allow_blank: false }
      validates :attachable_id, presence: true
    end
  end
end
