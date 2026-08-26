# frozen_string_literal: true
require 'spec_helper'

describe Admin::DkimConfigRecords do

  setup :activate_authlogic

  it { is_expected.to be_retryable 1 }

  it { is_expected.to be_processed_in :custom_mailbox_status_poller }

  it 'should delete the dkim config records from email platform' do
    allow_any_instance_of(Admin::DkimConfigService).to receive(:make_client_request).and_return(Struct.new(:status).new(204))
    response = Admin::DkimConfigRecords.new.perform({ domain: 'example.com', account_id: @account.id })
    expect(response).to eql({success: true})
  end

end
