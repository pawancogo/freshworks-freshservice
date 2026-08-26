# frozen_string_literal: true
module Import::CommonFunctions
  include Import::DeltaMigrationMethods

  def disable_notification(account = Account.current)
    EmailNotification.disable_notification(account)
    Thread.current["zenimport_#{account.id}"] = true  
  end
  
  def enable_notification(account = Account.current)
    EmailNotification.enable!(account)
    Thread.current["zenimport_#{account.id}"] = false  
  end

  def clear_stale_entries
    stale_entries = []
    BaseRedis::SpamWatcher.get_full_hash(Import::Constants::IMPORT_SET).each do |account_id|
      value = BaseRedis::SpamWatcher.get_full_hash(Redis::RedisKeys.key(:zendesk_import_status, account_id))
      if value.empty?
        BaseRedis::SpamWatcher.remove_key(Redis::RedisKeys.key(:zendesk_import_status, account_id))
        BaseRedis::SpamWatcher.hdel(Import::Constants::IMPORT_SET, account_id)
        stale_entries << account_id
      end
    end
    Rails.logger.info "Stale entries cleared for accounts - #{stale_entries}"
  end

  def import_limit_exceeds
    return if BaseRedis::SpamWatcher.hlen(Import::Constants::IMPORT_SET) < Import::Constants::MAX_IMPORT_LIMIT
    if Rails.env.production?
      flash[:notice] = "Number of imports currently running is exceeds the limit, Please try again after some time"
      redirect_to admin_imports_path
    else
      clear_stale_entries
    end
  end

    def running_import?(account = Account.current)
      import = account.last_data_import
      return if import.blank? # BaseRedis::SpamWatcher.hexists(Import::Constants::IMPORT_SET, account.id)
      import_source = Admin::DataImport::IMPORT_ID_TYPE[import.source].to_s
      flash[:notice] = "Already one #{import_source.capitalize} import has been initiated for this account. Please remove existing #{import_source} imports using 'Remove Data Import' under tools OR \nclear stale entries in 'fsdevops.freshservice.com'"
      redirect_to admin_imports_path
    end

    def queue_size(queue,account_id)
      job_count = 0
      Sidekiq::Queue.new(queue).each do |job|
        job_count+=1 if job["account_id"].to_i == account_id
      end
      job_count
    end

    def clear_account_jobs(queues,account_id)
        newrelic_begin_rescue {
          queues.each do |q| 
            Sidekiq::Queue.new(q).each do |job| 
              job.delete if job.args[0]["account_id"].to_i == account_id
            end
          end
        }
    end

    def set_redis_import_key(account_id, count)
      BaseRedis::SpamWatcher.add_to_hash(Import::Constants::IMPORT_SET,account_id, count)
    end

    def add_account_details(current_account, data)
      details = {account_type: current_account.subscription_from_cache.state,
              plan_name: SubscriptionPlan::SUBSCRIPTION_PLAN_IDS[current_account.subscription_from_cache.subscription_plan_id]}
      data.merge(details).compact
    end

    def track_import_in_heap(current_account, admin_user, data)
      #Removing unwanted data except count data
      data.symbolize_keys!
      data.except!(:nodes, :import_attachment_expired, :import_attachment_failed, :department, 
                  :user, :group, :ticket_fields, :ticket, :solution, :problems, :changes, :releases, :forum, :entry, :post)
      data = add_account_details(current_account, data)
      # Analytics tracking is handled on the frontend
    end

    def fiter_params_to_redis(filter_hash, account_id)
      BaseRedis::SpamWatcher.save_full_hash_in_key(Redis::RedisKeys.key(:import_filters, account_id), filter_hash)
    end

    def delete_fiter_params(account_id)
      BaseRedis::SpamWatcher.remove_key(Redis::RedisKeys.key(:import_filters, account_id))
    end

    def get_filter_element(hash_key, account_id)
      data = BaseRedis::SpamWatcher.get_value_from_hash_key(Redis::RedisKeys.key(:import_filters, account_id), hash_key)
      data.nil? ? [] : data.split(",")
    end

    def valid_dueby(due_by,created_at)
      date_diff = Time.parse(due_by).utc.to_datetime - Time.parse(created_at).utc.to_datetime
      due_by = ((date_diff.to_i) < Import::Constants::ALLOWED_DUE_DATE_RANGE) ? due_by : nil  
    end

    def validate_dates(created_at, updated_at)
      created_at = nil if created_at > Time.now
      updated_at = nil if updated_at > Time.now || updated_at < created_at
      return created_at, updated_at
    end

    def clear_import_queues(account_id = Account.current.id , clear_redis_key = true)
        if clear_redis_key
            BaseRedis::SpamWatcher.remove_key(Import::Constants.import_status_hash)
            clear_esm_status_hash
            BaseRedis::SpamWatcher.hdel(Import::Constants::IMPORT_SET, account_id)
        end
        clear_account_jobs(Import::Constants::IMPORT_QUEUES, account_id)
    end

  def clear_esm_status_hash
    Account.current.workspaces_from_cache_by_display_ids.each_with_object({}) { |(ws_display_id, _value)| BaseRedis::SpamWatcher.remove_key(Redis::RedisKeys.multi_key(:zendesk_import_status, Account.current.id, ws_display_id)) }
  end

  def set_current_context(workspace_name)
    @current_context ||= begin
      Account.current.workspaces_from_cache_by_name.fetch(workspace_name, Account.current.workspaces_from_cache_by_display_ids[Workspace.primary_workspace_display_id]).make_current
    end
  end

  def set_current_context_by_id(workspace_id)
    @current_context ||= begin
      Account.current.workspaces_from_cache_by_display_ids.fetch(workspace_id.to_i, Account.current.workspaces_from_cache_by_display_ids[Workspace.primary_workspace_display_id]).make_current
    end
  end

  def import_status_hash(source = nil, workspace_id = Workspace.current.try(:display_id))
    fs_esm_enabled?(source) ? Redis::RedisKeys.multi_key(:zendesk_import_status, Account.current.id, workspace_id) : Import::Constants.import_status_hash
  end

  def fs_esm_enabled?(export_source)
    export_source&.to_s.eql?('freshservice')
  end

  def field_mapping_key(source)
    Redis::RedisKeys.key("#{source.downcase}_field_mapping".to_sym, Account.current.id) rescue nil
  end

  def import_tag_key
    Redis::RedisKeys.key(:import_ticket_tags, Account.current.id)
  end

  def select_account_shard
    begin
      Sharding.select_shard_of(find_domain) do
        yield
      end
    rescue => e
      respond_to do |format|
        format.html do
          render partial: 'subscription_admin/imports/fields_mapping_error', locals: {error_msg: "Freshservice Account `#{find_domain}` not found, got: #{e.message}"}
        end
      end
    end
  end
end
