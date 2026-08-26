# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFillIntent::PrivateHandler do
  before { @agent.make_current }
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def item_double(complex: false)
    double('Item', name: 'Sample', id: 1, display_id: 1, catalog_item_url: 'https://localhost.freshservice-dev.com/catalog/items/1', va_complex_form?: complex)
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
                                         'scope': options[:scope] || 'DM',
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

    context 'when scope is DM' do

      it 'skips calling sr channel scope, context switch event and context switch message builder classes' do
        payload = partial_form_payload({ item_id: item_double.id, scope: 'DM' })
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: 'success'))
        expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new).with(params: payload).never
        expect(ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope).to receive(:new).with(params: payload).and_return(double('ContextSwitchMessageBuilder', call: nil))
        expect(ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder).to receive(:new).with(params: payload).and_return(double('ContextSwitchMessageBuilder', call: nil))
        ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFillIntent::PrivateHandler.new(params: payload).call
      end
    end

    context 'when slack_dm_thread_support_enabled is enabled' do
      context 'when scope is GROUP' do
        it 'skips posting context switch event' do
          payload = partial_form_payload({ item_id: item_double.id, scope: 'GROUP' })
          allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
          expect(SidekiqWorker).not_to receive(:enqueue).with(ServiceBot::FreddyContextSwitchWorker, any_args)
          ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFillIntent::PrivateHandler.new(params: payload).call
        end
      end

      context 'when scope is DM' do
        it 'skips posting context switch event' do
          payload = partial_form_payload({ item_id: item_double.id, scope: 'DM' })
          allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
          expect(SidekiqWorker).not_to receive(:enqueue).with(ServiceBot::FreddyContextSwitchWorker, any_args)
          ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFillIntent::PrivateHandler.new(params: payload).call
        end
      end
    end

    context 'when slack_dm_thread_support_enabled is not enabled' do
      context 'when scope is GROUP' do
        it 'posts context switch event for GROUP scope' do
          payload = partial_form_payload({ item_id: item_double.id, scope: 'GROUP' })
          allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(false)
          allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
          expect(ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder).to receive(:new).with(params: payload).and_return(double('ContextSwitchMessageBuilder', call: nil))
          expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::FreddyContextSwitchWorker, any_args)
          ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFillIntent::PrivateHandler.new(params: payload).call
        end
      end
    end

    context 'when intent type is complex form' do
      it 'returns browse_service_catalog_clicked as freddy_feedback type' do
        input_params = partial_form_payload({ item_id: item_double.id, scope: 'GROUP', intent_type: 'create_service_request_complex_form' })
        allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(false)
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
        private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFillIntent::PrivateHandler.new(params: input_params)
        expect(private_handler.send(:template_params)[:freddy_feedback]).to eq(:browse_service_catalog_clicked)
      end
    end

    context 'when intent type is partial form' do
      it 'returns place_request_partial_form as freddy_feedback type' do
        input_params = partial_form_payload({ item_id: item_double.id, scope: 'GROUP' })
        allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(false)
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
        private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFillIntent::PrivateHandler.new(params: input_params)
        expect(private_handler.send(:template_params)[:freddy_feedback]).to eq(:place_request_partial_form)
      end
    end
  end

  describe '#post_form_fill_response' do
    it 'calls post_or_update_message if mee_slack_streaming is enabled' do
      @agent.make_current
      allow(Account.current).to receive(:mee_slack_streaming?).and_return(true)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFillIntent::PrivateHandler).to receive(:post_or_update_message).and_return('streaming success')
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFillIntent::PrivateHandler).to receive(:template_params).and_return({message: 'test message'})
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFillIntent::PrivateHandler.new(
        params: partial_form_payload({ item_id: item_double.id, scope: 'DM' })
      )
      expect(private_handler.call).to eq('streaming success')
    end
  end

  describe '#get_video_link_text' do
    let(:payload) { partial_form_payload({ item_id: item_double.id, scope: 'DM' }) }
    let(:handler) { ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFillIntent::PrivateHandler.new(params: payload) }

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
