module Mobile::Controllers::Itil::ItTask
  include Mobile::ItilHelper

  def task_form_properties(workspace: Account.current)
    [
      field_hash("text",            "title",          "itil.task.title",         true),
      field_hash("html_paragraph",  "description",    "itil.task.note",          false),
      field_hash("dropdown_blank",  "group_id",       'ticket.group',            false, workspace: workspace),
      field_hash("dropdown_blank",  "owner_id",       "itil.task.assign_to",     false, workspace: workspace),
      field_hash("dropdown_blank",  "status",         "itil.task.status",        false),
      field_hash("date",            "due_date",       "itil.task.due_date",      false),
      field_hash("dropdown_blank",  "notify_before",  "itil.task.notify_before", false),
    ]
  end

  private 
    def field_hash(dom_type, field_name, label, required, workspace: Account.current)
        field =  {
          choices: choices(field_name, workspace: workspace),
          :dom_type =>dom_type,
          :field_name =>field_name,          
          :field_value => field_name == "notify_before" ? Itil::ItTask::NOTIFY_TIME_TOKEN_BY_KEYS[@task.try(field_name)] : @task.try(field_name),
          :label => I18n.t(label),
          :required => required
        }
        if field[:field_name] == "owner_id" 
          field[:agent_groups] = agent_groups_map(workspace)
        end
        field
    end
    
    def choices(field_name, workspace: Account.current)
     case field_name
        when "group_id"
          workspace.groups_from_cache.collect { |c| [(c.name), c.id] }
        when "owner_id"
          workspace.technicians.includes(:avatar).collect { |c| [c.name, c.id, c.avatar_url] }
        when "status"
          Itil::ItTask.status_options      
        when "notify_before"
          Itil::ItTask::NOTIFY_TIME.map { |i| [I18n.t(i[3]), i[0]] }
        else
          []
     end
    end 
end
