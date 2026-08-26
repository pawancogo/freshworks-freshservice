# frozen_string_literal: true
class RefreshInlineAttachments < BaseWorker
  sidekiq_options queue: :refresh_inline_attachments

  def perform(args)
    SidekiqWorker.enqueue(RefreshInlineAttachments::TransformUrlCannedResponses, args)
  end
end
