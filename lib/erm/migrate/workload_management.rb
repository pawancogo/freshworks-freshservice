# frozen_string_literal: true
module Erm::Migrate
  class WorkloadManagement
    def self.execute!(args = {})
      @account = Account.current
      Rails.logger.info("Workload management flag is already enabled for : #{@account.id}") && return if @account.workload_management?
      return true if @account.is_sandbox?
      begin
        add_planning_fields
        wlm_config = ::Config.workload_management_config&.with_indifferent_access
        workload_settings_hash = wlm_config.present? ? wlm_config.merge({ enabled: true }) : { enabled: true }
        @account.configs.workload_management = workload_settings_hash.deep_symbolize_keys
      rescue => e
        Rails.logger.info("Error in wlm migration for account: #{@account.id}, message: #{e.message}")
      end
    end

    def self.add_planning_fields
      add_ticket_fields if @account.ticket_fields.unscope(where: :state).where(name: %w[planned_start_date planned_end_date planned_effort]).blank?
      add_problem_fields if @account.problem_fields.include_inactive.where(name: %w[planned_start_date planned_end_date planned_effort]).blank?
      add_change_fields if @account.change_fields.include_inactive.where(name: 'planned_effort').blank?
      add_release_fields if @account.release_fields.include_inactive.where(name: 'planned_effort').blank?
      add_task_fields
    end

    def self.add_ticket_fields
      ticket_field_position = @account.ticket_fields.last.position
      workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      [
        { name: "planned_start_date", label: "Planned Start Date", label_in_portal: "Planned Start Date", description: "Planned Start Date", state: Helpdesk::TicketField::FIELD_STATES[:active], field_type: "default_planned_start_date", required: 0, visible_in_portal: 0, editable_in_portal: 0, required_for_closure: 0, default: 1, position: ticket_field_position + 1 },
        { name: "planned_end_date", label: "Planned End Date", label_in_portal: "Planned End Date", description: "Planned End Date", state: Helpdesk::TicketField::FIELD_STATES[:active], field_type: "default_planned_end_date", required: 0, visible_in_portal: 0, editable_in_portal: 0, required_for_closure: 0, default: 1, position: ticket_field_position + 2 },
        { name: "planned_effort", label: "Planned Effort", label_in_portal: "Planned Effort", description: "Planned Effort", state: Helpdesk::TicketField::FIELD_STATES[:active], field_type: "default_planned_effort", required: 0, visible_in_portal: 0, editable_in_portal: 0, required_for_closure: 0, default: 1, position: ticket_field_position + 3 }
      ].each do |f_attrs|
        field = @account.ticket_fields.new(f_attrs)
        field.workspace_id = workspace_id
        field.save!
      end
      @account.ticket_fields.unscope(where: :state).where(name: %w[planned_start_date planned_end_date planned_effort]).each do |field|
        Helpdesk::TicketFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: workspace_id)
      end
      @account.clear_ticket_fields_from_cache
    end

    def self.add_problem_fields
      problem_field_position = @account.problem_fields.last.position
      workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      [
        { name: 'planned_start_date', label: 'Planned Start Date', description: 'Planned Start Date', active: true, field_type: 'default_planned_start_date', position: problem_field_position + 1 },
        { name: 'planned_end_date', label: 'Planned End Date', description: 'Planned End Date', active: true, field_type: 'default_planned_end_date', position: problem_field_position + 2 },
        { name: 'planned_effort', label: 'Planned Effort', description: 'Planned Effort', active: true, field_type: 'default_planned_effort', position: problem_field_position + 3 }
      ].each do |f_attrs|
        field = @account.problem_fields.new(f_attrs)
        field.workspace_id = workspace_id
        field.save!
      end
      @account.problem_fields.include_inactive.where(name: %w[planned_start_date planned_end_date planned_effort]).each do |field|
        Itil::CustomFormFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: workspace_id)
      end
      @account.clear_problem_fields_from_cache
    end

    def self.add_change_fields
      change_field_position = @account.change_fields.last.position
      workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      change_field = @account.change_fields.new(name: 'planned_effort', label: 'Planned Effort', description: 'Planned Effort', active: true, field_type: 'default_planned_effort', position: change_field_position + 1)
      change_field.workspace_id = workspace_id
      change_field.save!
      Itil::CustomFormFieldWsMapping.create(position: change_field.position, field_id: change_field.id, workspace_id: workspace_id)
      @account.clear_change_fields_from_cache
    end

    def self.add_release_fields
      release_field_position = @account.release_fields.last.position
      workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      release_field = @account.release_fields.new(name: 'planned_effort', label: 'Planned Effort', description: 'Planned Effort', active: true, field_type: 'default_planned_effort', position: release_field_position + 1)
      release_field.workspace_id = workspace_id
      release_field.save!
      Itil::CustomFormFieldWsMapping.create(position: release_field.position, field_id: release_field.id, workspace_id: workspace_id)
      @account.clear_release_fields_from_cache
    end

    def self.add_task_fields
      task_planned_fields = [
        { label: 'Planned Start Date', name: 'planned_start_date', placeholder: '', type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date], default: true, visible: true, field_options: { required_for_create: false, required_for_closure: false } },
        { label: 'Planned End Date', name: 'planned_end_date', placeholder: '', type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date], default: true, visible: true, field_options: { required_for_create: false, required_for_closure: false } },
        { label: 'Planned Effort', name: 'planned_effort', placeholder: '', type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, visible: true, field_options: { required_for_create: false, required_for_closure: false } }
      ]
      %w[Ticket Problem Change Release].each do |mod|
        it_task_form = @account.service_forms.find_by(name: "#{mod} Task Form")
        next if it_task_form.blank?
        task_planned_fields.each do |field|
          next if it_task_form.find_field_by(:name, field[:name]).present?
          it_task_form.create_field(field)
        end
      end
    end
  end
end
