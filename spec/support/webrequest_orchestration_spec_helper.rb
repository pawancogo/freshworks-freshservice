# frozen_string_literal: true

module WebrequestOrchestrationSpecHelper
  def mock_webrequest_http_success(status_code = 202)
    mock_initial_response = double('HTTP::Response')
    allow(mock_initial_response).to receive(:code).and_return(status_code)  # Accepted
    allow(mock_initial_response).to receive(:status).and_return(double('Status', code: status_code, success?: true))
    allow(mock_initial_response).to receive(:body).and_return(double('Body', to_s: '{"status":"processing","request_id":"req-123"}'))
    allow(mock_initial_response).to receive(:headers).and_return({ 'Content-Type' => 'application/json' })

    stub_client = double('StubClient')
    allow(stub_client).to receive(:post).and_return(double('Response', resp: mock_initial_response, status: status_code))
    allow_any_instance_of(Workflow::OsrCommonMethods).to receive(:consumer_request_call).and_return(stub_client)
  end

  def mock_timeout
    stub_client = double('StubClient')
    allow(stub_client).to receive(:post).and_raise(Faraday::ConnectionFailed.new('Failed to open TCP connection'))
    allow_any_instance_of(Workflow::OsrCommonMethods).to receive(:consumer_request_call).and_return(stub_client)
  end

  def setup_metering_limit_exceeded
    allow_any_instance_of(Metering::Helper).to receive(:metering_method).and_return(false)
  end

  def setup_metering_allowed
    allow_any_instance_of(Metering::Helper).to receive(:metering_method).and_return(true)
  end

  def setup_common_webrequest_mocks
    setup_metering_allowed
  end

  def build_webrequest_callback_data(workflow_id:, node_id:, wf_process_id:, wf_jid:, next_event_id:,
                                     source:, success: true, response_body: nil, response_headers: nil, status_code: nil)
    default_body = if success
      { success: true, processed: true, external_ref: "EXT-#{SecureRandom.hex(3).upcase}" }
    else
      { error: 'External service error', code: 'ERR_500' }
    end

    default_headers = { 'Content-Type' => 'application/json', 'X-Request-ID' => SecureRandom.uuid }
    default_status = success ? 200 : 500

    {
      data: {
        response_body: response_body || default_body,
        response_headers: response_headers || default_headers,
        response_status: status_code || default_status,
        metadata: {
          source_type: 'Helpdesk::Ticket',
          source: source,
          workflow_id: workflow_id,
          node_id: node_id,
          request_id: SecureRandom.uuid,
          next_event_id: next_event_id,
          observer_doer_id: @performer.id,
          observer_type: 'event_workflows',
          wf_process_id: wf_process_id,
          wf_jid: wf_jid,
          ev_jid: SecureRandom.uuid,
          wf_path: 'test_webrequest',
          exec_wf_count: 1,
          event_context_request: true
        }
      }
    }.tap { |h| h[:exec_type] = :webrequest }
  end

  def capture_workflow_context_ids
    {
      wf_jid: Current.wf_jid,
      wf_process_id: Current.wf_process_id,
      wf_event_trigger_ids: Current.wf_event_trigger_ids
    }
  end

  def assert_workflow_paused(ticket, hidden_event_id)
    expect(ticket.blocked?).to eq(hidden_event_id)
  end

  def assert_ticket_attribute_changed(ticket, attribute, expected_value)
    expect(ticket.send(attribute)).to eq(expected_value)
  end

  def assert_s3_files_before_resumption(expected_types = ['event_context'])
    s3_files = $s3_buckets.dig(S3_CONFIG[:bucket])&.keys || []
    context_files = s3_files.select { |key| key.include?('workflow_data/') || key.include?('event_context/') }

    expected_types.each do |type|
      matching_files = context_files.select { |key| key.include?(type) }
      expect(matching_files.size).to be >= 1, "Expected at least 1 #{type} file in S3"
    end
  end

  def mock_orchestration_apps(apps = [:gsuite, :slack])
    installed_apps = {}

    apps.each do |app|
      case app
      when :gsuite
        installed_apps['gsuite_-_orch'] = gsuite_app_config
      when :slack
        installed_apps['slack_-_orch'] = slack_app_config
      when :aws_cloud
        installed_apps['aws_cloud_discovery'] = aws_cloud_app_config
      end
    end

    allow_any_instance_of(Va::OrchestrationNode).to receive(:load_orchestration_apps).and_return({ installed_apps: installed_apps })
  end

  def gsuite_app_config
    {
      'enabled' => true,
      'app_id' => '8313',
      'version_id' => '1.0',
      'id' => 'install-gsuite-123',
      'is_on_premise' => false,
      'configs' => [
        { name: 'GSuite1', config_id: 'config-gsuite-123' },
        { name: 'GSuite2', config_id: 'config-gsuite-124' }
      ],
      'actions' => {
        'createUser' => {
          'properties' => {
            'input' => {
              'required' => []
            }
          }
        },
        'deleteUser' => {
          'properties' => {
            'input' => {
              'required' => ['user_id']
            }
          }
        }
      },
      'display_name' => 'GSuite Orchestration'
    }
  end

  def slack_app_config
    {
      'enabled' => true,
      'app_id' => '8314',
      'version_id' => '1.0',
      'id' => 'install-slack-124',
      'is_on_premise' => false,
      'configs' => [
        { name: 'Slack1', config_id: 'config-slack-123' }
      ],
      'actions' => {
        'sendMessage' => {
          'properties' => {
            'input' => {
              'required' => []
            }
          }
        },
        'postToChannel' => {
          'properties' => {
            'input' => {
              'required' => %w[channel message]
            }
          }
        }
      },
      'display_name' => 'Slack Orchestration'
    }
  end
  def aws_cloud_app_config
    {
      'enabled' => true,
      'app_id' => '8318',
      'version_id' => '1.0',
      'id' => 'install-aws-128',
      'display_name' => 'AWS Cloud Discovery',
      'configs' => [
        { name: 'demo', config_id: 'aws_demo', config_data: { name: 'demo' } }
      ],
      'actions' => {
        'startInstance' => {
          'properties' => {
            'input' => {
              'required' => []
            }
          }
        }
      },
      'locale' => {
        'texts' => {
          'display_name' => 'AWS Cloud Discovery'
        }
      }
    }
  end
  def mock_disabled_app(app_name)
    allow_any_instance_of(Va::OrchestrationNode).to receive(:load_orchestration_apps).and_return({ installed_apps: {
      app_name => {
        'enabled' => false,
        'app_id' => '8313',
        'configs' => [{ name: 'Config1' }] } } })
  end

  def mock_missing_config_app(app_name, existing_config_name)
    allow_any_instance_of(Va::OrchestrationNode).to receive(:load_orchestration_apps).and_return({ installed_apps: {
      app_name => {
        'enabled' => true,
        'app_id' => '8313',
        'configs' => [{ name: existing_config_name }] } } })
  end

  def mock_app_with_required_params(app_name, action_name, required_params)
    allow_any_instance_of(Va::OrchestrationNode).to receive(:load_orchestration_apps).and_return({ installed_apps: {
      app_name => {
        'enabled' => true,
        'app_id' => '8313',
        'configs' => [{ name: 'GSuite1' }],
        'actions' => {
          action_name => {
            'properties' => {
              'input' => {
                'required' => required_params } } } } } } })
  end

  def mock_uninstalled_app
    allow_any_instance_of(Va::OrchestrationNode).to receive(:load_orchestration_apps).and_return({ installed_apps: {} })
  end

  def mock_orchestration_http_success(status_code = 202)
    allow_any_instance_of(Va::OrchestrationNode).to receive(:generate_api_request).and_return(true)
  end

  def build_orchestration_callback_data(options = {})
    defaults = {
      app_id: '8313',
      app_name: 'GSuite Orchestration',
      app_action: 'createUser',
      config_name: 'GSuite1',
      status: 'success',
      system_message: 'Operation completed successfully',
      output_data: {},
      exec_count: 1
    }

    opts = defaults.merge(options)

    {
      data: {
        metadata: {
          app_id: opts[:app_id],
          config_name: opts[:config_name],
          workflow_id: opts[:workflow_id],
          node_id: opts[:node_id],
          source_type: opts[:source_type] || 'Helpdesk::Ticket',
          source: opts[:source],
          timestamp: opts[:timestamp] || (Time.now.utc.to_i * 1000),
          start_time: opts[:start_time] || Time.now.utc.strftime('%d %b %Y %H:%M:%S'),
          app_name: opts[:app_name],
          app_action: opts[:app_action],
          success: (opts[:status] == 'success') ? 'true' : 'false',
          minutes_saved: opts[:minutes_saved] || 5,
          status: opts[:status],
          end_time: opts[:end_time] || (Time.now.utc + 2.seconds).strftime('%d %b %Y %H:%M:%S'),
          next_event_id: opts[:next_event_id],
          observer_doer_id: opts[:observer_doer_id],
          observer_type: opts[:observer_type] || 'event_workflows',
          wf_process_id: opts[:wf_process_id],
          wf_jid: opts[:wf_jid],
          ev_jid: opts[:ev_jid] || SecureRandom.uuid,
          wf_path: opts[:wf_path] || 'test',
          exec_wf_count: opts[:exec_count],
          event_context_request: opts[:event_context_request].nil? ? true : opts[:event_context_request],
          request_id: opts[:request_id] || "orch-req-#{SecureRandom.hex(4)}"
        },
        output: build_orchestration_output(opts)
      }
    }
  end

  def build_orchestration_output(opts)
    if opts[:status] == 'success'
      {
        kind: opts[:output_kind] || 'admin#directory#user',
        id: opts[:output_id] || SecureRandom.hex(8),
        primaryEmail: opts[:output_email] || 'user@example.com',
        name: opts[:output_name] || {
          givenName: 'John',
          familyName: 'Doe',
          fullName: 'John Doe'
        },
        meta: {
          status_code: opts[:status_code],
          status: 'success',
          system_message: opts[:system_message]
        }
      }.merge(opts[:output_data] || {})
    else
      {
        meta: {
          status_code: opts[:status_code],
          status: (opts[:status] == 'failed') ? 'error' : opts[:status],
          system_message: opts[:system_message]
        }
      }.merge(opts[:output_data] || {})
    end
  end

  def assert_ticket_attribute_changed(ticket, attribute, expected_value)
    expect(ticket.send(attribute)).to eq(expected_value)
    Rails.logger.info "✅ #{attribute.to_s.capitalize} updated to #{expected_value} after resumption"
  end

  def store_and_execute_callback(callback_data, account_id, wf_trigger_ids, callback_type)
    callback_file_key = SecureRandom.uuid
    CloudAdapter::Storage.store(callback_file_key, callback_data.to_json, S3_CONFIG[:bucket])
    worker_args = {
      file_key: callback_file_key,
      account_id: account_id,
      acts_as_tenant: true,
      wf_event_trigger_ids: wf_trigger_ids,
      wf_process_id: callback_data[:data][:metadata][:wf_process_id],
      wf_jid: callback_data[:data][:metadata][:wf_jid],
      ev_jid: callback_data[:data][:metadata][:ev_jid],
      wf_path: callback_data[:data][:metadata][:wf_path],
      exec_wf_count: callback_data[:data][:metadata][:exec_wf_count]
    }

    Sidekiq::Testing.inline! do
      Current.wf_jid = worker_args[:wf_jid]
      Current.wf_process_id = worker_args[:wf_process_id]
      "Workflow::#{callback_type.capitalize}Execution".constantize.perform_async(worker_args)
    end

    callback_file_key
  end
  def setup_common_orchestration_mocks
    allow_any_instance_of(Metering::Helper).to receive(:metering_method).and_return(true)
  end

  def setup_metering_limit_exceeded_orchestration
    allow_any_instance_of(Metering::Helper).to receive(:metering_method).with(:orchestration, :permitted?).and_return(false)
  end

  def setup_deleted_osr(osr_name)
    allow_any_instance_of(Va::OrchestrationNode).to receive(:deleted_osr?).with(osr_name).and_return(true)
  end
end
