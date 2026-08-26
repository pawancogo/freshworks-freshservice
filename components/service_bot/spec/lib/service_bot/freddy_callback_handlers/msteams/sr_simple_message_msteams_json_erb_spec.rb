# frozen_string_literal: true
require 'spec_helper'
describe 'sr_simple_message_msteams.json.erb' do
  context 'when context switch message is present' do
    it 'renders template with multi turn message and context switch message' do
      expected_response = { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Continuing the conversation from the channel", "wrap" => true }] }, { "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "I have found these services items from my library. Please select one to proceed.1 - Windows Laptop2 - Apple MacBook", "wrap" => true }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.4", "msteams" => { "width" => "Full" } } }
      template_params = { context_switch_message: 'Continuing the conversation from the channel', multiturn_message: 'I have found these services items from my library. Please select one to proceed.1 - Windows Laptop2 - Apple MacBook' }
      expect(SlackBlockKitBuilder.render(params: template_params, template: :sr_simple_message_msteams)).to eq(expected_response)
    end
  end

  context 'when context switch message is not present' do
    it 'renders template with multi turn message' do
      expected_response = { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "I have found these services items from my library. Please select one to proceed.1 - Windows Laptop2 - Apple MacBook", "wrap" => true }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.4", "msteams" => { "width" => "Full" } } }
      template_params = { multiturn_message: 'I have found these services items from my library. Please select one to proceed.1 - Windows Laptop2 - Apple MacBook' }
      expect(SlackBlockKitBuilder.render(params: template_params, template: :sr_simple_message_msteams)).to eq(expected_response)
    end
  end
end
