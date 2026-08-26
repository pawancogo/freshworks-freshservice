# frozen_string_literal: true
require 'spec_helper'

describe MailboxRateLimitProcessor, type: :mailer do
  include EmailConfigsHelper
  include WorkspaceHelper
  include UsersHelper
  include RolesTestHelper

  describe 'Rate Limiter Event' do
    before_all do
      @account.reload
      @account.technicians.first.make_current
    end

    before(:each) do
      @error_message = { pod_info: 'dev', consumer_key: 'all_mails', account_id: @account.id, mail_provider: 'FRESH_MAIL', resource: 'TRL_OUTGOING', block_duration: 300, event: 'tier_rate_limited', tier_id: 2, applicationId: 1, timestamp: 1635514876217 }
      allow_any_instance_of(Account).to receive(:current).and_return(@account)
      allow(MailboxRateLimitNotifier).to receive(:send_mail)
      ws = Account.current.workspaces.where({template_type: Workspace::TEMPLATE_TYPE[:global], display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}).first
      account_admin_role = Role.find_by(name: 'Account Admin')
      add_test_esm_agent(@account, { workspace_info: [ { workspace_id: ws.id, roles: [{ role_id: account_admin_role.id }] } ] })
      create_custom_mailbox({ workspace_id: ws.display_id })
    end

    it 'should send email for rate limit error 100% for esm account with default mailbox' do
      ws = Workspace.primary_workspace
      test_role = create_role(privilege_list: %w[manage_email_settings])
      add_test_esm_agent(@account, { workspace_info: [ { workspace_id: ws.id, roles: [{ role_id: test_role.id }] } ] })
      create_email_config({ workspace_id: ws.display_id })
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(MailboxRateLimitProcessor, @error_message.deep_symbolize_keys) }
      expect(MailboxRateLimitNotifier).to have_received(:send_mail).at_least(:once)
    end

    it 'should not send email for rate limit error 100% for esm account without default mailbox' do
      allow_any_instance_of(MailboxRateLimitProcessor).to receive(:get_default_mailboxes).and_return(nil)
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(MailboxRateLimitProcessor, @error_message.deep_symbolize_keys) }
      expect(MailboxRateLimitNotifier).not_to have_received(:send_mail)
    end
  end
end
