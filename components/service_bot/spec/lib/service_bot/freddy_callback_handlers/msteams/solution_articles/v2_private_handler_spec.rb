# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../freddy_callback_handlers/solution_articles_params_helpers.rb'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V2PrivateHandler do
  include SolutionArticlesParamsHelpers
  include SolutionsHelper

  context 'When conversational_support is disabled' do
    before do
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(false)
    end
    context 'when results not affected by ACL' do

      it 'returns the articles response when solution articles are more than 3' do
        @agent.make_current
        Account.current.main_portal_from_cache.make_current
        articles = create_articles(size: 5)
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V2PrivateHandler.new(articles: articles, params: article_params(size: 5, scope: 'DM'))
        template_values = solution_articles_intent.send(:template_values)
        solution_articles_intent.call
        expect(template_values.dig(:solution_articles).size).to eq(3)
        expect(template_values.dig(:feedback_controls, :search_service_items)).to be true
        expect(template_values.dig(:feedback_controls, :more_solution_articles)).to be true
        expect(template_values.dig(:feedback_controls, :search_on_portal)).to be false
      end

      it 'returns the articles response when solution articles are equal to 3' do
        @agent.make_current
        Account.current.main_portal_from_cache.make_current
        articles = create_articles(size: 3)
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V2PrivateHandler.new(articles: articles, params: article_params(size: 3, scope: 'DM'))
        template_values = solution_articles_intent.send(:template_values)
        solution_articles_intent.call
        expect(template_values.dig(:solution_articles).size).to eq(3)
        expect(template_values.dig(:feedback_controls, :search_service_items)).to be true
        expect(template_values.dig(:feedback_controls, :more_solution_articles)).to be false
        expect(template_values.dig(:feedback_controls, :search_on_portal)).to be true
      end

      it 'returns the articles response when solution articles are less than 3' do
        @agent.make_current
        Account.current.main_portal_from_cache.make_current
        articles = create_articles(size: 2)
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V2PrivateHandler.new(articles: articles, params: article_params(size: 2, scope: 'DM'))
        template_values = solution_articles_intent.send(:template_values)
        solution_articles_intent.call
        expect(template_values.dig(:solution_articles).size).to eq(2)
        expect(template_values.dig(:feedback_controls, :search_service_items)).to be true
        expect(template_values.dig(:feedback_controls, :more_solution_articles)).to be false
        expect(template_values.dig(:feedback_controls, :search_on_portal)).to be true
      end

      it 'returns the articles response when solution articles are more than 3 for second level response' do
        @agent.make_current
        Account.current.main_portal_from_cache.make_current
        articles = create_articles(size: 5)
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V2PrivateHandler.new(articles: articles, params: article_params(service_items_enabled: false, scope: 'DM'))
        template_values = solution_articles_intent.send(:template_values)
        solution_articles_intent.call
        expect(template_values.dig(:solution_articles).size).to eq(3)
        expect(template_values.dig(:feedback_controls, :search_service_items)).to be false
        expect(template_values.dig(:feedback_controls, :more_solution_articles)).to be false
        expect(template_values.dig(:feedback_controls, :search_on_portal)).to be true
      end
    end

    context 'when results affected by ACL' do
      it 'render 3 articles found after acl' do
        @agent.make_current
        Account.current.main_portal_from_cache.make_current
        articles = create_articles(size: 4)
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V2PrivateHandler.new(articles: articles, params: article_params(input_articles: create_articles(size: 5), scope: 'DM'))
        template_values = solution_articles_intent.send(:template_values)
        solution_articles_intent.call
        expect(template_values.dig(:solution_articles).size).to eq(3)
        expect(template_values.dig(:feedback_controls, :search_service_items)).to be true
        expect(template_values.dig(:feedback_controls, :more_solution_articles)).to be true
        expect(template_values.dig(:feedback_controls, :search_on_portal)).to be false
      end

      it 'render 2 articles found after acl' do
        @agent.make_current
        Account.current.main_portal_from_cache.make_current
        articles = create_articles(size: 2)
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V2PrivateHandler.new(articles: articles, params: article_params(input_articles: create_articles(size: 5), scope: 'DM'))
        template_values = solution_articles_intent.send(:template_values)
        solution_articles_intent.call
        expect(template_values.dig(:solution_articles).size).to eq(2)
        expect(template_values.dig(:feedback_controls, :search_service_items)).to be true
        expect(template_values.dig(:feedback_controls, :more_solution_articles)).to be false
        expect(template_values.dig(:feedback_controls, :search_on_portal)).to be true
      end
    end

    context 'when scope is dm' do
      it 'calls posts message once' do
        @agent.make_current
        Account.current.main_portal_from_cache.make_current
        articles = create_articles(size: 5)
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V2PrivateHandler.new(articles: articles, params: article_params(scope: 'DM', size: 5))
        solution_articles_intent.call
      end
    end

    context 'when scope is GROUP' do
      it 'calls post message twice' do
        @agent.make_current
        Account.current.main_portal_from_cache.make_current
        articles = create_articles(size: 5)
        post_message_count = 0
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call) { post_message_count += 1 }
        solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V2PrivateHandler.new(articles: articles, params: article_params(scope: 'GROUP', size: 5))
        solution_articles_intent.call
        expect(post_message_count).to eq(2)
      end
    end

    context 'returns summarized content and articles are present' do
      it 'returns summarized content and articles links' do
        @agent.make_current
        Account.current.main_portal_from_cache.make_current
        articles = create_articles(size: 2)
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V2PrivateHandler.new(articles: articles, params: article_params(input_articles: create_articles(size: 5), scope: 'DM', summarized_content: 'sample'))
        template_values = solution_articles_intent.send(:template_values)
        solution_articles_intent.call
        expect(template_values.dig(:solution_articles).size).to eq(2)
        expect(template_values.dig(:feedback_controls, :search_service_items)).to be true
        expect(template_values.dig(:feedback_controls, :more_solution_articles)).to be false
        expect(template_values.dig(:feedback_controls, :search_on_portal)).to be true
      end
    end
  end

  context 'When conversational_support is enabled' do
    before do
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      @agent.make_current
    end
    it 'post summarised controls without feedback controls' do
      Account.current.main_portal_from_cache.make_current
      articles = create_articles(size: 2)
      solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V2PrivateHandler.new(articles: articles, params: article_params(input_articles: create_articles(size: 5), scope: 'DM', summarized_content: 'sample', summarization_status: ServiceBot::SUMMARIZATION_STATUS))
      template_values = solution_articles_intent.send(:summarized_values)
      solution_articles_intent.call
      expect(template_values.dig(:search_service_items)).to be nil
      expect(template_values.dig(:more_solution_articles)).to be nil
      expect(template_values.dig(:search_on_portal)).to be nil
    end
  end

  context 'When conversational_support in ms teams is enabled' do
    before do
      allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      @agent.make_current
    end
    it 'returns text_message as template' do
      Account.current.main_portal_from_cache.make_current
      articles = create_articles(size: 2)
      solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V2PrivateHandler.new(articles: articles, params: article_params(input_articles: create_articles(size: 5), scope: 'DM', summarized_content: 'sample', summarization_status: ServiceBot::SUMMARIZATION_STATUS))
      solution_articles_intent.call
      expect(solution_articles_intent.send(:check_dm_template)).to eq(:text_message)
      expect(solution_articles_intent.send(:check_dm_message)).to eq(I18n.t('answer_bot.templates.access_control_check_dm_msg'))
    end

    context 'when virtual_agent_v3 is enabled' do
      it 'post feedback buttons to DM' do
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
        allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(true)
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        articles = create_articles(size: 2)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).twice.and_return(double('PostMessage', call: 'success'))
        ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V2PrivateHandler.new(articles: articles, params: article_params(input_articles: create_articles(size: 5), scope: 'DM', summarized_content: 'sample', summarization_status: ServiceBot::SUMMARIZATION_STATUS)).call
      end
    end

    context 'when virtual_agent_v3 and conversational_support_in_msteams_channel are not enabled' do
      it 'feedback buttons are not posted to DM' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(false)
        allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(false)
        allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(false)
        articles = create_articles(size: 2)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: 'success'))
        ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V2PrivateHandler.new(articles: articles, params: article_params(input_articles: create_articles(size: 5), scope: 'DM', summarized_content: 'sample', summarization_status: ServiceBot::SUMMARIZATION_STATUS)).call
      end
    end
  end

  context 'when conversational support is enabled' do
    it 'returns summarized content template params' do
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(true)
      input_article = create_articles(visibility: :agents, size: 1)
      private_handler = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V2PrivateHandler.new(
        articles: input_article,
        params: article_params(visibility: :agents, input_articles: input_article, service_items_enabled: false, event_type: "app_mention", scope: "GROUP", summarized_content: "this is sample summary")
      )
      expected_values = { summarized_content: "this is sample summary", message: "Let me know if this helped. Otherwise, please provide more context or explore other options.", spacing: "ExtraLarge", context_switch_message: nil, show_ai_disclaimer: false, show_citations: true, solution_articles: [{ id: input_article[0].id, title: input_article[0].title, description: input_article[0].desc_un_html, external_article: false, show_read_more: false, url: "https://localhost.freshgenie.com/support/solutions/articles/#{input_article[0].id}" }], conversation_id: "391ac4a0-12ba-4e82-b455-c33948484bfd", trace_id: "88fbb5b6-efdc-49ae-8b05-de19d8f3c49b", external_articles: [] }
      expect(private_handler.send(:summarized_values)).to eq(expected_values)
    end
  end

  context 'when document uri is present for external article' do
    it 'it returns encoded document uri' do
      input_articles = [
        {source_type: 'external', document_uri: 'https://example.com/some%20file.docx'},
        {source_type: 'internal', document_uri: 'https://internal.com/skip_this.docx'}
      ]
      params = {responses: [ { intent_meta: { articles: input_articles }}]}
      result = described_class.new(params: params, articles: []).send(:external_articles)
      expect(result.first[:document_uri]).to eq(
        Addressable::URI.parse(input_articles.first[:document_uri]).normalize.to_s
      )
    end
  end
  context 'when document uri is not present' do
    it 'returns unchanged article' do
      input_articles = [
        {source_type: 'external', title_text: 'No URI'}
      ]
      params = {responses: [ { intent_meta: { articles: input_articles }}]}
      result = described_class.new(params: params, articles: []).send(:external_articles)
      expect(result.first[:document_uri]).to be_nil
    end
  end

  describe '#article_suggestions_payload' do
    let(:params) { { channel_context: { fs_request_id: 'abc-123' } }.with_indifferent_access }
    let(:articles) { [] }
    subject(:handler) { described_class.new(params: params, articles: articles) }

    before do
      allow(handler).to receive(:template_values).and_return({ some_key: 'some_value' })
    end

    context 'when mee_msteams_streaming? is true' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
        allow(handler).to receive(:dm_or_streaming_payload).and_return(:streaming_payload_result)
      end

      it 'calls dm_or_streaming_payload and returns its result' do
        expect(handler.send(:article_suggestions_payload)).to eq(:streaming_payload_result)
      end
    end

    context 'when mee_msteams_streaming? is false' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:teams_dm_payload).and_return(:dm_payload_result)
      end

      it 'builds and returns teams_dm_payload from MessagePayloadFactory' do
        expect(handler.send(:article_suggestions_payload)).to eq(:dm_payload_result)
      end
    end
  end

  describe '#article_suggestions_summarized_payload' do
    let(:params) { { channel_context: { fs_request_id: 'abc-123' } }.with_indifferent_access }
    let(:articles) { [] }
    subject(:handler) { described_class.new(params: params, articles: articles) }

    before do
      allow(handler).to receive(:summarized_values).and_return({ some_key: 'some_value' })
    end

    context 'when mee_msteams_streaming? is true' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
        allow(handler).to receive(:dm_or_streaming_payload).and_return(:streaming_payload_result)
      end

      it 'calls dm_or_streaming_payload and returns its result' do
        expect(handler.send(:article_suggestions_summarized_payload)).to eq(:streaming_payload_result)
      end
    end

    context 'when mee_msteams_streaming? is false' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:teams_dm_payload).and_return(:dm_payload_result)
      end

      it 'builds and returns teams_dm_payload from MessagePayloadFactory' do
        expect(handler.send(:article_suggestions_summarized_payload)).to eq(:dm_payload_result)
      end
    end
  end
end
