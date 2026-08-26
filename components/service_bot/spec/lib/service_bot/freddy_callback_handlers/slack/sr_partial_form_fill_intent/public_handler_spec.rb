# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFillIntent::PublicHandler do
  before { @agent.make_current }
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def partial_form_payload(options = {})
    ActionController::Parameters.new({
                                       'channel_context': {
                                         'user_email': 'gnanasuriyan.gnanaoli@freshworks.com',
                                         'account_id': 34322,
                                         'request_id': '84c74a78-1cd9-400c-ab8d-32b5ffecba89',
                                         'portal_id': 1000009755,
                                         'fs_request_id': 'de1fa083-b104-4a3d-8824-d8b083d5b851',
                                         'user_id': 1000128284,
                                         'event_type': 'message_received',
                                         'scope': 'GROUP',
                                         'channel_type': 'SLACK',
                                         'channel_id': 7839866231326600499,
                                         'intent_preferences': {
                                           'solution_articles_enabled': true,
                                           'service_items_enabled': true
                                         },
                                         'markdown_text': 'I have printer issues',
                                         'group_id': options[:group_id],
                                         'channel_thread_id': options[:channel_thread_id]
                                       },
                                       'responses': [{
                                                       'intent_type': options[:intent_type] || 'create_service_request_partial_form',
                                                       'nlu_intent': 'service_items',
                                                       'intent_meta': {
                                                         'service_item_id': options[:item_id],
                                                         'fields': [
                                                           {
                                                             'name': 'employee_first_name',
                                                             'value': 'Surya'
                                                           },
                                                           {
                                                             'name': 'employee_last_name',
                                                             'value': 'G'
                                                           },
                                                           {
                                                             'name': 'job_title',
                                                             'value': 'Manager'
                                                           }
                                                         ]
                                                       }
                                                     }],
                                       'id': 'slack'
                                     })
  end

  describe '#call' do

    context 'when slack_group_streaming is enabled' do
      it 'uses streaming handler to post form fill response' do
        allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
        allow(Account.current).to receive(:mee_slack_streaming?).and_return(false)
        item = double('Item', name: 'Sample', id: 1, display_id: 1, catalog_item_url: 'https://localhost.freshservice-dev.com/catalog/items/1', va_complex_form?: false)
        allow(Account.current.catalog_items).to receive(:find_by).with(id: item.id).and_return(item)
        payload = partial_form_payload({ item_id: item.id, group_id: '1222', channel_thread_id: '122.33334' })
        handler = ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFillIntent::PublicHandler.new(params: payload)
        expect(handler).to receive(:post_or_update_message).with(hash_including(realm: 'slack')).once
        handler.call
      end

      it 'uses channel_context when building post_form_fill_payload' do
        allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
        allow(Account.current).to receive(:mee_slack_streaming?).and_return(false)
        item = double('Item', name: 'Sample', id: 1, display_id: 1, catalog_item_url: 'https://localhost.freshservice-dev.com/catalog/items/1', va_complex_form?: false)
        allow(Account.current.catalog_items).to receive(:find_by).with(id: item.id).and_return(item)
        payload = partial_form_payload({ item_id: item.id, group_id: '1222', channel_thread_id: '122.33334' })
        handler = ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFillIntent::PublicHandler.new(params: payload)
        allow(handler).to receive(:post_or_update_message)
        allow(handler).to receive(:channel_context).and_call_original
        handler.call
        expect(handler).to have_received(:channel_context).at_least(:once)
      end
    end
  end

  describe '#get_video_link_text' do
    let(:payload) { partial_form_payload({ item_id: 1, group_id: '1222' }) }
    let(:handler) { ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFillIntent::PublicHandler.new(params: payload) }

    context 'when mee_agent_live_handover is false' do
      it 'returns nil early' do
        allow_any_instance_of(Account).to receive(:mee_agent_live_handover?).and_return(false)
        expect(handler.send(:get_video_link_text)).to be_nil
      end
    end

    context 'when mee_agent_live_handover is true' do
      let(:config_double) { double('Config', config: { SLACK: { video_link_text: 'Join Video Call' } }) }

      it 'returns video_link_text from config' do
        allow_any_instance_of(Account).to receive(:mee_agent_live_handover?).and_return(true)
        allow(Config).to receive(:agent_handover_links).and_return(config_double)

        result = handler.send(:get_video_link_text)
        expect(result).to eq('Join Video Call')
      end

      it 'returns nil if config does not contain video_link_text' do
        allow_any_instance_of(Account).to receive(:mee_agent_live_handover?).and_return(true)
        allow(Config).to receive(:agent_handover_links).and_return(double('Config', config: {}))

        result = handler.send(:get_video_link_text)
        expect(result).to be_nil
      end

      it 'returns nil when agent_handover_links is nil (covers || {})' do
        allow_any_instance_of(Account).to receive(:mee_agent_live_handover?).and_return(true)
        allow(Config).to receive(:agent_handover_links).and_return(nil)

        result = handler.send(:get_video_link_text)
        expect(result).to be_nil
      end
    end
  end
end
