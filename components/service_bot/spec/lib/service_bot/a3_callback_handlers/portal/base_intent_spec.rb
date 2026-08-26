# frozen_string_literal: true

require 'rails_helper'
require_relative '../../../../helpers/a3_static_action_params_helper'

# Minimal subclass to exercise BaseIntent private helpers
RSpec.describe ServiceBot::A3CallbackHandlers::Portal::BaseIntent, type: :unit do
  include A3StaticActionParamsHelper

  let(:subclass_instance) do
    Class.new(described_class) do
      def template_name
        :simple_message
      end

      def template_params
        {}
      end
    end
  end

  let(:ticket_data) { [sample_ticket_data] }
  let(:params) { params_with_tickets(ticket_data) }
  let(:intent) { subclass_instance.new(params: params) }

  def params_with_annotations(annotations)
    {
      product_ticket_id: '42',
      intent_params: {
        messages: [
          { message_content: { content: 'Hi' }, annotations: annotations }
        ]
      },
      metadata: {
        channel_context: {
          rts_channel: 'rts-1',
          request_id: 'req-1'
        }
      }
    }.with_indifferent_access
  end

  describe 'KNOWLEDGE_SOURCE_ANNOTATION_TYPES' do
    it 'lists supported annotation types' do
      expect(described_class::KNOWLEDGE_SOURCE_ANNOTATION_TYPES).to eq(
        %w[solution_article reference_link file]
      )
    end
  end

  describe '#knowledge_source_annotations' do
    it 'returns false when annotations are empty' do
      intent = subclass_instance.new(params: params_with_annotations([]))
      expect(intent.send(:knowledge_source_annotations)).to be false
    end

    it 'returns false when messages have no annotations key' do
      params = {
        intent_params: { messages: [{ message_content: { content: 'x' } }] },
        metadata: { channel_context: { rts_channel: 'r', request_id: '1' } }
      }.with_indifferent_access
      intent = subclass_instance.new(params: params)
      expect(intent.send(:knowledge_source_annotations)).to be false
    end

    it 'returns true for solution_article (string type)' do
      intent = subclass_instance.new(
        params: params_with_annotations([{ type: 'solution_article', data: { id: 1 } }])
      )
      expect(intent.send(:knowledge_source_annotations)).to be true
    end

    it 'returns true for solution_article (symbol type)' do
      intent = subclass_instance.new(
        params: params_with_annotations([{ type: :solution_article, data: {} }])
      )
      expect(intent.send(:knowledge_source_annotations)).to be true
    end

    it 'returns true for reference_link' do
      intent = subclass_instance.new(
        params: params_with_annotations([{ type: 'reference_link', data: { url: '/external-link' } }])
      )
      expect(intent.send(:knowledge_source_annotations)).to be true
    end

    it 'returns true for file' do
      intent = subclass_instance.new(
        params: params_with_annotations([{ type: 'file', data: { id: 'f1' } }])
      )
      expect(intent.send(:knowledge_source_annotations)).to be true
    end

    it 'returns true when any annotation is a knowledge source type' do
      intent = subclass_instance.new(
        params: params_with_annotations(
          [
            { type: 'custom_meta', data: {} },
            { type: 'reference_link', data: {} }
          ]
        )
      )
      expect(intent.send(:knowledge_source_annotations)).to be true
    end

    it 'returns false when annotations exist but none are knowledge source types' do
      intent = subclass_instance.new(
        params: params_with_annotations(
          [
            { type: 'custom_citation', data: {} },
            { type: 'other', data: {} }
          ]
        )
      )
      expect(intent.send(:knowledge_source_annotations)).to be false
    end
  end

  describe '#action_annotations' do
    it 'returns action_annotations from the message' do
      annotations = intent.send(:action_annotations)
      expect(annotations).to be_an(Array)
      expect(annotations.length).to eq(1)
    end

    context 'when action_annotations is an empty array in message' do
      let(:params) { params_with_no_annotations }

      it 'returns an empty array' do
        expect(intent.send(:action_annotations)).to eq([])
      end
    end

    context 'when action_annotations key is absent from message' do
      let(:params) { params_with_nil_annotations }

      it 'falls back to empty array via || []' do
        expect(intent.send(:action_annotations)).to eq([])
      end
    end
  end

  describe '#system_action_annotation' do
    it 'returns the annotation containing system_action_info' do
      annotation = intent.send(:system_action_annotation)
      expect(annotation.dig(:meta, :system_action_info, :id)).to eq('action-1')
    end

    context 'when no annotation has system_action_info' do
      let(:params) do
        static_action_base_params(action_annotations: [{ meta: { other: 'data' } }])
      end

      it 'returns nil' do
        expect(intent.send(:system_action_annotation)).to be_nil
      end
    end
  end

  describe '#system_action_id' do
    it 'returns the system_action_info id from the annotation' do
      expect(intent.send(:system_action_id)).to eq('action-1')
    end

    context 'when no system_action_annotation exists' do
      let(:params) { params_with_no_annotations }

      it 'returns nil' do
        expect(intent.send(:system_action_id)).to be_nil
      end
    end
  end

  describe '#parse_json_body' do
    it 'wraps a Hash with indifferent access' do
      hash_body = { status: 'open' }
      result = intent.send(:parse_json_body, hash_body)
      expect(result).to eq('status' => 'open')
      expect(result).to be_a(ActiveSupport::HashWithIndifferentAccess)
    end

    it 'parses a valid JSON string with indifferent access' do
      result = intent.send(:parse_json_body, '{ "status": "closed" }')
      expect(result).to eq('status' => 'closed')
      expect(result).to be_a(ActiveSupport::HashWithIndifferentAccess)
    end

    it 'returns a non-Hash JSON value (Array) as-is' do
      result = intent.send(:parse_json_body, '[1, 2, 3]')
      expect(result).to eq([1, 2, 3])
    end

    it 'returns nil for an invalid JSON string' do
      expect(intent.send(:parse_json_body, 'not-json{')).to be_nil
    end

    it 'returns body unchanged when it is not a String or Hash' do
      expect(intent.send(:parse_json_body, nil)).to be_nil
      expect(intent.send(:parse_json_body, 42)).to eq(42)
    end
  end
end
