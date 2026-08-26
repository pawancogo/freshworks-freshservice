# frozen_string_literal: true

require 'spec_helper'
require_relative 'portal_intent_params_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Portal::BaseIntent, type: :unit do
  include PortalIntentParamsHelper

  let(:intent_instance) { ServiceBot::FreddyCallbackHandlers::Portal::SmalltalkIntent.new(params: smalltalk_params) }

  before do
    allow(ServiceBot::Portal::MessagePayloadFactory).to receive(:new).and_return(
      instance_double(ServiceBot::Portal::MessagePayloadFactory, payload: { content: 'mocked payload' })
    )
  end

  describe '#initialize' do
    it 'sets params instance variable' do
      expect(intent_instance.instance_variable_get(:@params)).to be_a(Hash)
      expect(intent_instance.instance_variable_get(:@params)[:responses]).to be_present
    end
  end

  describe '#call' do
    it 'calls RTS push service' do
      rts_service = instance_double(ServiceBot::Rts::PushToRts)
      allow(ServiceBot::Rts::PushToRts).to receive(:new).and_return(rts_service)
      expect(rts_service).to receive(:call)

      intent_instance.call
    end
  end

  describe '#message_payload' do
    it 'creates MessagePayloadFactory with correct parameters' do
      payload_factory = instance_double(ServiceBot::Portal::MessagePayloadFactory)
      allow(payload_factory).to receive(:payload).and_return({ content: 'test' })

      expect(ServiceBot::Portal::MessagePayloadFactory).to receive(:new).with(
        params: intent_instance.instance_variable_get(:@params),
        template_name: :simple_message,
        template_params: { message: 'Hello there!' },
        mime_type: 'text/md'
      ).and_return(payload_factory)

      intent_instance.send(:message_payload)
    end
  end

  describe '#first_response' do
    it 'returns first response from params' do
      first_response = intent_instance.send(:first_response)
      expect(first_response[:intent_type]).to eq('smalltalk')
    end

    it 'returns empty hash when responses is nil' do
      instance = ServiceBot::FreddyCallbackHandlers::Portal::SmalltalkIntent.new(params: { responses: nil })
      expect(instance.send(:first_response)).to eq({})
    end
  end

  describe '#intent_meta' do
    it 'returns intent_meta from first response' do
      intent_meta = intent_instance.send(:intent_meta)
      expect(intent_meta).to eq({})
    end
  end

  describe '#message_text' do
    it 'returns message_text from first response' do
      message_text = intent_instance.send(:message_text)
      expect(message_text).to eq('Hello there!')
    end
  end

  describe 'BaseRtsPayload' do
    let(:incomplete_class) do
      Class.new do
        include ServiceBot::FreddyCallbackHandlers::Portal::BaseRtsPayload

        def initialize(params:)
          @params = params
        end
      end
    end

    it 'raises NotImplementedError when message_payload not implemented' do
      instance = incomplete_class.new(params: smalltalk_params)
      expect { instance.rts_params }.to raise_error(NotImplementedError, /must implement #message_payload/)
    end
  end

  describe 'abstract methods' do
    let(:incomplete_class) { Class.new(ServiceBot::FreddyCallbackHandlers::Portal::BaseIntent) }
    let(:incomplete_instance) { incomplete_class.new(params: smalltalk_params) }

    describe '#template_name' do
      it 'raises NotImplementedError when not implemented' do
        expect { incomplete_instance.send(:template_name) }.to raise_error(NotImplementedError, /must implement template_name/)
      end
    end

    describe '#template_params' do
      it 'raises NotImplementedError when not implemented' do
        expect { incomplete_instance.send(:template_params) }.to raise_error(NotImplementedError, /must implement template_params/)
      end
    end
  end

  describe '#mime_type' do
    it 'returns text/md' do
      expect(intent_instance.send(:mime_type)).to eq('text/md')
    end
  end

end
