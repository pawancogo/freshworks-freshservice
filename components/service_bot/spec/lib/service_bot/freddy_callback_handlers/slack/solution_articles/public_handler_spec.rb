# frozen_string_literal: true

require 'rails_helper'
require_relative '../../solution_articles_params_helpers'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PublicHandler do
  include SolutionArticlesParamsHelpers
  include SolutionsHelper

  context 'when Group consists of public articles' do
    it 'returns articles response when solution articles size is three' do
      solution_articles = create_articles(visibility: :anyone, size: 3)
      public_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PublicHandler.new(
        articles: solution_articles,
        params: article_params(input_articles: solution_articles, event_type: 'app_mention', scope: 'GROUP')
      )
      allow(SidekiqWorker).to receive(:enqueue).and_call_original
      public_handler.call
      expect(public_handler.send(:template_values)[:feedback_controls][:more_solution_articles]).to eq(false)
      expect(public_handler.send(:template_values)[:feedback_controls][:search_service_items]).to eq(true)
      expect(public_handler.send(:template_values)[:feedback_controls][:search_on_portal]).to eq(true)
    end

    it 'posts solution article suggestions, feedback controls payload successfully to channels' do
      Sidekiq::Testing.inline! do
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
        solution_articles = create_articles(visibility: :anyone, size: 3)
        public_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PublicHandler.new(
          articles: solution_articles,
          params: article_params(input_articles: solution_articles, event_type: 'app_mention', scope: 'GROUP')
        )
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return('success')
        public_handler.call
      end
    end

    it 'returns articles response when solution articles size is more than 3' do
      solution_articles = create_articles(visibility: :anyone, size: 5)
      public_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PublicHandler.new(
        articles: solution_articles,
        params: article_params(input_articles: solution_articles, size: 5, event_type: 'app_mention', scope: 'GROUP')
      )
      public_handler.call
      expect(public_handler.send(:template_values)[:feedback_controls][:more_solution_articles]).to eq(true)
      expect(public_handler.send(:template_values)[:feedback_controls][:search_service_items]).to eq(true)
      expect(public_handler.send(:template_values)[:feedback_controls][:search_on_portal]).to eq(false)

    end

    it 'returns articles response when solution articles are more than 3 for second level response' do
      solution_articles = create_articles(visibility: :anyone, size: 5)
      public_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PublicHandler.new(
        articles: solution_articles,
        params: article_params(input_articles: solution_articles, size: 5, event_type: 'app_mention', scope: 'GROUP', service_items_enabled: false)
      )
      public_handler.call
      expect(public_handler.send(:template_values)[:excluded_article_ids].size).to eq(3)
      expect(public_handler.send(:template_values)[:feedback_controls][:more_solution_articles]).to eq(false)
      expect(public_handler.send(:template_values)[:feedback_controls][:search_service_items]).to eq(false)
      expect(public_handler.send(:template_values)[:feedback_controls][:search_on_portal]).to eq(true)
    end
  end

  context 'when summarized content is present for level2' do
    it 'posts summarized summary and article links to the user' do
      input_articles = create_articles(visibility: :agents, size: 2)
      public_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PublicHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: "app_mention", scope: "GROUP", summarized_content: "this is sample summary")
      )
      final_articles = public_handler.send(:suggested_articles)
      summarized_content = public_handler.send(:summarized_content)
      expect(final_articles.size).to eq(2)
      expect(summarized_content).to eq('this is sample summary')
      public_handler.call
      expect(public_handler.send(:template_values)[:feedback_controls][:more_solution_articles]).to eq(false)
      expect(public_handler.send(:template_values)[:feedback_controls][:search_service_items]).to eq(false)
      expect(public_handler.send(:template_values)[:feedback_controls][:search_on_portal]).to eq(true)
    end
  end

  context 'when summarized content is present for level1' do
    it 'posts summarized summary and article links to the user' do
      input_articles = create_articles(visibility: :agents, size: 2)
      public_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PublicHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: true, event_type: "app_mention", scope: "GROUP", summarized_content: "this is sample summary")
      )
      final_articles = public_handler.send(:suggested_articles)
      summarized_content = public_handler.send(:summarized_content)
      expect(final_articles.size).to eq(2)
      expect(summarized_content).to eq('this is sample summary')
      public_handler.call
      expect(public_handler.send(:template_values)[:feedback_controls][:more_solution_articles]).to eq(false)
      expect(public_handler.send(:template_values)[:feedback_controls][:search_service_items]).to eq(true)
      expect(public_handler.send(:template_values)[:feedback_controls][:search_on_portal]).to eq(true)
    end
  end

  context 'when summarized content is present' do
    it 'posts summarized summary and article links to the user' do
      input_articles = create_articles(visibility: :agents, size: 2)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PublicHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: "app_mention", scope: "GROUP", summarized_content: "this is sample summary")
      )
      final_articles = private_handler.send(:suggested_articles)
      summarized_content = private_handler.send(:summarized_content)
      expect(final_articles.size).to eq(2)
      expect(summarized_content).to eq('this is sample summary')
      private_handler.call
    end
  end

  context 'when summarized content is present and conversational_support_in_slack_channel? is enabled' do
    it 'posts summarized summary and thumbs up, thumbs down buttons are present' do
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      input_articles = create_articles(visibility: :agents, size: 2)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PublicHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: "app_mention", scope: "GROUP", summarized_content: "this is sample summary")
      )
      final_articles = private_handler.send(:suggested_articles)
      summarized_content = private_handler.send(:summarized_content)
      expect(final_articles.size).to eq(2)
      expect(summarized_content).to eq('this is sample summary')
      private_handler.call
      expect(private_handler.send(:summarized_template_params)[:feedback_controls][:show_thumbs_up]).to eq(true)
      expect(private_handler.send(:summarized_template_params)[:feedback_controls][:show_thumbs_down]).to eq(true)
    end
  end

  context 'when summarized content is present and conversational_support_in_slack_channel? is disabled' do
    it 'posts summarized summary and thumbs up, thumbs down buttons' do
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(false)
      input_articles = create_articles(visibility: :agents, size: 2)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PublicHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: "app_mention", scope: "GROUP", summarized_content: "this is sample summary")
      )
      final_articles = private_handler.send(:suggested_articles)
      summarized_content = private_handler.send(:summarized_content)
      expect(final_articles.size).to eq(2)
      expect(summarized_content).to eq('this is sample summary')
      private_handler.call
      expect(private_handler.send(:template_values)[:feedback_controls][:more_solution_articles]).to eq(false)
      expect(private_handler.send(:template_values)[:feedback_controls][:search_service_items]).to eq(false)
      expect(private_handler.send(:template_values)[:feedback_controls][:search_on_portal]).to eq(true)
    end
  end

  context 'when summarized content is present and virtual_agent_v3?? is true' do
    it 'posts summarized summary and new feedback buttons' do
      allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
      input_articles = create_articles(visibility: :agents, size: 2)
      public_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PublicHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: "app_mention", scope: "GROUP", summarized_content: "this is sample summary")
      )
      allow(SidekiqWorker).to receive(:enqueue).and_call_original
      public_handler.call
    end
  end
  describe '#post_feedback_controls_in_channel' do
    let(:solution_articles) { create_articles(visibility: :anyone, size: 3) }
    let(:params) { article_params(input_articles: solution_articles, event_type: 'app_mention', scope: 'GROUP') }
    let(:public_handler) { described_class.new(articles: solution_articles, params: params) }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::Payload).to receive(:conversational_support?).and_return(true)
    end

    it 'enqueues PostAsyncMessageWorker when conditions are met' do
      allow(SidekiqWorker).to receive(:enqueue)
      expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: anything).once
      public_handler.send(:post_feedback_controls_in_channel)
    end

    it 'does not enqueue worker when va_summarize_enabled? is false' do
      allow(account).to receive(:va_summarize_enabled?).and_return(false)
      public_handler.send(:post_feedback_controls_in_channel)
      expect(SidekiqWorker).not_to receive(:enqueue)
      public_handler.send(:post_feedback_controls_in_channel)
    end

    it 'does not enqueue worker when conversational_support? is false' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::Payload).to receive(:conversational_support?).and_return(false)
      expect(SidekiqWorker).not_to receive(:enqueue)
    end
  end

  def expected_feedback_controls_payload
    { is_markdown: false, visible_to: "sample@freshservice.com", body: { "SLACK" => { "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "*If above doesn't help, you can also try below options:*" } }, { "type" => "actions", "elements" => [{ "type" => "button", "text" => { "type" => "plain_text", "emoji" => true, "text" => "Search service items" }, "value" => "{\"group_id\":1234,\"parent_thread_id\":\"1619234382.000400\",\"trace_id\":\"88fbb5b6-efdc-49ae-8b05-de19d8f3c49b\",\"query_text\":\"printer issues\",\"is_helpful\":false,\"conversation_id\":\"391ac4a0-12ba-4e82-b455-c33948484bfd\",\"freddy_ui_action\":\"search_service_item\",\"event_type\":\"app_mention\",\"markdown_text\":null}", "action_id" => "FS_SERVICE_BOT_SEARCH_SERVICE_ITEMS_IN_GROUP" }, { "type" => "button", "text" => { "type" => "plain_text", "text" => "Search on portal ↗️", "emoji" => true }, "url" => "https://localhost.freshgenie.com/support/search?conversation_id=391ac4a0-12ba-4e82-b455-c33948484bfd&feedback_property=solutions&term=printer+issues&trace_id=88fbb5b6-efdc-49ae-8b05-de19d8f3c49b" }, { "type" => "button", "text" => { "type" => "plain_text", "emoji" => true, "text" => "Raise a Ticket" }, "value" => "{\"action_id\":\"FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP\",\"group_id\":1234,\"parent_thread_id\":\"1619234382.000400\",\"trace_id\":\"88fbb5b6-efdc-49ae-8b05-de19d8f3c49b\",\"query_text\":\"printer issues\",\"is_helpful\":false,\"ask_feedback\":true,\"conversation_id\":\"391ac4a0-12ba-4e82-b455-c33948484bfd\"}", "action_id" => "FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP" }] }] } }, realm: "slack", realm_thread_id: "1619234382.000400", group_id: 1234 }
  end

  def payload_with_feedback_buttons
    { is_markdown: false, visible_to: 'sample@freshservice.com', body: { 'SLACK' => { 'blocks' => [{ 'type' => 'actions', 'elements' => [{ 'type' => 'button', 'text' => { 'type' => 'plain_text', 'emoji' => true, 'text' => ':thumbsup:' }, 'value' => '{"action_id":"FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES","group_id":1234,"parent_thread_id":"1619234382.000400","trace_id":"88fbb5b6-efdc-49ae-8b05-de19d8f3c49b","query_text":"printer issues","conversation_id":"391ac4a0-12ba-4e82-b455-c33948484bfd"}', 'action_id' => 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES' }, { 'type' => 'button', 'text' => { 'type' => 'plain_text', 'emoji' => true, 'text' => ':thumbsdown:' }, 'value' => '{"action_id":"FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO","group_id":1234,"parent_thread_id":"1619234382.000400","trace_id":"88fbb5b6-efdc-49ae-8b05-de19d8f3c49b","query_text":"printer issues","conversation_id":"391ac4a0-12ba-4e82-b455-c33948484bfd"}', 'action_id' => 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO' }, { 'type' => 'button', 'text' => { 'type' => 'plain_text', 'emoji' => true, 'text' => ':admission_tickets:' }, 'value' => '{"action_id":"FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP","group_id":1234,"parent_thread_id":"1619234382.000400","trace_id":"88fbb5b6-efdc-49ae-8b05-de19d8f3c49b","query_text":"printer issues","is_helpful":false,"ask_feedback":null,"conversation_id":"391ac4a0-12ba-4e82-b455-c33948484bfd"}', 'action_id' => 'create_ticket_servicebot' }]}]}}, realm: 'slack', realm_thread_id: '1619234382.000400', group_id: 1234}
  end

  context 'when slack_group_streaming is enabled' do
    it 'uses streaming handler to post article suggestions' do
      allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
      solution_articles = create_articles(visibility: :anyone, size: 3)
      public_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PublicHandler.new(
        articles: solution_articles,
        params: article_params(input_articles: solution_articles, event_type: 'app_mention', scope: 'GROUP')
      )
      expect(public_handler).to receive(:post_or_update_message).with(hash_including(realm: 'slack')).once
      allow(SidekiqWorker).to receive(:enqueue)
      public_handler.call
    end
  end

  describe '#reply_text' do
    context 'when summarized_content is not present' do
      it 'includes articles when suggested_articles is present' do
        solution_articles = create_articles(visibility: :anyone, size: 3)
        public_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PublicHandler.new(
          articles: solution_articles,
          params: article_params(input_articles: solution_articles, event_type: 'app_mention', scope: 'GROUP')
        )
        reply = public_handler.send(:reply_text)
        expect(reply).to be_present
        expect(reply).to include('article')
      end

      it 'handles empty suggested_articles' do
        public_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PublicHandler.new(
          articles: [],
          params: article_params(input_articles: [], event_type: 'app_mention', scope: 'GROUP')
        )
        reply = public_handler.send(:reply_text)
        expect(reply).to be_present
      end
    end
  end
end
