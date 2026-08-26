# frozen_string_literal: true
require 'spec_helper'

describe ImapMailbox, type: :model do
  include EmailConfigsHelper

  before do
    @account.make_current
  end

  describe '#error_type_name' do
    it 'returns nil when not in error_state' do
      imap = create_custom_mailbox.imap_mailbox
      imap.update_column(:error_type, MailboxConstants::RUNNING)
      expect(imap.error_type_name).to be_nil
    end

    it 'returns ERROR_MAP key when custom_mailbox_enhancements? is false and error_type in ERROR_MAP' do
      allow_any_instance_of(Account).to receive(:custom_mailbox_enhancements?).and_return(false)
      imap = create_custom_mailbox.imap_mailbox
      imap.update_columns(error_type: 569, server_name: 'imap.gmail.com')
      expect(imap.error_type_name).to eq('io_error')
    end

    it 'returns unknown_error when custom_mailbox_enhancements? is false and error_type not in ERROR_MAP (if skipped, error_key_name stays nil)' do
      allow_any_instance_of(Account).to receive(:custom_mailbox_enhancements?).and_return(false)
      imap = create_custom_mailbox.imap_mailbox
      imap.update_columns(error_type: 999, server_name: 'imap.gmail.com')
      expect(imap.error_type_name).to eq('unknown_error')
    end

    it 'returns MS_GRAPH mapping when enhancements true and graph_connection? true (lines 16-17)' do
      allow_any_instance_of(Account).to receive(:custom_mailbox_enhancements?).and_return(true)
      imap = create_custom_mailbox.imap_mailbox
      imap.update_columns(error_type: 5001, server_name: MailboxConstants::MS_GRAPH_URL)
      expect(imap.error_type_name).to eq('ms_graph_incoming_authentication_failure')
    end

    it 'returns IMAP mapping when enhancements true and graph_connection? false (lines 16-17)' do
      allow_any_instance_of(Account).to receive(:custom_mailbox_enhancements?).and_return(true)
      imap = create_custom_mailbox.imap_mailbox
      imap.update_columns(error_type: 5001, server_name: 'imap.gmail.com')
      expect(imap.error_type_name).to eq('imap_authentication_failure')
    end
  end
end
