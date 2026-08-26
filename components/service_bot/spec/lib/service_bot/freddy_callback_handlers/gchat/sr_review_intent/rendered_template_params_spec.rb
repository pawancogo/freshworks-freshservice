# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::SrReviewIntent::RenderedTemplateParams, type: :unit do
  describe '.build' do
    it 'sets main_message from random_description when has_fields is true' do
      allow(ServiceBot::ViewHelper).to receive(:random_description).with(
        'integrations.service_bot.gchat.sr_review',
        item_name: 'Test Item'
      ).and_return('Review copy')

      base = {
        label_value_map: [{ label: 'A', value: '1' }],
        has_fields: true,
        item_name: 'Test Item'
      }.with_indifferent_access

      result = described_class.build(base)
      expect(result[:review_message]).to eq('Review copy')
      expect(result[:label_value_map]).to eq([{ 'label' => 'A', 'value' => '1' }])
      expect(result[:label_value_display_lines]).to eq(["<b>A</b>:\n 1"])
    end

    it 'sets main_message from sr_confirmation when has_fields is false' do
      allow(I18n).to receive(:t).with(
        'integrations.service_bot.gchat.sr_confirmation',
        item_name: 'Test Item'
      ).and_return('Placed request')

      base = {
        label_value_map: [],
        has_fields: false,
        item_name: 'Test Item'
      }.with_indifferent_access

      result = described_class.build(base)
      expect(result[:review_message]).to eq('Placed request')
      expect(result[:label_value_display_lines]).to eq([])
    end

    it 'normalizes non-array label_value_map to empty list' do
      allow(ServiceBot::ViewHelper).to receive(:random_description).and_return('x')
      base = { label_value_map: nil, has_fields: true, item_name: 'I' }.with_indifferent_access
      result = described_class.build(base)
      expect(result[:label_value_map]).to eq([])
      expect(result[:label_value_display_lines]).to eq([])
    end

    it 'preserves context_switch_message from input' do
      allow(ServiceBot::ViewHelper).to receive(:random_description).and_return('x')
      base = {
        has_fields: true,
        item_name: 'I',
        label_value_map: [],
        context_switch_message: 'Switch context'
      }.with_indifferent_access

      expect(described_class.build(base)[:context_switch_message]).to eq('Switch context')
    end
  end
end
