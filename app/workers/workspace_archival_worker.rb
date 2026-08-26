# frozen_string_literal: true
class WorkspaceArchivalWorker < BaseWorker
  include RolesConcern
  sidekiq_options queue: :delete_workspace

  def perform(args)
    args.symbolize_keys!
    begin
      workspace = Account.current.workspaces.find_by(display_id: args[:workspace_display_id])
      return if workspace.blank?
      workspace.make_current
      cancel_approvals
      rename_groups(workspace)
      update_tkt_templates_eof(workspace)
      update_tkt_templates_eob(workspace)
      reassign_business_calendar_workschedules_to_default(workspace)
      destroy_and_create_primary_email_config(workspace)
      update_dashboards_shared_to_workspace(workspace)
      remove_associated_reference_forms(workspace)
      remove_privileges_from_roles
    rescue Exception => e
      Rails.logger.error("Exception while cancelling workspace approvals #{e.message}\n#{e.backtrace.join("\n")}")
      NewRelic::Agent.notice_error(e, {description: "Exception while cancelling workspace approvals - #{Account.current.id} \n, message=#{e.message}, trace=#{e.backtrace}"})
    end
  end

  private

  def update_dashboards_shared_to_workspace(workspace)
    Account.current.user_accesses.where(workspace_id: workspace.display_id, accessible_type: 'Dashboard::Board').update_all(visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me], workspace_id: nil)
  end

  def destroy_and_create_primary_email_config(workspace)
    workspace.all_email_configs.each { |email_config| email_config.destroy }
    workspace.populate_workspace_primary_email
  end

  def rename_groups(workspace)
    workspace.groups.find_each do |group|
      group.name = "#{group.name}_#{workspace.display_id}"
      group.save!
    end
  end

  def update_tkt_templates_eof(workspace)
    Account.current.offboarding_templates.each do |template|
      next unless template.template_data.dig(:custom_data, :workspace_id).eql?(workspace.display_id.to_s)
      (template.template_data[:custom_data] ||= {})[:workspace_id] = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID.to_s
      template.save
    end
  end

  def update_tkt_templates_eob(workspace)
    Account.current.onboarding_templates.each do |template|
      next unless template.template_data.dig(:custom_data, :workspace_id).eql?(workspace.display_id.to_s)
      (template.template_data[:custom_data] ||= {})[:workspace_id] = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID.to_s
      template.save
    end
  end

  def cancel_approvals
    approvable_types = Account.current.approvals_writes_to_service? ? Itil::Approval::NON_ITIL_TYPES : Itil::Approval::ALL_APPROVABLE_TYPES
    approvable_types.each do |type|
      type = type.constantize
      set_approvable_status(type)
      Account.current.approvals.where(approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approvable_type: type.name).joins("INNER JOIN #{type.table_name} as type ON type.account_id = #{Account.current.id} AND type.id = itil_approvals.approvable_id AND type.account_id = itil_approvals.account_id AND type.workspace_id = #{Workspace.current.display_id}").update_all_in_batches({ approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]})
    end
  end

  def reassign_business_calendar_workschedules_to_default(workspace)
    business_calendar_ids = workspace.business_calendar.ids
    ServiceObjects::WorkSchedule::AssignDefaultCalendar.new(business_calendar_ids: business_calendar_ids).perform if business_calendar_ids.present?
  end

  def set_approvable_status(model_obj)
    case model_obj.name
    when 'Helpdesk::Ticket'
      set_approvable_status_ticket
    when 'Pom::PurchaseOrder'
      set_approvable_status_po
    else
      model_obj.where(account_id: Account.current.id, workspace_id: Workspace.current.display_id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]).update_all_in_batches({ approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]})
    end
  end

  def set_approvable_status_ticket
    Itil::Ticket.where(account_id: Account.current.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]).joins("INNER JOIN helpdesk_tickets as tickets ON tickets.account_id = itil_tickets.account_id AND itil_tickets.ticket_id = tickets.id AND tickets.workspace_id = #{Workspace.current.display_id}").update_all_in_batches({ approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]})
  end

  def set_approvable_status_po
    Pom::PurchaseOrder.where(account_id: Account.current.id, status_id: Pom::PurchaseOrder.status_ids['pending_approval'], workspace_id: Workspace.current.display_id).update_all_in_batches({ status_id: Pom::PurchaseOrder.status_ids['open']})
  end

  def remove_associated_reference_forms(workspace)
    return if workspace.service_catalog_reference_form.blank?

    workspace.service_catalog_reference_form.destroy
  end
  def remove_privileges_from_roles
    return unless Account.current.workspaces_from_cache.length < Workspace::MULTI_WORKSPACE_LENGTH
    remove_privilege_from_roles
  end
end
