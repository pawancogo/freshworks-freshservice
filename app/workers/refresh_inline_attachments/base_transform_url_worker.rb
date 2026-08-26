# frozen_string_literal: true
class RefreshInlineAttachments
  class BaseTransformUrlWorker < BaseWorker
    sidekiq_options queue: :refresh_inline_attachments, retry: 1

    include InlineAttachmentsConcern

    BATCH_SIZE = 100

    def perform(args)
      @old_domain = args[:old_domain]
      @new_domain = Account.current.full_domain

      begin
        process_records
        enqueue_next_worker(args)
      rescue => e
        handle_error(e)
        raise e
      end
    end

    private

    # Abstract method to be implemented by subclasses
    def process_records
    end

    # Abstract method to be implemented by subclasses
    def next_worker
    end

    # Enqueue the next worker in the chain
    def enqueue_next_worker(args)
      SidekiqWorker.enqueue(next_worker, args)
    end

    # Handle errors and log them
    def handle_error(error)
      Rails.logger.info "Error in refreshing URL of inline attachment for #{self.class.name} of #{Account.current.id} with => #{error.message}"
      params = { account_id: Account.current.id }
      NewRelic::Agent.notice_error(error, params)
    end
  end
end
