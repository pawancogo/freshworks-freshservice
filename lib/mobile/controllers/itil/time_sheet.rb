module Mobile::Controllers::Itil::TimeSheet
  def time_sheet_form_json
    Account.current.time_sheet_form.active_fields.map do |field|
      field_name = FormService::UiHelperMethods::FIELD_MAPPING.dig(:time_entry, field.name.to_sym) || field.name
      field_hash = {
        choices: field.default ? mobile_choices(field_name) : field.choices.collect { |choice| [CustomTranslate.label(choice.value), choice.id] },
        dom_type: field.dom_type,
        field_name: field_name,
        field_value: @time_entry&.safe_send(field_name),
        label: CustomTranslate.label(field.label),
        required: field.required,
        placeholder: field.placeholder,
        default: field.default,
        field_options: field.field_options
      }
      field_hash[:agent_task] = agent_task_mapping if field_name.to_sym.eql?(:user_id)
      field_hash
    end
  end

  def mobile_choices(field_name)
   case field_name
      when "it_task_id"
        user_time_entires.collect{ |c| [(c.title), c.id] }               
      when "user_id"
          agent_list.collect { |c| [(c.name), c.id] }          
      else
         []
   end
  end  

  def user_time_entires
    @mobile_time_entries ||= privilege?(:edit_time_entries) ? 
      @item.itil_tasks.select("id, title, owner_id") : @item.itil_tasks.where(owner_id: current_user.id)
  end

  def agent_list
    privilege?(:edit_time_entries) ?
      current_account.users.technicians.visible : [current_user]
  end

  def agent_task_mapping 
    array = []
    user_time_entires.map { |task|
      array.push({          
          :agent_id => task.owner_id,          
          :task_id => task.id,
        })
    }
    array
  end

end