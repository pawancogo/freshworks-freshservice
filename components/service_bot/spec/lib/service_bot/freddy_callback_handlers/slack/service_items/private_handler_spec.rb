# frozen_string_literal: true
require 'spec_helper'
require_relative '../../../../service_bot/freddy_callback_handlers/service_items_params_helpers.rb'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PrivateHandler do
  include ServiceItemsParamsHelpers

  before do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
    allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
  end

  def proxy_obj
    Faraday::Response.new(status: 200, body: {})
  end

  def service_item_confirmation_in_group
    { "text" => I18n.t('answer_bot.templates.check_dm'), "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => I18n.t('answer_bot.templates.check_dm') } }] }
  end

  def go_to_app_button_expected_response
    { is_markdown: false, visible_to: "rehaan.haider@freshworks.com", body: { "SLACK" => { "blocks" => [{ "type" => "actions", "elements" => [{ "type" => "button", "text" => { "type" => "plain_text", "emoji" => true, "text" => "Go to app" }, "url" => "slack://app?&id=A01C7D95XFY&tab=messages" }] }] } }, realm: "slack", realm_thread_id: nil, realm_workspace_id: 'ABCD1234', reference_id: nil, group_id: nil }
  end

  context 'for level one request' do
    it 'when service items after acl is greater than 3' do
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      items = create_service_items(size: 5)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PrivateHandler.new(
        items: items,
        params: intent_payload(scope: 'DM')
      )
      result_items = private_handler.send(:suggested_items)
      payload = private_handler.send(:template_values)
      expect(result_items.size).to eq(3)
      expect(payload.dig(:feedback_controls, :search_solution_articles)).to be true
      expect(payload.dig(:feedback_controls, :more_service_items)).to be true
      expect(payload.dig(:feedback_controls, :search_on_portal)).to be false
      expect(payload.dig(:feedback_controls, :ask_feedback)).to be true
      private_handler.call
    end

    it 'when service items after acl is less than equal 3' do
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      items = create_service_items(size: 2)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PrivateHandler.new(
        items: items,
        params: intent_payload(scope: 'DM')
      )
      result_items = private_handler.send(:suggested_items)
      payload = private_handler.send(:template_values)
      expect(result_items.size).to eq(2)
      expect(payload.dig(:feedback_controls, :search_solution_articles)).to be true
      expect(payload.dig(:feedback_controls, :more_service_items)).to be false
      expect(payload.dig(:feedback_controls, :search_on_portal)).to be true
      expect(payload.dig(:feedback_controls, :ask_feedback)).to be true
      private_handler.call
    end
  end

  context 'for level two request' do
    it 'when service items after acl is greater than 3' do
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      items = create_service_items(size: 5)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PrivateHandler.new(
        items: items,
        params: intent_payload(solution_articles_enabled: false, scope: 'DM')
      )
      result_items = private_handler.send(:suggested_items)
      payload = private_handler.send(:template_values)
      expect(result_items.size).to eq(3)
      expect(payload.dig(:feedback_controls, :search_solution_articles)).to be false
      expect(payload.dig(:feedback_controls, :more_service_items)).to be false
      expect(payload.dig(:feedback_controls, :search_on_portal)).to be true
      expect(payload.dig(:feedback_controls, :ask_feedback)).to be false
      private_handler.call
    end

    it 'when service items after acl is less than equal 3' do
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      items = create_service_items(size: 2)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PrivateHandler.new(
        items: items,
        params: intent_payload(solution_articles_enabled: false, scope: 'DM')
      )
      result_items = private_handler.send(:suggested_items)
      payload = private_handler.send(:template_values)
      expect(result_items.size).to eq(2)
      expect(payload.dig(:feedback_controls, :search_solution_articles)).to be false
      expect(payload.dig(:feedback_controls, :more_service_items)).to be false
      expect(payload.dig(:feedback_controls, :search_on_portal)).to be true
      expect(payload.dig(:feedback_controls, :ask_feedback)).to be false
      private_handler.call
    end
  end

  context 'ask user to check in DM' do
    it 'skips call in DM scope' do
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PrivateHandler.new(items: [], params: intent_payload(solution_articles_enabled: false, scope: 'DM')).call
    end

    it 'asks user to check in DM scope' do
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PrivateHandler).to receive(:ask_user_to_check_dm_in_channel).once
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PrivateHandler).to receive(:post_item_suggestions_to_dm).once
      ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PrivateHandler.new(items: [], params: intent_payload(solution_articles_enabled: false, scope: 'GROUP')).call
    end
  end

  context 'when service items are present' do
    it 'should return service item confirmation and redirect button in group scope' do
      save_count = 0
      allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call) do
        save_count = save_count + 1
      end
      items = create_service_items(size: 1)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PrivateHandler.new(
        items: items,
        params: intent_payload(scope: 'GROUP')
      )
      service_item_group_confirmation = private_handler.send(:ask_user_to_check_dm_payload).dig(:body, "SLACK")
      expect(service_item_group_confirmation).to eq(service_item_confirmation_in_group)
      expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: go_to_app_button_expected_response).once
      private_handler.call
      expect(save_count).to eq(2)
    end

    it 'posts ask user to check in DM payload, go to app button, service item suggestions successfully to channels' do
      Sidekiq::Testing.inline! do
        save_count = 0
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call) do
          save_count = save_count + 1
        end
        items = create_service_items(size: 1)
        private_handler = ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PrivateHandler.new(
          items: items,
          params: intent_payload(scope: 'GROUP')
        )
        private_handler.call
        expect(save_count).to eq(3)
      end
    end
  end

  describe '#post_suggestions_to_dm' do
    it 'calls post_or_update_message if mee_slack_streaming is enabled' do
      @agent.make_current
      allow(Account.current).to receive(:mee_slack_streaming?).and_return(true)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PrivateHandler).to receive(:post_or_update_message).and_return('streaming success')
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PrivateHandler.new(
        items: [],
        params: intent_payload(scope: 'DM')
      )
      expect(private_handler.call).to eq('streaming success')
    end
  end

  context 'when slack_group_streaming is enabled' do
    it 'uses streaming handler to post check dm message' do
      allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
      allow(Account.current).to receive(:mee_slack_streaming?).and_return(false)
      items = create_service_items(size: 2)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PrivateHandler.new(
        items: items,
        params: intent_payload(scope: 'GROUP')
      )
      expect(private_handler).to receive(:post_or_update_message).with(hash_including(realm: 'slack')).once
      allow(SidekiqWorker).to receive(:enqueue)
      private_handler.call
    end
  end
end
