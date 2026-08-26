# frozen_string_literal: true

module Shoryuken
  class MailboxWorker < Shoryuken::GlobalWorker
    class ReadFromS3Error < StandardError; end
    class ErrorWithNoRetry < StandardError; end

    shoryuken_options queue: SQS[:custom_mailbox_status_check]

    def perform(_sqs_msg, data)
      begin
        mailbox_data = parse_mailbox_data(data)
        mailbox_data[:messages].each do |message|
          unless account_present?(message)
            Rails.logger.info('Account id params is not present from the mailbox sqs')
            return
          end
          account_id = message[:account_id].to_i
          if outgoing_email_failure?(message)
            SidekiqWorker.enqueue(OutgoingEmailEventProcessor, message)
          elsif custom_mailbox_failure?(message)
            process_custom_mailbox_failure(account_id, message)
          elsif mailbox_rate_limited?(message)
            process_mailbox_rate_limit(account_id, message)
          end
        end
      rescue => e
        push_to_dlq(mailbox_data, data, e)
      end
    end

    def outgoing_email_failure?(message)
      # to process only ticket outgoing email failure events
      message[:mail_type]&.casecmp?('OUTGOING') && EmailNotification::TICKET_EMAIL_NOTIFICATION_TYPES.value?(message[:email_type])
    end

    def custom_mailbox_failure?(message)
      (message[:mail_type]&.casecmp?('INCOMING') && %w[IMAP MS_GRAPH_API].any? { |pt| message[:protocol_type]&.casecmp?(pt) }) || (message[:mail_type]&.casecmp?('CUSTOM_SMTP') && %w[SMTP MS_GRAPH_API].any? { |pt| message[:protocol_type]&.casecmp?(pt) })
    end

    def mailbox_rate_limited?(message)
      key = Redis::RedisKeys::EMAIL_FUP_RATE_LIMIT_NOTIFICATION % { account_id: message[:account_id], event: message[:event] }
      message[:event]&.casecmp?(MailboxConstants::RATE_LIMIT_REACHED) && !BaseRedis.key_exists?(key)
    end

    def push_to_dlq(data, msg, error)
      Rails.logger.info "Pushing job to Mailjob with no retry args - #{msg.inspect}  error - #{error.message} #{error.backtrace.join("\n")}"
      $sidekiq_backup_dlq.send_message(message_body: msg)
    end

    def parse_mailbox_data(data)
      Rails.logger.info "Mailbox_worker args #{data.inspect}"
      mailbox_data = { messages: [JSON.parse(data)].flatten }
      mailbox_data.deep_symbolize_keys!
      mailbox_data
    end

    def process_custom_mailbox_failure(account_id, message)
      Sharding.select_shard_of(account_id) do
        account = ::Account.fetch_by_id(account_id)
        account.make_current
        CustomMailboxStatusProcessor.new.perform(message)
      end
    end

    def process_mailbox_rate_limit(account_id, message)
      Sharding.select_shard_of(account_id) do
        account = ::Account.fetch_by_id(account_id)
        account.make_current
        MailboxRateLimitProcessor.new.perform(message)
      end
    end

    def account_present?(message)
      Account.reset_current
      account_id = message[:account_id]&.to_i
      account_id.present?
    end
  end
end
