# frozen_string_literal: true

require 'spec_helper'

# +ModalStateHelper+ is included by Slack experience handlers (and a few cross-channel ones via
# +SolutionSuggestionsFeedback+) to read state out of the various block_actions / view_submission
# payload shapes Slack sends. Tests here cover the +button_action_value+ + +gchat_card_parameter_json+
# branches, since those are the load-bearing entry points used by GChat experience handlers via the
# shared +preserved_context+ helper.
RSpec.describe ServiceBot::ExperienceHandler::Slack::ModalStateHelper, type: :unit do
  let(:includer_class) do
    Class.new do
      include ServiceBot::ExperienceHandler::Slack::ModalStateHelper

      def initialize(params)
        @params = params
      end
    end
  end

  describe '#button_action_value (private)' do
    context 'when channel_type is SLACK with a Slack actions[0].value JSON string' do
      it 'parses and returns the value hash' do
        params = {
          channel_type: 'SLACK',
          action_block: {
            payload: { actions: [{ value: '{"trace_id":"t1","conversation_id":"c1"}' }] }
          }
        }.with_indifferent_access
        expect(includer_class.new(params).send(:button_action_value)).to eq('trace_id' => 't1', 'conversation_id' => 'c1')
      end
    end

    context 'when actions[0].value JSON is malformed' do
      # Production must never raise back to the controller — a bad payload should drop us into the
      # empty-context fallback so the user sees a generic flow instead of a 500.
      it 'returns {}' do
        params = {
          channel_type: 'SLACK',
          action_block: { payload: { actions: [{ value: 'not-json' }] } }
        }.with_indifferent_access
        expect(includer_class.new(params).send(:button_action_value)).to eq({})
      end
    end

    context 'when there are no actions and channel_type is not GCHAT' do
      it 'returns {}' do
        params = {
          channel_type: 'SLACK',
          action_block: { payload: {} }
        }.with_indifferent_access
        expect(includer_class.new(params).send(:button_action_value)).to eq({})
      end
    end

    context 'when channel_type is GCHAT' do
      # On GChat, value comes from a CardClickPayload-encoded button parameter, not from
      # actions[0].value. The helper delegates the lookup to +CardClickPayload.raw_json_string+.
      it 'parses the JSON returned by CardClickPayload.raw_json_string' do
        params = { channel_type: 'GCHAT', action_block: {} }.with_indifferent_access
        json = '{"trace_id":"trace-g","conversation_id":"conv-g"}'
        expect(ServiceBot::ExperienceHandler::Gchat::CardClickPayload).to receive(:raw_json_string).with(params).and_return(json)
        expect(includer_class.new(params).send(:button_action_value)).to eq('trace_id' => 'trace-g', 'conversation_id' => 'conv-g')
      end

      it 'returns {} when CardClickPayload.raw_json_string is blank (no payload found)' do
        params = { channel_type: 'GCHAT', action_block: {} }.with_indifferent_access
        expect(ServiceBot::ExperienceHandler::Gchat::CardClickPayload).to receive(:raw_json_string).with(params).and_return(nil)
        expect(includer_class.new(params).send(:button_action_value)).to eq({})
      end

      it 'returns {} on JSON::ParserError so a corrupt GChat payload does not crash the request' do
        params = { channel_type: 'GCHAT', action_block: {} }.with_indifferent_access
        allow(ServiceBot::ExperienceHandler::Gchat::CardClickPayload).to receive(:raw_json_string).and_return('{not-json')
        expect(includer_class.new(params).send(:button_action_value)).to eq({})
      end
    end
  end

  describe '#gchat_card_parameter_json (private)' do
    it 'returns nil for non-GCHAT channels (Slack should fall back to actions[0].value)' do
      params = { channel_type: 'SLACK', action_block: {} }.with_indifferent_access
      expect(includer_class.new(params).send(:gchat_card_parameter_json)).to be_nil
    end

    it 'delegates to CardClickPayload.raw_json_string for GCHAT' do
      params = { channel_type: 'GCHAT', action_block: {} }.with_indifferent_access
      expect(ServiceBot::ExperienceHandler::Gchat::CardClickPayload).to receive(:raw_json_string).with(params).and_return('{"k":1}')
      expect(includer_class.new(params).send(:gchat_card_parameter_json)).to eq('{"k":1}')
    end

    it 'is case-sensitive on the channel_type marker (only the canonical "GCHAT" routes through CardClickPayload)' do
      # The helper compares with ==, not casecmp?, so a lowercase value should be treated as non-GChat.
      params = { channel_type: 'gchat', action_block: {} }.with_indifferent_access
      expect(ServiceBot::ExperienceHandler::Gchat::CardClickPayload).not_to receive(:raw_json_string)
      expect(includer_class.new(params).send(:gchat_card_parameter_json)).to be_nil
    end
  end
end
