# frozen_string_literal: true

require 'rails_helper'
require_relative '../../solution_articles_params_helpers'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler do
  include SolutionArticlesParamsHelpers
  include SolutionsHelper

  before { @agent.make_current }
  context 'when level one is true' do
    it 'show more solution articles and search service items buttons when solution articles are more than 3' do
      input_articles = create_articles(visibility: :agents, size: 5)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, event_type: 'message_received', scope: 'DM')
      )
      final_articles = private_handler.send(:suggested_articles)
      payload = private_handler.send(:template_values)
      expect(final_articles.size).to eq(3)
      expect(payload.dig(:feedback_controls, :search_service_items)).to be true
      expect(payload.dig(:feedback_controls, :more_solution_articles)).to be true
      expect(payload.dig(:feedback_controls, :search_on_portal)).to be false
      private_handler.call
    end

    it 'show search on portal and search service items buttons when solution articles are equal to 3' do
      input_articles = create_articles(visibility: :agents, size: 3)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, event_type: 'message_received', scope: 'DM')
      )
      final_articles = private_handler.send(:suggested_articles)
      payload = private_handler.send(:template_values)
      expect(final_articles.size).to eq(3)
      expect(payload.dig(:feedback_controls, :search_service_items)).to be true
      expect(payload.dig(:feedback_controls, :more_solution_articles)).to be false
      expect(payload.dig(:feedback_controls, :search_on_portal)).to be true
      private_handler.call
    end

    it 'show search on portal and search service items buttons when solution articles are less than 3' do
      input_articles = create_articles(visibility: :agents, size: 2)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, event_type: 'message_received', scope: 'DM')
      )
      final_articles = private_handler.send(:suggested_articles)
      payload = private_handler.send(:template_values)
      expect(final_articles.size).to eq(2)
      expect(payload.dig(:feedback_controls, :search_service_items)).to be true
      expect(payload.dig(:feedback_controls, :more_solution_articles)).to be false
      expect(payload.dig(:feedback_controls, :search_on_portal)).to be true
      private_handler.call
    end
  end

  context 'when level two is true' do
    it 'show search on portal button when solution articles are more than 3' do
      input_articles = create_articles(visibility: :agents, size: 5)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: 'message_received', scope: 'DM')
      )
      final_articles = private_handler.send(:suggested_articles)
      payload = private_handler.send(:template_values)
      expect(final_articles.size).to eq(3)
      expect(payload.dig(:feedback_controls, :search_service_items)).to be false
      expect(payload.dig(:feedback_controls, :more_solution_articles)).to be false
      expect(payload.dig(:feedback_controls, :search_on_portal)).to be true
      private_handler.call
    end

    it 'show search on portal button when solution articles are less than 3' do
      input_articles = create_articles(visibility: :agents, size: 2)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: 'message_received', scope: 'DM')
      )
      final_articles = private_handler.send(:suggested_articles)
      payload = private_handler.send(:template_values)
      expect(final_articles.size).to eq(2)
      expect(payload.dig(:feedback_controls, :search_service_items)).to be false
      expect(payload.dig(:feedback_controls, :more_solution_articles)).to be false
      expect(payload.dig(:feedback_controls, :search_on_portal)).to be true
      private_handler.call
    end
  end

  context 'ask user to check in DM' do
    it 'skips ask user to check dm channel call on dm scope' do
      @agent.make_current
      input_articles = create_articles(visibility: :agents, size: 3)
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, scope: 'DM')
      ).call
    end

    it 'asks user to check dm in channel on non-dm scope' do
      @agent.make_current
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler).to receive(:ask_user_to_check_dm_in_channel).once
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler).to receive(:post_article_suggestions_to_dm).once
      input_articles = create_articles(visibility: :agents, size: 3)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, scope: 'GROUP')
      )
      allow(private_handler).to receive(:scope).and_return('GROUP')
      private_handler.call
    end

    context 'when slack_group_streaming is enabled' do
      it 'uses streaming handler to ask user to check dm in channel' do
        @agent.make_current
        allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
        allow(Account.current).to receive(:mee_slack_streaming?).and_return(false)
        input_articles = create_articles(visibility: :agents, size: 3)
        private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
          articles: input_articles,
          params: article_params(visibility: :agents, input_articles: input_articles, scope: 'GROUP')
        )
        expect(private_handler).to receive(:post_or_update_message).with(hash_including(realm: 'slack')).at_least(:once)
        allow(SidekiqWorker).to receive(:enqueue)
        private_handler.call
      end
    end
  end

  context 'when level one is true in GROUP scope' do
    it 'show more solution articles and search service items buttons when solution articles are more than 3' do
      input_articles = create_articles(visibility: :agents, size: 5)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, event_type: 'app_mention', scope: 'GROUP')
      )
      final_articles = private_handler.send(:suggested_articles)
      payload = private_handler.send(:template_values)
      expect(final_articles.size).to eq(3)
      expect(payload.dig(:feedback_controls, :search_service_items)).to be true
      expect(payload.dig(:feedback_controls, :more_solution_articles)).to be true
      expect(payload.dig(:feedback_controls, :search_on_portal)).to be false
      private_handler.call
    end

    it 'show search on portal and search service items buttons when solution articles are equal to 3' do
      input_articles = create_articles(visibility: :agents, size: 3)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, event_type: 'app_mention', scope: 'GROUP')
      )
      final_articles = private_handler.send(:suggested_articles)
      payload = private_handler.send(:template_values)
      expect(final_articles.size).to eq(3)
      expect(payload.dig(:feedback_controls, :search_service_items)).to be true
      expect(payload.dig(:feedback_controls, :more_solution_articles)).to be false
      expect(payload.dig(:feedback_controls, :search_on_portal)).to be true
      private_handler.call
    end

    it 'show search on portal and search service items buttons when solution articles are less than 3' do
      input_articles = create_articles(visibility: :agents, size: 2)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, event_type: 'app_mention', scope: 'GROUP')
      )
      final_articles = private_handler.send(:suggested_articles)
      payload = private_handler.send(:template_values)
      expect(final_articles.size).to eq(2)
      expect(payload.dig(:feedback_controls, :search_service_items)).to be true
      expect(payload.dig(:feedback_controls, :more_solution_articles)).to be false
      expect(payload.dig(:feedback_controls, :search_on_portal)).to be true
      private_handler.call
    end

  end

  context 'when level two is true in GROUP scope' do
    it 'show search on portal button when solution articles are more than 3' do
      input_articles = create_articles(visibility: :agents, size: 5)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: 'app_mention', scope: 'GROUP')
      )
      final_articles = private_handler.send(:suggested_articles)
      payload = private_handler.send(:template_values)
      expect(final_articles.size).to eq(3)
      expect(payload.dig(:feedback_controls, :search_service_items)).to be false
      expect(payload.dig(:feedback_controls, :more_solution_articles)).to be false
      expect(payload.dig(:feedback_controls, :search_on_portal)).to be true
      expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: see_results_button_expected_payload).once
      private_handler.call
    end

    it 'posts ask user to check in DM payload, go to app button, solution articles suggestions successfully to channels' do
      Sidekiq::Testing.inline! do
        @agent.make_current
        stub_channel_api_call
        input_articles = create_articles(visibility: :agents, size: 5)
        private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
          articles: input_articles,
          params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: 'app_mention', scope: 'GROUP')
        )
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).thrice.and_return(double('PostMessage', call: 'success'))
        private_handler.call
      end
    end

    it 'show search on portal button when solution articles are less than 3' do
      input_articles = create_articles(visibility: :agents, size: 2)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: 'app_mention', scope: 'GROUP')
      )
      final_articles = private_handler.send(:suggested_articles)
      payload = private_handler.send(:template_values)
      expect(final_articles.size).to eq(2)
      expect(payload.dig(:feedback_controls, :search_service_items)).to be false
      expect(payload.dig(:feedback_controls, :more_solution_articles)).to be false
      expect(payload.dig(:feedback_controls, :search_on_portal)).to be true
      private_handler.call
    end
  end

  context 'when summarized content is present for level2' do
    it 'posts summarized summary and article links to the user and search service item button is not present' do
      @agent.make_current
      stub_channel_api_call
      stub_slack_groups_api_call
      input_articles = create_articles(visibility: :agents, size: 2)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: 'app_mention', scope: 'GROUP', summarized_content: 'this is sample summary')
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

  context 'when summarized content is present for level1' do
    it 'posts summarized summary and article links to the user and search service item button is present' do
      @agent.make_current
      stub_channel_api_call
      stub_slack_groups_api_call
      input_articles = create_articles(visibility: :agents, size: 2)
      BaseRedis.set_key_and_expiry('FREDDY_TYPING_34dee75b-a7fa-4751-bc94-4e570e0e86f7', Time.zone.now.utc.to_f, 60.seconds)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: true, event_type: 'app_mention', scope: 'GROUP', summarized_content: 'this is sample summary')
      )
      final_articles = private_handler.send(:suggested_articles)
      summarized_content = private_handler.send(:summarized_content)
      expect(final_articles.size).to eq(2)
      expect(summarized_content).to eq('this is sample summary')
      private_handler.call
      expect(private_handler.send(:template_values)[:feedback_controls][:more_solution_articles]).to eq(false)
      expect(private_handler.send(:template_values)[:feedback_controls][:search_service_items]).to eq(true)
      expect(private_handler.send(:template_values)[:feedback_controls][:search_on_portal]).to eq(true)
    end
  end

  context 'when summarized content is present for DM scope' do
    context 'when status not equal to SUMMARY_RESPONSE' do
      it 'post only solution articles suggestions to DM' do
        Sidekiq::Testing.inline! do
          @agent.make_current
          stub_channel_api_call
          allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
          allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
          input_articles = create_articles(visibility: :agents, size: 5)
          private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
            articles: input_articles,
            params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: 'message_received', scope: 'DM', summarization_status: 'PROMPT_FAILED')
          )
          expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: 'success'))
          private_handler.call
        end
      end

      context 'when status equal to SUMMARY_RESPONSE' do
        it 'post solution articles suggestions and feedback buttons to DM' do
          Sidekiq::Testing.inline! do
            @agent.make_current
            stub_channel_api_call
            allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
            allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
            input_articles = create_articles(visibility: :agents, size: 5)
            private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
              articles: input_articles,
              params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: 'message_received', scope: 'DM', summarization_status: 'SUMMARY_RESPONSE')
            )
            allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return('success')
            private_handler.call
          end
        end
      end
    end
  end

  context 'when summarized content is present and conversational_support_in_slack_channel? is enabled' do
    it 'posts summarized summary and thumbs up, thumbs down buttons are present' do
      @agent.make_current
      stub_channel_api_call
      allow(ServiceBot::Actions::SlackGroups).to receive(:new).and_return(double('SlackGroups', call: nil))
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      input_articles = create_articles(visibility: :agents, size: 2)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: 'app_mention', scope: 'GROUP', summarized_content: 'this is sample summary')
      )
      final_articles = private_handler.send(:suggested_articles)
      summarized_content = private_handler.send(:summarized_content)
      expect(final_articles.size).to eq(2)
      expect(summarized_content).to eq('this is sample summary')
      private_handler.call
      expect(private_handler.send(:summarized_template_params)[:feedback_controls][:show_thumbs_up]).to eq(true)
      expect(private_handler.send(:summarized_template_params)[:feedback_controls][:show_thumbs_down]).to eq(true)
      expect(private_handler.send(:context_switch_message)).to eq("@#{User.current.email.split('@').first}, continuing the conversation from *channel* about this: *printer issues*")
    end

    context 'when context switch happens from channel to slack due to private articles' do
      context 'when channel API returns channel name' do
        it 'posts a context switch message with the channel name' do
          @agent.make_current
          stub_slack_groups_api_call
          allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
          input_articles = create_articles(visibility: :agents, size: 2)
          private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
            articles: input_articles,
            params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: 'app_mention', scope: 'GROUP', summarized_content: 'this is sample summary')
          )
          private_handler.call
          expect(private_handler.send(:context_switch_message)).to eq('@sample, continuing the conversation from *general channel* about this: *printer issues*')
        end
      end

      context 'when channel API does not return channel name' do
        it 'posts a context switch message with the default channel name' do
          @agent.make_current
          stub_channel_api_call
          allow(ServiceBot::Actions::SlackGroups).to receive(:new).and_return(double('SlackGroups', call: []))
          allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
          input_articles = create_articles(visibility: :agents, size: 2)
          private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
            articles: input_articles,
            params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: 'app_mention', scope: 'GROUP', summarized_content: 'this is sample summary')
          )
          private_handler.call
          expect(private_handler.send(:context_switch_message)).to eq('@sample, continuing the conversation from *channel* about this: *printer issues*')
        end
      end
    end

    context 'when scope is Group' do
      it 'posts context switch event to freddy' do
        Sidekiq::Testing.inline! do
          Sidekiq::Worker.clear_all
          @agent.make_current
          allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
          input_articles = create_articles(visibility: :agents, size: 3)
          params = article_params(visibility: :agents, input_articles: input_articles, scope: 'GROUP')
          expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new).with(params: params).and_return(double('FreddyContextSwitchEvent', call: 'success'))
          private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
            articles: input_articles,
            params: params
          )
          allow(private_handler).to receive(:scope).and_return('GROUP')
          private_handler.call
        end
      end
    end

    context 'when context switch does not happen' do
      it 'context switch message is nil' do
        @agent.make_current
        stub_channel_api_call
        allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
        input_articles = create_articles(visibility: :agents, size: 2)
        private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
          articles: input_articles,
          params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, scope: 'DM', summarized_content: 'this is sample summary')
        )
        private_handler.call
        expect(private_handler.send(:context_switch_message)).to be nil
      end
    end
  end

  context 'when summarized content is present and conversational_support_in_slack_channel? is disabled' do
    it 'posts summarized summary and thumbs up, thumbs down buttons are present' do
      @agent.make_current
      stub_channel_api_call
      stub_slack_groups_api_call
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(false)
      input_articles = create_articles(visibility: :agents, size: 2)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: 'app_mention', scope: 'GROUP', summarized_content: 'this is sample summary')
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

  context 'when slack_dm_thread_support_enabled is enabled' do
    context 'when scope is GROUP' do
      it 'skips posting context switch event' do
        input_articles = create_articles(visibility: :agents, size: 2)
        private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
          articles: input_articles,
          params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: 'app_mention', scope: 'GROUP', summarized_content: 'this is sample summary')
        )
        allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        expect(SidekiqWorker).not_to receive(:enqueue).with(ServiceBot::FreddyContextSwitchWorker, any_args)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('FreshconnectProxy', call: {})).twice
        private_handler.call
      end
    end

    context 'when scope is DM' do
      it 'skips posting context switch event' do
        input_articles = create_articles(visibility: :agents, size: 2)
        private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
          articles: input_articles,
          params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: 'message_received', scope: 'DM', summarized_content: 'this is sample summary')
        )
        allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        expect(SidekiqWorker).not_to receive(:enqueue).with(ServiceBot::FreddyContextSwitchWorker, any_args)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('FreshconnectProxy', call: {}))
        private_handler.call
      end
    end
  end

  context 'when slack_dm_thread_support_enabled is not enabled' do
    context 'when scope is GROUP' do
      it 'posts context switch event for GROUP scope' do
        input_articles = create_articles(visibility: :agents, size: 2)
        private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
          articles: input_articles,
          params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: 'app_mention', scope: 'GROUP', summarized_content: 'this is sample summary')
        )
        allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(false)
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
        expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::FreddyContextSwitchWorker, any_args)
        expect(ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder).to receive(:new).with(params: anything).and_return(double('ContextSwitchMessageBuilder', call: nil))
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('FreshconnectProxy', call: {})).twice
        private_handler.call
      end
    end
  end

  context 'when summarized content is present and citations are true' do
    it 'should return template with article link and summarised response' do
      @agent.make_current
      stub_channel_api_call
      stub_slack_groups_api_call
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(true)
      input_articles = create_articles(visibility: :agents, size: 1)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: "app_mention", scope: "GROUP", summarized_content: "this is sample summary")
      )
      final_articles = private_handler.send(:suggested_articles)
      summarized_content = private_handler.send(:summarized_content)
      expect(final_articles.size).to eq(1)
      expect(summarized_content).to eq('this is sample summary')
      expect(private_handler.send(:post_article_suggestions_payload)).to eq(response_with_citations(input_articles[0]))
    end
  end

  context 'when summarized content is present and citations are true' do
    it 'should return template without article link and summarised response' do
      @agent.make_current
      stub_channel_api_call
      stub_slack_groups_api_call
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(false)
      input_articles = create_articles(visibility: :agents, size: 1)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: "app_mention", scope: "GROUP", summarized_content: "this is sample summary")
      )
      final_articles = private_handler.send(:suggested_articles)
      summarized_content = private_handler.send(:summarized_content)
      expect(final_articles.size).to eq(1)
      expect(summarized_content).to eq('this is sample summary')
      expect(private_handler.send(:post_article_suggestions_payload)).to eq(response_without_citations)
    end
  end

  context 'when virtual_agent_v3? is enabled and summarised response' do
    it 'Post feedback buttons with new button' do
      @agent.make_current
      input_articles = create_articles(visibility: :agents, size: 2)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: 'app_mention', scope: 'DM', summarized_content: 'this is sample summary')
      )
      allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(true)
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
      allow(SidekiqWorker).to receive(:enqueue).and_call_original
      private_handler.call
    end
  end

  context 'when post_feedback_buttons? is true (conversational + summary_response + v3)' do
    it 'enqueues feedback controls to DM via PostAsyncMessageWorker' do
      @agent.make_current
      input_articles = create_articles(visibility: :agents, size: 2)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: 'message_received', scope: 'DM', summarized_content: 'sample summary', summarization_status: 'SUMMARY_RESPONSE')
      )
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(true)
      allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(false)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))

      expect(SidekiqWorker).to receive(:enqueue).with(
        ServiceBot::ExperienceHandler::PostAsyncMessageWorker,
        params: hash_including(:body, :realm)
      ).at_least(:once)

      private_handler.call
    end
  end

  context 'when virtual_agent_v3? is disabled and summarised response' do
    it 'Post feedback buttons without new button' do
      @agent.make_current
      input_articles = create_articles(visibility: :agents, size: 2)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
        articles: input_articles,
        params: article_params(visibility: :agents, input_articles: input_articles, service_items_enabled: false, event_type: 'app_mention', scope: 'DM', summarized_content: 'this is sample summary', summarization_status: 'SUMMARY_RESPONSE')
      )
      allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(false)
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
      allow(SidekiqWorker).to receive(:enqueue).and_call_original
      private_handler.call
    end
  end

  describe '#post_suggestions_to_dm' do
    it 'calls post_or_update_message if mee_slack_streaming is enabled and summarized context is present' do
      @agent.make_current
      allow(Account.current).to receive(:mee_slack_streaming?).and_return(true)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler).to receive(:post_or_update_message).and_return('streaming success')
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
        articles: [],
        params: article_params(visibility: :agents, input_articles: [], service_items_enabled: false, event_type: 'app_mention', scope: 'DM', summarized_content: 'this is sample summary')
      )
      expect(private_handler.send(:post_article_suggestions_to_dm)).to eq('streaming success')
    end

    it 'calls post_or_update_message if mee_slack_streaming is enabled and summarized context is not present' do
      @agent.make_current
      allow(Account.current).to receive(:mee_slack_streaming?).and_return(true)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler).to receive(:post_or_update_message).and_return('streaming success')
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::PrivateHandler.new(
        articles: [],
        params: article_params(visibility: :agents, input_articles: [], service_items_enabled: false, event_type: 'app_mention', scope: 'DM')
      )
      expect(private_handler.send(:post_article_suggestions_to_dm)).to eq('streaming success')
    end
  end

  def see_results_button_expected_payload
    { is_markdown: false, visible_to: 'sample@freshservice.com', body: { 'SLACK' => { 'blocks' => [{ 'type' => 'actions', 'elements' => [{ 'type' => 'button', 'text' => { 'type' => 'plain_text', 'emoji' => true, 'text' => 'Go to app' }, 'url' => 'slack://app?&id=A01C7D95XFY&tab=messages' }] }] } }, realm: 'slack', realm_thread_id: '1619234382.000400', realm_workspace_id: 'ABCD1234', reference_id: nil, group_id: 1234 }
  end

  def stub_channel_api_call
    allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
  end

  def stub_slack_groups_api_call
    allow(ServiceBot::Actions::SlackGroups).to receive(:new).and_return(double('SlackGroups', call: slack_group_channels_response))
  end

  def slack_group_channels_response
    [
      {
        'id': '1234',
        'realm_channel_id': 'C02EZEH4EP9',
        'realm_channel_name': 'general channel',
        'type': 'PUBLIC',
        'is_archived': false
      }.with_indifferent_access
    ]
  end

  def feedback_with_ticket_button
    { is_markdown: false, body: { 'SLACK' => { 'blocks' => [{ 'type' => 'actions', 'elements' => [{ 'type' => 'button', 'text' => { 'type' => 'plain_text', 'emoji' => true, 'text' => ':thumbsup:' }, 'value' => '{"action_id":"FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES","group_id":1234,"parent_thread_id":"1619234382.000400","trace_id":"88fbb5b6-efdc-49ae-8b05-de19d8f3c49b","query_text":"printer issues","conversation_id":"391ac4a0-12ba-4e82-b455-c33948484bfd"}', 'action_id' => 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES' }, { 'type' => 'button', 'text' => { 'type' => 'plain_text', 'emoji' => true, 'text' => ':thumbsdown:' }, 'value' => '{"action_id":"FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO","group_id":1234,"parent_thread_id":"1619234382.000400","trace_id":"88fbb5b6-efdc-49ae-8b05-de19d8f3c49b","query_text":"printer issues","conversation_id":"391ac4a0-12ba-4e82-b455-c33948484bfd"}', 'action_id' => 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO' }, { 'type' => 'button', 'text' => { 'type' => 'plain_text', 'emoji' => true, 'text' => ':admission_tickets:' }, 'value' => '{"action_id":"FS_SERVICE_BOT_RAISE_ADMISSIONS_TICKET","group_id":1234,"parent_thread_id":"1619234382.000400","trace_id":"88fbb5b6-efdc-49ae-8b05-de19d8f3c49b","query_text":"printer issues","is_helpful":false,"ask_feedback":null,"conversation_id":"391ac4a0-12ba-4e82-b455-c33948484bfd"}', 'action_id' => 'FS_SERVICE_BOT_RAISE_ADMISSIONS_TICKET' }] }] } }, realm: 'slack', user_email: 'sample@freshservice.com', realm_thread_id: nil, realm_workspace_id: 'ABCD1234', reference_id: nil }
  end

  def feedback_without_ticket_button
    { is_markdown: false, body: { 'SLACK' => { 'blocks' => [{ 'type' => 'actions', 'elements' => [{ 'type' => 'button', 'text' => { 'type' => 'plain_text', 'emoji' => true, 'text' => ':thumbsup:' }, 'value' => '{"action_id":"FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES","group_id":1234,"parent_thread_id":"1619234382.000400","trace_id":"88fbb5b6-efdc-49ae-8b05-de19d8f3c49b","query_text":"printer issues","conversation_id":"391ac4a0-12ba-4e82-b455-c33948484bfd"}', 'action_id' => 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES' }, { 'type' => 'button', 'text' => { 'type' => 'plain_text', 'emoji' => true, 'text' => ':thumbsdown:' }, 'value' => '{"action_id":"FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO","group_id":1234,"parent_thread_id":"1619234382.000400","trace_id":"88fbb5b6-efdc-49ae-8b05-de19d8f3c49b","query_text":"printer issues","conversation_id":"391ac4a0-12ba-4e82-b455-c33948484bfd"}', 'action_id' => 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO' }] }] } }, realm: 'slack', user_email: 'sample@freshservice.com', realm_thread_id: nil, realm_workspace_id: 'ABCD1234', reference_id: nil }
  end
end
