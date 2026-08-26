# frozen_string_literal: true
module Communication
  class EmailNotifier < ApplicationMailer
    include EmailHelper

    def send_communication(communication, headers, to_emails)
      return if spammer?(Account.current, communication, to_emails)

      set_common_headers(headers, communication)
      body = communication.message
      set_email_config(communication.messagable.reply_email_config)

      headers[:to] = to_emails
      send_mail(communication, headers, body)
    end

    def send_preview(communication, headers, to_emails)
      return if spammer?(Account.current, communication, to_emails)

      set_common_headers(headers, communication)

      headers[:to] = to_emails
      body = communication.message
      set_email_config(communication.messagable.reply_email_config)
      send_mail(communication, headers, body)
    end

    private

    def send_mail(communication, headers, body)
      include_attachments(communication)
      mail(headers) do |part|
        @body_html = body
        part.html { render 'email_communication' }
      end
    end

    def include_attachments(communication)
      # all attachments will include both in place attachment and shared_attachments
      communication.all_attachments.each do |attachment|
        attachments[attachment.content_file_name] = {
          mime_type: attachment.content_content_type,
          content: Paperclip.io_adapters.for(attachment.content).read
        }
      end
    end

    def set_common_headers(headers, communication)
      headers.merge!(make_header('Communication Notification', Account.current.id, nil, communication.object_id, nil,
                                 TicketConstants::SOURCE_KEYS_BY_TOKEN[:email]))
    end

    def spammer?(account, model, email_attributes, email_sub_attribute = nil)
      args = {
        identifier: account.id,
        model: model,
        email_attributes: email_attributes,
        email_sub_attribute: email_sub_attribute
      }
      account.created_at > 14.days.ago && account.subscription_from_cache.trial? &&
        !BaseRedis::SpamWatcher.sismember?(Redis::RedisKeys::SPAM_WHITELISTED_ACCOUNTS, account.id) &&
        SpamWatcher::Analyser.spam?(SpamWatcher::MailTracker, account, args)
    end
  end
end
