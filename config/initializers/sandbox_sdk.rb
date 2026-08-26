# frozen_string_literal: true
module SandboxApiRequestWrapper
  include ::SandboxSdk::Constants

  SANDBOX_WRAPPER_CONFIGURATIONS = {
    instance_config: {
      controller: 'InstanceManagement::InternalInstanceConfigController',
      action: 'instance_config'
    },
    instance_dependency_config: {
      controller: 'InstanceManagement::InternalInstanceConfigController',
      action: 'instance_config_dependency'
    },
    instance_config_bulk: {
      controller: 'InstanceManagement::InternalInstanceConfigController',
      action: 'bulk_instance_config'
    },
    instance_dependency_config_bulk: {
      controller: 'InstanceManagement::InternalInstanceConfigController',
      action: 'bulk_instance_config_dependency'
    },
    instance_export_complete: {
      controller: 'InstanceManagement::InternalInstanceConfigController',
      action: 'export_complete'
    }
  }.freeze

  def invoke_internal_action(config_type, request_params)
    config_type = config_type.to_sym
    endpoint_meta = SANDBOX_WRAPPER_CONFIGURATIONS[config_type]
    controller_class = Object.const_get(endpoint_meta[:controller])
    controller = controller_class.new

    request = ActionDispatch::Request.new({
                                            'REQUEST_METHOD' => IMC_API_CONFIGURATIONS[config_type][:method].to_s.upcase,  # "POST"
                                            'CONTENT_TYPE'   => 'application/json',
                                            'rack.input' => StringIO.new(request_params.to_json),
                                            'action_dispatch.request.request_parameters' => request_params,
                                            'HTTP_INTERNAL_CALL' => 'true'
                                          })

    response = ActionDispatch::Response.new
    controller.dispatch(endpoint_meta[:action], request, response)

    # Parse JSON response if applicable
    JSON.parse(response.body)
  rescue => exception
    error_message = "Error invoking api request directly: #{config_type} :: #{endpoint_meta} :: #{request_params}"
    Rails.logger.error "#{error_message} :: #{exception.message} :: #{exception.backtrace}"
    { code: 400, body: exception.message }
  end

  def send_request(config_type, payload)
    Rails.logger.info('Request getting invoked directly')
    invoke_internal_action(config_type, payload)
  end
end

Rails.application.config.after_initialize do
  InstanceConfiguration::PublishWorker.prepend(SandboxApiRequestWrapper)
  SandboxSdk::SandboxCloneJob.prepend(SandboxApiRequestWrapper)
end
