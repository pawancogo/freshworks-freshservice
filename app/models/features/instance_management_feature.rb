# frozen_string_literal: true
class InstanceManagementFeature < Features::Feature
  after_create_commit :create_cloned_instance
  after_destroy_commit :remove_cloned_instance

  def trigger_post_signup_callbacks
    InstanceManagement::ClonedInstance.create_default_instance
  end

  private

  def create_cloned_instance
    account.add_feature(:instance_management_enable) if !Thread.current[:account_clone] && (account.subscription.active? || (account.cloned_account? && !account.detached_clone_account?))
    InstanceManagement::ClonedInstance.create_default_instance

    MigrationService::Steps::OrganizeWs::ApiNamePopulator.try_enqueue_api_name_populator(account, 'FeatureEnablement')
  end

  def remove_cloned_instance
    Rails.logger.info("IM Feature Destroy for #{account.id}")
    account.remove_feature(:instance_management_enable)
    return unless account.current_instance&.production?
    return if account.cloned_instances.other_active_instances.blank?
    # delete the limit key
    $redis_others.del(Redis::RedisKeys::IM_CLONE_LIMIT % { account_id: Account.current.id })
    # Mark as feature removal when IM feature is being removed
    SidekiqWorker.enqueue(
      InstanceManagement::UpdateClonedInstances,
      {
        action: 'soft_delete',
        account_id: account.id,
        deleted_via: 'feature_removed'
      }
    )
  end
end
