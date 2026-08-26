# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Portal::Builders::BaseActions, type: :unit do
  subject(:builder) { described_class.new(params: input_params) }
  let(:params) { { conversation_id: 'conv_456', responses: ['foo'] } }

  let(:input_params) do
    {
      conversation_id: 'abc-123',
      responses: [{ answer: 'yes' }, { answer: 'no' }]
    }
  end

  let(:dummy_class) do
    Class.new(described_class) do
      private

      def id
        "DUMMY_ID"
      end

      def text
        "Dummy Text"
      end

      def type
        "dummy_type"
      end

      def data
        { dummy: true }
      end
    end
  end

  subject(:dummy_instance) { dummy_class.new(params: params) }

  describe '#build' do
    let(:result) { dummy_instance.build }

    it 'returns a hash with id' do
      expect(result[:id]).to eq("DUMMY_ID") # covers `"id": id`
    end

    it 'returns a hash with text' do
      expect(result[:text]).to eq("Dummy Text")
    end

    it 'returns a hash with type' do
      expect(result[:type]).to eq("dummy_type")
    end

    it 'returns a hash with data' do
      expect(result[:data]).to eq({ dummy: true })
    end
  end

  describe 'private methods' do
    it 'returns first response' do
      expect(dummy_instance.send(:first_response)).to eq('foo')
    end

    it 'returns conversation_id' do
      expect(dummy_instance.send(:conversation_id)).to eq('conv_456')
    end
  end

  describe '#id' do
    it 'raises NotImplementedError' do
      expect { builder.send(:id) }.to raise_error(NotImplementedError, /Subclasses must define `id`/)
    end
  end

  describe '#type' do
    it 'raises NotImplementedError' do
      expect { builder.send(:type) }.to raise_error(NotImplementedError, /Subclasses must define `type`/)
    end
  end

  describe '#text' do
    it 'raises NotImplementedError' do
      expect { builder.send(:text) }.to raise_error(NotImplementedError, /Subclasses must define `text`/)
    end
  end

  describe '#data' do
    it 'returns an empty hash' do
      expect(builder.send(:data)).to eq({})
    end
  end

  describe '#first_response' do
    context 'when responses are nil' do
      let(:input_params) { { conversation_id: 'abc-123' } }

      it 'returns an empty hash' do
        expect(builder.send(:first_response)).to eq({})
      end
    end
  end
end
