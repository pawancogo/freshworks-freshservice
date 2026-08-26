# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Middleware::Shoryuken::Server::ResetThread do
  it 'Should reset current account and set thread variables to nil' do
    msg = {'args' => [{'key' => SecureRandom.hex(10)}], 'class' => 'UnblockUser', 'retry' => 0 }
    described_class.new.call(::Shoryuken::TrialWorker.new, 'sidekiq_job_backup', msg, msg.to_json) { true }
    expect(Account.current).to be nil
    expect(Workspace.current).to be nil
    expect(Thread.current[:observer_type]).to be nil
  end
end
