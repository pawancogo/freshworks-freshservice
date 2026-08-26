# frozen_string_literal: true
module Va::ParserNode
  include Workflow::FunctionalNodesUtil
  include Workflow::FunctionalDataUtil
  include Concerns::WorkflowNodeLogging

  def eval_parser(node, evaluate_on)
    begin
      resolved_data = resolved_node_data(evaluate_on, node.data[:source])
      if node.data[:output_data].blank?
        Rails.logger.info("ParserNode::output_data nil for node_id #{node.id} in account #{Account.current.id}")
        # To raise as execution log failure
        return false
      end
      node.data[:output_data][0].deep_stringify_keys!

      begin
        parsed_source = JSON.parse(resolved_data)
      rescue JSON::ParserError => e
        NewRelic::Agent.notice_error(Workflow::Exceptions::Parser::LexicalError.new("Error at evaluate on parser node | act_em: - #{e.message} | act_ec: - #{e.class}"))
        log_node_error(:parser, evaluate_on, workflow, node.wf_node, event_id: id)
        Rails.logger.error("ParserNode::source ParserError node_id #{node.id} in account #{Account.current.id} Error: #{e.inspect}")
        # To raise as execution log failure
        return false
      rescue Exception => e
        log_node_error(:parser, evaluate_on, workflow, node.wf_node, event_id: id)
        Rails.logger.error("ParserNode::source Custom Exception node_id #{node.id} in account #{Account.current.id} Error - #{e.inspect}")
        NewRelic::Agent.notice_error(Workflow::Exceptions::Parser::UnexpectedError.new("Error at evaluate on parser node | act_em: - #{e.message} | act_ec: - #{e.class}"))
        return false
      end

      parser_data = {
        output_data: node.data[:output_data],
        source: parsed_source,
        node_label_id: node_label_id(node.data[:label_id], :parser)
      }
      log_node_execution(node_type: :parser, evaluate_on: evaluate_on, workflow: workflow, wf_node: node.wf_node, status: HTTP::Status::OK, event_id: id)

      store_node_context(evaluate_on, :parser, node.data[:label_id], node.wf_node.to_s, JsonDrop.new(parser_data))
    rescue Exception => e
      # :nocov:
      NewRelic::Agent.notice_error(e)
      log_node_error(:parser, evaluate_on, workflow, node.wf_node, event_id: id)
      # :nocov:
      Rails.logger.error("Error while storing the parser context data for node_id #{node.id} and entity.id #{evaluate_on.id} Error trace: #{e.inspect}")
    end
  end
end
