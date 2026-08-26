# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Collaboration::Constants, type: :unit do
  describe 'GCHAT_TOOL' do
    it 'equals "gchat"' do
      expect(described_class::GCHAT_TOOL).to eq('gchat')
    end
  end
end
