# frozen_string_literal: true

module Itil
  module SubflowDefCentralMethods
    include Itil::WorkflowConditionCentralMethods
    include Itil::WorkflowNodeCentralMethods

    def push_to_central_v2?
      # Do not push audit log during cloning
      # Do not push audit log for changes in flow
      # Do not push subflow def changes to central for loop workflows
      return if @dont_audit_draft || destroyed? || loop_data_changes_not_to_be_tracked? || subflow_data_not_to_be_tracked? || Workflow::SubflowDef::TYPES[:for_loop] == wf_node
      true
    end

    def subflow_data_not_to_be_tracked?
      Workflow::SubflowDef::TYPES[:subflow] == wf_node && !(model_changes.key?(:input_data) || model_changes.key?(:output_data))
    end

    def loop_data_changes_not_to_be_tracked?
      Workflow::SubflowDef::TYPES[:do_while_loop] == wf_node && (!model_changes.key?(:loop_data) || model_changes[:loop_data].dig(0, "condition").eql?(model_changes[:loop_data].dig(1, "condition")))
    end

    def parse_fs_object_value(item)
      return item[:value] unless item[:type] == Workflow::SubflowDef::DATA_TYPES[:fs_object]
      item[:value][:label] || ""
    end

    def sanitize_fs_object_values(old_value, new_value)
      old_value.each { |item| item[:type_label] = (item[:type] == Workflow::SubflowDef::DATA_TYPES[:fs_object]) ? item[:fs_object][:label] : Workflow::SubflowDef::DATA_TYPES.invert[item[:type]].capitalize }
      new_value.each { |item| item[:type_label] = (item[:type] == Workflow::SubflowDef::DATA_TYPES[:fs_object]) ? item[:fs_object][:label] : Workflow::SubflowDef::DATA_TYPES.invert[item[:type]].capitalize }
      [old_value, new_value]
    end

    # rubocop:disable all
    def get_subflow_data_changes(node_changes, def_type)
      return {} if node_changes[def_type].nil?
      changes_hash = {
        removed_keys: []
      }
      old_value = node_changes[def_type][0]
      new_value = node_changes[def_type][1]
      sanitize_fs_object_values(old_value, new_value)
      old_value_index = 0
      new_value_index = 0
      while old_value_index < (old_value.nil? ? 0 : old_value.size) && new_value_index < new_value.size
        old_item = old_value[old_value_index]
        new_item = new_value[new_value_index]
        if old_item[:label] != new_item[:label]
          changes_hash[:removed_keys] << old_item[:label]
          old_value_index += 1
        elsif (old_item[:type] != new_item[:type]) || ([old_item[:type], new_item[:type]].include?(Workflow::SubflowDef::DATA_TYPES[:fs_object]) && old_item[:fs_object] != new_item[:fs_object]) || (def_type == :output_data && old_item[:value] != new_item[:value])
          changes_hash[old_item[:label]] = {
            type: [old_item[:type], new_item[:type]],
          }
          changes_hash[old_item[:label]][:type_label] = [old_item[:type_label], new_item[:type_label]]
          changes_hash[old_item[:label]][:value] = [parse_fs_object_value(old_item), parse_fs_object_value(new_item)] if def_type == :output_data
          old_value_index += 1
          new_value_index += 1
        else
          old_value_index += 1
          new_value_index += 1
        end
      end
      while old_value_index < (old_value.nil? ? 0 : old_value.size)
        changes_hash[:removed_keys] << old_value[old_value_index][:label]
        old_value_index += 1
      end
      while new_value_index < new_value.size
        new_item = new_value[new_value_index]
        changes_hash[new_item[:label]] = {
          type: [nil, new_item[:type]],
        }
        changes_hash[new_item[:label]][:type_label] = [nil, new_item[:type_label]]
        changes_hash[new_item[:label]][:value] = [nil, parse_fs_object_value(new_item)] if def_type == :output_data
        new_value_index += 1
      end
      changes_hash
    end
    # rubocop:enable all

    def build_label_changes(node_changes)
      label_changes = []
      old_label = node_changes[:loop_data].dig(0, :condition, :label)
      new_label = node_changes[:loop_data].dig(1, :condition, :label)
      label_changes = [old_label, new_label] if old_label.to_s.strip != new_label.to_s.strip
      label_changes
    end

    def compute_loop_condition_changes(node_changes)
      loop_condition_changes = {}
      condition_changes = build_condition_changes([node_changes[:loop_data].dig(0, :condition, :data), node_changes[:loop_data].dig(1, :condition, :data)])
      label_changes = build_label_changes(node_changes)
      loop_condition_changes.merge!(condition_changes) unless condition_changes.empty?
      loop_condition_changes[:name] = label_changes unless label_changes.empty?
      loop_condition_changes
    end

    def parse_model_changes(node_changes)
      changes = {}
      changes[:input_data] = get_subflow_data_changes(node_changes, :input_data) unless node_changes[:input_data].nil?
      changes[:output_data] = get_subflow_data_changes(node_changes, :output_data) unless node_changes[:output_data].nil?
      changes[:exit_condition] = compute_loop_condition_changes(node_changes) unless node_changes[:loop_data].nil?
      changes
    end
  end
end
