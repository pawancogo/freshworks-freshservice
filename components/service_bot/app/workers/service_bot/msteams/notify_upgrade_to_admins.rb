# frozen_string_literal: true
class ServiceBot::Msteams::NotifyUpgradeToAdmins
  SOLUTION_ARTICLE_URL = 'https://support.freshservice.com/en/support/solutions/articles/50000005574'
  RATELIMIT = 3000
  def initialize
    @counter = 0
  end

  def call
    send_notification
  end

  private

  def delay?
    @counter >= RATELIMIT
  end

  def increment_counter
    @counter += 1
  end

  def reset_counter
    @counter = 0
  end

  def delay_for_ratelimiting
    return unless delay?
    sleep(1.minute.to_i)
    reset_counter
  end

  def send_notification
    Sharding.run_on_all_replicas do
      AccountIterator.each(joins: :installed_applications, conditions: "installed_applications.application_id = #{msteams_application_id}") do |account|
        send_notification_for(account) if account.ms_teams_v2?
      rescue StandardError => error
        Rails.logger.info "Failed to send MSteamsOauthV2notification for Account: #{account.id} -  with error - #{error}"
      end
    end
  end

  def send_notification_for(account)
    Rails.logger.info "send_notification_for Account Id started for : #{account.id}"
    account.make_current
    return unless v1_account?
    set_current_portal
    send_notifications_to_account_admins
  end

  def send_notifications_to_account_admins
    Account.current.admin_task_agents.each do |agent|
      User.find_by(email: agent.email).make_current
      post_notification_to_msteams
    end
  end

  def set_current_portal
    Account.current.main_portal_from_cache.make_current
  end

  def post_notification_to_msteams
    handle_ratelimit
    ServiceBot::Actions::V1::PostMessage.new(payload: payload).call
  end

  def msteams_application_id
    Integrations::Application.find_by(name: 'msteams').id
  end

  def payload
    ServiceBot::Message::PayloadFactory.new(template: :oauth_v2_migration_notification_card, values: template_values).call
  end

  def template_values
    {
      translations: { authorize: I18n.t('answer_bot.templates.authorize'), learn_more: I18n.t('answer_bot.templates.learn_more'), action_required_authorize_app: I18n.t('answer_bot.templates.action_required_authorize_app'), authorize_app_description: I18n.t('answer_bot.templates.authorize_app_description') },
      solution_article_url: SOLUTION_ARTICLE_URL
    }
  end

  def v1_account?
    Account.current.installed_app_data('msteams').configs[:inputs]['version'].blank?
  end

  def handle_ratelimit
    increment_counter
    delay_for_ratelimiting
  end
end
