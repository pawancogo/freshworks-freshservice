# frozen_string_literal: true
class FreshworksSupportModeCleanup < BaseWorker
  sidekiq_options queue: :scripts, retry: 3

  def perform(args)
    return unless Account.current.er_fw_support_mode?
    Rails.logger.info("Processing worker : FreshworksSupportModeCleanup - #{args}")
    begin
      Thread.current['freshworks_support_mode_cleanup'] = true
      Account.current.agents.freshworks_support_agents.each do |fw_agent|
        user = fw_agent.user
        Rails.logger.info("freshworks agent with an email outside the freshworks domain : #{user.id}") and next unless user.email.end_with?('@freshworks.com')
        user.make_customer(via_forgot: true)
        user.forget(agent: true)
      end
    rescue => e
      Rails.logger.info "Exception while forgetting user : #{user.id}, account_id: #{account.id}, msg: #{e.message}"
    ensure
      Thread.current['freshworks_support_mode_cleanup'] = nil
    end
  end
end
