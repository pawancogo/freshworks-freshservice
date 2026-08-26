# frozen_string_literal: true

module Sandbox::Helper::DestroyHelper
  include FreshdeskCore::Model
  include Sandbox::Helper::DataHelper
  include Sandbox::Constants
  include Account::PayloadHelper
  include Sandbox::SandboxMapperUtil

  def create_sync_logs(sandbox_account_id, prod_account_id, sb_version = nil)
    sync_job = search_sandbox_job(prod_account_id, sandbox_account_id, SandboxJob::JOB_TYPES[:sync_sandbox], SandboxJob::STATUSES[:completed], Workspace.current.display_id).last
    sync_job.update({sandbox_account_id: nil})
    sync_job.additional_data[:version] = sb_version if sb_version.present?
    sync_job.save!
    content_path = diff_content_path(prod_account_id, sandbox_account_id, UI_DIFF, Workspace.current.display_id)
    diff = CloudAdapter::Storage.read(content_path, S3_CONFIG[:bucket])
    archive_path = sync_diff_path(sync_job.id, prod_account_id, Workspace.current.display_id)
    CloudAdapter::Storage.store(archive_path, diff, S3_CONFIG[:bucket])
  end

  def deque_from_kairos(current_account_id, sandbox_account_id)
    kairos_args = {method: "deque_job".freeze, id: "#{current_account_id}_#{Workspace.current.display_id}", partition: KairosWrapper::LOW_RPM, webhook_params: { to_invoke: 'sandbox_destroy' }}
    SidekiqWorker.enqueue(Scheduler::KairosScheduler, kairos_args)
    Sandbox::DestroyEmailNotification.new(Account.current, Workspace.current.display_id).dequeue if Account.current.get_esm_sandbox_expiry_date.present?
  end

  def perform_sandbox_destroy(sandbox_account)
    ActsAsTenant.current_tenant = sandbox_account
    begin
      send_account_destroy_payload(sandbox_account)
      perform_destroy(sandbox_account)
    end
  end

  def clear_configuration(prod_account_id, sandbox_account_id, single_workspace_destroy = false)
    repo_path_cleanup(prod_account_id, sandbox_account_id, Workspace.current.display_id)
    cleanup_diff_files(sandbox_account_id, Workspace.current.display_id)
    single_workspace_destroy ? clear_ws_sandbox_config(Workspace.current.display_id, :sandbox) : Config.destroy_sandbox_config!
    clear_sandbox_mapper_table(prod_account_id, single_workspace_destroy) if Account.current.sandbox_v3?
    SandboxJob.where(sandbox_account_id: sandbox_account_id, account_id: prod_account_id, workspace_id: Workspace.current.display_id).where.not(id: @sandbox_job&.id).destroy_all and return if single_workspace_destroy
    SandboxJob.where(sandbox_account_id: sandbox_account_id, account_id: prod_account_id).destroy_all
    clear_sandbox_data_table(prod_account_id, single_workspace_destroy)
  end

  def clear_ws_sandbox_config(w_display_id, key)
    sandbox_config = Config.sandbox_config
    return if sandbox_config&.config.blank?
    config = sandbox_config.config
    config.dig(key, :workspace_info)&.delete(w_display_id)
    sandbox_config.save
  end

  def clear_sandbox_config
    ::Config.clear_cache_for(:sandbox_config)
    Account.current.remove_instance_variable(:@sandbox_config) if Account.current.instance_variable_defined?(:@sandbox_config)
  end

  def destory_workspace_config(current_account, sandbox_account_id, ws_display_id)
    deque_from_kairos(current_account.id, sandbox_account_id)
    Sharding.select_sandbox_shard do
      Account.fetch_by_id(sandbox_account_id).make_current
      clear_ws_sandbox_config(ws_display_id, :prod)
    end
    current_account.make_current
    create_sync_logs(sandbox_account_id, current_account.id, 'v2')
    clear_configuration(current_account.id, sandbox_account_id, true)
    current_account
  end

  def any_other_active_sandbox_available?(current_account, sandbox_account_id)
    workspace_ids = current_account.workspaces.where("display_id != ?", Workspace.current.display_id).pluck(:display_id)
    create_job = SandboxJob.where(job_type: SandboxJob::JOB_TYPES[:account_creation], sandbox_account_id: sandbox_account_id, status: SandboxJob::STATUSES[:completed], account_id: current_account.id, workspace_id: workspace_ids).last
    data_mig_job = SandboxJob.where(job_type: SandboxJob::JOB_TYPES[:data_migration], sandbox_account_id: sandbox_account_id, status: SandboxJob::STATUSES[:completed], account_id: current_account.id, workspace_id: workspace_ids).last
    return create_job.present? && data_mig_job.present?
  end

  def sandbox_expiry_date(sandbox_config, workspace_id)
    wconfig = sandbox_config&.config&.dig(:sandbox, :workspace_info, workspace_id)
    wconfig&.dig(:expiry_date)
  end

  def clear_sandbox_data_table(prod_account_id, single_workspace_destroy = nil)
    prev_sync_job = SandboxJob.where(sandbox_account_id: nil, account_id: prod_account_id, job_type: SandboxJob::JOB_TYPES[:sync_sandbox], workspace_id: Workspace.current.display_id).ids
    return if prev_sync_job.blank?
    execute_in_sandbox_shard { SandboxMapping.where({ account_id: prod_account_id }).delete_all } if Account.current.sandbox_v3?
    SandboxMapperData.where({ sb_job_id: prev_sync_job, account_id: prod_account_id }).delete_all unless Account.current.sandbox_v3?
  end

  # In future need to add sandbox account id when we suport multi sandbox per account
  def clear_sandbox_mapper_table(prod_account_id, single_workspace_destroy)
    if single_workspace_destroy
      execute_in_sandbox_shard { SandboxMapping.where({account_id: prod_account_id, workspace_id: Workspace.current.display_id}).delete_all } if Workspace.current.display_id != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      execute_in_sandbox_shard { SandboxMapping.where({account_id: prod_account_id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, mapper_key: MAPPER_OPERATION}).delete_all } if Workspace.current.display_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    else
      execute_in_sandbox_shard { SandboxMapping.where({account_id: prod_account_id}).delete_all }
    end
  end
end
