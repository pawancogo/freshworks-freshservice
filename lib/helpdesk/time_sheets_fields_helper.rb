# frozen_string_literal: true
module Helpdesk::TimeSheetsFieldsHelper
  include FormService::UiHelperMethods

  def time_entry_field_values(field, action)
    field_name = FIELD_MAPPING.dig(:time_entry, field[:name].to_sym) || field[:name]
    (action == :new) ? default_field_values(field_name, field) : @time_entry.safe_send(field_name)
  end

  def default_field_values(field_name, field)
    case field_name.to_sym
    when :user_id
      User.current.id
    when :executed_at
      Time.zone.now
    when :billable
      !field.dig(:field_options, :default_value).eql?('false')
    end
  end

  def time_entry_custom_fields
    Helpdesk::TimeSheetFormFieldBlueprint.render_as_hash(Account.current.time_sheet_form.active_fields, view: :private_api)
  end

  def get_dropdown_choices(field, ticket_obj)
    case field[:name].to_sym
    when :task_id
      task_list(ticket_obj).each_with_object({}) { |task, task_hash| task_hash[task.title] = task.id }
    when :user_id
      all_agents_list = agent_list
      all_agents_list << @time_entry.user if @action == :edit && @time_entry.user&.deactivated_agent?
      all_agents_list.each_with_object({}) { |agent, agent_hash| agent_hash[agent.deactivated_name] = agent.id }
    else
      field[:choices].each_with_object({}) { |choice, hash| hash[choice.translated_value] = choice.id }
    end
  end

  def dropdown_field?(type)
    Helpdesk::TimeSheetFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[type] == :custom_dropdown
  end

  private

  def get_sub_module(field)
    return CUSTOM_FIELD if custom_field?(field)
  end
end
