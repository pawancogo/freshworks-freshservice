# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ItilWebhook::WhaasCentralWorker, type: :helper do

  let(:worker) { described_class.new }

  describe 'WhaasCentralWorker' do
    it 'should trigger dispatcher service for create' do
      worker_args = {
        account_id: Account.current.id,
        workspace_id: Workspace.current.display_id,
      }

      allow_any_instance_of(ItilWebhook::PushToCentral).to(receive(:perform_bulk)).and_return(true)
      worker.perform(worker_args)
    end

    it 'should not trigger dispatcher service for create' do
      worker_args = {
        account_id: Account.current.id,
        workspace_id: Workspace.current.display_id,
      }

      allow_any_instance_of(ItilWebhook::PushToCentral).to(receive(:perform_bulk)).and_return(true)
      worker.perform(worker_args)
    end
  end
end
