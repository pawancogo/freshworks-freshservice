# frozen_string_literal: true

class AlertManagementFeature < Features::Feature
  include ::FeatureConcerns::TicketSources
  include Reports::Freshvisuals::ConfigPublisher
  after_commit :seed_data, :create_display_alert_intelligence_feature, :enqueue_citadel_alert_extra_domains, on: :create
  after_commit :disable_ams, :remove_display_alert_intelligence_feature, on: :destroy

  private

  def source_token
    :alerts
  end

  def enqueue_citadel_alert_extra_domains
    SidekiqWorker.enqueue(UpdateCitadel, { action: :update_account, extra_domains_action: 'add_alert_management_domains' })
  end

  def seed_data
    redis_key = Itil::RedisKeys::ALERT_MANAGEMENT_DATA_DROP
    return unless BaseRedis.sorted_key_exists(redis_key, account.id)
    BaseRedis.remove_others_sorted_key(redis_key, account.id)
    Ams::AccountUpdater.enqueue(state: true)
  end

  def disable_ams
    # Set ams account to inactive when feature is removed
    account.set_data_drop_key(:alert_management)
    Ams::AccountUpdater.enqueue(state: false)
  end

  def create_display_alert_intelligence_feature
    account.add_feature(:display_alert_intelligence) unless account.is_sandbox?
  end

  def remove_display_alert_intelligence_feature
    account.remove_feature(:display_alert_intelligence)
  end
end
