# frozen_string_literal: true

module Fdadmin
  class AppCacheUpdateMigrationController < Fdadmin::DevopsMainController
    skip_before_action :check_freshops_subdomain, only: :update_cache_migration
    before_action :check_freshops_non_live_subdomain, only: :update_cache_migration
    def update_cache_migration
      messages = []
      params[:plan_ids].each do |plan_id|
        redis_app_cache_key = "#{Portal::APP_CACHE_VERSION}_#{plan_id}_lock"
        if BaseRedis.key_exists?(redis_app_cache_key)
          messages << "This version of portal for the plan id #{plan_id} is already cached"
        else
          BaseRedis.set_key_with_expiry(redis_app_cache_key, 7.days, true)
          MigrationTemplates.process('job_for_all_shards', {klass: 'AppCacheUpdateWorker', set_queue: :adhoc_backend_migration, retry: 0, raise_exception: true, plan_id: plan_id})
          messages << "Jobs for app cache were enqueued for plan id #{plan_id}"
        end
      end
      render json: { messages: messages }
    rescue => e
      Rails.logger.error("Error while enqueing jobs: \n#{e.message}\n#{e.backtrace.join("\n")}")
      render json: { error: 'Failed to enqueue app cache jobs' }, status: :internal_server_error
    end
  end
end
