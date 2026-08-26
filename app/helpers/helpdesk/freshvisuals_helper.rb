# frozen_string_literal: true

module Helpdesk::FreshvisualsHelper
  include Itil::AnalyticReports::AuthHelper

  def deactivate_freshvisuals
    GlobalSidekiqWorker.enqueue(Itil::AnalyticReports::FeatureUpdate, {action: 'deactivate', acc_id: account.id, account_mode: account.mode})
  end

  def reactivate_freshvisuals
    GlobalSidekiqWorker.enqueue(Itil::AnalyticReports::FeatureUpdate, {action: 'activate', acc_id: account.id, account_mode: account.mode})
  end

  def agent_reports_count(user_id)
    begin
      resp = HTTParty.get(REPORTS_COUNT_URL, {
        headers: { 'Content-Type': 'application/json',
                   'auth': analytics_auth_token,
                   'appName': WorkspaceStrategies::Helpers::Analytics.fetch('client_name')},
        body: { tenantId: Account.current.id, parentUserId: user_id}.to_json,
        timeout: 60
      })
      Rails.logger.error "[FV-RC-FAILED] Failed to fetch analytics user reports count for user_id: #{user_id}, acc: #{Account.current.id} due to #{resp}" unless resp.success?
    rescue => error
      Rails.logger.error "[FV-RC-FAILED] Failed to fetch user reports count for user_id: #{user_id}, acc: #{Account.current.id} due to #{error.message} with #{error.backtrace.join("\n")}"
    end
    resp
  end
end
