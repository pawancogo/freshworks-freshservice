# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Freddy::Feedback::SearchSolutionArticlesFreddyUiAction do
  def advice_payload(options = {})
    { 'appUser': { 'role': 2, 'externalUserId': '7839866231326660193', 'profile': { 'profileUniqueId': 'sample@freshservice.com' } }, 'metadata': { 'requestTag': '530ddb3f-3d80-4378-8ede-17b78e1e8b34' }, 'requestId': '530ddb3f-3d80-4378-8ede-17b78e1e8b34', 'conversationId': 7839866231326577968, 'client': { 'accountId': '1', 'channelUniqueId': '0515fb52-6f79-4614-b88b-ea6402bd3a1a', 'applicationId': '3', 'channelId': '7839866231326577288' }, 'channelType': 'MS_TEAMS', 'event': 'MESSAGE_RECEIVED', 'message': { 'content': { 'payLoad': { 'trace_id': '42ef4518-f210-4591-a79b-2f24fdfbd0', 'account_id': 1, 'is_helpful': false, 'replyToId': '1643810802419', 'freddy_ui_action': options[:action], 'query_text': 'issues with daksh check', 'excluded_ids': options[:excluded_ids] }, 'type': 'INTERACTIVE' }, 'representativeType': 'HUMAN' }, 'receivedAt': 1643859125533, 'subdomain': 'channel-us', 'controller': 'answer_bot/channel', 'action': 'message' }.with_indifferent_access
  end

  let(:time_now) { Time.zone.now.utc }

  before do
    Timecop.freeze(time_now)
  end

  after do
    Timecop.return
  end

  def payload(options = {})
    {
      'event_timestamp': time_now.iso8601(3),
      'action_epoch': time_now.to_f,
      'event_data': {},
      'event_source': "freshservice::portal",
      'event_source_data': {},
      'product': "freshservice",
      'account_id': "1",
      'message_id': "42ef4518-f210-4591-a79b-2f24fdfbd0",
      'conversation_id': nil,
      'feedback_type': "advice",
      'event_type': options[:event_type] || 'search_solution_article',
      'is_helpful': false,
      'va_v3_enabled': false
    }
  end

  describe '#call' do
    context 'when more solution article button is clicked' do
      it 'excluded ids are included' do
        expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::FreddyFeedbackWorker, feedback_data: payload({ event_type: "more_solution_articles" })).once
        ServiceBot::Freddy::Feedback::SearchSolutionArticlesFreddyUiAction.new(params: advice_payload({ action: 'search_solution_article', excluded_ids: [Faker::Number.number(digits: 4)] }), trace_id: "42ef4518-f210-4591-a79b-2f24fdfbd0").call
      end
    end
    context 'when more service item button is clicked' do
      it 'excluded ids are not included' do
        expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::FreddyFeedbackWorker, feedback_data: payload).once
        ServiceBot::Freddy::Feedback::SearchSolutionArticlesFreddyUiAction.new(params: advice_payload({ action: 'search_solution_article' }), trace_id: "42ef4518-f210-4591-a79b-2f24fdfbd0").call
      end
    end
  end
end
