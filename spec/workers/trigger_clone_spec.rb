# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Account::TriggerClone, type: :worker do
  it 'calls method #set_shard_status_not_found' do
    worker = Account::TriggerClone.new
    allow(worker).to receive(:set_shard_status_not_found)
    worker.perform({ })
    expect(worker).to have_received(:set_shard_status_not_found)
  end
end
