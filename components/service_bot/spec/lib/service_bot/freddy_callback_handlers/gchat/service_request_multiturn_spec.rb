# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::ServiceRequestMultiturn, type: :controller do
  def service_request_multiturn_params(options = {})
    {
      product: 'freshservice',
      advice_callback_url: 'https://example.com/answer_bot/freddy/gchat/intent',
      account_id: '1',
      group_id: '1000001738',
      query_text: 'test',
      query_text_locale: 'en',
      conversation_id: 'a14cda08-37e5-488b-8617-ff890519a727',
      message_id: '1632490670.001600',
      channel_type: 'chat',
      channel_product: 'gchat',
      channel_context: {
        user_email: @agent.email,
        channel_id: 7839866231326568286,
        channel_type: 'GCHAT',
        account_id: 26663,
        request_id: '39796dd6-a812-4c4d-a284-99f716cd1fd9',
        portal_id: 1000001738,
        recieved_at: 1632490671197,
        fs_request_id: 'ae0c2daf-ce9b-9163-92d0-b8cf2e0806c6',
        user_id: 1000036334,
        event_type: 'message_received',
        scope: options[:scope] || 'DM',
        group_id: options[:group_id] || nil,
        channel_thread_id: options[:channel_thread_id] || nil
      },
      responses: [
        {
          intent_type: 'service_request_multiturn',
          nlu_intent: 'service_items',
          intent_meta: {
            service_item_id: '123',
            status: options[:status] || 'FORM_FILLING_IN_PROGRESS',
            fields: [
              { name: 'one_piece', value: 'monkey.d.luffy' }
            ]
          },
          message_text: 'I have found these services items from my library. Please select one to proceed.'
        }
      ],
      id: 'gchat'
    }.with_indifferent_access
  end

  describe '#call' do
    before_all do
      @agent.make_current
      Account.current.main_portal_from_cache.make_current
    end

    it 'delegates to PrivateHandler when scope is DM (form filling in progress)' do
      params = service_request_multiturn_params(scope: 'DM', status: 'FORM_FILLING_IN_PROGRESS')
      private_handler_double = double('PrivateHandler', call: 'success')
      expect(ServiceBot::FreddyCallbackHandlers::Gchat::SrMultiturnIntent::PrivateHandler)
        .to receive(:new).with(params: params).and_return(private_handler_double)
      expect(private_handler_double).to receive(:call)

      described_class.new(params: params).call
    end

    context 'when scope is GROUP' do
      it 'still delegates to PrivateHandler when form_filling_in_progress?' do
        params = service_request_multiturn_params(scope: 'GROUP', status: 'FORM_FILLING_IN_PROGRESS')
        private_handler_double = double('PrivateHandler', call: 'success')
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::SrMultiturnIntent::PrivateHandler)
          .to receive(:new).with(params: params).and_return(private_handler_double)
        expect(private_handler_double).to receive(:call)

        described_class.new(params: params).call
      end

      it 'delegates to PublicHandler when not form_filling_in_progress?' do
        params = service_request_multiturn_params(scope: 'GROUP', status: 'RELEVANCE_IN_PROGRESS')
        public_handler_double = double('PublicHandler', call: 'success')
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::SrMultiturnIntent::PublicHandler)
          .to receive(:new).with(params: params).and_return(public_handler_double)
        expect(public_handler_double).to receive(:call)

        described_class.new(params: params).call
      end
    end
  end

  describe '#form_filling_in_progress?' do
    it 'returns true when first response intent_meta status is FORM_FILLING_IN_PROGRESS' do
      params = service_request_multiturn_params.merge(
        responses: [{ intent_meta: { status: 'FORM_FILLING_IN_PROGRESS' } }]
      )
      handler = described_class.new(params: params)
      expect(handler.send(:form_filling_in_progress?)).to be true
    end

    it 'returns false when first response intent_meta status is not FORM_FILLING_IN_PROGRESS' do
      params = service_request_multiturn_params.merge(
        responses: [{ intent_meta: { status: 'RELEVANCE_IN_PROGRESS' } }]
      )
      handler = described_class.new(params: params)
      expect(handler.send(:form_filling_in_progress?)).to be false
    end

    it 'returns false when responses or intent_meta is missing' do
      handler = described_class.new(params: service_request_multiturn_params.merge(responses: []))
      expect(handler.send(:form_filling_in_progress?)).to be false
    end
  end

  describe '#initialize' do
    it 'assigns params and current account' do
      @agent.make_current
      params = service_request_multiturn_params
      handler = described_class.new(params: params)
      expect(handler.instance_variable_get(:@params)).to eq(params)
      expect(handler.instance_variable_get(:@account)).to eq(Account.current)
    end
  end

  describe '#type (private)' do
    it 'returns :public for group scope when form filling is not in progress' do
      params = service_request_multiturn_params(scope: 'GROUP', status: 'RELEVANCE_IN_PROGRESS')
      handler = described_class.new(params: params)
      expect(handler.send(:type)).to eq(:public)
    end

    it 'returns :private for group scope when form filling is in progress' do
      params = service_request_multiturn_params(scope: 'GROUP', status: 'FORM_FILLING_IN_PROGRESS')
      handler = described_class.new(params: params)
      expect(handler.send(:type)).to eq(:private)
    end
  end
end
