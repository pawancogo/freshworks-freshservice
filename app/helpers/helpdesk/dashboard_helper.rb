module Helpdesk::DashboardHelper
  include AgentAvailabilityUtil

	 TOOLBAR_LINK_OPTIONS = {   "data-remote" => true, 
	                            "data-method" => :get,
	                            "data-response-type" => "script",
	                            "data-loading-box" => "#agents-list" }
	def find_activity_url(activity)
		activity_data = activity.activity_data
	 	(activity_data.empty? || activity_data[:path].nil? ) ? activity.notable : activity_data[:path]
	end

	def sidebar_content
		sidebar_content = ""
    # requesters limit checks for free plan done here
    req_limit_key = Itil::RedisKeys::REQUESTER_LIMIT_REACHED % {:account_id => current_account.id}
    req_limit_value = $redis_others.get(req_limit_key)
    if req_limit_value
      sidebar_content.concat(render('/itil/subscriptions/state/requesters_limit_notifier', :requesters_count => req_limit_value.to_i,
        :requesters_limit => current_account.requester_limit.to_i))
    end
    # requesters limit checks end here
    if feature?(:forums) 
      sidebar_content += content_tag(:div, render("itil/announcements/announcements") + render("/itil/it_tasks/my_tasks", :tasks => (@tasks || [])) ,:class => "reminders sidepanel", :id => "reminders")
    else
      sidebar_content += content_tag(:div, render("/itil/it_tasks/my_tasks", :tasks => (@tasks || [])) ,:class => "reminders sidepanel", :id => "reminders")
    end
    sidebar_content.html_safe
	end

	def group_list_filter
	    filter_list = current_account.groups.round_robin_groups.map{ |grp| 
	      [grp.name,"?group_id=#{grp.id}",false]
	    }
	     dropdown_menu filter_list, TOOLBAR_LINK_OPTIONS
	end

	 	def namespace
      :helpdesk
    end

    def index_path
      helpdesk_dashboard_path
    end

    def announcement_index_path
      itil_announcements_path
    end

    def announcement_show_path(announcement)
      itil_announcement_path(announcement)
    end
end
