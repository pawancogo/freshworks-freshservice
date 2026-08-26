# frozen_string_literal: true

require 'spec_helper'

RSpec.describe GenAiController, type: :controller, v2_controller: true do
  include RolesHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include ControllerTestHelper

  before do
    setup
    stub_private_api
    allow(FreddyConfigs).to receive(:writing_assistant_enabled?).and_return(true)
    allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
    allow(BaseRedis).to receive(:get_key).and_return(nil)
  end

  let(:context) do
    {
      'account_domain' => Faker::Internet.domain_name,
      'channel_name' => Faker::Lorem.word,
      'context_type' => Faker::Lorem.word,
      'ti' => Random.uuid,
      'user_id' => Faker::Number.number(digits: 8).to_i
    }
  end

  shared_examples 'with ai_writing_assistant privilege' do |action|
    before do
      test_role = create_role(privilege_list:[:ai_writing_assistant])
      ws_info = {
        workspace_info: [
          { workspace_id: @primary_workspace.display_id, observer_of: [], roles: [{ role_id: test_role.id }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      login_as(agent)
    end

    context 'with invalid params' do
      it 'renders error when only text is given' do
        post action, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence } }
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [
          {'field' => 'target_lang', 'message' => 'This field cannot be empty', 'code' => 'missing_field'},
          {'field' => 'context', 'message' => 'This field cannot be empty', 'code' => 'missing_field'}
        ]})
      end

      it 'renders error when only target_lang is given' do
        post action, format: 'json', params: { gen_ai: { target_lang: ContactConstants::TIER_1_LANGUAGES.sample } }
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [
          {'field' => 'text', 'message' => 'This field cannot be empty', 'code' => 'missing_field'},
          {'field' => 'context', 'message' => 'This field cannot be empty', 'code' => 'missing_field'}
        ]})
      end

      it 'renders error when only context is given' do
        post action, format: 'json', params: { gen_ai: { context: context } }
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [
          {'field' => 'text', 'message' => 'This field cannot be empty', 'code' => 'missing_field'},
          {'field' => 'target_lang', 'message' => 'This field cannot be empty', 'code' => 'missing_field'}
        ]})
      end

      it 'renders error when text format is invalid' do
        post action, format: 'json', params: { gen_ai: { text: Faker::Number.number(digits: 8).to_i, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context } }
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [
          {'field' => 'text', 'message' => 'The value provided is of type Integer.It should be of type String', 'code' => 'datatype_mismatch'}
        ]})
      end

      it 'renders error when text length is greater than specified limit' do
        post action, format: 'json', params: { gen_ai: { text: Faker::Lorem.characters(number: 25001), target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context } }
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [
          {'field' => 'text', 'message' => 'Has 25001 characters, it can have maximum of 25000 characters', 'code' => 'invalid_value'}
        ]})
      end

      it 'renders error when context is invalid' do
        post action, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: Faker::Lorem.word } }
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'context', 'message' => 'Unexpected/invalid field in request', 'code' => 'invalid_field'}]})
      end

      it 'renders error when context is missing account_domain' do
        post action, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context.except('account_domain') } }
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'context', 'message' => 'It should be of type String', 'code' => 'missing_field', 'nested_field' => 'context.account_domain'}]})
      end

      it 'renders error when account_domain is invalid' do
        context['account_domain'] = Faker::Number.number(digits: 8).to_i
        post action, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context } }
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'context', 'message' => 'It should be of type String', 'code' => 'datatype_mismatch', 'nested_field' => 'context.account_domain'}]})
      end

      it 'renders error when context is missing channel_name' do
        post action, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context.except('channel_name') } }
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'context', 'message' => 'It should be of type String', 'code' => 'missing_field', 'nested_field' => 'context.channel_name'}]})
      end

      it 'renders error when channel_name is invalid' do
        context['channel_name'] = Faker::Number.number(digits: 8).to_i
        post action, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context } }
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'context', 'message' => 'It should be of type String', 'code' => 'datatype_mismatch', 'nested_field' => 'context.channel_name'}]})
      end

      it 'renders error when context is missing context_type' do
        post action, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context.except('context_type') } }
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'context', 'message' => 'It should be of type String', 'code' => 'missing_field', 'nested_field' => 'context.context_type'}]})
      end

      it 'renders error when context_type is invalid' do
        context['context_type'] = Faker::Number.number(digits: 8).to_i
        post action, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context } }
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'context', 'message' => 'It should be of type String', 'code' => 'datatype_mismatch', 'nested_field' => 'context.context_type'}]})
      end

      it 'renders error when context is missing ti' do
        post action, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context.except('ti') } }
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'context', 'message' => 'It should be of type String', 'code' => 'missing_field', 'nested_field' => 'context.ti'}]})
      end

      it 'renders error when ti is invalid' do
        context['ti'] = Faker::Number.number(digits: 8).to_i
        post action, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context } }
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'context', 'message' => 'It should be of type String', 'code' => 'datatype_mismatch', 'nested_field' => 'context.ti'}]})
      end

      it 'renders error when context is missing user_id' do
        post action, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context.except('user_id') } }
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'context', 'message' => 'It should be of type Integer', 'code' => 'missing_field', 'nested_field' => 'context.user_id'}]})
      end

      it 'renders error when user_id is invalid' do
        context['user_id'] = Faker::Lorem.word
        post action, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context } }
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'context', 'message' => 'It should be of type Integer', 'code' => 'datatype_mismatch', 'nested_field' => 'context.user_id'}]})
      end

      it 'renders error when tone is given in the request' do
        post action, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, tone: 'professional', context: context } }
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'message' => 'Unexpected/invalid field in request', 'code' => 'invalid_field', 'field' => 'tone'}]})
      end
    end

    context 'with valid params' do
      it 'renders error when copilot addon and freddy_copilot_exception are not present' do
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
        allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
        post action, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context } }
        expect(response).to have_http_status(:forbidden)
      end

      it 'renders response' do
        allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
        allow_any_instance_of(VirtualAgent::FreddyProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: { "request_id": Random.uuid }))
        post action, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context } }
        expect(response).to have_http_status(:accepted)
        expect(parsed_response).to eq({ 'success' => true })
      end

      it 'renders error when freddy fails due to incorrect payload' do
        response_body = { 'status' => 'BAD_REQUEST', 'errors' => [
          {
            'message' => 'text: must not be null',
            'key' => 'unknown'
          }] }
        allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
        allow_any_instance_of(VirtualAgent::FreddyProxy).to receive(:call).and_return(Faraday::Response.new(status: 400, body: response_body))
        post action, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context } }
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq(response_body)
      end

      it 'renders error when freddy fails due to invalid account ID' do
        response_body = { 'status' => 'NOT_FOUND', 'errors' => [
          {
            'message' => 'Cortex not found.',
            'key' => 'cortex_not_found'
          }] }
        allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
        allow_any_instance_of(VirtualAgent::FreddyProxy).to receive(:call).and_return(Faraday::Response.new(status: 404, body: response_body))
        post action, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context } }
        expect(response).to have_http_status(:not_found)
        expect(parsed_response).to eq(response_body)
      end
    end
  end

  describe '#expand_text' do
    context 'with ESM' do
      before do

        @primary_workspace = @account.workspaces.find_by(primary: true).make_current
        allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
        allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
      end

      context 'without ai_writing_assistant privilege' do
        before do
          allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
          test_role = create_role(name: "role_#{SecureRandom.hex(6)}")
          agent = add_test_esm_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
          login_as(agent)
        end

        it 'renders 403 forbidden error' do
          allow_any_instance_of(Account).to receive(:writing_assistant_enabled?).and_return(false)
          post :expand_text, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context } }
          expect(response).to have_http_status(:forbidden)
        end

        context 'when freddy_copilot_exception is enabled' do
          before do
            allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
            allow_any_instance_of(VirtualAgent::FreddyProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: { "request_id": Random.uuid }))
          end

          it 'renders response when copilot addon is not present' do
            allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
            post :expand_text, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context } }
            expect(response).to have_http_status(:accepted)
            expect(parsed_response).to eq({ 'success' => true })
          end

          it 'renders response when copilot addon is present' do
            allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
            post :expand_text, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context } }
            expect(response).to have_http_status(:accepted)
            expect(parsed_response).to eq({ 'success' => true })
          end
        end
      end

      include_examples 'with ai_writing_assistant privilege', :expand_text
    end
  end

  describe '#rephrase_text' do
    context 'with ESM' do
      before do
        @primary_workspace = @account.workspaces.find_by(primary: true).make_current
        allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
        allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
      end

      context 'without ai_writing_assistant privilege' do
        before do
          allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
          test_role = create_role(name: "role_#{SecureRandom.hex(6)}")
          agent = add_test_esm_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
          login_as(agent)
        end

        it 'renders 403 forbidden error' do
          allow_any_instance_of(Account).to receive(:writing_assistant_enabled?).and_return(false)
          post :rephrase_text, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context } }
          expect(response).to have_http_status(:forbidden)
        end

        context 'when freddy_copilot_exception is enabled' do
          before do
            allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
            allow_any_instance_of(VirtualAgent::FreddyProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: { "request_id": Random.uuid }))
          end

          it 'renders response when copilot addon is not present' do
            allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
            post :rephrase_text, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context } }
            expect(response).to have_http_status(:accepted)
            expect(parsed_response).to eq({ 'success' => true })
          end

          it 'renders response when copilot addon is present' do
            allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
            post :rephrase_text, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context } }
            expect(response).to have_http_status(:accepted)
            expect(parsed_response).to eq({ 'success' => true })
          end
        end
      end

      include_examples 'with ai_writing_assistant privilege', :rephrase_text
    end
  end

  describe '#tone_enhancer' do
    context 'with ESM' do
      before do
        @primary_workspace = @account.workspaces.find_by(primary: true).make_current
        allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
        allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
      end

      context 'without ai_writing_assistant privilege' do
        before do
          allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
          test_role = create_role(name: "role_#{SecureRandom.hex(6)}")
          agent = add_test_esm_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
          login_as(agent)
        end

        it 'renders 403 forbidden error' do
          allow_any_instance_of(Account).to receive(:writing_assistant_enabled?).and_return(false)
          post :tone_enhancer, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context, tone: 'professional' } }
          expect(response).to have_http_status(:forbidden)
        end

        context 'when freddy_copilot_exception is enabled' do
          before do
            allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
            allow_any_instance_of(VirtualAgent::FreddyProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: { "request_id": Random.uuid }))
          end

          it 'renders response when copilot addon is not present' do
            allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
            post :tone_enhancer, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context, tone: 'professional' } }
            expect(response).to have_http_status(:accepted)
            expect(parsed_response).to eq({ 'success' => true })
          end

          it 'renders response when copilot addon is present' do
            allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
            post :tone_enhancer, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context, tone: 'professional' } }
            expect(response).to have_http_status(:accepted)
            expect(parsed_response).to eq({ 'success' => true })
          end
        end
      end

      context 'with ai_writing_assistant privilege' do
        before do
          test_role = create_role(privilege_list:[:ai_writing_assistant])
          ws_info = {
            workspace_info: [
              { workspace_id: @primary_workspace.display_id, observer_of: [], roles: [{ role_id: test_role.id }] }
            ]
          }
          agent = add_test_esm_agent(@account, ws_info)
          login_as(agent)
        end

        context 'with invalid params' do
          it 'renders error when only text is given' do
            post :tone_enhancer, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence } }
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [
              {'field' => 'tone', 'message' => 'This field cannot be empty', 'code' => 'missing_field'},
              {'field' => 'target_lang', 'message' => 'This field cannot be empty', 'code' => 'missing_field'},
              {'field' => 'context', 'message' => 'This field cannot be empty', 'code' => 'missing_field'}
            ]})
          end

          it 'renders error when only target_lang is given' do
            post :tone_enhancer, format: 'json', params: { gen_ai: { target_lang: ContactConstants::TIER_1_LANGUAGES.sample } }
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [
              {'field' => 'tone', 'message' => 'This field cannot be empty', 'code' => 'missing_field'},
              {'field' => 'text', 'message' => 'This field cannot be empty', 'code' => 'missing_field'},
              {'field' => 'context', 'message' => 'This field cannot be empty', 'code' => 'missing_field'}
            ]})
          end

          it 'renders error when only context is given' do
            post :tone_enhancer, format: 'json', params: { gen_ai: { context: context } }
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [
              {'field' => 'tone', 'message' => 'This field cannot be empty', 'code' => 'missing_field'},
              {'field' => 'text', 'message' => 'This field cannot be empty', 'code' => 'missing_field'},
              {'field' => 'target_lang', 'message' => 'This field cannot be empty', 'code' => 'missing_field'}
            ]})
          end

          it 'renders error when only tone is given' do
            post :tone_enhancer, format: 'json', params: { gen_ai: { tone: 'professional' } }
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [
              {'field' => 'text', 'message' => 'This field cannot be empty', 'code' => 'missing_field'},
              {'field' => 'target_lang', 'message' => 'This field cannot be empty', 'code' => 'missing_field'},
              {'field' => 'context', 'message' => 'This field cannot be empty', 'code' => 'missing_field'}
            ]})
          end

          it 'renders error when text format is invalid' do
            post :tone_enhancer, format: 'json', params: { gen_ai: { text: Faker::Number.number(digits: 8).to_i, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context, tone: 'professional' } }
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [
              {'field' => 'text', 'message' => 'The value provided is of type Integer.It should be of type String', 'code' => 'datatype_mismatch'}
            ]})
          end

          it 'renders error when text length is greater than specified limit' do
            post :tone_enhancer, format: 'json', params: { gen_ai: { text: Faker::Lorem.characters(number: 25001), target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context, tone: 'professional' } }
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [
              {'field' => 'text', 'message' => 'Has 25001 characters, it can have maximum of 25000 characters', 'code' => 'invalid_value'}
            ]})
          end

          it 'renders error when tone is not in allowed list' do
            post :tone_enhancer, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context, tone: Faker::Lorem.word } }
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'tone', 'message' => "It should be one of these values: 'professional,casual,friendly'", 'code' => 'invalid_value'}]})
          end

          it 'renders error when context is invalid' do
            post :tone_enhancer, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: Faker::Lorem.word, tone: 'professional' } }
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'context', 'message' => 'Unexpected/invalid field in request', 'code' => 'invalid_field'}]})
          end

          it 'renders error when context is missing account_domain' do
            post :tone_enhancer, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context.except('account_domain'), tone: 'professional' } }
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'context', 'message' => 'It should be of type String', 'code' => 'missing_field', 'nested_field' => 'context.account_domain'}]})
          end

          it 'renders error when account_domain is invalid' do
            context['account_domain'] = Faker::Number.number(digits: 8).to_i
            post :tone_enhancer, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context, tone: 'professional' } }
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'context', 'message' => 'It should be of type String', 'code' => 'datatype_mismatch', 'nested_field' => 'context.account_domain'}]})
          end

          it 'renders error when context is missing channel_name' do
            post :tone_enhancer, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context.except('channel_name'), tone: 'professional' } }
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'context', 'message' => 'It should be of type String', 'code' => 'missing_field', 'nested_field' => 'context.channel_name'}]})
          end

          it 'renders error when channel_name is invalid' do
            context['channel_name'] = Faker::Number.number(digits: 8).to_i
            post :tone_enhancer, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context, tone: 'professional' } }
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'context', 'message' => 'It should be of type String', 'code' => 'datatype_mismatch', 'nested_field' => 'context.channel_name'}]})
          end

          it 'renders error when context is missing context_type' do
            post :tone_enhancer, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context.except('context_type'), tone: 'professional' } }
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'context', 'message' => 'It should be of type String', 'code' => 'missing_field', 'nested_field' => 'context.context_type'}]})
          end

          it 'renders error when context_type is invalid' do
            context['context_type'] = Faker::Number.number(digits: 8).to_i
            post :tone_enhancer, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context, tone: 'professional' } }
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'context', 'message' => 'It should be of type String', 'code' => 'datatype_mismatch', 'nested_field' => 'context.context_type'}]})
          end

          it 'renders error when context is missing ti' do
            post :tone_enhancer, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context.except('ti'), tone: 'professional' } }
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'context', 'message' => 'It should be of type String', 'code' => 'missing_field', 'nested_field' => 'context.ti'}]})
          end

          it 'renders error when ti is invalid' do
            context['ti'] = Faker::Number.number(digits: 8).to_i
            post :tone_enhancer, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context, tone: 'professional' } }
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'context', 'message' => 'It should be of type String', 'code' => 'datatype_mismatch', 'nested_field' => 'context.ti'}]})
          end

          it 'renders error when context is missing user_id' do
            post :tone_enhancer, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context.except('user_id'), tone: 'professional' } }
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'context', 'message' => 'It should be of type Integer', 'code' => 'missing_field', 'nested_field' => 'context.user_id'}]})
          end

          it 'renders error when user_id is invalid' do
            context['user_id'] = Faker::Lorem.word
            post :tone_enhancer, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context, tone: 'professional' } }
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'context', 'message' => 'It should be of type Integer', 'code' => 'datatype_mismatch', 'nested_field' => 'context.user_id'}]})
          end
        end

        context 'with valid params' do
          it 'renders error when copilot addon and freddy_copilot_exception are not present' do
            allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
            allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
            allow_any_instance_of(User).to receive(:privilege?).with(:ai_writing_assistant, nil, options: ({ workspace_id: nil, account_level_access: false })).and_return(false)
            post :tone_enhancer, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context, tone: 'professional' } }
            expect(controller.send(:allowed_to_access?)).to be false
            expect(response).to have_http_status(:forbidden)
            expect(parsed_response).to eq({'code' => 'access_denied', 'message' => 'You are not authorized to perform this action.'})
          end

          it 'renders response when copilot addon is present' do
            allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
            allow_any_instance_of(VirtualAgent::FreddyProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: { "request_id": Random.uuid }))
            post :tone_enhancer, format: 'json', params: { gen_ai: { text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context, tone: 'professional' } }
            expect(response).to have_http_status(:accepted)
            expect(parsed_response).to eq({ 'success' => true })
          end
        end
      end
    end

end

  describe '#rts_message' do
    context 'with ESM' do
      before do
        @primary_workspace = @account.workspaces.find_by(primary: true).make_current
        allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
        allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
      end

      context 'without ai_writing_assistant or solution_article_generator privilege' do
        before do
          test_role = create_role(name: "role_#{SecureRandom.hex(6)}")
          agent = add_test_esm_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
          login_as(agent)
        end

        context 'when freddy_copilot_exception is enabled' do
          before do
            allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
          end

          it 'renders response when copilot addon is not present' do
            allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
            get :rts_message, format: 'json', params: construct_params({id: 1234})
            expect(response).to have_http_status(:success)
            expect(parsed_response).to include('message')
          end

          it 'renders response when copilot addon is present' do
            allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
            get :rts_message, format: 'json', params: construct_params({id: 1234})
            expect(response).to have_http_status(:success)
            expect(parsed_response).to include('message')
          end
        end
      end

      context 'with ai_writing_assistant privilege' do
        before do
          test_role = create_role(privilege_list:[:ai_writing_assistant])
          ws_info = {
            workspace_info: [
              { workspace_id: @primary_workspace.display_id, observer_of: [], roles: [{ role_id: test_role.id }] }
            ]
          }
          agent = add_test_esm_agent(@account, ws_info)
          login_as(agent)
        end

        it 'renders stored rts message for the given id' do
          get :rts_message, format: 'json', params: construct_params({id: 1234})
          expect(response).to have_http_status(:success)
          expect(parsed_response).to include('message')
        end
      end

      context 'with solution_article_generator privilege' do
        before do
          test_role = create_role(privilege_list:[:solution_article_generator])
          ws_info = {
            workspace_info: [
              { workspace_id: @primary_workspace.display_id, observer_of: [], roles: [{ role_id: test_role.id }] }
            ]
          }
          agent = add_test_esm_agent(@account, ws_info)
          login_as(agent)
        end

        it 'renders stored rts message for the given id' do
          get :rts_message, format: 'json', params: construct_params({id: 1234})
          expect(response).to have_http_status(:success)
          expect(parsed_response).to include('message')
        end
      end
    end

    context 'when message is not in redis' do
      it 'returns nil message' do
        allow(BaseRedis).to receive(:get_key).with('RTS_MESSAGE_test_123').and_return(nil)
        get :rts_message, params: { id: 'test_123' }, format: :json
        expect(response).to have_http_status(:ok)
        expect(parsed_response).to eq({ 'message' => nil })
      end
    end

    context 'when message has generated_text' do
      it 'sanitizes and returns the message' do
        allow(BaseRedis).to receive(:get_key).with('RTS_MESSAGE_test_123').and_return(
          {
            'generated_text' => "<article start>\n <h1>Safe Title</h1><img src=x onerror=alert(document.cookie)>",
            'prompt_io_trace_id' => 'test-123'
          }.to_json
        )
        get :rts_message, params: { id: 'test_123' }, format: :json
        expect(response).to have_http_status(:ok)
        parsed_message = JSON.parse(parsed_response['message'])
        expect(parsed_message['generated_text']).to include('<article_start>')
        expect(parsed_message['generated_text']).not_to include('onerror=')
        expect(parsed_message['prompt_io_trace_id']).to eq('test-123')
      end
    end
    context 'when message has no generated_text' do
      it 'returns message without sanitization' do
        allow(BaseRedis).to receive(:get_key).with('RTS_MESSAGE_test_123').and_return( {'prompt_io_trace_id' => 'test-123'}.to_json)
        get :rts_message, params: { id: 'test_123' }, format: :json
        expect(response).to have_http_status(:ok)
        parsed_message = JSON.parse(parsed_response['message'])
        expect(parsed_message['generated_text']).to be_nil
        expect(parsed_message['prompt_io_trace_id']).to eq('test-123')
      end
    end
  end
end
