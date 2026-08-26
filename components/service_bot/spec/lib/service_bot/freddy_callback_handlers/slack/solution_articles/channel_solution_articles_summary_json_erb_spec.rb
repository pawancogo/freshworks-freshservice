# frozen_string_literal: true
require 'spec_helper'
describe 'channel_solution_articles_summary.json.erb' do
  def expected_response
    { 'type' => 'ADAPTIVE_CARD', 'card_info' => { 'type' => 'AdaptiveCard', 'version' => '1.2', 'msteams' => { 'width' => 'Full' }, '$schema' => 'http://adaptivecards.io/schemas/adaptive-card.json', 'body' => [{ 'type' => 'Container', 'items' => [{ 'type' => 'TextBlock', 'text' => 'sample', 'wrap' => true }] }, { 'type' => 'Container', 'spacing' => 'ExtraLarge', 'items' => [{ 'type' => 'TextBlock', 'wrap' => true, 'text' => 'Let me know if this helped. Otherwise, please provide more context or explore other options.', 'weight' => 'Bolder', 'spacing' => 'Medium' }, { 'type' => 'ActionSet', 'actions' => [{ 'type' => 'Action.Submit', 'title' => 'Search service items', 'data' => { 'msteams' => { 'type' => 'messageBack', 'displayText' => 'Search service item for "printer issues"' }, 'trace_id' => '88fbb5b6-efdc-49ae-8b05-de19d8f3c49b', 'query_text' => 'printer issues', 'excluded_ids' => nil, 'conversation_id' => '391ac4a0-12ba-4e82-b455-c33948484bfd', 'action_id' => 'FS_SERVICE_BOT_MSTEAMS_SEARCH_SERVICE_ITEMS_IN_DM', 'event_type' => nil, 'freddy_ui_action' => 'search_service_item' } }, { 'type' => 'Action.OpenUrl', 'title' => 'Search on portal ↗️', 'url' => 'https://localhost.freshgenie.com/support/search?feedback_property=solutions&term=printer+issues&trace_id=88fbb5b6-efdc-49ae-8b05-de19d8f3c49b' }, { 'type' => 'Action.Submit', 'title' => 'Raise a ticket', 'data' => { 'msteams' => { 'type' => 'task/fetch' }, 'trace_id' => '88fbb5b6-efdc-49ae-8b05-de19d8f3c49b', 'description' => 'printer issues', 'conversation_id' => '391ac4a0-12ba-4e82-b455-c33948484bfd', 'channel_unique_id' => nil, 'ask_feedback' => true, 'is_helpful' => nil, 'action_id' => 'FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_IN_DM' } }] }], 'separator' => true, 'minHeight' => '1px', 'verticalContentAlignment' => 'Bottom' }] } }
  end

  def template_without_feedbacks
    { 'type' => 'ADAPTIVE_CARD', 'card_info' => { 'type' => 'AdaptiveCard', 'version' => '1.2', 'msteams' => { 'width' => 'Full' }, '$schema' => 'http://adaptivecards.io/schemas/adaptive-card.json', 'body' => [{ 'type' => 'Container', 'items' => [{ 'type' => 'TextBlock', 'text' => 'sample', 'wrap' => true }] }] } }
  end

  def template_with_switch_message
    { 'type' => 'ADAPTIVE_CARD', 'card_info' => { 'type' => 'AdaptiveCard', 'version' => '1.2', 'msteams' => { 'width' => 'Full' }, '$schema' => 'http://adaptivecards.io/schemas/adaptive-card.json', 'body' => [{ 'type' => 'Container', 'items' => [{ 'type' => 'TextBlock', 'text' => 'Clark, continuing the conversation from Team -> General about this:ESpp', 'wrap' => true }] }, { 'type' => 'Container', 'items' => [{ 'type' => 'TextBlock', 'text' => 'sample', 'wrap' => true }] }] } }
  end

  def template_with_generated_by_ai_footer_message
    { 'type' => 'ADAPTIVE_CARD', "card_info" => { "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "body" => [{ "items" => [{ "text" => "Clark, continuing the conversation from Team -> General about this:ESpp", "type" => "TextBlock", "wrap" => true }], "type" => "Container" }, { "items" => [{ "text" => "sample", "type" => "TextBlock", "wrap" => true }], "type" => "Container" }, { "columns" => [{ "items" => [{ "horizontalAlignment" => "Right", "isSubtle" => true, "size" => "Small", "text" => "*AI generated content*", "type" => "TextBlock" }], "type" => "Column" }], "type" => "ColumnSet" }], "msteams" => { "width" => "Full" }, "type" => "AdaptiveCard", "version" => "1.2" } }
  end

  it 'renders summary template with summary' do
    template_params = { message: I18n.t('answer_bot.slack.let_me_know'), spacing: 'ExtraLarge', feedback_meta: { account_id: 1, trace_id: '88fbb5b6-efdc-49ae-8b05-de19d8f3c49b', is_helpful: false, query_text: 'printer issues', keyword_query: 'printer issues', search_on_portal_url: 'https://localhost.freshgenie.com/support/search?feedback_property=solutions&term=printer+issues&trace_id=88fbb5b6-efdc-49ae-8b05-de19d8f3c49b', scope: 'DM', conversation_id: '391ac4a0-12ba-4e82-b455-c33948484bfd', raise_ticket: 'FS_SERVICE_BOT_MSTEAMS_RAISE_A_TICKET_IN_DM', place_request_action_id: 'FS_SERVICE_BOT_MSTEAMS_PLACE_SERVICE_REQUEST_IN_DM', account_domain: 'https://localhost.freshgenie.com' }, read_full_article: 'Read full article', few_articles_related_to_query: 'Here are a few article(s) related to your query', search_service_items: 'Search service items', above_doesnt_help_you_can_try: 'If above doesn\'t help, you can also try below options:', raise_a_ticket: 'Raise a ticket', search_for_service_items: 'Search service item for "printer issues"', search_solution_article: 'Search solution articles', place_request: 'Place Request', search_for_solution_article: 'Search solution article for "printer issues"', more_solution_articles: '📖​  More solution articles', more_service_items: '📦  More service items', show_more_solution_articles: 'Showing more solution articles for your query', show_more_service_items: 'Showing more service items for your query', search_on_portal: 'Search on portal ↗️', feedback_controls: { more_solution_articles: false, search_on_portal: true, search_service_items: true, ask_feedback: true }, excluded_article_ids: [495, 496, 497, 498, 499, 494], summarized_content: 'sample' }
    expect(SlackBlockKitBuilder.render(params: template_params, template: :channel_solution_articles_summary)).to eq(expected_response)
  end

  it 'renders summary template without feedbacks' do
    template_params = { summarized_content: 'sample', message: 'Let me know if this helped. Otherwise, please provide more context or explore other options.', spacing: 'ExtraLarge' }
    allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
    expect(SlackBlockKitBuilder.render(params: template_params, template: :channel_solution_articles_summary)).to eq(template_without_feedbacks)
  end

  it 'renders summary template with context switch message' do
    template_params = { context_switch_message: 'Clark, continuing the conversation from Team -> General about this:ESpp', summarized_content: 'sample', message: 'Let me know if this helped. Otherwise, please provide more context or explore other options.', spacing: 'ExtraLarge' }
    allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
    expect(SlackBlockKitBuilder.render(params: template_params, template: :channel_solution_articles_summary)).to eq(template_with_switch_message)
  end

  it 'renders summary template with generated by AI message' do
    template_params = { context_switch_message: 'Clark, continuing the conversation from Team -> General about this:ESpp', summarized_content: 'sample', message: 'Let me know if this helped. Otherwise, please provide more context or explore other options.', spacing: 'ExtraLarge', show_ai_disclaimer: true }
    allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
    expect(SlackBlockKitBuilder.render(params: template_params, template: :channel_solution_articles_summary)).to eq(template_with_generated_by_ai_footer_message)
  end

  context 'when show_citations is true and virtual_agent_v3 is enabled' do
    it 'adds citation links to the summary' do
      allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(true)
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
      allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
      expected_response = { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "version" => "1.2", "msteams" => { "width" => "Full" }, "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "sample", "wrap" => true }] }, { "type" => "Container", "separator" => true, "spacing" => "ExtraLarge", "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "id" => "view_more", "selectAction" => { "type" => "Action.ToggleVisibility", "title" => "View Sources", "targetElements" => %w[article_citations external_citations] }, "verticalContentAlignment" => "Center", "items" => [{ "type" => "TextBlock", "horizontalAlignment" => "Left", "color" => "Accent", "text" => "View Sources", "wrap" => true }], "horizontalAlignment" => "Left" }] }], "style" => "emphasis", "bleed" => true }, { "type" => "Container", "items" => [{ "type" => "Container", "separator" => true, "id" => "article_citations", "isVisible" => false, "items" => [{ "type" => "TextBlock", "text" => "​📖​ [Article 1](https://example.com/article1?trace_id=12345&conversation_id=12345)", "size" => "Medium" }, { "type" => "TextBlock", "text" => "​📖​ [Article 2](https://example.com/article2)", "size" => "Medium" }], "verticalContentAlignment" => "Center" }], "minHeight" => "1px", "verticalContentAlignment" => "Center" }] } }
      template_params = { summarized_content: 'sample', solution_articles: [{ id: 1, title: 'Article 1', url: 'https://example.com/article1' }, { id: 2, title: 'Article 2', url: 'https://example.com/article2', external_article: true }], show_citations: true, conversation_id: '12345', trace_id: '12345' }.with_indifferent_access
      expect(SlackBlockKitBuilder.render(params: template_params, template: :channel_solution_articles_summary)).to eq(expected_response)
    end
  end

  context 'when external articles are present' do
    it 'adds external citation links to the summary' do
      allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(true)
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
      allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
      expected_response = { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "version" => "1.2", "msteams" => { "width" => "Full" }, "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "body" => [{ "items" => [{ "text" => "sample", "type" => "TextBlock", "wrap" => true }], "type" => "Container" }, { "bleed" => true, "items" => [{ "columns" => [{ "horizontalAlignment" => "Left", "id" => "view_more", "items" => [{ "color" => "Accent", "horizontalAlignment" => "Left", "text" => "View Sources", "type" => "TextBlock", "wrap" => true }], "selectAction" => { "targetElements" => %w[article_citations external_citations], "title" => "View Sources", "type" => "Action.ToggleVisibility" }, "type" => "Column", "verticalContentAlignment" => "Center" }], "type" => "ColumnSet" }], "separator" => true, "spacing" => "ExtraLarge", "style" => "emphasis", "type" => "Container" }, { "items" => [{ "id" => "external_citations", "isVisible" => false, "items" => [{ "size" => "Medium", "text" => "​📖​ [SharePoint Article](https://sharepoint.com/article/1)", "type" => "TextBlock" }], "separator" => true, "type" => "Container", "verticalContentAlignment" => "Center" }], "minHeight" => "1px", "type" => "Container", "verticalContentAlignment" => "Center" }] } }
      template_params = { summarized_content: 'sample', external_articles: [{ title_text: 'SharePoint Article', document_uri: 'https://sharepoint.com/article/1', 'source_type': 'external' }], show_citations: true, conversation_id: '12345', trace_id: '12345' }.with_indifferent_access
      expect(SlackBlockKitBuilder.render(params: template_params, template: :channel_solution_articles_summary)).to eq(expected_response)
    end
  end
end
