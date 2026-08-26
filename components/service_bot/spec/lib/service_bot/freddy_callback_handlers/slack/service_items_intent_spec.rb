# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::ServiceItemsIntent, type: :unit do
  let(:params) do
    {
      conversation_id: 'conv_001',
      message_id: 'msg_001',
      responses: [
        {
          intent_meta: {
            service_items: [{ id: 1, name: 'Reset Password' }]
          }
        }
      ]
    }.with_indifferent_access
  end

  subject(:intent_handler) { described_class.new(params: params) }

  before do
    # Mock the ServiceItems intent processor
    allow(ServiceBot::Intents::ServiceItems)
      .to receive(:new)
      .and_return(double('ServiceItems', process: double(private_items_present?: false)))
  end

  describe '#type' do
    context 'when mee_channel_form_filling_disabled? is true and group_scope? is true' do
      before do
        allow(Account).to receive(:current).and_return(double('Account',
          mee_channel_form_filling_disabled?: true
        ))
        allow(intent_handler).to receive(:group_scope?).and_return(true)
      end

      it 'returns :public (covers early return line)' do
        expect(intent_handler.send(:type)).to eq(:public)
      end
    end

    context 'when form filling is enabled or not in group scope' do
      before do
        allow(Account).to receive(:current).and_return(double('Account',
          mee_channel_form_filling_disabled?: false
        ))
        allow(intent_handler).to receive(:group_scope?).and_return(false)
        allow(intent_handler).to receive(:dm_scope?).and_return(false)
      end

      it 'falls back to other conditions (returns :public by default)' do
        expect(intent_handler.send(:type)).to eq(:public)
      end
    end
  end
end
