# frozen_string_literal: true
require 'spec_helper'

describe CustomMailboxStatusProcessor do
  include EmailConfigsHelper
  setup :activate_authlogic

  it { is_expected.to be_retryable 0 }
  it { is_expected.to be_processed_in :custom_mailbox_status_poller }

  describe 'Custom Mailbox Failure Status' do
    def ms_graph_incoming_failure_params(email_config)
      imap_mailbox_failure_params(email_config).merge(
        protocol_type: MailboxConstants::MS_GRAPH_API,
        mail_type: 'INCOMING',
        internal_code: 'FW.CUST.GRAPH.5.001'
      )
    end

    def ms_graph_outgoing_failure_params(email_config)
      smtp_mailbox_failure_params(email_config).merge(
        protocol_type: MailboxConstants::MS_GRAPH_API,
        mail_type: 'CUSTOM_SMTP',
        internal_code: 'FW.CUST.GRAPH.5.001'
      )
    end

    before do
      @account.make_current
      allow_any_instance_of(Account).to(receive(:custom_mailbox_enhancements?).and_return(true))
    end

    after(:each) do
      Sidekiq::Worker.clear_all
    end

    it 'returns early when protocol_type is invalid' do
      email_config = create_custom_mailbox
      message = smtp_mailbox_failure_params(email_config)
      message[:protocol_type] = Faker::Name.first_name
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      expect(email_config.reload.smtp_mailbox.error_type).to be_nil
    end

    it 'returns early when status is invalid' do
      email_config = create_custom_mailbox
      message = smtp_mailbox_failure_params(email_config)
      message[:status] = Faker::Name.first_name
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      expect(email_config.reload.smtp_mailbox.error_type).to be_nil
    end

    it 'returns early when smtp message is missing mandatory fields' do
      email_config = create_custom_mailbox
      message = smtp_mailbox_failure_params(email_config)
      message.delete(:reply_email)
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      expect(email_config.reload.smtp_mailbox.error_type).to be_nil
    end

    it 'returns early when internal_code is not supported and enhancements enabled' do
      email_config = create_custom_mailbox
      message = smtp_mailbox_failure_params(email_config)
      message[:internal_code] = 'FW.CUST.UNSUPPORTED.5.999'
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      expect(email_config.reload.smtp_mailbox.error_type).to be_nil
    end

    it 'updates smtp mailbox with SMTP auth failure (lookup_internal_code_by_protocol SMTP path)' do
      email_config = create_custom_mailbox
      message = smtp_mailbox_failure_params(email_config)
      message[:internal_code] = 'FW.CUST.OUT.5.001'
      expected = MailboxConstants::SMTP_INTERNAL_ERROR_CODES[message[:internal_code]]
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      expect(email_config.reload.smtp_mailbox.error_type).to eq(expected)
    end

    it 'does not update when SendAsDenied (can_skip_event?)' do
      email_config = create_custom_mailbox
      message = smtp_mailbox_failure_params(email_config)
      message[:internal_code] = 'FW.CUST.OUT.5.012'
      message[:error][:message] = '554 5.2.252 SendAsDenied; helpdesk@example.com not allowed to send as support@example.com'
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      expect(email_config.reload.smtp_mailbox.error_type).to be_nil
    end

    it 'does not update when concurrent connections limit exceeded (can_skip_event?)' do
      email_config = create_custom_mailbox
      message = smtp_mailbox_failure_params(email_config)
      message[:internal_code] = 'FW.CUST.OUT.5.002'
      message[:error][:message] = '432 4.3.2 Concurrent connections limit exceeded.'
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      expect(email_config.reload.smtp_mailbox.error_type).to be_nil
    end

    it 'updates smtp mailbox with running status (get_error_code running path)' do
      email_config = create_custom_mailbox
      message = smtp_mailbox_failure_params(email_config)
      message[:status] = 'running'
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      expect(email_config.reload.smtp_mailbox.error_type).to eq(MailboxConstants::RUNNING)
    end

    it 'updates imap mailbox with running status' do
      email_config = create_custom_mailbox
      message = imap_mailbox_failure_params(email_config)
      message[:status] = 'running'
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      expect(email_config.reload.imap_mailbox.error_type).to eq(MailboxConstants::RUNNING)
    end

    it 'updates smtp mailbox with suspended status (get_error_code suspended path)' do
      email_config = create_custom_mailbox
      message = smtp_mailbox_failure_params(email_config)
      message[:status] = 'suspended'
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      expect(email_config.reload.smtp_mailbox.error_type).to eq(MailboxConstants::SUSPENDED)
    end

    it 'updates imap mailbox via IMAP path (lookup_internal_code_by_protocol IMAP path)' do
      email_config = create_custom_mailbox
      message = imap_mailbox_failure_params(email_config)
      message[:internal_code] = 'FW.CUST.IN.5.001'
      expected = MailboxConstants::IMAP_INTERNAL_ERROR_CODES[message[:internal_code]]
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      expect(email_config.reload.imap_mailbox.error_type).to eq(expected)
    end

    it 'updates imap mailbox for MS Graph incoming (ms_graph_mail_type returns :incoming)' do
      email_config = create_custom_mailbox
      message = ms_graph_incoming_failure_params(email_config)
      expected = MailboxConstants::MS_GRAPH_IN_CODE_IDS['FW.CUST.GRAPH.5.001']
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      expect(email_config.reload.imap_mailbox.error_type).to eq(expected)
    end

    it 'calls ms_graph_mail_type with unexpected mail_type (returns nil)' do
      email_config = create_custom_mailbox
      message = ms_graph_incoming_failure_params(email_config)
      message[:mail_type] = 'OUTGOING'
      allow(Rails.logger).to receive(:info)
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      expect(email_config.reload.imap_mailbox.error_type).to be_nil
      expect(Rails.logger).to have_received(:info).with(%r{Email config or IMAP/SMTP mailbox is missing})
    end

    it 'updates smtp mailbox for MS Graph outgoing (ms_graph_internal_error_code :outgoing path)' do
      email_config = create_custom_mailbox
      message = ms_graph_outgoing_failure_params(email_config)
      expected = MailboxConstants::MS_GRAPH_OUT_CODE_IDS['FW.CUST.GRAPH.5.001']
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      expect(email_config.reload.smtp_mailbox.error_type).to eq(expected)
    end

    it 'logs and does not update when internal_code is not mapped (lookup_internal_code_by_protocol)' do
      email_config = create_custom_mailbox
      message = smtp_mailbox_failure_params(email_config)
      message[:internal_code] = 'FW.CUST.OUT.5.999'
      allow(Rails.logger).to receive(:info)
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      expect(email_config.reload.smtp_mailbox.error_type).to be_nil
      expect(Rails.logger).to have_received(:info).with(/Custom mailbox internal code FW.CUST.OUT.5.999 is not supported/)
    end

    it 'does not update when email_config is not found (process_event early return)' do
      email_config = create_custom_mailbox
      message = smtp_mailbox_failure_params(email_config)
      message[:mailbox_id] = 0
      allow(Rails.logger).to receive(:info)
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      expect(Rails.logger).to have_received(:info).with(%r{Email config or IMAP/SMTP mailbox is missing})
    end

    it 'does not update imap when imap message is missing mandatory fields' do
      email_config = create_custom_mailbox
      message = imap_mailbox_failure_params(email_config)
      message.delete(:folder)
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      expect(email_config.reload.imap_mailbox.error_type).to be_nil
    end

    it 'should send suspension warning notification when status is suspension_warning' do
      email_config = create_custom_mailbox
      message = smtp_mailbox_failure_params(email_config)
      message[:status] = 'suspension_warning'
      message[:failure_count] = 2500
      expect(EmailConfigNotifier).to receive(:send_with_sidekiq).with(
        :custom_mailbox_error,
        hash_including(
          warning_notification: true,
          to_emails: anything,
          email_mailbox: anything,
          failure_count: 2500
        )
      )
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
    end

    it 'includes workspace and global display ids in manage_email_settings lookup when multi-workspace (get_to_emails)' do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      workspace = FactoryBot.create(:workspace, account_id: @account.id)
      email_config = create_custom_mailbox(workspace_id: workspace.display_id)
      expect(email_config.workspace).to be_present
      email_config.workspace.update!(restricted: false)
      expected_ws_ids = [email_config.workspace_id, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
      expect(@account).to receive(:get_admin_users).with(
        hash_including(user_roles: hash_including(workspace_id: expected_ws_ids))
      ).and_call_original
      email_config.smtp_mailbox.send(:get_to_emails)
    end

    it 'maps suspension_warning status to SUSPENSION_WARNING (get_error_code)' do
      worker = described_class.new
      worker.instance_variable_set(:@message, { status: 'suspension_warning' })
      expect(worker.send(:get_error_code)).to eq(MailboxConstants::SUSPENSION_WARNING)
    end

    it 'calls send_warning_notification_mail for suspension_warning status' do
      email_config = create_custom_mailbox
      message = smtp_mailbox_failure_params(email_config)
      message[:status] = 'suspension_warning'
      message[:failure_count] = 5
      expect_any_instance_of(SmtpMailbox).to receive(:send_warning_notification_mail).with(hash_including(status: 'suspension_warning', failure_count: 5))
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
    end

    it 'does not map unknown status to suspension warning (get_error_code else path)' do
      worker = described_class.new
      worker.instance_variable_set(:@message, { status: 'unknown_status' })
      expect(worker.send(:get_error_code)).to be_nil
    end

    it 'does not append global workspace id when workspace is restricted (get_to_emails else path)' do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      workspace = FactoryBot.create(:workspace, account_id: @account.id)
      email_config = create_custom_mailbox(workspace_id: workspace.display_id)
      expect(email_config.workspace).to be_present
      email_config.workspace.update!(restricted: true)
      expect(@account).to receive(:get_admin_users).with(
        hash_including(user_roles: hash_including(workspace_id: [email_config.workspace_id]))
      ).and_call_original
      email_config.smtp_mailbox.send(:get_to_emails)
    end

    it 'should not update error_type when status is suspension_warning' do
      email_config = create_custom_mailbox
      initial_error_type = email_config.reload.smtp_mailbox.error_type
      message = smtp_mailbox_failure_params(email_config)
      message[:status] = 'suspension_warning'
      message[:failure_count] = 2500
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      expect(email_config.reload.smtp_mailbox.error_type).to eql(initial_error_type)
    end

    it 'should send suspension warning with correct mailbox address format when custom_mailbox_enhancements is enabled' do
      Account.current.enable_custom_mailbox_enhancements!
      email_config = create_custom_mailbox
      email_config.update(name: 'Test Account')
      message = smtp_mailbox_failure_params(email_config)
      message[:status] = 'suspension_warning'
      message[:failure_count] = 3000
      expected_mailbox_address = "<b>#{email_config.name}</b>(#{email_config.reply_email})"
      expect(EmailConfigNotifier).to receive(:send_with_sidekiq).with(
        :custom_mailbox_error,
        hash_including(
          warning_notification: true,
          email_mailbox: expected_mailbox_address,
          failure_count: 3000
        )
      )
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
    ensure
      Account.current.clear_custom_mailbox_enhancements!
    end
  end
end
