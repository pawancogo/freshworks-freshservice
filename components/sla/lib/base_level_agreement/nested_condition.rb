module BaseLevelAgreement
  class NestedCondition < RuleEngine::NestedCondition
    def custom_eval(evaluate_on, key, _type)
      key = key.to_sym
      if evaluate_on.is_a?(Itil::ItTask)
        parent_keys = OlaPolicy::Constants::PARENT_ENTITY_VALUE_TO_KEY_MAP.symbolize_keys.keys

        return evaluate_on.taskable if key.in?(parent_keys)
        return evaluate_on.taskable.requester if key == :requester
        return Client.find_by(display_id: evaluate_on.taskable.workspace_id) if key == :workspace
      end

      case key
      when :ticket
        evaluate_on
      when :requester
        evaluate_on.requester
      when :workspace
        Client.find_by(display_id: evaluate_on.workspace_id)
      else
        evaluate_on
      end
    end
  end
end
