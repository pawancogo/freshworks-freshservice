class Asset::UpdateManagedAssets < BaseWorker
  include Itil::OthersRedis
  include FsRabbitMq::Utils

  sidekiq_options queue: :update_managed_assets

  def perform(args)
    @account_id = args[:acc_id]
    @item_arr = args[:item_arr]
    redis_key = Itil::RedisKeys::FEATURE_DATA_DISABLE % {:account_id => @account_id}
    newrelic_begin_rescue do
      handle_platform_dependency
      update_cmdb_reports
      remove_others_redis_key(redis_key)
    end
  end

private

  def update_cmdb_reports
    asset_defaults = { :account_id => @account_id }
    message = { "object"                =>  "cmdb",
                "module"                =>  "cmdb",
                "action"                =>  "update",
                "action_epoch"          =>  Time.zone.now.to_f,
                "subscriber_properties" =>  {"reports" => { "model_changes" => { :ci => {"disabled" => [false,true]}} }}
              }
    @item_arr.each do |asset_id|
      asset_defaults[:asset_id] = asset_id
      message["cmdb_properties"] = asset_defaults 
      send_message(message)
    end
  end
  
  def handle_platform_dependency
    Account.current.config_items.where(id: @item_arr).find_each do |config_item|
      config_item.generate_event_id
      # TODO: Delete below enqueue after central migration
      Search::V2::Utils.enqueue_by_id(config_item.id, @account_id, 'Cmdb::ConfigItem', nil, "#{config_item.event_uuid}-config_item_update")
      # push to central
      config_item.push_to_central_v2(config_item.collect_properties_v2)
    end
  end
end
