# frozen_string_literal: true
class MailboxSuspendUnblockService < ApplicationService
  attr_reader :imap_exist, :smtp_exist, :action

  def initialize(action:)
    @imap_exist = current_account.imap_mailboxes.exists?
    @smtp_exist = current_account.smtp_mailboxes.exists?
    @action = action
  end

  def call
    return unless imap_exist || smtp_exist
    push_to_email_service(build_params)
  end

  private

  def build_params
    { account_id: Account.current.id }.tap do |params|
      params[:custom_mailbox_incoming] = true if imap_exist
      params[:custom_mailbox_outgoing] = true if smtp_exist
    end
  end

  def push_to_email_service(params)
    log_with_tags("params:#{params.to_json},action:#{action}")
    response = EmailServiceProxy.new(body: params, config_keys: [:mailbox, "#{action}_path".to_sym], request_method: 'post').call
    if response.status.eql?(200)
      process_success_response(response.body)
      return 'success'
    end
    log_with_tags("acc:#{Account.current.id}, body:#{response.body}") # logging non 200 response
    raise StandardError.new(:service_unavailable) unless response.status.between?(400, 499)
  end

  def process_success_response(res)
    incoming_status = res.dig('custom_mailbox_incoming', 'Status')
    outgoing_status = res.dig('custom_mailbox_outgoing', 'Status')
    log_with_tags("Partially successful : #{res}") if incoming_status&.eql?('Failure') || outgoing_status&.eql?('Failure')
  end

  def log_with_tags(msg)
    Rails.logger.tagged('CUSTOM_MAILBOX_SUSPEND_UNBLOCK') { Rails.logger.info(msg) }
  end
end
