# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Portal::MessagePayloadFactory, type: :unit do
  let(:params) { { some_key: 'some_value' } }
  let(:template_params) { { message: 'Test message' } }
  let(:template_name) { 'simple_message' }
  let(:mime_type) { 'text/md' }

  let(:mock_handler) do
    instance_double(ServiceBot::Portal::Handlers::SimpleMessageHandler, build_payload: { dummy: 'payload' })
  end

  before do
    allow(ServiceBot::Portal::IntentHandlerRegistry)
      .to receive(:fetch)
      .with(template_name.to_sym)
      .and_return(ServiceBot::Portal::Handlers::SimpleMessageHandler)

    allow(ServiceBot::Portal::Handlers::SimpleMessageHandler)
      .to receive(:new)
      .with(params, template_params, mime_type: mime_type)
      .and_return(mock_handler)
  end

  subject do
    described_class.new(
      params: params,
      template_name: template_name,
      template_params: template_params,
      mime_type: mime_type
    )
  end

  describe '#payload' do
    it 'returns the built payload from the template handler' do
      expect(subject.payload).to eq(dummy: 'payload')
    end
  end

  describe '#template_handler' do
    it 'instantiates the correct handler class from the registry' do
      handler = subject.template_handler
      expect(handler).to eq(mock_handler)
    end
  end
end
