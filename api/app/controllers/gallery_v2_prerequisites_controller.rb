# frozen_string_literal: true

class GalleryV2PrerequisitesController < ApiApplicationController
  include Marketplace::HelperMethods
  include Workflow::OrchestrationData
  include Marketplace::ApiMethods
  include GlobalOnlyModuleValidationConcern
  include Redis::OthersRedis

  skip_before_action :check_privilege, :load_object
  after_action :seed_orch_wf_data, only: [:update_cache], if: -> { params[:install].to_s.to_bool }
  before_action :manage_d42_and_cloud_discovery_flags, only: [:update_cache]

  # clears installed apps cache and orchestration apps cache
  def update_cache
    return head ErrorConstants::DEFAULT_HTTP_CODE unless Account.current.workflow_apps? || Account.current.workflow_orchestration?
    installed_mkp_apps_v2_key = MemcacheKeys.key(:installed_mkp_apps_v2, current_account.id)
    MemcacheKeys.delete_from_cache(installed_mkp_apps_v2_key)
    orchestration_apps_v4_key = MemcacheKeys.key(:orchestration_apps_v4, Account.current.id)
    MemcacheKeys.delete_from_cache(orchestration_apps_v4_key)
    esign_apps_key = MemcacheKeys.key(:esign_apps, Account.current.id)
    MemcacheKeys.delete_from_cache(esign_apps_key)
    storage_apps_key = MemcacheKeys.key(:storage_apps, Account.current.id)
    MemcacheKeys.delete_from_cache(storage_apps_key)
    cloud_management_apps_v1_key = MemcacheKeys.key(:cloud_management_apps_v1, Account.current.id)
    MemcacheKeys.delete_from_cache(cloud_management_apps_v1_key)
    SidekiqWorker.enqueue(WorkflowService::OrchestrationCacheUpdater, {})
    head 204
  end

  def seed_orch_wf_data
    Rails.logger.info("Seeding data with params: #{params}")
    return unless params[:extension_name].present? && (ORCH_APPS_MAP[params[:extension_name]].present? || CLOUD_APPS_MAP[params[:extension_name]].present?)
    return unless current_account.workflow_orchestration? && current_account.service_catalog_enabled? && !current_account.is_sandbox?
    config_info = account_configs.body
    Rails.logger.info("Marketplace response: #{account_configs.body.to_json}")
    if ORCH_APPS_MAP[params[:extension_name]].present?
      return unless config_info['is_wf_toggle_enabled']
    end
    SidekiqWorker.enqueue(Workflow::SeedOrchWfWorker, {app_name: params[:extension_name], config: config_info , account_id: Account.current.id } )
  end

  private

  # manage_flags_on_d42_and_cloud_apps_installation_and_unistallation
  def manage_d42_and_cloud_discovery_flags
    Rails.logger.info("Managing D42 and Cloud Discovery flags with params: #{params}")
    return unless params[:extension_name]
    begin
      if params[:install].to_s.to_bool
        handle_install_event_from_d42_and_cloud_apps
      else
        clear_itam_advanced_flag
      end
    rescue => e
      Rails.logger.error("Failed to manage D42 and cloud discovery flags: #{e.message}")
      head ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[:unprocessible_entity]
    end
  end

  def handle_install_event_from_d42_and_cloud_apps
    return unless params[:event_type] == 'install'
    if D42_APP_REQUIRING_CALLBACK.include?(params[:extension_name])
      enable_itam_advanced_and_clear_cloud_old_flag
    elsif CLOUD_APPS_REQUIRING_CALLBACK.include?(params[:extension_name])
      Rails.logger.info('Enabling Cloud old hierarchy flag')
      Account.current.enable_itam_cloud_compute_old! unless Account.current.advanced_cloud_hierarchy_migration?
    end
  end

  def clear_itam_advanced_flag
    return unless params[:event_type] == 'delete' && D42_APP_REQUIRING_CALLBACK.include?(params[:extension_name])
    Rails.logger.info('Clearing ITAM Advanced Flag')
    Account.current.clear_itam_advanced!
  end

  def enable_itam_advanced_and_clear_cloud_old_flag
    return if Account.current.itam_hybrid_discovery?
    Rails.logger.info('Enabling ITAM Advanced Flag and Clearing cloud old hierarchy flag')
    Account.current.enable_itam_advanced!
    if Account.current.itam_asset_pricing_v2?
      set_others_redis_key(Itil::RedisKeys::TOTAL_ASSETS % { account_id: Account.current.id }, Account.current.itil_subscription.total_managed_assets)
    else
      remove_others_redis_key(Itil::RedisKeys::TOTAL_ASSETS % { account_id: Account.current.id })
    end
    Account.current.clear_itam_cloud_compute_old!
  end

  def admin_module
    true
  end
end
