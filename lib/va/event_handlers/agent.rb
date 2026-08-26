class Va::EventHandlers::Agent < RuleEngine::Handlers::EventHandler

	private

		def event_matches? from, to
			if rule.keys.include?(:from)
				event_handler = RuleEngine::Handlers::Events::Update.new event, rule, @evaluate_on_type
			else
				event_handler = RuleEngine::Handlers::Events::Change.new event, rule, @evaluate_on_type
			end
			event_handler.matches?( {:responder_id => [from,to]}, act_on )
		end

end