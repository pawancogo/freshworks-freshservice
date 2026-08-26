# frozen_string_literal: true
require 'spec_helper'
describe 'teams_sr_review.json.erb' do
  context 'when conversational_support_in_msteams_channel is enabled' do
    context 'when context switch message is present in the params' do
      it 'renders template with review message and context switch message' do
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        allow(ServiceBot::ViewHelper).to receive(:random_description).and_return('Kindly double-check if I got everything right for your v6kvw0fg14dmvk2p6mcez34rfkseiv 1704865997 request. If there are any necessary corrections, please inform me.')
        template_params = { 'label_value_map' => [{ 'name' => 'sample', 'value' => 'test', 'label' => 'Sample' }, { 'name' => 'sample1', 'value' => 'test', 'label' => 'Sample1' }], 'has_fields' => true, 'item_name' => 'v6kvw0fg14dmvk2p6mcez34rfkseiv 1704865997', 'context_switch_message' => 'Context switched from channel to DM' }.with_indifferent_access
        expected_response = { 'type' => 'ADAPTIVE_CARD', 'card_info' => { 'type' => 'AdaptiveCard', '$schema' => 'http://adaptivecards.io/schemas/adaptive-card.json', 'version' => '1.2', 'msteams' => { 'width' => 'Full' }, 'body' => [{ 'type' => 'Container', 'items' => [{ 'type' => 'TextBlock', 'text' => 'Context switched from channel to DM', 'wrap' => true }] }, { 'type' => 'Container', 'items' => [{ 'type' => 'TextBlock', 'text' => 'Kindly double-check if I got everything right for your v6kvw0fg14dmvk2p6mcez34rfkseiv 1704865997 request. If there are any necessary corrections, please inform me.', 'wrap' => true }, { 'type' => 'TextBlock', 'text' => '**Sample**', 'wrap' => true }, { 'type' => 'TextBlock', 'text' => 'test', 'wrap' => true }, { 'type' => 'TextBlock', 'text' => '**Sample1**', 'wrap' => true }, { 'type' => 'TextBlock', 'text' => 'test', 'wrap' => true }] }, { 'type' => 'ColumnSet', 'columns' => [{ 'type' => 'Column', 'items' => [{ 'type' => 'TextBlock', 'text' => '*AI generated content*', 'size' => 'Small', 'horizontalAlignment' => 'Right', 'isSubtle' => true }] }] }] } }
        expect(SlackBlockKitBuilder.render(params: template_params, template: :teams_sr_review)).to eq(expected_response)
      end
    end

    context 'when context switch message is not present in the params' do
      it 'renders template with review message' do
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        allow(ServiceBot::ViewHelper).to receive(:random_description).and_return('Here\'s what I found: ****. Can I go ahead and place a request for you?')
        template_params = { 'label_value_map' => [{ 'name' => 'sample', 'value' => 'test', 'label' => 'Sample' }, { 'name' => 'sample1', 'value' => 'test', 'label' => 'Sample1' }], 'has_fields' => true, 'item_name' => 'v6kvw0fg14dmvk2p6mcez34rfkseiv 1704865997', 'context_switch_message' => nil }.with_indifferent_access
        expected_response = { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" }, "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Here's what I found: ****. Can I go ahead and place a request for you?", "wrap" => true }, { "type" => "TextBlock", "text" => "**Sample**", "wrap" => true }, { "type" => "TextBlock", "text" => "test", "wrap" => true }, { "type" => "TextBlock", "text" => "**Sample1**", "wrap" => true }, { "type" => "TextBlock", "text" => "test", "wrap" => true }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "items" => [{ "type" => "TextBlock", "text" => "*AI generated content*", "size" => "Small", "horizontalAlignment" => "Right", "isSubtle" => true }] }] }] } }
        expect(SlackBlockKitBuilder.render(params: template_params, template: :teams_sr_review)).to eq(expected_response)
      end
    end
  end

  context 'when conversational_support_in_msteams_channel is not enabled' do
    context 'when context switch message is not present in the params' do
      it 'renders template with review message' do
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(false)
        allow(ServiceBot::ViewHelper).to receive(:random_description).and_return('Here\'s what I found: ****. Can I go ahead and place a request for you?')
        template_params = { 'label_value_map' => [{ 'name' => 'sample', 'value' => 'test', 'label' => 'Sample' }, { 'name' => 'sample1', 'value' => 'test', 'label' => 'Sample1' }], 'has_fields' => true, 'item_name' => 'v6kvw0fg14dmvk2p6mcez34rfkseiv 1704865997', 'context_switch_message' => nil }.with_indifferent_access
        expected_response = { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" }, "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Here's what I found: ****. Can I go ahead and place a request for you?", "wrap" => true }, { "type" => "TextBlock", "text" => "**Sample**", "wrap" => true }, { "type" => "TextBlock", "text" => "test", "wrap" => true }, { "type" => "TextBlock", "text" => "**Sample1**", "wrap" => true }, { "type" => "TextBlock", "text" => "test", "wrap" => true }] }] } }
        expect(SlackBlockKitBuilder.render(params: template_params, template: :teams_sr_review)).to eq(expected_response)
      end
    end
  end
end
