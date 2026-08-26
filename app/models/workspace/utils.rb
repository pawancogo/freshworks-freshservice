# frozen_string_literal: true
class Workspace
  module Utils
    extend ActiveSupport::Concern
  def workspace_condition
    global_workspace? ? display_id : [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, display_id]
  end

  def workspace_api_name_condition
    global_workspace? ? api_name : [ Account.current.global_workspace_from_cache.api_name, api_name]
  end

  def default_friendly_email
    primary_email_config.friendly_email
  end

  def default_friendly_email_personalize(user_name)
    primary_email_config.friendly_email_personalize(user_name)
  end

  def default_email
    primary_email_config.reply_email
  end

  def to_liquid
    {
        'id' => display_id,
        'name' => name
    }
  end

  def items_by_workspace(module_name, **options)
    items = safe_send(module_name).where(options[:conditions])
    return items unless items.size > 0
    items.order(options[:order]).group_by(&:workspace_id)
  end

  def default_friendly_email
    global_or_local_primary_email_config.friendly_email
  end

  def default_friendly_email_personalize(user_name)
    global_or_local_primary_email_config.friendly_email_personalize(user_name)
  end

  def default_email
    global_or_local_primary_email_config.reply_email
  end

  def global_or_local_primary_email_config
    return primary_email_config unless Account.current.msp?
    primary_email_config || Workspace.global_workspace.primary_email_config
  end

  def to_liquid
    {
      'id' => display_id,
      'name' => name
    }
  end

  def optimised_ticket_fields_scoper
    Account.current.cache_ticket_picklists? ? ticket_fields_only_scoper : ticket_fields_scoper
  end

  # possible helper methods :  it?, hr?, legal?, finance?, all_purpose?, facilities?
  ::Workspace::Constants::TEMPLATE_TYPE.each do |ws_template_type, _value|
    define_method "#{ws_template_type}?" do
      template_type.eql?(::Workspace::Constants::TEMPLATE_TYPE[ws_template_type])
    end
  end

  def scoped_condition
    global_workspace? ? display_id : [::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, display_id]
  end

  def ticket_fields
    Helpdesk::TicketField.ticket_fields_ws_position(display_id)
  end

  def all_ticket_fields
    Helpdesk::TicketField.where(parent_id: nil, workspace_id: display_id).includes([:picklist_values, :flexifield_def_entry, :ws_field_mappings, :workspace])
  end

  def active_ticket_fields
    Helpdesk::TicketField.ticket_fields_ws_position(display_id).where(state: ::Helpdesk::TicketField::FIELD_STATES[:active])
  end

  def ticket_fields_with_sections
    Helpdesk::TicketField.ticket_fields_ws_position(display_id).includes(:section_fields, { sections: [:section_picklist_mappings, :section_fields], nested_ticket_fields: :flexifield_def_entry}, :workspace, :ws_field_mappings)
  end

  def ticket_fields_and_picklist_values
    Helpdesk::TicketField.ticket_fields_ws_position(display_id).includes(:ws_field_mappings, :workspace, picklist_values: :sub_picklist_values)
  end

  def ticket_fields_only
    Helpdesk::TicketField.ticket_fields_only_ws_position(display_id)
  end

  def problem_fields
    Itil::ProblemField.workspace_fields(display_id)
  end

  def change_fields
    Itil::ChangeField.workspace_fields(display_id)
  end

  def release_fields
    Itil::ReleaseField.workspace_fields(display_id)
  end

  def change_planning_fields
    Itil::ChangeAnalysisField.workspace_fields(display_id)
  end

  def change_custom_planning_fields
    Itil::ChangeAnalysisField.workspace_fields(display_id).where(field_type: 'planning_field')
  end

  class_methods do
    def current_workspace(workspace_id)
      Account.current.memoize_results("@current_workspace_#{workspace_id}") do
        if workspace_id.present? && Account.current.all_ws_from_cache_by_display_id.key?(workspace_id.to_i)
          Account.current.all_ws_from_cache_by_display_id[workspace_id.to_i]
        else
          Account.current
        end
      end
    end

    def bound_identifier(workspace = Workspace.current) # adding this to validate name uniqueness across account for global rules.
      workspace.try(:global_workspace?) ? Account.current : workspace
    end

    def ws_execution_rules_order(items, **order_params)
      order_params = { workspace_id: :desc, position: :asc } if order_params.blank?
      rules = items.order(order_params).group_by { |te| te.workspace_id }
      rules.present? ? rules.values.flatten : []
    end

    def mode_based_workspace_id
      if ::Workspace.multi_workspace_mode? && (::Workspace.fetch_accessible_workspace_ids.length >= 2)
        ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
      else
        ::Workspace::Constants::PRIMARY_WORKSPACE_DISPLAY_ID
      end
    end

    def local_workspace?(workspace_id)
      !(workspace_id.to_s.eql?(::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID.to_s))
    end

    def primary_workspace_display_id
       ::Workspace::Constants::PRIMARY_WORKSPACE_DISPLAY_ID
    end
  end

  def to_xml(options = {})
    options.merge!({ except: [:account_id] })
    options.delete(:methods)
    super options
  end
  end
end
