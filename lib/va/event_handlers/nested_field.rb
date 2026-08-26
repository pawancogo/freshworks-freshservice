class Va::EventHandlers::NestedField < RuleEngine::Handlers::EventHandler

	def matches? current_events, evaluate_on
		# current_module = evaluate_on.class.name.demodulize.downcase
		return false unless current_events[@event.name].present? || (matches_nested_fields? current_events)
		current_value = fetch_current_value evaluate_on, event if current_events[@event.name].nil?
		from, to = current_events[@event.name] || [current_value, current_value]

        @handler = RuleEngine::Handlers::Rules::Text.new @event, rule
		return false unless ( @handler.event_matches? from, :from ) && ( @handler.event_matches? to, :to )
		return matches_nested_rules? current_events.clone, evaluate_on
	end

	def matches_nested_fields? current_events
		(@rule[:nested_rule]||[]).any? { |n_rule| 	
			current_events[n_rule[:name].try(:to_sym)]}
	end

	def new_event sub_rule
	    RuleEngine::Event.new sub_rule, @evaluate_on_type
	end

	def matches_single_rule? current_events, evaluate_on, event, rule
			current_value = fetch_current_value evaluate_on, event
			current_events[event.name] ||= [current_value, current_value]
			return (event.event_matches? current_events, evaluate_on)
	end


	def matches_nested_rules? current_events, evaluate_on
	 	nested_rules = @rule[:nested_rule].select {|nr| nr.present?}
		nested_rules.all? do |nr|
			matches_single_rule? current_events.clone, evaluate_on,new_event(nr), nr
		end
	end

  def fetch_current_value (evaluate_on, event)
    if !!(event.name.to_s =~ /^(category|sub_category|item_category)$/)
      evaluate_on.safe_send(event.name)
    elsif @evaluate_on_type.eql?(:ticket)
      event.name.to_s.start_with?(Import::CustomField::GLOBAL_FIELD_PREFIX[:nested_field]) ? evaluate_on.additional_data.try(event.name) : evaluate_on.flexifield.safe_send(event.name)
    elsif @evaluate_on_type.eql?(:configitem)
      evaluate_on.level_fields_hash[event.name.to_s]
    elsif CommonConstants::ITIL_MODULES.include?(@evaluate_on_type)
    	event.name.to_s.start_with?(Import::CustomField::GLOBAL_FIELD_PREFIX[:nested_field]) ? evaluate_on.additional_data.try(event.name) : evaluate_on.custom_field.try(event.name)
    else
      evaluate_on.custom_field.safe_send(event.name)
    end
  end
end
