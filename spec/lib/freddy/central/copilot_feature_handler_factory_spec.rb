# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Freddy::Central::CopilotFeatureHandlerFactory, type: :unit do
  let(:account) { instance_double(Account, id: 1) }

  before { allow(Account).to receive(:current).and_return(account) }

  describe '.handler_class' do
    it 'resolves the handler class from the short name in the registry' do
      klass = described_class.handler_class(:similar_incident_suggester)

      expect(klass).to eq(Freddy::Central::CopilotFeatureHandlers::SimilarIncidentSuggester)
    end

    it 'returns nil for an unknown handler key' do
      expect(described_class.handler_class(:unknown_feature)).to be_nil
    end
  end

  describe '.build' do
    it 'returns a handler instance for a known key' do
      handler = described_class.build(:similar_incident_suggester, account: account)

      expect(handler).to be_a(Freddy::Central::CopilotFeatureHandlers::SimilarIncidentSuggester)
    end

    it 'raises ArgumentError for unknown handler key' do
      expect do
        described_class.build(:unknown_feature, account: account)
      end.to raise_error(ArgumentError, /\[CopilotFeatureHandlerFactory\] unknown copilot feature handler/)
    end
  end
end
