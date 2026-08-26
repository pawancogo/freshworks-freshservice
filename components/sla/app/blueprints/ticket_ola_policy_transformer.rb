# frozen_string_literal: true
class TicketOlaPolicyTransformer < InstanceManagementTransformer
  include ::InstanceManagement::BaseConditionTransformationConcern

  def transform_condition_data(condition_data)
    condition_data.each do |_key, conditions|
      conditions.each do |condition|
        self.evaluate_on = condition[:evaluate_on]
        transform_custom_field_value(condition)
        transform_custom_field_name(condition)
        transform_custom_object_data_source(condition)

        next if condition[:subcondition_data].blank?
        condition[:subcondition_data] = transform_condition_data(condition[:subcondition_data])
      end
    end
  end

  def fields_list
    if evaluate_on.eql?('ticket_task_form')
      Task::TaskFormHelper.active_task_form_fields(Account.current, :ticket)
    else
      Workspace.current.all_ticket_fields_from_cache
    end
  end

  def field_module_type
    if evaluate_on.eql?('ticket_task_form')
      :TicketTaskFieldConfiguration
    else
      :TicketFieldConfiguration
    end
  end

  def field_choice_module_type
    if evaluate_on.eql?('ticket_task_form')
      'Itil::ItTaskFormFieldChoiceConfiguration'.to_sym
    else
      :TicketPicklistConfiguration
    end
  end

  def fetch_picklist(field, field_value, fetch_type)
    picklist = nil
    if evaluate_on.in?(%w(ticket change problem release))
      picklist = field&.picklist_values&.detect { |choice| choice.safe_send(fetch_type).to_s.eql?(field_value) }
    else
      picklist = field&.choices&.find { |choice| choice.safe_send(:id).eql?(field_value) }
    end
    construct_dependency(picklist, field_value, field_choice_module_type)
  end
end
