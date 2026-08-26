module Ticket::TicketFieldsHelper

  DEFAULT_SR_APPROVERS_FIELD = %w(default_requester default_subject default_description default_priority default_status default_agent).freeze

  def ticket_field_hash(ticket_fields, account)
    ActiveRecord::Associations::Preloader.new(records: Array(ticket_fields), associations: [:field_choice_ws_mappings, :ws_field_mappings]).call
    ticket_fields.map do |field|
      field_data = { field_type:              field.field_type,
        id:                      field.id,
        name:                    field.name,
        dom_type:                field.dom_type,
        label:                   field.is_default_field? ? field.get_label_name(field) : field.label,
        default_label:           field.is_default_field? ? field.label_by_strategy : field.label,
        label_in_portal:         field.label_in_portal,
        description:             field.description,
        position:                field.position,
        state:                   field.state,
        required:                field.required,
        required_for_closure:    field.required_for_closure,
        visible_in_portal:       field.visible_in_portal,
        editable_in_portal:      field.editable_in_portal,
        required_in_portal:      field.required_in_portal,
        choices:                 get_choices(field, account),
        levels:                  field.levels,
        level_three_present:     field.level_three_present,
        field_options:           field.field_options || { section: false},
        has_section:             field.has_section?,
        visible_in_approvals_page: get_meta_field_data(field, Import::CustomField::VISIBLE_IN_APPROVALS_PAGE),
        default_field_choice:    field.default_field_choices,
        workspace_id:            field.workspace_id,
        disabled_global_field:   WorkspaceStrategies::Helpers::TicketField.fetch('disabled_global_field', field, Workspace.current),
        workspaces:              get_workspaces
      }
      field_data
    end
  end

  def section_data_hash(sections, account)
    sections.map do |section|
      parent_ticket_field_id = section.field_id
      section_fields, has_unarchived_section_fields = generate_section_fields(section, parent_ticket_field_id)
      {
        id:                      section.id,
        label:                   section.label,
        section_fields:          section_fields,
        parent_ticket_field_id:  parent_ticket_field_id,
        picklist_ids:            generate_section_picklist_mappings(section),
        has_unarchived_section_fields:  has_unarchived_section_fields
      }
    end
  end

  def populate_default_sources(account)# added for rspec
    return if account.ticket_sources.present?
    TicketConstants::SOURCES.map.with_index(1) do |src, pos|
      source = account.ticket_sources.build
      source.value = I18n.t(src[1], locale: I18n.default_locale)
      source.choice_id = src[2]
      source.default = true
      source.position = pos
      source.visible = (src[3].blank? ? true : account.features_included?(src[3]))
      source.save
    end
  end

  def type_visible_in_form_fields?
    (Helpdesk::TicketField.is_type_visible?(current_account) || (!Workspace.current.global_workspace?) || type_visible_in_mi_context?) ? 'true' : false
  end

  def type_visible_in_mi_context?
    false
  end

  private

    def get_choices(field, account, is_admin = true)
      case field.field_type
        when "nested_field" then
         field.nested_choices_hash
        when "default_category" then
          field.nested_choices_hash
        when "default_status" then
          Helpdesk::TicketStatus.statuses_list(account)
      else
          field.choices(nil, is_admin)
      end
    end

    def get_meta_field_data(field, meta_field_name)
      return true if DEFAULT_SR_APPROVERS_FIELD.include?(field.field_type)
      field.field_options&.dig('meta', meta_field_name) || false
    end

    def generate_section_fields(section, parent_ticket_field_id)
      has_unarchived_section_fields = false
      section_fields = section.section_fields.map do |field|
        has_unarchived_section_fields ||= field.base_field && !field.base_field.archived_field?
        {
          :id => field.id,
          :position => field.position,
          :ticket_field_id => field.base_field_id,
          :parent_ticket_field_id => parent_ticket_field_id
        }
      end
      return section_fields, has_unarchived_section_fields
    end

    def generate_section_picklist_mappings(section)
      section.section_picklist_mappings.map do |mapping|
        {
          :picklist_value_id => mapping.picklist_id
        }
      end
    end
    def get_workspaces
      (User.current.user_workspaces_exclude_global(:view_admin, {order_by: "position"}))
    end
end
