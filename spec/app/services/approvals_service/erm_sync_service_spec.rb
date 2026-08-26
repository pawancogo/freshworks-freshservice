# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ApprovalsService::ErmSyncService, type: :service do
  before do
    res = Faraday::Response.new(status: 200, body: {})
    allow_any_instance_of(ApprovalServiceProxy).to receive(:call).and_return(res)
  end

  describe '#call' do

    it 'calls ApprovalProxyService with the correct arguments' do
      expected_payload = {
        body: {
          disabled_flags: ['parallel_approvals'],
          enabled_flags: [],
          account_info: {
            full_domain: Account.current.full_domain, created_at: Account.current.created_at, updated_at: Account.current.updated_at
          }
        }
      }
      expected_url = ApprovalsService::ErmSyncService::ERM_SYNC_ENDPOINT % { account_id: Account.current.id }
      expect_any_instance_of(ApprovalServiceProxy).to receive(:initialize).with(
        expected_payload.merge(api_type: :private, endpoint: expected_url, handler_type: :freshservice_approvals, request_method: :put)
      )
      subject.call
    end

    it 'calls ApprovalProxyService with account as nil' do
      allow(subject).to receive(:current_account).and_return(Account.current)
      allow(Account).to receive(:current).and_return(nil)
      allow(subject).to receive(:payload).and_return({ enabled_flags: ['parallel_approvals'], disabled_flags: [] })
      subject.call
    end
  end
end
