module Itil::CustomReports::Ticket::DefaultReport


def self.ticket_custom_report_data service_request_id
  [
    {
      :name             => "SLA violated tickets by Agent",
      :description      => "Identify tickets that have breached SLA so that they can be addressed immediately",
      :filter_hash      => [{:name => "created_at_date", :fieldtype => "default_report_date", :operator => "time_period", :value =>"2"},
                            {:name => "resolution_status", :fieldtype => "rs_resolution_status", :operator => "is", :value => "1"}],      
      :chart_metrics    => [{:chart_type => 2}, 
                            {:x_axis => {:field_type => 1, :field_name => "ticket_id", :aggregate => "count"}},
                            {:y_axis => {:field_type => 2, :field_name => "agent_id"}}],
      :attributes_list  =>  { :group_by =>  {:name => "agent_id",    :field_type => "default_agent"},
                              :attr_list =>[{:name => "display_id",  :field_type => "rs_display_id" },
                                            {:name => "priority" ,   :field_type => "default_priority"},
                                            {:name => "group_id",    :field_type => "default_group"},
                                            {:name => "agent_id",    :field_type => "default_agent"},
                                            {:name => "due_by_time", :field_type => "rs_due_by_time"},
                                            {:name => "elapsed_time",:field_type => "virtual_elapsed_time"}]}

    },

    {
      :name            => "Tickets due in the next 'n' hours",
      :description     => "Meet your service targets by identifying the list of tickets that need to be resolved in the next few hours.",
      :filter_hash     => [{:name => "created_at_date", :fieldtype => "default_report_date", :operator => "time_period", :value => "2"}, 
                           {:name => "due_by_time", :fieldtype => "def_due_by", :operator => "timer_text", :value => "6", :timer_type => "2"}],
      :chart_metrics   => [{:chart_type => 1},
                           {:x_axis => { :field_type => 2, :field_name => "priority" }},
                           {:y_axis => { :field_type => 1, :field_name => "ticket_id", :aggregate => "count"}}],
      :attributes_list => {:group_by => {:name => "agent_id",    :field_type => "default_agent"},
                           :attr_list=>[{:name => "display_id",  :field_type => "rs_display_id"},
                                        {:name => "due_by_time", :field_type => "rs_due_by_time"}, 
                                        {:name => "agent_id",    :field_type => "default_agent"}, 
                                        {:name => "group_id",    :field_type => "default_group"},
                                        {:name => "impact",      :field_type => "default_impact"},
                                        {:name => "priority",    :field_type => "default_priority"}]}

    },

    {
      :name            => "Service Requests by Department",
      :description     => "Understand service request volume trend across all departments",
      :filter_hash     => [{:name => "created_at_date", :fieldtype => "default_report_date", :operator => "time_period", :value => "2"}, 
                           {:name => "ticket_type", :fieldtype => "def_ticket_type", :operator => "is", :value => service_request_id }],
      :chart_metrics   => [{:chart_type => 1}, 
                           {:x_axis => {:field_type => 2, :field_name => "department_id"}},
                           {:y_axis => {:field_type => 1, :field_name => "ticket_id", :aggregate => "count"}}],
      :attributes_list => {:group_by => {:name => "department_id",   :field_type => "default_department"},
                           :attr_list=>[{:name => "display_id",      :field_type => "rs_display_id"}, 
                                        {:name => "total_cost",      :field_type => "default_total_cost"}, 
                                        {:name => "approval_status", :field_type => "default_approval_status"}, 
                                        {:name => "agent_id",        :field_type => "default_agent"},
                                        {:name => "requested_for",   :field_type => "default_requester_for"}, 
                                        {:name => "department_id",   :field_type => "default_department"}]}
    },

    {
      :name            => "Backlog Tickets by Agent",
      :description     => "View the list of backlog tickets to ensure that they are resolved before SLA breach",
      :filter_hash     => [{:name => "created_at_date", :fieldtype => "default_report_date", :operator => "time_period", :value => "2"}, 
                           {:name => "status", :fieldtype => "def_status", :operator => "not_in", :value => ["4", "5"]},
                           {:name => "agent_id", :fieldtype => "def_agent", :operator => "is_not", :value => "-1"}],
      :chart_metrics   => [{:chart_type => 1},
                           {:x_axis => { :field_type => 2, :field_name => "agent_id"}},
                           {:y_axis => { :field_type => 1, :field_name => "ticket_id", :aggregate => "count"}}],
      :attributes_list => {:group_by =>{ :name => "agent_id",   :field_type => "default_agent"}, 
                           :attr_list=>[{:name => "display_id", :field_type => "rs_display_id"},
                                        {:name => "priority",   :field_type => "default_priority"}, 
                                        {:name => "group_id",   :field_type => "default_group"}, 
                                        {:name => "status",     :field_type => "default_status"},
                                        {:name => "due_by_time",:field_type => "rs_due_by_time"}, 
                                        {:name => "agent_id",   :field_type => "default_agent"}]}
    },
    
    {
      :name            => "Tickets Ageing Report",
      :description     => "Identify open tickets with high ageing to identify insufficient staffing/need for reassignment/low performing agents.",
      :filter_hash     => [{:name => "created_at_date", :fieldtype => "default_report_date", :operator => "time_period", :value => "2"},
                           {:name => "status", :fieldtype => "def_status", :operator => "is", :value => "2"}],
      :chart_metrics   => [{:chart_type => 1},
                           {:x_axis => {:field_type => 2, :field_name => "priority"}},
                           {:y_axis => {:field_type => 1, :field_name => "ticket_id", :aggregate => "count"}}],
      :attributes_list => {:group_by => {:name => "priority",    :field_type => "default_priority"}, 
                           :attr_list=>[{:name => "display_id",  :field_type => "rs_display_id"},  
                                        {:name => "group_id",    :field_type => "default_group"}, 
                                        {:name => "agent_id",    :field_type => "default_agent"}, 
                                        {:name => "due_by_time", :field_type => "rs_due_by_time"}, 
                                        {:name => "ticket_age",  :field_type => "virtual_ticket_age"},
                                        {:name => "priority",    :field_type => "default_priority"}]}  
    },
  ]

end

end