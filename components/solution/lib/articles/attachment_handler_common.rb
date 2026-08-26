# frozen_string_literal: true

module Articles
  module AttachmentHandlerCommon
    def valid?
      within_attachment_limit?
    end

    def call
      associate_attachments
      assign_article_version_params
    end

    private

    def attachment_params_present?
      @attachments || @cloud_files
    end

    def within_attachment_limit?
      total_size <= AccountConstants.max_attachment_size_limit.megabytes
    end

    def current_account
      Account.current
    end
  end
end
