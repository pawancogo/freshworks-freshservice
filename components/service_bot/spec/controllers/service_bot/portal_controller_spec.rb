# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::PortalController, type: :controller do
  include IntegrationsHelper
  routes { ServiceBot::Engine.routes }

  before { setup }

  before_all do
    @account.reload
    @account.make_current
  end

  describe '#message' do
    let(:valid_params) do
      {
        channel_type: 'support_portal',
        message: [{
          type: 'query',
          content: { markdown_text: 'Hello, I need help' },
          channel_message_id: 'msg-123'
        }],
        context: {
          rts_channel: 'rts-channel-123'
        }
      }
    end

    let(:validator) { instance_double(ServiceBot::Validators::PortalParamsValidator) }
    let(:handler) { instance_double(IntegrationServices::Services::ServiceBot::EventHandlers::Portal::MessageReceived) }

    before do
      allow(ServiceBot::Validators::PortalParamsValidator).to receive(:new).and_return(validator)
      allow(IntegrationServices::Services::ServiceBot::EventHandlers::Portal::MessageReceived).to receive(:new).and_return(handler)
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:virtual_agent_portal_enabled?).and_return(true)
    end

    context 'when the request is valid' do
      before do
        allow(validator).to receive(:valid?).and_return(true)
        allow(handler).to receive(:call)
      end

      it 'returns 202 Accepted with success true' do
        post :message, params: valid_params, format: :json

        expect(response).to have_http_status(:accepted)
        expect(JSON.parse(response.body, symbolize_names: true)).to include(success: true)
      end

      it 'invokes the message handler' do
        post :message, params: valid_params, format: :json

        expect(handler).to have_received(:call)
      end
    end

    context 'when the request is invalid' do
      let(:validation_errors) do
        instance_double(
          Hash,
          present?: true,
          # full_messages: ['Message must be present', 'RTS channel must be present'],
          to_h: { message: 'must be present', context: 'must be present' }
        )
      end

      before do
        allow(validator).to receive(:valid?).and_return(false)
        allow(validator).to receive(:errors).and_return(validation_errors)
        allow(handler).to receive(:call)
      end

      it 'returns 400 Bad Request' do
        post :message, params: valid_params, format: :json

        expect(response).to have_http_status(:bad_request)
      end

      it 'does not invoke the handler' do
        post :message, params: valid_params, format: :json

        expect(handler).not_to have_received(:call)
      end
    end

    context 'when the virtual agent is disabled' do
      before do
        allow(@account).to receive(:virtual_agent_portal_enabled?).and_return(false)
      end

      it 'returns 403 Forbidden' do
        post :message, params: valid_params, format: :json

        expect(response).to have_http_status(:forbidden)
      end

      it 'skips validation and message handling' do
        post :message, params: valid_params, format: :json

        expect(ServiceBot::Validators::PortalParamsValidator).not_to have_received(:new)
        expect(IntegrationServices::Services::ServiceBot::EventHandlers::Portal::MessageReceived).not_to have_received(:new)
      end
    end

    describe 'dependency injection' do
      before do
        allow(validator).to receive(:valid?).and_return(true)
        allow(handler).to receive(:call)
      end

      it 'builds the validator with request params' do
        post :message, params: valid_params, format: :json

        expect(ServiceBot::Validators::PortalParamsValidator).to have_received(:new)
      end

      it 'builds the message handler with params after validation passes' do
        post :message, params: valid_params, format: :json

        expect(IntegrationServices::Services::ServiceBot::EventHandlers::Portal::MessageReceived)
          .to have_received(:new).with(params: instance_of(ActionController::Parameters))
      end
    end
  end

  describe '#experience' do
    let(:experience_params) do
      {
        action_id: 'FS_SERVICE_BOT_PORTAL_APPROVAL_APPROVE_IN_DM',
        data: {
          approvals: {
            id: 123,
            remark: 'Approved'
          }
        },
        metadata: {
          conversation_id: 'conv-123',
          trace_id: 'trace-456'
        }
      }
    end

    let(:experience_handler) { instance_double(ServiceBot::ExperienceHandler::Portal::ActionHandler) }
    let(:handler_response) do
      {
        response_code: 200,
        response_data: {
          success: true,
          actionId: 'FS_SERVICE_BOT_PORTAL_APPROVAL_APPROVE_IN_DM',
          data: {
            message: 'Approval approved successfully',
            approval_id: 123,
            action: 'approve'
          }
        }
      }
    end

    before do
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:virtual_agent_portal_enabled?).and_return(true)
      allow(ServiceBot::ExperienceHandler::Portal::ActionHandler).to receive(:new).and_return(experience_handler)
      allow(experience_handler).to receive(:call).and_return(handler_response)
    end

    it 'returns the experience handler response' do
      post :experience, params: experience_params, format: :json

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body, symbolize_names: true)).to eq(handler_response[:response_data])
    end

    it 'creates the experience handler with request params' do
      post :experience, params: experience_params, format: :json

      expect(ServiceBot::ExperienceHandler::Portal::ActionHandler)
        .to have_received(:new).with(params: instance_of(ActionController::Parameters))
    end

    it 'calls the experience handler' do
      post :experience, params: experience_params, format: :json

      expect(experience_handler).to have_received(:call)
    end

    context 'when experience handler returns different status code' do
      let(:handler_response) do
        {
          response_code: 400,
          response_data: {
            success: false,
            actionId: 'FS_SERVICE_BOT_PORTAL_APPROVAL_APPROVE_IN_DM',
            error: {
              code: 'missing_approval_id',
              message: 'Approval ID is required'
            }
          }
        }
      end

      it 'returns the correct status code' do
        post :experience, params: experience_params, format: :json

        expect(response).to have_http_status(:bad_request)
      end
    end

    context 'when virtual agent is disabled' do
      before do
        allow(@account).to receive(:virtual_agent_portal_enabled?).and_return(false)
      end

      it 'returns 403 Forbidden' do
        post :experience, params: experience_params, format: :json

        expect(response).to have_http_status(:forbidden)
      end

      it 'does not create or call the experience handler' do
        post :experience, params: experience_params, format: :json

        expect(ServiceBot::ExperienceHandler::Portal::ActionHandler).not_to have_received(:new)
        expect(experience_handler).not_to have_received(:call)
      end
    end
  end

  describe '#message with Agent-Studio-Preview header' do
    let(:base_params) do
      {
        channel_type: 'support_portal',
        message: [{
          type: 'query',
          content: { markdown_text: 'Hello, I need help' },
          channel_message_id: 'msg-123'
        }],
        context: { rts_channel: 'rts-channel-123' }
      }
    end

    let(:validator) { instance_double(ServiceBot::Validators::PortalParamsValidator) }
    let(:handler) { instance_double(IntegrationServices::Services::ServiceBot::EventHandlers::Portal::MessageReceived) }

    before do
      allow(ServiceBot::Validators::PortalParamsValidator).to receive(:new).and_return(validator)
      allow(IntegrationServices::Services::ServiceBot::EventHandlers::Portal::MessageReceived).to receive(:new).and_return(handler)
      allow(validator).to receive(:valid?).and_return(true)
      allow(handler).to receive(:call)
      allow(Account).to receive(:current).and_return(@account)
    end

    context 'when header is present with preview: true and VA is disabled on portal' do
      let(:preview_header) do
        { preview: true, bot_id: 261472, bot_version_id: 272276, workflow_id: 142087, workflow_version: 1 }.to_json
      end

      before do
        allow(@account).to receive(:virtual_agent_portal_enabled?).and_return(false)
        request.headers['Agent-Studio-Preview'] = preview_header
      end

      it 'skips portal_va_enabled? and returns 202' do
        post :message, params: base_params, format: :json
        expect(response).to have_http_status(:accepted)
      end

      it 'merges preview attributes into params before validation' do
        post :message, params: base_params, format: :json
        expect(ServiceBot::Validators::PortalParamsValidator).to have_received(:new) do |received|
          expect(received[:preview]).to be true
          expect(received[:bot_id]).to eq(261472)
          expect(received[:bot_version_id]).to eq(272276)
          expect(received[:workflow_id]).to eq(142087)
          expect(received[:workflow_version]).to eq(1)
        end
      end
    end

    context 'when header is missing and VA is disabled' do
      before do
        allow(@account).to receive(:virtual_agent_portal_enabled?).and_return(false)
      end

      it 'returns 403 (existing behaviour preserved)' do
        post :message, params: base_params, format: :json
        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when header has malformed JSON' do
      it 'preview_params returns nil after rescuing JSON::ParserError' do
        fake_headers = { ServiceBot::PortalController::PREVIEW_HEADER => 'not-json-[[' }
        fake_request = instance_double(ActionDispatch::Request, headers: fake_headers)
        allow(controller).to receive(:request).and_return(fake_request)

        expect(controller.send(:preview_params)).to be_nil
      end
    end

    context 'when header is present and VA is enabled' do
      before do
        allow(@account).to receive(:virtual_agent_portal_enabled?).and_return(true)
        request.headers['Agent-Studio-Preview'] = { preview: true, bot_id: 1, bot_version_id: 2 }.to_json
      end

      it 'parses the preview header only once per request (memoization)' do
        original_parse = JSON.method(:parse)
        preview_parse_count = 0
        allow(JSON).to receive(:parse) do |raw, *rest|
          preview_parse_count += 1 if raw == request.headers['Agent-Studio-Preview']
          original_parse.call(raw, *rest)
        end

        post :message, params: base_params, format: :json

        expect(preview_parse_count).to eq(1)
      end
    end
  end

  describe '#rts_config' do
    let(:rts_builder) { instance_double(ServiceBot::Portal::RtsConfigBuilder) }
    let(:rts_payload) do
      {
        token: 'jwt-token',
        accountId: 'acc-id',
        url: 'rts-stub-url',
        userId: 'va-on-portal-99',
        channelName: 'fs_va_on_portal_99_1_uuid'
      }
    end

    before do
      allow(Account).to receive(:current).and_return(@account)
      allow(ServiceBot::Portal::RtsConfigBuilder).to receive(:new).and_return(rts_builder)
    end

    context 'when builder returns a config' do
      before { allow(rts_builder).to receive(:build).and_return(rts_payload) }

      it 'returns 200 even when VA is disabled on the portal (unconditional skip)' do
        allow(@account).to receive(:virtual_agent_portal_enabled?).and_return(false)
        post :rts_config, format: :json
        expect(response).to have_http_status(:ok)
      end

      it 'returns the builder payload as JSON' do
        post :rts_config, format: :json
        expect(JSON.parse(response.body, symbolize_names: true)).to eq(rts_payload)
      end

      it 'constructs the builder with the current account and user' do
        post :rts_config, format: :json
        expect(ServiceBot::Portal::RtsConfigBuilder).to have_received(:new).with(
          account: instance_of(@account.class),
          user: anything
        )
      end
    end

    context 'when builder returns an empty hash (no chatbot configured)' do
      before { allow(rts_builder).to receive(:build).and_return({}) }

      it 'renders an unprocessable_entity error' do
        post :rts_config, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end
end
