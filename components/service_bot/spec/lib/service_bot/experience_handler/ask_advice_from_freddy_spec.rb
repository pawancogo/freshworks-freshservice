# frozen_string_literal: true

require 'spec_helper'
require_relative './slack/ask_advice_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::AskAdviceFromFreddy do
  include AskAdviceHelper
  before_all do
    @account = @account.make_current
    @agent.make_current
  end
  describe 'when channel type is SLACK' do
    context 'when more service items button is clicked on slack channel in DM scope' do
      it 'solution_articles_enabled flag is set to false' do
        @agent.make_current
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
        allow(VirtualAgent::FreddyProxy).to receive(:call).and_return(double('FreddyProxy', status: 200, body: {}))
        service_item_intent = ServiceBot::ExperienceHandler::AskAdviceFromFreddy.new(params: payload(action_id: 'FS_SERVICE_BOT_MORE_SERVICE_ITEMS_IN_DM', value: value(freddy_ui_action: 'search_service_item')))
        expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).to receive(:call).once
        payload = service_item_intent.send(:payload)
        service_item_intent.call
        expect(payload.dig(:channel_context, :intent_preferences, :service_items_enabled)).to be true
        expect(payload.dig(:channel_context, :intent_preferences, :solution_articles_enabled)).to be false
        expect(payload.dig(:intent_preferences, :chatgpt_enabled)).to be false
      end
    end

    context 'when search service button is clicked on slack channel' do
      it 'solution_articles_enabled flag is set to false' do
        @agent.make_current
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
        allow(VirtualAgent::FreddyProxy).to receive(:call).and_return(double('FreddyProxy', status: 200, body: {}))
        service_item_intent = ServiceBot::ExperienceHandler::AskAdviceFromFreddy.new(params: payload(action_id: 'FS_SERVICE_BOT_SEARCH_SERVICE_ITEMS_IN_DM', value: value(freddy_ui_action: 'search_service_item')))
        payload = service_item_intent.send(:payload)
        expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).to receive(:call).once
        service_item_intent.call
        expect(payload.dig(:channel_context, :intent_preferences, :service_items_enabled)).to be true
        expect(payload.dig(:channel_context, :intent_preferences, :solution_articles_enabled)).to be false
      end
    end

    context 'when more solution articles button is clicked on slack channel in DM scope' do
      it 'service_items_enabled flag is set to false' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
        allow(VirtualAgent::FreddyProxy).to receive(:call).and_return(double('FreddyProxy', status: 200, body: {}))
        service_item_intent = ServiceBot::ExperienceHandler::AskAdviceFromFreddy.new(params: payload(action_id: 'FS_SERVICE_BOT_MORE_SOLUTION_ARTICLES_IN_DM', value: value(freddy_ui_action: 'search_solution_article')))
        expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).to receive(:call).once
        payload = service_item_intent.send(:payload)
        service_item_intent.call
        expect(payload.dig(:channel_context, :intent_preferences, :service_items_enabled)).to be false
        expect(payload.dig(:channel_context, :intent_preferences, :solution_articles_enabled)).to be true
      end
    end

    context 'when chatgpt flag is enabled' do
      context 'when search solution article button is clicked on slack channel' do
        it 'service_items_enabled flag is set to false' do
          @agent.make_current
          allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
          allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
          allow(VirtualAgent::FreddyProxy).to receive(:call).and_return(double('FreddyProxy', status: 200, body: {}))
          service_item_intent = ServiceBot::ExperienceHandler::AskAdviceFromFreddy.new(params: payload(action_id: 'FS_SERVICE_BOT_SEARCH_SOLUTION_ARTICLES_IN_DM', value: without_excluded_id_value(freddy_ui_action: 'search_solution_article')))
          payload = service_item_intent.send(:payload)
          expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).to receive(:call).once
          service_item_intent.call
          expect(payload.dig(:channel_context, :intent_preferences, :service_items_enabled)).to be false
          expect(payload.dig(:channel_context, :intent_preferences, :solution_articles_enabled)).to be true
          expect(payload.dig(:intent_preferences, :chatgpt_enabled)).to be true
        end
      end

      context 'when conversational_support_in_slack_channel flag is enabled' do
        context 'when search solution article button is clicked on slack group scope' do
          it 'sends servicebot_chatgpt flag as true and coversational_form_fill as true' do
            @agent.make_current
            allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
            allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
            allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
            allow(VirtualAgent::FreddyProxy).to receive(:call).and_return(double('FreddyProxy', status: 200, body: {}))
            service_item_intent = ServiceBot::ExperienceHandler::AskAdviceFromFreddy.new(params: payload(action_id: 'FS_SERVICE_BOT_SEARCH_SOLUTION_ARTICLES_IN_DM', value: without_excluded_id_value(freddy_ui_action: 'search_solution_article'), scope: 'GROUP'))
            payload = service_item_intent.send(:payload)
            expect(payload.dig(:intent_preferences, :chatgpt_enabled)).to be true
            expect(payload.dig(:intent_preferences, :coversational_form_fill)).to be true
          end
        end
      end

      context 'when conversational_support_in_slack_channel flag is disabled' do
        context 'when search solution article button is clicked on slack group scope' do
          it 'sends servicebot_chatgpt flag as false and coversational_form_fill as false' do
            @agent.make_current
            allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
            allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(false)
            allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
            allow(VirtualAgent::FreddyProxy).to receive(:call).and_return(double('FreddyProxy', status: 200, body: {}))
            service_item_intent = ServiceBot::ExperienceHandler::AskAdviceFromFreddy.new(params: payload(action_id: 'FS_SERVICE_BOT_SEARCH_SOLUTION_ARTICLES_IN_GROUP', value: without_excluded_id_value(freddy_ui_action: 'search_solution_article'), scope: 'GROUP'))
            payload = service_item_intent.send(:payload)
            expect(payload.dig(:intent_preferences, :chatgpt_enabled)).to be_nil
            expect(payload.dig(:intent_preferences, :coversational_form_fill)).to be_nil
          end
        end
      end
    end
  end

  describe 'when channel type is MS_TEAMS' do
    context 'when search service items button is clicked on teams channel' do
      it 'solution_articles_enabled flag is set to false' do
        @agent.make_current
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
        allow_any_instance_of(ServiceBot::ExperienceHandler::AskAdviceFromFreddy).to receive(:chatgpt_enabled?).and_return(true)
        service_item_intent = ServiceBot::ExperienceHandler::AskAdviceFromFreddy.new(params: teams_payload(action_id: 'FS_SERVICE_BOT_MSTEAMS_SEARCH_SERVICE_ITEMS_IN_GROUP', freddy_ui_action: 'search_service_item', scope: 'GROUP'))
        expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).to receive(:call).once
        payload = service_item_intent.send(:payload)
        service_item_intent.call
        expect(payload.dig(:channel_context, :intent_preferences, :service_items_enabled)).to be true
        expect(payload.dig(:channel_context, :intent_preferences, :solution_articles_enabled)).to be false
        expect(payload.dig(:intent_preferences, :chatgpt_enabled)).to be nil
        expect(payload.dig(:intent_preferences, :coversational_form_fill)).to be nil
      end
    end

    context 'when more service button is clicked on teams channel' do
      it 'solution_articles_enabled flag is set to false' do
        @agent.make_current
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
        allow_any_instance_of(ServiceBot::ExperienceHandler::AskAdviceFromFreddy).to receive(:chatgpt_enabled?).and_return(true)
        service_item_intent = ServiceBot::ExperienceHandler::AskAdviceFromFreddy.new(params: teams_payload(action_id: 'FS_SERVICE_BOT_MSTEAMS_MORE_SERVICE_ITEMS_IN_DM', freddy_ui_action: 'search_service_item', excluded_ids: [1, 2, 3]))
        payload = service_item_intent.send(:payload).with_indifferent_access
        expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).to receive(:call).once
        service_item_intent.call
        expect(payload.dig(:channel_context, :intent_preferences, :service_items_enabled)).to be true
        expect(payload.dig(:intent_preferences, :chatgpt_enabled)).to be true
        expect(payload.dig(:intent_preferences, :coversational_form_fill)).to be true
      end
    end

    context 'when search solution articles button is clicked on teams channel' do
      it 'service_items_enabled flag is set to false' do
        @agent.make_current
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
        service_item_intent = ServiceBot::ExperienceHandler::AskAdviceFromFreddy.new(params: teams_payload(action_id: 'FS_SERVICE_BOT_MSTEAMS_SEARCH_SOLUTION_ARTICLES_IN_DM', freddy_ui_action: 'search_solution_article'))
        expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).to receive(:call).once
        payload = service_item_intent.send(:payload)
        service_item_intent.call
        expect(payload.dig(:channel_context, :intent_preferences, :service_items_enabled)).to be false
        expect(payload.dig(:channel_context, :intent_preferences, :solution_articles_enabled)).to be true
      end
    end

    context 'when more solution article button is clicked on teams channel' do
      it 'service_items_enabled flag is set to false' do
        @agent.make_current
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
        service_item_intent = ServiceBot::ExperienceHandler::AskAdviceFromFreddy.new(params: teams_payload(action_id: 'FS_SERVICE_BOT_MSTEAMS_MORE_SOLUTION_ARTICLES_IN_DM', freddy_ui_action: 'search_solution_article'))
        payload = service_item_intent.send(:payload)
        expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).to receive(:call).once
        service_item_intent.call
        expect(payload.dig(:channel_context, :intent_preferences, :service_items_enabled)).to be false
        expect(payload.dig(:channel_context, :intent_preferences, :solution_articles_enabled)).to be true
      end
    end

    context 'when conversational_support_in_msteams_channel flag is enabled' do
      context 'when search solution article button is clicked on slack group scope' do
        it 'sends servicebot_chatgpt flag as true and coversational_form_fill as true' do
          @agent.make_current
          allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
          allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
          allow(VirtualAgent::FreddyProxy).to receive(:call).and_return(double('FreddyProxy', status: 200, body: {}))
          service_item_intent = ServiceBot::ExperienceHandler::AskAdviceFromFreddy.new(params: teams_payload(action_id: 'FS_SERVICE_BOT_MSTEAMS_MORE_SOLUTION_ARTICLES_IN_DM', freddy_ui_action: 'search_solution_article', scope:'GROUP'))
          payload = service_item_intent.send(:payload)
          expect(payload.dig(:intent_preferences, :chatgpt_enabled)).to be true
          expect(payload.dig(:intent_preferences, :coversational_form_fill)).to be true
        end
      end
    end

    context 'when conversational_support_in_msteams_channel flag is disabled' do
      context 'when search solution article button is clicked on slack group scope' do
        it 'sends servicebot_chatgpt flag as false and coversational_form_fill as false' do
          @agent.make_current
          allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(false)
          allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
          allow(VirtualAgent::FreddyProxy).to receive(:call).and_return(double('FreddyProxy', status: 200, body: {}))
          service_item_intent = ServiceBot::ExperienceHandler::AskAdviceFromFreddy.new(params: teams_payload(action_id: 'FS_SERVICE_BOT_MSTEAMS_MORE_SOLUTION_ARTICLES_IN_DM', freddy_ui_action: 'search_solution_article', scope: 'GROUP'))
          payload = service_item_intent.send(:payload)
          expect(payload.dig(:intent_preferences, :chatgpt_enabled)).to be_nil
          expect(payload.dig(:intent_preferences, :coversational_form_fill)).to be_nil
        end
      end
    end
  end

  # The base +AskAdviceFromFreddy+ is now strictly channel-agnostic: it just
  # returns the freddy advice result. GChat-specific envelope wrapping has been
  # extracted into +ServiceBot::ExperienceHandler::Gchat::AskAdviceFromFreddy+
  # (subclass routed for GChat-only action ids in
  # +ServiceBot::Channel::ExperienceController+); see that subclass's spec for
  # the wrap behaviour.
  describe '#call (channel-agnostic)' do
    let(:freddy_payload) { { foo: :bar } }

    before do
      allow_any_instance_of(described_class).to receive(:ask_advice_from_freddy).and_return(freddy_payload)
    end

    it 'returns the bare freddy result regardless of channel_type and never invokes Gchat::ResponseWrapper' do
      expect(ServiceBot::ExperienceHandler::Gchat::ResponseWrapper).not_to receive(:wrap)
      %w[GCHAT SLACK MS_TEAMS].each do |channel|
        expect(described_class.new(params: { channel_type: channel }).call).to eq(freddy_payload)
      end
      expect(described_class.new(params: {}).call).to eq(freddy_payload)
    end
  end

  def value(freddy_ui_action:)
    "{\"group_id\":12,\"parent_thread_id\":\"111231\",\"trace_id\":\"214fa05d\",\"query_text\":\"adobe indesign\",\"is_helpful\":false,\"excluded_ids\":[1,2,3,4,7,6,8],\"account_id\":\"2\",\"conversation_id\":\"0c48141d\",\"freddy_ui_action\":\"#{freddy_ui_action}\"}"
  end

  def without_excluded_id_value(freddy_ui_action:)
    "{\"group_id\":12,\"parent_thread_id\":\"111231\",\"trace_id\":\"214fa05d\",\"query_text\":\"adobe indesign\",\"is_helpful\":false,\"account_id\":\"2\",\"conversation_id\":\"0c48141d\",\"freddy_ui_action\":\"#{freddy_ui_action}\"}"
  end
end
