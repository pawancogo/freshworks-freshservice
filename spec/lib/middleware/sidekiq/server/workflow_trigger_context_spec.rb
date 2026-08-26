# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Middleware::Sidekiq::Server::WorkflowTriggerContext do

  it 'should set process ID' do
    wf_process_id = SecureRandom.uuid
    described_class.new.call(BaseWorker, {'wf_process_id' => wf_process_id }, 'workflow_trial') { true }
    expect(Current.wf_process_id).to be(wf_process_id)
  end

  it 'should not set process ID' do
    Current.wf_process_id = nil
    wf_process_id = SecureRandom.uuid
    described_class.new.call(BaseWorker, {'wf_process_id' => wf_process_id }, 'default') { true }
    expect(Current.wf_process_id).to be(nil)
  end
end
