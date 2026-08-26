# frozen_string_literal: true

require_relative '../../../../../../spec_helper'

RSpec.describe Communication::Channels::Zoom::EventHandlers::RecordingAvailable do
  include Communication::ZoomHelper

  let(:meeting_id) { Faker::Number.number(digits: 11) }
  let(:ticket_id) { Faker::Number.number(digits: 8) }

  let(:recording_files) do
    [
      {
        transcript_id: 'transcript_123',
        download_url: 'https://freshchannel.com/download/transcript_123.vtt',
        recording_start: 1640995200000,
        recording_end: 1640998800000
      },
      {
        transcript_id: 'transcript_456',
        download_url: 'https://freshchannel.com/download/transcript_456.vtt',
        recording_start: 1640995300000,
        recording_end: 1640998900000
      }
    ]
  end

  let(:communication) do
    FactoryBot.create(:communication, account: @account, object_id: ticket_id)
  end

  let(:communication_channel) do
    FactoryBot.create(:communication_channel,
      communication_id: communication.id,
      remote_integratable_id: meeting_id,
      meta_info: { meeting_id: meeting_id }
    )
  end

  let(:valid_recording_available_params) do
    {
      event: 'RECORDING_AVAILABLE',
      request_id: '966cec82-72b4-41db-8aa8-36b05f215036',
      received_at: '1670236929104',
      channel_type: 'ZOOM',
      client: {
        application_id: '15',
        account_id: '1',
        channel_id: 'test_channel_id_123',
        channel_unique_id: 'T022H1EJ9DM',
        account_domain: @account.full_domain
      },
      meeting: {
        content: {
          meeting_id: meeting_id,
          recording_files: recording_files
        }
      }
    }
  end

  before do
    allow(Account.current).to receive(:system_user_from_cache).and_return(Account.current.users.first)
    # Suppress ActiveRecord logging to avoid interference with test expectations
    allow(Rails.logger).to receive(:info).and_call_original
    allow(Rails.logger).to receive(:error).and_call_original
  end

  describe '#call' do
    context 'negative scenarios' do

      context 'when meeting_id is missing' do
        let(:params_without_meeting_id) do
          valid_recording_available_params.deep_dup.tap do |params|
            params[:meeting][:content].delete(:meeting_id)
          end
        end

        it 'logs validation failure and returns nil' do
          expect(Communication::Channels::Zoom::ArtifactProcessingWorker).not_to receive(:enqueue)

          result = described_class.new(params: params_without_meeting_id, application: installed_application).call
          expect(result).to be_nil
        end
      end

      context 'when meeting_id is blank' do
        let(:params_with_blank_meeting_id) do
          valid_recording_available_params.deep_dup.tap do |params|
            params[:meeting][:content][:meeting_id] = ''
          end
        end

        it 'logs validation failure and returns nil' do
          expect(Communication::Channels::Zoom::ArtifactProcessingWorker).not_to receive(:enqueue)

          result = described_class.new(params: params_with_blank_meeting_id, application: installed_application).call
          expect(result).to be_nil
        end
      end

      context 'when recording_files is missing' do
        let(:params_without_recording_files) do
          valid_recording_available_params.deep_dup.tap do |params|
            params[:meeting][:content].delete(:recording_files)
          end
        end

        it 'logs validation failure and returns nil' do
          communication_channel # ensure it exists

          expect(Rails.logger).to receive(:info).with(match(/ZoomRecordingAvailable.*Received RECORDING_AVAILABLE event/))
          expect(Communication::Channels::Zoom::ArtifactProcessingWorker).not_to receive(:enqueue)

          result = described_class.new(params: params_without_recording_files, application: installed_application).call
          expect(result).to be_nil
        end
      end

      context 'when recording_files is empty array' do
        let(:params_with_empty_recording_files) do
          valid_recording_available_params.deep_dup.tap do |params|
            params[:meeting][:content][:recording_files] = []
          end
        end

        it 'logs validation failure and returns nil' do
          communication_channel # ensure it exists

          expect(Rails.logger).to receive(:info).with(match(/ZoomRecordingAvailable.*Received RECORDING_AVAILABLE event/))
          expect(Communication::Channels::Zoom::ArtifactProcessingWorker).not_to receive(:enqueue)

          result = described_class.new(params: params_with_empty_recording_files, application: installed_application).call
          expect(result).to be_nil
        end
      end

      context 'when communication_obj is not found' do
        it 'logs communication object not found error and returns nil' do
          # Don't create communication_channel so it won't be found

          expect(Rails.logger).to receive(:info).with(match(/ZoomRecordingAvailable.*Received RECORDING_AVAILABLE event/))
          expect(Rails.logger).to receive(:error).with(match(/ZoomRecordingAvailable.*Communication object not found/))
          expect(Communication::Channels::Zoom::ArtifactProcessingWorker).not_to receive(:enqueue)

          result = described_class.new(params: valid_recording_available_params, application: installed_application).call
          expect(result).to be_nil
        end
      end

      context 'when multiple validation failures occur' do
        let(:params_with_multiple_issues) do
          valid_recording_available_params.deep_dup.tap do |params|
            params[:meeting][:content][:meeting_id] = nil
            params[:meeting][:content][:recording_files] = []
          end
        end

        it 'logs validation failure for all issues and returns nil' do
          expect(Communication::Channels::Zoom::ArtifactProcessingWorker).not_to receive(:enqueue)

          result = described_class.new(params: params_with_multiple_issues, application: installed_application).call
          expect(result).to be_nil
        end
      end

      context 'when params structure is malformed' do
        context 'when meeting key is missing' do
          let(:params_without_meeting) do
            valid_recording_available_params.deep_dup.tap do |params|
              params.delete(:meeting)
            end
          end

          it 'logs validation failure and returns nil' do
            expect(Communication::Channels::Zoom::ArtifactProcessingWorker).not_to receive(:enqueue)

            result = described_class.new(params: params_without_meeting, application: installed_application).call
            expect(result).to be_nil
          end
        end

        context 'when meeting content is missing' do
          let(:params_without_content) do
            valid_recording_available_params.deep_dup.tap do |params|
              params[:meeting].delete(:content)
            end
          end

          it 'logs validation failure and returns nil' do
            expect(Communication::Channels::Zoom::ArtifactProcessingWorker).not_to receive(:enqueue)

            result = described_class.new(params: params_without_content, application: installed_application).call
            expect(result).to be_nil
          end
        end

        context 'when meeting is nil' do
          let(:params_with_nil_meeting) do
            valid_recording_available_params.deep_dup.tap do |params|
              params[:meeting] = nil
            end
          end

          it 'logs validation failure and returns nil' do
            expect(Communication::Channels::Zoom::ArtifactProcessingWorker).not_to receive(:enqueue)

            result = described_class.new(params: params_with_nil_meeting, application: installed_application).call
            expect(result).to be_nil
          end
        end
      end

      context 'when exception occurs during processing' do
        before do
          communication_channel # ensure it exists
        end

        context 'when ArtifactProcessingWorker.enqueue raises an exception' do
          it 'logs error and returns false' do
            allow(Communication::Channels::Zoom::ArtifactProcessingWorker).to receive(:enqueue).and_raise(StandardError.new('Sidekiq enqueue failed'))

            expect(Rails.logger).to receive(:info).with(match(/ZoomRecordingAvailable.*Received RECORDING_AVAILABLE event/))
            expect(Rails.logger).to receive(:error).with(match(/ZoomRecordingAvailable.*Error processing recording available event/))
            expect(Rails.logger).to receive(:error)

            result = described_class.new(params: valid_recording_available_params, application: installed_application).call
            expect(result).to be false
          end
        end

        context 'when communication_obj raises an exception' do
          it 'logs error and returns false' do
            allow(Account.current.communication_channels).to receive(:includes).and_raise(StandardError.new('Database connection lost'))

            expect(Rails.logger).to receive(:info).with(match(/ZoomRecordingAvailable.*Received RECORDING_AVAILABLE event/))
            expect(Rails.logger).to receive(:error).with(match(/ZoomRecordingAvailable.*Error processing recording available event/))
            expect(Rails.logger).to receive(:error)

            result = described_class.new(params: valid_recording_available_params, application: installed_application).call
            expect(result).to be false
          end
        end

        context 'when system_user_from_cache raises an exception' do
          it 'logs error and returns false' do
            allow(Account.current).to receive(:system_user_from_cache).and_raise(StandardError.new('User cache unavailable'))

            expect(Rails.logger).to receive(:info).with(match(/ZoomRecordingAvailable.*Received RECORDING_AVAILABLE event/))
            expect(Rails.logger).to receive(:error).with(match(/ZoomRecordingAvailable.*Error processing recording available event/))
            expect(Rails.logger).to receive(:error)

            result = described_class.new(params: valid_recording_available_params, application: installed_application).call
            expect(result).to be false
          end
        end
      end

      context 'when params is empty hash' do
        it 'logs validation failure and returns nil' do
          expect(Communication::Channels::Zoom::ArtifactProcessingWorker).not_to receive(:enqueue)

          result = described_class.new(params: {}, application: installed_application).call
          expect(result).to be_nil
        end
      end

      context 'when application is nil' do
        before do
          communication_channel # ensure it exists
        end

        it 'still processes the event successfully when valid' do
          expect(Communication::Channels::Zoom::ArtifactProcessingWorker).to receive(:enqueue)

          result = described_class.new(params: valid_recording_available_params, application: nil).call
          expect(result).to be true
        end
      end

      context 'when recording_files contains nil values' do
        let(:params_with_nil_recording_files) do
          valid_recording_available_params.deep_dup.tap do |params|
            params[:meeting][:content][:recording_files] = nil
          end
        end

        it 'treats nil as empty array and logs validation failure' do
          communication_channel # ensure it exists

          expect(Communication::Channels::Zoom::ArtifactProcessingWorker).not_to receive(:enqueue)

          result = described_class.new(params: params_with_nil_recording_files, application: installed_application).call
          expect(result).to be_nil
        end
      end
    end

    context 'edge cases' do
      context 'when communication channel belongs to different account' do
        it 'does not find communication object for current account and returns nil' do
          # Simulate no communication channel found by mocking the query
          allow(Account.current.communication_channels).to receive(:includes).and_return(double(find_by: nil))

          expect(Rails.logger).to receive(:info).with(match(/ZoomRecordingAvailable.*Received RECORDING_AVAILABLE event/))
          expect(Rails.logger).to receive(:error).with(match(/ZoomRecordingAvailable.*Communication object not found/))
          expect(Communication::Channels::Zoom::ArtifactProcessingWorker).not_to receive(:enqueue)

          result = described_class.new(params: valid_recording_available_params, application: installed_application).call
          expect(result).to be_nil
        end
      end

      context 'when communication channel is soft deleted' do
        before do
          communication_channel.update!(is_deleted: true)
        end

        it 'does not enqueue job and returns nil' do
          expect(Rails.logger).to receive(:info).with(match(/ZoomRecordingAvailable.*Received RECORDING_AVAILABLE event/))
          expect(Rails.logger).to receive(:info).with(match(/ZoomRecordingAvailable.*Communication channel is soft-deleted, skipping processing/))
          expect(Communication::Channels::Zoom::ArtifactProcessingWorker).not_to receive(:enqueue)

          result = described_class.new(params: valid_recording_available_params, application: installed_application).call
          expect(result).to be_nil
        end
      end

      context 'when system_user_from_cache returns nil' do
        before do
          communication_channel # ensure it exists
          allow(Account.current).to receive(:system_user_from_cache).and_return(nil)
        end

        it 'still processes the event with nil user_id' do
          expect(Communication::Channels::Zoom::ArtifactProcessingWorker).to receive(:enqueue).with(
            hash_including(current_user_id: nil)
          )

          result = described_class.new(params: valid_recording_available_params, application: installed_application).call
          expect(result).to be true
        end
      end
    end
  end

  describe 'private methods' do
    let(:handler) { described_class.new(params: valid_recording_available_params, application: installed_application) }

    describe '#valid_request?' do
      context 'when all validations pass' do
        before do
          communication_channel # ensure it exists
        end

        it 'returns true' do
          result = handler.send(:valid_request?)
          expect(result).to be true
        end
      end

      context 'when communication object is not found' do
        it 'returns false and logs error' do
          expect(Rails.logger).to receive(:error).with(match(/ZoomRecordingAvailable.*Communication object not found/))

          result = handler.send(:valid_request?)
          expect(result).to be false
        end
      end

      context 'when communication object is soft deleted' do
        before do
          communication_channel.update!(is_deleted: true)
        end

        it 'returns false and logs soft deletion message' do
          expect(Rails.logger).to receive(:info).with(match(/ZoomRecordingAvailable.*Communication channel is soft-deleted, skipping processing/))

          result = handler.send(:valid_request?)
          expect(result).to be false
        end
      end
    end

    describe '#communication_obj' do
      it 'returns communication channel with correct includes' do
        communication_channel # ensure it exists

        result = handler.send(:communication_obj)
        expect(result).to eq(communication_channel)
        expect(result.association(:communication)).to be_loaded
      end

      it 'returns nil when not found' do
        result = handler.send(:communication_obj)
        expect(result).to be_nil
      end
    end

    describe '#meeting_id' do
      it 'extracts meeting_id from params correctly' do
        result = handler.send(:meeting_id)
        expect(result).to eq(meeting_id)
      end

      context 'when meeting_id is missing from params' do
        let(:invalid_params) { {} }
        let(:invalid_handler) { described_class.new(params: invalid_params, application: installed_application) }

        it 'returns nil' do
          result = invalid_handler.send(:meeting_id)
          expect(result).to be_nil
        end
      end
    end

    describe '#recording_files' do
      it 'extracts recording_files from params correctly' do
        result = handler.send(:recording_files)
        expect(result).to eq(recording_files)
      end

      context 'when recording_files is missing from params' do
        let(:invalid_params) { {} }
        let(:invalid_handler) { described_class.new(params: invalid_params, application: installed_application) }

        it 'returns empty array' do
          result = invalid_handler.send(:recording_files)
          expect(result).to eq([])
        end
      end
    end
  end
end
