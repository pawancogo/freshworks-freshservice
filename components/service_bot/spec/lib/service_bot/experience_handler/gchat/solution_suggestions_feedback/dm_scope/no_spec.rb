# frozen_string_literal: true

require 'spec_helper'

# DmScope::No is the GChat handler invoked when the user clicks the +thumbs-down+ button on a
# solution-suggestions card in DM. It does three things:
#   1. Asks Freddy for a conversation summary so the next turn has context.
#   2. Strips thumbs / raise-ticket controls off the original card via FeedbackMessageUpdater.
#   3. Posts a fresh "Sorry to hear that — raise a ticket" follow-up card via the
#      +NotHelpfulFollowUp+ mixin (DM scope -> dm_payload -> threaded under the user's DM).
RSpec.describe ServiceBot::ExperienceHandler::Gchat::SolutionSuggestionsFeedback::DmScope::No, type: :unit do
  let(:trace_id) { 'trace-no-dm' }
  let(:conversation_id) { 'conv-no-dm' }
  let(:preserved_context) do
    {
      'trace_id' => trace_id,
      'conversation_id' => conversation_id,
      'parent_thread_id' => 'spaces/AAA/messages/M1',
      'query_text' => 'printer not working'
    }
  end
  let(:base_params) do
    {
      'channel_type' => 'GCHAT',
      'app_users' => [{ 'profile' => { 'profile_unique_id' => 'requester@example.com' } }],
      'client' => { 'channel_unique_id' => 'spaces/AAA' },
      'action_block' => {
        'action_id' => 'FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO'
      }
    }
  end
  let(:conv_summary_double) { instance_double(ServiceBot::Freddy::ConvSummary, call: true) }
  let(:post_message_double) { instance_double(ServiceBot::Actions::PostMessage, call: 'success') }

  before do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
    allow(ServiceBot::ExperienceHandler::Gchat::CardClickPayload).to receive(:parse).and_return(preserved_context)
    allow(ServiceBot::Gchat::FeedbackMessageUpdater).to receive(:call)
    allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(conv_summary_double)
    allow(ServiceBot::Gchat::RaiseTicketPortalUrl).to receive(:build).and_return('https://portal.example.com/raise')
    allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_message_double)
  end

  describe '#initialize' do
    it 'wraps params with indifferent access' do
      stored = described_class.new(params: base_params).instance_variable_get(:@params)
      expect(stored).to be_a(ActiveSupport::HashWithIndifferentAccess)
    end
  end

  describe '#call' do
    it 'asks Freddy for a conv summary, strips the original card, and posts the not-helpful follow-up (DM)' do
      expect(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(conv_summary_double)
      expect(conv_summary_double).to receive(:call)
      expect(ServiceBot::Gchat::FeedbackMessageUpdater).to receive(:call).with(
        hash_including(group_scope: false, disable_raise_ticket: true, trace_id: trace_id)
      )
      expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_message_double)
      expect(post_message_double).to receive(:call)
      described_class.new(params: base_params).call
    end

    it 'merges preserved conversation_id into the params it forwards to ConvSummary' do
      expect(ServiceBot::Freddy::ConvSummary).to receive(:new) do |kwargs|
        expect(kwargs[:params][:conversation_id]).to eq(conversation_id)
        conv_summary_double
      end
      described_class.new(params: base_params).call
    end
  end

  describe '#disable_feedback_controls_on_original_card (private)' do
    it 'forwards channel_context, preserved trace_id and the experience params' do
      handler = described_class.new(params: base_params)
      expect(ServiceBot::Gchat::FeedbackMessageUpdater).to receive(:call) do |kwargs|
        expect(kwargs[:channel_context]).to include(channel_type: 'gchat', user_email: 'requester@example.com')
        expect(kwargs[:trace_id]).to eq(trace_id)
        expect(kwargs[:group_scope]).to be false
        expect(kwargs[:disable_raise_ticket]).to be true
        expect(kwargs[:experience_params]).to eq(handler.instance_variable_get(:@params))
      end
      handler.send(:disable_feedback_controls_on_original_card)
    end
  end
end
