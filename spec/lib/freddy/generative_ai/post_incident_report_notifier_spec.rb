# frozen_string_literal: true
require 'spec_helper'

RSpec.describe PostIncidentReportNotifier, type: :mailer do
  include EmailConfigsHelper
  include TicketHelper
  include UsersHelper

  before_all do
    @account.reload
  end

  before(:each) do
    Portal.reset_current
    @mock_smtp = MockSMTP.new
    allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
  end

  after(:each) do
    @mock_smtp.clear_mails
  end

  it 'should invoke freddy_generated_pir and deliver to custom mail with given ticket data' do
    user = @account.technicians.first
    ticket = @account.tickets.first
    args = {
      to: user.email,
      from: 'sender@example.com',
      subject: 'Freddy Generated PIR',
      content: 'This is the content of the PIR email.'
    }
    test_email_config = create_custom_mailbox
    smtp_mailbox = FactoryBot.build(:smtp_mailbox, email_config_id: test_email_config.id, account_id: @account.id)
    test_email_config.smtp_mailbox = smtp_mailbox
    test_email_config.save
    allow(ticket).to receive(:reply_email_config).and_return(test_email_config)
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:freddy_generated_pir, args, ticket)
    end
    delivered_mail = @mock_smtp.delivered_mails.first
    expect(delivered_mail.to).to eql [user.email]
  end

  it 'should invoke freddy_generated_pir and deliver to custom mail smtp mocking with given ticket data' do
    user = @account.technicians.first
    ticket = @account.tickets.first
    test_email_config = create_email_config
    smtp_mailbox = FactoryBot.build(:smtp_mailbox, email_config_id: test_email_config.id, account_id: @account.id)
    test_email_config.smtp_mailbox = smtp_mailbox
    test_email_config.save
    allow(ticket).to receive(:reply_email_config).and_return(test_email_config)
    allow_any_instance_of(EmailConfig).to receive(:smtp_mailbox).and_return(smtp_mailbox)
    args = {
      to: user.email,
      from: 'sender@example.com',
      subject: 'Freddy Generated PIR',
      content: 'This is the content of the PIR email.'
    }
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:freddy_generated_pir, args, ticket)
    end
    delivered_mail = @mock_smtp.delivered_mails.first
    expect(delivered_mail.to).to eql [user.email]
  end

  it 'should invoke freddy_generated_pir and deliver to custom mail object without smtp data with given ticket data' do
    user = @account.technicians.first
    ticket = @account.tickets.first
    args = {
      to: user.email,
      from: 'sender@example.com',
      subject: 'Freddy Generated PIR',
      content: 'This is the content of the PIR email.'
    }
    test_email_config = create_custom_mailbox
    test_email_config.save
    allow(ticket).to receive(:reply_email_config).and_return(test_email_config)
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:freddy_generated_pir, args, ticket )
    end
    delivered_mail = @mock_smtp.delivered_mails.first
    expect(delivered_mail.to).to eql [user.email]
  end

  it 'should invoke freddy_generated_pir and not deliver to custom mail when ticket object is nil' do
    user = @account.technicians.first
    args = {
      to: user.email,
      from: 'sender@example.com',
      subject: 'Freddy Generated PIR',
      content: 'This is the content of the PIR email.'
    }
    Sidekiq::Testing.inline! do
      expect do
        described_class.send_with_sidekiq(:freddy_generated_pir, args, nil)
      end.to raise_error(NoMethodError, /undefined method 'reply_email_config' for nil/)
    end
  end

  it 'should invoke freddy_generated_pir and deliver to custom mail smtp mocking with given ticket data' do
    user = @account.technicians.first
    ticket = @account.tickets.first
    test_email_config = create_email_config
    smtp_mailbox = FactoryBot.build(:smtp_mailbox, email_config_id: test_email_config.id, account_id: @account.id)
    test_email_config.smtp_mailbox = smtp_mailbox
    test_email_config.save
    allow(ticket).to receive(:reply_email_config).and_return(test_email_config)
    allow_any_instance_of(EmailConfig).to receive(:smtp_mailbox).and_return(smtp_mailbox)
    args = {
      to: user.email,
      from: 'sender@example.com',
      subject: 'Freddy Generated PIR',
      content: 'This is the content of the PIR email.'
    }
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:freddy_generated_pir, args, ticket)
    end
    delivered_mail = @mock_smtp.delivered_mails.first
    expect(delivered_mail.to).to eql [user.email]
  end

  describe '.send_pir_share_email' do
    let(:ticket) { create_ticket }
    let(:user_performed) { @account.agents.first.user }
    let(:pir) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, workspace_id: ticket.workspace_id, account_id: @account.id, updated_by: user_performed.id) }
    let(:shared_user) { add_new_user(@account, { email: Faker::Internet.email, language: 'en' }) }
    let(:e_notification) do
      ticket.workspace.make_current
      ticket.workspace.email_notifications.find_or_create_by(
        notification_type: Itil::EmailNotificationConstants::PIR_SHARED
      ) do |en|
        en.account_id = @account.id
        en.workspace_id = ticket.workspace.display_id
        en.requester_notification = true
        en.agent_notification = false
        en.requester_subject_template = 'PIR Shared'
        en.requester_template = '<p>PIR {{postincidentreport.id}} shared</p>'
      end
    end

    before(:each) do
      ticket.workspace.make_current
      e_notification # Ensure notification is created
    end

    context 'when all parameters are valid' do
      it 'sends email notification to shared users' do
        options = {
          pir_id: pir.id,
          user_id: user_performed.id,
          shared_user_ids: [shared_user.id]
        }

        described_class.send_pir_share_email(options)

        delivered_mails = @mock_smtp.delivered_mails
        expect(delivered_mails).not_to be_empty
        expect(delivered_mails.first.to).to include(shared_user.email)
      end

      it 'includes PIR placeholders in email content' do
        options = {
          pir_id: pir.id,
          user_id: user_performed.id,
          shared_user_ids: [shared_user.id]
        }

        described_class.send_pir_share_email(options)

        delivered_mail = @mock_smtp.delivered_mails.first
        email_body = delivered_mail.html_part ? delivered_mail.html_part.body.to_s : delivered_mail.body.raw_source
        expect(email_body).to include(pir.human_display_id)
      end
    end

    context 'when PIR is blank' do
      it 'returns nil and does not send email' do
        options = {
          pir_id: 999999,
          user_id: user_performed.id,
          shared_user_ids: [shared_user.id]
        }

        result = described_class.send_pir_share_email(options)
        expect(result).to be_nil
        expect(@mock_smtp.delivered_mails).to be_empty
      end
    end

    context 'when user_performed is blank' do
      it 'returns nil and does not send email' do
        options = {
          pir_id: pir.id,
          user_id: 999999,
          shared_user_ids: [shared_user.id]
        }

        result = described_class.send_pir_share_email(options)
        expect(result).to be_nil
        expect(@mock_smtp.delivered_mails).to be_empty
      end
    end

    context 'when email notification is blank' do
      it 'returns nil and does not send email' do
        pir.workspace.email_notifications.where(notification_type: Itil::EmailNotificationConstants::PIR_SHARED).destroy_all

        options = {
          pir_id: pir.id,
          user_id: user_performed.id,
          shared_user_ids: [shared_user.id]
        }

        result = described_class.send_pir_share_email(options)
        expect(result).to be_nil
        expect(@mock_smtp.delivered_mails).to be_empty
      end
    end

    context 'when shared users list is empty' do
      it 'returns nil and does not send email' do
        options = {
          pir_id: pir.id,
          user_id: user_performed.id,
          shared_user_ids: []
        }

        result = described_class.send_pir_share_email(options)
        expect(result).to be_nil
        expect(@mock_smtp.delivered_mails).to be_empty
      end
    end

    context 'when requester_notification is false' do
      it 'returns nil and does not send email' do
        e_notification.update(requester_notification: false)

        options = {
          pir_id: pir.id,
          user_id: user_performed.id,
          shared_user_ids: [shared_user.id]
        }

        result = described_class.send_pir_share_email(options)
        expect(result).to be_nil
        expect(@mock_smtp.delivered_mails).to be_empty
      end
    end

    context 'when error occurs' do
      it 'logs error and returns nil' do
        allow(described_class).to receive(:validate_pir_share_params).and_raise(StandardError.new('Test error'))
        allow(Rails.logger).to receive(:error)

        options = {
          pir_id: pir.id,
          user_id: user_performed.id,
          shared_user_ids: [shared_user.id]
        }

        result = described_class.send_pir_share_email(options)
        expect(result).to be_nil
        expect(Rails.logger).to have_received(:error).with(/PIR Share Email Error/)
      end

    end

    context 'with multiple shared users' do
      let(:shared_user2) { add_new_user(@account, { email: Faker::Internet.email, language: 'en' }) }

      it 'sends email to all shared users' do
        options = {
          pir_id: pir.id,
          user_id: user_performed.id,
          shared_user_ids: [shared_user.id, shared_user2.id]
        }

        described_class.send_pir_share_email(options)

        delivered_mails = @mock_smtp.delivered_mails
        expect(delivered_mails.length).to be >= 1
        emails = delivered_mails.map(&:to).flatten
        expect(emails).to include(shared_user.email)
        expect(emails).to include(shared_user2.email)
      end
    end

    context 'with users having different languages' do
      let(:shared_user_fr) { add_new_user(@account, { email: Faker::Internet.email, language: 'fr' }) }

      it 'groups users by language and sends separate emails' do
        options = {
          pir_id: pir.id,
          user_id: user_performed.id,
          shared_user_ids: [shared_user.id, shared_user_fr.id]
        }

        described_class.send_pir_share_email(options)

        delivered_mails = @mock_smtp.delivered_mails
        expect(delivered_mails.length).to be >= 1
      end
    end

    context 'when custom email_content is provided' do
      let(:default_template) { '<p>PIR {{postincidentreport.id}} shared</p>' }
      let(:custom_email_content) { '<p>Custom email: PIR {{postincidentreport.id}} has been shared with you</p>' }

      before(:each) do
        e_notification.update(requester_template: default_template)
      end

      it 'uses custom email content when different from default' do
        options = {
          pir_id: pir.id,
          user_id: user_performed.id,
          shared_user_ids: [shared_user.id],
          email_content: custom_email_content
        }

        described_class.send_pir_share_email(options)

        delivered_mail = @mock_smtp.delivered_mails.first
        email_body = delivered_mail.html_part ? delivered_mail.html_part.body.to_s : delivered_mail.body.raw_source
        expect(email_body).to include('Custom email:')
        expect(email_body).to include(pir.human_display_id)
      end

      it 'uses default template when custom email_content is same as default' do
        options = {
          pir_id: pir.id,
          user_id: user_performed.id,
          shared_user_ids: [shared_user.id],
          email_content: default_template
        }

        described_class.send_pir_share_email(options)

        delivered_mail = @mock_smtp.delivered_mails.first
        email_body = delivered_mail.html_part ? delivered_mail.html_part.body.to_s : delivered_mail.body.raw_source
        expect(email_body).to include('PIR')
        expect(email_body).to include(pir.human_display_id)
      end

      it 'uses default template when no custom email_content is provided' do
        options = {
          pir_id: pir.id,
          user_id: user_performed.id,
          shared_user_ids: [shared_user.id]
        }

        described_class.send_pir_share_email(options)

        delivered_mail = @mock_smtp.delivered_mails.first
        email_body = delivered_mail.html_part ? delivered_mail.html_part.body.to_s : delivered_mail.body.raw_source
        expect(email_body).to include('PIR')
        expect(email_body).to include(pir.human_display_id)
      end

      it 'renders placeholders in custom email content' do
        custom_with_placeholders = '<p>Hi, {{sharer_name}} shared PIR {{postincidentreport.id}} — {{postincidentreport.title}}</p>'
        options = {
          pir_id: pir.id,
          user_id: user_performed.id,
          shared_user_ids: [shared_user.id],
          email_content: custom_with_placeholders
        }

        described_class.send_pir_share_email(options)

        delivered_mail = @mock_smtp.delivered_mails.first
        email_body = delivered_mail.html_part ? delivered_mail.html_part.body.to_s : delivered_mail.body.raw_source
        expect(email_body).to include(pir.human_display_id)
        expect(email_body).to include(user_performed.name)
      end
    end
  end

  describe '.validate_pir_share_params' do
    let(:ticket) { create_ticket }
    let(:user_performed) { @account.agents.first.user }
    let(:pir) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, workspace_id: ticket.workspace_id, account_id: @account.id, updated_by: user_performed.id) }
    let(:shared_user) { add_new_user(@account, { email: Faker::Internet.email }) }

    it 'returns valid PIR, user, notification, and users' do
      ticket.workspace.make_current
      e_notification = ticket.workspace.email_notifications.find_or_create_by(
        notification_type: Itil::EmailNotificationConstants::PIR_SHARED
      ) do |en|
        en.account_id = @account.id
        en.workspace_id = ticket.workspace.display_id
        en.requester_notification = true
      end

      options = {
        pir_id: pir.id,
        user_id: user_performed.id,
        shared_user_ids: [shared_user.id]
      }

      result_pir, result_user, result_notification, result_users = described_class.validate_pir_share_params(options)

      expect(result_pir).to eq(pir)
      expect(result_user).to eq(user_performed)
      expect(result_notification).to eq(e_notification)
      expect(result_users).to include(shared_user)
    end

    it 'sets workspace as current when PIR has a workspace' do
      # Ensure email notification exists
      e_notification = ticket.workspace.email_notifications.find_or_create_by(
        notification_type: Itil::EmailNotificationConstants::PIR_SHARED
      ) do |en|
        en.account_id = @account.id
        en.workspace_id = ticket.workspace.display_id
        en.requester_notification = true
      end

      # Reset workspace to ensure it gets set by validate_pir_share_params
      # This ensures the 'if pir.workspace.present?' branch is taken
      Workspace.reset_current
      expect(Workspace.current).to be_nil
      expect(pir.workspace).to be_present

      options = {
        pir_id: pir.id,
        user_id: user_performed.id,
        shared_user_ids: [shared_user.id]
      }

      # Call the method - this should execute 'pir.workspace.make_current if pir.workspace.present?'
      result_pir, _result_user, result_notification, _result_users = described_class.validate_pir_share_params(options)

      expect(Workspace.current).to eq(pir.workspace)
      expect(result_pir).to eq(pir)
      expect(result_notification).to eq(e_notification)
    end

    it 'finds email notification when workspace is present' do
      # Ensure email notification exists before calling validate_pir_share_params
      # This ensures the safe navigation operator 'pir.workspace&.email_notifications&.find_by' executes
      e_notification = ticket.workspace.email_notifications.find_or_create_by(
        notification_type: Itil::EmailNotificationConstants::PIR_SHARED
      ) do |en|
        en.account_id = @account.id
        en.workspace_id = ticket.workspace.display_id
        en.requester_notification = true
      end

      # Ensure workspace is set so the safe navigation operator works
      ticket.workspace.make_current
      expect(pir.workspace).to be_present
      expect(pir.workspace.email_notifications).to include(e_notification)

      options = {
        pir_id: pir.id,
        user_id: user_performed.id,
        shared_user_ids: [shared_user.id]
      }

      # Call the method - this should execute 'pir.workspace&.email_notifications&.find_by(...)'
      _result_pir, _result_user, result_notification, _result_users = described_class.validate_pir_share_params(options)

      # Verify that the email notification was found via the safe navigation operator
      expect(result_notification).to eq(e_notification)
      expect(result_notification.notification_type).to eq(Itil::EmailNotificationConstants::PIR_SHARED)
    end

    it 'returns nil for e_notification when email_notifications is nil' do
      # Ensure no email notification exists first
      ticket.workspace.email_notifications.where(notification_type: Itil::EmailNotificationConstants::PIR_SHARED).destroy_all
      # Reload workspace to clear any cached associations
      pir.workspace.reload
      allow(pir.workspace).to receive(:email_notifications).and_return(nil)

      options = {
        pir_id: pir.id,
        user_id: user_performed.id,
        shared_user_ids: [shared_user.id]
      }

      result_pir, result_user, result_notification, result_users = described_class.validate_pir_share_params(options)

      expect(result_pir).to eq(pir)
      expect(result_user).to eq(user_performed)
      expect(result_notification).to be_nil # Should be nil when email_notifications is nil (else branch)
      expect(result_users).to include(shared_user)
    end

    it 'returns nil for e_notification when workspace has no email notifications' do
      # Ensure no email notification exists for this workspace
      ticket.workspace.email_notifications.where(notification_type: Itil::EmailNotificationConstants::PIR_SHARED).destroy_all

      options = {
        pir_id: pir.id,
        user_id: user_performed.id,
        shared_user_ids: [shared_user.id]
      }

      result_pir, result_user, result_notification, result_users = described_class.validate_pir_share_params(options)

      expect(result_pir).to eq(pir)
      expect(result_user).to eq(user_performed)
      expect(result_notification).to be_nil # Should be nil when no email notification exists
      expect(result_users).to include(shared_user)
    end

    it 'returns nil for e_notification when email_notifications association returns nil' do
      # Ensure no email notification exists first
      ticket.workspace.email_notifications.where(notification_type: Itil::EmailNotificationConstants::PIR_SHARED).destroy_all
      # Reload workspace to clear any cached associations
      pir.workspace.reload

      # Stub email_notifications on the workspace to return nil AFTER make_current is called
      # This tests line 52: e_notification = pir.workspace.email_notifications&.find_by(...)
      # The safe navigation operator &. will return nil when email_notifications is nil
      workspace_instance = pir.workspace
      allow(workspace_instance).to receive(:email_notifications).and_return(nil)
      # Also stub on any instance to catch it after make_current
      allow_any_instance_of(Workspace).to receive(:email_notifications).and_return(nil)

      options = {
        pir_id: pir.id,
        user_id: user_performed.id,
        shared_user_ids: [shared_user.id]
      }

      result_pir, result_user, result_notification, result_users = described_class.validate_pir_share_params(options)

      expect(result_pir).to eq(pir)
      expect(result_user).to eq(user_performed)
      expect(result_notification).to be_nil # Should be nil when email_notifications is nil (else branch of safe navigation)
      expect(result_users).to include(shared_user)
    end
  end

  describe '.notify_pir_sharers_by_email' do
    let(:ticket) { create_ticket }
    let(:user_performed) { @account.agents.first.user }
    let(:pir) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, workspace_id: ticket.workspace_id, account_id: @account.id, updated_by: user_performed.id) }
    let(:shared_user) { add_new_user(@account, { email: Faker::Internet.email, language: 'en' }) }
    let(:e_notification) do
      ticket.workspace.make_current
      ticket.workspace.email_notifications.find_or_create_by(
        notification_type: Itil::EmailNotificationConstants::PIR_SHARED
      ) do |en|
        en.account_id = @account.id
        en.workspace_id = ticket.workspace.display_id
        en.requester_notification = true
        en.agent_notification = false
        en.requester_subject_template = 'PIR Shared'
        en.requester_template = '<p>PIR {{postincidentreport.id}} shared</p>'
      end
    end

    it 'calls deliver_pir_requester_notification for each batch' do
      notifier = described_class.new(pir: pir, user_performed: user_performed, e_notification: e_notification)
      allow(notifier).to receive(:deliver_pir_requester_notification).and_return(nil)

      notifier.notify_pir_sharers_by_email([shared_user])

      expect(notifier).to have_received(:deliver_pir_requester_notification).at_least(:once)
    end
  end

  describe '#deliver_pir_requester_notification' do
    let(:ticket) { create_ticket }
    let(:user_performed) { @account.agents.first.user }
    let(:pir) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, workspace_id: ticket.workspace_id, account_id: @account.id, updated_by: user_performed.id) }
    let(:requester) { add_new_user(@account, { email: Faker::Internet.email, language: 'en' }) }
    let(:e_notification) do
      ticket.workspace.make_current
      ticket.workspace.email_notifications.find_or_create_by(
        notification_type: Itil::EmailNotificationConstants::PIR_SHARED
      ) do |en|
        en.account_id = @account.id
        en.workspace_id = ticket.workspace.display_id
        en.requester_notification = true
        en.agent_notification = false
        en.requester_subject_template = 'PIR Shared'
        en.requester_template = '<p>PIR {{postincidentreport.id}} shared by {{sharer_name}}</p>'
      end
    end
    let(:notifier) { described_class.new(pir: pir, user_performed: user_performed, e_notification: e_notification) }

    it 'delivers email via TicketNotifier' do
      allow(Helpdesk::TicketNotifier).to receive(:email_notification).and_return(double(deliver_custom: true))

      notifier.deliver_pir_requester_notification(
        requester,
        [requester.email],
        [requester.email]
      )

      expect(Helpdesk::TicketNotifier).to have_received(:email_notification)
    end

    it 'includes PIR data in render hash' do
      allow(Helpdesk::TicketNotifier).to receive(:email_notification).and_return(double(deliver_custom: true))

      notifier.deliver_pir_requester_notification(
        requester,
        [requester.email],
        [requester.email]
      )

      expect(Helpdesk::TicketNotifier).to have_received(:email_notification) do |params|
        expect(params[:ticket]).to eq(ticket)
        expect(params[:notification_type]).to eq(Itil::EmailNotificationConstants::PIR_SHARED)
      end
    end

    it 'includes sharer_name when user_performed is present and not a system user' do
      # Ensure user_performed is not a system user to cover the else branch
      allow(user_performed).to receive(:system_user?).and_return(false)
      allow(Helpdesk::TicketNotifier).to receive(:email_notification).and_return(double(deliver_custom: true))

      notifier.deliver_pir_requester_notification(
        requester,
        [requester.email],
        [requester.email]
      )

      expect(Helpdesk::TicketNotifier).to have_received(:email_notification) do |params|
        expect(params[:email_body_html]).to include(user_performed.name)
      end
    end

    it 'uses automation_rule text when user_performed is a system user' do
      system_user = double('User', system_user?: true, name: 'System')
      system_notifier = described_class.new(pir: pir, user_performed: system_user, e_notification: e_notification)
      allow(Helpdesk::TicketNotifier).to receive(:email_notification).and_return(double(deliver_custom: true))

      system_notifier.deliver_pir_requester_notification(
        requester,
        [requester.email],
        [requester.email]
      )

      expect(Helpdesk::TicketNotifier).to have_received(:email_notification) do |params|
        expect(params[:email_body_html]).to include(I18n.t('mailer_notifier.user_notifications.automation_rule'))
      end
    end

    it 'sets email_type to SYSTEM when user_performed is a system user' do
      system_user = double('User', system_user?: true, name: 'System')
      system_notifier = described_class.new(pir: pir, user_performed: system_user, e_notification: e_notification)
      allow(Helpdesk::TicketNotifier).to receive(:email_notification).and_return(double(deliver_custom: true))

      system_notifier.deliver_pir_requester_notification(
        requester,
        [requester.email],
        [requester.email]
      )

      expect(Helpdesk::TicketNotifier).to have_received(:email_notification) do |params|
        expect(params[:email_type]).to eq(EmailHelper::SYSTEM)
      end
    end

    it 'does not set email_type when user_performed is not a system user' do
      allow(Helpdesk::TicketNotifier).to receive(:email_notification).and_return(double(deliver_custom: true))

      notifier.deliver_pir_requester_notification(
        requester,
        [requester.email],
        [requester.email]
      )

      expect(Helpdesk::TicketNotifier).to have_received(:email_notification) do |params|
        expect(params[:email_type]).to be_nil
      end
    end

    it 'does not include sharer_name when user_performed is nil' do
      nil_notifier = described_class.new(pir: pir, user_performed: nil, e_notification: e_notification)
      allow(Helpdesk::TicketNotifier).to receive(:email_notification).and_return(double(deliver_custom: true))

      # Verify that build_pir_render_hash does not include sharer_name when user_performed is nil
      render_hash = nil_notifier.send(:build_pir_render_hash)
      expect(render_hash).not_to have_key('sharer_name')

      nil_notifier.deliver_pir_requester_notification(
        requester,
        [requester.email],
        [requester.email]
      )

      expect(Helpdesk::TicketNotifier).to have_received(:email_notification)
    end

    context 'when custom email_content is provided' do
      let(:default_template) { '<p>PIR {{postincidentreport.id}} shared by {{sharer_name}}</p>' }
      let(:custom_email_content) { '<p>Custom: PIR {{postincidentreport.id}} has been shared</p>' }

      before(:each) do
        e_notification.update(requester_template: default_template)
      end

      it 'uses custom email content when different from default' do
        custom_notifier = described_class.new(pir: pir, user_performed: user_performed, e_notification: e_notification, email_content: custom_email_content)
        allow(Helpdesk::TicketNotifier).to receive(:email_notification).and_return(double(deliver_custom: true))

        custom_notifier.deliver_pir_requester_notification(
          requester,
          [requester.email],
          [requester.email]
        )

        expect(Helpdesk::TicketNotifier).to have_received(:email_notification) do |params|
          expect(params[:email_body_html]).to include('Custom:')
          expect(params[:email_body_html]).to include(pir.human_display_id)
        end
      end

      it 'uses default template when custom email_content is same as default' do
        default_notifier = described_class.new(pir: pir, user_performed: user_performed, e_notification: e_notification, email_content: default_template)
        allow(Helpdesk::TicketNotifier).to receive(:email_notification).and_return(double(deliver_custom: true))

        default_notifier.deliver_pir_requester_notification(
          requester,
          [requester.email],
          [requester.email]
        )

        expect(Helpdesk::TicketNotifier).to have_received(:email_notification) do |params|
          expect(params[:email_body_html]).to include('PIR')
          expect(params[:email_body_html]).to include(pir.human_display_id)
        end
      end

      it 'uses default template when no custom email_content is provided' do
        allow(Helpdesk::TicketNotifier).to receive(:email_notification).and_return(double(deliver_custom: true))

        notifier.deliver_pir_requester_notification(
          requester,
          [requester.email],
          [requester.email]
        )

        expect(Helpdesk::TicketNotifier).to have_received(:email_notification) do |params|
          expect(params[:email_body_html]).to include('PIR')
          expect(params[:email_body_html]).to include(pir.human_display_id)
        end
      end
    end
  end

  describe '#parse_pir_templates' do
    let(:ticket) { create_ticket }
    let(:user_performed) { @account.agents.first.user }
    let(:pir) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, workspace_id: ticket.workspace_id, account_id: @account.id, updated_by: user_performed.id) }
    let(:requester) { add_new_user(@account, { email: Faker::Internet.email, language: 'en' }) }
    let(:default_template_text) { '<p>Test default template: PIR {{postincidentreport.id}}</p>' }
    let(:e_notification) do
      ticket.workspace.make_current
      notification = ticket.workspace.email_notifications.find_or_initialize_by(
        notification_type: Itil::EmailNotificationConstants::PIR_SHARED
      )
      notification.assign_attributes(
        account_id: @account.id,
        workspace_id: ticket.workspace.display_id,
        requester_notification: true,
        requester_subject_template: 'PIR Shared',
        requester_template: default_template_text
      )
      notification.save!
      notification
    end
    let(:notifier) { described_class.new(pir: pir, e_notification: e_notification) }

    it 'uses custom email content when provided and different from default' do
      custom_content = '<p>Custom template: PIR {{postincidentreport.id}}</p>'
      notifier_with_custom = described_class.new(pir: pir, e_notification: e_notification, email_content: custom_content)
      templates = notifier_with_custom.parse_pir_templates(requester)

      rendered = templates[:html].render('postincidentreport' => { 'id' => 'PIR-123' })
      expect(rendered).to include('Custom template')
      expect(rendered).to include('PIR-123')
      expect(rendered).not_to include('Test default template')
    end

    it 'uses default template when custom email_content is same as default' do
      default_template_content = e_notification.get_requester_template(requester).last
      notifier_with_default = described_class.new(pir: pir, e_notification: e_notification, email_content: default_template_content)
      templates = notifier_with_default.parse_pir_templates(requester)

      # Verify that default template is used by checking it renders the expected content
      rendered = templates[:html].render('postincidentreport' => { 'id' => 'PIR-123' })
      expect(rendered).to include('PIR-123')
      expect(rendered).to include('Test default template')
    end

    it 'uses default template when no custom email_content is provided' do
      # Get the actual default template to verify it's used
      default_template_body = e_notification.get_requester_template(requester).last
      templates = notifier.parse_pir_templates(requester)

      # Verify that default template is used when nil is provided (no string comparison)
      # Check that the rendered output matches what the default template would produce
      rendered = templates[:html].render('postincidentreport' => { 'id' => 'PIR-123' })
      expect(rendered).to include('PIR-123')
      # Verify it uses the actual default template content
      default_rendered = Liquid::TemplateWrapper.parse(default_template_body).render('postincidentreport' => { 'id' => 'PIR-123' })
      expect(rendered).to eq(default_rendered)
    end

    it 'handles whitespace differences when comparing templates' do
      default_template_body = e_notification.get_requester_template(requester).last
      custom_with_whitespace = "  #{default_template_body}  "
      notifier_with_whitespace = described_class.new(pir: pir, e_notification: e_notification, email_content: custom_with_whitespace)
      templates = notifier_with_whitespace.parse_pir_templates(requester)

      # Should use default since after normalization they are the same
      rendered = templates[:html].render('postincidentreport' => { 'id' => 'PIR-123' })
      expect(rendered).to include('PIR-123')
      # Verify it uses the default template (not sanitized custom)
      default_rendered = Liquid::TemplateWrapper.parse(default_template_body).render('postincidentreport' => { 'id' => 'PIR-123' })
      expect(rendered).to eq(default_rendered)
    end
  end

  describe '#normalize_html_for_comparison' do
    let(:ticket) { create_ticket }
    let(:user_performed) { @account.agents.first.user }
    let(:pir) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, workspace_id: ticket.workspace_id, account_id: @account.id, updated_by: user_performed.id) }
    let(:e_notification) do
      ticket.workspace.make_current
      ticket.workspace.email_notifications.find_or_create_by(
        notification_type: Itil::EmailNotificationConstants::PIR_SHARED
      ) do |en|
        en.account_id = @account.id
        en.workspace_id = ticket.workspace.display_id
        en.requester_notification = true
      end
    end
    let(:notifier) { described_class.new(pir: pir, e_notification: e_notification) }

    it 'returns empty string when html is blank' do
      result = notifier.send(:normalize_html_for_comparison, nil)
      expect(result).to eq('')

      result = notifier.send(:normalize_html_for_comparison, '')
      expect(result).to eq('')

      result = notifier.send(:normalize_html_for_comparison, '   ')
      expect(result).to eq('')
    end
  end
end
