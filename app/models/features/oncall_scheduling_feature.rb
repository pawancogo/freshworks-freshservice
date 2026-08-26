# frozen_string_literal: true

class OncallSchedulingFeature < Features::Feature
  after_commit :seed_data, on: [:create]

  include ::ModelUtilitiesConcerns::ValidationErrors
  include Reports::Freshvisuals::ConfigPublisher

  after_commit :enable_ocs, on: :create
  after_commit :disable_ocs, on: :destroy

  def trigger_post_signup_callbacks
    seed_data
    Rails.logger.info("enable_ocs - trigger_post_signup_callbacks Enabling OCM flags for new accounts #{Account.current.id}")
    enable_ocm_flags_for_new_accounts
  end

  private

  def seed_data
    account.make_current unless Account.current == account
    SidekiqWorker.enqueue(PopulateWorkspaceData, { account_id: account.id, fixture_path: Workspace::WORKSPACE_PATHS, workspace_level_filter: ['10110w_ocs_email_notifications.rb'] })
  end

  # Re-enabling when an account upgrades within retention period
  def enable_ocs
    redis_key = Itil::RedisKeys::ONCALL_SCHEDULING_DATA_DROP
    enable_ocm_flags_for_new_accounts
    # remove_others_sorted_key returns true if key exists and it is deleted
    # not relying on subscription cache as it may not be updated at this point.
    BaseRedis.remove_others_sorted_key(redis_key, account_id) &&
      (account.subscription.active? ? Ocs::Worker::UpdateAccount.update_status(account_id, 'ACTIVE') : Ocs::Worker::UpdateAccount.update_status(account_id, 'TRIAL'))
  end

  def disable_ocs
    # Set ocs account to inactive when feature is removed
    account.set_data_drop_key(:oncall_scheduling)
    Ocs::Worker::UpdateAccount.update_status(account.id, 'INACTIVE')
  end

  private

  def enable_ocm_flags_for_new_accounts
    Rails.logger.info("Enabling OCM flags for new accounts #{Account.current.id}")
    %w[inc_notification_data_migration denormalized_flow_execution].each do |flag_name|
      redis_key = Itil::RedisKeys::ONCALL_DATA_MIGRATION_FLAG % { flag_name: flag_name }
      next unless BaseRedis.key_exists?(redis_key)

      FeatureManagement::Api::AccountFeatures.override_feature(
        account_id: Account.current.id,
        feature_name: flag_name,
        enabled: true
      )
    end
  rescue Exception => e
    Rails.logger.error("Failed to enable oncall scheduling feature flags: #{e.message}")
  end
end
