module Itil::AnalyticReports::AccountHelper
  include Itil::OthersRedis
  include Itil::AnalyticReports::AuthHelper

  def deactivate_account(account_id, account_mode)
    begin
      auth_token = JWT.encode({}, WorkspaceStrategies::Helpers::Analytics.fetch('client_secret', account_mode: account_mode), 'HS256')
      account_deactivation_url = ACCOUNT_DEACTIVATION_URL % {:account => account_id}
      resp = HTTParty.post(account_deactivation_url, {
        headers: { 'Content-Type' => 'application/json',
                    'auth' => auth_token,
                    'appName' => WorkspaceStrategies::Helpers::Analytics.fetch('client_name', account_mode: account_mode)},
        timeout: 60,
      })
      if resp.success?
        Rails.logger.info "[FV-ACCOUNT-DEACTIVATE] Account #{account_id} deactivated successfully.."
      else 
        raise StandardError.new("Account #{account_id} deactivation was not successful with #{resp.inspect}")
      end
    rescue => e
      NewRelic::Agent.notice_error(e, description: "[FV-ACCOUNT-DEACTIVATE] failed for ACCOUNT ID = #{account_id}")
      freshvisuals_dev_notification(:deactivate,account_id,e)
    end
  end

  def activate_account(account_id, account_mode)
    begin
      auth_token = JWT.encode({}, WorkspaceStrategies::Helpers::Analytics.fetch('client_secret', account_mode: account_mode), 'HS256')
      account_activation_url = ACCOUNT_ACTIVATION_URL % {:account => account_id}
      resp = HTTParty.post(account_activation_url, {
        headers: { 'Content-Type' => 'application/json',
                    'auth' => auth_token,
                    'appName' => WorkspaceStrategies::Helpers::Analytics.fetch('client_name', account_mode: account_mode)},
        timeout: 60,
      })
      if resp.success?
        Rails.logger.info "[FV-ACCOUNT-ACTIVATE] Account #{account_id} activated successfully.."
      else 
        raise StandardError.new("Account #{account_id} activation was not successful with #{resp.inspect}")
      end
    rescue => e
      NewRelic::Agent.notice_error(e, description: "[FV-ACCOUNT-ACTIVATE] failed for ACCOUNT ID = #{account_id}")
      freshvisuals_dev_notification(:activate,account_id,e)
    end
  end

  # TODO: LegacyReport: Cleanup - clean the flag also
  def update_migration_status(account_id,ongoing = false)
    acc_add_settng = Account.fetch_by_id(account_id).account_additional_settings
    data = acc_add_settng.additional_settings
    if ongoing
      data[:freshvisuals_sync_progres] = ongoing
    else 
      data.delete(:freshvisuals_sync_progres)
    end
    acc_add_settng.update_attribute(:additional_settings,data)
  end
  # TODO: LegacyReport: Cleanup
  
  def freshvisuals_dev_notification(key,account_id,e)
    return if (Rails.env.test? || Rails.env.development?)
    event = "[FV-ACCOUNT-#{key.upcase}]"
    subj = "#{event} Env: #{Rails.env} ACC ID: #{account_id}"
    message = "#{event} request failed due to #{e.message} with #{e.backtrace}"
    DevNotification.publish(SNS["pm_service_notification_topic"],subj,message)
  end

end