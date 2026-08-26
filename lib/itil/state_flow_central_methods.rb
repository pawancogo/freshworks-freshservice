# frozen_string_literal: true
module Itil::StateFlowCentralMethods
  AUDIT_PROPERTIES = [:status, :state_list, :state_transitions, :state_properties].freeze
  PUBLISHED = [StateMachine::StateFlow::STATES[:draft], StateMachine::StateFlow::STATES[:active]].freeze
  DEACTIVATED = [StateMachine::StateFlow::STATES[:active], StateMachine::StateFlow::STATES[:inactive]].freeze
  ACTIVATED = [StateMachine::StateFlow::STATES[:inactive], StateMachine::StateFlow::STATES[:active]].freeze
  STATES_BY_VALUE = StateMachine::StateFlow::STATES.invert

  %w(published deactivated activated).each do |method_name|
    define_method("#{method_name}_now?") do
      model_changes[:status].eql?(self.class.const_get(method_name.upcase))
    end
  end

  def status_name
    { id: status, name: STATES_BY_VALUE[status] }
  end

  # converting model changes to payload format for life cycle
  def parse_model_changes(_changes)
    if _changes[:status].eql?(PUBLISHED)
      _changes = get_published_changes _changes
    else
      _changes[:toggled] = true
      _changes[:status] = parse_status_changes(_changes[:status]) if _changes[:status].present?
    end
    _changes
  end

  private

  def central_v2_operation
    :update
  end

  def push_to_central_v2?
    published_now? || deactivated_now? || activated_now?
  end

  def get_published_changes(_changes)
    central_changes = {}
    parent = StateMachine::StateFlow.find(parent_id)
    states = Itil::Status.status_id_by_key(Account.current, "change")
    AUDIT_PROPERTIES.each do |key|
      case key
      when :status
        central_changes[key] = parse_status_changes(_changes[key])
      when :state_list
        added_removed_states_list(parent.state_list, state_list, states, central_changes)
      when :state_transitions
        added_transitions, removed_transitions = added_removed_transitions_list(parent.state_transitions, state_transitions, states)
        central_changes[key] = { added: added_transitions, removed: removed_transitions } if added_transitions.present? || removed_transitions.present?
      when :state_properties
        next if (lock_field_config = convert_field_lock_config(state_properties, parent.state_properties, states)).blank?
        central_changes[key] = lock_field_config
      end
    end
    central_changes
  end

  def added_removed_states_list(parent_states, current_states, states, central_changes)
    removed_statuses = (parent_states - current_states).map { |status_id| { id: status_id, name: states[status_id] } }
    added_statuses = (current_states - parent_states).map { |status_id| { id: status_id, name: states[status_id] } }
    [removed_statuses, added_statuses]
    if added_statuses.present? || removed_statuses.present?
      central_changes[:state_list] = { added: added_statuses, removed: removed_statuses }
    elsif !parent_states.eql?(current_states)
      central_changes[:reordered_states] = true
    end
  end

  def added_removed_transitions_list(parent_transitions, current_transitions, states)
    curr_hash, parent_hash = {}, {}
    current_transitions = current_transitions.map { |t| curr_hash[t.id] = [t.from_state, t.to_state] }
    parent_transitions = parent_transitions.map { |t| parent_hash[t.id] = [t.from_state, t.to_state] }
    added_transitions = (current_transitions - parent_transitions).each_with_object([]) { |transition, added_array| added_array << { id: curr_hash.key(transition), from_state: states[transition[0]], to_state: states[transition[1]] } }
    removed_transitions = (parent_transitions - current_transitions).each_with_object([]) { |transition, removed_array| removed_array << { id: parent_hash.key(transition), from_state: states[transition[0]], to_state: states[transition[1]] } }
    [added_transitions, removed_transitions]
  end

  def parse_status_changes(status_changes)
    [Enrichment::Constant::DONT_CARE_VALUE, { id: status_changes.last, name: STATES_BY_VALUE[status_changes.last] }]
  end

  def convert_field_lock_config(properties, parent_val, states)
    return if properties.nil?
    parent_field_lock_config = parent_val && parent_val["field_lock_config"] || {}
    fields_updated = []
    properties["field_lock_config"].each do |key, value|
      fields_updated << { id: key, name: states[key.to_i] } unless parent_field_lock_config[key].eql?(value)
    end
    return if fields_updated.empty?
    { field_lock_config: [Enrichment::Constant::DONT_CARE_VALUE, fields_updated] }
  end
end
