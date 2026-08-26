# frozen_string_literal: true

require 'spec_helper'
require_relative '../solution_articles_params_helpers'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent do

  include SolutionArticlesParamsHelpers
  include SolutionsHelper

  context 'when atleast one article is visible to current user' do
    context 'when at least one private article is present' do
      it 'calls the private handler' do
        @agent.make_current
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return('success')
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler).to receive(:call).and_return('success')
        ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent.new(params: article_params(visibility: :agents, event_type: 'message_received')).call
      end
    end

    context 'when all articles are public' do
      it 'calls the public handler' do
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return('success')
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PublicHandler).to receive(:call).and_return('success')
        ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent.new(params: article_params(visibility: :anyone, event_type: 'message_received')).call
      end
    end
  end

  context 'when all articles are not visible to current user' do
    it 'returns Cant Find Anything' do
      allow_any_instance_of(ServiceBot::Intents::SolutionArticles).to receive(:articles).and_return(Solution::Article.none)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::UnknownIntent).to receive(:call).and_return('success')
      ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent.new(params: article_params).call
    end
  end

  context 'when articles are not visible and summarized content is present to current user' do
    it 'calls private handler to post summarized content' do
      allow_any_instance_of(ServiceBot::Intents::SolutionArticles).to receive(:articles).and_return(Solution::Article.none)
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler).to receive(:call).once
      ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent.new(params: article_params(scope: 'DM', summarized_content: 'this is sample summary')).call
    end
  end

  context 'when summarization status is present and scope is DM' do
    context 'when status is SUMMARY_RESPONSE' do
      it 'calls private handler' do
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler).to receive(:call).once
        ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent.new(params: article_params(scope: 'DM', summarized_content: 'this is sample summary', summarization_status: 'SUMMARY_RESPONSE')).call
      end
    end

    context 'when status is FOLLOWUP_QUESTION_RESPONSE' do
      it 'calls private handler' do
        expect(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler).to receive(:new).with(anything).and_return(double('PrivateDouble', call: 'PrivateDouble'))
        ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent.new(params: article_params(scope: 'DM', summarized_content: 'this is sample summary', summarization_status: 'FOLLOWUP_QUESTION_RESPONSE')).call
      end
    end

    context 'when status is SORRY_RESPONSE' do
      it 'calls private handler' do
        expect(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler).to receive(:new).with(anything).and_return(double('PrivateDouble', call: 'PrivateDouble'))
        ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent.new(params: article_params(scope: 'DM', summarized_content: 'this is sample summary', summarization_status: 'SORRY_RESPONSE')).call
      end
    end

    context 'when status is NEED_MORE_CONTEXT_RESPONSE' do
      it 'calls private handler' do
        expect(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler).to receive(:new).with(anything).and_return(double('PrivateDouble', call: 'PrivateDouble'))
        ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent.new(params: article_params(scope: 'DM', summarized_content: 'this is sample summary', summarization_status: 'NEED_MORE_CONTEXT_RESPONSE')).call
      end
    end

    context 'when status is ACKNOWLEDGEMENT_RESPONSE' do
      it 'calls private handler' do
        expect(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler).to receive(:new).with(anything).and_return(double('PrivateDouble', call: 'PrivateDouble'))
        ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent.new(params: article_params(scope: 'DM', summarized_content: 'this is sample summary', summarization_status: 'ACKNOWLEDGEMENT_RESPONSE')).call
      end
    end

    context 'when status is MISC_RESPONSE' do
      it 'calls private handler' do
        expect(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler).to receive(:new).with(anything).and_return(double('PrivateDouble', call: 'PrivateDouble'))
        ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent.new(params: article_params(scope: 'DM', summarized_content: 'this is sample summary', summarization_status: 'MISC_RESPONSE')).call
      end
    end

    context 'when status is RESPONSE_CLASSIFIER_FAILED' do
      it 'calls unknown handler' do
        allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        payload = article_params(scope: 'DM', summarized_content: 'this is sample summary', summarization_status: 'RESPONSE_CLASSIFIER_FAILED')
        expect(ServiceBot::FreddyCallbackHandlers::Slack::UnknownIntent).to receive(:new).with(params: payload).and_return(double('UnknownDouble', call: 'UnknownDouble'))
        ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent.new(params: payload).call
      end
    end

    context 'when status is SUMMARIZED_CONTENT' do
      it 'calls private handler' do
        allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        expect(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler).to receive(:new).with(anything).and_return(double('PrivateDouble', call: 'PrivateDouble'))
        ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent.new(params: article_params(scope: 'DM', summarized_content: 'this is sample summary', summarization_status: 'SUMMARIZED_CONTENT')).call
      end
    end

    context 'when status is SUMMARIZED_WITHOUT_RELEVANCE' do
      it 'calls private handler' do
        allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        expect(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler).to receive(:new).with(anything).and_return(double('PrivateDouble', call: 'PrivateDouble'))
        ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent.new(params: article_params(scope: 'DM', summarized_content: 'this is sample summary', summarization_status: 'SUMMARIZED_WITHOUT_RELEVANCE')).call
      end
    end
  end

  context 'when summarization status is present and scope is GROUP' do
    context 'when status is SUMMARY_RESPONSE' do
      it 'calls private handler' do
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PublicHandler).to receive(:call).once
        ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent.new(params: article_params(scope: 'GROUP', summarized_content: 'this is sample summary', summarization_status: 'SUMMARY_RESPONSE')).call
      end
    end

    context 'when status is RESPONSE_CLASSIFIER_FAILED' do
      it 'calls unknown handler' do
        allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::UnknownIntent).to receive(:call).once
        ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent.new(params: article_params(scope: 'GROUP', summarized_content: 'this is sample summary', summarization_status: 'RESPONSE_CLASSIFIER_FAILED')).call
      end
    end

    context 'when status is MISC_RESPONSE' do
      it 'calls unknown handler' do
        allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        payload = article_params(scope: 'GROUP', summarized_content: 'this is sample summary', summarization_status: 'MISC_RESPONSE')
        expect(ServiceBot::FreddyCallbackHandlers::Slack::UnknownIntent).to receive(:new).with(params: payload).and_return(double('UnknownDouble', call: 'UnknownDouble'))
        ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent.new(params: payload ).call
      end
    end
  end

  context 'when multiturn_support_in_slack_channel? is enabled' do
    context 'when status is SUMMARY_RESPONSE' do
      it 'calls public handler' do
        allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        payload = article_params(scope: 'GROUP', summarized_content: 'this is sample summary', summarization_status: 'SUMMARY_RESPONSE')
        instance = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent.new(params: payload)
        expect(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PublicHandler).to receive(:new).and_return(double('Public', call: [])).once
        instance.call
      end
    end

    context 'when status is RESPONSE_CLASSIFIER_FAILED' do
      it 'calls unknown handler' do
        allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        instance = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent.new(params: article_params(scope: 'GROUP', summarized_content: 'this is sample summary', summarization_status: 'RESPONSE_CLASSIFIER_FAILED'))
        expect(ServiceBot::FreddyCallbackHandlers::Slack::UnknownIntent).to receive(:new).and_return(double('Unknown', call: [])).once
        instance.call
      end
    end
  end

  context 'when external articles are present' do
    it 'calls private handler when scope is GROUP' do
      instance = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent.new(params: external_article_params(scope: 'GROUP'))
      expect(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler).to receive(:new).and_return(double('Public', call: [])).once
      instance.call
    end

    it 'calls private handler when scope is DM' do
      instance = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent.new(params: external_article_params)
      expect(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler).to receive(:new).and_return(double('Public', call: [])).once
      instance.call
    end
  end
end
