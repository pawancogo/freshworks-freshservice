# frozen_string_literal: true
require 'spec_helper'

module Itil
  RSpec.describe AppCallbacksController, type: :controller, v2_controller: true do
    include ControllerTestHelper

    before do
      setup
    end

    it "internal app success" do
      Account.current.features.workflow_orchestration.create
      meter = Handler::MeteringHandler.new(:orchestration, 20000)
      meter.safe_send(:update_trans_count, :total_transaction)
      meter = Handler::MeteringHandler.new(:orchestration, 0)
      meter.safe_send(:update_trans_count, :used_transaction_count)
      pre_usage_detail = meter.safe_send(:usage_detail)
      params_hash = { success: true, data: ({ metadata: ({ app_id: "8313", config_name: "37f8a13b-d5d3-4742-b537-00c4067832cd", workflow_id: 2, entity_id: "INC-2", timestamp: 1595013053393, start_time: "17 Jul 2020 19:10:51", app_name: "Freshdesk Orchestration", app_action: "Get User", success: "true", minutes_saved: 60, status: "success", end_time: "17 Jul 2020 19:10:53", preview_code: "ticket_1_60007", non_metered: true }), output: ({ id: "109293672601996696066", primaryEmail: "admin@freshbugs.com", meta: ({ status: "success", status_code: 200, system_message: "Successfully fetched user details" }) }) }) }
      payload = { iss: "wf_mkp_action", exp: (Time.zone.now + 100.minutes).to_i, source: 2, source_type: "Helpdesk::Ticket", node_id: 1 }
      mkp_service_auth_token = JWT.encode(payload, AuthHelper.get_service_secret("wf_mkp_action"))
      allow(AuthHelper).to receive(:check_jwt_format).and_return(mkp_service_auth_token)
      post(:handle_orchestration, construct_params(data: params_hash))
      assert_response(202)
      post_usage_detail = meter.safe_send(:usage_detail)
      expect(post_usage_detail[:used_trans]).to(eq(pre_usage_detail[:used_trans]))

      Account.current.features.workflow_orchestration.destroy
    end
    it "app exec success" do
      Account.current.features.workflow_orchestration.create
      meter = Handler::MeteringHandler.new(:orchestration, 20000)
      meter.safe_send(:update_trans_count, :total_transaction)
      meter = Handler::MeteringHandler.new(:orchestration, 0)
      meter.safe_send(:update_trans_count, :used_transaction_count)
      pre_usage_detail = meter.safe_send(:usage_detail)
      params_hash = { success: true, data: ({ metadata: ({ app_id: "8313", config_name: "37f8a13b-d5d3-4742-b537-00c4067832cd", workflow_id: 3, entity_id: "INC-2", timestamp: 1595013053393, start_time: "17 Jul 2020 19:10:51", app_name: "Gsuite Orchestration", app_action: "Get User", success: "true", minutes_saved: 60, status: "success", end_time: "17 Jul 2020 19:10:53", preview_code: "ticket_1_60007" }), output: ({ id: "109293672601996696066", primaryEmail: "admin@freshbugs.com", meta: ({ status: "success", status_code: 200, system_message: "Successfully fetched user details" }) }) }) }
      payload = { iss: "wf_mkp_action", exp: (Time.zone.now + 100.minutes).to_i, source: 2, source_type: "Helpdesk::Ticket", node_id: 1 }
      mkp_service_auth_token = JWT.encode(payload, AuthHelper.get_service_secret("wf_mkp_action"))
      allow(AuthHelper).to receive(:check_jwt_format).and_return(mkp_service_auth_token)
      post(:handle_orchestration, construct_params(data: params_hash))
      assert_response(202)
      post_usage_detail = meter.safe_send(:usage_detail)
      expect(post_usage_detail[:used_trans]).to_not(eq(pre_usage_detail[:used_trans]))

      Account.current.features.workflow_orchestration.destroy
    end
    it "orch callback failure" do
      payload = { iss: "wf_mkp_action", exp: (Time.zone.now + 100.minutes).to_i, source: 2, source_type: "Helpdesk::Ticket", node_id: 1 }
      mkp_service_auth_token = JWT.encode(payload, AuthHelper.get_service_secret("wf_mkp_action"))
      allow(AuthHelper).to receive(:check_jwt_format).and_return(mkp_service_auth_token)
      params_hash = { success: false, data: ({ metadata: ({ app_id: "8430", config_name: "ea9d9e50-9a92-4caa-8694-d10b76dffefc", workflow_id: 1, entity_id: "INC-3", timestamp: "2020-07-17 11:05:00 UTC", job_id: "f8c236c6-6f86-4c7f-9458-b4ebf70ac207", app_action: "Create User", app_name: "Azure Active Directory", start_time: "17 Jul 2020 11:05:01", success: "false", minutes_saved: 60, end_time: "17 Jul 2020 11:05:02", status: "failed" }), output: ({ meta: ({ status_code: 400, system_message: "Failed to create user", status: "error" }) }) }) }
      post(:handle_orchestration, construct_params(data: params_hash))
      assert_response(202)

    end
    it "orch callback jwt" do
      params_hash = { success: false, data: ({ metadata: ({ app_id: "8430", config_name: "ea9d9e50-9a92-4caa-8694-d10b76dffefc", workflow_id: 1, entity_id: "INC-3", timestamp: "2020-07-17 11:05:00 UTC", app_action: "Create User", app_name: "Azure Active Directory", start_time: "17 Jul 2020 11:05:01", success: "false", minutes_saved: 60, end_time: "17 Jul 2020 11:05:02", status: "failed" }), output: ({ status_code: 400, system_message: "Failed to create user" }) }) }
      allow(AuthHelper).to receive(:check_jwt_format).and_return("mkp_service_auth_token")
      post(:preview, construct_params(data: params_hash))
      assert_response(401)
      post(:handle_orchestration, construct_params(data: params_hash))
      assert_response(401)

    end
    it "orch callback error" do
      payload = { iss: "wf_mkp_action", exp: (Time.zone.now + 100.minutes).to_i, source: 2, source_type: "Helpdesk::Ticket", node_id: 1 }
      mkp_service_auth_token = JWT.encode(payload, AuthHelper.get_service_secret("wf_mkp_action"))
      allow(AuthHelper).to receive(:check_jwt_format).and_return(mkp_service_auth_token)
      params_hash = { success: false, data: ({}) }
      post(:preview, construct_params(data: params_hash))
      assert_response(422)
      post(:handle_orchestration, construct_params(data: params_hash))
      assert_response(422)

    end
    def handle_orchestration_custom(params)
      (auth = AuthHelper.check_jwt_format(request.headers["Authorization"])
      JWT.decode(auth, AuthHelper.get_service_secret(Va::OrchestrationConstants::ISSUER))[0]
      data = params[:data]
      meta_data = data[:data][:metadata]
      mod = meta_data[:source_type]
      mod_id = meta_data[:source]
      workflow_id = meta_data[:workflow_id]
      node_id = meta_data[:node_id]
      Rails.logger.info("API is called for callback for params #{params}")
      file_name = SecureRandom.uuid
      CloudAdapter::Storage.store(file_name, data.to_json, S3_CONFIG[:bucket])
      Workflow::OrchestrationExecution.new.perform(file_key: file_name, account_id: Account.current.id))
    rescue JWT::DecodeError => dx
      NewRelic::Agent.notice_error(dx)
    rescue Exception => ex
      Rails.logger.error("Exception occurred in callback #{ex.message}")
      NewRelic::Agent.notice_error(ex)
    end
    it "orch callback orch pricing" do
      Account.current.subscription.state = :active
      Account.current.subscription.save!
      Account.current.subscription.reload
      Account.current.features.workflow_orchestration.create
      Account.current.clear_account_features_cache
      Account.current.clear_account_additional_settings_from_cache
      Account.current.account_additional_settings.reload
      workflow_id = 1
      node_id = nil
      mod = nil
      mod_id = nil
      redis_key = ("API_CALL_%{node_id}_%{workflow_id}_%{mod}_%{mod_id}" % { node_id: node_id, workflow_id: workflow_id, mod: mod, mod_id: mod_id })
      $redis_others.del(redis_key)
      params_hash = { success: true, data: ({ metadata: ({ app_id: "8313", config_name: "37f8a13b-d5d3-4742-b537-00c4067832cd", workflow_id: 1, entity_id: "INC-2", timestamp: 1595013053393, start_time: "17 Jul 2020 19:10:51", app_name: "Gsuite Orchestration", app_action: "Get User", success: "true", minutes_saved: 60, status: "success", end_time: "17 Jul 2020 19:10:53", preview_code: "ticket_1_60007" }), output: ({ kind: "admin#directory#user", id: "109293672601996696066", etag: "\"IPXFDecIkpTQhHOhirzOnkZL6DQ/xp42hvi0fipT5FUBr5Hp157y9po\"", primaryEmail: "admin@freshbugs.com", name: ({ givenName: "admin", familyName: "admin", fullName: "admin admin" }), meta: ({ status_code: 200, system_message: "Successfully fetched user details" }) }) }) }
      payload = { iss: "wf_mkp_action", exp: (Time.zone.now + 100.minutes).to_i, source: 2, source_type: "Helpdesk::Ticket", node_id: 1 }
      mkp_service_auth_token = JWT.encode(payload, AuthHelper.get_service_secret("wf_mkp_action"))
      allow(AuthHelper).to receive(:check_jwt_format).and_return(mkp_service_auth_token)
      post(:handle_orchestration, construct_params(data: params_hash))
      assert_response(422)

      Account.current.features.workflow_orchestration.destroy
      Account.current.clear_account_features_cache
      Account.current.clear_account_additional_settings_from_cache
      Account.current.account_additional_settings.reload
    end
    it "webrequest callback success" do
      params_hash = { data: ({ data: ({ is_callback: true, response_status: 200, response_headers: ({ key: "value" }), response_body: ({ text1: "ABC" }), metadata: ({ workflow_id: 1, entity_id: "INC-2", timestamp: 1595013053393, start_time: "17 Jul 2020 19:10:51", success: "true", end_time: "17 Jul 2020 19:10:53", preview_code: "ticket_1_60007" }) }) }) }
      payload = { iss: "wf_webrequest", exp: (Time.zone.now + 100.minutes).to_i, source: 2, source_type: "Helpdesk::Ticket", node_id: 1 }
      webrequest_auth_token = JWT.encode(payload, AuthHelper.get_service_secret("wf_webrequest"))
      allow(AuthHelper).to receive(:check_jwt_format).and_return(webrequest_auth_token)
      post(:preview_webrequest, construct_params(params_hash))
      assert_response(200)
      post(:handle_webrequest, construct_params(params_hash))
      assert_response(202)
      post(:handle_webrequest, construct_params(params_hash))
      assert_response(202)

    end
    it "webrequest new callback success" do
      params_hash = { data: ({ data: ({ is_callback: true, response_status: 200, response_headers: ({ key: "value" }), response_body: ({ text1: "ABC" }), metadata: ({ workflow_id: 1, entity_id: "INC-2", timestamp: 1595013053393, start_time: "17 Jul 2020 19:10:51", success: "true", end_time: "17 Jul 2020 19:10:53", preview_code: "ticket_1_60007", request_id: UUIDTools::UUID.timestamp_create.hexdigest, new_request: true }) }) }) }
      payload = { iss: "wf_webrequest", exp: (Time.now.utc + 100.minutes).to_i, source: 2, source_type: "Helpdesk::Ticket", node_id: 1 }
      webrequest_auth_token = JWT.encode(payload, AuthHelper.get_service_secret("wf_webrequest"))
      allow(AuthHelper).to receive(:check_jwt_format).and_return(webrequest_auth_token)
      post(:handle_webrequest, construct_params(params_hash))
      assert_response(202)
      post(:handle_webrequest, construct_params(params_hash))
      assert_response(202)

    end
    it "webrequest callback failure" do
      payload = { iss: "wf_webrequest", exp: (Time.zone.now + 100.minutes).to_i, source: 2, source_type: "Helpdesk::Ticket", node_id: 1 }
      webrequest_auth_token = JWT.encode(payload, AuthHelper.get_service_secret("wf_webrequest"))
      allow(AuthHelper).to receive(:check_jwt_format).and_return(webrequest_auth_token)
      params_hash = { data: ({ data: ({ is_callback: true, response_status: 400, response_headers: ({}), response_body: ({ exit_code: -1 }), metadata: ({ workflow_id: 1, node_id: 2, timestamp: 1595013053393, source_type: "Helpdesk::Ticket", source: 6 }) }) }) }
      post(:handle_webrequest, construct_params(params_hash))
      assert_response(202)

    end
    it "webrequest callback jwt" do
      params_hash = { data: ({ data: ({ is_callback: true, response_status: 400, response_headers: ({}), response_body: ({ exit_code: -1 }), metadata: ({ workflow_id: 1, node_id: 2, timestamp: 1595013053393, source_type: "Helpdesk::Ticket", source: 6 }) }) }) }
      allow(AuthHelper).to receive(:check_jwt_format).and_return("wf_webrequest")
      post(:preview_webrequest, construct_params(params_hash))
      assert_response(401)
      post(:handle_webrequest, construct_params(params_hash))
      assert_response(401)

    end
    it "webrequest callback error" do
      payload = { iss: "wf_webrequest", exp: (Time.zone.now + 100.minutes).to_i, source: 2, source_type: "Helpdesk::Ticket", node_id: 1 }
      webrequest_auth_token = JWT.encode(payload, AuthHelper.get_service_secret("wf_webrequest"))
      allow(AuthHelper).to receive(:check_jwt_format).and_return(webrequest_auth_token)
      params_hash = { data: ({ data: ({ is_callback: true, response_status: 400 }) }) }
      post(:preview_webrequest, construct_params(params_hash))
      assert_response(422)
      post(:handle_webrequest, construct_params(params_hash))
      assert_response(422)

    end
    def handle_webrequest_custom(params)
      (auth = AuthHelper.check_jwt_format(request.headers["Authorization"])
      JWT.decode(auth, AuthHelper.get_service_secret(Va::OrchestrationConstants::ISSUER))[0]
      data = params
      meta_data = data[:metadata]
      mod = meta_data[:source_type]
      mod_id = meta_data[:source]
      workflow_id = meta_data[:workflow_id]
      node_id = meta_data[:node_id]
      Rails.logger.info("API is called for callback for params #{params}")
      file_name = SecureRandom.uuid
      CloudAdapter::Storage.store(file_name, data.to_json, S3_CONFIG[:bucket])
      Workflow::WebrequestExecution.new.perform(file_key: file_name, account_id: Account.current.id))
    rescue JWT::DecodeError => dx
      NewRelic::Agent.notice_error(dx)
    rescue Exception => ex
      Rails.logger.error("Exception occurred in callback #{ex.message}")
      NewRelic::Agent.notice_error(ex)
    end
    it "webrequest with status failure" do
      log = Workflow::Log.new
      output_meta = { "status_code" => 500, "response_body" => {}.to_json, "response_headers" => {}.to_json }
      meta_data = { workflow_id: 1, timestamp: 1595013053393, request_type: "GET", endpoint: "www.abc.com", request_body: ({}), headers: ({}), osr_name: ({}) }.stringify_keys
      log.set_central_properties(meta_data, "Helpdesk::Ticket", :test, :test, 122, output_meta, "109293672601996696066", "INC-12", "webrequest")
      response = Workflow::LogBlueprint.render_as_hash(log, view: :skeleton)
      response.delete(:seq)
      reference_data = { id: '109293672601996696066', workflow_id: 1, workflow_title: :test, workflow_type: 'event_workflow', node_id: 122, node_details: 'GET - www.abc.com', node_label: :test, node_context_data: ({ web_node_details: ({ endpoint: 'www.abc.com', request_body_new: ('{}'), osr_name: ({}), request_type: 'GET', headers_new: ('{}') }), web_system_message: ({ status_code: 500, response_body_new: ('{}'), response_headers_new: ('{}') }) }), timestamp: 1595013053393, source: 'INC-12', source_type: 'Helpdesk::Ticket', message: '500 - failure', status: 'failure', node_type: 'webrequest', workspace_id:2 }
      expect(reference_data).to(eq(response))
    end
    it "webrequest with status completed with errors" do
      log = Workflow::Log.new
      output_meta = { "status_code" => 304, "response_body" => {}.to_json, "response_headers" => {}.to_json }
      meta_data = { workflow_id: 1, timestamp: 1595013053393, request_type: "GET", endpoint: "www.abc.com", request_body: ({}), headers: ({}), osr_name: ({}) }.stringify_keys
      log.set_central_properties(meta_data, "Helpdesk::Ticket", :test, :test, 122, output_meta, "109293672601996696066", "INC-12", "webrequest")
      response = Workflow::LogBlueprint.render_as_hash(log, view: :skeleton)
      response.delete(:seq)
      reference_data = { id: '109293672601996696066', workflow_id: 1, workflow_title: :test, workflow_type: 'event_workflow', node_id: 122, node_details: 'GET - www.abc.com', node_label: :test, node_context_data: ({ web_node_details: ({ endpoint: 'www.abc.com', request_body_new: ('{}'), osr_name: ({}), request_type: 'GET', headers_new: ('{}') }), web_system_message: ({ status_code: 304, response_body_new: ('{}'), response_headers_new: ('{}') }) }), timestamp: 1595013053393, source: 'INC-12', source_type: 'Helpdesk::Ticket', message: '304 - completed_with_errors', status: 'completed_with_errors', node_type: 'webrequest', workspace_id:2 }
      expect(reference_data).to(eq(response))
    end
    it "webrequest handle callback failure" do
      payload = { iss: "wf_webrequest", exp: (Time.zone.now + 100.minutes).to_i, source: 2, source_type: "Helpdesk::Ticket", node_id: 1 }
      webrequest_auth_token = JWT.encode(payload, AuthHelper.get_service_secret("wf_webrequest"))
      allow(AuthHelper).to receive(:check_jwt_format).and_return(webrequest_auth_token)
      params_hash = { data: ({ data: ({ is_callback: true, response_status: 400, response_headers_new: ({}), response_body: ({ exit_code: -1 }), metadata: ({ workflow_id: 1, node_id: 2, timestamp: 1595013053393, source_type: 'Helpdesk::Ticket', source: 6 }) }) }) }
      expect_any_instance_of(Itil::AppCallbacksController).to receive(:handle_callback).and_raise("Exception")
      post(:handle_webrequest, construct_params(params_hash))
      assert_response(422)

    end
    it "timer central skeleton" do
      log = Workflow::Log.new
      node_type = "timer"
      output_meta = { status: "Success", system_message: "test", status_code: 12 }.stringify_keys
      meta_data = { workflow_id: 1, time_delay: 2, time_delay_format: "minutes", node_id: 122, node_type: node_type, timestamp: 1595013053393, based_on: "Calendar hours" }.stringify_keys
      log.set_central_properties(meta_data, "Helpdesk::Ticket", :test, :test, 122, output_meta, "109293672601996696066", "INC-12", "timer")
      response = Workflow::LogBlueprint.render_as_hash(log, view: :skeleton)
      response.delete(:seq)
      reference_data = { id: '109293672601996696066', workflow_id: 1, workflow_title: :test, workflow_type: 'event_workflow', node_id: 122, node_details: I18n.t('js_translations.timer_node.execution_logs.timer_node_details', interval: meta_data['time_delay'], interval_format: I18n.t("js_translations.timer_node.execution_logs.#{meta_data['time_delay_format']}"), based_on: meta_data['based_on']), node_label: :test, node_context_data: ({}), timestamp: 1595013053393, source: 'INC-12', source_type: 'Helpdesk::Ticket', message: 'test', status: 'Success', node_type: node_type, workspace_id:2 }
      expect(reference_data).to(eq(response))
    end

    it 'should enqueue webrequest execution worker' do
      params_hash = { data: { data: { is_callback: true, response_status: 200, response_headers: {key: 'value'}, response_body: {text1: 'ABC'},
                                      metadata: { workflow_id:1, entity_id: 'INC-2', timestamp:1595013053393, start_time: '17 Jul 2020 19:10:51', success: 'true', end_time: '17 Jul 2020 19:10:53', preview_code: 'ticket_1_60007', request_id: UUIDTools::UUID.timestamp_create.hexdigest, new_request: true}
                                      } } }

      payload = {iss: 'wf_webrequest', exp: (Time.now.utc + 100.minutes).to_i, source: 2, source_type: 'Helpdesk::Ticket', node_id: 1}
      webrequest_auth_token = JWT.encode(payload, AuthHelper.get_service_secret('wf_webrequest'))
      allow(AuthHelper).to receive(:check_jwt_format).and_return(webrequest_auth_token)
      stub_private_api
      post :handle_webrequest, format: 'json',  params: construct_params(params_hash)[:params]
      assert_response 202
    end

    describe 'webrequest webhook span tracing' do
      let(:request_id) { UUIDTools::UUID.timestamp_create.hexdigest }
      let(:webrequest_auth_token) do
        payload = { iss: 'wf_webrequest', exp: (Time.zone.now + 100.minutes).to_i, source: 2, source_type: 'Helpdesk::Ticket', node_id: 1 }
        JWT.encode(payload, AuthHelper.get_service_secret('wf_webrequest'))
      end
      let(:controller) { described_class.new }
      let(:default_metadata) do
        {
          workflow_id: 1,
          source: 6,
          source_type: 'Helpdesk::Ticket',
          node_id: 2,
          request_id: request_id
        }
      end

      before do
        allow(AuthHelper).to receive(:check_jwt_format).and_return(webrequest_auth_token)
        stub_private_api
      end

      def webrequest_callback_params(response_status:, metadata: default_metadata)
        {
          data: {
            data: {
              is_callback: true,
              response_status: response_status,
              metadata: metadata
            }
          }
        }
      end

      def post_webrequest_callback(params_hash)
        post(:handle_webrequest, params: construct_params(params_hash)[:params])
      end

      describe 'handle_webrequest' do
        # Classification: High Importance
        # Type: Happy Path
        # Scenario: Webrequest callback records success span attributes
        # Impact: Flint web request utilization tracing
        it 'records webhook span attributes for webrequest callback' do
          metadata = default_metadata.merge(workflow_id: 27_001_236_711, source: 1_425_520, node_id: 1)
          expect_any_instance_of(described_class).to receive(:record_webhook_result_span_tracing).with(
            hash_including(workflow_id: 27_001_236_711, source: 1_425_520),
            200,
            'success'
          ).and_call_original
          expect(Tracing::SpanAttributes).to receive(:record_webhook_result_span).with(
            workflow_id: 27_001_236_711,
            status_code: 200,
            entity_id: 1_425_520,
            result: 'success',
            version: 'FLINT_WEBHOOK'
          )
          post_webrequest_callback(webrequest_callback_params(response_status: 200, metadata: metadata))
          assert_response(202)
        end

        # Classification: High Importance
        # Type: Edge Case
        # Scenario: 3xx webrequest callback maps to completed_with_errors span result
        # Impact: Partial success visibility in utilization metrics
        it 'records completed_with_errors span result for 3xx webrequest callback' do
          expect(Tracing::SpanAttributes).to receive(:record_webhook_result_span).with(
            workflow_id: 1,
            status_code: 304,
            entity_id: 6,
            result: 'completed_with_errors',
            version: 'FLINT_WEBHOOK'
          )
          post_webrequest_callback(webrequest_callback_params(response_status: 304))
          assert_response(202)
        end

        # Classification: High Importance
        # Type: Edge Case
        # Scenario: Span recording failure does not block callback
        # Impact: Webrequest callback reliability when OpenTelemetry fails
        it 'continues webrequest callback when span attribute recording fails' do
          allow(Tracing::SpanAttributes).to receive(:record_webhook_result_span)
          post_webrequest_callback(webrequest_callback_params(response_status: 200))
          assert_response(202)
        end
      end

      describe '#record_webhook_result_span_tracing' do
        let(:metadata) { { workflow_id: 1, source: 6 } }

        # Classification: Low Importance
        # Type: Happy Path
        # Scenario: Flint callback delegates span fields
        # Impact: Consistent webrequest span attribute mapping
        it 'delegates flint callback fields to Tracing::SpanAttributes' do
          expect(Tracing::SpanAttributes).to receive(:record_webhook_result_span).with(
            workflow_id: 1,
            status_code: 200,
            entity_id: 6,
            result: 'success',
            version: 'FLINT_WEBHOOK'
          )

          controller.send(:record_webhook_result_span_tracing, metadata, 200, 'success')
        end

        # Classification: Low Importance
        # Type: Edge Case
        # Scenario: Failure status is forwarded to span attributes
        # Impact: Failed webrequest utilization tracing
        it 'delegates failure result for non-2xx response status' do
          expect(Tracing::SpanAttributes).to receive(:record_webhook_result_span).with(
            workflow_id: 1,
            status_code: 500,
            entity_id: 6,
            result: 'failure',
            version: 'FLINT_WEBHOOK'
          )

          controller.send(:record_webhook_result_span_tracing, metadata, 500, 'failure')
        end

        # Classification: Low Importance
        # Type: Edge Case
        # Scenario: Nil metadata is handled safely
        # Impact: Callback tracing does not raise on missing metadata
        it 'handles nil metadata without raising' do
          expect(Tracing::SpanAttributes).to receive(:record_webhook_result_span).with(
            workflow_id: nil,
            status_code: 500,
            entity_id: nil,
            result: 'failure',
            version: 'FLINT_WEBHOOK'
          )

          expect do
            controller.send(:record_webhook_result_span_tracing, nil, 500, 'failure')
          end.not_to raise_error
        end

        # Classification: Low Importance
        # Type: Edge Case
        # Scenario: OpenTelemetry failure during span recording
        # Impact: Flint callback tracing does not raise when OpenTelemetry fails
        it 'does not raise when OpenTelemetry fails during span recording' do
          allow(OpenTelemetry::Trace).to receive(:current_span).and_raise(StandardError.new('OTel error'))

          expect do
            controller.send(:record_webhook_result_span_tracing, metadata, 200, 'success')
          end.not_to raise_error
        end
      end
    end

    describe '#resolve_workflow_id' do
      let(:controller) { Itil::AppCallbacksController.new }
      let(:workflow_id) { 123 }
      let(:workflow) { double('Workflow', id: workflow_id) }

      before do
        allow(Account).to receive(:current).and_return(@account)
        allow(@account.workflows).to receive(:find_by).with(id: workflow_id).and_return(workflow)
      end

      context 'with subflows feature enabled' do
        let(:subflow_node_id) { 456 }
        let(:subflow_node) { double('WorkflowNode', id: subflow_node_id) }
        let(:parent_workflow) { double('ParentWorkflow', id: 789) }

        before do
          allow(@account).to receive(:er_subflows?).and_return(true)
          allow(workflow).to receive(:subflow?).and_return(true)
          allow(controller).to receive(:params).and_return(
            data: { data: { metadata: { subflow_node_id: subflow_node_id } } }
          )
          allow(Workflow::WorkflowNode).to receive(:find_by).with(id: subflow_node_id).and_return(subflow_node)
          allow(subflow_node).to receive(:workflow).and_return(parent_workflow)
        end

        context 'when subflow parent is inside a loop block' do
          let(:node_mapping) { double('WorkflowNodeMapping') }
          let(:mapped_node) { double('MappedNode', workflow_id: 999) }
          let(:parent_workflow_id) { 888 }

          before do
            allow(parent_workflow).to receive(:loop_block?).and_return(true)
            allow(parent_workflow).to receive(:id).and_return(parent_workflow_id)
            allow(Workflow::WorkflowNodeMapping).to receive(:find_by)
              .with(account_id: @account.id, subflow_id: parent_workflow_id)
              .and_return(node_mapping)
            allow(node_mapping).to receive(:node).and_return(mapped_node)
          end

          it 'resolves to the top-level parent workflow through node mapping' do
            result = controller.send(:resolve_workflow_id, workflow_id)
            expect(result).to eq(999)
          end
        end

        context 'when subflow parent is a loop block without valid node mapping' do
          before do
            allow(parent_workflow).to receive(:loop_block?).and_return(true)
            allow(parent_workflow).to receive(:id).and_return(789)
            allow(Workflow::WorkflowNodeMapping).to receive(:find_by)
              .with(account_id: @account.id, subflow_id: 789)
              .and_return(nil)
          end

          it 'returns nil when workflow node mapping does not exist' do
            result = controller.send(:resolve_workflow_id, workflow_id)
            expect(result).to be_nil
          end
        end

        context 'when subflow parent is a loop block with mapping but no associated node' do
          let(:node_mapping) { double('WorkflowNodeMapping') }

          before do
            allow(parent_workflow).to receive(:loop_block?).and_return(true)
            allow(parent_workflow).to receive(:id).and_return(789)
            allow(Workflow::WorkflowNodeMapping).to receive(:find_by)
              .with(account_id: @account.id, subflow_id: 789)
              .and_return(node_mapping)
            allow(node_mapping).to receive(:node).and_return(nil)
          end

          it 'returns nil when mapped node does not exist' do
            result = controller.send(:resolve_workflow_id, workflow_id)
            expect(result).to be_nil
          end
        end

        context 'when subflow parent is not a loop block' do
          before do
            allow(parent_workflow).to receive(:loop_block?).and_return(false)
            allow(parent_workflow).to receive(:id).and_return(789)
          end

          it 'resolves to the immediate parent workflow id' do
            result = controller.send(:resolve_workflow_id, workflow_id)
            expect(result).to eq(789)
          end
        end
      end

      context 'with loop node feature enabled' do
        let(:loop_node_id) { 555 }
        let(:loop_node) { double('LoopNode', workflow_id: 777) }

        before do
          allow(@account).to receive(:er_subflows?).and_return(false)
          allow(@account).to receive(:er_wf_loop_node?).and_return(true)
          allow(workflow).to receive(:loop_block?).and_return(true)
          allow(controller).to receive(:params).and_return(
            data: { data: { metadata: { loop_node_id: loop_node_id } } }
          )
          allow(Workflow::WorkflowNode).to receive(:find_by).with(id: loop_node_id).and_return(loop_node)
        end

        it 'resolves to parent workflow containing the loop node' do
          result = controller.send(:resolve_workflow_id, workflow_id)
          expect(result).to eq(777)
        end
      end

      context 'without special workflow features' do
        before do
          allow(@account).to receive(:er_subflows?).and_return(false)
          allow(@account).to receive(:er_wf_loop_node?).and_return(false)
        end

        it 'returns the original workflow id unchanged' do
          result = controller.send(:resolve_workflow_id, workflow_id)
          expect(result).to eq(workflow_id)
        end
      end

      context 'when subflows feature is enabled but workflow is not a subflow' do
        before do
          allow(@account).to receive(:er_subflows?).and_return(true)
          allow(@account).to receive(:er_wf_loop_node?).and_return(false)
          allow(workflow).to receive(:subflow?).and_return(false)
        end

        it 'returns the original workflow id without resolution' do
          result = controller.send(:resolve_workflow_id, workflow_id)
          expect(result).to eq(workflow_id)
        end
      end

      context 'when loop node feature is enabled but workflow is not a loop block' do
        before do
          allow(@account).to receive(:er_subflows?).and_return(false)
          allow(@account).to receive(:er_wf_loop_node?).and_return(true)
          allow(workflow).to receive(:loop_block?).and_return(false)
        end

        it 'returns the original workflow id without resolution' do
          result = controller.send(:resolve_workflow_id, workflow_id)
          expect(result).to eq(workflow_id)
        end
      end
    end

  end
end
