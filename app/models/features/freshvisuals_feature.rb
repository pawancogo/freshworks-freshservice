class FreshvisualsFeature < Features::Feature

  include Itil::OthersRedis
  include Reports::Freshvisuals::ConfigPublisher
  include Reports::Freshvisuals::ErmFeatureConfig

  after_create :seed_data
  after_destroy :remove_data

  def trigger_post_signup_callbacks
    GlobalSidekiqWorker.enqueue(Itil::AnalyticReports::FeatureUpdate, { action: 'activate', acc_id: account.id, migration_required: false, account_mode: account.mode }) unless account.access_only_analytics?
    Reports::FreshvisualConfigWorker.new.perform({ account_id: account.id, new_account: true }) if account.sync_freshvisuals_config?
  end

  private

  def remove_data
    begin
      return if account.access_analytics?
      acc = self.account
      acc.set_data_drop_key(:freshvisuals)
      params = { action: 'deactivate', acc_id: acc.id, account_mode: acc.mode }
      Rails.logger.info "Freshvisuals deactivate for account: [#{acc.id}]"
      GlobalSidekiqWorker.enqueue(Itil::AnalyticReports::FeatureUpdate, params)
    rescue => e 
      NewRelic::Agent.notice_error(e, description: "Error occured while removing data for FreshvisualsFeature with
        ACCOUNT ID = #{self.account.id}")
    end
  end

  def seed_data
    return true if (self.account.new_signup? || Rails.env.test?)
    redis_key = Itil::RedisKeys::FRESHVISUALS_DATA_DROP   
    migration_required = false
    if sorted_key_exists(redis_key,account.id) #Remove data drop key if feature is added within 30 days
      remove_others_sorted_key(redis_key,account.id) #ETL feature retained for 30 days  
    else
      migration_required = true
      account.add_feature(:factory_reports)  #Post 30 days add ETL feature   
    end
    params = { action: 'activate', acc_id: account.id, migration_required: migration_required, account_mode: account.mode }
    Rails.logger.info "Freshvisuals activate for account: [#{account.id}] with migration_required: [#{migration_required}]"
    GlobalSidekiqWorker.enqueue(Itil::AnalyticReports::FeatureUpdate, params)
  end
end