# frozen_string_literal: true

require 'spec_helper'

describe Ocs::Worker::WorkspaceDeleter do
  include GroupHelper

  it { is_expected.to be_processed_in :ocs_sync }
  it { is_expected.to be_retryable 1 }

  before_all do
    RSpec::Mocks.with_temporary_scope do
      @account.make_current
      @account.features.oncall_scheduling.create
      @workspace = @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
    end
  end

  after(:all) do
    RSpec::Mocks.with_temporary_scope do
      @workspace = @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
    end
  end

  let(:args) do
    { product_workspace_id: @workspace.display_id }
  end

  it 'should not clear ocs_schedule_id in group - account_id is nil' do
    ocs_group = create_group(@account, { ocs_schedule_id: 1, name: 'ocs group', workspace_id: @workspace.display_id })
    allow_any_instance_of(Account).to receive(:id).and_return(nil)
    expect(Oncall::Api::Workspace).to receive(:delete).with(args.tap { |hsh| hsh[:account_id] = Account.current.id }).and_return(true)
    described_class.new.perform(args)
    expect(ocs_group.reload.ocs_schedule_id).to eq(1)
  end
end
