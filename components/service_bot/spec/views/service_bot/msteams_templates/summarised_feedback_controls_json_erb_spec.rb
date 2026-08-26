# frozen_string_literal: true
require 'spec_helper'
describe 'summarised_feedback_controls.json.erb' do

  it 'renders summarised feedback controls' do
    expect(SlackBlockKitBuilder.render(params: template_params, template: :summarised_feedback_controls)).to eq(feedback_controls)
  end

  context 'when virtual_agent_v3 is enabled' do
    it 'renders summarised feedback controls with raise ticket button' do
      allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(true)
      expect(SlackBlockKitBuilder.render(params: template_params, template: :summarised_feedback_controls)).to eq(feedback_controls_with_raise_ticket)
    end
  end

  def template_params
    { trace_id: '88fbb5b6-efdc-49ae-8b05-de19d8f3c49b', conversation_id: '391ac4a0-12ba-4e82-b455-c33948484bfd', scope: 'DM', query_text: 'printer issues' }
  end

  def feedback_controls
    { 'type' => 'ADAPTIVE_CARD', 'card_info' => { 'type' => 'AdaptiveCard', 'version' => '1.2', 'msteams' => { 'width' => 'Full' }, '$schema' => 'http://adaptivecards.io/schemas/adaptive-card.json', 'body' => [{ 'type' => 'Container', 'spacing' => 'ExtraLarge', 'items' => [{ 'type' => 'ActionSet', 'actions' => [{ 'type' => 'Action.Submit', 'title' => '👍', 'data' => { 'trace_id' => '88fbb5b6-efdc-49ae-8b05-de19d8f3c49b', 'query_text' => 'printer issues', 'channel_unique_id' => nil, 'conversation_id' => '391ac4a0-12ba-4e82-b455-c33948484bfd', 'channel_type' => nil, 'scope' => 'DM', 'data' => nil, 'context' => nil, 'is_helpful' => true, 'action_id' => 'FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES' } }, { 'type' => 'Action.Submit', 'title' => '👎', 'data' => { 'trace_id' => '88fbb5b6-efdc-49ae-8b05-de19d8f3c49b', 'query_text' => 'printer issues', 'channel_unique_id' => nil, 'conversation_id' => '391ac4a0-12ba-4e82-b455-c33948484bfd', 'channel_type' => nil, 'scope' => 'DM', 'data' => nil, 'context' => nil, 'is_helpful' => false, 'action_id' => 'FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO' } }] }], 'separator' => true, 'minHeight' => '1px', 'verticalContentAlignment' => 'Bottom' }] } }
  end

  def feedback_controls_with_raise_ticket
    { 'type' => 'ADAPTIVE_CARD', 'card_info' => { 'type' => 'AdaptiveCard', 'version' => '1.2', 'msteams' => { 'width' => 'Full' }, '$schema' => 'http://adaptivecards.io/schemas/adaptive-card.json', 'body' => [{ 'type' => 'Container', 'spacing' => 'ExtraLarge', 'items' => [{ 'type' => 'ActionSet', 'actions' => [{ 'type' => 'Action.Submit', 'title' => '👍', 'data' => { 'trace_id' => '88fbb5b6-efdc-49ae-8b05-de19d8f3c49b', 'query_text' => 'printer issues', 'channel_unique_id' => nil, 'conversation_id' => '391ac4a0-12ba-4e82-b455-c33948484bfd', 'channel_type' => nil, 'scope' => 'DM', 'data' => nil, 'context' => nil, 'is_helpful' => true, 'action_id' => 'FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES' } }, { 'type' => 'Action.Submit', 'title' => '👎', 'data' => { 'trace_id' => '88fbb5b6-efdc-49ae-8b05-de19d8f3c49b', 'query_text' => 'printer issues', 'conversation_id' => '391ac4a0-12ba-4e82-b455-c33948484bfd', 'channel_unique_id' => nil, 'channel_type' => nil, 'scope' => 'DM', 'data' => nil, 'context' => nil, 'is_helpful' => false, 'action_id' => 'FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO' } }, { 'type' => 'Action.Submit', 'title' => '🎟', 'data' => { 'msteams' => { 'type' => 'task/fetch' }, 'trace_id' => '88fbb5b6-efdc-49ae-8b05-de19d8f3c49b', 'description' => 'printer issues', 'conversation_id' => '391ac4a0-12ba-4e82-b455-c33948484bfd', 'channel_unique_id' => nil, 'action_id' => 'FS_SERVICE_BOT_MSTEAMS_CREATE_ADMISSIONS_TICKET' } }] }], 'separator' => true, 'minHeight' => '1px', 'verticalContentAlignment' => 'Bottom' }] } }
  end
end
