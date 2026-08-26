# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('components/service_bot/spec/helpers/answer_bot_helper.rb')

describe ServiceBot::ChannelController do
  include AnswerBotHelper
  include Catalog::ItemHelper
  include IntegrationsHelper

  before do
    freddy_cfg = MlServiceConfig[:freddy_advice]
    stub_request(:post, "#{freddy_cfg[:base_path]}#{freddy_cfg[:advice_path]}")
      .to_return(status: 200, body: {}.to_json, headers: { 'Content-Type' => 'application/json' })
    stub_request(:post, "#{freddy_cfg[:base_path]}#{freddy_cfg[:advice_path_v2]}")
      .to_return(status: 200, body: {}.to_json, headers: { 'Content-Type' => 'application/json' })
  end

  before_all do
    @portal = @account.main_portal_from_cache.make_current
    @user = add_new_user(@account, { active: true })
    @email = @user.email
  end

  describe 'message' do
    it 'should process message from freshchannels and return 202' do
      testing_config_service = instance_double('ServiceBot::Services::TestingConfigService')
      allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
      allow(testing_config_service).to receive(:testing_mode_enabled?).and_return(false)
      pay_load = channels_request(@account.id, @email)
      post_message(pay_load)
      expect(response.status).to eq(202)
    end

    context 'VA testing access (Agent Studio)' do
      # select_shard runs before retrieve_account and passes account_id into Sharding; merge a top-level
      # account_id so shard lookup is never nil when exercising JSON posts alongside client.accountId.
      let(:va_message_payload) { channels_request(@account.id, @email).merge(account_id: @account.id) }

      before do
        # retrieve_account calls Account.fetch_by_id(account_id). Use the spec account unconditionally so
        # controller tests never depend on cache/DB for account_id parsing (notably with format: :json params).
        allow(Account).to receive(:fetch_by_id).and_return(@account)
        # around_action :select_shard — run the inner chain without hitting ShardMapping (RecordNotFound → 404).
        allow(Sharding).to receive(:admin_select_shard_of) do |_shard_key, &block|
          block&.call
        end
        allow(@account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
        allow(@account).to receive(:msteams_v2_account?).and_return(false)
        # Agent Studio path runs AdvicePayloadBuilder#deployed_channel_agent; without a mapping it raises
        # RecordNotFound, which select_shard rescues as 404. Stub mapping + A3 call so the controller returns 202.
        stub_ai_agent = instance_double(AiAgent, agent_id: 1, additional_properties: { agent_variant_id: 'variant-stub' })
        stub_mapping = instance_double(AiAgentChannelMapping, ai_agent: stub_ai_agent)
        allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?).and_return(true)
        allow_any_instance_of(described_class).to receive(:chat_ai_agent_deployed_in_account_level?).and_return(true)
        allow(AiAgentChannelMapping).to receive(:active_agent_channel_instance_mapping_from_cache).and_return(stub_mapping)
        a3_advice = instance_double(IntegrationServices::Services::A3::Advice, call: nil)
        allow(IntegrationServices::Services::A3::Advice).to receive(:new).with(payload: kind_of(String)).and_return(a3_advice)
      end

      context 'when VaTestingAccessValidator allows the request' do
        before do
          allow_any_instance_of(ServiceBot::Validators::VaTestingAccessValidator).to receive(:valid?).and_return(true)
        end

        it 'responds 202 and processes the message' do
          testing_config_service = instance_double(ServiceBot::Services::TestingConfigService)
          allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
          allow(testing_config_service).to receive(:testing_mode_enabled?).and_return(false)
          add_channels_headers
          post :message, params: va_message_payload, format: :json
          expect(response).to have_http_status(:accepted)
        end

        it 'does not invoke FreddyTraceHandler when Agent Studio is enabled' do
          testing_config_service = instance_double(ServiceBot::Services::TestingConfigService)
          allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
          allow(testing_config_service).to receive(:testing_mode_enabled?).and_return(false)
          expect(ServiceBot::Services::FreddyTraceHandler).not_to receive(:new)
          add_channels_headers
          post :message, params: va_message_payload, format: :json
        end

        it 'builds VaTestingAccessValidator once per message request when Agent Studio is enabled' do
          testing_config_service = instance_double(ServiceBot::Services::TestingConfigService)
          allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
          allow(testing_config_service).to receive(:testing_mode_enabled?).and_return(false)
          # Use allow + have_received (not expect(:new).once) so the message expectation does not interfere
          # with instantiation during around_action / before_action (can surface as 404).
          allow(ServiceBot::Validators::VaTestingAccessValidator).to receive(:new).and_call_original
          add_channels_headers
          post :message, params: va_message_payload, format: :json
          expect(ServiceBot::Validators::VaTestingAccessValidator).to have_received(:new).once
          expect(response).to have_http_status(:accepted)
        end
      end

      context 'when VaTestingAccessValidator denies the request' do
        before do
          allow_any_instance_of(ServiceBot::Validators::VaTestingAccessValidator).to receive(:valid?).and_return(false)
        end

        it 'notifies the user with test_mode_access_denied and returns 202' do
          testing_config_service = instance_double(ServiceBot::Services::TestingConfigService)
          allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
          allow(testing_config_service).to receive(:testing_mode_enabled?).and_return(false)
          expected_msg = I18n.t('integrations.service_bot.test_mode_access_denied', user_name: @user.first_name)
          expect_any_instance_of(ServiceBot::ChannelController).to receive(:error_message_to_channels).with(error: expected_msg)
          add_channels_headers
          post :message, params: va_message_payload, format: :json
          expect(response).to have_http_status(:accepted)
        end

        it 'resolves the error i18n key when only snake_case channel_type is sent (no channelType)' do
          testing_config_service = instance_double(ServiceBot::Services::TestingConfigService)
          allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
          allow(testing_config_service).to receive(:testing_mode_enabled?).and_return(false)
          expected_msg = I18n.t('integrations.service_bot.test_mode_access_denied', user_name: @user.first_name)
          expect_any_instance_of(ServiceBot::ChannelController).to receive(:error_message_to_channels).with(error: expected_msg)
          add_channels_headers
          payload = va_message_payload.stringify_keys
          payload.delete('channelType')
          payload['channel_type'] = 'MS_TEAMS'
          post :message, params: payload, format: :json
          expect(response).to have_http_status(:accepted)
        end
      end
    end

    context 'when Agent Studio is disabled on Account.current' do
      before do
        allow(Account).to receive(:fetch_by_id).and_wrap_original do |method, id|
          (id.blank? || id.to_i == @account.id) ? @account : method.call(id)
        end
        allow(Sharding).to receive(:admin_select_shard_of).and_yield
        allow(@account).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
      end

      it 'invokes FreddyTraceHandler' do
        testing_config_service = instance_double(ServiceBot::Services::TestingConfigService)
        allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
        allow(testing_config_service).to receive(:testing_mode_enabled?).and_return(false)
        handler = instance_double(ServiceBot::Services::FreddyTraceHandler, call: nil)
        expect(ServiceBot::Services::FreddyTraceHandler).to receive(:new).with(params: anything).and_return(handler)
        add_channels_headers
        post :message, params: channels_request(@account.id, @email)
      end
    end

    context 'task module actions' do
      let(:category) { create_service_category }
      let(:service_item) { create_service_item(category.id) }

      before_all do
        if @account.ticket_sources.where(choice_id: 15, field_type: 1).count.zero?
          field = @account.ticket_sources.new(position: 15, visible: true, value: 'ms_teams')
          field.choice_id = 15
          field.default = true
          field.field_type = 1
          field.save!
        end
      end

      context 'construct_sr_info' do
        let(:payload) do
          {
            'account_id': @account.id,
            'display_id': service_item.display_id,
            'freddy_trace_id': '26d6da16-cba7-4c4a-a0a5-b25066e239e1',
            'task_action': 'construct_sr_info',
            'type': 'task/fetch',
            'teamsPayload': {
              'account_id': @account.id,
              'display_id': service_item.display_id,
              'freddy_trace_id': '26d6da16-cba7-4c4a-a0a5-b25066e239e1',
              'task_action': 'construct_sr_info',
              'type': 'task/fetch'
            },
            'meta': {
              'emailId': @email,
              'accountId': @account.id
            },
            'emailId': @email,
            'event': 'TASKS'
          }.with_indifferent_access
        end

        context 'when item is available' do
          it 'should return item info response and open in portal value should be false if item form is simple' do
            res = post_message(payload)
            expect(response.status).to eq(200)
            item = res['values']['item']
            expect(item['display_id']).to eq(service_item.display_id)
            expect(item['open_in_portal']).to be_falsey
          end

          it 'should return item info response and open in portal value should be true if item form is complex' do
            service_item = create_service_item_with_lookup_fields(category.id)
            payload[:display_id] = service_item.display_id
            res = post_message(payload)
            expect(response.status).to eq(200)
            item = res['values']['item']
            expect(item['display_id']).to eq(service_item.display_id)
            expect(item['open_in_portal']).to be_truthy
          end
        end

        context 'when item is not available' do
          it 'should return item is not available response' do
            payload[:display_id] = SecureRandom.random_number
            res = post_message(payload)
            expect(response.status).to eq(200)
            expect(res.dig('values', 'message')).to eq(I18n.t('answer_bot.item_not_found'))
          end
        end
      end

      context 'construct_sr_form' do
        let(:payload) do
          {
            'account_id': @account.id,
            'display_id': service_item.display_id,
            'freddy_trace_id': 'fef054c4-a630-47b9-83b0-99374e534934',
            'task_action': 'construct_sr_form',
            'teamsPayload': {
              'account_id': @account.id,
              'display_id': service_item.display_id,
              'freddy_trace_id': 'fef054c4-a630-47b9-83b0-99374e534934',
              'task_action': 'construct_sr_form'
            },
            'meta': {
              'emailId': @email,
              'accountId': @account.id,
            },
            'emailId': @email,
            'event': 'TASKS'
          }.with_indifferent_access
        end
        it 'should return form data response' do
          res = post_message(payload)
          expect(response.status).to eq(200)
          item = res['values']['item']
          form_data = item['form_data']
          expect(item['display_id']).to eq(service_item.display_id)
          expect(form_data['parent_field_values']['requester_email']).to eq(@email)
        end
      end

      context 'place_sr_order' do
        let(:payload) do
          {
            'task_action': 'place_sr_order',
            'display_id': service_item.display_id,
            'account_id': @account.id,
            'freddy_trace_id': 'fef054c4-a630-47b9-83b0-99374e534934',
            'requester_email': @email,
            'teamsPayload': {
              'task_action': 'place_sr_order',
              'display_id': service_item.display_id,
              'account_id': @account.id,
              'freddy_trace_id': 'fef054c4-a630-47b9-83b0-99374e534934',
              'requester_email': @email
            },
            'meta': {
              'emailId': @email,
              'accountId': @account.id
            },
            'emailId': @email,
            'event': 'TASKS'
          }.with_indifferent_access
        end

        context 'when form validation fails' do
          it 'should return form data with error message' do
            submit_payload = payload.deep_merge(requester_email: 'invalid.email', teamsPayload: { requester_email: 'invalid.email' })
            res = post_message(submit_payload)
            form_data = res['values']['item']['form_data']
            expect(response.status).to eq(200)
            expect(form_data['parent_field_errors']['requester_email']).to eq(I18n.t('answer_bot.validation_messages.invalid_email'))
          end
        end

        context 'when form validation pass' do
          context 'when logged in user do have the access for created ticket' do
            it 'should return created sr ticket with reply and view more action buttons' do
              submit_payload = payload.deep_merge(requester_email: @email, teamsPayload: { requester_email: @email })
              res = post_message(submit_payload)
              expect(response.status).to eq(200)
              expect(res['values']['message']).to eq(I18n.t('answer_bot.sr_created'))
              expect(res['values']['meta']['show_reply']).to be_truthy
            end
          end

          context 'when logged in user do not have the access for created ticket' do
            it 'should return created sr ticket with view denied message' do
              submit_payload = payload.deep_merge(requester_email: 'mohancode@gmail.com', teamsPayload: { requester_email: 'mohancode@gmail.com' })
              res = post_message(submit_payload)
              expect(response.status).to eq(200)
              expect(res['values']['message']).to eq(I18n.t('answer_bot.sr_created_with_denied_message'))
            end
          end
        end
      end
    end
  end

  describe 'authentication' do
    it 'should check valid Authorization Credentials' do
      invalid_channel_headers
      payload = channels_request(@account.id, @email)
      post :message, params: payload
      expect(response.status).to eq(401)
    end
    context 'when user does not exist' do
      it 'calls EmailSync for V1 account' do
        @agent.make_current
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
        stub_request(:any, 'http://54d77271.ngrok.io/fs/install').to_return(status: 200, body: '', headers: {})
        install_msteams
        expect_any_instance_of(IntegrationServices::Services::Freshchannel::EmailSync).to receive(:call)
        email = '#{Time.now.to_i}#{Faker::Internet.email}'
        payload = channels_request(@account.id, email)
        post_message(payload)
        expect(response).to have_http_status(:accepted)
      end

      it 'does not call EmailSync for V2 account' do
        @agent.make_current
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
        stub_request(:any, 'http://54d77271.ngrok.io/fs/install').to_return(status: 200, body: '', headers: {})
        install_msteams(version: 'V2')
        expect_any_instance_of(IntegrationServices::Services::Freshchannel::EmailSync).not_to receive(:call)
        email = '#{Time.now.to_i}#{Faker::Internet.email}'
        payload = channels_request(@account.id, email)
        post_message(payload)
        expect(response).to have_http_status(:accepted)
      end

      it 'calls sends try again message to user' do
        @agent.make_current
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
        stub_request(:any, 'http://54d77271.ngrok.io/fs/install').to_return(status: 200, body: '', headers: {})
        install_msteams
        expect(controller).to receive(:error_message_to_channels).with(error: I18n.t('answer_bot.try_again'))
        email = '#{Time.now.to_i}#{Faker::Internet.email}'
        payload = channels_request(@account.id, email)
        post_message(payload)
        expect(response).to have_http_status(:accepted)
      end
    end
    context 'when user is an inactive user' do
      it 'sends inactive user message' do
        expect(controller).to receive(:error_message_to_channels).with(error: I18n.t('answer_bot.inactive_user', host: @account.full_url))
        user = add_new_user(@account, active: false)
        payload = channels_request(@account.id, user.email)
        post_message(payload.merge(format: 'json'))
        expect(response).to have_http_status(:accepted)
      end
    end
  end

  describe 'Agent Studio / VA testing private helpers' do
    before do
      @account.make_current
      @user.make_current
    end

    describe '#handle_freddy_trace' do
      before do
        controller.params = ActionController::Parameters.new('event' => 'MESSAGE_RECEIVED')
      end

      it 'returns early when chat_ai_agent_studio_enabled? without invoking FreddyTraceHandler (line 42)' do
        allow(@account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
        allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?).and_return(true)
        allow(controller).to receive(:chat_ai_agent_deployed_in_account_level?).and_return(true)
        expect(ServiceBot::Services::FreddyTraceHandler).not_to receive(:new)
        controller.send(:handle_freddy_trace)
      end

      it 'delegates to FreddyTraceHandler when Agent Studio is disabled (line 43)' do
        allow(@account).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
        trace = instance_double(ServiceBot::Services::FreddyTraceHandler, call: nil)
        expect(ServiceBot::Services::FreddyTraceHandler).to receive(:new).with(params: controller.params).and_return(trace)
        controller.send(:handle_freddy_trace)
      end
    end

    describe '#va_testing_access_validator' do
      before do
        controller.params = ActionController::Parameters.new(channelType: 'MS_TEAMS', event: 'MESSAGE_RECEIVED')
      end

      it 'builds VaTestingAccessValidator with controller params' do
        allow(ServiceBot::Validators::VaTestingAccessValidator).to receive(:new).and_call_original
        controller.send(:va_testing_access_validator)
        expect(ServiceBot::Validators::VaTestingAccessValidator).to have_received(:new).with(controller.params)
      end
    end

    describe '#va_testing_access_valid?' do
      before do
        controller.params = ActionController::Parameters.new(channelType: 'MS_TEAMS')
      end

      it 'returns nil when the validator allows the request (lines 147-148)' do
        validator = instance_double(ServiceBot::Validators::VaTestingAccessValidator, valid?: true)
        allow(controller).to receive(:va_testing_access_validator).and_return(validator)
        expect(controller).not_to receive(:notify_user_not_in_testing_group)
        expect(controller.send(:va_testing_access_valid?)).to be_nil
      end

      it 'delegates to notify_user_not_in_testing_group when the validator denies (lines 148-150)' do
        validator = instance_double(ServiceBot::Validators::VaTestingAccessValidator, valid?: false)
        allow(controller).to receive(:va_testing_access_validator).and_return(validator)
        expect(controller).to receive(:notify_user_not_in_testing_group)
        controller.send(:va_testing_access_valid?)
      end
    end

    describe '#notify_user_not_in_testing_group' do
      before do
        controller.params = ActionController::Parameters.new(channelType: 'MS_TEAMS')
      end

      it 'localizes test_mode_access_denied, posts to channels, and responds 202 (lines 158-161)' do
        expected_msg = I18n.t('integrations.service_bot.test_mode_access_denied', user_name: @user.first_name)
        expect(controller).to receive(:error_message_to_channels).with(error: expected_msg)
        expect(controller).to receive(:head).with(:accepted)
        controller.send(:notify_user_not_in_testing_group)
      end
    end
  end

  def install_msteams(version: nil)
    app_name = 'msteams'
    @account.installed_applications.with_name(app_name).destroy_all
    input_options = { inputs: { 'agent_updated' => true, 'reply_added' => true, 'note_added' => true,
                                'status_or_priority_changed' => true, 'group_updated' => true,
                                'service_request' => true, 'agent_change_approval' => true,
                                'requester_ticket_reply_added' => true, 'requester_ticket_resolved' => true, 'requester_service_request_approval' => true, 'requester_change_approval' => true, 'ml_suggestions' => true,
                                'app_name' => 'msteams',
                                'tenant_id' => 'abe92291-f109-4e88-9d54-2259bb87bd6c',
                                :channel_id => 7839866231326600314,
                                'msteams_setup_completed' => true, 'version' => version }
    }
    create_installed_applications({ configs: input_options, account_id: @account.id, application_name: app_name })
  end
end
