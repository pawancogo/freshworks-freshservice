# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('spec/support/observer_doer_thread_spec_helper')

RSpec.describe Itil::Notifier, type: :mailer do
  include ObserverDoerThreadSpecHelper
  include SolutionsHelper
  include Itil::ChangeHelper
  include Itil::ApprovalHelper
  include UsersHelper
  include Catalog::ApiItemsTestHelper
  include Itil::ItilModuleHelper
  include Itil::ApprovalsMicroserviceHelper
  include ApiV2Helper
  include Itil::ProblemHelper
  include Catalog::ItemHelper
  include AttachmentHelper
  include Itil::AnnouncementHelper
  include(GroupsTestHelper)
  include TicketHelper
  include Itil::ItilModuleHelper

  setup :activate_authlogic

  before(:each) do
    @mock_smtp = MockSMTP.new
    allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
    @account.main_portal&.make_current
  end

  after(:each) do
    @mock_smtp.clear_mails
    Portal.reset_current
  end

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:can_populate_configuration?).and_return(true)
  end
  let(:approvable) { create_change }

  describe '#notifiy_itil_comment' do
    before(:each) do
      @requester = add_agent(@account, language: 'nl')
      @agent = add_agent(@account, language: 'nl')
      @change = create_change(requester_id: @requester.id, owner_id: @agent.id )
      @note = create_itil_note(notable_id: @change.id, notable_type: 'Itil::Change', body: 'Test Note')
      @requester_template = Faker::Lorem.sentence(word_count: 3)
      @agent_template = Faker::Lorem.sentence(word_count: 3)
      notification_type = Itil::EmailNotification.const_get('NOTE_ADDED_NOTIFICATION_FOR_CHANGES')
      @e_notification = Workspace.current.email_notifications.find_by(notification_type: notification_type)
      @e_notification.requester_template = @requester_template
      @e_notification.agent_template = @agent_template
      @e_notification.save
    end
    # Covers trigger_email_itil_comment paths at notifier.rb:1144–1165
    context 'trigger_email_itil_comment branch coverage' do
      let(:mailer) { described_class.new }

      before do
        allow_any_instance_of(EmailNotification).to receive(:requester_notification?).and_return(true)
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
      end

      it 'merges get_final_approval into render_hash when agent template is a String mentioning approval' do
        change = create_change(requester_id: @requester.id, owner_id: @agent.id)
        final_approval = create_approval(approvable: change, member_id: @agent.id, level_id: 1)
        liquid_subject = instance_double('LiquidSubject', render: 'Subject', html_safe: 'Subject')
        render_hashes = []
        approval_template = +'Approval by {{approval.member.name}}'
        approval_template.define_singleton_method(:render) do |render_hash, **_kwargs|
          render_hashes << render_hash
          'Body with approval placeholder'
        end
        allow(described_class).to receive(:get_template).and_return([liquid_subject, approval_template])
        expect(change).to receive(:get_final_approval).and_return(final_approval)

        message = mailer.trigger_email_itil_comment(
          @e_notification, change, @note, @agent.email, @agent.email, {}, @agent
        )

        expect(message).to be_a(Mail::Message)
        expect(render_hashes.last['approval']).to eq(final_approval)
      end

      it 'calls update_text when private_inline feature is enabled' do
        @account.add_feature(:private_inline)
        expect(mailer).to receive(:update_text).and_call_original

        mailer.trigger_email_itil_comment(
          @e_notification, @change, @note, @agent.email, @agent.email, {}, @agent
        )
      ensure
        @account.remove_feature(:private_inline)
      end

      it 'includes itil note attachments on the comment email' do
        @note.attachments.build(
          content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
          description: Faker::Lorem.characters(number: 10),
          account_id: @account.id
        )
        @note.save!
        @note.reload
        attachment_name = @note.attachments.first.content_file_name
        allow(Paperclip.io_adapters).to receive(:for).and_return(double(read: 'attachment-bytes'))

        message = mailer.trigger_email_itil_comment(
          @e_notification, @change, @note, @agent.email, @agent.email, {}, @agent
        )

        expect(Paperclip.io_adapters).to have_received(:for).at_least(:once)
        expect(message.attachments).not_to be_empty
        expect(message.attachments.map(&:filename)).to include(attachment_name)
      end

      it 'sets smtp_envelope_to when dynamic_content feature is enabled' do
        recipients = 'envelope-recipient@example.com'
        change_account = @change.account
        allow(change_account).to receive(:features_included?).and_call_original
        allow(change_account).to receive(:features_included?).with(:dynamic_content).and_return(true)

        message = mailer.trigger_email_itil_comment(
          @e_notification, @change, @note, @agent.email, recipients, {}, @agent
        )
        expect(message.smtp_envelope_to).to eq([recipients])
      end
    end

    context '#trigger_email_itil_comment ticket paths' do
      let(:mailer) { described_class.new }

      it 'covers ticket-specific headers, render hash, attachments and smtp_envelope_to' do
        requester = add_agent(@account, language: 'en')
        agent = add_agent(@account, language: 'en')
        ticket = create_ticket(requester_id: requester.id, responder_id: agent.id, workspace_id: Workspace.primary_workspace_display_id)
        allow_any_instance_of(Itil::Note).to receive(:send_notification).and_return(true)
        note = create_itil_note(notable_id: ticket.id, notable_type: 'Helpdesk::Ticket', body: 'Ticket note body')
        note.attachments.build(
          content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
          description: Faker::Lorem.characters(number: 10),
          account_id: @account.id
        )
        note.save!
        note.reload

        e_notification = instance_double(Itil::EmailNotification, notification_type: EmailNotification::REPLIED_BY_REQUESTER)
        liquid_subject = instance_double('LiquidSubject')
        allow(liquid_subject).to receive(:render).and_return('Ticket Subject')
        approval_template = +'approval content {{approval}}'
        captured_render_hash = nil
        approval_template.define_singleton_method(:render) do |render_hash, **_template_metadata|
          captured_render_hash = render_hash
          'Rendered approval body'
        end

        allow(mailer).to receive(:return_template).and_return(:get_template)
        allow(described_class).to receive(:get_template).and_return([liquid_subject, approval_template])
        allow(mailer).to receive(:configure_email_config).and_return(ticket.friendly_reply_email)
        allow(mailer).to receive(:get_notification_type_text).and_return(nil)
        expect(mailer).to receive(:make_header).with('Comment notification', ticket.account.id, described_class::TRANSACTION, ticket.display_id, note.id).and_return({})
        allow(Paperclip.io_adapters).to receive(:for).and_return(double(read: 'attachment-bytes'))
        allow(ticket.account).to receive(:features_included?).and_call_original
        allow(ticket.account).to receive(:features_included?).with(:dynamic_content).and_return(true)

        final_approval = double('final_approval')
        expect(ticket).to receive(:get_final_approval).and_return(final_approval)

        message = mailer.trigger_email_itil_comment(
          e_notification,
          ticket,
          note,
          requester.email,
          'smtp-envelope@example.com',
          { skip_wf_agent_comment_email_failure: true, current_user_name: agent.name },
          agent
        )

        expect(message).to be_a(Mail::Message)
        expect(message.smtp_envelope_to).to eq(['smtp-envelope@example.com'])
        expect(captured_render_hash['approval']).to eq(final_approval)
        expect(message.attachments).not_to be_empty
      end
    end
  end

  describe '.notify_cc_when_added_to_change' do
    it 'returns early when to_emails is blank' do
      change = create_change
      e_notification = instance_double(Itil::EmailNotification, requester_notification?: true)

      allow(described_class).to receive(:get_notification).with(
        change,
        Itil::EmailNotification::CC_EMAIL_ADDED_TO_CHANGE
      ).and_return(e_notification)
      allow(described_class).to receive(:get_recipients).with(change, []).and_return([[], [], []])
      expect(described_class).not_to receive(:email_notification)

      expect(described_class.notify_cc_when_added_to_change(change, [])).to be_nil
    end

    it 'returns before batching when get_recipients yields blank to_emails' do
      change = create_change
      recipients = ['cc@example.com']
      e_notification = instance_double(Itil::EmailNotification, requester_notification?: true)

      allow(described_class).to receive(:get_notification).with(
        change,
        Itil::EmailNotification::CC_EMAIL_ADDED_TO_CHANGE
      ).and_return(e_notification)
      allow(described_class).to receive(:get_recipients).with(change, recipients).and_return([[], [], []])

      expect(described_class).not_to receive(:deliver_change_cc_notification)
      expect(EmailHelper).not_to receive(:batch_emails)
      expect(described_class).not_to receive(:email_notification)

      expect(described_class.notify_cc_when_added_to_change(change, recipients)).to be_nil
    end

    it 'batches db user emails and delivers change cc notification per language group' do
      requester = add_agent(@account, language: 'en')
      agent = add_agent(@account, language: 'de')
      change = create_change(requester_id: requester.id, owner_id: agent.id)
      recipients = [requester.email, agent.email]
      e_notification = instance_double(Itil::EmailNotification, requester_notification?: true)

      allow(described_class).to receive(:get_notification).with(
        change,
        Itil::EmailNotification::CC_EMAIL_ADDED_TO_CHANGE
      ).and_return(e_notification)
      allow(described_class).to receive(:get_recipients).with(change, recipients).and_return(
        [recipients, [requester, agent], []]
      )
      allow(described_class).to receive(:deliver_change_cc_notification)

      batch_calls = []
      allow(EmailHelper).to receive(:batch_emails) do |batch_recipients, &block|
        batch_calls << batch_recipients
        block.call(batch_recipients)
      end

      described_class.notify_cc_when_added_to_change(change, recipients)

      expect(batch_calls).to contain_exactly([requester.email], [agent.email])
      expect(described_class).to have_received(:deliver_change_cc_notification).with(
        e_notification,
        change,
        [requester.email],
        recipients,
        requester
      )
      expect(described_class).to have_received(:deliver_change_cc_notification).with(
        e_notification,
        change,
        [agent.email],
        recipients,
        agent
      )
    end

    it 'batches non-db cc emails and delivers change cc notification without a locale user' do
      change = create_change
      external_email = 'external-cc@example.com'
      recipients = [external_email]
      to_emails = [external_email]
      e_notification = instance_double(Itil::EmailNotification, requester_notification?: true)

      allow(described_class).to receive(:get_notification).with(
        change,
        Itil::EmailNotification::CC_EMAIL_ADDED_TO_CHANGE
      ).and_return(e_notification)
      allow(described_class).to receive(:get_recipients).with(change, recipients).and_return(
        [to_emails, [], [external_email]]
      )
      allow(described_class).to receive(:deliver_change_cc_notification)

      batch_calls = []
      allow(EmailHelper).to receive(:batch_emails) do |batch_recipients, &block|
        batch_calls << batch_recipients
        block.call(batch_recipients)
      end

      described_class.notify_cc_when_added_to_change(change, recipients)

      expect(batch_calls).to eq([[external_email]])
      expect(described_class).to have_received(:deliver_change_cc_notification).with(
        e_notification,
        change,
        [external_email],
        to_emails
      )
    end

    it 'renders requester template and sends cc notification inside locale wrapper' do
      requester = add_agent(@account, language: 'en')
      agent = add_agent(@account, language: 'en')
      change = create_change(requester_id: requester.id, owner_id: agent.id)
      recipients = [requester.email, agent.email]
      e_notification = instance_double(Itil::EmailNotification, requester_notification?: true)

      allow(e_notification).to receive(:get_requester_template).and_return(
        ['Change update {{change.display_id}}', 'Body {{subject}} - {{service_desk_name}}']
      )
      allow(described_class).to receive(:get_notification).with(
        change,
        Itil::EmailNotification::CC_EMAIL_ADDED_TO_CHANGE
      ).and_return(e_notification)
      allow(described_class).to receive(:get_recipients).with(change, recipients).and_return(
        [recipients, [requester, agent], []]
      )
      expect(described_class).to receive(:with_mail_locale).with(requester).and_yield

      delivery = instance_double(ActionMailer::MessageDelivery, deliver_custom: true)
      expect(described_class).to receive(:email_notification).with(
        hash_including(mod: change, recipients: recipients, smtp_envelope_to: recipients)
      ).and_return(delivery)

      expect(described_class.notify_cc_when_added_to_change(change, recipients)).to be_nil
    end

    it 'sends separate deliveries for db users and non-db cc emails when dynamic_content is enabled' do
      @account.add_feature(:dynamic_content)
      requester = add_agent(@account, language: 'en')
      agent = add_agent(@account, language: 'en')
      change = create_change(requester_id: requester.id, owner_id: agent.id)
      external_email = 'external-cc@example.com'
      recipients = [requester.email, agent.email, external_email]
      e_notification = instance_double(Itil::EmailNotification, requester_notification?: true)

      allow(e_notification).to receive(:get_requester_template).and_return(
        ['Added to change {{change.display_id}}', 'Body {{subject}}']
      )
      allow(described_class).to receive(:get_notification).with(
        change,
        Itil::EmailNotification::CC_EMAIL_ADDED_TO_CHANGE
      ).and_return(e_notification)
      allow(described_class).to receive(:with_mail_locale).and_call_original

      delivery = instance_double(ActionMailer::MessageDelivery, deliver_custom: true)
      allow(described_class).to receive(:email_notification).and_return(delivery)

      described_class.notify_cc_when_added_to_change(change, recipients)

      expect(described_class).to have_received(:email_notification).twice
      expect(described_class).to have_received(:email_notification).with(
        hash_including(recipients: recipients, smtp_envelope_to: match_array([requester.email, agent.email]))
      )
      expect(described_class).to have_received(:email_notification).with(
        hash_including(recipients: recipients, smtp_envelope_to: [external_email])
      )
      expect(described_class).to have_received(:with_mail_locale).with(
        satisfy { |user| user.present? && [requester.id, agent.id].include?(user.id) }
      )
      expect(described_class).to have_received(:with_mail_locale).with(nil)
    ensure
      @account.remove_feature(:dynamic_content)
    end
  end

end
