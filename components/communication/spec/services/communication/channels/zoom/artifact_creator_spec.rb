# frozen_string_literal: true

require 'rails_helper'
require_relative '../../../../spec_helper'

RSpec.describe Communication::Channels::Zoom::ArtifactCreator do
  include CommunicationHelper

  let(:communication_id) { 123 }
  let(:workspace_id) { 456 }
  let(:logger_context) do
    {
      account_id: 789,
      ticket_id: 101112,
      communication_id: communication_id
    }
  end
  let(:creator) { described_class.new(communication_id, workspace_id, logger_context) }
  let(:attachment) { double('attachment', id: 1, destroy: true) }
  let(:recording_file) do
    {
      transcript_id: 'transcript_123',
      recording_start: 1640995200000,
      recording_end: 1640998800000
    }
  end

  before do
    @account.make_current
    allow(Account).to receive(:current).and_return(@account)
  end

  describe '#create' do
    context 'when creation is successful' do
      let(:artifact) { double('artifact', id: 1) }

      before do
        # Mock current transcript count
        relation_mock = double('relation', count: 2)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)

        # Mock race condition handler
        race_handler = double('race_condition_handler')
        allow(MultiKeyEntityCreationRaceConditionHandler).to receive(:new).and_return(race_handler)
        allow(race_handler).to receive(:creation_allowed?).and_return(false) # limit not reached
        allow(race_handler).to receive(:decrease_counter)

        # Mock artifact creation
        allow(Communication::CommunicationArtifact).to receive(:create!).and_return(artifact)
        allow(Helpdesk::SharedAttachment).to receive(:create!)
      end

      it 'creates the artifact successfully' do
        result = creator.create(attachment, recording_file)
        expect(result).to eq(artifact)
      end

      it 'creates the communication artifact with correct attributes' do
        expect(Communication::CommunicationArtifact).to receive(:create!).with(
          communication_id: communication_id,
          account_id: @account.id,
          workspace_id: workspace_id,
          artifact_id: 'transcript_123',
          recording_start_time: Time.at(1640995200).utc,
          recording_end_time: Time.at(1640998800).utc,
          artifact_type: :transcript
        )
        creator.create(attachment, recording_file)
      end

      it 'creates the shared attachment' do
        expect(Helpdesk::SharedAttachment).to receive(:create!).with(
          attachment: attachment,
          shared_attachable: artifact
        )
        creator.create(attachment, recording_file)
      end

      it 'decreases the race condition counter' do
        race_handler = double('race_condition_handler')
        allow(MultiKeyEntityCreationRaceConditionHandler).to receive(:new).and_return(race_handler)
        allow(race_handler).to receive(:creation_allowed?).and_return(false)
        allow(Communication::CommunicationArtifact).to receive(:create!).and_return(artifact)
        allow(Helpdesk::SharedAttachment).to receive(:create!)

        expect(race_handler).to receive(:decrease_counter)
        creator.create(attachment, recording_file)
      end
    end

    context 'when transcript limit is reached' do
      before do
        relation_mock = double('relation', count: 3)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)

        race_handler = double('race_condition_handler')
        allow(MultiKeyEntityCreationRaceConditionHandler).to receive(:new).and_return(race_handler)
        allow(race_handler).to receive(:creation_allowed?).and_return(true) # limit reached
      end

      it 'returns nil when limit reached' do
        result = creator.create(attachment, recording_file)
        expect(result).to be_nil
      end

      it 'destroys the attachment when limit reached' do
        expect(attachment).to receive(:destroy)
        creator.create(attachment, recording_file)
      end

      it 'logs limit reached message' do
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Transcript limit reached via race condition handler/)
        creator.create(attachment, recording_file)
      end
    end

    context 'when duplicate artifact exists' do
      before do
        relation_mock = double('relation', count: 2)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)

        race_handler = double('race_condition_handler')
        allow(MultiKeyEntityCreationRaceConditionHandler).to receive(:new).and_return(race_handler)
        allow(race_handler).to receive(:creation_allowed?).and_return(false)
        allow(race_handler).to receive(:decrease_counter)

        # Simulate duplicate key error
        allow(Communication::CommunicationArtifact).to receive(:create!)
          .and_raise(ActiveRecord::RecordNotUnique.new('Duplicate entry'))
      end

      it 'returns nil for duplicate artifacts' do
        result = creator.create(attachment, recording_file)
        expect(result).to be_nil
      end

      it 'destroys the attachment on duplicate' do
        expect(attachment).to receive(:destroy)
        creator.create(attachment, recording_file)
      end

      it 'decreases the race condition counter on duplicate' do
        race_handler = double('race_condition_handler')
        allow(MultiKeyEntityCreationRaceConditionHandler).to receive(:new).and_return(race_handler)
        allow(race_handler).to receive(:creation_allowed?).and_return(false)
        allow(Communication::CommunicationArtifact).to receive(:create!)
          .and_raise(ActiveRecord::RecordNotUnique.new('Duplicate entry'))

        expect(race_handler).to receive(:decrease_counter)
        creator.create(attachment, recording_file)
      end

      it 'logs duplicate artifact message' do
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Duplicate artifact detected, skipping/)
        creator.create(attachment, recording_file)
      end
    end

    context 'when artifact creation fails with other errors' do
      before do
        relation_mock = double('relation', count: 2)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)

        race_handler = double('race_condition_handler')
        allow(MultiKeyEntityCreationRaceConditionHandler).to receive(:new).and_return(race_handler)
        allow(race_handler).to receive(:creation_allowed?).and_return(false)
        allow(race_handler).to receive(:decrease_counter)

        # Simulate other database error
        allow(Communication::CommunicationArtifact).to receive(:create!)
          .and_raise(ActiveRecord::RecordInvalid.new)
      end

      it 'destroys the attachment on error' do
        expect(attachment).to receive(:destroy)
        result = creator.create(attachment, recording_file)
        expect(result).to be_nil
      end

      it 'decreases the race condition counter on error' do
        race_handler = double('race_condition_handler')
        allow(MultiKeyEntityCreationRaceConditionHandler).to receive(:new).and_return(race_handler)
        allow(race_handler).to receive(:creation_allowed?).and_return(false)
        allow(Communication::CommunicationArtifact).to receive(:create!)
          .and_raise(ActiveRecord::RecordInvalid.new)

        expect(race_handler).to receive(:decrease_counter)
        result = creator.create(attachment, recording_file)
        expect(result).to be_nil
      end

      it 'logs error and returns nil' do
        allow(Rails.logger).to receive(:error)
        expect(Rails.logger).to receive(:error).with(/Error creating artifact record/)
        result = creator.create(attachment, recording_file)
        expect(result).to be_nil
      end
    end

    context 'when general error occurs' do
      before do
        # Mock to raise error during setup
        allow(Communication::CommunicationArtifact).to receive(:where)
          .and_raise(StandardError.new('Database connection error'))
      end

      it 'handles general errors and destroys attachment' do
        allow(Rails.logger).to receive(:error)
        expect(Rails.logger).to receive(:error).with(/Error creating artifact record/)
        expect(attachment).to receive(:destroy)

        result = creator.create(attachment, recording_file)
        expect(result).to be_nil
      end
    end
  end

  describe 'race condition handler setup' do
    it 'creates handler with correct parameters' do
      expect(MultiKeyEntityCreationRaceConditionHandler).to receive(:new).with(
        redis_key_symbol: Communication::ZoomConstants::REDIS_KEY_ZOOM_TRANSCRIPT_CREATION,
        custom_key_values: [communication_id]
      )

      relation_mock = double('relation', count: 0)
      allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)
      race_handler = double('race_condition_handler')
      allow(MultiKeyEntityCreationRaceConditionHandler).to receive(:new).and_return(race_handler)
      allow(race_handler).to receive(:creation_allowed?).and_return(true)

      creator.create(attachment, recording_file)
    end
  end

  describe 'transcript count query' do
    it 'queries with correct parameters' do
      expect(Communication::CommunicationArtifact).to receive(:where).with(
        communication_id: communication_id,
        artifact_type: :transcript
      )

      relation_mock = double('relation', count: 0)
      allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)
      race_handler = double('race_condition_handler')
      allow(MultiKeyEntityCreationRaceConditionHandler).to receive(:new).and_return(race_handler)
      allow(race_handler).to receive(:creation_allowed?).and_return(true)

      creator.create(attachment, recording_file)
    end
  end

  describe 'timestamp conversion' do
    it 'converts millisecond timestamps to UTC time objects' do
      relation_mock = double('relation', count: 0)
      allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)

      race_handler = double('race_condition_handler')
      allow(MultiKeyEntityCreationRaceConditionHandler).to receive(:new).and_return(race_handler)
      allow(race_handler).to receive(:creation_allowed?).and_return(false)
      allow(race_handler).to receive(:decrease_counter)

      artifact = double('artifact', id: 1)
      allow(Helpdesk::SharedAttachment).to receive(:create!)

      expect(Communication::CommunicationArtifact).to receive(:create!).with(
        hash_including(
          recording_start_time: Time.at(1640995200).utc,
          recording_end_time: Time.at(1640998800).utc
        )
      ).and_return(artifact)

      creator.create(attachment, recording_file)
    end
  end

  describe 'logger context handling' do
    context 'with minimal context' do
      let(:creator) { described_class.new(communication_id, workspace_id, {}) }

      before do
        relation_mock = double('relation', count: 0)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)

        race_handler = double('race_condition_handler')
        allow(MultiKeyEntityCreationRaceConditionHandler).to receive(:new).and_return(race_handler)
        allow(race_handler).to receive(:creation_allowed?).and_return(true)
      end

      it 'handles empty logger context gracefully' do
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Transcript limit reached via race condition handler/)

        result = creator.create(attachment, recording_file)
        expect(result).to be_nil
      end
    end
  end
end
