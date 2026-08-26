# frozen_string_literal: true

require 'spec_helper'

# DmScope::Yes is the GChat handler invoked when the user clicks the +thumbs-up+ button on a
# solution-suggestions card in DM. The visible "Thanks for the feedback" card is returned
# synchronously by +Gchat::SolutionSuggestionsFeedback::ThankYouMessage#gchat_thank_you_response_or_empty+
# (mixed into +ExperienceHandler::SolutionSuggestionsFeedback+); this class only does the async
# side-effect of stripping the thumbs / raise-ticket buttons off the original card via
# +Gchat::FeedbackMessageUpdater+.
RSpec.describe ServiceBot::ExperienceHandler::Gchat::SolutionSuggestionsFeedback::DmScope::Yes, type: :unit do
  let(:trace_id) { 'trace-yes-dm' }
  let(:conversation_id) { 'conv-yes-dm' }
  let(:preserved_context) do
    { 'trace_id' => trace_id, 'conversation_id' => conversation_id, 'parent_thread_id' => 'spaces/AAA/messages/MSG' }
  end
  let(:base_params) do
    {
      'channel_type' => 'GCHAT',
      'app_users' => [{ 'profile' => { 'profile_unique_id' => 'requester@example.com' } }],
      'client' => { 'channel_unique_id' => 'spaces/AAA' },
      'action_block' => {
        'action_id' => 'FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES'
      }
    }
  end

  before do
    # +preserved_context+ comes from +Gchat::ChannelContext+, which delegates to +CardClickPayload.parse+.
    # Stub it so the spec doesn't need a full GChat button payload.
    allow(ServiceBot::ExperienceHandler::Gchat::CardClickPayload).to receive(:parse).and_return(preserved_context)
    allow(ServiceBot::Gchat::FeedbackMessageUpdater).to receive(:call)
  end

  describe '#initialize' do
    it 'wraps params with HashWithIndifferentAccess so symbol/string lookups both work' do
      handler = described_class.new(params: base_params)
      stored = handler.instance_variable_get(:@params)
      expect(stored).to be_a(ActiveSupport::HashWithIndifferentAccess)
      expect(stored[:channel_type]).to eq('GCHAT')
      expect(stored['channel_type']).to eq('GCHAT')
    end
  end

  describe '#call' do
    it 'invokes FeedbackMessageUpdater (no thank-you post — that is sent synchronously by the controller)' do
      expect(ServiceBot::Gchat::FeedbackMessageUpdater).to receive(:call).once
      described_class.new(params: base_params).call
    end

    it 'forwards channel_context, preserved trace_id, group_scope=false and disable_raise_ticket=true' do
      handler = described_class.new(params: base_params)
      expect(ServiceBot::Gchat::FeedbackMessageUpdater).to receive(:call) do |kwargs|
        expect(kwargs[:channel_context]).to include(
          channel_type: 'gchat',
          channel_thread_id: 'spaces/AAA/messages/MSG',
          realm_workspace_id: 'spaces/AAA',
          user_email: 'requester@example.com'
        )
        expect(kwargs[:trace_id]).to eq(trace_id)
        expect(kwargs[:group_scope]).to be false
        expect(kwargs[:disable_raise_ticket]).to be true
        expect(kwargs[:experience_params]).to eq(handler.instance_variable_get(:@params))
      end
      handler.call
    end
  end
end
