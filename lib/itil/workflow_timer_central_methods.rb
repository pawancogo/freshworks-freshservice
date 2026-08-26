# frozen_string_literal: true
module Itil::WorkflowTimerCentralMethods
  include Itil::WorkflowNodeCentralMethods
  TIMER_ATTRS = {time_value: [:time, :value], time_format: [:time, :format], based_on_value: [:based_on, :value], based_on_type: [:based_on, :type], based_on_id: [:based_on, :type_id]}
  def build_timer_changes(node_changes)
    changes = {}
    TIMER_ATTRS.each do |item, attr_keys|
      change_array = old_new_values(node_changes, attr_keys)
      changes[item] = change_array unless change_array[0].nil? && change_array[1].nil?
    end
    changes
  end

  private

  def old_new_values(node_changes, attr_keys)
    old_value = node_changes.dig(0, attr_keys[0], attr_keys[1])
    new_value = node_changes.dig(1, attr_keys[0], attr_keys[1])
    [old_value, new_value]
  end
end
