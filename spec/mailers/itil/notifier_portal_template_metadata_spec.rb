# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::Notifier, type: :mailer do
  include Itil::ChangeHelper
  include Itil::ItilModuleHelper
  include TicketHelper

  before(:each) do
    @mock_smtp = MockSMTP.new
    allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
    @account.main_portal&.make_current
    Workspace.primary_workspace&.make_current unless Workspace.current
  end

  after(:each) do
    @mock_smtp.clear_mails
    Portal.reset_current
  end

  describe '.notify_cc_when_added_to_change template_metadata' do
    let(:requester) { add_agent(@account, language: 'nl') }
    let(:change) { create_change(requester_id: requester.id) }

    before do
      allow_any_instance_of(EmailNotification).to receive(:requester_notification?).and_return(true)
      allow(described_class).to receive(:email_notification).and_return(double(deliver_custom: true))
    end

    it 'fetches requester placeholder metadata when multiple_portals_itsm_enabled? is true' do
      allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)

      expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
        'resolve_template_metadata',
        nil,
        hash_including(
          resolution_type: :requester,
          requester: change.requester,
          workspace: change.workspace
        )
      ).and_return({})

      described_class.notify_cc_when_added_to_change(change, ['cc@example.com'])
    end

    it 'uses empty template metadata when Account.current is nil' do
      the_change = change # force AR creation before Account.current is stubbed to nil
      # get_notification calls mod.workspace which resolves via Account.current internally;
      # stub it so the workspace lookup is bypassed before Account.current becomes nil.
      e_notif = double('EmailNotification',
                       requester_notification?: true,
                       get_requester_template: %w[Subject Body])
      allow(described_class).to receive(:get_notification).and_return(e_notif)
      allow(Account).to receive(:current).and_return(nil)

      expect(WorkspaceStrategies::Helpers::PlaceholderMethods).not_to receive(:fetch).with(
        'resolve_template_metadata', anything, anything
      )

      described_class.notify_cc_when_added_to_change(the_change, ['cc@example.com'])
    end

    it 'uses empty template metadata when multiple_portals_itsm_enabled? is false' do
      allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)

      expect(WorkspaceStrategies::Helpers::PlaceholderMethods).not_to receive(:fetch).with(
        'resolve_template_metadata', anything, anything
      )

      described_class.notify_cc_when_added_to_change(change, ['cc@example.com'])
    end

    it 'uses empty template metadata when multiple_portals_itsm_enabled? is true but requester is nil' do
      allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow(change).to receive(:requester).and_return(nil)

      expect(WorkspaceStrategies::Helpers::PlaceholderMethods).not_to receive(:fetch).with(
        'resolve_template_metadata', anything, hash_including(resolution_type: :requester)
      )

      described_class.notify_cc_when_added_to_change(change, ['cc@example.com'])
    end
  end

  describe 'trigger_email_itil_comment non_user template_metadata' do
    let(:requester) { add_agent(@account, language: 'nl') }
    let(:change) { create_change(requester_id: requester.id) }
    let(:note) { create_itil_note(notable_id: change.id, notable_type: 'Itil::Change', body: 'Test Note') }
    let(:requester_template) { Faker::Lorem.sentence(word_count: 3) }
    let(:agent_template) { Faker::Lorem.sentence(word_count: 3) }
    let(:e_notification) do
      notification_type = Itil::EmailNotification.const_get('NOTE_ADDED_NOTIFICATION_FOR_CHANGES')
      notification = Workspace.current.email_notifications.find_or_initialize_by(notification_type: notification_type)
      notification.requester_template = requester_template
      notification.agent_template = agent_template
      notification.save(validate: false)
      notification
    end

    before do
      allow_any_instance_of(EmailNotification).to receive(:requester_notification?).and_return(true)
      allow_any_instance_of(User).to receive(:helpdesk_agent).and_return(false)
    end

    it 'fetches non_user placeholder metadata for non-db recipients when multiple_portals_itsm_enabled? is true' do
      allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(true)

      expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
        'resolve_template_metadata',
        nil,
        hash_including(
          resolution_type: :non_user,
          requester: change.requester,
          workspace: change.workspace
        )
      ).and_return({})

      described_class.notify_itil_comment(e_notification, change, note, { notify_emails: [Faker::Internet.email] })
    end

    it 'uses empty template metadata for non-db recipients when multiple_portals_itsm_enabled? is false' do
      allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(false)

      expect(WorkspaceStrategies::Helpers::PlaceholderMethods).not_to receive(:fetch).with(
        'resolve_template_metadata', nil, hash_including(resolution_type: :non_user)
      )

      described_class.notify_itil_comment(e_notification, change, note, { notify_emails: [Faker::Internet.email] })
    end
  end
end
