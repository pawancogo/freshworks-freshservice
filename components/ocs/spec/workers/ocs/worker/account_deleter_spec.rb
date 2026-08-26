# frozen_string_literal: true

require 'spec_helper'

describe Ocs::Worker::AccountDeleter do
  include GroupHelper

  it { is_expected.to be_processed_in :ocs_sync }
  it { is_expected.to be_retryable 1 }

  let(:account) do
    @account.make_current
  end

  let(:args) do
    {
      account_id: @account.id,
    }
  end

  before_all do
    @account.features.oncall_scheduling.create
  end

  it 'should clear ocs_schedule_id in group and user_preferences in user' do
    ocs_group = create_group(account, { ocs_schedule_id: 1, name: 'ocs group' })
    user = add_new_user(@account)
    user.ocs_in_sync = true
    user.save(validate: false)
    described_class.new.perform(args)
    expect(ocs_group.reload.ocs_schedule_id).to eq(nil)
    expect(user.reload.preferences[:user_preferences]).to eq({})
  end

  it 'enqueues oncall status update to deleted' do
    expect(Ocs::Worker::UpdateAccount).to receive(:update_status).with(@account.id, 'DELETED')
    described_class.new.perform(args)
  end
end
