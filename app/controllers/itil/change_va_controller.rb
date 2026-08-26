class Itil::ChangeVaController  < Itil::VaRulesController
  
  before_action { |c| c.requires_feature :itil_modules }

	layout :page_layout
  # common methods between change va and observer controllers. will be removed after refactoring.
  include Itil::ChangeVaControllerMethods

  def module_type
    @module_type ||= "change"
  end

  def load_config
    load_common_config
  end

  def change_filters
    [
      { :name => -1, :value => t('click_to_select_filter') },
      { :name => "subject", :value => t('ticket.subject'), :domtype => "text",
        :operatortype => "text" },
      { :name => "description", :value => t('description'), :domtype => "text",
        :operatortype => "text", :condition => !supervisor_rules_controller? },
      { :name => "subject_or_description", :value =>  t('subject_or_description'),
        :domtype => "text", :operatortype => "text" },
      { :name => "priority", :value => t('ticket.priority'), :domtype => "dropdown",
        :choices => Itil::ChangeConstants.priorities_list_name, :operatortype => "choicelist" },
      { :name => "status", :value => t('ticket.status'), :domtype => "dropdown",
         :choices => @status_list[1..-1], :operatortype => "choicelist"},
      (add_itil_category_filter if current_account.features_included?(:default_category)),
      { :name => "owner_id", :value => I18n.t('ticket.agent'), :domtype => "dropdown",
        :operatortype => "object_id", :choices => @agents[2..-1] },
      { :name => "group_id", :value => I18n.t('ticket.group'), :domtype => "dropdown",
        :operatortype => "object_id", :choices => @groups[1..-1] },
      { :name => "department_id", :value => msp_content_change('department_name'), :domtype => "dropdown",
          :operatortype => "object_id"}.merge(dep_hash(filter_department_ids)),
      { :name => -1, :value => @@line_separator },
      { :name => 'impact', :value => t('admin.observer_rule.impact'), :domtype => 'dropdown',
      :choices => Itil::ChangeConstants.impact_list_name,:operatortype => "choicelist"},
      { :name => 'change_type', :value => t('admin.observer_rule.change_type'), :domtype => 'dropdown',
      :choices => Itil::ChangeTypeUtils.change_type_list_name,:operatortype => "choicelist"},
      { :name => 'risk', :value => t('admin.observer_rule.risk'), :domtype => 'dropdown',
      :choices =>Itil::ChangeConstants.risk_list_name, :operatortype => "choicelist" }
    ]
  end


  def change_actions
    [
      { :name => -1, :value => t('click_to_select_action')},
      { :name => 'priority', :value =>t('set_priority_as'), :domtype => 'dropdown',
        :choices =>Itil::ChangeConstants.priorities_list_name, :unique_action => true},
      { :name => 'status', :value => t('set_status_as'), :domtype => 'dropdown',
        :choices =>@status_list[1..-1], :unique_action => true },
      (add_itil_category_action if current_account.features_included?(:default_category)),
      { :name => 'group_id', :value => t('email_configs.info9'), :domtype => 'dropdown',
        :choices =>@groups[1..-1],:unique_action => true },
      { :name => 'owner_id', :value => t('ticket.assign_to_agent'), :domtype => 'dropdown',
        :choices => @agents[1..-1], :unique_action => true },
      { :name => 'impact', :value => t('admin.observer_rule.set_impact_as'), :domtype => 'dropdown',
        :choices => Itil::ChangeConstants.impact_list_name, :unique_action => true },
      { :name => 'risk', :value => I18n.t('admin.observer_rule.set_risk_as'), :domtype => 'dropdown',
        :choices =>Itil::ChangeConstants.risk_list_name, :unique_action => true },
      { :name => 'change_type', :value => t('admin.observer_rule.set_change_type_as'), :domtype => 'dropdown',
        :choices => Itil::ChangeTypeUtils.change_type_list_name, :unique_action => true },
      { :name => 'department_id', :value => msp_content_change('dispatch.set_department'), :domtype => 'dropdown', 
        :unique_action => true}.merge(dep_hash(action_department_ids)),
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
          :condition => va_rules_controller? },   
      { :name => "send_email_to_group", :value => t('send_email_to_group'),
        :domtype => 'email_select', :choices => @groups-[@groups[1]] },
      { :name => "send_email_to_agent", :value => t('send_email_to_agent'),
        :domtype => 'email_select',
        :choices => get_event_performer.empty? ? @agents-[@agents[1]] : @agents-[@agents[2]] },
      { :name => "itil_email_to_requester", :value => t('send_email_to_requester'),
        :domtype => 'email' }
    ]
  end
  # def automation_actions watcher_agents

  #   action_hash = super watcher_agents
  #   module_actions_list = va_action_list
  #   # action_hash.keep_if{|action| action[:name] == -1 || module_actions_list.include?(action[:name].to_sym)}
  #   remove_unwanted module_actions_list,action_hash

  #   action_hash << { :name => 'impact', :value => t('admin.observer_rule.set_impact_as'), :domtype => 'dropdown',
  #         :choices => Itil::ChangeConstants.impact_list_name, :unique_action => true }
  #   action_hash << { :name => 'risk', :value => I18n.t('admin.observer_rule.set_risk_as'), :domtype => 'dropdown',
  #         :choices =>Itil::ChangeConstants.risk_list_name, :unique_action => true }

  #   action_hash << { :name => 'change_type', :value => t('admin.observer_rule.set_change_type_as'), :domtype => 'dropdown',
  #         :choices =>Itil::ChangeConstants.change_type_list_name, :unique_action => true }
  #   action_hash = add_itil_custom_actions action_hash
  #   action_hash
  # end


end
