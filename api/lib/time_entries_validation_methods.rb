# frozen_string_literal: true
module TimeEntriesValidationMethods
  def validate_params
    @name_mapping = {}
    if respond_with_tt_service?
      validate_tt_params
      return
    end

    @timer_running = update? ? handle_existing_timer_running : handle_default_timer_running
    custom_field_names = current_account.time_sheet_form.custom_fields.map do |field|
      @name_mapping[field.name] = field.name[3..-1]
    end
    fields = (get_fields('TimeEntryConstants::FIELDS', @item, :agent_id) | ['custom_fields' => custom_field_names])
    params[cname] = params[cname].permit(*fields)
    params[cname][:custom_fields] = params_hash(params[cname])[:custom_fields].each_with_object({}) do |(name, value), custom_fields|
      custom_fields["cf_#{name}"] = value
    end if params[cname][:custom_fields].present?
    params[cname][:task_id] = nil if  params[cname][:task_id].try(:empty?) || params[cname][:task_id].eql?("".freeze)
    @time_entry_val = TimeEntryValidation.new(params[cname], @item, @timer_running)
    render_custom_errors(@time_entry_val, true) unless @time_entry_val.valid?(action_name.to_sym)
  end

  def sanitize_params
    (sanitize_tt_params and return) if respond_with_tt_service?

    current_time = Time.zone.now
    if create?
      params[cname][:timer_running] = @timer_running
    end
    params[cname][:executed_at] ||= get_executed_at(current_time)
    params[cname][:start_time] ||= get_start_time(current_time)
    set_time_spent(params)
    ParamsHelper.assign_and_clean_params({ agent_id: :user_id, task_id: :it_task_id, custom_fields: :custom_field},
                                         params[cname])
  end

  def get_executed_at(current_time)
    create? ? current_time : @item.executed_at
  end

  def get_start_time(current_time)
    (create? || params[cname][:timer_running]) ? current_time : @item.start_time
  end

  def set_time_spent(params)
    params[cname][:time_spent] = convert_duration(params[cname][:time_spent]) if create? || params[cname].key?(:time_spent)
    params[cname][:time_spent] ||= @item.running_time if update? && params[cname][:timer_running] == false
  end

  def handle_existing_timer_running
    params[cname].key?(:timer_running) ? params[cname][:timer_running] : @item.timer_running
  end

  def handle_default_timer_running
    params[cname][:timer_running].to_s.to_bool
  end

  def convert_duration(time_spent)
    # Convert hh:mm string to seconds. Say 00:02 string to 120 seconds.
    # Preferring naive conversion because of performance.
    time_split = time_spent.to_s.split(':')
    (time_split.first.to_i.hours + time_split.last.to_i.minutes).to_i
  end

  def error_options_mappings
    @name_mapping
  end

  def set_custom_errors(item = @item)
    ErrorHelper.rename_error_fields(@name_mapping, item)
  end

  def validatable_delegator_attributes
    params[cname].select { |key, _value| (params[cname][key]; true) if TimeEntryConstants::VALIDATABLE_DELEGATOR_ATTRIBUTES.include?(key) }
  end

  def can_update_time_entries?
    return if respond_with_tt_service?
    render_request_error(:access_denied, 403) if (@item.user_id != current_user.id) && !privilege?(:edit_time_entries, @parent, options: { workspace_id: validatable_workspace_id })
  end
end
