# frozen_string_literal: true
class ServiceBot::RegistrationWorker < BaseWorker
  include ServiceBot::Constants
  include ServiceBot::AuthorizationHelper

  sidekiq_options queue: :freshchannel_config, retry: 1
  attr_accessor :msteam_configs

  def perform(args = {})
    args.deep_symbolize_keys!
    @msteam_configs = args[:configs] || {}
    case args[:action].to_sym
    when :uninstall
      deregister_channels
      deregister_freddy
    when :clear_user
      clear_user_from_channels(args[:email_id])
    end
  end

  private

  def deregister_channels
    log_channel_id
    response = IntegrationServices::Services::Freshchannel::ChannelDeregisterer.new(channel_id: channel_id).call
    Rails.logger.info("deregister resp: #{response.body}")
  rescue RestClient::Exception => exception
    Rails.logger.info("err: #{exception}, err_response: #{exception.response}")
    NewRelic::Agent.notice_error(exception)
  rescue StandardError => exception
    Rails.logger.info("Error while de registering with channels #{exception}")
    NewRelic::Agent.notice_error(exception)
  end

  def channel_id
    msteam_configs.dig(:inputs, :channel_id)
  end

  def log_channel_id
    Rails.logger.info("ch_id: #{channel_id}, acc_id: #{Account.current.id}")
  end

  def deregister_freddy
    Rails.logger.info("De registering freddy")
    freddy_sync_bots(:uninstall)
  end

  def freddy_sync_bots(action)
    IntegrationServices::Services::Freddy::Updater.new(action: action, application_name: 'msteams').call
  rescue StandardError => exception
    Rails.logger.info("Error while registering with freddy #{exception}")
    NewRelic::Agent.notice_error(exception)
  end

  def clear_user_from_channels(email_id)
    url = "#{FRESHCHANNEL_CONFIG[:base_url]}#{FRESHCHANNEL_CONFIG[:delete_user_path] % {channel_id: channel_id}}"
    headers = channel_headers.merge({'profileUniqueId' => email_id, 'channelType' => 'MS_TEAMS'})
    http_request(headers, url, {}, :delete, :channels) do |exception|
      Rails.logger.error("Error while deleting user #{email_id} and channel_id #{channel_id} from channels")
      NewRelic::Agent.notice_error(exception)
    end
  end

  def channel_headers
    {
        'authorization' => FRESHCHANNEL_CONFIG[:basic_token],
        'ACCOUNT_ID' => Account.current.id.to_s,
        'Content-Type' => 'application/json'
    }
  end

  def http_request(headers, url, body, method, handler, &block)
    begin
      response = VirtualAgent::FreshchannelProxy.new(
        headers: headers,
        body: body,
        request_method: method,
        url: url,
        handler_type: handler
        ).call
      response
    rescue => e
      yield(e)
    end
  end

  # def ms_teams_config
  #   msteam_app = Account.current.installed_apps_from_cache[:msteams]
  #   return unless msteam_app
  #   msteam_app.configs.deep_symbolize_keys
  # end
end
