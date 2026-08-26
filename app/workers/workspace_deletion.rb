# frozen_string_literal: true
class WorkspaceDeletion < BaseWorker
  include FreshdeskCore::WorkspaceDestroy
  include Sandbox::Helper::AccountHelper

  sidekiq_options queue: :delete_workspace

  def perform(args)
    args.symbolize_keys!
    begin
      Account.current.system_user_from_cache.make_current
      workspace = Account.current.workspaces.archived.find_by(id: args[:workspace_id])
      return if workspace.blank?
      update_eob_eof_email_templates(workspace)
      return clear_users_cache(workspace) if args[:clear_cache]
      workspace.make_current
      perform_csat_survey_destroy(workspace)
      perform_single_workspace_destroy(Account.current.sandbox_account_id, Account.current) if Account.current.has_sandbox?
      destroy_workspace
      workspace.destroy!
    rescue Exception => e
      Rails.logger.error("Exception while deleting Archived workspaces #{e.message}\n#{e.backtrace.join("\n")}")
      NewRelic::Agent.notice_error(e, {description: "Exception while deleting Archived workspaces - #{Account.current.id} \n, message=#{e.message}, trace=#{e.backtrace}"})
    ensure
      Account.current.clear_account_additional_settings_from_cache
      Account.current.clear_workspaces_from_cache
      Account.current.clear_ws_logo_from_cache
      User.reset_current_user
    end
  end

  private

  def clear_users_cache(workspace)
    workspace.users.each do |user|
      user.clear_privileged_workspaces_cache
      user.clear_workspace_privileges_from_cache
      clear_tpcr_filters(user)
    end
  end

  def clear_tpcr_filters(user)
    [:ticket, :problem, :change, :release, :custom_task].each do |mod|
      MemcacheKeys.delete_from_cache(MemcacheKeys.multi_key("user_#{mod.to_s}_filters".to_sym, Account.current.id, user.id))
    end
  end

  def update_eob_eof_email_templates(workspace)
    primary_config_id = Account.current.primary_email_config.id
    Account.current.email_notifications.where(notification_type: Itil::EmailNotificationConstants::EMP_ONBOARDING_OFFBOARDING_NOTIFICATION, workspace_id:  Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).each do |email_template|
      template_options = email_template.options
      next if template_options.blank? || !template_options.dig('workspace_id').eql?(workspace.display_id)
      Rails.logger.debug("Previous Email config for #{Account.current.id} - #{template_options}")
      email_template.options = template_options.merge!({'from_email' => primary_config_id, 'workspace_id' => Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      email_template.save!
    end
  end

  def perform_csat_survey_destroy(workspace)
    return unless Account.current.csat_survey_serv?
    survey_list = ::Csat::SurveyBulkService.call(action: :list, params: { state: ::Csat::Constants::STATUS_ACTIVE_PAUSE_DRAFT_SURVEYS, per_page: ::Csat::Constants::SURVEY_BATCH_SIZE })
    return unless survey_list.is_a?(Hash) && survey_list['surveys'].present?

    survey_ids = survey_list['surveys'].map { |survey| survey['id'] }
    bulk_response = ::Csat::SurveyBulkService.call(action: :bulk_delete, params: { survey_ids: survey_ids.join(',') })
    Rails.logger.info "Successfully deleted csat_surveys ws_deletion - account_id : #{Account.current.id}  ws_id : #{workspace.id}" if bulk_response.blank? # Api return empty when success.
  end
end
