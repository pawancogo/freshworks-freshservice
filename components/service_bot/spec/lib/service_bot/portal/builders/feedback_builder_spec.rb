# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Portal::Builders::FeedbackBuilder, type: :unit do
  subject(:builder) { described_class.new(params: params, template_params: template_params) }

  let(:params) { { conversation_id: '123' } }

  describe '#build' do
    context 'when template_params does not contain :feedback' do
      let(:template_params) { {} }

      it 'returns { feedback: { enabled: false } }' do
        expect(builder.build).to eq({ feedback: { enabled: false } })
      end
    end

    context 'when template_params is nil' do
      let(:template_params) { nil }

      it 'returns { feedback: { enabled: false } }' do
        expect(builder.build).to eq({ feedback: { enabled: false } })
      end
    end

    context 'when feedback is :feedback_and_raise_ticket' do
      let(:template_params) { { feedback: :feedback_and_raise_ticket } }

      it 'includes thumbs actions and raise ticket action' do
        expect(builder.build[:feedback][:actions].size).to eq(2)
        expect(builder.build[:feedback][:actions]).to all(be_a(Hash))
      end
    end

    context 'when feedback is :raise_ticket_only' do
      let(:template_params) { { feedback: :raise_ticket_only } }

      it 'includes only raise ticket action' do
        result = builder.build
        expect(result[:feedback][:actions].size).to eq(0)
      end
    end

    context 'when feedback is :feedback_only' do
      let(:template_params) { { feedback: :feedback_only } }

      it 'includes only thumbs actions' do
        result = builder.build
        expect(result[:feedback][:actions].size).to eq(2)
        expect(result[:feedback][:actions]).to all(include(:id, :type, :text, :data))
      end

      it 'includes conversation_id in each action data' do
        result = builder.build
        result[:feedback][:actions].each do |action|
          expect(action[:data][:conversation_id]).to eq('123')
        end
      end
    end

    context 'when reply_contents has button_options with payload' do
      let(:template_params) { { feedback: :feedback_only } }
      let(:button_payload) do
        {
          refIds: %w[ref-1 ref-2],
          responseId: 'resp-123',
          userQuery: 'how to reset?',
          uuid: 'uuid-456'
        }
      end
      let(:params) do
        {
          conversation_id: '123',
          reply_contents: [
            {
              type: 'button_options',
              data: {
                template_type: 'collection',
                selection_type: 'single',
                sections: [
                  {
                    name: 'options',
                    contents: [
                      { label: 'Yes', alias: 'Yes', payload: button_payload },
                      { label: 'No', alias: 'No', payload: button_payload }
                    ]
                  }
                ]
              }
            }
          ]
        }
      end

      it 'merges payload into both button action data' do
        result = builder.build
        result[:feedback][:actions].each do |action|
          data = action[:data].with_indifferent_access

          expect(data[:conversation_id]).to eq('123')
          expect(data[:refIds]).to eq(%w[ref-1 ref-2])
          expect(data[:responseId]).to eq('resp-123')
          expect(data[:userQuery]).to eq('how to reset?')
          expect(data[:uuid]).to eq('uuid-456')
        end
      end
    end

    context 'when reply_contents is blank' do
      let(:template_params) { { feedback: :feedback_only } }
      let(:params) { { conversation_id: '123', reply_contents: [] } }

      it 'builds actions with only conversation_id in data' do
        result = builder.build
        result[:feedback][:actions].each do |action|
          expect(action[:data].keys).to contain_exactly(:conversation_id)
        end
      end
    end

    context 'when reply_contents has no button_options type' do
      let(:template_params) { { feedback: :feedback_only } }
      let(:params) do
        {
          conversation_id: '123',
          reply_contents: [{ type: 'other', data: {} }]
        }
      end

      it 'builds actions with only conversation_id in data' do
        result = builder.build
        result[:feedback][:actions].each do |action|
          expect(action[:data].keys).to contain_exactly(:conversation_id)
        end
      end
    end
  end
end
