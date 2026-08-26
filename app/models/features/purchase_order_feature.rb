class PurchaseOrderFeature < Features::Feature
  include Itil::OthersRedis
  include ::ModelUtilitiesConcerns::ValidationErrors
  include Reports::Freshvisuals::ConfigPublisher

  after_commit :seed_data, on: [:create]

  def trigger_post_signup_callbacks
    seed_data
  end

  private

  def seed_data
    remove_others_sorted_key(Itil::RedisKeys::PURCHASE_ORDER_DATA_DROP, account.id) && return
    account.make_current unless Account.current == account
    # we will remove following line after GA, and seeding will happen at the time of account signup only

    SeedFu::PopulateSeed.populate(Itil::FeatureConstants::FIXTURE_PATHS, ['812_purchase_order_forms.rb'])
    SeedFu::PopulateSeed.populate(Itil::FeatureConstants::FIXTURE_PATHS, ['813_purchase_order_email_notification.rb', '814_purchase_order.rb']) if  !account.cloned_account? && !account.sandbox_account? && !Thread.current[:account_clone]
    sync_params = { account_id: Account.current.id, model: :purchase_order_static_property, pipeline: Central::Sync::Constants::PIPELINE[0], meta: Central::Sync::Constants::RESYNC_META }
    job_id = SidekiqWorker.enqueue_at(2.minute.from_now, Central::SyncWorker, sync_params)
    Rails.logger.info("Enqueue purchase order static data central push  for account: #{Account.current.id}, job_id: [#{job_id}], params: [#{sync_params}]")
  end
end
