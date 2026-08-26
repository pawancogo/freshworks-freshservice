# frozen_string_literal: true
require 'spec_helper'

def sr_review_expected_output
  { text: 'Please check if I\'ve accurately documented everything for your mlsxabjcg21rj3iegin5cth3vp1mwz 1689774218 request. Inform me of any necessary corrections.', blocks: [{ type: 'section', text: { type: 'mrkdwn', text: 'Please check if I\'ve accurately documented everything for your mlsxabjcg21rj3iegin5cth3vp1mwz 1689774218 request. Inform me of any necessary corrections.' } }, { type: 'section', fields: [{ type: 'mrkdwn', text: "*Sample:*\ntest" }, { type: 'mrkdwn', text: "*Sample1:*\ntest" }] }, { type: 'divider' }] }
end

def sr_review_expected_output_with_context_switch
  { text: 'Please check if I\'ve accurately documented everything for your mlsxabjcg21rj3iegin5cth3vp1mwz 1689774218 request. Inform me of any necessary corrections.', blocks: [{ type: 'section', text: { type: 'mrkdwn', text: 'Sample, continuing the conversation from *time travelers* about this: *new query*' } }, { type: 'section', text: { type: 'mrkdwn', text: 'Please check if I\'ve accurately documented everything for your mlsxabjcg21rj3iegin5cth3vp1mwz 1689774218 request. Inform me of any necessary corrections.' } }, { type: 'section', fields: [{ type: 'mrkdwn', text: "*Sample:*\ntest" }, { type: 'mrkdwn', text: "*Sample1:*\ntest" }] }, { type: 'divider' }] }
end

describe 'sr_review.json.erb' do
  context 'when context switch message is not present' do
    it 'renders template without context switch message' do
      allow(ServiceBot::ViewHelper).to receive(:random_description).and_return('Please check if I\'ve accurately documented everything for your mlsxabjcg21rj3iegin5cth3vp1mwz 1689774218 request. Inform me of any necessary corrections.')
      template_params = { 'label_value_map' => [{ 'name' => 'sample', 'value' => 'test', 'label' => 'Sample' }, { 'name' => 'sample1', 'value' => 'test', 'label' => 'Sample1' }], 'has_fields' => true, 'item_name' => 'pt61u0lpqbu3biefkq04ab6p3fayy7 1704171464', 'context_switch_message' => nil }.with_indifferent_access
      expect(SlackBlockKitBuilder.render(params: template_params, template: :sr_review).deep_symbolize_keys).to eq(sr_review_expected_output)
    end
  end

  context 'when context switch message is present' do
    it 'renders template with context switch message' do
      allow(ServiceBot::ViewHelper).to receive(:random_description).and_return('Please check if I\'ve accurately documented everything for your mlsxabjcg21rj3iegin5cth3vp1mwz 1689774218 request. Inform me of any necessary corrections.')
      template_params = { 'label_value_map' => [{ 'name' => 'sample', 'value' => 'test', 'label' => 'Sample' }, { 'name' => 'sample1', 'value' => 'test', 'label' => 'Sample1' }], 'has_fields' => true, 'item_name' => 'pt61u0lpqbu3biefkq04ab6p3fayy7 1704171464', 'context_switch_message' => 'Sample, continuing the conversation from *time travelers* about this: *new query*' }.with_indifferent_access
      expect(SlackBlockKitBuilder.render(params: template_params, template: :sr_review).deep_symbolize_keys).to eq(sr_review_expected_output_with_context_switch)
    end
  end
end
