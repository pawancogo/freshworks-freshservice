# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::ExperienceHandler::Gchat::CardClickPayload, type: :unit do
  let(:json_value) { { 'approval_id' => 62_995, 'message_approval_ids' => [62_995] } }
  let(:json_string) { json_value.to_json }

  describe '.raw_json_string' do
    context 'when action_block.payload is absent' do
      it 'returns nil' do
        expect(described_class.raw_json_string({})).to be_nil
      end
    end

    context 'when action.parameters carries the value (initial click / SUBMIT_DIALOG action form)' do
      let(:params) do
        {
          'action_block' => {
            'payload' => {
              'action' => {
                'parameters' => [{ 'key' => 'value', 'value' => json_string }]
              }
            }
          }
        }
      end

      it 'reads the first parameter value' do
        expect(described_class.raw_json_string(params)).to eq(json_string)
      end
    end

    context 'when only common.parameters.value is present (SUBMIT_DIALOG hash form)' do
      let(:params) do
        {
          'action_block' => {
            'payload' => {
              'common' => { 'parameters' => { 'value' => json_string } }
            }
          }
        }
      end

      it 'falls back to the common.parameters.value slot' do
        expect(described_class.raw_json_string(params)).to eq(json_string)
      end
    end

    context 'when both shapes are present' do
      let(:params) do
        {
          'action_block' => {
            'payload' => {
              'action' => { 'parameters' => [{ 'key' => 'value', 'value' => '{"winner":"action"}' }] },
              'common' => { 'parameters' => { 'value' => '{"winner":"common"}' } }
            }
          }
        }
      end

      it 'prefers action.parameters over common.parameters' do
        parsed = JSON.parse(described_class.raw_json_string(params))
        expect(parsed['winner']).to eq('action')
      end
    end
  end

  describe '.parse' do
    it 'returns the parsed hash for a well-formed payload' do
      params = {
        'action_block' => {
          'payload' => {
            'action' => { 'parameters' => [{ 'key' => 'value', 'value' => json_string }] }
          }
        }
      }
      expect(described_class.parse(params)).to eq(json_value)
    end

    it 'returns an empty hash when the payload is missing' do
      expect(described_class.parse({})).to eq({})
    end

    it 'returns an empty hash on malformed JSON (does not raise)' do
      params = {
        'action_block' => {
          'payload' => {
            'action' => { 'parameters' => [{ 'key' => 'value', 'value' => '{not-json' }] }
          }
        }
      }
      expect(described_class.parse(params)).to eq({})
    end

    it 'returns an empty hash when the raw value is blank' do
      params = {
        'action_block' => {
          'payload' => {
            'action' => { 'parameters' => [{ 'key' => 'value', 'value' => '' }] }
          }
        }
      }
      expect(described_class.parse(params)).to eq({})
    end
  end
end
