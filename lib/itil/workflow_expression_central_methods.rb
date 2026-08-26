# frozen_string_literal: true
module Itil::WorkflowExpressionCentralMethods
  include Itil::WorkflowNodeCentralMethods
  EXPR_OUTPUT_TYPES = {'1' => 'String', '2' => 'Number', '3' => 'Boolean', '4' => 'Date', '5' => 'Date Time', '6' => 'Decimal' }

  def build_expression_changes(node_changes, is_cond = false)
    changes = {}
    if is_cond
      old_exp = nil
      old_output = nil
      new_exp = node_changes[:exp_body]
      new_output = EXPR_OUTPUT_TYPES[node_changes[:output_type]]
    else
      old_exp = node_changes.dig(0, :exp_body)
      new_exp = node_changes.dig(1, :exp_body)
      old_output = EXPR_OUTPUT_TYPES[node_changes.dig(0, :output_type)]
      new_output = EXPR_OUTPUT_TYPES[node_changes.dig(1, :output_type)]
    end
    changes[:exp_body] = [old_exp, new_exp]
    changes[:output_type] = [old_output, new_output]
    changes
  end
end
