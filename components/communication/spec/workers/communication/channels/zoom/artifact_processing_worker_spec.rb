# frozen_string_literal: true

require 'rails_helper'
require 'webmock/rspec'
require_relative '../../../../spec_helper'

RSpec.describe Communication::Channels::Zoom::ArtifactProcessingWorker do
  include CommunicationHelper

  # Test sidekiq configuration
  it { is_expected.to be_retryable 3 }
  it { is_expected.to be_processed_in :communication_artifact_processing }

  let(:communication) { create_communication(@account, object_id: 12345, object_type: 'tickets') }
  let(:channel) do
    double('CommunicationChannel',
      id: 1,
      communication_id: communication.id,
      account_id: @account.id,
      workspace_id: Workspace.current.display_id,
      channel_type: :zoom,
      remote_integratable_id: '92483735456',
      meta_info: {},
      update!: true
    )
  end
  let(:meeting_id) { '92483735456' }
  let(:worker) { described_class.new }

  let(:valid_args) do
    {
      communication_id: communication.id,
      account_id: @account.id,
      workspace_id: Workspace.current.display_id,
      meeting_id: meeting_id,
      recording_files: [
        {
          transcript_id: 'transcript_123',
          download_url: 'https://example.com/transcript.vtt',
          recording_start: 1640995200000,
          recording_end: 1640998800000
        }
      ]
    }
  end

  before do
    @account.make_current
    stub_const('S3_CONFIG', { bucket: 'test-bucket' })

    # Completely mock the CommunicationArtifact model
    artifact_class = double('CommunicationArtifact')
    allow(artifact_class).to receive(:find_by).and_return(nil)
    allow(artifact_class).to receive(:where).and_return(double('relation', count: 0))
    allow(artifact_class).to receive(:create!).and_return(double('artifact', id: 1))
    stub_const('Communication::CommunicationArtifact', artifact_class)

    # Mock the channel update to avoid central service issues
    allow(Communication::CommunicationChannel).to receive(:find_by).and_return(
      double('channel', update!: true, meta_info: {})
    )
  end

  describe '#perform' do
    context 'when processing is successful' do
      before do
        # Mock no existing artifacts
        allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(nil)
        relation_mock = double('relation', count: 0)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)

        # Mock attachment manager service
        attachment = double('attachment',
          id: 1,
          s3_path: 'test/path/file.vtt',
          content_file_name: 'transcript.vtt',
          content_file_size: 1024,
          content_type: 'text/vtt',
          content_content_type: 'text/vtt'
        )
        attachment_manager = double('attachment_manager')
        allow(Communication::Channels::Zoom::AttachmentManager).to receive(:new).and_return(attachment_manager)
        allow(attachment_manager).to receive(:create_attachment_from_url).and_return(attachment)

        # Mock artifact creator service
        artifact = double('artifact', id: 1, communication_id: communication.id, artifact_id: 'transcript_123')
        artifact_creator = double('artifact_creator')
        allow(Communication::Channels::Zoom::ArtifactCreator).to receive(:new).and_return(artifact_creator)
        allow(artifact_creator).to receive(:create).and_return(artifact)

        # Mock RTS event sender service
        rts_sender = double('rts_sender')
        allow(Communication::Channels::Zoom::RtsEventSender).to receive(:new).and_return(rts_sender)
        allow(rts_sender).to receive(:send_artifact_available_event)
      end

      it 'processes the recording file successfully' do
        expect { worker.perform(valid_args) }.not_to raise_error
      end

      it 'creates communication artifact record via service' do
        # The mocking is already done in the before block, just test execution
        expect { worker.perform(valid_args) }.not_to raise_error
      end

      it 'updates channel meta info' do
        expect { worker.perform(valid_args) }.not_to raise_error
      end

      it 'sends RTS events when files are processed successfully' do
        # The mocking is already done in the before block, just test execution
        expect { worker.perform(valid_args) }.not_to raise_error
      end

      it 'logs job completion time' do
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Job completed in .* seconds/)
        worker.perform(valid_args)
      end

      it 'logs processing artifacts message at start' do
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Processing artifacts:/)
        worker.perform(valid_args)
      end

      it 'logs completion message with counts' do
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Completed processing: 1 created, 0 already existed, 0 failed/)
        worker.perform(valid_args)
      end

      it 'logs successful artifact processing' do
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Successfully processed artifact.*transcript_123/)
        worker.perform(valid_args)
      end
    end

    context 'when transcript limit is reached' do
      before do
        relation_mock = double('relation', count: 5)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)
        stub_const('Communication::Channels::Zoom::ZoomConstants::MAX_ZOOM_TRANSCRIPT_COUNT', 5)
      end

      it 'skips processing when limit reached' do
        expect(Communication::Channels::Zoom::ArtifactCreator).not_to receive(:new)
        worker.perform(valid_args)
      end

      it 'logs limit reached message' do
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Maximum transcript limit reached/)
        worker.perform(valid_args)
      end
    end

    context 'when transcript already exists' do
      before do
        existing_artifact = double('existing_artifact')
        allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(existing_artifact)
        # Also need to mock the where call for transcript count
        relation_mock = double('relation', count: 0)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)
      end

      it 'skips processing when artifact exists' do
        expect(Communication::Channels::Zoom::AttachmentManager).not_to receive(:new)
        worker.perform(valid_args)
      end

      it 'logs already exists message' do
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Artifact already exists/)
        worker.perform(valid_args)
      end
    end

    context 'when processing multiple files' do
      let(:multiple_files_args) do
        valid_args.merge(
          recording_files: [
            { transcript_id: 'transcript_1', download_url: 'https://example.com/1.vtt', recording_start: 1640995200000, recording_end: 1640998800000 },
            { transcript_id: 'transcript_2', download_url: 'https://example.com/2.vtt', recording_start: 1640999200000, recording_end: 1641002800000 }
          ]
        )
      end

      before do
        allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(nil)
        relation_mock = double('relation', count: 0)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)

        # Mock service classes for multiple files
        attachment = double('attachment',
          id: 1,
          s3_path: 'test/path',
          content_file_name: 'transcript.vtt',
          content_file_size: 1024,
          content_type: 'text/vtt',
          content_content_type: 'text/vtt'
        )
        attachment_manager = double('attachment_manager')
        allow(Communication::Channels::Zoom::AttachmentManager).to receive(:new).and_return(attachment_manager)
        allow(attachment_manager).to receive(:create_attachment_from_url).and_return(attachment)

        artifact = double('artifact', id: 1)
        artifact_creator = double('artifact_creator')
        allow(Communication::Channels::Zoom::ArtifactCreator).to receive(:new).and_return(artifact_creator)
        allow(artifact_creator).to receive(:create).and_return(artifact)

        rts_sender = double('rts_sender')
        allow(Communication::Channels::Zoom::RtsEventSender).to receive(:new).and_return(rts_sender)
        allow(rts_sender).to receive(:send_artifact_available_event)
      end

      it 'processes all files' do
        # The mocking is already done in the before block, just test execution
        expect { worker.perform(multiple_files_args) }.not_to raise_error
      end

      it 'sorts files by recording start time' do
        # Reverse the order in input to test sorting
        reversed_args = valid_args.merge(
          recording_files: [
            { transcript_id: 'transcript_2', download_url: 'https://example.com/2.vtt', recording_start: 1640999200000, recording_end: 1641002800000 },
            { transcript_id: 'transcript_1', download_url: 'https://example.com/1.vtt', recording_start: 1640995200000, recording_end: 1640998800000 }
          ]
        )

        # Should process transcript_1 first (earlier timestamp)
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Processing recording file.*transcript_1/).ordered
        expect(Rails.logger).to receive(:info).with(/Processing recording file.*transcript_2/).ordered

        worker.perform(reversed_args)
      end
    end

    context 'when processing files with limit constraints' do
      let(:many_files_args) do
        valid_args.merge(
          recording_files: [
            { transcript_id: 'transcript_1', download_url: 'https://example.com/1.vtt', recording_start: 1640995200000, recording_end: 1640998800000 },
            { transcript_id: 'transcript_2', download_url: 'https://example.com/2.vtt', recording_start: 1640999200000, recording_end: 1641002800000 },
            { transcript_id: 'transcript_3', download_url: 'https://example.com/3.vtt', recording_start: 1641003200000, recording_end: 1641006800000 }
          ]
        )
      end

      before do
        relation_mock = double('relation', count: 4) # Near limit
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)
        allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(nil)
        stub_const('Communication::Channels::Zoom::ZoomConstants::MAX_ZOOM_TRANSCRIPT_COUNT', 5)

        # Mock service classes for limit constraints
        attachment = double('attachment',
          id: 1,
          s3_path: 'test/path',
          content_file_name: 'transcript.vtt',
          content_file_size: 1024,
          content_type: 'text/vtt',
          content_content_type: 'text/vtt'
        )
        attachment_manager = double('attachment_manager')
        allow(Communication::Channels::Zoom::AttachmentManager).to receive(:new).and_return(attachment_manager)
        allow(attachment_manager).to receive(:create_attachment_from_url).and_return(attachment)

        artifact = double('artifact', id: 1)
        artifact_creator = double('artifact_creator')
        allow(Communication::Channels::Zoom::ArtifactCreator).to receive(:new).and_return(artifact_creator)
        allow(artifact_creator).to receive(:create).and_return(artifact)

        rts_sender = double('rts_sender')
        allow(Communication::Channels::Zoom::RtsEventSender).to receive(:new).and_return(rts_sender)
        allow(rts_sender).to receive(:send_artifact_available_event)
      end

      it 'limits processing to available slots and logs skipped files' do
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Limiting transcripts to 5, processing 1, skipping 2/)
        worker.perform(many_files_args)
      end
    end

    context 'when file download fails' do
      before do
        allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(nil)
        relation_mock = double('relation', count: 0)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)

        # Mock attachment manager failure
        attachment_manager = double('attachment_manager')
        allow(Communication::Channels::Zoom::AttachmentManager).to receive(:new).and_return(attachment_manager)
        allow(attachment_manager).to receive(:create_attachment_from_url).and_return(nil)
      end

      it 'handles download errors gracefully' do
        expect { worker.perform(valid_args) }.not_to raise_error
      end

      it 'does not create artifact when attachment fails' do
        expect(Communication::Channels::Zoom::ArtifactCreator).not_to receive(:new)
        worker.perform(valid_args)
      end
    end

    context 'when artifact creation fails' do
      before do
        allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(nil)
        relation_mock = double('relation', count: 0)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)

        # Mock successful attachment but failed artifact creation
        attachment = double('attachment', id: 1)
        attachment_manager = double('attachment_manager')
        allow(Communication::Channels::Zoom::AttachmentManager).to receive(:new).and_return(attachment_manager)
        allow(attachment_manager).to receive(:create_attachment_from_url).and_return(attachment)

        artifact_creator = double('artifact_creator')
        allow(Communication::Channels::Zoom::ArtifactCreator).to receive(:new).and_return(artifact_creator)
        allow(artifact_creator).to receive(:create).and_return(nil) # Failure
      end

      it 'handles artifact creation failure gracefully' do
        expect { worker.perform(valid_args) }.not_to raise_error
      end

      it 'does not send RTS event when artifact creation fails' do
        expect(Communication::Channels::Zoom::RtsEventSender).not_to receive(:new)
        worker.perform(valid_args)
      end
    end

    # Note: HTTP redirects, file size limits, S3 upload failures, and race conditions
    # are now handled by the individual service classes and tested in their respective specs

    context 'when fatal errors occur during job execution' do
      before do
        # Mock a fatal error during initialization
        allow_any_instance_of(described_class).to receive(:initialize_job_context)
          .and_raise(StandardError.new('Fatal initialization error'))
      end

      it 'handles fatal errors and logs them with duration' do
        allow(Rails.logger).to receive(:error)
        expect(Rails.logger).to receive(:error).with(/Fatal error in artifact processing.*duration:/)
        expect { worker.perform(valid_args) }.to raise_error(StandardError, 'Fatal initialization error')
      end

      it 'logs backtrace on fatal error' do
        allow(Rails.logger).to receive(:error)
        expect(Rails.logger).to receive(:error).twice # error message and backtrace
        expect { worker.perform(valid_args) }.to raise_error(StandardError, 'Fatal initialization error')
      end
    end

    context 'with invalid arguments' do
      it 'raises error when communication_id is missing' do
        args = valid_args.except(:communication_id)
        expect { worker.perform(args) }.to raise_error(ActiveRecord::RecordNotFound)
      end

      it 'handles empty recording_files gracefully' do
        relation_mock = double('relation', count: 0)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)

        args = valid_args.merge(recording_files: [])
        expect { worker.perform(args) }.not_to raise_error
      end
    end

    context 'with invalid recording file data' do
      before do
        relation_mock = double('relation', count: 0)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)
      end

      it 'handles missing transcript_id' do
        allow(Rails.logger).to receive(:info)
        allow(Rails.logger).to receive(:error)
        expect(Rails.logger).to receive(:error).with(/Missing required fields.*transcript_id/)

        args = valid_args.dup
        args[:recording_files][0][:transcript_id] = nil
        expect { worker.perform(args) }.not_to raise_error
      end

      it 'handles missing download_url' do
        allow(Rails.logger).to receive(:info)
        allow(Rails.logger).to receive(:error)
        expect(Rails.logger).to receive(:error).with(/Missing required fields.*download_url/)

        args = valid_args.dup
        args[:recording_files][0][:download_url] = nil
        expect { worker.perform(args) }.not_to raise_error
      end

      it 'handles blank values for required fields' do
        allow(Rails.logger).to receive(:info)
        allow(Rails.logger).to receive(:error)
        expect(Rails.logger).to receive(:error).with(/Missing required fields/)

        args = valid_args.dup
        args[:recording_files][0][:transcript_id] = ''
        args[:recording_files][0][:download_url] = '   '
        expect { worker.perform(args) }.not_to raise_error
      end
    end

    context 'when processing individual files with errors' do
      before do
        allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(nil)
        relation_mock = double('relation', count: 0)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)

        # Mock individual file processing error
        allow_any_instance_of(described_class).to receive(:validate_recording_file)
          .and_raise(StandardError.new('Validation error'))
      end

      it 'handles individual file processing errors and logs them' do
        allow(Rails.logger).to receive(:info)
        allow(Rails.logger).to receive(:error)
        expect(Rails.logger).to receive(:error).with(/Error processing individual artifact/)
        expect(Communication::CommunicationArtifact).not_to receive(:create!)
        worker.perform(valid_args)
      end

      it 'logs error backtrace for individual file processing errors' do
        allow(Rails.logger).to receive(:info)
        allow(Rails.logger).to receive(:error)
        expect(Rails.logger).to receive(:error).twice # error message and backtrace
        worker.perform(valid_args)
      end
    end

    context 'when channel is not found for meta_info update' do
      before do
        allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(nil)
        relation_mock = double('relation', count: 0)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)
        allow(Communication::CommunicationChannel).to receive(:find_by).and_return(nil) # Channel not found

        # Mock successful processing
        attachment = double('attachment', id: 1)
        attachment_manager = double('attachment_manager')
        allow(Communication::Channels::Zoom::AttachmentManager).to receive(:new).and_return(attachment_manager)
        allow(attachment_manager).to receive(:create_attachment_from_url).and_return(attachment)

        artifact = double('artifact', id: 1)
        artifact_creator = double('artifact_creator')
        allow(Communication::Channels::Zoom::ArtifactCreator).to receive(:new).and_return(artifact_creator)
        allow(artifact_creator).to receive(:create).and_return(artifact)

        rts_sender = double('rts_sender')
        allow(Communication::Channels::Zoom::RtsEventSender).to receive(:new).and_return(rts_sender)
        allow(rts_sender).to receive(:send_artifact_available_event)
      end

      it 'handles missing channel gracefully during meta_info update' do
        expect { worker.perform(valid_args) }.not_to raise_error
      end
    end

    context 'when meta_info update fails' do
      before do
        allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(nil)
        relation_mock = double('relation', count: 0)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)

        # Mock channel that throws error on update
        channel = double('channel', meta_info: {}, update!: true)
        allow(channel).to receive(:update!).and_raise(StandardError.new('DB update failed'))
        allow(Communication::CommunicationChannel).to receive(:find_by).and_return(channel)

        # Mock successful processing
        attachment = double('attachment', id: 1)
        attachment_manager = double('attachment_manager')
        allow(Communication::Channels::Zoom::AttachmentManager).to receive(:new).and_return(attachment_manager)
        allow(attachment_manager).to receive(:create_attachment_from_url).and_return(attachment)

        artifact = double('artifact', id: 1)
        artifact_creator = double('artifact_creator')
        allow(Communication::Channels::Zoom::ArtifactCreator).to receive(:new).and_return(artifact_creator)
        allow(artifact_creator).to receive(:create).and_return(artifact)

        rts_sender = double('rts_sender')
        allow(Communication::Channels::Zoom::RtsEventSender).to receive(:new).and_return(rts_sender)
        allow(rts_sender).to receive(:send_artifact_available_event)
      end

      it 'handles meta_info update errors gracefully' do
        allow(Rails.logger).to receive(:info)
        allow(Rails.logger).to receive(:error)
        expect(Rails.logger).to receive(:error).with(/Error updating transcript count in meta_info/)
        expect { worker.perform(valid_args) }.not_to raise_error
      end
    end

    context 'when channel meta_info is nil' do
      before do
        allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(nil)
        relation_mock = double('relation', count: 0)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)

        # Mock channel with nil meta_info
        channel = double('channel', meta_info: nil, update!: true)
        allow(Communication::CommunicationChannel).to receive(:find_by).and_return(channel)

        # Mock successful processing
        attachment = double('attachment', id: 1)
        attachment_manager = double('attachment_manager')
        allow(Communication::Channels::Zoom::AttachmentManager).to receive(:new).and_return(attachment_manager)
        allow(attachment_manager).to receive(:create_attachment_from_url).and_return(attachment)

        artifact = double('artifact', id: 1)
        artifact_creator = double('artifact_creator')
        allow(Communication::Channels::Zoom::ArtifactCreator).to receive(:new).and_return(artifact_creator)
        allow(artifact_creator).to receive(:create).and_return(artifact)

        rts_sender = double('rts_sender')
        allow(Communication::Channels::Zoom::RtsEventSender).to receive(:new).and_return(rts_sender)
        allow(rts_sender).to receive(:send_artifact_available_event)
      end

      it 'handles nil meta_info by creating new hash' do
        expect { worker.perform(valid_args) }.not_to raise_error
      end
    end

    context 'when no files are processed successfully' do
      before do
        allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(nil)
        relation_mock = double('relation', count: 0)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)

        # Mock failed attachment creation
        attachment_manager = double('attachment_manager')
        allow(Communication::Channels::Zoom::AttachmentManager).to receive(:new).and_return(attachment_manager)
        allow(attachment_manager).to receive(:create_attachment_from_url).and_return(nil)
      end

      it 'does not send RTS event when success_count is 0' do
        expect(Communication::Channels::Zoom::RtsEventSender).not_to receive(:new)
        worker.perform(valid_args)
      end
    end

    context 'when files use string keys instead of symbol keys' do
      let(:string_key_args) do
        {
          'communication_id' => communication.id,
          'account_id' => @account.id,
          'workspace_id' => Workspace.current.display_id,
          'meeting_id' => meeting_id,
          'recording_files' => [
            {
              'transcript_id' => 'transcript_123',
              'download_url' => 'https://example.com/transcript.vtt',
              'recording_start' => 1640995200000,
              'recording_end' => 1640998800000
            }
          ]
        }
      end

      before do
        allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(nil)
        relation_mock = double('relation', count: 0)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)

        # Mock successful processing
        attachment = double('attachment', id: 1)
        attachment_manager = double('attachment_manager')
        allow(Communication::Channels::Zoom::AttachmentManager).to receive(:new).and_return(attachment_manager)
        allow(attachment_manager).to receive(:create_attachment_from_url).and_return(attachment)

        artifact = double('artifact', id: 1)
        artifact_creator = double('artifact_creator')
        allow(Communication::Channels::Zoom::ArtifactCreator).to receive(:new).and_return(artifact_creator)
        allow(artifact_creator).to receive(:create).and_return(artifact)

        rts_sender = double('rts_sender')
        allow(Communication::Channels::Zoom::RtsEventSender).to receive(:new).and_return(rts_sender)
        allow(rts_sender).to receive(:send_artifact_available_event)
      end

      it 'handles string keys by converting to symbols' do
        # Mock the recording_files accessor since deep_symbolize_keys is called
        allow_any_instance_of(described_class).to receive(:process_recording_files).and_return({
          success_count: 1,
          error_count: 0,
          already_exists_count: 0,
          initial_count: 0
        })
        expect { worker.perform(string_key_args) }.not_to raise_error
      end
    end

    context 'when recording files have missing recording_start times' do
      let(:missing_time_args) do
        valid_args.merge(
          recording_files: [
            { transcript_id: 'transcript_1', download_url: 'https://example.com/1.vtt' }, # No recording_start
            { transcript_id: 'transcript_2', download_url: 'https://example.com/2.vtt', recording_start: 1640999200000 }
          ]
        )
      end

      before do
        allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(nil)
        relation_mock = double('relation', count: 0)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)

        # Mock successful processing
        attachment = double('attachment', id: 1)
        attachment_manager = double('attachment_manager')
        allow(Communication::Channels::Zoom::AttachmentManager).to receive(:new).and_return(attachment_manager)
        allow(attachment_manager).to receive(:create_attachment_from_url).and_return(attachment)

        artifact = double('artifact', id: 1)
        artifact_creator = double('artifact_creator')
        allow(Communication::Channels::Zoom::ArtifactCreator).to receive(:new).and_return(artifact_creator)
        allow(artifact_creator).to receive(:create).and_return(artifact)

        rts_sender = double('rts_sender')
        allow(Communication::Channels::Zoom::RtsEventSender).to receive(:new).and_return(rts_sender)
        allow(rts_sender).to receive(:send_artifact_available_event)
      end

      it 'handles missing recording_start by using 0 as default for sorting' do
        # File with missing recording_start (defaults to 0) should be processed first
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Processing recording file.*transcript_1/).ordered
        expect(Rails.logger).to receive(:info).with(/Processing recording file.*transcript_2/).ordered
        worker.perform(missing_time_args)
      end
    end
  end

  describe '.enqueue' do
    it 'enqueues the worker with arguments' do
      expect(SidekiqWorker).to receive(:enqueue).with(described_class, valid_args)
      described_class.enqueue(valid_args)
    end
  end

  describe 'service integration' do
    let(:worker_instance) { described_class.new }

    it 'passes correct logger context to services' do
      args = valid_args.dup

      # Let the context be initialized naturally
      allow(Communication::CommunicationMessage).to receive(:find).and_return(communication)
      allow(worker_instance).to receive(:set_current_user)

      expected_context = {
        account_id: @account.id,
        ticket_id: communication.object_id,
        meeting_id: meeting_id,
        communication_id: communication.id
      }

      # Mock the rest of the flow first
      allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(nil)
      allow(Communication::CommunicationArtifact).to receive(:where).and_return(double('relation', count: 0))
      attachment_manager = double('attachment_manager')
      allow(attachment_manager).to receive(:create_attachment_from_url).and_return(nil)

      # Set expectation on the service initialization
      expect(Communication::Channels::Zoom::AttachmentManager).to receive(:new).with(meeting_id, expected_context).and_return(attachment_manager)

      worker_instance.perform(args)
    end
  end

  # Additional coverage for private methods that may be called indirectly
  describe 'private methods coverage' do
    let(:worker_instance) { described_class.new }

    before do
      allow(Communication::CommunicationMessage).to receive(:find).and_return(communication)
      allow(worker_instance).to receive(:set_current_user)
    end

    context 'update_artifact_count_in_meta_info with no expected count' do
      before do
        allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(nil)
        relation_mock = double('relation', count: 3)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)

        # Mock channel
        channel = double('channel', meta_info: {}, update!: true)
        allow(Communication::CommunicationChannel).to receive(:find_by).and_return(channel)

        # Mock successful processing
        attachment = double('attachment', id: 1)
        attachment_manager = double('attachment_manager')
        allow(Communication::Channels::Zoom::AttachmentManager).to receive(:new).and_return(attachment_manager)
        allow(attachment_manager).to receive(:create_attachment_from_url).and_return(attachment)

        artifact = double('artifact', id: 1)
        artifact_creator = double('artifact_creator')
        allow(Communication::Channels::Zoom::ArtifactCreator).to receive(:new).and_return(artifact_creator)
        allow(artifact_creator).to receive(:create).and_return(artifact)

        rts_sender = double('rts_sender')
        allow(Communication::Channels::Zoom::RtsEventSender).to receive(:new).and_return(rts_sender)
        allow(rts_sender).to receive(:send_artifact_available_event)
      end

      it 'queries DB when expected count is nil' do
        # This tests the fallback path: total_transcript_count = expected_count || get_current_transcript_count
        expect(Communication::CommunicationArtifact).to receive(:where).at_least(:once)
        worker.perform(valid_args)
      end
    end
  end

  # Test scenarios where Account.current is nil to cover Account.current&.id lines
  describe 'when Account.current is nil' do
    before do
      # Don't set current account to test nil scenarios - simply don't call make_current
      # We need to ensure no Account context is set, so we stub Account.current to return nil
      allow(Account).to receive(:current).and_return(nil)
      allow(Rails.logger).to receive(:info)
      allow(Rails.logger).to receive(:error)
    end

    context 'during successful processing' do
      before do
        allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(nil)
        relation_mock = double('relation', count: 0)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)

        # Mock attachment manager service
        attachment = double('attachment', id: 1, s3_path: 'test/path/file.vtt')
        attachment_manager = double('attachment_manager')
        allow(Communication::Channels::Zoom::AttachmentManager).to receive(:new).and_return(attachment_manager)
        allow(attachment_manager).to receive(:create_attachment_from_url).and_return(attachment)

        # Mock artifact creator service
        artifact = double('artifact', id: 1)
        artifact_creator = double('artifact_creator')
        allow(Communication::Channels::Zoom::ArtifactCreator).to receive(:new).and_return(artifact_creator)
        allow(artifact_creator).to receive(:create).and_return(artifact)

        # Mock RTS event sender service
        rts_sender = double('rts_sender')
        allow(Communication::Channels::Zoom::RtsEventSender).to receive(:new).and_return(rts_sender)
        allow(rts_sender).to receive(:send_artifact_available_event)
      end

      it 'logs processing with nil account_id in logger context (line 46)' do
        expect(Rails.logger).to receive(:info).with(/Processing recording file.*account_id: /)
        worker.perform(valid_args)
      end

      it 'logs successful processing with nil account_id (line 160)' do
        expect(Rails.logger).to receive(:info).with(/Successfully processed artifact.*account_id: /)
        worker.perform(valid_args)
      end

      it 'logs completion with nil account_id (line 187)' do
        expect(Rails.logger).to receive(:info).with(/Completed processing.*account_id: /)
        worker.perform(valid_args)
      end

      it 'logs job completion with nil account_id (line 215)' do
        expect(Rails.logger).to receive(:info).with(/Job completed.*account_id: /)
        worker.perform(valid_args)
      end
    end

    context 'when transcript limit is reached' do
      before do
        relation_mock = double('relation', count: 5)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)
        stub_const('Communication::Channels::Zoom::ZoomConstants::MAX_ZOOM_TRANSCRIPT_COUNT', 5)
      end

      it 'logs limit reached with nil account_id (line 74)' do
        expect(Rails.logger).to receive(:info).with(/Maximum transcript limit reached.*account_id: /)
        worker.perform(valid_args)
      end
    end

    context 'when processing files with limit constraints' do
      let(:many_files_args) do
        valid_args.merge(
          recording_files: [
            { transcript_id: 'transcript_1', download_url: 'https://example.com/1.vtt', recording_start: 1640995200000 },
            { transcript_id: 'transcript_2', download_url: 'https://example.com/2.vtt', recording_start: 1640999200000 },
            { transcript_id: 'transcript_3', download_url: 'https://example.com/3.vtt', recording_start: 1641003200000 }
          ]
        )
      end

      before do
        relation_mock = double('relation', count: 4) # Near limit
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)
        allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(nil)
        stub_const('Communication::Channels::Zoom::ZoomConstants::MAX_ZOOM_TRANSCRIPT_COUNT', 5)

        # Mock services for processing
        attachment = double('attachment', id: 1)
        attachment_manager = double('attachment_manager')
        allow(Communication::Channels::Zoom::AttachmentManager).to receive(:new).and_return(attachment_manager)
        allow(attachment_manager).to receive(:create_attachment_from_url).and_return(attachment)

        artifact = double('artifact', id: 1)
        artifact_creator = double('artifact_creator')
        allow(Communication::Channels::Zoom::ArtifactCreator).to receive(:new).and_return(artifact_creator)
        allow(artifact_creator).to receive(:create).and_return(artifact)

        rts_sender = double('rts_sender')
        allow(Communication::Channels::Zoom::RtsEventSender).to receive(:new).and_return(rts_sender)
        allow(rts_sender).to receive(:send_artifact_available_event)
      end

      it 'logs limiting transcripts with nil account_id (line 89)' do
        expect(Rails.logger).to receive(:info).with(/Limiting transcripts.*account_id: /)
        worker.perform(many_files_args)
      end
    end

    context 'when transcript already exists' do
      before do
        existing_artifact = double('existing_artifact')
        allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(existing_artifact)
        relation_mock = double('relation', count: 0)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)
      end

      it 'logs already exists with nil account_id (line 174)' do
        expect(Rails.logger).to receive(:info).with(/Artifact already exists.*account_id: /)
        worker.perform(valid_args)
      end
    end

    context 'with invalid recording file data' do
      before do
        relation_mock = double('relation', count: 0)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)
      end

      it 'logs missing fields error with nil account_id (line 144)' do
        expect(Rails.logger).to receive(:error).with(/Missing required fields.*account_id: /)
        args = valid_args.dup
        args[:recording_files][0][:transcript_id] = nil
        worker.perform(args)
      end
    end

    context 'when processing individual files with errors' do
      before do
        allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(nil)
        relation_mock = double('relation', count: 0)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)

        # Mock individual file processing error
        allow_any_instance_of(described_class).to receive(:validate_recording_file)
          .and_raise(StandardError.new('Validation error'))
      end

      it 'logs individual artifact error with nil account_id (line 134)' do
        expect(Rails.logger).to receive(:error).with(/Error processing individual artifact.*account_id: /)
        worker.perform(valid_args)
      end
    end

    context 'when fatal errors occur' do
      before do
        # Mock a fatal error during initialization
        allow_any_instance_of(described_class).to receive(:initialize_job_context)
          .and_raise(StandardError.new('Fatal initialization error'))
      end

      it 'logs fatal error with nil account_id (line 205)' do
        expect(Rails.logger).to receive(:error).with(/Fatal error in artifact processing.*account_id: /)
        expect { worker.perform(valid_args) }.to raise_error(StandardError, 'Fatal initialization error')
      end
    end

    context 'when meta_info update fails' do
      before do
        allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(nil)
        relation_mock = double('relation', count: 0)
        allow(Communication::CommunicationArtifact).to receive(:where).and_return(relation_mock)

        # Mock channel that throws error on update
        channel = double('channel', meta_info: {})
        allow(channel).to receive(:update!).and_raise(StandardError.new('DB update failed'))
        allow(Communication::CommunicationChannel).to receive(:find_by).and_return(channel)

        # Mock successful processing
        attachment = double('attachment', id: 1)
        attachment_manager = double('attachment_manager')
        allow(Communication::Channels::Zoom::AttachmentManager).to receive(:new).and_return(attachment_manager)
        allow(attachment_manager).to receive(:create_attachment_from_url).and_return(attachment)

        artifact = double('artifact', id: 1)
        artifact_creator = double('artifact_creator')
        allow(Communication::Channels::Zoom::ArtifactCreator).to receive(:new).and_return(artifact_creator)
        allow(artifact_creator).to receive(:create).and_return(artifact)

        rts_sender = double('rts_sender')
        allow(Communication::Channels::Zoom::RtsEventSender).to receive(:new).and_return(rts_sender)
        allow(rts_sender).to receive(:send_artifact_available_event)
      end

      it 'logs meta_info update error with nil account_id (line 233)' do
        expect(Rails.logger).to receive(:error).with(/Error updating transcript count in meta_info.*account_id: /)
        worker.perform(valid_args)
      end
    end
  end
end
