# frozen_string_literal: true
require 'spec_helper'

describe SmtpMailbox, type: :model do
  include EmailConfigsHelper

  before do
    @account.make_current
  end

  describe '#error_type_name' do
    it 'returns nil when not in error_state' do
      smtp = create_custom_mailbox.smtp_mailbox
      smtp.update_column(:error_type, MailboxConstants::RUNNING)
      expect(smtp.error_type_name).to be_nil
    end

    it 'returns ERROR_MAP key when custom_mailbox_enhancements? is false and error_type in ERROR_MAP' do
      allow_any_instance_of(Account).to receive(:custom_mailbox_enhancements?).and_return(false)
      smtp = create_custom_mailbox.smtp_mailbox
      smtp.update_columns(error_type: 535, server_name: 'smtp.gmail.com')
      expect(smtp.error_type_name).to eq('auth_error')
    end

    it 'returns unknown_error when custom_mailbox_enhancements? is false and error_type not in ERROR_MAP (if skipped, error_key_name stays nil)' do
      allow_any_instance_of(Account).to receive(:custom_mailbox_enhancements?).and_return(false)
      smtp = create_custom_mailbox.smtp_mailbox
      smtp.update_columns(error_type: 999, server_name: 'smtp.gmail.com')
      expect(smtp.error_type_name).to eq('unknown_error')
    end

    it 'returns MS_GRAPH mapping when enhancements true and graph_connection? true (lines 9-10)' do
      allow_any_instance_of(Account).to receive(:custom_mailbox_enhancements?).and_return(true)
      smtp = create_custom_mailbox.smtp_mailbox
      smtp.update_columns(error_type: 5001, server_name: MailboxConstants::MS_GRAPH_URL)
      expect(smtp.error_type_name).to eq('ms_graph_outgoing_authentication_failure')
    end

    it 'returns SMTP mapping when enhancements true and graph_connection? false (lines 9-10)' do
      allow_any_instance_of(Account).to receive(:custom_mailbox_enhancements?).and_return(true)
      smtp = create_custom_mailbox.smtp_mailbox
      smtp.update_columns(error_type: 5001, server_name: 'smtp.gmail.com')
      expect(smtp.error_type_name).to eq('smtp_authentication_failure')
    end
  end
end
