# frozen_string_literal: true
require 'spec_helper'
require_relative 'feedback_payload_helper'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::SolutionSuggestionsFeedback::ThumbsDown do
  include FeedbackPayloadHelper

  def stub_agent_deployed_on_msteams(deployed:)
    allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(deployed)
    allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
      .with(Account.current.id, 'MS_TEAMS')
      .and_return(deployed)
  end

  before do
    allow(Account.current).to receive(:mee_msteams_copilot_dm?).and_return(false)
    allow(ServiceBot::Actions::TeamsHooks).to receive(:new).and_return(
      instance_double(ServiceBot::Actions::TeamsHooks, call: true)
    )
  end

  context 'When thumbs_feedback is given' do
    it 'post raise a ticket feedback message' do
      @agent.make_current
      allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(instance_double(ServiceBot::Freddy::ConvSummary, call: true))
      feedback_message = ServiceBot::ExperienceHandler::Msteams::SolutionSuggestionsFeedback::ThumbsDown.new(params: params)
      allow(feedback_message).to receive(:conv_summary_from_freddy).and_call_original
      feedback_message.call
      expect(JSON.parse(feedback_message.send(:payload).to_json)).to eq(JSON.parse(dm_thumbs_down_payload.to_json))
      expect(feedback_message).to have_received(:conv_summary_from_freddy).once
      expect(ServiceBot::Freddy::ConvSummary).to have_received(:new).with(params: hash_including('conversation_id')).once
    end
  end

  context 'When thumbs_feedback is given' do
    it 'post raise a ticket feedback message' do
      @agent.make_current
      feedback_message = ServiceBot::ExperienceHandler::Msteams::SolutionSuggestionsFeedback::ThumbsDown.new(params: params(group_id: '7839866231326603920' ))
      feedback_message.call
      expect(JSON.parse(feedback_message.send(:payload).to_json)).to eq(JSON.parse(group_thumbs_down_payload.to_json))
    end
  end

  context 'when agent is deployed on MS Teams at account level' do
    it 'skips post and conv summary but calls TeamsHooks to delete feedback buttons with view_id' do
      @agent.make_current
      stub_agent_deployed_on_msteams(deployed: true)
      hooks = instance_double(ServiceBot::Actions::TeamsHooks, call: true)
      expect(ServiceBot::Freddy::ConvSummary).not_to receive(:new)
      received_payload = nil
      expect(ServiceBot::Actions::TeamsHooks).to receive(:new).once do |**kw|
        received_payload = kw[:payload]
        hooks
      end
      described_class.new(params: params).call
      expect(received_payload.with_indifferent_access[:view_id]).to eq('1618518527644')
    end
  end

  context 'delete feedback payload (Agent Studio path)' do
    before { @agent.make_current }

    it 'merges replyToId as view_id onto delete payload for DM scope' do
      instance = described_class.new(params: params)
      merged = instance.send(:delete_feedback_buttons_payload).merge(view_id: instance.send(:view_id))
      expect(merged.with_indifferent_access[:view_id]).to eq('1618518527644')
    end

    it 'merges replyToId as view_id for group scope' do
      instance = described_class.new(params: params(group_id: '7839866231326603920'))
      merged = instance.send(:delete_feedback_buttons_payload).merge(view_id: instance.send(:view_id))
      expect(merged.with_indifferent_access[:view_id]).to eq('1618518527644')
    end
  end
end
