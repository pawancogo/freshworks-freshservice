# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Portal::Handlers::SimpleMessageHandler, type: :unit do
  let(:params) { {} }
  let(:template_params) { { message: 'Hello from VA!' } }

  subject { described_class.new(params, template_params) }

  describe '#content' do
    it 'builds a message content hash with the given message' do
      content = subject.send(:content)

      expect(content).to eq(
        summary_text: 'Hello from VA!',
        type: 'message',
        items: []
      )
    end
  end
end
