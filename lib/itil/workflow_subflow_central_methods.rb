# frozen_string_literal: true

module Itil
  module WorkflowSubflowCentralMethods
    include Itil::WorkflowNodeCentralMethods

    def build_subflow_changes(node_changes)
      changes = {
        mappings: {}
      }
      old_value = node_changes.dig(0, :mappings)
      new_value = node_changes.dig(1, :mappings)
      old_value.each { |item| item[:value] = item[:value].is_a?(Hash) ? item[:value][:label] : item[:value] } unless old_value.nil?
      new_value.each { |item| item[:value] = item[:value].is_a?(Hash) ? item[:value][:label] : item[:value] } unless new_value.nil?
      if old_value.nil?
        new_value.each { |item| changes[:mappings][item[:key]] = { value: [nil, item[:value]] } }
      else
        old_value_index = 0
        new_value_index = 0
        while old_value_index < old_value.size && new_value_index < new_value.size
          old_item = old_value[old_value_index]
          new_item = new_value[new_value_index]
          if old_item[:key] != new_item[:key]
            old_value_index += 1
            next
          end
          if old_item[:value] != new_item[:value]
            changes[:mappings][old_item[:key]] = {
              value: [old_item[:value], new_item[:value]]
            }
          end
          old_value_index += 1
          new_value_index += 1
        end
        while new_value_index < new_value.size
          new_item = new_value[new_value_index]
          changes[:mappings][new_item[:key]] = {
            value: [nil, new_item[:value]]
          }
          new_value_index += 1
        end
      end
      changes
    end
  end
end
