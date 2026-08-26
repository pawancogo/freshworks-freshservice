# frozen_string_literal: true
module Itil
  class ApiPlanningFieldsValidation < ApiValidation
    include Itil::AttachmentValidation

    attr_accessor :description, :attachments

    validates :description, required: true,
      data_type: { rules: String, allow_nil: false, allow_blank: false },
      custom_length: { maximum: ApiConstants::MAX_LENGTH_TEXT }

    validate :utf8_invalid_sequences

    private

    def validate_attachment_size?
      private_api?
    end

    # Note: cloud attachment support is not present in itil planning fields.
    def validate_cloud_attachment?
      false
    end

    def utf8_invalid_sequences
      utf8_seq_obj = Utils::Utf8::SequenceValidation.new(description: description, return_error_string: 'invalid byte sequence in description')
      errors.add(:utf8_invalid_sequences, utf8_seq_obj.error) unless utf8_seq_obj.validate?
   end
  end
end
