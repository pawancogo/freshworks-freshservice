class Itil::TicketObserverController  < Itil::ObserverRulesController

  include Itil::ObserverControllerMethods
  include Itil::TicketVaControllerMethods

  layout :page_layout

  def scoper
    current_account.observer_rules
  end

  def module_type 
    "ticket"
  end

  def controller_name
    "observer_rules".freeze
  end

  def human_name
    "Ticket Observer Rule".freeze
  end

  def all_scoper
    current_account.all_observer_rules
  end

  def load_config
    super
    @event_defs = ActiveSupport::JSON.decode(@event_defs)
    approval_event = { :name => 'approval_status'.freeze, :value => t('admin.observer_rule.ticket_approval_status'), :domtype => 'dropdown', 
          :choices => [['--', t('any_val.any') ]] + Itil::Approval::reverse_approval_key_value_pair , :type => 2 }
    index = @event_defs.index{|x| x["name"] == "status"}
    @event_defs.insert(index+1,approval_event)

    if current_account.features_included?(:default_category)
      special_cases = [['--', t('any_val.any_value')], ['', t('none')]]
      c_field = current_account.ticket_fields.category_field 
      category_event_hash = build_event_hash(c_field, special_cases)
      @event_defs.insert(index+1, category_event_hash)
    end

    if current_account.features_included?(:related_tickets)
      index = @event_defs.index{|x| x["name"] == "ticket_action"}
      @event_defs.insert(index+1, { :name => 'child_ticket_added'.freeze, :value => t('admin.observer_rule.child_is_added'), 
        :domtype => 'label', :type => 0 }) 
    end
    
    @all_events_defs = ActiveSupport::JSON.encode(@event_defs) 
    @all_filters_defs = @filter_defs
    @action_defs = ActiveSupport::JSON.decode(@action_defs)
    @all_actions_hash = 
    {
        :main_module => @action_defs,
        :support_module => current_account.features_included?(:related_tickets) ? child_ticket_actions : @action_defs
    }
    @all_actions_defs = ActiveSupport::JSON.encode @all_actions_hash
    @target_action_defs =  ActiveSupport::JSON.encode target_actions 
  end

  def child_ticket_actions
      [{ :name => -1, :value => t('click_to_select_action') },
       { :name => "add_watcher".freeze, :value => t('dispatch.add_watcher'), :domtype => 'multiple_select'.freeze, 
          :choices => [[Va::Action::ASSIGNED_AGENT, t('admin.observer_rules.assigned_agent')]].concat(@watcher_agents), :unique_action => true }]
  end

  def edit_data
    edit_subconditions_data(@va_rule.filter_data[:conditions])
    approval_edit_data(@va_rule.action_data) if @va_rule.rule_type == Va::Config::BUSINESS_RULE or @va_rule.rule_type == Va::Config::OBSERVER_RULE
    super
  end

  def set_filter_data
    super
    if params[:filter_data].include?("subconditions".freeze)
      @va_rule.filter_data[:conditions].each { |f|
        f.stringify_keys!
        decode_subconditions(f)
      }
    end
  end

end
