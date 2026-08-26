# frozen_string_literal: true
require 'spec_helper'

describe EmailDelivery do

  it { is_expected.to be_processed_in :deliver_emails }
  it { is_expected.to be_retryable 10 }

  it 'should invoke sidekiq retries exhausted' do
    random_id = UUIDTools::UUID.timestamp_create.hexdigest
    EmailDelivery.within_sidekiq_retries_exhausted_block({jid: random_id}.with_indifferent_access) do
      expect(Rails.logger).to receive(:tagged).with(/#{random_id}/)
    end
  end

end
