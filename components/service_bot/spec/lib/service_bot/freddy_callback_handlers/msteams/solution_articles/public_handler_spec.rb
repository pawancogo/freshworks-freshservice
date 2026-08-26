# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../freddy_callback_handlers/solution_articles_params_helpers.rb'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::PublicHandler do
  include SolutionArticlesParamsHelpers
  include SolutionsHelper

  context 'when results not affected by ACL' do
    it 'returns the articles response when solution articles are more than 3' do
      @agent.make_current
      Account.current.main_portal_from_cache.make_current
      articles = create_articles(size: 5)
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::PublicHandler.new(articles: articles, params: article_params(scope: 'GROUP', size: 5))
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
      solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::PublicHandler.new(articles: articles, params: article_params(scope: 'GROUP', size: 3))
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
      solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::PublicHandler.new(articles: articles, params: article_params(scope: 'GROUP'))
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
      solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::PublicHandler.new(articles: articles, params: article_params(service_items_enabled: false, scope: 'GROUP'))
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
      solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::PublicHandler.new(articles: articles, params: article_params(input_articles: create_articles(size: 5), scope: 'GROUP'))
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
      solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::PublicHandler.new(articles: articles, params: article_params(input_articles: create_articles(size: 5), scope: 'GROUP'))
      template_values = solution_articles_intent.send(:template_values)
      solution_articles_intent.call
      expect(template_values.dig(:solution_articles).size).to eq(2)
      expect(template_values.dig(:feedback_controls, :search_service_items)).to be true
      expect(template_values.dig(:feedback_controls, :more_solution_articles)).to be false
      expect(template_values.dig(:feedback_controls, :search_on_portal)).to be true
    end
  end

  context 'when summarized content is present' do
    context 'when conversational_support_in_msteams_channel flag is enabled' do
      it 'returns summarized content without feedback controls' do
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        @agent.make_current
        Account.current.main_portal_from_cache.make_current
        articles = create_articles(size: 2)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).once.and_return(double('PostMessage', call: 'success'))
        solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::PublicHandler.new(articles: articles, params: article_params(input_articles: create_articles(size: 5), scope: 'DM', summarized_content: 'sample'))
        template_values = solution_articles_intent.send(:articles_payload)
        solution_articles_intent.call
        expect(template_values.dig(:feedback_controls, :search_service_items)).to be nil
        expect(template_values.dig(:feedback_controls, :more_solution_articles)).to be nil
        expect(template_values.dig(:feedback_controls, :search_on_portal)).to be nil
      end

      context 'when status is SUMMARY_RESPONSE' do
        it 'post feedback summarised buttons' do
          allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
          @agent.make_current
          Account.current.main_portal_from_cache.make_current
          articles = create_articles(size: 2)
          allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return('success')
          ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::PublicHandler.new(articles: articles, params: article_params(input_articles: create_articles(size: 5), scope: 'DM', summarized_content: 'sample', summarization_status: 'SUMMARY_RESPONSE')).call
        end
      end
    end
  end

  context 'when conversational_support_in_msteams_channel flag is disabled' do
    context 'when summarized content is not present ' do
      it 'render 3 articles found after acl' do
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(false)
        @agent.make_current
        Account.current.main_portal_from_cache.make_current
        articles = create_articles(size: 4)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).once.and_return(double('PostMessage', call: 'success'))
        solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::PublicHandler.new(articles: articles, params: article_params(input_articles: create_articles(size: 5), scope: 'GROUP'))
        template_values = solution_articles_intent.send(:template_values)
        solution_articles_intent.call
        expect(template_values.dig(:solution_articles).size).to eq(3)
        expect(template_values.dig(:feedback_controls, :search_service_items)).to be true
        expect(template_values.dig(:feedback_controls, :more_solution_articles)).to be true
        expect(template_values.dig(:feedback_controls, :search_on_portal)).to be false
      end
    end
  end

  context 'when conversational support is enabled' do
    it 'returns summarized content template params' do
      allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(true)
      input_article = create_articles(visibility: :agents, size: 1)
      public_handler = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::PublicHandler.new(
        articles: input_article,
        params: article_params(visibility: :agents, input_articles: input_article, service_items_enabled: false, event_type: "app_mention", scope: "GROUP", summarized_content: "this is sample summary")
      )
      expected_values = { summarized_content: "this is sample summary", show_ai_disclaimer: false, show_citations: true, solution_articles: [{ id: input_article[0].id, title: input_article[0].title, description: input_article[0].desc_un_html, external_article: false, show_read_more: false, url: "https://localhost.freshgenie.com/support/solutions/articles/#{input_article[0].id}" }], conversation_id: "391ac4a0-12ba-4e82-b455-c33948484bfd", trace_id: "88fbb5b6-efdc-49ae-8b05-de19d8f3c49b" }
      expect(public_handler.send(:summarized_responses_params)).to eq(expected_values)
    end
  end

  context 'when virtual_agent_v3 is enabled' do
    it 'post feedback buttons to channel' do
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(true)
      articles = create_articles(size: 4)
      allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return('success')
      ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::PublicHandler.new(articles: articles, params: article_params(input_articles: create_articles(size: 5), scope: 'GROUP')).call
    end
  end

  context 'when virtual_agent_v3 is not enabled' do
    it 'feedback button are not posted to channel' do
      allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(false)
      articles = create_articles(size: 4)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).once.and_return(double('PostMessage', call: 'success'))
      ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::PublicHandler.new(articles: articles, params: article_params(input_articles: create_articles(size: 5), scope: 'GROUP')).call
    end
  end

  describe '#post_feedback_buttons' do
    before do
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(true)
      allow_any_instance_of(Account).to receive(:summary_response_status?).and_return(true)
    end
    context 'when summary response status is valid and virtual agent v3 is enabled' do
      it 'triggers post_feedback_buttons when calling #call' do
        Account.current.main_portal_from_cache.make_current
        articles = create_articles(size: 4)
        ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::PublicHandler.new(
          articles: articles,
          params: article_params(scope: 'GROUP', size: 5)
        )
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return('success')
        params = article_params(input_articles: create_articles(size: 5), scope: 'DM', summarized_content: 'sample')
        params[:responses].each do |response|
          response[:intent_meta][:status] = "SUMMARY_RESPONSE"
        end
        solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::PublicHandler.new(articles: articles, params: params)
        expect(solution_articles_intent).to receive(:post_feedback_buttons).and_call_original
        expect(solution_articles_intent.send(:post_feedback_buttons)).to eq("success")
      end
    end

    context 'when summarization is disabled' do
      before do
        allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(false)
      end

      it 'does not post feedback buttons' do
        articles = create_articles(size: 4)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).once.and_return(double('PostMessage', call: 'success'))
        ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::PublicHandler.new(articles: articles, params: article_params(input_articles: create_articles(size: 5), scope: 'GROUP')).call
      end
    end

    context 'when virtual agent v3 is disabled' do
      before do
        allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(false)
      end

      it 'does not post feedback buttons' do
        articles = create_articles(size: 4)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).once.and_return(double('PostMessage', call: 'success'))
        ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::PublicHandler.new(articles: articles, params: article_params(input_articles: create_articles(size: 5), scope: 'GROUP')).call
      end
    end
  end
end
