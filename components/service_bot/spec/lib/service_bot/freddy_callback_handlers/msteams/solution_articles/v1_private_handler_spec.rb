# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../freddy_callback_handlers/solution_articles_params_helpers.rb'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V1PrivateHandler do
  include SolutionArticlesParamsHelpers
  include SolutionsHelper

  def channel_id_stub
    allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
  end

  context 'When conversational_support is disabled' do
    before do
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(false)
    end
    context 'when results not affected by ACL' do
      it 'returns the articles response when solution articles are more than 3' do
        @agent.make_current
        Account.current.main_portal_from_cache.make_current
        articles = create_articles(size: 5)
        channel_id_stub
        expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
        solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V1PrivateHandler.new(articles: articles, params: article_params(scope: 'DM', size: 5))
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
        channel_id_stub
        expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
        solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V1PrivateHandler.new(articles: articles, params: article_params(scope: 'DM', size: 3))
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
        channel_id_stub
        expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
        solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V1PrivateHandler.new(articles: articles, params: article_params(scope: 'DM', size: 2))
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
        channel_id_stub
        expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
        solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V1PrivateHandler.new(articles: articles, params: article_params(service_items_enabled: false, scope: 'DM'))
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
        channel_id_stub
        expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
        solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V1PrivateHandler.new(articles: articles, params: article_params(input_articles: create_articles(size: 5), scope: 'DM'))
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
        channel_id_stub
        expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
        solution_articles_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V1PrivateHandler.new(articles: articles, params: article_params(input_articles: create_articles(size: 5), scope: 'DM'))
        template_values = solution_articles_intent.send(:template_values)
        solution_articles_intent.call
        expect(template_values.dig(:solution_articles).size).to eq(2)
        expect(template_values.dig(:feedback_controls, :search_service_items)).to be true
        expect(template_values.dig(:feedback_controls, :more_solution_articles)).to be false
        expect(template_values.dig(:feedback_controls, :search_on_portal)).to be true
      end
    end

    context 'when summarized content is present' do
      context 'when more than 1 article is present' do
        it 'returns summarized content and articles links' do
          articles = create_articles(size: 5)
          channel_id_stub
          expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
          solution_article_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V1PrivateHandler.new(articles: articles, params: article_params(input_articles: articles, summarized_content: 'sample', scope: 'DM'))
          payload = solution_article_intent.send(:article_suggestions_summarized_payload)
          solution_article_intent.call
          resp_values = payload.dig(:override, :MS_TEAMS, :values)
          expect(resp_values.dig(:solution_articles).size).to eq(3)
          expect(resp_values.dig(:feedback_controls, :search_service_items)).to be true
          expect(resp_values.dig(:feedback_controls, :more_solution_articles)).to be false
          expect(resp_values.dig(:feedback_controls, :search_on_portal)).to be true
          expect(resp_values.dig(:summarized_content)).to eq('sample')
        end
      end

      context 'when only 1 article is present' do
        it 'returns summarized content and articles links' do
          channel_id_stub
          articles = create_articles(size: 5)
          expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
          solution_article_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V1PrivateHandler.new(articles: create_articles(size: 1), params: article_params(input_articles: articles, summarized_content: 'sample', service_items_enabled: false))
          payload = solution_article_intent.send(:article_suggestions_summarized_payload)
          solution_article_intent.call
          resp_values = payload.dig(:override, :MS_TEAMS, :values)
          expect(resp_values.dig(:solution_articles).size).to eq(1)
          expect(resp_values.dig(:feedback_controls, :search_service_items)).to be false
          expect(resp_values.dig(:feedback_controls, :more_solution_articles)).to be false
          expect(resp_values.dig(:feedback_controls, :search_on_portal)).to be true
          expect(resp_values.dig(:summarized_content)).to eq('sample')
        end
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
      channel_id_stub
      articles = create_articles(size: 5)
      solution_article_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V1PrivateHandler.new(articles: create_articles(size: 1), params: article_params(input_articles: articles, summarized_content: 'sample', service_items_enabled: false, summarization_status: 'SUMMARY_RESPONSE'))
      payload = solution_article_intent.send(:article_suggestions_summarized_payload)
      solution_article_intent.call
      resp_values = payload.dig(:override, :MS_TEAMS, :values)
      expect(resp_values.dig(:feedback_controls, :search_service_items)).to be nil
      expect(resp_values.dig(:feedback_controls, :more_solution_articles)).to be nil
      expect(resp_values.dig(:feedback_controls, :search_on_portal)).to be nil
      expect(resp_values.dig(:summarized_content)).to eq('sample')
    end
  end

  context "when user locale is set" do
    it 'translates the results in selected language' do
      add_new_user(@account).make_current
      I18n.locale = "de"
      articles = create_articles(size: 5)
      channel_id_stub
      expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
      solution_article_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V1PrivateHandler.new(articles: articles, params: article_params(input_articles: create_articles(size: 5), scope: 'DM'))
      payload = solution_article_intent.send(:article_suggestions_payload)
      solution_article_intent.call
      payload = payload.dig(:override, :MS_TEAMS, :values)
      payload.delete(:excluded_article_ids)
      payload.delete(:solution_articles)
      payload.delete(:feedback_meta)
      expect(payload).to eq(translated_values)
    ensure
      I18n.locale = I18n.default_locale
    end

    it 'translates the static keys in german language for summarized payload' do
      add_new_user(@account).make_current
      I18n.locale = "de"
      articles = create_articles(size: 5)
      channel_id_stub
      expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
      solution_article_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V1PrivateHandler.new(articles: articles, params: article_params(input_articles: articles, summarized_content: 'sample', scope: 'DM'))
      payload = solution_article_intent.send(:article_suggestions_summarized_payload)
      solution_article_intent.call
      resp_values = payload.dig(:override, :MS_TEAMS, :values)
      [:account_domain, :solution_articles, :feedback_meta, :feedback_controls, :summarized_content, :excluded_article_ids].each { |k| resp_values.delete(k) }
      expect(resp_values).to eq(german_translation_values)
    ensure
      I18n.locale = I18n.default_locale
    end
  end
end
