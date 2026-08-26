# frozen_string_literal: true
module Va::OrchestrationNode
  include Va::OrchestrationConstants
  include Workflow::FunctionalDataUtil
  include Va::Util
  include Marketplace::ApiActions
  include Metering::Helper
  include Workflow::FunctionalNodesUtil
  include Workflow::OsrCommonMethods
  include CredentialStoreHelper
  include Concerns::WorkflowNodeLogging

  def eval_orchestration(node, evaluate_on)
    node_data = node.data.with_indifferent_access
    orchestration_apps = load_orchestration_apps
    @mkp_app_config = orchestration_apps.dig(:installed_apps, node_data[:app_name])
    is_cloud_app = CLOUD_APPS_MAP.include?(node_data[:app_name])
    if node_data.key?(:osr_config) && node_data[:osr_config]&.key?('parentID')
      value = handle_wf_osr(node_data, evaluate_on)
      node_data[:osr_config]['name'] = value
    end
    osr_name = node_data.dig(:osr_config, 'name')
    app_action = node_data[:value]
    if Account.current.itam_deprecated_cloud_actions? && is_cloud_app
      orch_config_type = ORCH_CONFIG_TYPES[node_data[:orch_config_type].to_i]
      if orch_config_type.eql?('dynamic')
        config_identifier = resolved_node_data(evaluate_on, { orch_configs: node_data[:orch_configs] })[:orch_configs] # resolving dynamic placeholder to config ID
        config_name = get_config_name(@mkp_app_config, config_identifier) # Capture the config name based on the config ID or name
        node_data[:orch_configs] = config_name
      else
        config_name = node_data[:orch_configs]
      end
    else
      config_name = node_data[:orch_configs]
    end
    if !@mkp_app_config.present?
      log_uninstallation(orchestration_apps, node_data, app_action, node, evaluate_on)
      false
    elsif @mkp_app_config.present? && !@mkp_app_config['enabled']
      log_disabled_apps(config_name, app_action, node, evaluate_on)
      false
    elsif  config_deleted(config_name)
      log_config_deleted(config_name, app_action, node, evaluate_on)
      false
    elsif !allow_eval?(evaluate_on)
      # log return false if transaction limit reached
      log_limit_breach(app_action, node, evaluate_on)
      false
    elsif @mkp_app_config['is_on_premise'] && deleted_osr?(osr_name)
      log_osr_deleted(osr_name, app_action, node, evaluate_on)
      false
    else
      resolved_node_data(evaluate_on, node_data[:params])
      # required inputs from 'app_config JSON Schema'
      required_inputs = @mkp_app_config.dig('actions', app_action, 'properties', 'input', 'required')
      # 'required to missing' conversion
      required_inputs.delete_if { |i| !node_data[:params][i].blank? } if required_inputs.length > 0
      # execute unless missing inputs else log
      unless required_inputs && required_inputs.length > 0
        app_name = @mkp_app_config['display_name']
        node_data[:node_id] = node.id
        node_data[:event_context] = event_context_param(node)
        wf_event = node.flow_root
        status = generate_api_request(node_data, wf_event, evaluate_on)
        set_hidden_event(evaluate_on, node) if status
        @action_failed = true unless status
        activity_data = { name: :orchestration, value: { app_name: app_name, app_action: app_action, status: status } }
        @actions_performed.push(activity_data)
        true
      else
        log_missing_required_input(required_inputs, app_action, node, evaluate_on)
        false
      end
    end
  end

  def get_config_name(mkp_app_config, config_identifier)
    return nil if mkp_app_config.blank?
    config = mkp_app_config["configs"].find do |c|
      c[:config_id] == config_identifier || c[:name] == config_identifier
    end
    config ? config[:name] : nil
  end

  def generate_orchestration_logs(output_meta, meta_data)
    self.node_context_data = {
      minutes_saved: meta_data['minutes_saved'], app_id: meta_data['app_id'], app_name: meta_data['app_name'],
      app_action: meta_data['app_action'] , start_time: meta_data['start_time'],
      end_time: meta_data['end_time'], status_code: output_meta['status_code']
    }
    self.node_details = "#{meta_data['app_name']} #{meta_data['app_action']}"
    self.message = RailsFullSanitizer.sanitize(output_meta['system_message'].dup)
    self.status = output_meta['status']
  end

  def orchestration_meta_data(args)
    node = args[:node]
    node_data = node.data.with_indifferent_access
    orchestration_apps = load_orchestration_apps
    if orchestration_apps.present? && orchestration_apps[:installed_apps][node_data[:app_name]]
      app_config = orchestration_apps[:installed_apps][node_data[:app_name]]
      app_name = app_config.dig('locale', 'texts', 'display_name')
      app_id = app_config['id']
    elsif orchestration_apps.present? && orchestration_apps[:non_installed_apps][node_data[:app_name]]
      app_config = orchestration_apps[:non_installed_apps][node_data[:app_name]]
      app_name = app_config['display_name']
      app_id = app_config['app_id']
    end
    return {'app_name' => app_name, 'app_id' => app_id, 'app_action' => node_data[:value], 'timestamp' => Time.now.utc.iso8601(3)}
  end

  def orchestration_output_meta(status, response_body)
    return {'status_code' => status, 'system_message' => response_body[:system_message], status: 'completed_with_errors'}
  end

  private

  def config_deleted(config_name)
    !(@mkp_app_config['configs'].any? { |conf| conf[:name].eql?(config_name) })
  end

  def allow_eval?(evaluate_on)
    return true unless Account.current.workflow_orchestration? && !@mkp_app_config.dig('non_metered')
    is_permitted = metering_method(:orchestration, :permitted?)
    is_permitted
  end

  def generate_api_request(node_data, wf_event, evaluate_on)
    begin

      hagrid_flag = HAGRID_AND_ORCH_FLOW_APPS_FLAG_MAP.dig(node_data[:app_name])
      hagrid_account_flag = hagrid_flag && Account.current.public_send("#{hagrid_flag}?")
      hagrid_only_flow_app = HAGRID_ONLY_FLOW_APPS.key?(node_data[:app_name])
      should_use_hagrid_flow = (hagrid_account_flag || hagrid_only_flow_app)
      orch_new_flow_flag = ORCH_NEW_FLOW_APPS_MAP.dig(node_data[:app_name])
      request_id = UUIDTools::UUID.timestamp_create.to_s

      if should_use_hagrid_flow
        hagrid_url = hagrid_orchestration_url_formation(node_data)
        Rails.logger.info("API is called for hagrid flow #{hagrid_url}")
        resp = Workflow::OrchestrationProxy.new(url: hagrid_url, body: orch_req_payload(node_data[:params], node_data, wf_event.workflow_id, evaluate_on, request_id), request_id: request_id).call
      # New Orchestration Node Flow for timeout issue .
      elsif orch_new_flow_flag
        flint_url = orchestration_url_formation(node_data)
        Rails.logger.info("API is called for orchestration flow #{flint_url}")
        resp = consumer_request_call(flint_url, orch_req_payload(node_data[:params], node_data, wf_event.workflow_id, evaluate_on, request_id)).post
        Rails.logger.info("Orchestration Response | Status: #{resp.status}, Body: #{resp.body}, Request ID: #{request_id}")
      else
        Rails.logger.info("API is called for Marketplace flow")
        resp = request_client(MKP_WF_ACTION_URL, mkp_req_payload(node_data[:params], node_data, wf_event.workflow_id, evaluate_on, request_id).to_json).post
        Rails.logger.info("Orchestration Response | Status: #{resp.status}, Body: #{resp.body}, Request ID: #{request_id}")
      end
      log_node_execution(node_type: :orchestration, evaluate_on: evaluate_on, workflow: wf_event.workflow, wf_node: @current_node, event_id: wf_event.id)
      return resp.status.between?(200, 299)
    rescue Exception => e
      Rails.logger.debug("Marketplace API hit Failure for Workflow Orchestration - account: #{Account.current.id} error_message: #{e.inspect}")
      NewRelic::Agent.notice_error(Workflow::Exceptions::Orchestration::UnexpectedError.new("Marketplace API hit Failure for Workflow Orchestration - | act_em: - #{e.message} | act_ec: - #{e.class}"))
      log_node_error(:orchestration, evaluate_on, wf_event.workflow, @current_node, event_id: wf_event.id)
      return false
    end
  end

  def mkp_preview_payload(app_params)
    orchestration_apps = load_orchestration_apps
    @mkp_app_config = {}
    if orchestration_apps.present?
      orch_apps = orchestration_apps[:installed_apps].with_indifferent_access
      @mkp_app_config = orch_apps[app_params[:name]] || {}
    end
    {
      app_id: @mkp_app_config['app_id'].to_s,
      version_id: @mkp_app_config['version_id'].to_s,
      installation_id: @mkp_app_config['id'].to_s,
      data: {
        method: app_params[:value],
        arguments: [
          {
            metadata: {
              osr_name: app_params.dig(:osr_config, :name), account_id: Account.current.id, preview_code: app_params[:preview_code],
              app_id: @mkp_app_config['app_id'].to_s, config_name: app_params[:orch_configs], pod: PodConfig['CURRENT_POD'],
              region: PodConfig['CURRENT_REGION'],
              credentials_value: get_credentials(app_params[:orch_configs])
            },
            input: app_params[:params]
          }
        ],
        callback:{
          url: "https://#{Account.current.full_domain}/api/_/app_callbacks/preview",
          headers: callback_header({node_type: 'orchestration'})
        }
      }
    }
  end

  def mkp_req_payload(node_obj, app_params, workflow_id, evaluate_on, request_id)
    next_event_id = next_event_id(workflow)
    callback_params = request_params(app_params, 'orchestration')
    {
      app_id: @mkp_app_config['app_id'].to_s,
      version_id: @mkp_app_config['version_id'].to_s,
      installation_id: @mkp_app_config['id'].to_s,
      data: {
        method: app_params[:value],
        arguments: [
          {
            metadata: {
              osr_name: app_params.dig(:osr_config, 'name'),
              account_id: Account.current.id,
              source: evaluate_on.display_id,
              source_type: evaluate_on.class.name,
              node_id: app_params[:node_id],
              app_id: @mkp_app_config['app_id'].to_s,
              config_name: app_params[:orch_configs],
              workflow_id: workflow_id,
              timestamp: Time.now.utc.iso8601(3),
              pod: PodConfig['CURRENT_POD'],
              region: PodConfig['CURRENT_REGION'],
              non_metered: @mkp_app_config.dig('non_metered'),
              credentials_value: get_credentials(app_params[:orch_configs]),
              request_id: request_id, # to treat each request unique
              next_event_id: next_event_id,
              observer_doer_id: Thread.current[:observer_doer_id],
              observer_type: Thread.current[:observer_type],
              wf_process_id: Current.wf_process_id, # need to cleanup this as this is sent in header
              wf_jid: Current.wf_jid,
              ev_jid: Thread.current[:ev_jid],
              wf_path: Thread.current[:wf_path],
              exec_wf_count: Current.exec_wf_count,
              timer_node_resumption: Thread.current[:timer_node_resumption],
              approval_node_resumption: Thread.current[:approval_node_resumption],
              skip_next_iteration: Thread.current[:skip_next_iteration],
              event_context_request: app_params.dig(:event_context),
              subflow_node_id: evaluate_on.instance_variable_get(:@subflow_node_id),
              loop_node_id: evaluate_on.instance_variable_get(:@loop_node_id),
              current_iteration: evaluate_on.instance_variable_get(:@current_iteration),
              next_iteration: evaluate_on.instance_variable_get(:@next_iteration),
              total_iteration: evaluate_on.instance_variable_get(:@total_iteration),
              wf_context_write: next_event_id.present? && Account.current.wf_context_read_log? # need to clean up - to handle blue green dependency
            },
            input: node_obj
          }
        ],
        callback:{
          url: "https://#{Account.current.full_domain}/api/_/app_callbacks/handle_orchestration",
          headers: callback_header(callback_params)
        }
      }
    }
  end

  # New Orchestration Preview Payload for timeout issue .
  def orch_preview_payload(app_params, request_id)
    orchestration_apps = load_orchestration_apps
    @mkp_app_config = {}
    @mkp_app_config = orchestration_apps[:installed_apps][app_params[:name]] || {} if orchestration_apps.present?
    {
      app_id: @mkp_app_config['app_id'].to_s,
      version_id: @mkp_app_config['version_id'].to_s,
      installation_id: @mkp_app_config['id'].to_s,
      data: {
        method: app_params[:value],
        metadata: {
          osr_name: app_params.dig(:osr_config, :name), account_id: Account.current.id, preview_code: app_params[:preview_code],
          app_name: @mkp_app_config['display_name'],
          app_id: @mkp_app_config['app_id'].to_s, pod: PodConfig['CURRENT_POD'],
          source_type: app_params[:source_type],
          region: PodConfig['CURRENT_REGION'],
          start_time: Time.now.utc.iso8601(3),
          request_id: request_id,
          credentials_value: get_credentials(app_params[:orch_configs]),
          callback:{
            url: "https://#{Account.current.full_domain}/api/_/app_callbacks/preview",
            header: callback_header({node_type: 'orchestration'})
          }
        },
        input: app_params[:params].merge!(connector_credentials: get_config(app_params[:orch_configs]))
      }
    }
  end

  # New Orchestration Request Payload for timeout issue .
  def orch_req_payload(node_obj, app_params, workflow_id, evaluate_on, request_id)
    next_event_id = next_event_id(workflow)
    callback_params = request_params(app_params, 'orchestration')
    {
      app_id: @mkp_app_config['app_id'].to_s,
      version_id: @mkp_app_config['version_id'].to_s,
      installation_id: @mkp_app_config['id'].to_s,
      data: {
        method: app_params[:value],
        metadata: {
          osr_name: app_params.dig(:osr_config, 'name'),
          account_id: Account.current.id,
          source: evaluate_on.display_id,
          source_type: evaluate_on.class.name,
          node_id: app_params[:node_id],
          app_name: @mkp_app_config['display_name'],
          app_id: @mkp_app_config['app_id'].to_s,
          workflow_id: workflow_id,
          timestamp: Time.now.utc.iso8601(3),
          start_time: Time.now.utc.iso8601(3),
          pod: PodConfig['CURRENT_POD'],
          region: PodConfig['CURRENT_REGION'],
          credentials_value: get_credentials(app_params[:orch_configs]),
          non_metered: @mkp_app_config.dig('non_metered'),
          request_id: request_id, # to treat each request unique
          next_event_id: next_event_id,
          observer_doer_id: Thread.current[:observer_doer_id],
          wf_process_id: Current.wf_process_id,
          event_context_request: app_params.dig(:event_context),
          subflow_node_id: evaluate_on.instance_variable_get(:@subflow_node_id),
          loop_node_id: evaluate_on.instance_variable_get(:@loop_node_id),
          current_iteration: evaluate_on.instance_variable_get(:@current_iteration),
          next_iteration: evaluate_on.instance_variable_get(:@next_iteration),
          total_iteration: evaluate_on.instance_variable_get(:@total_iteration),
          skip_next_iteration: Thread.current[:skip_next_iteration],
          wf_context_write: next_event_id.present? && Account.current.wf_context_read_log?, # need to clean up - to handle blue green dependency
          wf_jid: Current.wf_jid,
          ev_jid: Thread.current[:ev_jid],
          wf_path: Thread.current[:wf_path],
          exec_wf_count: Current.exec_wf_count,
          timer_node_resumption: Thread.current[:timer_node_resumption],
          approval_node_resumption: Thread.current[:approval_node_resumption],
          callback:{
            url: "https://#{Account.current.full_domain}/api/_/app_callbacks/handle_orchestration",
            header: callback_header(callback_params)
          }
        },
        input: node_obj.merge!(connector_credentials: get_config(app_params[:orch_configs]))
      }
    }
  end

  def push_failure_to_central(app_id, app_name, app_action, node, evaluate_on, message, status_code = 405)
    meta_data = {'app_name' => app_name, 'app_id' => app_id,
                 'app_action' => app_action, 'timestamp' => Time.now.utc.iso8601(3)}
    push_failure_log_to_central(node, evaluate_on, meta_data, :orchestration, message, nil, status_code)
  end

  def log_uninstallation(orchestration_apps, node_data, app_action, node, evaluate_on)
    app_config = orchestration_apps.dig(:non_installed_apps, node_data[:app_name])
    if app_config.nil?
      # If the following code is executed, then it means, the customer has configured the workflow with the App
      # but the marketplace API might have returned empty response due to error on their side. Hence, returning 500 here
      push_failure_log_to_central(node, evaluate_on, {}, :orchestration, "Something went wrong", nil, 500)
      return
    end
    app_name = app_config.dig('locale', 'texts', 'display_name')
    app_id = app_config['id']
    message = "#{app_name} has been uninstalled. Please install the app to continue using this action."
    activity_data = { name: :orchestration, value: { app_name: app_name, app_action: app_action, status: false } }
    @action_failed = true
    @actions_performed.push(activity_data)
    push_failure_to_central(app_id, app_name, app_action, node, evaluate_on, message)
  end

  def log_disabled_apps(config_name, app_action, node, evaluate_on)
    app_name = @mkp_app_config['display_name']
    app_id = @mkp_app_config['app_id']
    message = "#{app_name} has been disabled. Please enable the app to continue using this action."
    activity_data = { name: :orchestration, value: { app_name: app_name, app_action: app_action, status: false } }
    @action_failed = true
    @actions_performed.push(activity_data)
    push_failure_to_central(app_id, app_name, app_action, node, evaluate_on, message)
  end

  def log_limit_breach(app_action, node, evaluate_on)
    app_name = @mkp_app_config['display_name']
    app_id = @mkp_app_config['app_id']
    message = "You have exhausted your Orchestration transactions. <a href='https://#{Account.current.host}/subscription' id='orch-link' target='_blank'>Click here</a> to add more transactions"
    activity_data = { name: :orchestration, value: { app_name: app_name, app_action: app_action, status: false } }
    @action_failed = true
    @actions_performed.push(activity_data)
    push_failure_to_central(app_id, app_name, app_action, node, evaluate_on, message)
  end

  def log_config_deleted(config_name, app_action, node, evaluate_on)
    app_name = @mkp_app_config['display_name']
    app_id = @mkp_app_config['app_id']
    message = "The config #{config_name} for #{app_name} is not available."
    activity_data = { name: :orchestration, value: { app_name: app_name, app_action: app_action, status: false } }
    @action_failed = true
    @actions_performed.push(activity_data)
    push_failure_to_central(app_id, app_name, app_action, node, evaluate_on, message)
  end

  def log_osr_deleted(osr_name, app_action, node, evaluate_on)
    app_name = @mkp_app_config['display_name']
    app_id = @mkp_app_config['app_id']
    message = "The Orchestration Server #{osr_name} for #{app_name} is not available."
    activity_data = { name: :orchestration, value: { app_name: app_name, app_action: app_action, status: false } }
    @action_failed = true
    @actions_performed.push(activity_data)
    push_failure_to_central(app_id, app_name, app_action, node, evaluate_on, message)
  end

  def log_missing_required_input(required_inputs, app_action, node, evaluate_on)
    app_name = @mkp_app_config['display_name']
    app_id = @mkp_app_config['app_id']
    message = "Required inputs missing - #{required_inputs.join(', ')}"
    activity_data = { name: :orchestration, value: { app_name: app_name, app_action: app_action, status: false } }
    @action_failed = true
    @actions_performed.push(activity_data)
    push_failure_to_central(app_id, app_name, app_action, node, evaluate_on, message, 412)
  end

  def get_credentials(config_name)
    return if @mkp_app_config['credentials'].blank?
    credentials_id = @mkp_app_config['credentials'].detect { |conf| conf[:name].eql?(config_name) }&.dig(:value)
    return if credentials_id.nil?
    credential = Account.current.itil_credentials.active_credentials.find_by(id: credentials_id)
    return if credential.blank? || credential.credential_type.eql?(Itil::CredentialsConstants::INVERT_TYPES['No Auth'])
    get_auth_details(credential)
  end

  def get_config(config_name)
    config = @mkp_app_config['configs'].find { |conf| conf[:name].eql?(config_name) }
    return unless config
    config_data = config[:config_data]
    config_data[:freshservice_domain] = Account.current.full_domain if Account.current.itam_orchestration_domain_name_check?
    config_data
  end
end
