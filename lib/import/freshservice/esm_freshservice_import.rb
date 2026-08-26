# frozen_string_literal: true
module Import
  module Freshservice
    class EsmFreshserviceImport < BaseWorker
      include Import::CommonFunctions
      include Import::Freshservice::EsmFileUtil
  sidekiq_options queue: :zendesk_import

  attr_accessor :params

  def perform(parameters)
    Current::MigrationQueue.enable_migration_queue!
    FsLogger.set_job_id(jid)
    RequestStore.write(:import_id, Admin::DataImport.admin_imports.first&.id)
    @current_account = Account.current
    @current_user = AdminUser.find(parameters[:admin_user_id])
    self.params = parameters
    handle_import_for_global_ws(parameters)
  end

  def handle_import_for_global_ws(params)
    begin
      disable_notification(@current_account)
      extract_details = esm_extract_zip(@current_account.global_workspace_from_cache.name)
      raise "Import has failed due to missing global workspace in import account" if Dir[extract_details[:base_dir]].blank?
      BaseRedis::SpamWatcher.add_to_hash(import_status_hash('freshservice', Workspace::GLOBAL_WORKSPACE_DISPLAY_ID), 'nodes', %w[department user group solution].to_json)
      return false unless Import::Freshdesk::FdFsCommonMigrations.new(params.merge!({workspace_name: @current_account.global_workspace_from_cache.name}), :freshservice, extract_details[:base_dir]).run_import
      delete_import_files(extract_details[:base_dir])
      handle_import_for_local_ws(extract_details[:workspaces], extract_details[:base_dir])
    rescue => e
      NewRelic::Agent.notice_error(e)
      FsLogger.import("Freshservice to Freshservice Import  Failed due to #{e.message},#{e.backtrace.join("\n")}")
      handle_error(e.message, 'freshservice')
    ensure
      enable_notification(@current_account)
    end
  end

  private

  def handle_import_for_local_ws(workspaces, base_dir)
    delayed_by = 0
    queued_workspace_ids = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
    workspaces.each do |ws_name|
      next if ws_name.eql?(@current_account.global_workspace_from_cache.name)
      workspace = Account.current.workspaces_from_cache_by_name[ws_name]
      if workspace.blank?
        FsLogger.import("Workspace - #{ws_name} Import Failed : due to missing workspace in import account")
        next
      end
      BaseRedis::SpamWatcher.add_to_hash(import_status_hash('freshservice', workspace.display_id), 'nodes', %w[ticket problems changes releases solution group].to_json)
      SidekiqWorker.enqueue_at(delayed_by.minutes.from_now, Import::Freshservice::FreshserviceImport, params.merge!({workspace_name: ws_name}))
      delayed_by = queued_workspace_ids.size * 2
      queued_workspace_ids.push(workspace.display_id)
    end
    SidekiqWorker.enqueue_at(delayed_by.minutes.from_now, Import::Zen::ZendeskImportStatus, { account_id: @current_account.id, current_user_id: @current_user.id , source: 'freshservice', workspace_ids: queued_workspace_ids})
  end
    end
  end
end
