# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::SrReviewIntent::PrivateHandler do
  include Catalog::ItemHelper

  before do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def create_catalog_item_with_custom_fields
    category = create_service_category
    new_item = create_service_item(category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
    item_fields = [:custom_text, :custom_dropdown].map { |type| get_field({ type: type }) }
    new_item.fields = item_fields
    new_item.save
    new_item
  end

  def params(options)
    {
      "channel_context": {
        "user_email": "gnanasuriyan.gnanaoli@freshworks.com",
        "account_id": 3432,
        "request_id": "84c74a78-1cd9-400c-ab8d-32b5ffecba89",
        "portal_id": 1000009755,
        "fs_request_id": "de1fa083-b104-4a3d-8824-d8b083d5b851",
        "user_id": 1000128284,
        "event_type": "message_received",
        "scope": options[:scope] || 'DM',
        "channel_type": "SLACK",
        "channel_id": 7839866231326600499,
        "intent_preferences": {
          "solution_articles_enabled": true,
          "service_items_enabled": true
        },
        'group_id': options[:group_id],
        'channel_thread_id': options[:channel_thread_id],
        "markdown_text": "I have printer issues"
      },
      "responses": [{
                      "intent_type": "review_service_request",
                      "nlu_intent": "service_items",
                      "intent_meta": {
                        "service_item_id": options[:item].id,
                        "status": :INVALID,
                        "fields": [
                          {
                            "name": "employee_first_name",
                            "value": "Surya"
                          },
                          {
                            "name": "employee_last_name",
                            "value": "G"
                          },
                          {
                            "name": "job_title",
                            "value": "Manager"
                          }
                        ]
                      }
                    }],
      "id": "slack",
      "context_switch_message": nil
    }.with_indifferent_access
  end

  describe '#call' do

    context 'when scope is DM' do

      it 'skips calling sr channel scope, context switch event and context switch message builder classes' do
        item = create_catalog_item_with_custom_fields
        payload = params({ scope: 'DM', group_id: '1222', channel_thread_id: '122.33334', item: item })
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: 'success'))
        expect(ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope).to receive(:new).with(params: payload).and_return(double('ContextSwitchMessageBuilder', call: nil))
        expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new).with(params: payload).never
        expect(ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder).to receive(:new).with(params: payload).and_return(double('ContextSwitchMessageBuilder', call: nil))
        ServiceBot::FreddyCallbackHandlers::Slack::SrReviewIntent::PrivateHandler.new(params: payload).call
      end
    end

    context 'when slack_dm_thread_support_enabled is enabled' do
      context 'when scope is GROUP' do
        it 'skips posting context switch event' do
          item = create_catalog_item_with_custom_fields
          payload = params({ scope: 'GROUP', group_id: '1222', channel_thread_id: '122.33334', item: item })
          allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
          expect(SidekiqWorker).not_to receive(:enqueue).with(ServiceBot::FreddyContextSwitchWorker, any_args)
          expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('FreshconnectProxy', call: {}))
          expect(ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope).to receive(:new).with(params: payload).and_return(double('ContextSwitchMessageBuilder', call: nil))
          ServiceBot::FreddyCallbackHandlers::Slack::SrReviewIntent::PrivateHandler.new(params: payload).call
        end
      end

      context 'when scope is DM' do
        it 'skips posting context switch event' do
          item = create_catalog_item_with_custom_fields
          payload = params({ scope: 'DM', group_id: '1222', channel_thread_id: '122.33334', item: item })
          allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
          expect(SidekiqWorker).not_to receive(:enqueue).with(ServiceBot::FreddyContextSwitchWorker, any_args)
          expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('FreshconnectProxy', call: {}))
          expect(ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope).to receive(:new).with(params: payload).and_return(double('ContextSwitchMessageBuilder', call: nil))
          ServiceBot::FreddyCallbackHandlers::Slack::SrReviewIntent::PrivateHandler.new(params: payload).call
        end
      end
    end

    context 'when slack_dm_thread_support_enabled is not enabled' do
      context 'when scope is GROUP' do
        it 'posts context switch event for GROUP scope' do
          item = create_catalog_item_with_custom_fields
          payload = params({ scope: 'GROUP', group_id: '1222', channel_thread_id: '122.33334', item: item })
          allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(false)
          allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
          expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::FreddyContextSwitchWorker, any_args)
          expect(ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder).to receive(:new).with(params: payload).and_return(double('ContextSwitchMessageBuilder', call: nil))
          expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('FreshconnectProxy', call: {}))
          expect(ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope).to receive(:new).with(params: payload).and_return(double('ContextSwitchMessageBuilder', call: nil))
          ServiceBot::FreddyCallbackHandlers::Slack::SrReviewIntent::PrivateHandler.new(params: payload).call
        end
      end
    end
  end

  describe '#post_sr_review' do
    it 'calls post_or_update_message if mee_slack_streaming is enabled' do
      @agent.make_current
      item = create_catalog_item_with_custom_fields
      allow(Account.current).to receive(:mee_slack_streaming?).and_return(true)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SrReviewIntent::PrivateHandler).to receive(:post_or_update_message).and_return('streaming success')
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SrReviewIntent::PrivateHandler).to receive(:template_params).and_return({message: 'test message'})
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SrReviewIntent::PrivateHandler.new(
        params: params({ scope: 'DM', group_id: '1222', channel_thread_id: '122.33334', item: item })
      )
      expect(private_handler.call).to eq('streaming success')
    end
  end
end
