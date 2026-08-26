# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Services::RequestHandler do
  def message_extension_params
    {
      'teamsPayload': {
          'query_text': 'summa issues'
      },
      'meta': {
          'account_id': @account.id,
          'emailId': @agent.email,
          'message_owner_emailId': @agent.email
      },
      'event': 'MESSAGE_EXTENSIONS',
      'commandId': 'open_ticket_form'
    }.with_indifferent_access
  end

  def message_received_params
    {
      "appUser": {
        "role": 2,
        "externalUserId": "7839866231327299704",
        "profile": {
          "profileUniqueId": User.current.email
        }
      },
      "metadata": {
        "requestTag": "6aab818b-e7f0-4f83-bdd6-00f83a17a807"
      },
      "requestId": "6aab818b-e7f0-4f83-bdd6-00f83a17a807",
      "conversationId": 7839866231326589000,
      "client": {
        "accountId": Account.current.id,
        "accountDomain": "acmecorp.freshttl.com",
        "channelUniqueId": "abe92291-f109-4e88-9d54-2259bb87bd6c",
        "applicationId": "3",
        "channelId": "7839866231326603002"
      },
      "channelType": "MS_TEAMS",
      "event": "MESSAGE_RECEIVED",
      "message": {
        "content": {
          "text": "laptop",
          "type": "TEXT"
        }
      },
      "receivedAt": 1684255001811,
      "version": "1.0.0",
      "subdomain": "channel-us"
    }.with_indifferent_access
  end

  def level_2_message_received_params(freddy_ui_action: 'search_service_item')
    {
      "appUser": {
        "role": 2,
        "externalUserId": "7839866231327299704",
        "profile": {
          "profileUniqueId": User.current.email
        }
      },
      "metadata": {
        "requestTag": "9d7579a0-3dee-4663-a6f2-1d24a42c5cde"
      },
      "requestId": "9d7579a0-3dee-4663-a6f2-1d24a42c5cde",
      "conversationId": 7839866231326589000,
      "client": {
        "accountId": Account.current.id,
        "accountDomain": "acmecorp.freshttl.com",
        "channelUniqueId": "abe92291-f109-4e88-9d54-2259bb87bd6c",
        "applicationId": "3",
        "channelId": "7839866231326603002"
      },
      "channelType": "MS_TEAMS",
      "event": "MESSAGE_RECEIVED",
      "message": {
        "content": {
          "payLoad": {
            "freddy_ui_action": freddy_ui_action,
            "trace_id": "b1d47dd6-9e3b-4b4e-a098-d47928a90251",
            "account_id": Account.current.id,
            "is_helpful": false,
            "replyToId": "1684255002729",
            "query_text": "laptop"
          },
          "type": "INTERACTIVE"
        }
      },
      "receivedAt": 1684256451001,
      "version": "1.0.0",
      "subdomain": "channel-us"
    }.with_indifferent_access
  end

  def tab_request_params
    {
      "tabContext": {
        "tabEntityId": "settingsTab"
      },
      "meta": {
        "emailId": "sample@freshservice.com",
        "accountId": Account.current.id
      },
      "event": "TAB"
    }.with_indifferent_access
  end

  describe '#execute' do
    context 'when the event is MESSAGE_EXTENSIONS' do
      it 'calls the ServiceBot::Requests::MessageExtensions handler' do
        # stub
        allow_any_instance_of(ServiceBot::Requests::MessageExtensions).to receive(:process_req).and_return('success')
        # stub
        @agent.make_current
        @account.main_portal_from_cache.make_current
        expect(ServiceBot::Services::RequestHandler.new(message_extension_params).execute).to eq('success')
      end
    end

    context 'when the event is MESSAGE_RECEIVED' do
      context 'when chatgpt flag is enabled' do
        it 'calls the advice API and chatgpt_enabled flag is set to be true for level 1 request' do
          @agent.make_current
          @account.main_portal_from_cache.make_current
          Account.current.configs.find_or_initialize_by(config_type: Config::TYPES[:freddy]).update(config: { "va_summarize": true })
          allow_any_instance_of(Account).to receive(:servicebot_chatgpt?).and_return(true)
          allow_any_instance_of(VirtualAgent::FreddyProxy).to receive(:call).and_return({})
          testing_config_service = instance_double("ServiceBot::Services::TestingConfigService")
          allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
          allow(testing_config_service).to receive(:testing_mode_enabled?).and_return(false)
          message_received = ServiceBot::Requests::ChannelMessage.new(message_received_params)
          payload = message_received.send(:payload)
          expect(payload.dig(:intent_preferences, :chatgpt_enabled)).to be true
          ServiceBot::Services::RequestHandler.new(message_received_params).execute
        end
      end

      context 'when chatgpt flag is not enabled' do
        it 'calls the advice API and chatgpt_enabled flag is set to be nil for level 1 request' do
          @agent.make_current
          @account.main_portal_from_cache.make_current
          Account.current.configs.find_or_initialize_by(config_type: Config::TYPES[:freddy]).update(config: { "va_summarize": false })
          allow_any_instance_of(VirtualAgent::FreddyProxy).to receive(:call).and_return({})
          testing_config_service = instance_double("ServiceBot::Services::TestingConfigService")
          allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
          allow(testing_config_service).to receive(:testing_mode_enabled?).and_return(false)
          message_received = ServiceBot::Requests::ChannelMessage.new(message_received_params)
          payload = message_received.send(:payload)
          expect(payload.dig(:intent_preferences, :chatgpt_enabled)).to be false
          ServiceBot::Services::RequestHandler.new(message_received_params).execute
        end
      end

      context 'when chatgpt flag is enabled for level 2 flow and freddy ui action is search solution article' do
        it 'calls the advice API and chatgpt_enabled flag is set to be true' do
          @agent.make_current
          @account.main_portal_from_cache.make_current
          allow_any_instance_of(Account).to receive(:servicebot_chatgpt?).and_return(true)
          allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
          Account.current.configs.find_or_initialize_by(config_type: Config::TYPES[:freddy]).update(config: { "va_summarize": true })
          allow_any_instance_of(VirtualAgent::FreddyProxy).to receive(:call).and_return({})
          testing_config_service = instance_double("ServiceBot::Services::TestingConfigService")
          allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
          allow(testing_config_service).to receive(:testing_mode_enabled?).and_return(false)
          message_received = ServiceBot::Requests::ChannelMessage.new(level_2_message_received_params(freddy_ui_action: 'search_solution_article'))
          payload = message_received.send(:payload)
          expect(payload.dig(:intent_preferences, :chatgpt_enabled)).to be true
          expect(payload.dig(:intent_preferences, :coversational_form_fill)).to be true
          ServiceBot::Services::RequestHandler.new(level_2_message_received_params(freddy_ui_action: 'search_solution_article')).execute
        end
      end

      context 'when chatgpt flag is enabled for level 2 flow and freddy ui action is search service item' do
        it 'calls the advice API and chatgpt_enabled flag is set to be nil' do
          @agent.make_current
          @account.main_portal_from_cache.make_current
          Account.current.configs.find_or_initialize_by(config_type: Config::TYPES[:freddy]).update(config: { 'va_summarize': true })
          allow_any_instance_of(VirtualAgent::FreddyProxy).to receive(:call).and_return({})
          testing_config_service = instance_double("ServiceBot::Services::TestingConfigService")
          allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
          allow(testing_config_service).to receive(:testing_mode_enabled?).and_return(false)
          allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(false)
          message_received = ServiceBot::Requests::ChannelMessage.new(level_2_message_received_params)
          payload = message_received.send(:payload)
          expect(payload.dig(:intent_preferences, :chatgpt_enabled)).to be nil
          ServiceBot::Services::RequestHandler.new(level_2_message_received_params).execute
        end
      end
    end
  end
end
