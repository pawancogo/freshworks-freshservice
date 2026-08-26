# frozen_string_literal: true
module FormService::TimeSheetFields
  def self.get_default_fields
    field_params = [
      { label: 'Task',  name: 'task_id'.freeze, placeholder: '', type: Helpdesk::TimeSheetFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], default: true, required: false },
      { label: 'Agent',  name: 'user_id'.freeze, placeholder: '', type: Helpdesk::TimeSheetFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], default: true, required: true },
      { label: 'Hours',  name: 'time_spent'.freeze, placeholder: 'HH:MM', type: Helpdesk::TimeSheetFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, required: false },
      { label: 'Billable',  name: 'billable'.freeze, placeholder: '', type: Helpdesk::TimeSheetFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_checkbox], default: true, required: false },
      { label: 'On',  name: 'executed_at'.freeze, placeholder: '', type: Helpdesk::TimeSheetFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date], default: true, required: true, field_options: { date_only: 'true' } },
      { label: 'Note',  name: 'note'.freeze, placeholder: '', type: Helpdesk::TimeSheetFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph], default: true, required: false }
    ]
    field_params.each do |field_param|
      field_param.merge!({id: SecureRandom.hex(18)})
      if field_param[:name].eql?('executed_at')
        field_param.delete(:field_options)
        field_param[:label] = 'Started at'
      end
      field_param[:label] = 'Time Spent' if field_param[:name].eql?('time_spent')
    end
    field_params
  end

  def self.esm_default_fields
    %w(task_id user_id time_spent executed_at billable note)
  end

  def self.msp_default_fields
    esm_default_fields + %w(end_time work_type)
  end
end
