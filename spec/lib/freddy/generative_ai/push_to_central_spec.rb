# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Freddy::GenerativeAi::PushToCentral, type: :unit do
  describe '#call' do
    context 'when called' do
      it 'calls safe_send with central payload version from Central::RuleSetConstant' do
        agent = instance_double('Agent', collect_properties_v2: {})
        model_properties = instance_double('ModelProperties')
        allow(User).to receive(:current).and_return(agent)
        allow(agent).to receive(:safe_send).with(
          :push_to_central_v2,
          hash_including(
            central_properties: model_properties,
            payload_type: 'freddy_copilot_usage_activity',
            payload_version: ::Central::RuleSetConstant::PAYLOAD_VERSION[:freddy_copilot_usage_activity]
          )
        ).and_return(nil)

        described_class.new(model_properties: model_properties).call
      end
    end
  end
end
