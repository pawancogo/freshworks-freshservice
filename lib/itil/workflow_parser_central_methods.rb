# frozen_string_literal: true

module Itil::WorkflowParserCentralMethods
  include Itil::WorkflowNodeCentralMethods
  include Itil::ParserConstants

  def build_parser_changes(data_changes)
    node_changes = data_changes[:node_changes]
    generated_output = data_changes[:generated_parser_output]
    changes = {}
    old_source = node_changes.dig(0, :source) || {}
    new_source = node_changes.dig(1, :source) || {}
    old_output = node_changes.dig(0, :output_data) || {}
    new_output = node_changes.dig(1, :output_data) || {}
    changes[:source] = [old_source, new_source]
    changes[:output] = compare_output_by_id(old_output, new_output, generated_output) if old_output.present? || new_output.present?
    changes
  end

  def compare_output_by_id(old_output, new_output, generated_output)
    trans_old_output = transform_format(old_output) if old_output
    trans_new_output = transform_format(new_output) if new_output
    output_diff = { added: [], removed: [], edited: [] }
    changes_hash = { added: {}, edited: {}, removed: {} }
    old_ids = trans_old_output.keys if trans_old_output
    new_ids = trans_new_output.keys if trans_new_output
    if generated_output
      output_diff[:added] = new_ids
    else
      output_diff[:added] = new_ids - old_ids
      output_diff[:removed] = old_ids - new_ids
      output_diff[:edited] = old_ids & new_ids
    end
    changes_hash.each do |key, value|
      compare_output_types(output_diff[key], value, trans_old_output, trans_new_output)
    end
    changes_hash
  end

  def transform_format(output)
    @trans_mappings = {}
    output.each do |output|
      output.deep_stringify_keys!
      output_context(output, false) # parent is false as it is level 0
    end
    return @trans_mappings
  end

  def output_context(output_data, parent)
    hierarchy = []
    row_data = { key: output_data[OUTPUT_NAME],
                 parent: parent
                 }
    find_parents(row_data[:parent], hierarchy)
    # mapping of unique id of output -> name,path,type eg: { 1 => {name: helpdesk_ticket.assets.id, path: $..helpdesk_ticket.assets.id, type: number}}
    trans_output = { name: (hierarchy.length > 0) ? hierarchy.reverse.join('.') + '.' + output_data[OUTPUT_NAME] : output_data[OUTPUT_NAME],
                     path: output_data[PARSER_PATH],
                     type: I18n.t("js_translations.workflow_parser.json_table.type_list.#{Workflow::Constants::PARSER_DATA_TYPES[output_data[PARSER_TYPE]]}")
                     }
    @trans_mappings.merge!({ output_data[PARSER_ID] => trans_output})
    output_data[PARSER_CHILD].each do |child|
      output_context(child, row_data)
    end
  end

  def find_parents(row_data, hierarchy)
    return unless row_data
    hierarchy << row_data[:key]
    find_parents(row_data[:parent], hierarchy)
  end

  def compare_output_types(output_type, changes_hash, old_output, new_output)
    output_type.each do |x|
      field_hash = compare_output_values(old_output.dig(x), new_output.dig(x), x)
      changes_hash.merge!(field_hash) if field_hash.present?
    end
  end

  def compare_output_values(old_output, new_output, id)
    output_changes = {}
    target_output_changes = {}
    is_diff = false
    target_output_name = id
    old_output = old_output.nil? ? {} : old_output
    new_output = new_output.nil? ? {} : new_output
    PARSER_NODE_LIST[0].each do |k|
      target_output_changes[k] = (old_output[k] || new_output[k])
      if old_output[k] != new_output[k]
        is_diff = true
        target_output_changes[k] = [old_output[k], new_output[k]]
      end
    end
    output_changes[target_output_name] = target_output_changes if is_diff && target_output_changes.present?
    output_changes
  end
end
