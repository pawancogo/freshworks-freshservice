module StateMachine
  class StateTransitionBlueprint < ApplicationBlueprint
    view :config_export do
      fields :transition_name, :from_state, :to_state, :entry_criteria, :action_data
      transform StateTransitionTransformer
    end

    view :config_dependencies do
      field :dependencies do |st, _options|
        StateMachine::StateTransitionTransformer.new.transform_dependency(st.attributes, st)
      end
      transform InstanceManagement::DependencyTransformer
    end
  end
end
