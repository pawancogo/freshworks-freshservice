class Itil::ChangeObserverController  < Itil::ObserverRulesController
  
  before_action { |c| c.requires_feature :itil_modules }

  include Itil::ObserverControllerMethods
  # common methods between change va and observer controllers. will be removed after refactoring.
  include Itil::ChangeVaControllerMethods
  
  layout :page_layout

  def scoper
    current_account.change_observer_rules
  end

  def module_type 
    "change".freeze
  end

  def human_name
    "Change Observer Rule".freeze
  end

  def all_scoper
    current_account.all_change_observer_rules
  end

  def load_config 
    load_common_config("change","problem")    
  end
  #need to check show did not used anywhere
  def show
    redirect_back_or_default redirect_url
  end

  def change_events
      [
        { :name => -1, :value => t('click_to_select_event')},
        { :name => 'priority', :value => t('observer_events.priority'), :domtype => 'dropdown', 
          :choices => [ ['--', t('any_val.any_priority')] ].concat(Itil::ChangeConstants.priorities_list_name), :type => 2},
        { :name => 'status', :value => t('observer_events.status'), :domtype => 'dropdown', 
          :choices => @status_list, :type => 2 },
        { :name => 'group_id', :value => t('observer_events.group'), :domtype => 'dropdown',
          :choices => [ ['--', t('any_val.any_group')] ].concat(@groups[1..-1]), :type => 2 },
        { :name => 'owner_id', :value => t('observer_events.agent'), :domtype => 'dropdown',
          :choices => [['--', t('any_val.any') ]].concat(@agents[2..-1]), :type => 2 },
        { :name => 'note', :value => t('observer_events.note')},
        { :name => 'impact', :value => t('admin.observer_rule.impact_is_changed'), :domtype => 'dropdown', 
          :choices => [ ['--', t('admin.observer_rule.any_impact')] ].concat(Itil::ChangeConstants.impact_list_name), :type => 2 },
        { :name => 'risk', :value => t('admin.observer_rule.risk_is_changed'), :domtype => 'dropdown', 
          :choices => [ ['--', t('admin.observer_rule.any_risk')] ].concat(Itil::ChangeConstants.risk_list_name), :type => 2 },
        { :name => 'approval_status', :value => t('admin.observer_rule.ticket_approval_status'), :domtype => 'dropdown', 
          :choices => [['--', t('any_val.any') ]] << Itil::Approval::reverse_approval_key_value_pair , :type => 2 },    
        { :name => 'change_type', :value => t('admin.observer_rule.change_type_is_changed'), :domtype => 'dropdown', 
          :choices => [ ['--', t('admin.observer_rule.any_change_type')] ].concat(Itil::ChangeTypeUtils.change_type_list_name), :type => 2 },
        { :name => 'planned_start_date', :value => t('observer_events.planned_start_date')},
        { :name => 'planned_end_date', :value => t('observer_events.planned_end_date')}
      ]
  end

  def change_filter
      [
        { :name => -1, :value => t('click_to_select_filter') },
        { :name => "subject", :value => t('ticket.subject'), :domtype => "text",
          :operatortype => "text" },
        { :name => "description", :value => t('description'), :domtype => "text",
          :operatortype => "text"},
        { :name => "subject_or_description", :value =>  t('subject_or_description'),
          :domtype => "text", :operatortype => "text" },
        { :name => "priority", :value => t('ticket.priority'), :domtype => "dropdown", 
          :choices => Itil::ChangeConstants.priorities_list_name, :operatortype => "choicelist" },
        { :name => "status", :value => t('ticket.status'), :domtype => "dropdown",
         :choices => @status_list[1..-1], :operatortype => "choicelist"},
        { :name => 'impact', :value => t('admin.observer_rule.impact'), :domtype => 'dropdown', 
          :choices => Itil::ChangeConstants.impact_list_name,:operatortype => "choicelist"}, 
        { :name => 'change_type', :value => t('admin.observer_rule.change_type'), :domtype => 'dropdown', 
          :choices => Itil::ChangeTypeUtils.change_type_list_name,:operatortype => "choicelist"},
        { :name => 'risk', :value => t('admin.observer_rule.risk'), :domtype => 'dropdown', 
          :choices =>Itil::ChangeConstants.risk_list_name, :operatortype => "choicelist" },
        { :name => 'approval_status', :value => t('admin.observer_rule.approval_status'), :domtype => 'dropdown', 
          :choices => Itil::ChangeConstants.approval_status_list_name,:operatortype => "choicelist"},  
        { :name => "owner_id", :value => I18n.t('ticket.agent'), :domtype => "dropdown",
          :operatortype => "choicelist", :choices => @agents[2..-1] },
        { :name => "group_id", :value => I18n.t('ticket.group'), :domtype => "dropdown",
          :operatortype => "object_id", :choices => @groups[1..-1] },
        { :name => "department_id", :value => msp_content_change('department_name'), :domtype => "dropdown",
          :operatortype => "object_id"}.merge(dep_hash(filter_department_ids))
      ]     
  end

  def change_actions
      [
        { :name => -1, :value => t('click_to_select_action')},
        { :name => 'priority', :value =>t('set_priority_as'), :domtype => 'dropdown', 
          :choices =>Itil::ChangeConstants.priorities_list_name, :unique_action => true},
        { :name => 'status', :value => t('set_status_as'), :domtype => 'dropdown', 
          :choices =>@status_list[1..-1], :unique_action => true },
        { :name => 'group_id', :value => t('email_configs.info9'), :domtype => 'dropdown',
          :choices =>@groups[1..-1],:unique_action => true },
        { :name => 'owner_id', :value => t('ticket.assign_to_agent'), :domtype => 'dropdown',
          :choices => @agents[1..-1], :unique_action => true },
        { :name => 'impact', :value => t('admin.observer_rule.set_impact_as'), :domtype => 'dropdown', 
          :choices => Itil::ChangeConstants.impact_list_name, :unique_action => true },
        { :name => 'risk', :value => I18n.t('admin.observer_rule.set_risk_as'), :domtype => 'dropdown', 
          :choices =>Itil::ChangeConstants.risk_list_name, :unique_action => true },
        { :name => 'change_type', :value => t('admin.observer_rule.set_change_type_as'), :domtype => 'dropdown', 
          :choices =>Itil::ChangeTypeUtils.change_type_list_name, :unique_action => true },
        { :name => 'department_id', :value => msp_content_change('dispatch.set_department'),
          :domtype => 'dropdown', :unique_action => true }.merge(dep_hash(action_department_ids)),  
        { :name => -1, :value => @@line_separator },
        { :name => 'add_note', :value => t('add_note') , :domtype => 'note',
          :choices => @note_agents,  :place_holder => "Select agents"},
        { :name =>"add_task",:value=> t('dispatch.add_task'),:domtype=> "task",
          :groupchoices => [["", "..."]]+ @groups[2..-1],:agentchoices => [[0,"..."]]+@agents[3..-1] ,
          :notifychoices=>Itil::ItTask.notify_time_options,:dueinchoices=>Helpdesk::SlaDetail::RESOLUTIONTIME_OPTIONS},
        { :name => "send_approval_mail", :value => t('dispatch.send_approval_mail') , :domtype => "dependent_multiselect",
          :choices => cab_approval_choices, :unique_action => true, :nested_choices => nested_cab_choices, :approval_types => approval_choices },    
        { :name => "trigger_webhook", :value => t('trigger_webhook'), :domtype => 'webhook',
          :unique_action => true,
          :condition => observer_rules_controller? },  
        { :name => "send_email_to_group", :value => t('send_email_to_group'),
          :domtype => 'email_select', :choices => @groups-[@groups[1]] },
        { :name => "send_email_to_agent", :value => t('send_email_to_agent'),
          :domtype => 'email_select',
          :choices => get_event_performer.empty? ? @agents-[@agents[1]] : @agents-[@agents[2]] },
        { :name => "itil_email_to_requester", :value => t('send_email_to_requester'),
          :domtype => 'email' }    
      ] 
  end

  def problem_actions
      [
        { :name => -1, :value => t('click_to_select_action') },
        { :name => 'status', :value => t('set_status_as'), :domtype => 'dropdown', 
          :choices =>Itil::Status.statuses_list(current_account,"problem").collect{|x| x.reverse},:unique_action => true },
        { :name => 'add_note', :value => t('add_note') , :domtype => 'note',
          :choices => @note_agents, :place_holder => "Select agents"},
        { :name => "send_email_to_group", :value => t('send_email_to_group'),
          :domtype => 'email_select', :choices => @groups-[@groups[1]] },
        { :name => "send_email_to_agent", :value => t('send_email_to_agent'),
          :domtype => 'email_select',:choices => @agents-[@agents[1],@agents[2]] }
      ]
  end
  

end