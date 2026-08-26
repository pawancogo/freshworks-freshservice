class StateMachine::StateFlowBlueprint < ApplicationBlueprint

  view :skeleton do
    fields :name, :description, :parent_id
    field :status_name, name: :status
  end

  view :private_api_index do
    fields :name, :description, :status, :id, :parent_id, :workspace_id
    field :updated_at do |flow|
      flow.updated_at.strftime(Account.current.date_type(:short_day))
    end
    association :last_updated_user, blueprint: UserBlueprint, view: :summary
  end

  view :central_associations do
    association :workspace, blueprint: WorkspaceBlueprint, view: :workspace_association
  end

  view :show_details do
    include_view :private_api_index
    field :condition_data
    field :state_properties do |flow, options|
      (options[:ember_source] && flow.state_properties.present?) ? append_lock_field_names(flow.state_properties) : flow.state_properties
    end
    field :updated_at_token do |flow|
      flow.updated_at.to_i
    end
    field :transitions do |flow, options|
      transition_hash = {}
      flow.state_list.each do |state|
        transition_hash[state] = filter_and_sort_transitions(flow.state_transitions, state, flow.state_list, options[:ember_source])
      end
      transition_hash
    end
    association :last_updated_user, blueprint: UserBlueprint, view: :summary
  end

  view :private_api_show do
    include_view :show_details
    field :state_list do |flow, options|
      if options[:ember_source]
        # To be moved to a method within the model in the State Flow gem in future.
        status_id_map = Itil::Status.status_id_by_key(Account.current, 'change', options[:ember_source])
        flow.state_list.map { |state| { id: state, value: status_id_map[state] } }
      else
        flow.state_list
      end
    end
  end

  view :private_api_show_detail do
    include_view :show_details

    field :state_list do |flow, options|
      status_id_map = Itil::Status.status_id_by_key(Account.current, 'change', options[:ember_source])
      if options[:ember_source]
        flow.state_list.map { |state| { id: state, value: status_id_map[state] } }
      else
        flow.state_list.map { |state| [state, status_id_map[state]] }
      end
    end
  end

  view :im_config_export do
    fields :name, :description, :status, :condition_data, :state_list, :state_properties
    field(:last_updated_user) { |sf| sf.last_updated_user&.api_name }
    field(:parent_id) { |sf| sf.parent&.api_name }
    transform StateMachine::StateFlowTransformer
    association :state_transitions, blueprint: StateMachine::StateTransitionBlueprint, view: :config_export
  end

  view :config_export do
    include_view :im_config_export
    transform StateMachine::StateFlowTransformer
    association :child_stateflow, blueprint: StateMachine::StateFlowBlueprint, view: :im_config_export
  end

  view :config_dependencies do
    field :dependencies do |sf, _options|
      calculate_dependency(sf)
    end
    transform InstanceManagement::DependencyTransformer
  end

  def self.filter_and_sort_transitions(transitions, state, state_list, ember_source)
    item_array = []
    transitions.each do |transition|
      item_array << {
          id: transition.id,
          to_state: transition.to_state,
          entry_criteria: (ember_source && transition.entry_criteria.present?) ? rename_custom_field_names(transition.entry_criteria) : transition.entry_criteria
      } if transition.from_state == state
    end
    item_array = item_array.sort_by{ |status| state_list.index(status[:to_state])}
    item_array
  end

  def self.dependency_hash(state_flow)
    return {} if state_flow.blank?
    state_flow.attributes
  end

  def self.calculate_dependency(state_flow)
    sf_dependencies = []
    sf_dependencies << StateMachine::StateFlowTransformer.new.transform_dependency(dependency_hash(state_flow), state_flow)
    sf_dependencies << collect_transition_dependency(state_flow)
    sf_dependencies << StateMachine::StateFlowTransformer.new.transform_dependency(dependency_hash(state_flow.child_stateflow), state_flow.child_stateflow)
    sf_dependencies << collect_transition_dependency(state_flow.child_stateflow)
    sf_dependencies.flatten
  end

  def self.collect_transition_dependency(state_flow)
    return [] if state_flow.blank?
    trans_deps = StateMachine::StateTransitionBlueprint.render_as_hash(state_flow.state_transitions, view: :config_dependencies)
    trans_deps.map { |trans_dep| trans_dep[:dependencies] }
  end

  # Used to convert field ids in field_lock_config into Array of hash with id and field name pair.
  # e.g., [-2, 320] -> [{ -2 => 'change_impact' }, { 320 => 'customFields.check_tester' }]
  def self.append_lock_field_names(state_properties)
    change_fields = all_change_form_fields
    state_properties['field_lock_config']&.each do |key, value|
      state_properties['field_lock_config'][key] = value&.each_with_object([]) do |field_id, final_value|
        if Itil::ChangeConstants::ASSOCIATION_FREEZE_CONFIG.invert.key?(field_id)
          final_value << { field_id => Itil::ChangeConstants::ASSOCIATION_FREEZE_CONFIG.invert[field_id] }
        elsif field_id == Itil::ChangeConstants::APPROVAL_FREEZE_CONFIG[:new_approval][1]
          final_value << { field_id => 'approval_status' }
        else
          field_hash = change_fields.filter { |field_hash| field_hash[field_id] }.first
          field_name = append_cf_prefix_and_remove_acc_id(field_hash[field_id]) if field_hash.present?
          final_value << { field_id => field_name || '' }
        end
      end
    end
    state_properties
  end

  # All change fields that supports field lock in lifecycle.
  def self.all_change_form_fields
    Account.current.change_fields_from_cache.map { |field| { field.id => field.name } } +
      Account.current.change_planning_fields_from_cache.map { |field| { field.id => field.name } }
  end

  # -----------------------------------------------------------------------------------------------------------------------
  # This custom_field name manipulation logic will be removed once the FE wrapper impl is done in Ember side.
  # Used to convert custom fields naming in FE required format. This is to be in parity with FE ember model formschema.
  # e.g., location_dropdown_87645280 -> customFields.location_dropdown
  def self.rename_custom_field_names(entry_criteria)
    entry_criteria.each do |data_hash|
      if data_hash['name'].present?
        data_hash['name'] = append_cf_prefix_and_remove_acc_id(data_hash['name'])
      elsif data_hash['fields'].present?
        data_hash['fields'].each do |key, field_data|
          data_hash['fields'][key]['name'] = append_cf_prefix_and_remove_acc_id(field_data['name'])
        end
      end
    end
  end

  # Remove account id and append customFields. prefix for custom field names.
  # e.g., { 'check_tester_1 => 'customFields.check_tester' }]
  def self.append_cf_prefix_and_remove_acc_id(field_name, cf_name_prefix = 'customFields.')
    # For handling nil or {} in passed down field_name.
    return field_name if field_name.blank?
    split_arr = field_name&.split('_')
    (split_arr.last.to_i == Account.current.id) ? "#{cf_name_prefix}#{split_arr[0..-2].join('_')}" : field_name
  end
  # -----------------------------------------------------------------------------------------------------------------------
end
