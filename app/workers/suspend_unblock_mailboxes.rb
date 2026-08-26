# frozen_string_literal: true
class SuspendUnblockMailboxes < BaseWorker
  sidekiq_options queue: :custom_mailbox_status_poller, retry: 3

  def perform(args)
    MailboxSuspendUnblockService.call(action: args[:action])
  end
end
