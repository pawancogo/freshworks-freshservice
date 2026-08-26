# frozen_string_literal: true

module Va::FunctionalNode
  include Va::ReaderNode
  include Va::OrchestrationNode
  include Va::ParserNode
  include Va::WebrequestNode
  include Va::ExpressionNode
  include Va::TimerNode

  def eval_node_with_itil(node_type, node, evaluate_on)
    safe_send("eval_#{node_type}", node, evaluate_on)
  end

  # can be overriden when needed
  def eval_node(node_type, node, evaluate_on)
  end

  def node_meta_data(node_type, node, node_data, evaluate_on)
    if respond_to?("#{node_type}_meta_data".to_sym)
      safe_send("#{node_type}_meta_data", {node: node, node_data: node_data, evaluate_on: evaluate_on, system_trigger: true})
    else
      default_meta_data(node_data)
    end
  end

  def node_output_meta(node_type, status, execution_limit)
    message = I18n.t('js_translations.execution_logs.limit_exceeded_message', limit: execution_limit)
    if respond_to?("#{node_type}_output_meta".to_sym)
      safe_send("#{node_type}_output_meta", status, {system_message: message})
    else
      default_output_meta(message)
    end
  end

  def default_meta_data(node_data)
    return {'workflow_id' => workflow.id, 'timestamp' => Time.now.utc.iso8601(3), node_data: node_data.to_json }
  end

  def default_output_meta(message)
    return {status_code: 400, system_message: message, status: "completed_with_errors" }
  end
end
