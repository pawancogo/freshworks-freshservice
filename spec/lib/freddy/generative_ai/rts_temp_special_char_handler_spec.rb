# frozen_string_literal: true

require 'rspec'
require 'spec_helper'
RSpec.describe Freddy::GenerativeAi::RtsTempSpecialCharHandler, type: :service do
  describe '#call' do
    it 'stores message and calls RTS Sender' do
      params = {
        generated_text: 'Troubleshooting VPN issues',
        context: { context_type: 'article_suggester' }
      }
      allow(SecureRandom).to receive(:hex).and_return('dr4sd4')

      expect(Rts::Sender).to receive(:new).with(context: params[:context], message: {message_id: 'dr4sd4'}).and_call_original
      allow_any_instance_of(Rts::Sender).to receive(:call)
      Freddy::GenerativeAi::RtsTempSpecialCharHandler.new(params: params).call
    end
  end
end
