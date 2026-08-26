# frozen_string_literal: true
require 'spec_helper'
require_relative 'feedback_payload_helper'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::SolutionSuggestionsFeedback::ThumbsUp do
  include FeedbackPayloadHelper

  def stub_agent_deployed_on_msteams(deployed:)
    allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(deployed)
    allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
      .with(Account.current.id, 'MS_TEAMS')
      .and_return(deployed)
  end

  context 'When thumbs_up_feedback is given' do
    it 'post thanks feedback message' do
      @agent.make_current
      feedback_message = ServiceBot::ExperienceHandler::Msteams::SolutionSuggestionsFeedback::ThumbsUp.new(params: params)
      feedback_message.call
      expect( feedback_message.send(:payload)).to eq(dm_thumbs_up_payload)
    end
  end

  context 'When thumbs_down_feedback is given from DM' do
    it 'post raise a ticket feedback message' do
      @agent.make_current
      feedback_message = ServiceBot::ExperienceHandler::Msteams::SolutionSuggestionsFeedback::ThumbsUp.new(params: params(group_id: '7839866231326603920'))
      feedback_message.call
      expect( feedback_message.send(:payload)).to eq(group_thumbs_up_payload)
    end
  end

  context 'when agent is not deployed on MS Teams (thanks path merges view_id)' do
    it 'calls TeamsHooks with payload including view_id from replyToId' do
      @agent.make_current
      stub_agent_deployed_on_msteams(deployed: false)
      hooks = instance_double(ServiceBot::Actions::TeamsHooks, call: true)
      expect(ServiceBot::Actions::TeamsHooks).to receive(:new).with(
        payload: satisfy { |p| p.with_indifferent_access[:view_id] == '1618518527644' }
      ).and_return(hooks)

      described_class.new(params: params).call
    end

    it 'uses teams_channel_payload path for GROUP scope (ternary false branch on scope.eql?)' do
      @agent.make_current
      stub_agent_deployed_on_msteams(deployed: false)
      hooks = instance_double(ServiceBot::Actions::TeamsHooks, call: true)
      expect(ServiceBot::Actions::TeamsHooks).to receive(:new).with(
        payload: satisfy { |p| p.with_indifferent_access[:view_id] == '1618518527644' }
      ).and_return(hooks)

      described_class.new(params: params(group_id: '7839866231326603920')).call
    end
  end

  it 'sets user locale' do
    add_new_user(@account, { language: 'de' }).make_current
    ServiceBot::ExperienceHandler::Msteams::SolutionSuggestionsFeedback::ThumbsUp.new(params: params).call
    expect(I18n.locale).to eq(:de)
  end

  context 'when agent is deployed on MS Teams at account level' do
    it 'calls TeamsHooks only to delete feedback buttons with view_id (skips thanks post)' do
      @agent.make_current
      stub_agent_deployed_on_msteams(deployed: true)
      hooks = instance_double(ServiceBot::Actions::TeamsHooks, call: true)
      expect(ServiceBot::Actions::TeamsHooks).to receive(:new).once.with(
        payload: satisfy { |p| p.with_indifferent_access[:view_id] == '1618518527644' }
      ).and_return(hooks)
      described_class.new(params: params).call
    end
  end

  context 'delete feedback payload (Agent Studio path)' do
    before { @agent.make_current }

    it 'merges replyToId as view_id onto delete payload for DM scope' do
      instance = described_class.new(params: params)
      merged = instance.send(:delete_feedback_buttons_payload).merge(view_id: instance.send(:view_id)).with_indifferent_access
      expect(merged[:view_id]).to eq('1618518527644')
    end

    it 'merges replyToId as view_id for group scope' do
      instance = described_class.new(params: params(group_id: '7839866231326603920'))
      merged = instance.send(:delete_feedback_buttons_payload).merge(view_id: instance.send(:view_id)).with_indifferent_access
      expect(merged[:view_id]).to eq('1618518527644')
    end
  end
end
