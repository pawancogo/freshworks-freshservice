# frozen_string_literal: false

module DocumentGenerator
  class AttachmentValidation < ApiValidation
    attr_accessor :content_file_name, :content_file_size

    validates :content_file_name, data_type: { rules: String}
    validates :content_file_size, numericality: {
      only_integer: true,
      less_than_or_equal_to: AccountConstants.max_attachment_size_bytes,
      message: I18n.t('file_attachment.errors.account_max_limit_reached', max_size: 25) }
    validate :check_supported_type

    def initialize(request_params)
      super(request_params)
    end

    def check_supported_type
      errors.add(:content_type, I18n.t('js_translations.document_generator.validation.not_supported_attachment')) if !File.extname(content_file_name).in?(DocTemplate::Constants::SUPPORTED_ATTACHMENT_TYPE)
    end
  end
end
