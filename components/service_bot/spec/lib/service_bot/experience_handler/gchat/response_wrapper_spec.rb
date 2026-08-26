# frozen_string_literal: true

require 'spec_helper'

# The Freshconnect contract requires GChat responses to be wrapped in a +view+
# envelope. Card updates (UPDATE_MESSAGE / NEW_MESSAGE / UPDATE_USER_MESSAGE_CARDS)
# additionally carry a sibling top-level +type: 'VIEW_UPDATE'+ and the inner
# +actionResponse+ is dropped (Freshconnect re-attaches it from the top level
# and would otherwise receive a duplicated/conflicting hint). Dialog responses
# stay under +view+ only.
RSpec.describe ServiceBot::ExperienceHandler::Gchat::ResponseWrapper, type: :unit do
  describe '.wrap' do
    let(:dialog_payload) do
      {
        actionResponse: {
          type: 'DIALOG',
          dialogAction: { dialog: { body: { sections: [] } } }
        }
      }
    end

    let(:update_message_payload) do
      {
        actionResponse: { type: 'UPDATE_MESSAGE' },
        cardsV2: [{ card: { sections: [] } }]
      }
    end

    it 'wraps non-hash payloads in a +view+ envelope' do
      expect(described_class.wrap('not-a-hash')).to eq(view: 'not-a-hash')
    end

    it 'wraps dialog payloads under +view+ without a top-level type' do
      result = described_class.wrap(dialog_payload)
      expect(result).to eq(view: dialog_payload)
      expect(result).not_to have_key(:type)
    end

    it 'promotes UPDATE_MESSAGE payloads to +type: VIEW_UPDATE+ and drops actionResponse' do
      result = described_class.wrap(update_message_payload)
      expect(result[:type]).to eq('VIEW_UPDATE')
      expect(result[:view]).to eq(cardsV2: [{ card: { sections: [] } }])
      expect(result[:view]).not_to have_key(:actionResponse)
    end

    it 'promotes NEW_MESSAGE / UPDATE_USER_MESSAGE_CARDS action types too' do
      %w[NEW_MESSAGE UPDATE_USER_MESSAGE_CARDS].each do |action_type|
        payload = { actionResponse: { type: action_type }, cardsV2: [] }
        result = described_class.wrap(payload)
        expect(result[:type]).to eq('VIEW_UPDATE'), "expected VIEW_UPDATE for #{action_type}"
      end
    end

    it 'accepts string-keyed payloads (indifferent access)' do
      payload = { 'actionResponse' => { 'type' => 'UPDATE_MESSAGE' }, 'cardsV2' => [] }
      result = described_class.wrap(payload)
      expect(result[:type]).to eq('VIEW_UPDATE')
      expect(result[:view]).not_to have_key('actionResponse')
    end
  end
end
