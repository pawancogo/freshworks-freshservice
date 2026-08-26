# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyAdvicePayload do
  include IntegrationsHelper

  def advice_payload(options = {})
    { 'appUser': { 'role': 2, 'externalUserId': '7839866231326660193', 'profile': { 'profileUniqueId': 'sample@freshservice.com' } }, 'metadata': { 'requestTag': '530ddb3f-3d80-4378-8ede-17b78e1e8b34' }, 'requestId': '530ddb3f-3d80-4378-8ede-17b78e1e8b34', 'conversationId': 7839866231326577968, 'client': { 'accountId': '1', 'channelUniqueId': '0515fb52-6f79-4614-b88b-ea6402bd3a1a', 'applicationId': '3', 'channelId': '7839866231326577288' }, 'channelType': 'MS_TEAMS', 'event': 'MESSAGE_RECEIVED', 'message': { 'content': { 'payLoad': { 'trace_id': '42ef4518-f210-4591-a79b-2f24fdfbd0d1', 'account_id': 1, 'is_helpful': false, 'replyToId': '1643810802419', 'freddy_ui_action': options[:action], 'query_text': 'issues with daksh check', 'excluded_ids': options[:excluded_ids] }, 'type': 'INTERACTIVE' }, 'representativeType': 'HUMAN' }, 'receivedAt': 1643859125533, 'subdomain': 'channel-us', 'controller': 'answer_bot/channel', 'action': 'message' }.with_indifferent_access
  end

  describe '#call' do
    context 'when search service item button is clicked' do
      it 'responds with freddy advice payload with service_items_enabled' do
        freddy_advice_payload = ServiceBot::FreddyAdvicePayload.new(params: advice_payload({ action: 'search_service_item' }), channel_context: channel_context).call
        expect(freddy_advice_payload[:intent_preferences]['service_items_enabled']).to eq(true)
        expect(freddy_advice_payload[:intent_preferences]['solution_articles_enabled']).to eq(false)
        expect(freddy_advice_payload[:intent_preferences][:hybrid_response_enabled]).to be_nil
        expect(freddy_advice_payload[:ui_action]).to eq('search_service_item')
      end
    end

    context 'when search solution article button is clicked' do
      it 'responds with freddy advice payload with solution_articles_enabled' do
        freddy_advice_payload = ServiceBot::FreddyAdvicePayload.new(params: advice_payload({ action: 'search_solution_article' }), channel_context: channel_context).call
        expect(freddy_advice_payload[:intent_preferences]['solution_articles_enabled']).to eq(true)
        expect(freddy_advice_payload[:intent_preferences]['service_items_enabled']).to eq(false)
        expect(freddy_advice_payload[:intent_preferences][:hybrid_response_enabled]).to be_nil
        expect(freddy_advice_payload[:ui_action]).to eq('search_solution_article')
      end
    end

    context 'when either service_item nor solution_article is clicked' do
      it 'responds with freddy advice paylod with default intent_preferences' do
        freddy_advice_payload = ServiceBot::FreddyAdvicePayload.new(params: advice_payload({ action: 'show_my_tickets' }), channel_context: channel_context).call
        expect(freddy_advice_payload[:intent_preferences][:solution_articles_enabled]).to eq(true)
        expect(freddy_advice_payload[:intent_preferences][:service_items_enabled]).to eq(true)
        expect(freddy_advice_payload[:intent_preferences][:hybrid_response_enabled]).to eq(true)
        expect(freddy_advice_payload[:intent_preferences][:hybrid_response_size]).to eq(10)
      end
    end

    context 'when more service item button is clicked' do
      it 'responds with freddy advice payload with service_items_enabled and excluded_ids' do
        freddy_advice_payload = ServiceBot::FreddyAdvicePayload.new(params: advice_payload({ action: 'search_service_item', excluded_ids: [Faker::Number.number(digits: 4)] }), channel_context: channel_context).call
        expect(freddy_advice_payload[:intent_preferences]['service_items_enabled']).to eq(true)
        expect(freddy_advice_payload[:intent_preferences]['solution_articles_enabled']).to eq(false)
        expect(freddy_advice_payload[:intent_preferences]['static_actions_enabled']).to eq(false)
        expect(freddy_advice_payload[:intent_preferences]['smalltalk_enabled']).to eq(false)
        expect(freddy_advice_payload[:ui_action]).to eq('more_service_items')
      end
    end

    context 'when more search solution article button is clicked' do
      it 'responds with freddy advice payload with solution_articles_enabled and ' do
        freddy_advice_payload = ServiceBot::FreddyAdvicePayload.new(params: advice_payload({ action: 'search_solution_article', excluded_ids: [Faker::Number.number(digits: 4)] }), channel_context: channel_context).call
        expect(freddy_advice_payload[:intent_preferences]['solution_articles_enabled']).to eq(true)
        expect(freddy_advice_payload[:intent_preferences]['service_items_enabled']).to eq(false)
        expect(freddy_advice_payload[:intent_preferences]['static_actions_enabled']).to eq(false)
        expect(freddy_advice_payload[:intent_preferences]['smalltalk_enabled']).to eq(false)
        expect(freddy_advice_payload[:ui_action]).to eq('more_solution_articles')
      end
    end

    context 'when level 1 request is initiated from v1 msteams' do
      context 'when ml suggestions are not enabled for enterprise account' do
        it 'responds with freddy advice payload with static actions, small talk intents enabled' do
          @account.installed_applications.with_name('msteams').destroy_all
          allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
          create_msteams_installation
          freddy_advice_payload = ServiceBot::FreddyAdvicePayload.new(params: advice_payload, channel_context: channel_context).call
          expect(freddy_advice_payload[:intent_preferences]['solution_articles_enabled']).to eq(false)
          expect(freddy_advice_payload[:intent_preferences]['service_items_enabled']).to eq(false)
          expect(freddy_advice_payload[:intent_preferences]['static_actions_enabled']).to eq(true)
          expect(freddy_advice_payload[:intent_preferences]['smalltalk_enabled']).to eq(true)
          expect(freddy_advice_payload[:intent_preferences]['hybrid_response_enabled']).to eq(false)
        end
      end

      context 'when ml suggestions are enabled for enterprise account' do
        it 'responds with freddy advice payload with all intents enabled' do
          @account.installed_applications.with_name('msteams').destroy_all
          allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
          create_msteams_installation(ml_suggestions: true)
          allow_any_instance_of(ServiceBot::FreddyAdvicePayload).to receive(:suggestions_enabled?).and_return(true)
          freddy_advice_payload = ServiceBot::FreddyAdvicePayload.new(params: advice_payload, channel_context: channel_context).call
          expect(freddy_advice_payload[:intent_preferences]['solution_articles_enabled']).to eq(true)
          expect(freddy_advice_payload[:intent_preferences]['service_items_enabled']).to eq(true)
          expect(freddy_advice_payload[:intent_preferences]['static_actions_enabled']).to eq(true)
          expect(freddy_advice_payload[:intent_preferences]['smalltalk_enabled']).to eq(true)
          expect(freddy_advice_payload[:intent_preferences]['hybrid_response_enabled']).to eq(true)
        end
      end

      context 'when request comes from lower plan account' do
        it 'responds with freddy advice payload with only static actions enabled' do
          @account.installed_applications.with_name('msteams').destroy_all
          allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(false)
          create_msteams_installation(ml_suggestions: true)
          freddy_advice_payload = ServiceBot::FreddyAdvicePayload.new(params: advice_payload, channel_context: channel_context).call
          expect(freddy_advice_payload[:intent_preferences]['solution_articles_enabled']).to eq(false)
          expect(freddy_advice_payload[:intent_preferences]['service_items_enabled']).to eq(false)
          expect(freddy_advice_payload[:intent_preferences]['static_actions_enabled']).to eq(true)
          expect(freddy_advice_payload[:intent_preferences]['smalltalk_enabled']).to eq(false)
          expect(freddy_advice_payload[:intent_preferences]['hybrid_response_enabled']).to eq(false)
        end
      end

      context "when virtual agent summary is enabled" do
        it "return the chatgpt enabled and conversational_form_fill as true to freddy" do
          allow_any_instance_of(Account).to receive(:servicebot_chatgpt?).and_return(true)
          allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
          Account.current.configs.find_or_initialize_by(config_type: Config::TYPES[:freddy]).update(config: { 'va_summarize': true })
          ServiceBot::FreddyAdvicePayload.new(params: advice_payload({ action: 'search_solution_article', excluded_ids: [Faker::Number.number(digits: 4)] }), channel_context: channel_context).call
        end
      end
    end

    def channel_context
      {
        channel_params: advice_payload.except(:message)
      }
    end

    def create_msteams_installation(ml_suggestions: false)
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      allow_any_instance_of(Integrations::Msteams::BotMessenger).to receive(:push_auth_key_to_bot).and_return(:true)
      @account.installed_applications.with_name('msteams').destroy_all
      input_options = { inputs: { 'app_name' => 'msteams', 'tenant_id' => 'abe92291-f109-4e88-9d54-2259bb87bd6c', :channel_id => 7839866231326600314, 'version' => 'V2', 'ml_suggestions': ml_suggestions } }
      create_installed_applications({ configs: input_options, account_id: @account.id, application_name: 'msteams' })
    end
  end
end
