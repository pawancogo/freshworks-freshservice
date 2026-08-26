# frozen_string_literal: true

class PopulateSeedData < BaseWorker
  include WorkspaceHelper
  attr_accessor :params, :current_account
  sidekiq_options queue: :signup, retry: 5

  sidekiq_retries_exhausted do |msg, ex|
    sidekiq_retry_handler(msg, ex)
  end

  def perform(args)
    set_params(args)
    Sharding.admin_select_shard_of(args[:current_account_id]) do
      @current_account = Account.fetch_by_id(args[:current_account_id]).make_current
      ::TimeZone.set_time_zone
      if non_esm?
        seed_data
      else
        perform_esm_seed
      end
    end
  end

  private

  def self.sidekiq_retry_handler(msg, _ex)
    notify_on_retries_exhausted('PopulateSeedData retries exhausted', msg['args'].inspect)
    super
  end

  def set_params(args)
    @params = args
  end

  def non_esm?
    !params[:workspace_id]
  end

  def perform_esm_seed
    raise "perform_esm_seed_workspace_not_in_db account_id:#{current_account.id} workspace_id:#{params[:workspace_id]}" unless workspace.present?

    lws_key = Redis::RedisKeys::LOCAL_WS_TO_SEED % {account_id: current_account.id}
    if global_workspace? || global_workspace_completed? || (current_account.created_at < 1.day.ago)
      set_user
      set_request_store_current_workspace
      seed_data

      if global_workspace?
        set_global_workspace_completed
        BaseRedis.smembers(lws_key).each do |ws_params|
          lws_jid = GlobalSidekiqWorker.enqueue(PopulateSeedData, JSON.parse(ws_params))
          Rails.logger.info("enqueuing_local_ws_seeding_from_global account_id:#{current_account.id} #{lws_jid}")
        end
        BaseRedis.remove_key(lws_key)
      end
    else
      BaseRedis.sadd(lws_key, params.to_json)
      Rails.logger.tagged('WORKSPACE-POPULATE_SEED_DATA_RESYNC') do
        Rails.logger.info("skipping_local_ws_seeding_from_global account_id:#{current_account.id} local_ws_params:#{params.to_json}")
      end
    end
  end

  def set_user
    current_account.users.find_by(id: params[:current_user_id])&.make_current
  end

  def set_request_store_current_workspace
    Current.workspace_creation_seeding = { workspace_id: params[:workspace_id], workspace_name: Workspace.current.name, template_type: params[:template_type], primary: Workspace.current.primary?, state: Workspace.current.state, selected_request_type: params[:selected_request_type] }
  end

  def workspace
    current_account.workspaces.find_by(display_id: params[:workspace_id])&.make_current
  end

  def seed_data
    switch_to_multi_workspace
    SeedFu::PopulateSeed.populate(params[:fixture_path], params[:filter])
    current_account.populate_main_portal_settings
  end

  def global_workspace?
    @global_workspace ||= params[:workspace_id] && (params[:workspace_id].to_i == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
  end

  def global_workspace_completed?
    BaseRedis.get_key("ESM_WORKSPACE::#{current_account.id}") == 'true'
  end

  def set_global_workspace_completed
    BaseRedis.set_key_and_expiry("ESM_WORKSPACE::#{current_account.id}", true)
  end
end
