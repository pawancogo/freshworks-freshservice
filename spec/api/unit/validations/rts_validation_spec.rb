# frozen_string_literal: true

require 'spec_helper'
RSpec.describe RtsValidation do

  context 'when source is fs_solution_article' do
    it 'is valid when channel_name is *' do
      validator = RtsValidation.new(channel_name: ['*'], source: 'fs_solution_article')
      expect(validator).to be_valid
    end

    it 'is valid when channel_name is in allowed list' do
      validator = RtsValidation.new(channel_name: %W[new_article_123_123_#{Random.uuid} fs_writing_assistant_123_123_#{Random.uuid}], source: 'fs_solution_article')
      expect(validator).to be_valid
    end
  end

  context 'when source is ticket_details and channel_name is not in allowed list' do
    it 'is invalid' do
      validator = RtsValidation.new(channel_name: [Faker::Lorem.word], source: 'ticket_details')
      expect(validator).not_to be_valid
    end
  end

  context 'when source is ticket_details and channel_name is in allowed list' do
    it 'is valid' do
      validator = RtsValidation.new(channel_name: %W[fs_contextual_collab_conversation_summary_123_123 fs_writing_assistant_123_123_#{Random.uuid}], source: 'ticket_details')
      expect(validator).to be_valid
    end
  end

  context 'when source is change_details and channel_name is not in allowed list' do
    it 'is invalid' do
      validator = RtsValidation.new(channel_name: [Faker::Lorem.word], source: 'change_details')
      expect(validator).not_to be_valid
    end
  end

  context 'when source is change_details and channel_name is in allowed list' do
    it 'is valid' do
      validator = RtsValidation.new(channel_name: %W[fs_change_update fs_writing_assistant_123_123_#{Random.uuid}], source: 'change_details')
      expect(validator).to be_valid
    end
  end

  context 'when source is maintenance_window and channel_name is in allowed list' do
    it 'is valid' do
      validator = RtsValidation.new(channel_name: %W[fs_writing_assistant_123_123_#{Random.uuid}], source: 'maintenance_window')
      expect(validator).to be_valid
    end
  end

  context 'when source is maintenance_window and channel_name is not in allowed list' do
    it 'is invalid' do
      validator = RtsValidation.new(channel_name: [Faker::Lorem.word], source: 'maintenance_window')
      expect(validator).not_to be_valid
    end
  end
end
