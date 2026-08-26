# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent, type: :unit do
  let(:params) do
    {
      conversation_id: 'conv_123',
      message_id: 'msg_123',
      responses: [
        {
          intent_meta: {
            articles: [{ id: 1, source_type: 'internal' }],
            status: 'SUCCESS'
          }
        }
      ]
    }.with_indifferent_access
  end

  subject(:intent_handler) { described_class.new(params: params) }

  before do
    allow(ServiceBot::Intents::SolutionArticles)
      .to receive(:new)
      .and_return(double('SolutionArticles', process: double('Relation', joins: double(where: double(exists?: false)))))
  end

  describe '#type' do
    context 'when mee_channel_sa_intent_disabled? is true and group_scope? is true' do
      let(:mock_account) { double('Account', mee_channel_sa_intent_disabled?: true) }

      before do
        # Return the mock account whenever Account.current is called
        allow(Account).to receive(:current).and_return(mock_account)
        # Force group scope true to trigger the early return
        allow(intent_handler).to receive(:group_scope?).and_return(true)
      end

      it 'returns :public (covers early return line 44)' do
        result = intent_handler.send(:type)
        expect(result).to eq(:public)
      end
    end

    context 'when mee_channel_sa_intent_disabled? is false or not group scope' do
      before do
        allow(Account).to receive(:current).and_return(double('Account', mee_channel_sa_intent_disabled?: false))
        allow(intent_handler).to receive(:group_scope?).and_return(false)
        allow(intent_handler).to receive(:dm_scope?).and_return(false)
      end

      it 'falls back to default :public branch' do
        expect(intent_handler.send(:type)).to eq(:public)
      end
    end
  end
end
