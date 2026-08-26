# frozen_string_literal: true

class ConfigureMailbox < BaseWorker
  sidekiq_options queue: :custom_mailbox_status_poller, retry: 3

  attr_reader :is_shared_mailbox
  def perform(args)
    @is_shared_mailbox = args[:is_shared_mailbox]
    if args[:action].eql?('delete')
      push_to_email_service(args[:action], build_params_for_delete(args))
    else
      email_config = Account.current.all_email_configs.find_by(id: args[:email_config_id])
      return unless email_config && (email_config.smtp_mailbox.present? || email_config.imap_mailbox.present?)
      push_to_email_service(args[:action], build_params(email_config, args))
    end
  end

  private

  def build_params(email_config, args)
    {
      account_id: Account.current.id,
      config_id: email_config.id
    }.tap do |params|
      params[:custom_connection_timeout] = get_mailbox_connection_timeout if email_config.oauth? || Account.current.mailbox_custom_timeout?
      params[:custom_mailbox_incoming] = imap_params(email_config.imap_mailbox, email_config) if args[:imap_id] && email_config.imap_mailbox
      params[:custom_mailbox_outgoing] = smtp_params(email_config.smtp_mailbox, email_config) if args[:smtp_id] && email_config.smtp_mailbox
    end
  end

  def get_mailbox_connection_timeout
    (BaseRedis.get_key(Redis::RedisKeys.key(:mailbox_connection_timeout, Account.current.id)) || MailboxValidator::MAILBOX_TIMEOUT).to_i
  end

  def imap_params(imap, email_config)
    {
      user_name: imap.user_name,
      password: imap.decrypt_password,
      password_enc_algorithm: MailboxConstants::ENCRYPTION_ALGORITHAM,
      server_name: imap.server_name,
      server_port: imap.port,
      authentication_type: imap.authentication,
      delete_from_server: imap.delete_from_server,
      use_ssl: imap.use_ssl,
      to_email: email_config.to_email,
      folder_list: {
        standard: ['inbox'],
        custom: []
      },
      execute_folder_select: true,
      time_zone: Account.current.time_zone,
      timeout: imap.timeout,
      pod_info: ShardMapping.fetch_by_account_id(Account.current.id).pod_info
    }.tap do |params|
      set_auth_params(params) if params[:authentication_type].match?(/oauth/)
      params[:custom_mailbox_type] = MailboxConstants::MS_GRAPH_API if imap.graph_connection?
      params[:support_email_id] = email_config.reply_email if imap.graph_connection? && is_shared_mailbox
    end
  end

  def smtp_params(smtp, email_config)
    {
      user_name: smtp.user_name,
      password: smtp.decrypt_password,
      password_enc_algorithm: MailboxConstants::ENCRYPTION_ALGORITHAM,
      server_name: smtp.server_name,
      server_port: smtp.port,
      authentication_type: smtp.authentication,
      use_ssl: smtp.use_ssl,
      reply_email: email_config.reply_email,
      domain: Account.current.full_domain
    }.tap do |params|
      set_auth_params(params) if params[:authentication_type].match?(/oauth/)
      params[:custom_mailbox_type] = MailboxConstants::MS_GRAPH_API if smtp.graph_connection?
    end
  end

  def build_params_for_delete(args)
    {
      account_id: Account.current.id,
      org_id: '',
      config_id: args[:email_config_id]
    }.tap do |params|
      params[:custom_mailbox_incoming] = true if args[:imap_id]
      params[:custom_mailbox_outgoing] = true if args[:smtp_id]
      params[:custom_mailbox_type] = MailboxConstants::MS_GRAPH_API if args[:ms_graph]
    end
  end

  def push_to_email_service(meth, params)
    log_params = params.deep_dup
    unless meth.eql?('delete')
      log_params[:custom_mailbox_incoming].delete(:password) if log_params[:custom_mailbox_incoming]
      log_params[:custom_mailbox_outgoing].delete(:password) if log_params[:custom_mailbox_outgoing]
    end
    log_with_tags("params:#{log_params.to_json},meth:#{meth}")

    headers = {
      'Authorization' => EMAIL_SERVICE_CONFIG[:token],
      'Content-Type' => 'application/json',
      'X-Request-Id' => jid
    }
    client = ServiceHelpers::ServiceClient.new(
      headers,
      params.to_json,
      meth,
      EMAIL_SERVICE_CONFIG[:mailbox][:configure_url],
      :custom_mailbox
    )
    response = client.make_request
    return if response.code == 200
    parsed_response = JSON.parse(response.body)

    log_with_tags("acc:#{Account.current.id}, uuid:#{parsed_response['RequestId']}, msg:#{parsed_response['Message']}")

  rescue Circuitbox::OpenCircuitError, Circuitbox::ServiceFailureError
    raise StandardError.new(I18n.t('mailbox.custom_smtp.service_unavailable'))
  rescue => e
    log_with_tags("acc:#{Account.current.id}, msg:#{e.message}")
  end

  def set_auth_params(hash)
    if hash[:authentication_type].eql?('google_oauth')
      hash[:email_provider_type] = 'GMAIL'
    else
      hash[:email_provider_type] = 'O365'
    end
    hash[:authentication_type] = 'XOAUTH2'
    hash
  end

  def log_with_tags(msg)
    Rails.logger.tagged('CUSTOM_SMTP') { Rails.logger.info(msg) }
  end
end
