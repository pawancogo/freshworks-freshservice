# frozen_string_literal: true

module Itil::AttachmentValidation
  extend ActiveSupport::Concern
  included do
    # Attachment validations for Problem and Change module

    # Case for public api for both update and create
    validates :attachments,
              data_type:
                { rules: Array, allow_nil: true },
              array:
                { data_type: { rules: ApiConstants::UPLOADED_FILE_TYPE, allow_nil: true } },
              file_size: {
                max: proc { AccountConstants.max_attachment_size_bytes },
                base_size: proc { |x| ValidationHelper.attachment_size(x.item) }
              }, if: :validate_attachment_public?

    # Case for private api both create and update
    validates :attachments,
              data_type:
                { rules: Array, allow_nil: true },
              array:
                { data_type: { rules: Integer, allow_nil: false } }, on: [:create, :update], if: :validate_attachment_private?
    validate :validate_attachments_size, if: -> { validate_attachment_size? && attachments.present? && errors[:attachments].blank? }

    validates :cloud_attachments,
              data_type:
                { rules: Array, allow_nil: true },
              array:
                { data_type: { rules: Hash, allow_nil: false } }, on: [:create, :update], if: :validate_cloud_attachment?
    validate :validate_cloud_attachments, if: -> { validate_cloud_attachment? && cloud_attachments.present? && errors[:cloud_attachments].blank? }

    private

    # on create/update action private api to check array of attachment ids presence
    def validate_attachment_private?
      private_api?
    end

    # on create/update action public api to check array of attachment as binary
    def validate_attachment_public?
      !private_api?
    end

    def validate_attachment_size?
      # default nil to avoid existing validation breakages
    end

    # on create/update action private api to check cloud attachment array presence
    # if this is not required for the model, skip in the child validator.
    def validate_cloud_attachment?
      private_api?
    end

    def validate_attachments_size
      local_attachments_size = compute_local_attachments
      errors.add(:attachments, :invalid_attachments) and return unless local_attachments_size
      @attachments_content_size = local_attachments_size
      validate_attachment_size(:attachments)
    end

    def validate_shared_attachments
      return if errors[:attachments].present?
      shared_attachments_size = compute_shared_attachments
      errors.add(:shared_attachments, :invalid_shared_attachments) and return unless shared_attachments_size
      @attachments_content_size = 0 if @attachments_content_size.nil?
      @attachments_content_size += shared_attachments_size
      validate_attachment_size(:shared_attachments)
    end

    def validate_cloud_attachments
      cloud_attachments.each do |cloud_file_hash|
        ckeys = cloud_file_hash.keys
        errors.add(:cloud_attachments, :invalid_fields) and return if ckeys.size != 3 || (ApiConstants::CLOUD_ATTACHMENT_FIELDS - ckeys).present?
        errors.add(:cloud_attachments, :invalid_provider) and return unless Integrations::Constants::CLOUD_APPS.include?((cloud_file_hash[:provider])&.to_sym)
      end
    end

    def validate_attachment_size(code)
      max_size = AccountConstants.max_attachment_size_limit * ApiConstants::MB
      return unless @attachments_content_size > max_size
      errors.add(code, :invalid_size, current_size: @attachments_content_size, max_size: max_size)
    end

    def compute_local_attachments
      Account.current.attachments.find(attachments).map(&:content_file_size).sum rescue nil
    end

    # If invalid attachments present returns nil otherwise sum of file sizes
    def compute_shared_attachments
      Account.current.attachments.shared.find(shared_attachments).map(&:content_file_size).sum rescue nil
    end
  end
end
