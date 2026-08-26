# frozen_string_literal: true
require 'spec_helper'

describe SuspendUnblockMailboxes do
  include EmailConfigsHelper
  setup :activate_authlogic

  it { is_expected.to be_retryable 3 }

  it { is_expected.to be_processed_in :custom_mailbox_status_poller }

  describe 'Suspend Unblock Mailbox' do

    before(:each) do
      @account.make_current
      @email_config = create_custom_mailbox
    end

    it 'should suspend the custom mailboxes to email platform' do
      res = Faraday::Response.new(status: 200, body: {custom_mailbox_incoming: {Status: 'Success'}, custom_mailbox_outgoing: {Status: 'Success'}})
      allow_any_instance_of(EmailServiceProxy).to receive(:call).and_return(res)
      result = SuspendUnblockMailboxes.new.perform({action: 'suspend'})
      expect(result).to eql('success')
    end

    it 'should unblock the custom mailboxes to email platform' do
      res = Faraday::Response.new(status: 200, body: {custom_mailbox_incoming: {Status: 'Success'}, custom_mailbox_outgoing: {Status: 'Success'}})
      allow_any_instance_of(EmailServiceProxy).to receive(:call).and_return(res)
      result = SuspendUnblockMailboxes.new.perform({action: 'unblock'})
      expect(result).to eql('success')
    end

    it 'should not suspend the custom mailboxes to email platform if request is invalid' do
      res = Faraday::Response.new(status: 400, body: { Status: 'Failure', Message: 'Bad Request', RequestId: 'abcd' })
      allow_any_instance_of(EmailServiceProxy).to receive(:call).and_return(res)
      result = SuspendUnblockMailboxes.new.perform({action: 'suspend'})
      expect(result).not_to eql('success')
    end

    it 'should not suspend the custom mailbox to email platform if service unavailable' do
      res = Faraday::Response.new(status: 503, body: { Status: 'Failure', Message: 'service unavailable', RequestId: 'abcd' })
      allow_any_instance_of(EmailServiceProxy).to receive(:call).and_return(res)
      SuspendUnblockMailboxes.new.perform({action: 'suspend'})
      rescue => e
        e.message.should eql 'service_unavailable'
    end

  end
end
