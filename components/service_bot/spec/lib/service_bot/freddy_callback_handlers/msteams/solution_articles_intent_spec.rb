# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../service_bot/freddy_callback_handlers/solution_articles_params_helpers'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticlesIntent do
  include SolutionArticlesParamsHelpers
  include SolutionsHelper
  RESPONSE_INTENT_ARRAY = %i(read_full_article few_articles_related_to_query search_service_items search_solution_article show_more_solution_articles search_for_service_items raise_a_ticket place_request above_doesnt_help_you_can_try search_for_solution_article more_service_items more_solution_articles show_more_service_items search_on_portal)

  def solution_article_intent_params(payload: nil, visibility: :anyone, articles: nil, articles_size: 3, group_visibility: nil)
    payload || intent_meta(articles || create_articles(visibility: visibility, size: articles_size))
  end

  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def stub_channel_id
    allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
  end

  context 'when scope is group' do

    it 'should call public handler' do
      stub_channel_id
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::PublicHandler).to receive(:call).once
      solution_article_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticlesIntent.new(params: article_params(scope: 'GROUP'))
      solution_article_intent.call
    end
  end

  context 'when scope is dm and account is v2' do
    it 'calls v2 private handler when articles are private' do
      allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
      allow_any_instance_of(Account).to receive(:private?).and_return(true)
      stub_channel_id
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V2PrivateHandler).to receive(:call).once
      solution_article_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticlesIntent.new(params: article_params(scope: 'DM'))
      solution_article_intent.call
    end

    context 'when status is SUMMARY_RESPONSE' do
      it 'calls private handler' do
        allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
        allow_any_instance_of(Account).to receive(:private?).and_return(true)
        expect(ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V2PrivateHandler).to receive(:new).with(anything).and_return(double('PrivateDouble', call: 'PrivateDouble'))
        ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticlesIntent.new(params: article_params(scope: 'DM', summarized_content: 'this is sample summary', summarization_status: 'SUMMARY_RESPONSE')).call
      end
    end

    context 'when status is FOLLOWUP_QUESTION_RESPONSE' do
      it 'calls private handler' do
        allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
        allow_any_instance_of(Account).to receive(:private?).and_return(true)
        expect(ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V2PrivateHandler).to receive(:new).with(anything).and_return(double('PrivateDouble', call: 'PrivateDouble'))
        ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticlesIntent.new(params: article_params(scope: 'DM', summarized_content: 'this is sample summary', summarization_status: 'FOLLOWUP_QUESTION_RESPONSE')).call
      end
    end

    context 'when status is FAILED' do
      it 'calls unknown handler' do
        allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
        allow_any_instance_of(Account).to receive(:private?).and_return(true)
        expect(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent).to receive(:new).with(anything).and_return(double('PrivateDouble', call: 'PrivateDouble'))
        ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticlesIntent.new(params: article_params(scope: 'DM', summarized_content: 'this is sample summary', summarization_status: 'FAILED')).call
      end
    end
  end

  context 'when scope is dm and account is v1' do
    it 'calls v1 handler for v1 accounts' do
      allow_any_instance_of(Account).to receive(:private?).and_return(false)
      stub_channel_id
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V1PrivateHandler).to receive(:call).once
      solution_article_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticlesIntent.new(params: article_params(scope: 'DM'))
      solution_article_intent.call
    end
  end

  context 'when articles are affected by ACL check' do
    it 'it calls unknown handler' do
      stub_channel_id
      allow_any_instance_of(ServiceBot::Intents::SolutionArticles).to receive(:process).and_return(Solution::Article.none)
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent).to receive(:call).once
      ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticlesIntent.new(params: article_params(scope: 'DM')).call
    end
  end

  context 'when external articles are present' do
    it 'when scope is DM calls private handler' do
      allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
      expect(ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V2PrivateHandler).to receive(:new).with(anything).and_return(double('PrivateDouble', call: 'PrivateDouble'))
      ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticlesIntent.new(params: external_article_params(channel_type: 'MS_TEAMS')).call
    end

    it 'when scope is channel calls private handler' do
      allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
      expect(ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticles::V2PrivateHandler).to receive(:new).with(anything).and_return(double('PrivateDouble', call: 'PrivateDouble'))
      ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticlesIntent.new(params: external_article_params(channel_type: 'MS_TEAMS', scope: 'GROUP')).call
    end
  end
end
