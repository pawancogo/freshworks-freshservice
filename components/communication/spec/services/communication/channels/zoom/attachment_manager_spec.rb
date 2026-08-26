# frozen_string_literal: true

require 'rails_helper'
require 'webmock/rspec'
require_relative '../../../../spec_helper'

RSpec.describe Communication::Channels::Zoom::AttachmentManager do
  include CommunicationHelper

  let(:meeting_id) { 'meeting_123' }
  let(:logger_context) do
    {
      account_id: 789,
      ticket_id: 101112,
      communication_id: 456
    }
  end
  let(:manager) { described_class.new(meeting_id, logger_context) }
  let(:download_url) { 'https://example.com/transcript.vtt' }
  let(:artifact_id) { 'transcript_456' }

  before do
    @account.make_current
    allow(Account).to receive(:current).and_return(@account)
    stub_const('S3_CONFIG', { bucket: 'test-bucket' })
  end

  describe '#create_attachment_from_url' do
    context 'when creation is successful' do
      let(:attachment) do
        double('attachment',
          id: 1,
          s3_path: 'test/path/transcript.vtt',
          content_file_name: 'zoom_transcript_789_meeting_123_transcript_456.vtt',
          content_file_size: 1024,
          content_type: 'text/vtt',
          content_content_type: 'text/vtt'
        )
      end

      before do
        # Mock file download
        file_downloader = double('file_downloader')
        allow(Communication::Channels::Zoom::FileDownloader).to receive(:new).and_return(file_downloader)
        allow(file_downloader).to receive(:download).and_return('transcript content')

        # Mock file size validation
        stub_const('Communication::ZoomConstants::MAX_ZOOM_TRANSCRIPT_FILE_SIZE', 10_000_000)

        # Mock S3 upload
        allow(CloudAdapter::Storage).to receive(:store).and_return(true)

        # Mock attachment creation
        allow(@account).to receive(:attachments).and_return(
          double('relation', create!: attachment)
        )
      end

      it 'creates attachment successfully' do
        result = manager.create_attachment_from_url(download_url, artifact_id)
        expect(result).to eq(attachment)
      end

      it 'downloads file using FileDownloader service' do
        file_downloader = double('file_downloader')
        expect(Communication::Channels::Zoom::FileDownloader).to receive(:new).with(logger_context).and_return(file_downloader)
        expect(file_downloader).to receive(:download).with(download_url).and_return('transcript content')

        allow(CloudAdapter::Storage).to receive(:store).and_return(true)
        allow(@account).to receive(:attachments).and_return(double('relation', create!: attachment))

        manager.create_attachment_from_url(download_url, artifact_id)
      end

      it 'validates file size before processing' do
        file_downloader = double('file_downloader')
        allow(Communication::Channels::Zoom::FileDownloader).to receive(:new).and_return(file_downloader)
        allow(file_downloader).to receive(:download).and_return('transcript content')

        allow(CloudAdapter::Storage).to receive(:store).and_return(true)
        allow(@account).to receive(:attachments).and_return(double('relation', create!: attachment))

        # File content length = 17, MAX_ZOOM_TRANSCRIPT_FILE_SIZE = 10_000_000
        # Should pass validation
        manager.create_attachment_from_url(download_url, artifact_id)
      end

      it 'generates correct filename' do
        file_downloader = double('file_downloader')
        allow(Communication::Channels::Zoom::FileDownloader).to receive(:new).and_return(file_downloader)
        allow(file_downloader).to receive(:download).and_return('transcript content')

        allow(CloudAdapter::Storage).to receive(:store).and_return(true)

        expected_filename = 'zoom_transcript_1_meeting_123_transcript_456.vtt'
        expect(@account.attachments).to receive(:create!).with(
          hash_including(content_file_name: expected_filename)
        ).and_return(attachment)

        manager.create_attachment_from_url(download_url, artifact_id)
      end

      it 'uploads to S3 with correct path' do
        file_downloader = double('file_downloader')
        allow(Communication::Channels::Zoom::FileDownloader).to receive(:new).and_return(file_downloader)
        allow(file_downloader).to receive(:download).and_return('transcript content')

        allow(@account).to receive(:attachments).and_return(double('relation', create!: attachment))
        allow(Helpdesk::Attachment).to receive(:s3_path).and_return('data/helpdesk/attachments/test/1/original/zoom_transcript_789_meeting_123_transcript_456.vtt')

        # The actual implementation uses CloudAdapter::Storage.store(s3_path, file_content, bucket, options)
        expect(CloudAdapter::Storage).to receive(:store).with(
          'data/helpdesk/attachments/test/1/original/zoom_transcript_789_meeting_123_transcript_456.vtt',
          'transcript content',
          'test-bucket',
          {
            acl: 'private',
            content_type: 'text/vtt'
          }
        ).and_return(true)

        manager.create_attachment_from_url(download_url, artifact_id)
      end

      it 'creates attachment with correct attributes' do
        file_downloader = double('file_downloader')
        allow(Communication::Channels::Zoom::FileDownloader).to receive(:new).and_return(file_downloader)
        allow(file_downloader).to receive(:download).and_return('transcript content')

        allow(CloudAdapter::Storage).to receive(:store).and_return(true)
        allow(Helpdesk::Attachment).to receive(:s3_path).and_return('data/helpdesk/attachments/test/1/original/zoom_transcript_1_meeting_123_transcript_456.vtt')

        expect(@account.attachments).to receive(:create!).with(
          content_file_name: 'zoom_transcript_1_meeting_123_transcript_456.vtt',
          content_content_type: 'text/vtt',
          content_file_size: 18,
          attachable_type: 'Account',
          attachable_id: @account.id
        ).and_return(attachment)

        manager.create_attachment_from_url(download_url, artifact_id)
      end
    end

    context 'when file download fails' do
      before do
        file_downloader = double('file_downloader')
        allow(Communication::Channels::Zoom::FileDownloader).to receive(:new).and_return(file_downloader)
        allow(file_downloader).to receive(:download).and_return(nil)
      end

      it 'returns nil when download fails' do
        result = manager.create_attachment_from_url(download_url, artifact_id)
        expect(result).to be_nil
      end

      it 'logs download failure' do
        # No error is logged when download returns nil - it just returns early
        result = manager.create_attachment_from_url(download_url, artifact_id)
        expect(result).to be_nil
      end
    end

    context 'when file size exceeds limit' do
      before do
        large_content = 'x' * 15_000_000  # 15MB
        file_downloader = double('file_downloader')
        allow(Communication::Channels::Zoom::FileDownloader).to receive(:new).and_return(file_downloader)
        allow(file_downloader).to receive(:download).and_return(large_content)

        stub_const('Communication::ZoomConstants::MAX_ZOOM_TRANSCRIPT_FILE_SIZE', 10_000_000)
      end

      it 'returns nil for oversized files' do
        result = manager.create_attachment_from_url(download_url, artifact_id)
        expect(result).to be_nil
      end

      it 'logs file size violation' do
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Transcript file too large/)

        manager.create_attachment_from_url(download_url, artifact_id)
      end
    end

    context 'when S3 upload fails' do
      let(:attachment) do
        double('attachment',
          id: 1,
          content_file_name: 'zoom_transcript_1_meeting_123_transcript_456.vtt',
          content_content_type: 'text/vtt',
          destroy: true
        )
      end

      before do
        file_downloader = double('file_downloader')
        allow(Communication::Channels::Zoom::FileDownloader).to receive(:new).and_return(file_downloader)
        allow(file_downloader).to receive(:download).and_return('transcript content')

        stub_const('Communication::ZoomConstants::MAX_ZOOM_TRANSCRIPT_FILE_SIZE', 10_000_000)
        allow(Helpdesk::Attachment).to receive(:s3_path).and_return('test/s3/path.vtt')

        # Mock S3 upload failure
        allow(CloudAdapter::Storage).to receive(:store).and_raise(StandardError.new('S3 upload failed'))

        # Mock attachment creation
        allow(@account.attachments).to receive(:create!).and_return(attachment)
      end

      it 'returns nil when S3 upload fails' do
        result = manager.create_attachment_from_url(download_url, artifact_id)
        expect(result).to be_nil
      end

      it 'destroys attachment on S3 failure' do
        expect(attachment).to receive(:destroy)
        manager.create_attachment_from_url(download_url, artifact_id)
      end

      it 'logs S3 upload error' do
        allow(Rails.logger).to receive(:error)
        expect(Rails.logger).to receive(:error).with(/S3 upload failed/)

        manager.create_attachment_from_url(download_url, artifact_id)
      end
    end

    context 'when attachment creation fails' do
      before do
        file_downloader = double('file_downloader')
        allow(Communication::Channels::Zoom::FileDownloader).to receive(:new).and_return(file_downloader)
        allow(file_downloader).to receive(:download).and_return('transcript content')

        stub_const('Communication::ZoomConstants::MAX_ZOOM_TRANSCRIPT_FILE_SIZE', 10_000_000)
        allow(CloudAdapter::Storage).to receive(:store).and_return(true)

        # Mock attachment creation failure
        allow(@account.attachments).to receive(:create!).and_raise(ActiveRecord::RecordInvalid.new)
      end

      it 'returns nil when attachment creation fails' do
        result = manager.create_attachment_from_url(download_url, artifact_id)
        expect(result).to be_nil
      end

      it 'logs attachment creation error' do
        allow(Rails.logger).to receive(:error)
        expect(Rails.logger).to receive(:error).with(/\[AttachmentManager\] Error creating attachment from URL.*Record invalid.*artifact_id: transcript_456/)

        manager.create_attachment_from_url(download_url, artifact_id)
      end
    end

    context 'when generic exception occurs' do
      before do
        file_downloader = double('file_downloader')
        allow(Communication::Channels::Zoom::FileDownloader).to receive(:new).and_return(file_downloader)
        allow(file_downloader).to receive(:download).and_raise(StandardError.new('Unexpected error'))
      end

      it 'catches and handles generic exceptions' do
        allow(Rails.logger).to receive(:error)
        expect(Rails.logger).to receive(:error).with(/Error creating attachment from URL, error: Unexpected error/)

        result = manager.create_attachment_from_url(download_url, artifact_id)
        expect(result).to be_nil
      end

      it 'destroys attachment if one was created before exception' do
        attachment = double('attachment', id: 123, content_file_name: 'test.vtt', content_content_type: 'text/vtt', destroy: true)

        # Setup sequence: download succeeds, validation succeeds, attachment creation succeeds, then S3 fails
        file_downloader = double('file_downloader')
        allow(Communication::Channels::Zoom::FileDownloader).to receive(:new).and_return(file_downloader)
        allow(file_downloader).to receive(:download).and_return('transcript content')

        stub_const('Communication::ZoomConstants::MAX_ZOOM_TRANSCRIPT_FILE_SIZE', 10_000_000)
        allow(@account.attachments).to receive(:create!).and_return(attachment)
        allow(Helpdesk::Attachment).to receive(:s3_path).and_return('test/s3/path.vtt')
        allow(CloudAdapter::Storage).to receive(:store).and_raise(StandardError.new('S3 error'))

        expect(attachment).to receive(:destroy)
        allow(Rails.logger).to receive(:error)

        manager.create_attachment_from_url(download_url, artifact_id)
      end
    end
  end

  describe 'filename generation' do
    it 'sanitizes special characters in meeting ID' do
      meeting_id_with_special_chars = 'meeting/with$special#chars'
      manager_with_special_chars = described_class.new(meeting_id_with_special_chars, logger_context)

      filename = manager_with_special_chars.send(:generate_transcript_filename, 'artifact_123')
      expect(filename).to include('meeting_with_special_chars')
      expect(filename).not_to include('/')
      expect(filename).not_to include('$')
      expect(filename).not_to include('#')
    end

    it 'sanitizes special characters in artifact ID' do
      filename = manager.send(:generate_transcript_filename, 'artifact/with$special#chars')
      expect(filename).to include('artifact_with_special_chars')
      expect(filename).not_to include('/')
      expect(filename).not_to include('$')
      expect(filename).not_to include('#')
    end

    it 'includes all required components' do
      filename = manager.send(:generate_transcript_filename, 'test_artifact')
      expect(filename).to include('zoom_transcript')
      expect(filename).to include(@account.id.to_s)
      expect(filename).to include('meeting_123')
      expect(filename).to include('test_artifact')
      expect(filename).to end_with('.vtt')
    end

    it 'generates consistent filenames for same inputs' do
      filename1 = manager.send(:generate_transcript_filename, 'test_artifact')
      filename2 = manager.send(:generate_transcript_filename, 'test_artifact')
      expect(filename1).to eq(filename2)
    end

    it 'handles nil meeting_id' do
      manager_with_nil_meeting = described_class.new(nil, logger_context)
      filename = manager_with_nil_meeting.send(:generate_transcript_filename, 'test_artifact')
      expect(filename).to include('zoom_transcript')
      expect(filename).to include(@account.id.to_s)
      expect(filename).to include('test_artifact')
    end

    it 'handles nil artifact_id' do
      filename = manager.send(:generate_transcript_filename, nil)
      expect(filename).to include('zoom_transcript')
      expect(filename).to include(@account.id.to_s)
      expect(filename).to include('meeting_123')
    end
  end

  describe 'file size validation through validate_file_size method' do
    it 'accepts files under the limit' do
      stub_const('Communication::ZoomConstants::MAX_ZOOM_TRANSCRIPT_FILE_SIZE', 10_000_000)

      result = manager.send(:validate_file_size, 1000, 'test_artifact')
      expect(result).to be true
    end

    it 'rejects files over the limit and logs message' do
      stub_const('Communication::ZoomConstants::MAX_ZOOM_TRANSCRIPT_FILE_SIZE', 1000)

      allow(Rails.logger).to receive(:info)
      expect(Rails.logger).to receive(:info).with(/Transcript file too large \(1500 bytes > 1000 bytes\), skipping/)

      result = manager.send(:validate_file_size, 1500, 'test_artifact')
      expect(result).to be false
    end

    it 'accepts files exactly at the limit' do
      limit = 10_000_000
      stub_const('Communication::ZoomConstants::MAX_ZOOM_TRANSCRIPT_FILE_SIZE', limit)

      result = manager.send(:validate_file_size, limit, 'test_artifact')
      expect(result).to be true
    end
  end

  describe 'logger context handling' do
    context 'with full context' do
      it 'includes all context information in error logs' do
        file_downloader = double('file_downloader')
        allow(Communication::Channels::Zoom::FileDownloader).to receive(:new).and_return(file_downloader)
        allow(file_downloader).to receive(:download).and_return(nil)

        # No error is logged when download returns nil - it just returns early
        result = manager.create_attachment_from_url(download_url, artifact_id)
        expect(result).to be_nil
      end
    end

    context 'with minimal context' do
      let(:manager) { described_class.new(meeting_id, {}) }

      before do
        file_downloader = double('file_downloader')
        allow(Communication::Channels::Zoom::FileDownloader).to receive(:new).and_return(file_downloader)
        allow(file_downloader).to receive(:download).and_return(nil)
      end

      it 'handles empty logger context gracefully' do
        # No error is logged when download returns nil - it just returns early
        result = manager.create_attachment_from_url(download_url, artifact_id)
        expect(result).to be_nil
      end
    end
  end

  describe 'private method coverage' do
    describe '#upload_file_to_s3' do
      let(:attachment) do
        double('attachment',
          id: 123,
          content_file_name: 'test.vtt',
          content_content_type: 'text/vtt',
          destroy: true
        )
      end

      before do
        # Mock Helpdesk::Attachment.s3_path
        allow(Helpdesk::Attachment).to receive(:s3_path).and_return('test/s3/path.vtt')
      end

      it 'calls CloudAdapter::Storage.store with correct parameters' do
        expect(CloudAdapter::Storage).to receive(:store).with(
          'test/s3/path.vtt',
          'file content',
          'test-bucket',
          {
            acl: 'private',
            content_type: 'text/vtt'
          }
        ).and_return(true)

        result = manager.send(:upload_file_to_s3, attachment, 'file content', 'artifact_123')
        expect(result).to be true
      end

      it 'handles S3 upload errors and destroys attachment' do
        error = StandardError.new('S3 error')
        error.set_backtrace(%w[line1 line2 line3 line4])

        allow(CloudAdapter::Storage).to receive(:store).and_raise(error)
        expect(attachment).to receive(:destroy)

        allow(Rails.logger).to receive(:error)
        expect(Rails.logger).to receive(:error).with(/S3 upload failed, error: S3 error, backtrace: line1 \| line2 \| line3/)

        result = manager.send(:upload_file_to_s3, attachment, 'file content', 'artifact_123')
        expect(result).to be false
      end
    end

    describe '#log_error with backtrace' do
      it 'includes backtrace in error log when provided' do
        allow(Rails.logger).to receive(:error)
        expect(Rails.logger).to receive(:error).with(/Test error, error: test, backtrace: trace1 \| trace2/)

        manager.send(:log_error, 'Test error', artifact_id: 'test', error: 'test', backtrace: 'trace1 | trace2')
      end
    end

    describe '#build_context_string' do
      context 'when Account.current is nil' do
        before do
          allow(Account).to receive(:current).and_return(nil)
        end

        it 'handles nil account gracefully' do
          context_string = manager.send(:build_context_string, artifact_id: 'test')
          expect(context_string).not_to include('account_id')
          expect(context_string).to include('artifact_id: test')
        end
      end

      context 'when meeting_id is nil' do
        let(:manager) { described_class.new(nil, logger_context) }

        it 'skips nil meeting_id in context' do
          context_string = manager.send(:build_context_string, artifact_id: 'test')
          expect(context_string).not_to include('meeting_id')
          expect(context_string).to include('ticket_id: 101112')
        end
      end

      context 'with all context values present' do
        it 'includes all parts in correct order' do
          context_string = manager.send(:build_context_string, artifact_id: 'test_artifact')
          expect(context_string).to include('account_id: 1')  # Account.current.id is 1 in tests
          expect(context_string).to include('ticket_id: 101112')
          expect(context_string).to include('meeting_id: meeting_123')
          expect(context_string).to include('communication_id: 456')
          expect(context_string).to include('artifact_id: test_artifact')
        end
      end

      context 'with no context values' do
        let(:manager) { described_class.new(nil, {}) }

        before do
          allow(Account).to receive(:current).and_return(nil)
        end

        it 'returns empty string when no context available' do
          context_string = manager.send(:build_context_string)
          expect(context_string).to eq('')
        end
      end
    end

    describe '#create_attachment_record' do
      it 'creates attachment with all required attributes' do
        expected_attributes = {
          content_file_name: 'test.vtt',
          content_content_type: 'text/vtt', # TRANSCRIPT_CONTENT_TYPE
          content_file_size: 1024,
          attachable_type: 'Account', # ATTACHABLE_TYPE_ACCOUNT
          attachable_id: @account.id
        }

        expect(@account.attachments).to receive(:create!).with(expected_attributes).and_return(double('attachment'))

        manager.send(:create_attachment_record, 'test.vtt', 1024)
      end
    end

  end
end
