# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::ExperienceHandler::SolutionSuggestionsFeedbackWorker, type: :worker do
  let(:worker) { described_class.new }

  describe '#action_id' do
    it 'resolves SLACK via action_block.action_id' do
      params = { 'channel_type' => 'SLACK', 'action_block' => { 'action_id' => 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES' } }
      expect(worker.action_id(params)).to eq('FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES')
    end

    it 'resolves MS_TEAMS via action_block.payload.value.action_id' do
      params = {
        'channel_type' => 'MS_TEAMS',
        'action_block' => { 'payload' => { 'value' => { 'action_id' => 'FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO' } } }
      }
      expect(worker.action_id(params)).to eq('FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO')
    end

    it 'resolves GCHAT via action_block.action_id' do
      params = { 'channel_type' => 'GCHAT', 'action_block' => { 'action_id' => 'FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES' } }
      expect(worker.action_id(params)).to eq('FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES')
    end
  end

  describe '#perform' do
    it 'routes the GCHAT DM thumbs-up action to the gchat handler' do
      handler_instance = instance_double(
        ServiceBot::ExperienceHandler::Gchat::SolutionSuggestionsFeedback::DmScope::Yes,
        call: nil
      )
      allow(ServiceBot::ExperienceHandler::Gchat::SolutionSuggestionsFeedback::DmScope::Yes)
        .to receive(:new).and_return(handler_instance)
      allow(worker).to receive(:set_current_user)

      params = {
        'channel_type' => 'GCHAT',
        'action_block' => { 'action_id' => 'FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES' }
      }

      worker.perform(params: params)

      expect(handler_instance).to have_received(:call)
    end
  end
end
