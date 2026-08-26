# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Default do
  it 'returns default response' do
    expect(ServiceBot::ExperienceHandler::Default.new(params: {}).call).to eq({})
  end

  # Pin the GCHAT wrap branch (line 9). The Gchat controller no longer applies
  # +wrap_for_channel+, so this handler -- which is the catch-all for
  # unhandled action_ids -- has to surface a +{ view: {} }+ envelope itself,
  # otherwise FreshConnect would route an empty +{}+ as a no-op and the user
  # would see "nothing happened" on the Gchat side.
  describe 'GCHAT branch (line 9 wrap)' do
    it 'returns { view: {} } for channel_type GCHAT' do
      result = described_class.new(params: { channel_type: 'GCHAT' }).call
      expect(result).to eq(view: {})
    end

    it 'is case-insensitive on channel_type (casecmp?)' do
      %w[gchat Gchat GCHAT GChat].each do |variant|
        expect(described_class.new(params: { channel_type: variant }).call).to eq(view: {})
      end
    end

    it 'returns the bare {} for non-GCHAT channels (Slack/MS_Teams)' do
      %w[SLACK MS_TEAMS].each do |variant|
        expect(described_class.new(params: { channel_type: variant }).call).to eq({})
      end
    end

    it 'returns bare {} when channel_type is nil (does not NoMethodError on nil#casecmp?)' do
      expect(described_class.new(params: { channel_type: nil }).call).to eq({})
    end
  end
end
