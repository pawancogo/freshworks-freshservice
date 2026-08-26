# frozen_string_literal: true

module Va::ExpressionNode
  include ActsAs::Form::Evalserv::EvalservValidationHelper
  include ActsAs::Form::EvalservHttpMethods
  include Formserv::Common::ServiceHelperMethods
  include Workflow::FunctionalDataUtil
  include Concerns::WorkflowNodeLogging

  EXP_RETURN_TYPES = {'1' => 'text', '2' => 'number', '3' => 'boolean', '4' => 'date', '5' => 'date_time', '6' => 'decimal' }
  REPLACE_BRACES = {"'{{" => '#{', "}}'" => '}', '{{' => '#{', '}}' => '}'}

  def eval_expression(node, evaluate_on)
    begin
      retries ||= 0 # to retry request to evalserv if formserv is down.
      if node.wf_node.in?(Workflow::WORKFLOW_CONSTANTS[:condition])
        eval_expression_condition(node, evaluate_on)
      elsif node.wf_node == Workflow::SubflowDef::TYPES[:do_while_loop]
        eval_expression_exit_cond(node, evaluate_on)
      else
        eval_expression_node(node, evaluate_on)
      end
    rescue Faraday::TimeoutError => e
      NewRelic::Agent.notice_error(Workflow::Exceptions::Evalserv::TimeoutError.new("Error at evaluate on expression node | act_em: - #{e.message} | act_ec: - #{e.class}"))
      Rails.logger.info("Retry expression execution count: #{retries}")
      retry if (retries += 1) < 3
      add_structured_log(node.wf_node, evaluate_on, HTTP::Status::INTERNAL)
      push_expression_log({'message' => e.inspect}, node, evaluate_on)
    rescue Exception => e
      NewRelic::Agent.notice_error(Workflow::Exceptions::Evalserv::UnexpectedError.new("Error at evaluate on expression node | act_em: - #{e.message} | act_ec: - #{e.class}"))
      Rails.logger.info("Error while storing the Expression Node context data for node_id #{node.id} and entity.id #{evaluate_on.id} Error trace: #{e.inspect}")
      add_structured_log(node.wf_node, evaluate_on, HTTP::Status::INTERNAL)
      push_expression_log({'message' => e.inspect }, node, evaluate_on)
    end
  end

  def resolve_expression(formdata)
    formdata[:exp_body] = escape_quotes(formdata[:exp_body]) # to escape logical operators before sanitization.
    formdata[:exp_body] = RailsFullSanitizer.sanitize(formdata[:exp_body]) # to remove HTML tags/content when expression is copied.
    formdata[:exp_body] = CGI.unescapeHTML(formdata[:exp_body]) # to decode HTML entities such as (&lt;) to (<)
    # Eval version 1: to convert double quotes in the expression to single quote - "charAt(\"aaa\", 2)" -> "charAt('aaa', 2)"
    # Eval version 2: UI will not allow ", if they want to use \". Hence passing properly gsub and then pass to eval serv"
    if check_eval_version?(formdata)
      formdata[:exp_body].gsub!('\\"', '"')
    else
      formdata[:exp_body].gsub!('"', "'")
    end
    evaluate_url = Formserv::Config.evalserv_evaluate_url
    data = prepare_evalserv_data(formdata)
    replace_braces_for_validations(data) if check_eval_version?(formdata)
    if formdata.dig(:validate)&.to_s == 'true'
      evaluate_url = "#{Formserv::Config.evalserv_validate_url}?type=weak"
      replace_braces_for_validations(data)
    end
    Rails.logger.info "Expression: #{data[:expr]} AND return_type: #{data[:return_type]}"
    Rails.logger.info "evaluate_url: #{evaluate_url}, data: #{data}"
    evaluated_response = evalserv_post_method evaluate_url, data
    Rails.logger.info "account_id: #{Account.current.id}, parsed_response: #{evaluated_response.inspect}"

    if evaluated_response.status == 429
      Rails.logger.info "RateLimiting in evalserv - #{Account.current.id}"
      {'message' => "RateLimiting in evalserv", 'status_code': evaluated_response.status }
    else
      eval_response = JSON.parse(evaluated_response.body)
      Rails.logger.info "Evalserv result - #{eval_response}"
      eval_response
    end
  end

  def check_eval_version?(data)
    data[:eval_version].present? && data[:eval_version].eql?(Workflow::Constants::EVAL_VERSION)
  end

  def generate_expression_logs(output_meta, meta_data) # contains Workflow::Log object
    self.node_context_data = {}
    self.status = status_message(output_meta['status_code'])
    self.node_details = "#{meta_data['exp_body']} - #{meta_data['return_type']}"
    output_meta['output'] = output_meta['output'].to_s.capitalize if output_meta['output'].boolean?
    self.message = "Output - #{output_meta['output']}"
  end
  alias_method :generate_condition_logs, :generate_expression_logs

  private

  def replace_braces_for_validations(data) # evalserv expects placeholders in this format #{}, existing placeholders will be in '{{ticket.id}}'/{{ticket.id}} format in the expression
    REPLACE_BRACES.each { |replacement| data[:expr].gsub!(replacement[0], replacement[1]) }
  end

  def prepare_evalserv_data(formdata)
    input_data = {}
    if check_eval_version?(formdata)
      input_data = {
        expr: formdata[:exp_body],
        return_type: EXP_RETURN_TYPES[formdata[:output_type]],
        operand_values: formdata[:operand_values] || {},
        cast_operand_types: { "text": %w[number boolean] }
      }
    else
      input_data = {
        expr: formdata[:exp_body],
        return_type: EXP_RETURN_TYPES[formdata[:output_type]]
      }
    end
    input_data
  end

  def eval_expression_condition(node, evaluate_on)
    node_data = node.data.dig(:exp)
    node_data.symbolize_keys!
    resolve_exp_body(node_data, evaluate_on)
    data = resolve_expression(node_data)
    push_expression_log(data, node, evaluate_on)
    Rails.logger.info("Expression in condition node evaluated to - #{data.dig('result')}")
    (data && data.key?('result')) ? data['result'] : nil
  end

  def eval_expression_exit_cond(node, evaluate_on)
    loop_data = node.loop_data.with_indifferent_access
    node_data = loop_data.dig('condition', 'data', :exp)
    node_data = node_data.symbolize_keys
    resolve_exp_body(node_data, evaluate_on)
    data = resolve_expression(node_data)
    Rails.logger.info("Expression in exit criteria evaluated to - #{data.dig('result')}")
    (data && data.key?('result')) ? data['result'] : nil
  end

  def eval_expression_node(node, evaluate_on)
    resolve_exp_body(node.data, evaluate_on)
    response = resolve_expression(node.data)
    store_node_context(evaluate_on, :expression, node.data[:label_id], node.wf_node.to_s, response) if response.key?('result')
    # For logging in execution logs and activities.
    activity_data = { name: :expression, value: { status: response.key?('result'), node_name: node.label } }
    @actions_performed.push(activity_data)
    push_expression_log(response, node, evaluate_on)
  end

  def resolve_exp_body(node_data, evaluate_on)
    resolved_exp_body = resolved_node_data(evaluate_on, node_data[:exp_body])
    if node_data.present? && check_eval_version?(node_data)
      node_data[:operand_values] = parsed_operand_values(evaluate_on, node_data)
      node_data[:resolved_exp_body] = resolved_exp_body
      node_data[:resolved_exp_body] = RailsFullSanitizer.sanitize(node_data[:resolved_exp_body]) # to remove HTML tags/content when expression is copied.
    else
      node_data[:exp_body] = resolved_exp_body
    end
  end

  def parsed_operand_values(evaluate_on, params)
    result = {}
    keys = params[:exp_body].scan(/{{(.*?)}}/)
    keys.each do |key|
      key1 = key.first
      result[key1] = resolved_node_data(evaluate_on, "{{#{key1}}}")
      result[key1] = Helpdesk::HtmlSanitizer.plain(result[key1]).strip
    end
    result
  end

  def push_expression_log(response, node, evaluate_on)
    node_type = node_type(node.wf_node).to_s
    node_data = node_type.eql?('condition') ? node[:data].dig(:exp) : node[:data]
    output_meta = response.key?('result') ? {'status_code' => 200, 'output' => response['result'] } : {'status_code' => response['status_code'] || 500, 'output' => response['message'] }
    meta_data = {'workflow_id' => workflow.id, 'timestamp' => Time.now.utc.iso8601(3), 'exp_body' => node_data[:resolved_exp_body] || node_data[:exp_body], 'return_type' => EXP_RETURN_TYPES[node_data[:output_type]] }
    add_structured_log(node.wf_node, evaluate_on, output_meta['status_code'])
    push_log_to_central(node, evaluate_on, meta_data, node_type, output_meta)
  end

  def escape_quotes(expr)
    allowed_attrs = {
      "'" => '&apos;',
      '&' => '&amp;',
      '"' => '&quot;',
      '<' => '&lt;',
      '>' => '&gt;'
    }
    expr.gsub(/['&"<>]/, allowed_attrs)
  end

  def add_structured_log(wf_node, evaluate_on, status)
    log_node_execution(node_type: :expression, evaluate_on: evaluate_on, workflow: workflow, wf_node: wf_node, status: status, event_id: id)
  end
end
