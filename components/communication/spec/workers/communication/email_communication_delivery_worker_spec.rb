# frozen_string_literal: true

require 'rails_helper'
require_relative '../../spec_helper'

RSpec.describe Communication::EmailCommunicationDeliveryWorker do
  include CommunicationHelper

  it { is_expected.to be_retryable 3 }

  it { is_expected.to be_processed_in :communications }

  describe '#perform' do
    it 'calls CommunicationProxy#send_communications with the given arguments' do
      communication = create_communication(account)
      allow_any_instance_of(Communication::Channels::Email::EmailDeliveryService).to receive(:send_communications).with(any_args)
      expect_any_instance_of(Communication::Channels::Email::EmailDeliveryService).to receive(:send_communications).with(any_args)
      described_class.new.perform({ id: communication.id })
    end
  end
end
