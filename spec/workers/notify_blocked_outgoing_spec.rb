# frozen_string_literal: true
require 'spec_helper'

describe NotifyBlockedOutgoing do
  it 'should send slack notification for spam account' do
    worker = NotifyBlockedOutgoing.new
    allow(worker).to receive(:send_block_notification_to_support)
    args = { action: :ticket_limit_crossed,
      content_info: {
        account_id: @account.id,
        full_domain: @account&.full_domain,
        ticket_threshold: 1,
        user_threshold: 1
      }
    }
    expect(worker).to receive(:send_block_notification_to_support).with(
      account_id: @account.id,
      full_domain: @account&.full_domain,
      message: "Account (account_id: #{args[:content_info][:account_id]}) outgoing blocked due to daily ticket count reached",
      entity: 'Outgoing Emails'
    )
    worker.perform(args)
  end

  it 'should not send slack notification for suspicious account' do
    worker = NotifyBlockedOutgoing.new
    args = { action: :suspicious_account,
      content_info: {
        account_id: @account.id,
        full_domain: @account&.full_domain,
        ticket_threshold: 1,
        user_threshold: 1
      }
    }
    expect(worker).not_to receive(:send_block_notification_to_support)
    worker.perform(args)
  end
end
