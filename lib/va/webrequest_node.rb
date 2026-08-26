# frozen_string_literal: true
module Va::WebrequestNode
  extend Va::OrchestrationNode
  include Itil::OrchestrationServerConstants
  include Workflow::FunctionalDataUtil
  include Workflow::OsrCommonMethods
  include Workflow::FunctionalNodesUtil
  include Va::WebrequestConstants
  include Metering::Helper
  include Va::Util
  include Itil::CredentialsConstants
  include CredentialStoreHelper
  include Concerns::WorkflowNodeLogging


  # rubocop:disable Metrics/AbcSize
  # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/MethodLength
  def eval_webrequest(node, evaluate_on)
    node_data = node.data
    node_data[:request_type] = Va::Webhook::Constants::REQUEST_TYPE[node_data[:request_type].to_i].upcase
    node_data[:url] = resolved_node_data(evaluate_on, node_data[:url])
    # Encode the un encoded values using Liquid filtering to prevent encoding issues in non-ASCII characters within the URL
    node_data[:url] = escape_uri(node_data[:url])
    @verify_request_params = HttpRequestProxyForWf.new
    node_data[:params] = resolved_node_data(evaluate_on, node_data[:params], false, node_type: :web_request) if node_data[:params]
    if node_data.key?(:osr_config) && node_data[:osr_config]&.key?('parentID')
      value = handle_wf_osr(node_data, evaluate_on)
      node_data[:osr_config]['name'] = value
    end
    osr_name = node_data.dig(:osr_config, 'name')
    begin
      @verify_request_params.verify_url(node_data[:url], false, false, osr_name.present?)
    rescue Exception => e
      unless osr_name && e.is_a?(IntegrationServices::Errors::ProhibitedDomainError)
        message = e.to_s
        capture_failed_log(node, node_data, evaluate_on, 'endpoint', message)
        return false
      end
    end
    if !allow_eval_webrequest?(evaluate_on)
      # log return false if monthly transaction limit reached
      capture_failed_log(node, node_data, evaluate_on, 'Webrequest node', 'You have exhausted your Web Request transactions for the month')
      return false
    elsif osr_name && deleted_osr?(osr_name)
      capture_failed_log(node, node_data, evaluate_on, 'Orchestration Server', "The Orchestration Server #{osr_name} is not available.")
      return false
    elsif node_data[:params] && !@verify_request_params.valid_json?(node_data[:params]) # Adding JSON validation, as we are handling response as JSON only.
      capture_failed_log(node, node_data, evaluate_on, 'Body', 'The given body payload is not a valid JSON')
      Rails.logger.info("Invalid JSON payload for node_data - #{node.id} and account_id - #{Account.current.id} and payload - #{node_data[:params].to_s}")
      return false
    elsif node_data[:headers].present? # converting this to string and resolving, as parse_hash method has issue resolving {"Bearer {{ticket.id}}" => "{{ticket.subject}}"}
      begin
        resolved_value = resolved_node_data(evaluate_on, node_data[:headers].to_json)
        node_data[:headers] = JSON.parse(resolved_value)
      rescue JSON::ParserError => e # when the resolved_value is not a valid JSON
        log_node_error(:webrequest, evaluate_on, workflow, node.wf_node, event_id: id)
        Rails.logger.error("Webrequest::Headers Json ParserError node_id #{node.id} in account #{Account.current.id} Error: #{e.inspect}")
        return false
      rescue Exception => e
        NewRelic::Agent.notice_error(Workflow::Exceptions::Webrequest::UnexpectedError.new("Error at evaluate on webrequest node | act_em: - #{e.message} | act_ec: - #{e.class}"))
        capture_failed_log(node, node_data, evaluate_on, 'Headers', e.to_s)
        return false
      end
    end
    node_data[:node_id] = node.id
    node_data[:event_context] = event_context_param(node)
    flow_root = node.flow_root
    status = generate_api_webrequest(node_data, flow_root, evaluate_on)
    set_hidden_event(evaluate_on, node) if status
    @action_failed = true unless status
    activity_data = { name: :webrequest, value: { status: status, node_name: node.label } }
    @actions_performed.push(activity_data)
    true
  end

  # This method will encode all the un encoded values in the URL
  def escape_uri(url)
    URI::DEFAULT_PARSER.escape(url).gsub(/%25([0-9a-f]{2})/i, '%\1') # Encode the un encoded values in the URL
  end

  def generate_webrequest_logs(output_meta, meta_data) # contains Workflow::Log object
    self.status = status_message(output_meta['status_code'])
    status_code_message = (output_meta['status_code'] == 429) ? 'rate_limit_exceeded' : status
    self.node_details = "#{meta_data['request_type']} - #{meta_data['endpoint']}"
    req_body = meta_data['request_body'].is_a?(String) ? meta_data['request_body'] : meta_data['request_body'].to_json
    self.message = ((output_meta['status_code'] == 0) && status_code_message) || "#{output_meta['status_code']} - #{status_code_message}"
    self.node_context_data = {
      web_node_details: { endpoint: meta_data['endpoint'], request_body_new: req_body, osr_name: meta_data['osr_name'], request_type: meta_data['request_type'], headers_new: meta_data['headers'].to_json },
      web_system_message: { status_code: output_meta['status_code'], response_body_new: output_meta['response_body'], response_headers_new: output_meta['response_headers'] }
    }
  end

  def webrequest_meta_data(args)
    node_data = args[:node_data]
    params = node_data[:params] ? get_node_data_params(node_data[:params]) : {}
    request_type = args[:system_trigger] ? Va::Webhook::Constants::REQUEST_TYPE[node_data[:request_type].to_i].upcase : node_data[:request_type]
    return {'endpoint': node_data[:url], 'request_type': request_type, 'request_body': params, 'osr_name': node_data.dig(:osr_config, 'name'), 'headers': node_data[:headers] || {}}
  end

  def webrequest_output_meta(status, response_body)
    return {'status_code': status, 'response_body': response_body.to_json, 'response_headers': {}.to_json }
  end

  private

  def allow_eval_webrequest?(evaluate_on)
    is_permitted = metering_method(:webrequest, :permitted?)
    is_permitted
  end

  def generate_api_webrequest(node_data, flow_root, evaluate_on)
    begin
      request_decrypt_values(node_data)
      node_data[:authentication] = resolved_node_data(evaluate_on, node_data[:authentication])
      osr_name = node_data.dig(:osr_config, 'name')
      flint_url = FLINT_WEB_REQ % {account_id: Account.current.id }
      flint_url = "#{flint_url}?osr_name=#{osr_name}" if osr_name
      flow_root_params = request_params(node_data, 'webrequest')
      node_data[:headers_with_event] = (node_data[:headers] || {}).merge(flow_root_params)
      request_id = UUIDTools::UUID.timestamp_create.hexdigest # to track request and response based on unique id in flint side.
      node_data[:params] = JSON.parse(node_data[:params]) rescue {} if node_data[:params]
      node_data[:request_id] = request_id
      node_data[:workspace_id] = flow_root.workspace_id
      req_params = webreq_request_payload(node_data, flow_root.workflow_id, evaluate_on, flow_root_params)
      client = consumer_request_call(flint_url, authentication_keys(req_params, node_data))
      ctx = ::Utils::Retry.try_with_backoff! { |_c| client.post }
      resp = ctx[:result]
      Rails.logger.info("Flint request has been sent with ID #{request_id} for account: #{Account.current.id} and status from flint: #{resp.status} and ticket id: #{evaluate_on.id}")

      log_node_execution(node_type: :web_request, evaluate_on: evaluate_on, workflow: flow_root.workflow, wf_node: @current_node, event_id: flow_root.id)
      return resp.status.between?(200, 299)
    rescue Exception => e
      log_node_error(:web_request, evaluate_on, flow_root.workflow, @current_node, event_id: flow_root.id)
      NewRelic::Agent.notice_error(Workflow::Exceptions::Webrequest::UnexpectedError.new("Error at generating api request - | act_em: - #{e.message} | act_ec: - #{e.class}"))
      Rails.logger.info("Flint API hit Failure for Workflow Web request - account: #{Account.current.id} error_message: #{e.inspect}")
      NewRelic::Agent.notice_error(e, {description: 'Flint API hit Failure for Workflow Web request', account_id: Account.current.id})
      return false
    end
  end
  # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/MethodLength

  def webreq_request_payload(req_params, workflow_id, evaluate_on, callback_params = {})
    next_event_id = next_event_id(workflow)
    { input: {
        request_type: req_params[:request_type],
        endpoint: req_params[:url],
        authentication: {
          type: AUTH_TYPES[req_params.dig(:authentication, :auth_type).to_i]
        },
        headers: req_params[:headers_with_event],
        osr_name: req_params.dig(:osr_config, 'name') || '',
        payload: req_params[:params] || {},
        metadata: {
          account_id: Account.current.id,
          pod: PodConfig['CURRENT_POD'],
          region: PodConfig['CURRENT_REGION'],
          node_id: req_params[:node_id],
          workflow_id: workflow_id,
          source: evaluate_on.display_id,
          source_type: evaluate_on.class.name,
          timestamp: Time.now.utc.iso8601(3),
          org_id: Account.current.organisation&.org_uid,
          request_id: req_params[:request_id],
          request_type: req_params[:request_type],
          endpoint: req_params[:url],
          osr_name: req_params.dig(:osr_config, 'name') || '',
          request_body: req_params[:params] || {},
          headers: req_params[:headers] || {},
          next_event_id: next_event_id,
          observer_doer_id: Thread.current[:observer_doer_id],
          observer_type: Thread.current[:observer_type],
          wf_process_id: Current.wf_process_id,
          wf_jid: Current.wf_jid,
          ev_jid: Thread.current[:ev_jid],
          wf_path: Thread.current[:wf_path],
          exec_wf_count: Current.exec_wf_count,
          timer_node_resumption: Thread.current[:timer_node_resumption],
          approval_node_resumption: Thread.current[:approval_node_resumption],
          skip_next_iteration: Thread.current[:skip_next_iteration],
          event_context_request: req_params.dig(:event_context),
          subflow_node_id: evaluate_on.instance_variable_get(:@subflow_node_id),
          loop_node_id: evaluate_on.instance_variable_get(:@loop_node_id),
          current_iteration: evaluate_on.instance_variable_get(:@current_iteration),
          next_iteration: evaluate_on.instance_variable_get(:@next_iteration),
          total_iteration: evaluate_on.instance_variable_get(:@total_iteration),
          wf_context_write: next_event_id.present? && Account.current.wf_context_read_log? # need to clean up - to handle blue green dependency
        },
        callback:{
          url: "https://#{Account.current.full_domain}/api/_/app_callbacks/handle_webrequest",
          header: callback_header(callback_params)
        }
      }
      }
  end

  def credential_keys(req_params, node_data)
    workspace = Workspace.current.nil? ? Account.current.workspaces.find_by!(display_id: node_data.dig(:workspace_id).to_i) : Workspace.current
    credential = workspace.safe_send(:itil_credentials).active_credentials.find(node_data.dig(:credential_id).to_i)
    auth_type = credential.credential_type
    cred_data = credential.credential_data_decrypted
    req_params[:input][:authentication][:type] = AUTH_TYPES[auth_type.to_i]
    return req_params if auth_type == INVERT_TYPES['No Auth']
    if auth_type != INVERT_TYPES['OAuth 2.0']
      req_params[:input][:authentication][AUTH_TYPE_KEYS["key_#{AUTH_TYPES[auth_type]}"]] = cred_data['credentials'][AUTH_KEY_MAPPING[auth_type]]
      req_params[:input][:authentication][AUTH_TYPE_KEYS["value_#{AUTH_TYPES[auth_type]}"]] = cred_data['credentials'][AUTH_MAPPING[auth_type]]
    elsif auth_type == INVERT_TYPES['OAuth 2.0']
      req_params[:input][:authentication][:oauth_token] = credential.access_token
    end
    req_params
  rescue ActiveRecord::RecordNotFound => err
    Rails.logger.error "Unable to find the workspace credentials from the node_data with credential id #{node_data.dig(:credential_id)} provided - #{err.message}\n#{err.backtrace.join('\n')}"
  end

  # rubocop:enable Metrics/AbcSize

  def authentication_keys(req_params, node_data)
    return credential_keys(req_params, node_data) if from_credential?(node_data)
    return req_params if req_params[:input].dig(:authentication, :type) == 'no_auth'
    auth_type = req_params[:input].dig(:authentication, :type)
    req_params[:input][:authentication][AUTH_TYPE_KEYS["key_#{auth_type}"]] = node_data[:authentication][:auth_key]
    req_params[:input][:authentication][AUTH_TYPE_KEYS["value_#{auth_type}"]] = node_data[:authentication][:auth_value]
    return req_params
  end

  def webreq_preview_payload(req_params)
    { input: {
        request_type: Va::Webhook::Constants::REQUEST_TYPE[req_params[:request_type].to_i].upcase,
        endpoint: req_params[:url],
        authentication: {
          type: AUTH_TYPES[req_params.dig(:authentication, :auth_type).to_i]
        },
        headers: req_params[:headers] || {},
        osr_name: req_params.dig(:osr_config, 'name') || '',
        payload: req_params[:params] || {},
        metadata: {
          account_id: Account.current.id,
          pod: PodConfig['CURRENT_POD'],
          region: PodConfig['CURRENT_REGION'],
          timestamp: Time.now.utc.iso8601(3),
          org_id: Account.current.organisation&.org_uid,
          request_id: req_params[:request_id],
          preview_code: req_params[:preview_webreq_code],
          node_id: req_params[:node_id],
          workflow_id: workflow_id,
        },
        callback:{
          url: "https://#{Account.current.full_domain}/api/_/app_callbacks/preview_webrequest",
          header: callback_header({node_type: 'webrequest'})
        }
      }
      }
  end

  def push_failures_to_central(response_body, node_data, node, evaluate_on)
    push_log_to_central(node, evaluate_on, webrequest_meta_data({node: node, node_data: node_data, evaluate_on: evaluate_on}), :webrequest, webrequest_output_meta(0, response_body))
  end

  def get_node_data_params(params)
    begin
      JSON.parse(params)
    rescue
      params.is_a?(String) ? params : {}
    end
  end

  def capture_failed_log(node, node_data, evaluate_on, field, message)
    Rails.logger.info("Webrequest node execution failed for account_id: #{Account.current.id} evaluate_on: #{evaluate_on.display_id} field: #{field} message: #{message}")
    activity_data = { name: :webrequest, value: { status: false, node_name: node.label } }
    @action_failed = true
    @actions_performed.push(activity_data)
    response_body = {'field' => field, 'message' => message }
    push_failures_to_central(response_body, node_data, node, evaluate_on)
  end
end
