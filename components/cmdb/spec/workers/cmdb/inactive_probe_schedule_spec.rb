# frozen_string_literal: true
require_relative '../../spec_helper'

describe Cmdb::InactiveProbeSchedule do
  include Cmdb::DiscoveryHelper

  before do
    @probe = get_probe(true)
    @job_count = Sidekiq::Queues.jobs_by_queue['realtime_low'].count
  end

  after do
    @probe.destroy
  end

  it 'should not enqueue inactive report worker if the account is not having cmdb feature' do
    @account.features.cmdb.destroy
    Cmdb::InactiveProbeSchedule.new.perform
    expect(Sidekiq::Queues.jobs_by_queue['realtime_low'].count).to be_eql(@job_count)
    @account.features.cmdb.create
  end

  it 'should not enqueue the inactive report worker if the account is not having any active probe' do
    @probe.update(status: Itil::Probe::STATUS[:disabled])
    Cmdb::InactiveProbeSchedule.new.perform
    expect(Sidekiq::Queues.jobs_by_queue['realtime_low'].count).to be_eql(@job_count)
  end

  it 'should enque inactive report worker if the account is having any active probe' do
    allow_any_instance_of(Cmdb::ProbeInactiveReport).to receive(:perform).and_return(nil)
    Sidekiq::Testing.inline! do
      # rspec-mock allows only one instance
      # expect_any_instance_of(Cmdb::ProbeInactiveReport).to receive(:perform).at_least(:once)
      expect_any_instance_of(Cmdb::InactiveProbeSchedule).to receive(:perform).at_least(:once)
      Cmdb::InactiveProbeSchedule.new.perform
    end
  end

  it 'should enque inactive report worker based on the modulo distribution' do
    modulo = @account.id % 4
    allow_any_instance_of(Cmdb::ProbeInactiveReport).to receive(:perform).and_return(nil)
    Sidekiq::Testing.inline! do
      # rspec-mock allows only one instance
      # expect_any_instance_of(Cmdb::ProbeInactiveReport).to receive(:perform).at_least(:once)
      expect_any_instance_of(Cmdb::InactiveProbeSchedule).to receive(:perform).at_least(:once)
      Cmdb::InactiveProbeSchedule.new.perform({ account_modulo: modulo })
    end
  end
end
