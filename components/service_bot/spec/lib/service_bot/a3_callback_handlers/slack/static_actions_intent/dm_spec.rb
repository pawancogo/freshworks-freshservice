# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::StaticActionsIntent::Dm, type: :unit do
  let(:user) { instance_double(User, name: 'Pat Agent') }
  let(:params) do
    {
      product_ticket_id: 'pt',
      intent_params: { messages: [{ message_content: { content: 'c' } }] },
      metadata: {
        channel_context: {
          conversation_id: 'cv',
          message_id: 'msg-1',
          markdown_text: 'original query'
        }
      }
    }.with_indifferent_access
  end

  before do
    allow(Account).to receive(:current).and_return(instance_double(Account, id: 1))
    allow(User).to receive(:current).and_return(user)
    allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(double(dm_payload: { d: 1 }))
  end

  describe '#call' do
    it 'posts goto_home_page DM with template params built from context' do
      intent = described_class.new(params: params)
      tpl = intent.send(:template_params)

      expect(tpl[:user_name]).to eq('Pat Agent')
      expect(tpl[:trace_id]).to eq('msg-1')
      expect(tpl[:query_text]).to eq('original query')
      expect(tpl[:conversation_id]).to eq('cv')

      post_double = instance_double(ServiceBot::Actions::PostMessage, call: true)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { d: 1 }).and_return(post_double)

      intent.call
    end
  end
end
