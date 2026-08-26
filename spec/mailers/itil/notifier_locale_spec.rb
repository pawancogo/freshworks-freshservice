# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::Notifier, type: :mailer do
  include Itil::ChangeHelper
  include UsersHelper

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

  describe '.get_user_template locale wrapping' do
    let(:account) do
      instance_double(Account,
                      portal_name: 'Desk',
                      language: 'de',
                      features_included?: false)
    end
    let(:mod) do
      m = instance_double(Itil::Change, account: account, class: Itil::Change)
      allow(m).to receive(:is_a?).with(Helpdesk::Ticket).and_return(false)
      allow(m).to receive(:is_a?).with(Itil::ItTask).and_return(false)
      allow(m).to receive(:is_a?).with(Journey).and_return(false)
      m
    end
    let(:email_body) { { 'change' => mod, 'service_desk_name' => 'Desk' } }
    let(:parsed_template) { instance_double(Liquid::TemplateWrapper) }
    let(:mail_message) { double('mail_message', deliver_custom: true) }
    # get_user_template asks Account.current for multi-portal ITSM; nil would raise in production code.
    let(:account_current_for_templates) do
      instance_double(Account, multiple_portals_itsm_enabled?: false)
    end

    before do
      allow(Itil::Notifier).to receive(:with_liquid_escape).and_yield
      allow(Liquid::TemplateWrapper).to receive(:parse).and_return(parsed_template)
      allow(parsed_template).to receive(:render).and_return('rendered')
      allow(Itil::Notifier).to receive(:email_notification).and_return(mail_message)
      allow(Account).to receive(:current).and_return(account_current_for_templates)
    end

    context 'when dynamic_content is off (else branch)' do
      before do
        allow(account).to receive(:features_included?).with(:dynamic_content).and_return(false)
      end

      it 'runs Liquid render inside I18n.with_locale using the requester language' do
        requester = instance_double(User, email: 'r@example.com', language: 'de')
        e_notification = instance_double(EmailNotification)
        allow(e_notification).to receive(:get_requester_template).with(requester).and_return(%w[subj body])

        expect(I18n).to receive(:with_locale).with('de').and_call_original

        Itil::Notifier.send(
          :get_user_template,
          mod,
          e_notification,
          [requester],
          email_body,
          [],
          true,
          [],
          'requester'
        )
      end

      it 'passes nil template_user into get_agent_template when user_obj is false' do
        e_notification = instance_double(EmailNotification)
        allow(e_notification).to receive(:get_agent_template).with(nil).and_return(%w[subj body])

        expect(I18n).to receive(:with_locale).with('de').and_call_original

        Itil::Notifier.send(
          :get_user_template,
          mod,
          e_notification,
          ['agent@example.com'],
          email_body,
          [],
          false,
          [],
          'agent'
        )
      end

      it 'uses account language for liquid_locale when requester language is blank' do
        requester = instance_double(User, email: 'r@example.com')
        allow(requester).to receive(:language).and_return('')
        allow(account).to receive(:language).and_return('fr')

        e_notification = instance_double(EmailNotification)
        allow(e_notification).to receive(:get_requester_template).with(requester).and_return(%w[subj body])

        expect(I18n).to receive(:with_locale).with('fr').and_call_original

        Itil::Notifier.send(
          :get_user_template,
          mod,
          e_notification,
          [requester],
          email_body,
          [],
          true,
          [],
          'requester'
        )
      end

      it 'uses I18n.default_locale when template_user is nil and account language is blank' do
        allow(account).to receive(:language).and_return(nil)
        e_notification = instance_double(EmailNotification)
        allow(e_notification).to receive(:get_agent_template).with(nil).and_return(%w[subj body])

        default_locale = I18n.default_locale
        expect(I18n).to receive(:with_locale).with(satisfy { |loc|
          loc == default_locale || loc.to_s == default_locale.to_s
        }).and_call_original

        Itil::Notifier.send(
          :get_user_template,
          mod,
          e_notification,
          ['agent@example.com'],
          email_body,
          [],
          false,
          [],
          'agent'
        )
      end

      it 'uses I18n.default_locale when template_user is present but language is nil and account language is blank' do
        requester = instance_double(User, email: 'r@example.com', language: nil)
        allow(account).to receive(:language).and_return('')

        e_notification = instance_double(EmailNotification)
        allow(e_notification).to receive(:get_requester_template).with(requester).and_return(%w[subj body])

        default_locale = I18n.default_locale
        expect(I18n).to receive(:with_locale).with(satisfy { |loc|
          loc == default_locale || loc.to_s == default_locale.to_s
        }).and_call_original

        Itil::Notifier.send(
          :get_user_template,
          mod,
          e_notification,
          [requester],
          email_body,
          [],
          true,
          [],
          'requester'
        )
      end
    end

    context 'when dynamic_content is on' do
      before do
        allow(account).to receive(:features_included?).with(:dynamic_content).and_return(true)
      end

      it 'runs Liquid render inside I18n.with_locale for each language group' do
        requester = instance_double(User, email: 'r@example.com', language: 'de')
        e_notification = instance_double(EmailNotification)
        allow(e_notification).to receive(:get_requester_template).with(requester).and_return(%w[subj body])

        expect(I18n).to receive(:with_locale).with('de').and_call_original

        Itil::Notifier.send(
          :get_user_template,
          mod,
          e_notification,
          [requester],
          email_body,
          [],
          true,
          [],
          'requester'
        )
      end
    end
  end

  context 'if module is Itil::Change' do
    describe '.notify_module_creation' do
      let(:change_created_notification_setup) do
        lambda do |change|
          e_notification = change.workspace.email_notifications.find_by!(notification_type: EmailNotification::CHANGE_CREATED)
          e_notification.update!(
            requester_notification: true,
            agent_notification: false,
            requester_subject_template: 'Change {{change.id}}',
            requester_template: 'Status: {{ change.status }}'
          )
          e_notification
        end
      end

      before do
        allow_any_instance_of(Itil::Change).to receive(:status_name) do
          I18n.t('itil.change.status.open')
        end
      end

      it 'renders Liquid using I18n-backed fields in the requester locale when dynamic_content is off' do
        requester = add_new_user(@account, language: 'de')
        change = create_change(requester_id: requester.id)
        change_created_notification_setup.call(change)
        allow(change.account).to receive(:features_included?).and_wrap_original do |orig, *args|
          (args.first == :dynamic_content) ? false : orig.call(*args)
        end
        allow(change.account).to receive(:change_fields_rename?).and_return(false)

        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:notify_module_creation, EmailNotification::CHANGE_CREATED, change)
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.all_parts[0].body.raw_source).to include('Offen')
      end

      it 'renders Liquid in the requester locale when dynamic_content is on (grouped templates path)' do
        requester = add_new_user(@account, language: 'de')
        change = create_change(requester_id: requester.id)
        change_created_notification_setup.call(change)
        allow(change.account).to receive(:features_included?).and_wrap_original do |orig, *args|
          (args.first == :dynamic_content) ? true : orig.call(*args)
        end
        allow(change.account).to receive(:change_fields_rename?).and_return(false)

        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:notify_module_creation, EmailNotification::CHANGE_CREATED, change)
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.all_parts[0].body.raw_source).to include('Offen')
      end

      it 'uses account language for Liquid when requester language is nil (liquid_locale fallback)' do
        requester = add_new_user(@account, language: 'de')
        requester.update_column(:language, nil)
        change = create_change(requester_id: requester.id)
        change_created_notification_setup.call(change)
        allow(change.account).to receive(:features_included?).and_wrap_original do |orig, *args|
          (args.first == :dynamic_content) ? true : orig.call(*args)
        end
        allow(change.account).to receive(:change_fields_rename?).and_return(false)
        allow(change.account).to receive(:language).and_return('de')

        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:notify_module_creation, EmailNotification::CHANGE_CREATED, change)
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.all_parts[0].body.raw_source).to include('Offen')
      end
    end
  end

  describe '.with_mail_locale' do
    it 'assigns mailing_locale from user language and passes it to I18n.with_locale' do
      user = instance_double(User, language: 'de')

      expect(I18n).to receive(:with_locale).with('de').and_call_original

      described_class.with_mail_locale(user) do
        expect(I18n.locale).to eq(:de)
      end
    end

    it 'skips blank user language and uses portal language' do
      user = instance_double(User, language: '')
      allow(Portal).to receive(:current).and_return(instance_double(Portal, language: 'fr'))
      allow(Account).to receive(:current).and_return(instance_double(Account, language: 'es'))

      expect(I18n).to receive(:with_locale).with('fr').and_call_original

      described_class.with_mail_locale(user) do
        expect(I18n.locale).to eq(:fr)
      end
    end

    it 'uses portal language when user is omitted' do
      allow(Portal).to receive(:current).and_return(instance_double(Portal, language: 'fr'))
      allow(Account).to receive(:current).and_return(nil)

      expect(I18n).to receive(:with_locale).with('fr').and_call_original

      described_class.with_mail_locale do
        expect(I18n.locale).to eq(:fr)
      end
    end

    it 'uses account language when user and portal locale are absent' do
      allow(Portal).to receive(:current).and_return(nil)
      allow(Account).to receive(:current).and_return(instance_double(Account, language: 'es'))

      expect(I18n).to receive(:with_locale).with('es').and_call_original

      described_class.with_mail_locale do
        expect(I18n.locale).to eq(:es)
      end
    end

    it 'uses account language when portal language is blank' do
      allow(Portal).to receive(:current).and_return(instance_double(Portal, language: ''))
      allow(Account).to receive(:current).and_return(instance_double(Account, language: 'es'))

      expect(I18n).to receive(:with_locale).with('es').and_call_original

      described_class.with_mail_locale do
        expect(I18n.locale).to eq(:es)
      end
    end

    it 'uses I18n.default_locale when no locale source is available' do
      allow(Portal).to receive(:current).and_return(nil)
      allow(Account).to receive(:current).and_return(nil)

      expect(I18n).to receive(:with_locale).with(I18n.default_locale).and_call_original

      described_class.with_mail_locale do
        expect(I18n.locale).to eq(I18n.default_locale)
      end
    end

    it 'resolves locale from a real user record when deliver_change_cc_notification runs' do
      user = add_agent(@account, language: 'de')
      change = create_change
      e_notification = instance_double(Itil::EmailNotification)
      allow(e_notification).to receive(:get_requester_template).with(user).and_return(%w[Subject Body])
      allow(described_class).to receive(:email_notification).and_return(double(deliver_custom: true))

      expect(I18n).to receive(:with_locale).with('de').and_call_original

      described_class.send(
        :deliver_change_cc_notification,
        e_notification,
        change,
        [user.email],
        [user.email],
        user
      )
    end

    it 'resolves portal locale when deliver_change_cc_notification has no user' do
      portal = @account.main_portal
      portal_language = portal.language.presence || @account.language.presence || I18n.default_locale
      change = create_change
      e_notification = instance_double(Itil::EmailNotification)
      allow(e_notification).to receive(:get_requester_template).with(nil).and_return(%w[Subject Body])
      allow(described_class).to receive(:email_notification).and_return(double(deliver_custom: true))

      expect(I18n).to receive(:with_locale).with(portal_language).and_call_original

      described_class.send(
        :deliver_change_cc_notification,
        e_notification,
        change,
        ['external-cc@example.com'],
        ['external-cc@example.com']
      )
    end
  end
end
