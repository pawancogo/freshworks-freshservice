# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::AiAgent::Errors::ChannelErrorHandler, type: :unit do
  include described_class

  let(:channel) { double(status: status, body: body) }

  describe '#handle_channel_creation_errors' do
    context 'when handle_error_details returns a message (raises CustomError)' do
      it 'raises CustomError for 409 and RESOURCE_ALREADY_EXISTS body' do
        ch = double(status: 409, body: { 'error_type' => 'RESOURCE_ALREADY_EXISTS' })
        expect { handle_channel_creation_errors(ch, platform: :slack) }
          .to raise_error(ServiceBot::AiAgent::Errors::CustomError, 'Channel name already taken')
      end
    end

    context 'when status is 409 and error_type is RESOURCE_ALREADY_EXISTS' do
      let(:status) { 409 }
      let(:body) { { 'error_type' => 'RESOURCE_ALREADY_EXISTS' } }

      it 'raises CustomError with conflict status for slack' do
        expect { handle_channel_creation_errors(channel, platform: :slack) }
          .to raise_error(ServiceBot::AiAgent::Errors::CustomError) do |err|
          expect(err.message).to eq('Channel name already taken')
          expect(err.code).to eq('RESOURCE_ALREADY_EXISTS')
          expect(err.status).to eq(:conflict)
        end
      end

      it 'raises CustomError with conflict status for ms_teams' do
        expect { handle_channel_creation_errors(channel, platform: :ms_teams) }
          .to raise_error(ServiceBot::AiAgent::Errors::CustomError) do |err|
          expect(err.message).to eq('Channel name already taken')
          expect(err.code).to eq('RESOURCE_ALREADY_EXISTS')
          expect(err.status).to eq(:conflict)
        end
      end
    end

    context 'when status is 409 and error is ChannelNameLinkedToArchived' do
      let(:status) { 409 }
      let(:body) { { 'error' => 'ChannelNameLinkedToArchived' } }

      it 'raises CustomError with channel archived message for slack' do
        expect { handle_channel_creation_errors(channel, platform: :slack) }
          .to raise_error(ServiceBot::AiAgent::Errors::CustomError) do |err|
          expect(err.message).to eq('Channel name is archived')
          expect(err.code).to eq('RESOURCE_ALREADY_EXISTS')
          expect(err.status).to eq(:conflict)
        end
      end

      it 'raises CustomError with channel archived message for ms_teams' do
        expect { handle_channel_creation_errors(channel, platform: :ms_teams) }
          .to raise_error(ServiceBot::AiAgent::Errors::CustomError) do |err|
          expect(err.message).to eq('Channel name is archived')
          expect(err.code).to eq('RESOURCE_ALREADY_EXISTS')
          expect(err.status).to eq(:conflict)
        end
      end
    end

    context 'when status is 409 and error_type is unknown' do
      let(:status) { 409 }
      let(:body) { { 'error_type' => 'SOME_UNKNOWN_CONFLICT' } }

      it 'falls through to handle_unknown_error' do
        expect { handle_channel_creation_errors(channel, platform: :slack) }
          .to raise_error(ServiceBot::AiAgent::Errors::CustomError) do |err|
          expect(err.message).to eq('Unexpected slack channel error')
          expect(err.code).to eq('UPSTREAM_FAILURE')
          expect(err.status).to eq(:internal_server_error)
        end
      end
    end

    context 'when status is 422' do
      let(:status) { 422 }
      let(:body) { {} }

      it 'raises admin-required error for slack' do
        expect { handle_channel_creation_errors(channel, platform: :slack) }
          .to raise_error(ServiceBot::AiAgent::Errors::CustomError) do |err|
          expect(err.code).to eq('SLACK_ADMIN_REQUIRED')
          expect(err.status).to eq(:unprocessable_entity)
        end
      end

      it 'raises unknown error for ms_teams' do
        expect { handle_channel_creation_errors(channel, platform: :ms_teams) }
          .to raise_error(ServiceBot::AiAgent::Errors::CustomError) do |err|
          expect(err.code).to eq('UPSTREAM_FAILURE')
          expect(err.status).to eq(:internal_server_error)
        end
      end
    end

    context 'when status is unknown (e.g. 500)' do
      let(:status) { 500 }
      let(:body) { {} }

      it 'raises upstream failure error for slack' do
        expect { handle_channel_creation_errors(channel, platform: :slack) }
          .to raise_error(ServiceBot::AiAgent::Errors::CustomError) do |err|
          expect(err.message).to eq('Unexpected slack channel error')
          expect(err.code).to eq('UPSTREAM_FAILURE')
          expect(err.status).to eq(:internal_server_error)
        end
      end

      it 'raises upstream failure error for ms_teams' do
        expect { handle_channel_creation_errors(channel, platform: :ms_teams) }
          .to raise_error(ServiceBot::AiAgent::Errors::CustomError) do |err|
          expect(err.message).to eq('Unexpected ms_teams channel error')
          expect(err.code).to eq('UPSTREAM_FAILURE')
          expect(err.status).to eq(:internal_server_error)
        end
      end
    end
  end

  describe '#handle_channel_creation_errors (no-raise path)' do
    it 'does not raise when handle_error_details returns nil' do
      allow(self).to receive(:handle_error_details).and_return(nil)
      ch = double(status: 200, body: {})
      expect { handle_channel_creation_errors(ch, platform: :slack) }.not_to raise_error
    end
  end

  describe '#extract_error_type' do
    it "returns body['error'] when body['error_type'] is nil" do
      ch = double(body: { 'error' => 'ERROR_FROM_FALLBACK_KEY' })
      expect(send(:extract_error_type, ch)).to eq('ERROR_FROM_FALLBACK_KEY')
    end

    it 'returns nil when body is not a Hash' do
      ch = double(body: 'plain string')
      expect(send(:extract_error_type, ch)).to be_nil
    end
  end

  describe '#handle_bot_install_errors' do
    let(:response) { double(status: 422) }

    it 'raises CustomError with BOT_INSTALL_FAILED' do
      expect { handle_bot_install_errors(response) }
        .to raise_error(ServiceBot::AiAgent::Errors::CustomError) do |err|
        expect(err.message).to eq('Failed to add agent to the selected team')
        expect(err.code).to eq('BOT_INSTALL_FAILED')
        expect(err.status).to eq(:unprocessable_entity)
      end
    end
  end
end
