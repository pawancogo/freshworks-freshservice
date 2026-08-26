# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ApprovalsConsumer, type: :consumer do

  describe '#consume' do

    let(:account) { Account.find_by(id: 1) }

    before do
      account.make_current
      allow(Account).to receive(:find_by).with(id: '1').and_return(account)
      allow(account).to receive(:make_current).and_call_original
    end

    describe '#consume' do
      describe '#unsupported payload' do
        it '#not in allowed payloads' do
          expect_any_instance_of(::Karafka::Approval::SyncService).not_to receive(:call)
          ApprovalsConsumer.new.consume_message
        end
      end
    end
  end
end
