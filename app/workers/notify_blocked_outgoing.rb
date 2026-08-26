# frozen_string_literal: true

class NotifyBlockedOutgoing < BaseWorker
  include SlackNotificationHelper

  sidekiq_options queue: :scripts

  def perform(args)
    args.deep_symbolize_keys!
    mail_args = safe_send("#{args[:action]}_content", args[:content_info])
    CustomMailer.post(mail_args).deliver_custom
    send_block_notification_to_support(
      account_id: args[:content_info][:account_id],
      full_domain: args[:content_info][:full_domain],
      message: mail_args[:subject],
      entity: 'Outgoing Emails'
    ) unless args[:action].to_s.eql?('suspicious_account')
  end

  private

  def block_account_content(args)
    {
      subject: "FS : outgoing blocked : #{args[:account_id]} : #{args[:full_domain]}",
      content: "The outgoing of account #{args[:full_domain]} is blocked due to spamming. <br>type: outgoing_blocked\r\n<br>account_id: #{args[:account_id]}\r\n<br>account_domain: #{args[:full_domain]}"
    }
  end

  def suspicious_account_content(args)
    {
      subject: "FS : suspicious spam account : #{args[:account_id]} : #{args[:full_domain]}",
      content: "The account #{args[:full_domain]} is suspicious. Please check and block the account or outgoing if it is spamming. <br>type: suspicious_spam_account\r\n<br>account_id: #{args[:account_id]}\r\n<br>account_domain: #{args[:full_domain]}"
    }
  end

  def ticket_limit_crossed_content(args)
    {
      to: Helpdesk::EMAIL[:devops_email],
      cc: '',
      subject: "Account (account_id: #{args[:account_id]}) outgoing blocked due to daily ticket count reached",
      content: "The outgoing of account #{args[:full_domain]} is blocked due to daily ticket count (#{args[:ticket_threshold]}) reached"
    }
  end

  def global_cc_restriction_content(args)
    {
      to: Helpdesk::EMAIL[:devops_email],
      cc: '',
      subject: "Account (account_id: #{args[:account_id]}) outgoing blocked due to global cc restrictions",
      content: "The outgoing of account #{args[:full_domain]} is blocked due to global cc restrictions"
    }
  end

  def user_limit_crossed_content(args)
    {
      to: Helpdesk::EMAIL[:devops_email],
      cc: '',
      subject: "Account (account_id: #{args[:account_id]}) outgoing blocked due to daily user creation from email threshold exceeded",
      content: "The outgoing of account #{args[:full_domain]} is blocked due to daily user creation from emails count (#{args[:user_threshold]}) has reached"
    }
  end
end
