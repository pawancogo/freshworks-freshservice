# frozen_string_literal: true

module Itil
  module WorkspaceFormFieldsHelper
    def global_workspace
      @global_workspace ||= @account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
    end

    def primary_workspace
      @primary_workspace ||= @account.workspaces.primary_workspace
    end

    def setup_form_fields_for_workspace(options = {})
      create_workspace_default_field(type: options[:type])
      migrate_existing_fields_to_global_workspace(type: options[:type])
      migrate_existing_change_planning_fields_to_global_workspace if options[:type] == 'change'
      form_field_mapping(type: options[:type], workspace_display_id: options[:workspace_display_id] || primary_workspace.display_id)
      change_planning_form_field_mapping(type: options[:type], workspace_display_id: options[:workspace_display_id] || primary_workspace.display_id) if options[:type] == 'change'
    end

    def create_workspace_default_field(options = {})
      type = options[:type]
      @account.send("#{type}_fields").create(workspace_default_field_params(type))
    end

    def migrate_existing_fields_to_global_workspace(options = {})
      type = options[:type]
      @account.send("#{type}_fields").each do |field|
        next if field.column_name.present? || field.name.eql?('workspace_id')
        field.workspace_id = global_workspace.display_id
        field.save!
      end
    end

    def migrate_existing_change_planning_fields_to_global_workspace
      @account.change_planning_fields.each do |field|
        next if field.column_name.present?
        field.workspace_id = global_workspace.display_id
        field.save!
      end
    end

    def form_field_mapping(options = {})
      type = options[:type]
      @account.send("#{type}_fields").where(workspace_id:[global_workspace.display_id, options[:workspace_display_id]]).order(:position).each do |field|
        custom_form_field_mapping(field, options[:workspace_display_id])
      end
    end

    def change_planning_form_field_mapping(options = {})
      @account.change_planning_fields.where(workspace_id:[global_workspace.display_id, options[:workspace_display_id]]).order(:position).each do |field|
        custom_form_field_mapping(field, options[:workspace_display_id])
      end
    end

    def custom_form_field_mapping(custom_field, workspace_id)
      mapping = Itil::CustomFormFieldWsMapping.find_by(account_id: @account.id, position: custom_field.position, field_id: custom_field.id, workspace_id: workspace_id)
      Itil::CustomFormFieldWsMapping.create(account_id: @account.id, position: custom_field.position, field_id: custom_field.id, workspace_id: workspace_id) unless mapping
    end

    def nested_field_name(name)
      name.split('_')[0...-1].join('_')
    end

    def nested_field_values(custom_field, field)
      return custom_field.api_nested_choices[custom_field.reload.choices.first[0]].keys[0] if field[:level] == 2
      custom_field.api_nested_choices[custom_field.reload.choices.first[0]].values[0][0] if field[:level] == 3
    end

    def custom_field_builder(workspace, options = {})
      custom_field = create_custom_field(options[:type], {field_type: options[:field_type] || 'custom_text', workspace_id: workspace.display_id, position: options[:position] || 15, required: options[:required]})
      workspace.send("clear_#{options[:type]}_fields_from_cache")
      custom_form_field_mapping(custom_field, workspace.display_id)
      custom_field
    end

    def custom_multiselect_field_builder(workspace, options = {})
      custom_field = create_change_multiselect_dropdown_field(workspace.display_id, false, {required: options[:required]})
      workspace.send("clear_#{options[:type]}_fields_from_cache")
      custom_field
    end

    def custom_planning_field_builder(workspace)
      custom_planning_field = @account.change_planning_fields.build({ label: Faker::Lorem.characters(number: 30), field_type: 'planning_field', type: 'Itil::ChangeAnalysisField',
                                                                      field_options: { meta: { visible_in_portal: true, editable_in_portal: true, required_in_portal: false } },
                                                                      active: true, workspace_id: workspace.display_id })
      custom_planning_field.name = field_name(Faker::Lorem.characters(number: 30), @account)
      custom_planning_field.save!(validate: false)
      workspace.clear_change_planning_fields_from_cache
      custom_form_field_mapping(custom_planning_field, workspace.display_id)
      custom_planning_field
    end

    private

    def workspace_default_field_params(type)
      params = {
        name: 'workspace_id',
        label: 'Workspace',
        description: 'Default Workspace',
        field_type: 'default_workspace',
        choices: [],
        position: 0,
        workspace_id: global_workspace.display_id
      }
      params.merge!(field_options: {'meta' => {visible_in_portal: true}}) if type.eql?('change')
      params
    end
  end
end
