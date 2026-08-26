module Mobile::Actions::Itil::ItTask
  include ActionView::Helpers::DateHelper
  include Itil::ItilHelperMethods

  TASK_LIST_OPTIONS = {
      :except => [:account_id,:deleted,:description,:group_id,:closed_at,:notify_before,:owner_id,:user_id],       
      methods: [:translated_notify_time, :translated_status_name, :taskable_display_id, :status_ola_timer, :task_due_status],
      :include => {
        :owner => {
          :only => [:id,:name],            
        },
        :user => {
          :only => [:id,:name],            
        }
      },
      :tailored_json => true 
  }

  TASK_DETAIL_OPTIONS = {
      :except => [:account_id],
      :methods => [:translated_notify_time, :translated_status_name, :group_name, :taskable_display_id, :taskable_human_display_id, :taskable_status],  
      :include => {
        :owner => {
          :only => [:id,:name],
          :methods => [:avatar_url]
        },
        :user => {
          :only => [:id, :name],            
        },
        :group => {
          :only => [:id, :name],
        },          
      },
      :tailored_json => true
  }
  
  def to_mob_json_index 
     transform_keys(TASK_LIST_OPTIONS) 
  end 

  def to_mob_json
    transform_keys(TASK_DETAIL_OPTIONS)
  end

  def transform_keys(option)
    json = as_json(option)
    json["it_task"]["status_name"] = json["it_task"].delete("translated_status_name")
    json["it_task"]["notify_time"] = json["it_task"].delete("translated_notify_time")
    if json["it_task"]["description"]#task desc being a desc_html field, sanitizing for mobile
      json["it_task"]["description"] = Helpdesk::HtmlSanitizer.plain(description).strip
      json["it_task"]["description_html"] = self.description
    end
    return json
  end

  def task_due_status
    due_status(self)
  end

  def status_ola_timer
    Task::Status.fetch_statuses(taskable_type.demodulize.downcase)[status].ola_timer_enabled?
  end
end
