# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Account, type: :model do
  describe '#copilot_sidebar_enabled?' do
    let(:account) { Account.new }

    before do
      allow(account).to receive(:ai_copilot_sts_geo_slider?).and_return(true)
      allow(FreddyConfigs).to receive(:similar_incident_suggester_enabled?).and_return(true)
      allow(FreddyConfigs).to receive(:geo_limitation_consent?).and_return(true)
      allow(FreddyConfigs).to receive(:sts_onboarded?).and_return(true)
    end

    it 'returns true when STS geo slider, similar incident, geo consent, and STS onboarded are all enabled' do
      expect(account.copilot_sidebar_enabled?).to eq(true)
    end

    it 'returns false when ai_copilot_sts_geo_slider? is false' do
      allow(account).to receive(:ai_copilot_sts_geo_slider?).and_return(false)
      expect(account.copilot_sidebar_enabled?).to eq(false)
    end

    it 'returns false when similar_incident_suggester_enabled? is false' do
      allow(FreddyConfigs).to receive(:similar_incident_suggester_enabled?).and_return(false)
      expect(account.copilot_sidebar_enabled?).to eq(false)
    end

    it 'returns false when geo_limitation_consent? is false' do
      allow(FreddyConfigs).to receive(:geo_limitation_consent?).and_return(false)
      expect(account.copilot_sidebar_enabled?).to eq(false)
    end

    it 'returns false when sts_onboarded? is false' do
      allow(FreddyConfigs).to receive(:sts_onboarded?).and_return(false)
      expect(account.copilot_sidebar_enabled?).to eq(false)
    end
  end
end
