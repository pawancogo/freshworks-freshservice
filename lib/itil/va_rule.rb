class Itil::VaRule < VaRule
  scope :problem_observer_rules, -> {
    active.where(rule_type: PROBLEM_OBSERVER_RULE).order(:position)
  }
  scope :change_observer_rules, -> {
    active.where(rule_type: CHANGE_OBSERVER_RULE).order(:position)
  }
  scope :release_observer_rules, -> {
    active.where(rule_type: RELEASE_OBSERVER_RULE).order(:position)
  }

  def trigger_actions(evaluate_on, doer=nil)
    RuleEngine::Action.initialize_activities
    @triggered_event ||= TICKET_CREATED_EVENT
    send("perform_action_on_#{evaluate_on.class.name.demodulize.downcase}_module",evaluate_on,doer)
  end
  
  
  def perform_action_on_problem_module(current_module,doer)
  	if target.eql?('problem'.freeze)

        actions.each { |a| a.trigger(current_module, doer, triggered_event) }
    else
        target_modules = current_module.list_incidents.visible
        target_modules.each do |ticket|
          @action_changes = nil
          actions_performed = []
          actions.each do |a|
            status = a.trigger(ticket, doer, triggered_event)
            actions_performed.push(a.act_hash) if status
          end
          ticket.changed_by_observer=true
          ticket.system_changes = collect_action_changes(ticket,actions_performed) if ticket.instance_of?(Helpdesk::Ticket) && !actions_performed.empty?
          ticket.save
        end 
    end

  end

  def perform_action_on_change_module(current_module,doer)
  	if dispatchr_rule? || target.eql?('change'.freeze)
        current_module.skip_lifecycle_validation = true
        actions.each { |a| a.trigger(current_module, doer, triggered_event) }
    else
        target_modules = current_module.list_problems.visible
        target_modules.each do |problem|
          actions.each { |a| a.trigger(problem, doer, triggered_event)} 
          problem.changed_by_observer=true
          problem.save
        end                   
    end

  end


  def perform_action_on_release_module(current_module,doer)
  	if target.eql?('release'.freeze)
        actions.each { |a| a.trigger(current_module, doer, triggered_event) }
    else
        target_modules = current_module.itil_changes.visible
        target_modules.each{ |change|
        actions.each { |a| a.trigger(change, doer, triggered_event) } 
        change.changed_by_observer=true
        change.skip_lifecycle_validation = true
        change.save
        }                   
    end 

  end

  # def set_target_module(current_module)      
  #      ASSOCIATED_MODULES_HASH[current_module].each do |x|
  #        return x if target.include?(x.to_s)
  #      end
  # end
     

end
