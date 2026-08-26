# frozen_string_literal: true

require 'spec_helper'

# Symmetric to DmScope::Yes — group-scope thumbs-up only strips buttons from the original card
# (group_scope: true). The visible thank-you is again returned synchronously by the controller.
RSpec.describe ServiceBot::ExperienceHandler::Gchat::SolutionSuggestionsFeedback::GroupScope::Yes, type: :unit do
  let(:trace_id) { 'trace-yes-grp' }
  let(:preserved_context) do
    { 'trace_id' => trace_id, 'conversation_id' => 'conv-yes-grp', 'parent_thread_id' => 'spaces/SP/messages/M2', 'group_id' => 'grp-1' }
  end
  let(:base_params) do
    {
      'channel_type' => 'GCHAT',
      'app_users' => [{ 'profile' => { 'profile_unique_id' => 'requester@example.com' } }],
      'client' => { 'channel_unique_id' => 'spaces/SP' },
      'action_block' => {
        'action_id' => 'FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES'
      }
    }
  end

  before do
    allow(ServiceBot::ExperienceHandler::Gchat::CardClickPayload).to receive(:parse).and_return(preserved_context)
    allow(ServiceBot::Gchat::FeedbackMessageUpdater).to receive(:call)
  end

  describe '#initialize' do
    it 'normalizes params to indifferent access' do
      stored = described_class.new(params: base_params).instance_variable_get(:@params)
      expect(stored).to be_a(ActiveSupport::HashWithIndifferentAccess)
    end
  end

  describe '#call' do
    it 'invokes FeedbackMessageUpdater with group_scope: true and disable_raise_ticket: true' do
      handler = described_class.new(params: base_params)
      expect(ServiceBot::Gchat::FeedbackMessageUpdater).to receive(:call) do |kwargs|
        expect(kwargs[:group_scope]).to be true
        expect(kwargs[:disable_raise_ticket]).to be true
        expect(kwargs[:trace_id]).to eq(trace_id)
        expect(kwargs[:channel_context]).to include(group_id: 'grp-1', user_email: 'requester@example.com')
        expect(kwargs[:experience_params]).to eq(handler.instance_variable_get(:@params))
      end
      handler.call
    end
  end
end
