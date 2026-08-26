# frozen_string_literal: true
require 'spec_helper'

describe Support::PortalMigrationV2Worker do

  before(:each) do
    Sidekiq::Worker.clear_all
    @account.disable_support_v2
  end

  context 'when portal migration v2 worker is triggered' do
    it 'should enable support portal v2' do
      count = Sidekiq::Queues.jobs_by_queue['lightweight_medium'].count
      SidekiqWorker.enqueue(Support::PortalMigrationV2Worker, {account_id: @account.id})
      expect(Sidekiq::Queues.jobs_by_queue['lightweight_medium'].count).to be_eql(count + 1)
    end
  end

end
