# frozen_string_literal: true
require_relative '../../spec_helper'

describe Cmdb::ScanAgentWorker do
  include Cmdb::DiscoveryHelper

  before_all do
    @probe = get_probe(true)
  end

  it 'should return without processing when itam advanced is enabled' do
    @account.enable_itam_advanced!
    expect_any_instance_of(Account).to receive(:itam_advanced?).and_return(true)
    expect_any_instance_of(Cmdb::Client::DiscoveryHandler).not_to receive(:process_data)
    Cmdb::ScanAgentWorker.new.perform({})
  end
end
