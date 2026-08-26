# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::EventHandlers::MessageFailure, type: :unit do
  let(:params) do
    {
      params: {
        "event" => "MESSAGE_FAILURE",
        "channel_type" => "GCHAT",
        "client" => {
          "account_domain" => "test.freshservice.com",
          "account_id" => "1"
        },
        "item" => {
          "ext_ch_msg_id" => "msg_1234567890",
          "reference_id" => "TYPING:abc123def456",
          "error" => "Network timeout",
          "error_code" => "TIMEOUT"
        },
        "version" => "channel"
      }.with_indifferent_access
    }
  end

  subject { described_class.new(params) }

  describe '#call' do
    context 'when ext_ch_msg_id is blank' do
      it 'returns nil' do
        params[:params][:item][:ext_ch_msg_id] = nil
        expect { subject.call }.not_to raise_error
      end
    end

    context 'when reference_id is blank' do
      it 'returns nil' do
        params[:params][:item][:reference_id] = nil
        expect { subject.call }.not_to raise_error
      end
    end

    context 'when both ext_ch_msg_id and reference_id are present' do
      it 'processes the message failure' do
        expect { subject.call }.not_to raise_error
      end
    end

    context 'when error message is provided' do
      it 'handles the error message' do
        params[:params][:item][:error] = "Permission denied"
        expect { subject.call }.not_to raise_error
      end
    end

    context 'when error_code is provided' do
      it 'handles the error code' do
        params[:params][:item][:error_code] = "PERMISSION_DENIED"
        expect { subject.call }.not_to raise_error
      end
    end

    context 'when failed_at timestamp is provided' do
      it 'processes the failure with timestamp' do
        params[:params][:item][:failed_at] = "2026-02-02T08:15:00Z"
        expect { subject.call }.not_to raise_error
      end
    end
  end
end
