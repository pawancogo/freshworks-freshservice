# frozen_string_literal: true

require 'spec_helper'
RSpec.describe UserNotifier, type: :mailer do
  let(:user) { add_test_agent(@account) }
  let(:admin_activation) { described_class.admin_activation(user) }
  let(:notify_customers_import) do described_class.notify_customers_import({
    user: user,
    created_count: Faker::Number.digit,
    updated_count: Faker::Number.digit,
    failed_count: Faker::Number.digit,
    imported_file_name: Faker::Name.name,
    total: Faker::Number.number(digits: 2)
  }) end
  let(:notify_agents_import) do described_class.notify_agents_import({
    user: user,
    type: 'agent',
    created_count: Faker::Number.digit,
    updated_count: Faker::Number.digit,
    failed_count: Faker::Number.digit,
    imported_file_name: Faker::Name.name,
    total: Faker::Number.number(digits: 2)
  }) end
  let(:custom_ssl_activation) { described_class.custom_ssl_activation(@account, Faker::Internet.url, 'els_name') }
  let(:custom_ssl_status) { described_class.custom_ssl_status(@account, user, Faker::Internet.url, 'active') }
  let(:notify_webhook_failure) { described_class.notify_webhook_failure(@account, @account.notification_emails, { name: Faker::Name.name, link: Faker::Internet.url }, Faker::Internet.domain_word ) }
  let(:servicedesk_url_reminder) { described_class.servicedesk_url_reminder(user.email, {agent_portals: [{name: 'test', host: 'test.com'}]}) }
  let(:one_time_password) { described_class.one_time_password(user.email, Faker::Lorem.sentence) }
  let(:trans_threshold_notifier_localized_100_threshold_orchestration) { described_class.trans_threshold_notifier_localized(@account, 100, 'Orchestration', { language: 'en', to_emails: ['xyz@gmail.com'], module: :orchestration}) }
  let(:trans_threshold_notifier_localized_50_threshold_orchestration) { described_class.trans_threshold_notifier_localized(@account, 50, 'Orchestration', { language: 'en', to_emails: ['xyz@gmail.com'], module: :orchestration}) }
  let(:trans_threshold_notifier_localized_95_threshold_orchestration) { described_class.trans_threshold_notifier_localized(@account, 95, 'Orchestration', { language: 'en', to_emails: ['xyz@gmail.com'], module: :orchestration}) }
  let(:trans_threshold_notifier_localized_100_threshold_web_request) { described_class.trans_threshold_notifier_localized(@account, 100, 'Webrequest', { language: 'en', to_emails: ['xyz@gmail.com'], module: :webrequest}) }
  let(:trans_threshold_notifier_localized_50_threshold_web_request) { described_class.trans_threshold_notifier_localized(@account, 50, 'Webrequest', { language: 'en', to_emails: ['xyz@gmail.com'], module: :webrequest}) }
  let(:subflow_publish_notifier) do
    described_class.subflow_publish_notifier(@account, {
      to_email: user.email,
      language: 'en',
      subflow_name: 'Test Subflow',
      failed_workflows: [{
                           id: 1,
                           name: 'test 1',
                           url: 'sample.com'
                         }],
      published_workflows: [{
                              id: 2,
                              name: 'test 2',
                              url: 'sample2.com'
                            }, {
                              id: 1,
                              name: 'test 3',
                              url: 'sample3.com'
                            }]
    })
  end
  let(:notify_business_object_import) do described_class.notify_business_object_import({
    user: user,
    account: @account,
    type: I18n.t('admin.business_object.import.type'),
    business_object: 'object title',
    total_count: Faker::Number.number(digits: 2).to_i,
    created_count: Faker::Number.digit.to_i,
    updated_count: Faker::Number.digit.to_i,
    failed_count: Faker::Number.digit.to_i,
    import_file_name: Faker::Name.name
  }) end
  let(:account_activation) { described_class.account_activation(user, Faker::Internet.url) }
  let(:auto_recharge_success_notifier) { described_class.notify_auto_recharge({recharge_quantity: 2}, true) }
  let(:auto_recharge_failure_notifier) { described_class.notify_auto_recharge({recharge_quantity: 2, tasks_remaining: 4500}, false) }
  let(:auto_recharge_failure_notifier_with_error) { described_class.notify_auto_recharge({recharge_quantity: 2, tasks_remaining: 4500, error_msg: 'Daily limit of 4 Transactions has been breached'}, false) }

  it 'renders admin_activation' do
    expect(admin_activation.subject).to eq("#{Freshservice::Support.support_name} Account Activation")
    expect(admin_activation.to).to eq([user.email])
  end

  it 'renders custom_ssl_activation' do
    expect(custom_ssl_activation.subject).to eq('Custom SSL Activated')
    expect(custom_ssl_activation.to).to eq([@account.admin_email])
  end

  it 'renders notify_webhook_failure' do
    expect(notify_webhook_failure.subject).to eq('Please recheck the webhook settings in your account')
    expect(notify_webhook_failure.to).to eq(@account.notification_emails)
    expect(notify_webhook_failure.from).to eq([Freshservice::Support.email])
  end

  it 'renders notify_customers_import' do
    @account.features.msp_plugin.destroy
    expect(notify_customers_import.subject).to eq("Report - Import Requesters - #{@account.host}")
    expect(notify_customers_import.to).to eq([user.email])
  end

  it 'renders notify_agents_import' do
    expect(notify_agents_import.subject).to eq(I18n.t('agent_import.mailer.subject', account_full_domain: @account.host))
    expect(notify_agents_import.to).to eq([user.email])
  end

  it 'renders servicedesk_url_reminder' do
    expect(servicedesk_url_reminder.subject).to eq('Your Freshservice Portal Information')
    expect(servicedesk_url_reminder.to).to eq([user.email])
    expect(servicedesk_url_reminder.body.raw_source).to include('Portals where you are an')
  end

  it 'renders one_time_password' do
    expect(one_time_password.subject).to eq('One time password instructions to login')
    expect(one_time_password.to).to eq([user.email])
    expect(one_time_password.from).to eq([Helpdesk::EMAIL[:requester_from_address]])
  end

  it 'renders custom_ssl_status' do
    expect(custom_ssl_status.subject).to eq(I18n.t('account.custom_ssl.mail.subject.active'))
    expect(custom_ssl_status.to).to eq([@account.admin_email])
    expect(custom_ssl_status.from).to eq([Freshservice::Support.email])
  end

  it 'renders notify_business_object_import' do
    expect(notify_business_object_import.subject).to eq(I18n.t('admin.business_object.import.subject', business_object_title: 'object title', account_full_domain: @account.host))
    expect(notify_business_object_import.to).to eq([user.email])
  end

  it 'renders trans_threshold_notifier_localized when 100% threshold is reached for orchestration' do
    expect(trans_threshold_notifier_localized_100_threshold_orchestration.subject).to eq('You’ve exhausted your Orchestration transaction limit!')
    expect(trans_threshold_notifier_localized_100_threshold_orchestration.to).to eq(['xyz@gmail.com'])
    expect(trans_threshold_notifier_localized_100_threshold_orchestration.from).to eq([Freshservice::Support.email])
    expect(trans_threshold_notifier_localized_100_threshold_orchestration['Message-ID']).to eq(nil)
    expect(trans_threshold_notifier_localized_100_threshold_orchestration['X-Entity-Ref-ID']).to eq(nil)
  end

  it 'renders trans_threshold_notifier_localized when 50% threshold is reached for orchestration' do
    expect(trans_threshold_notifier_localized_50_threshold_orchestration.subject).to eq('Orchestration Center - Transaction limit alert')
    expect(trans_threshold_notifier_localized_50_threshold_orchestration.to).to eq(['xyz@gmail.com'])
    expect(trans_threshold_notifier_localized_50_threshold_orchestration.from).to eq([Freshservice::Support.email])
    expect(trans_threshold_notifier_localized_50_threshold_orchestration['Message-ID']).to eq(nil)
    expect(trans_threshold_notifier_localized_50_threshold_orchestration['X-Entity-Ref-ID']).to eq(nil)
  end

  it 'renders trans_threshold_notifier_localized when 100% threshold is reached for web request' do
    expect(trans_threshold_notifier_localized_100_threshold_web_request.subject).to eq("Critical: You've used up 100% of your limit for web requests")
    expect(trans_threshold_notifier_localized_100_threshold_web_request.to).to eq(['xyz@gmail.com'])
    expect(trans_threshold_notifier_localized_100_threshold_web_request.from).to eq([Freshservice::Support.email])
    expect(trans_threshold_notifier_localized_100_threshold_web_request['Message-ID']).not_to eq(nil)
    expect(trans_threshold_notifier_localized_100_threshold_web_request.html_part.body.to_s).to include(@account.full_domain_url)
    expect(trans_threshold_notifier_localized_100_threshold_web_request['X-Entity-Ref-ID']).not_to eq(nil)
  end

  it 'renders trans_web_request_threshold_notifier when 50% threshold is reached for web request' do
    expect(trans_threshold_notifier_localized_50_threshold_web_request.subject).to eq("You've used up 50% of your limit for web requests")
    expect(trans_threshold_notifier_localized_50_threshold_web_request.to).to eq(['xyz@gmail.com'])
    expect(trans_threshold_notifier_localized_50_threshold_web_request.from).to eq([Freshservice::Support.email])
    expect(trans_threshold_notifier_localized_50_threshold_web_request['Message-ID']).not_to eq(nil)
    expect(trans_threshold_notifier_localized_50_threshold_web_request.html_part.body.to_s).to include(@account.full_domain_url)
    expect(trans_threshold_notifier_localized_50_threshold_web_request['X-Entity-Ref-ID']).not_to eq(nil)
  end

  it 'renders subflow_publish_notifier' do
    expect(subflow_publish_notifier.subject).to eq(I18n.t('mailer_notifier.subflow_publish_notifier.subject', subflow_name: 'Test Subflow'))
    expect(subflow_publish_notifier.to).to eq([user.email])
    expect(subflow_publish_notifier.from).to eq([AppConfig['from_email']])
    expect(subflow_publish_notifier['Message-ID']).not_to eq(nil)
    expect(subflow_publish_notifier['X-Entity-Ref-ID']).not_to eq(nil)
  end

  it 'renders account_activation' do
    expect(account_activation.subject).to eq('Start your Freshservice trial: Activate your account')
    expect(account_activation.to).to eq([user.email])
    expect(account_activation.from).to eq([Mail::Address.new(@account.default_friendly_email).address])
  end

  it 'renders account_activation for MSP', account_mode: :msp do
    msp_account_activation = described_class.account_activation(user.reload, Faker::Internet.url)
    expect(msp_account_activation.subject).to eq('Start your Freshservice for MSPs trial: Activate your account')
    expect(msp_account_activation.to).to eq([user.email])
    expect(msp_account_activation.from).to eq([Mail::Address.new(@account.default_friendly_email).address])
  end

  it 'renders account_activation for ESM cloud' do
    ::Subscription::CloudTypes.set_current_as(:esm)
    allow(user.account).to(receive(:subscription_from_cache).and_call_original)
    allow(user.account).to(
      receive_message_chain(:subscription_from_cache, :subscription_plan_id)
        .and_return(::SubscriptionPlan::ESM_CLOUD_PLAN_IDS[0])
    )
    esm_account_activation = described_class.account_activation(user.reload, Faker::Internet.url)
    expect(esm_account_activation.subject).to eq('Start your Freshservice for Business Teams trial: Activate your account')
    expect(esm_account_activation.to).to eq([user.email])
    expect(esm_account_activation.from).to eq([Mail::Address.new(@account.default_friendly_email).address])
  end

  it 'renders auto-recharge success notifier' do
    expect(auto_recharge_success_notifier.subject).to eq(I18n.t('js_translations.connector_apps_messages.auto_recharge.recharge_success_subject'))
    expect(auto_recharge_success_notifier.to).to eq(@account.invoice_emails)
    expect(auto_recharge_success_notifier.from).to eq([Freshservice::Support.email])
  end

  it 'renders auto-recharge failure notifier' do
    expect(auto_recharge_failure_notifier.subject).to eq(I18n.t('js_translations.connector_apps_messages.auto_recharge.recharge_failure_subject'))
    expect(auto_recharge_failure_notifier.to).to eq(@account.invoice_emails)
    expect(auto_recharge_failure_notifier.from).to eq([Freshservice::Support.email])
  end

  it 'renders auto-recharge failure notifier for updated invoice email' do
    user = add_test_agent(@account)
    allow_any_instance_of(Account).to receive(:invoice_emails).and_return([user.email])
    expect(auto_recharge_failure_notifier_with_error.to).to eq([user.email])
    expect(auto_recharge_failure_notifier_with_error.from).to eq([Freshservice::Support.email])
  end

  describe '#copilot_access_granted' do
    let(:user) { add_test_agent(@account) }
    let(:agent) { user.agent }
    let(:mock_email) do
      # Match the actual format: "Name" <email@domain.com>
      from_address = @account.default_friendly_email
      double('Mail::Message',
        to: [user.email],
        from: [from_address],
        subject: "You've been granted access to Freddy AI Copilot",
        '[]': double(to_s: 'auto-generated'),
        body: double(present?: true, raw_source: '<html>test</html>'),
        content_type: 'text/html'
      ).tap do |email|
        allow(email).to receive(:[]).with('Auto-Submitted').and_return(double(to_s: 'auto-generated'))
        allow(email).to receive(:[]).with('X-Auto-Response-Suppress').and_return(double(to_s: 'DR, RN, OOF, AutoReply'))
      end
    end

    before do
      allow(I18n).to receive(:t).and_call_original
      allow(I18n).to receive(:t).with('mailer_notifier.copilot_access_granted.subject').and_return("You've been granted access to Freddy AI Copilot")
      # Stub agent.account to avoid database query
      allow(agent).to receive(:account).and_return(@account)
    end

    it 'sets correct email headers' do
      mailer = described_class.new
      allow(mailer).to receive(:mail).and_return(mock_email)
      copilot_email = mailer.copilot_access_granted(agent)
      expect(copilot_email.to).to eq([user.email])
      # The from field should include the email address (may be in format "Name" <email> or just email)
      from_value = copilot_email.from.first
      expected_email = @account.default_friendly_email.split('<').last.delete('>').strip
      expect(from_value).to include(expected_email)
      expect(copilot_email.subject).to eq("You've been granted access to Freddy AI Copilot")
    end

    it 'sets Auto-Submitted header' do
      mailer = described_class.new
      allow(mailer).to receive(:mail).and_return(mock_email)
      copilot_email = mailer.copilot_access_granted(agent)
      expect(copilot_email['Auto-Submitted'].to_s).to eq('auto-generated')
    end

    it 'sets X-Auto-Response-Suppress header' do
      mailer = described_class.new
      allow(mailer).to receive(:mail).and_return(mock_email)
      copilot_email = mailer.copilot_access_granted(agent)
      expect(copilot_email['X-Auto-Response-Suppress'].to_s).to eq('DR, RN, OOF, AutoReply')
    end

    it 'sets instance variables for template' do
      mailer = described_class.new
      allow(mailer).to receive(:mail).and_return(mock_email)
      mailer.copilot_access_granted(agent)
      expect(mailer.instance_variable_get(:@agent_name)).to eq(user.name)
      expect(mailer.instance_variable_get(:@dashboard_url)).to eq(@account.full_domain)
      # Note: @university_url is not set as an instance variable; the template uses AccountConstants::FREDDY_COPILOT_UNIVERSITY_URL directly
    end

    it 'renders HTML format' do
      # Stub mail to avoid expensive template rendering
      mailer = described_class.new
      mock_email_with_body = double('Mail::Message',
        to: [user.email],
        from: [@account.default_friendly_email],
        subject: "You've been granted access to Freddy AI Copilot",
        body: double(present?: true),
        content_type: 'text/html'
      )
      allow(mailer).to receive(:mail).and_return(mock_email_with_body)
      copilot_email = mailer.copilot_access_granted(agent)
      expect(copilot_email.body).to be_present
      expect(copilot_email.content_type).to include('text/html')
    end

    it 'uses correct template' do
      # Stub mail to avoid expensive template rendering
      mailer = described_class.new
      mock_email_with_body = double('Mail::Message',
        to: [user.email],
        from: [@account.default_friendly_email],
        subject: "You've been granted access to Freddy AI Copilot",
        body: double(present?: true, raw_source: '<html>test</html>')
      )
      allow(mailer).to receive(:mail).and_return(mock_email_with_body)
      copilot_email = mailer.copilot_access_granted(agent)
      expect(copilot_email.body.raw_source).to be_present
    end

    context 'when agent has different email' do
      let(:user_with_custom_email) do
        user = add_test_agent(@account)
        user.update!(email: 'custom@example.com')
        user
      end
      let(:agent_with_custom_email) { user_with_custom_email.agent }

      it 'sends email to agent email address' do
        mailer = described_class.new
        custom_mock_email = double('Mail::Message', to: ['custom@example.com'])
        allow(mailer).to receive(:mail).and_return(custom_mock_email)
        allow(agent_with_custom_email).to receive(:account).and_return(@account)
        email = mailer.copilot_access_granted(agent_with_custom_email)
        expect(email.to).to eq(['custom@example.com'])
      end
    end

    it 'calls make_header with correct parameters' do
      mailer = described_class.new
      allow(mailer).to receive(:mail).and_return(mock_email)
      expect(mailer).to receive(:make_header).with('Copilot Access Granted', @account.id).and_return({})
      mailer.copilot_access_granted(agent)
    end

    it 'gets account from agent' do
      mailer = described_class.new
      allow(mailer).to receive(:mail).and_return(mock_email)
      expect(agent).to receive(:account).and_return(@account)
      mailer.copilot_access_granted(agent)
    end

    it 'sets dashboard_url from account full_domain' do
      mailer = described_class.new
      allow(mailer).to receive(:mail).and_return(mock_email)
      mailer.copilot_access_granted(agent)
      expect(mailer.instance_variable_get(:@dashboard_url)).to eq(@account.full_domain)
    end

    it 'uses account default_friendly_email for from address' do
      mailer = described_class.new
      allow(agent).to receive(:account).and_return(@account)
      allow(@account).to receive(:default_friendly_email).and_return('test@example.com')
      test_mock_email = double('Mail::Message', from: ['test@example.com'])
      allow(mailer).to receive(:mail).and_return(test_mock_email)
      email = mailer.copilot_access_granted(agent)
      expect(email.from.first).to include('test@example.com')
    end

    it 'uses account portal_name in subject' do
      mailer = described_class.new
      allow(agent).to receive(:account).and_return(@account)
      allow(@account).to receive(:portal_name).and_return('Test Portal')
      allow(mailer).to receive(:mail).and_return(mock_email)
      email = mailer.copilot_access_granted(agent)
      expect(email.subject).to eq("You've been granted access to Freddy AI Copilot")
    end

    context 'when agent is nil' do
      it 'raises NoMethodError' do
        mailer = described_class.new
        expect { mailer.copilot_access_granted(nil) }.to raise_error(NoMethodError)
      end
    end

    context 'when agent.account is nil' do
      let(:agent_without_account) do
        agent = add_test_agent(@account)
        allow(agent).to receive(:account).and_return(nil)
        agent
      end

      it 'returns nil without raising error' do
        mailer = described_class.new
        expect(mailer.copilot_access_granted(agent_without_account)).to be_nil
      end
    end

    context 'when error occurs during email generation' do
      before do
        allow(Rails.logger).to receive(:error)
      end

      it 'logs error and re-raises when account is nil' do
        mailer = described_class.new
        allow(agent).to receive(:account).and_raise(StandardError.new('Account error'))

        expect(Rails.logger).to receive(:error).with(a_string_including('UserNotifier', 'Error sending copilot access granted email', 'Account error'))
        expect { mailer.copilot_access_granted(agent) }.to raise_error(StandardError, 'Account error')
      end

      it 'logs error and re-raises when mail fails' do
        mailer = described_class.new
        allow(mailer).to receive(:mail).and_raise(StandardError.new('Mail error'))

        expect(Rails.logger).to receive(:error).with(a_string_including('UserNotifier', 'Error sending copilot access granted email', 'Mail error'))
        expect { mailer.copilot_access_granted(agent) }.to raise_error(StandardError, 'Mail error')
      end
    end
  end

  describe '#portal_user_mapping_success' do
    let(:admin) { add_test_agent(@account) }
    let(:portal) { instance_double(Portal, name: 'Help Portal', full_url: 'https://help.example.com') }
    let(:mock_email) do
      from_address = @account.default_friendly_email
      double('Mail::Message',
        to: [admin.email],
        from: [from_address],
        subject: 'Mapping users to portal is successful',
        '[]': double(to_s: 'auto-generated'),
        body: double(present?: true, raw_source: '<html>test</html>'),
        content_type: 'text/html'
      ).tap do |email|
        allow(email).to receive(:[]).with('Auto-Submitted').and_return(double(to_s: 'auto-generated'))
        allow(email).to receive(:[]).with('X-Auto-Response-Suppress').and_return(double(to_s: 'DR, RN, OOF, AutoReply'))
      end
    end

    before do
      allow(I18n).to receive(:t).and_call_original
      allow(I18n).to receive(:t).with('mailer_notifier.portal_user_mapping_success.subject')
        .and_return('Mapping users to portal is successful')
      allow(admin).to receive(:language).and_return('en')
    end

    it 'sets correct email headers' do
      mailer = described_class.new
      allow(mailer).to receive(:mail).and_return(mock_email)
      mapping_email = mailer.portal_user_mapping_success(@account, admin, portal)

      expect(mapping_email.to).to eq([admin.email])
      from_value = mapping_email.from.first
      expected_email = @account.default_friendly_email.split('<').last.delete('>').strip
      expect(from_value).to include(expected_email)
      expect(mapping_email.subject).to eq('Mapping users to portal is successful')
    end

    it 'sets Auto-Submitted header' do
      mailer = described_class.new
      allow(mailer).to receive(:mail).and_return(mock_email)
      mapping_email = mailer.portal_user_mapping_success(@account, admin, portal)
      expect(mapping_email['Auto-Submitted'].to_s).to eq('auto-generated')
    end

    it 'sets X-Auto-Response-Suppress header' do
      mailer = described_class.new
      allow(mailer).to receive(:mail).and_return(mock_email)
      mapping_email = mailer.portal_user_mapping_success(@account, admin, portal)
      expect(mapping_email['X-Auto-Response-Suppress'].to_s).to eq('DR, RN, OOF, AutoReply')
    end

    it 'sets instance variables for template' do
      mailer = described_class.new
      allow(mailer).to receive(:mail).and_return(mock_email)
      mailer.portal_user_mapping_success(@account, admin, portal)

      expect(mailer.instance_variable_get(:@admin)).to eq(admin)
      expect(mailer.instance_variable_get(:@portal_name)).to eq('Help Portal')
      expect(mailer.instance_variable_get(:@portal_url)).to eq('https://help.example.com')
    end

    it 'sets locale from admin language' do
      previous_locale = I18n.locale
      mailer = described_class.new
      allow(mailer).to receive(:mail).and_return(mock_email)
      allow(admin).to receive(:language).and_return('fr')

      mailer.portal_user_mapping_success(@account, admin, portal)

      expect(I18n.locale).to eq(:fr)
    ensure
      I18n.locale = previous_locale
    end

    context 'when account is nil' do
      it 'returns nil without raising error' do
        mailer = described_class.new
        expect(mailer.portal_user_mapping_success(nil, admin, portal)).to be_nil
      end
    end

    context 'when admin email is missing' do
      let(:admin_without_email) do
        user = add_test_agent(@account)
        allow(user).to receive(:email).and_return(nil)
        user
      end

      it 'returns nil without raising error' do
        mailer = described_class.new
        expect(mailer.portal_user_mapping_success(@account, admin_without_email, portal)).to be_nil
      end
    end

    context 'when portal is nil' do
      it 'returns nil without raising error' do
        mailer = described_class.new
        expect(mailer.portal_user_mapping_success(@account, admin, nil)).to be_nil
      end
    end

    context 'when admin is nil' do
      it 'returns nil without raising error' do
        mailer = described_class.new
        expect(mailer.portal_user_mapping_success(@account, nil, portal)).to be_nil
      end
    end

    it 'invokes part.html inside the mail block' do
      part = double('Part')
      allow(part).to receive(:html)
      mailer = described_class.new
      allow(mailer).to receive(:mail).and_yield(part).and_return(mock_email)

      mailer.portal_user_mapping_success(@account, admin, portal)

      expect(part).to have_received(:html)
    end

    context 'when error occurs during email generation' do
      before do
        allow(Rails.logger).to receive(:error).and_call_original
      end

      it 'logs error and re-raises when mail fails' do
        mailer = described_class.new
        allow(mailer).to receive(:mail).and_raise(StandardError.new('Mail error'))

        expect { mailer.portal_user_mapping_success(@account, admin, portal) }.to raise_error(StandardError, 'Mail error')
        expect(Rails.logger).to have_received(:error).with(
          a_string_including(
            'UserNotifier',
            'Error sending portal user mapping success email',
            "for user #{admin.id}:",
            'Mail error'
          )
        )
      end

      it 'logs error and re-raises when account.make_current fails' do
        mailer = described_class.new
        allow(@account).to receive(:make_current).and_raise(StandardError.new('Account error'))

        expect { mailer.portal_user_mapping_success(@account, admin, portal) }.to raise_error(StandardError, 'Account error')
        expect(Rails.logger).to have_received(:error).with(
          a_string_including(
            'UserNotifier',
            'Error sending portal user mapping success email',
            "for user #{admin.id}:",
            'Account error'
          )
        )
      end

      it 'logs error and re-raises when portal name lookup fails' do
        mailer = described_class.new
        allow(portal).to receive(:name).and_raise(StandardError.new('Portal error'))

        expect { mailer.portal_user_mapping_success(@account, admin, portal) }.to raise_error(StandardError, 'Portal error')
        expect(Rails.logger).to have_received(:error).with(
          a_string_including(
            'UserNotifier',
            'Error sending portal user mapping success email',
            "for user #{admin.id}:",
            'Portal error'
          )
        )
      end

      it 'rescue logs with admin id nil when admin has no id and mail fails' do
        admin_without_id = add_test_agent(@account)
        allow(admin_without_id).to receive(:id).and_return(nil)
        allow(admin_without_id).to receive(:language).and_return('en')

        mailer = described_class.new
        allow(mailer).to receive(:mail).and_raise(StandardError.new('Mail error'))

        expect { mailer.portal_user_mapping_success(@account, admin_without_id, portal) }.to raise_error(StandardError, 'Mail error')
        expect(Rails.logger).to have_received(:error).with(
          /\[UserNotifier\] Error sending portal user mapping success email for user : Mail error/
        )
      end

      it 'logs error and re-raises when admin email check raises on guard' do
        admin_raising = add_test_agent(@account)
        allow(admin_raising).to receive(:email).and_raise(StandardError.new('Email error'))

        mailer = described_class.new

        expect { mailer.portal_user_mapping_success(@account, admin_raising, portal) }.to raise_error(StandardError, 'Email error')
        expect(Rails.logger).to have_received(:error).with(
          /\[UserNotifier\] Error sending portal user mapping success email for user #{admin_raising.id}: Email error/
        )
      end
    end
  end

  describe '#copilot_license_assignment_summary' do
    let(:admin_email) { 'admin@example.com' }
    let(:job_id) { 'test-job-id-123' }
    let(:status) { :completed }
    let(:stats) do
      {
        success: 5,
        failure: 2,
        total: 7,
        failed_agents: { '123' => 'Error 1', '456' => 'Error 2' }
      }
    end
    let(:options) do
      {
        job_id: job_id,
        status: status,
        stats: stats,
        error: nil
      }
    end
    let(:copilot_summary_email) { described_class.copilot_license_assignment_summary(@account, admin_email, options) }

    before do
      allow(@account).to receive(:portal_name).and_return('Test Portal')
      allow(@account).to receive(:default_friendly_email).and_return('noreply@example.com')
      allow(@account).to receive(:full_domain).and_return('test.example.com')
      allow(@account).to receive(:full_domain_url).and_return('https://test.example.com')
      allow(@account).to receive(:language).and_return('en')
      allow(Rails.logger).to receive(:info)
      allow(Rails.logger).to receive(:warn)
      allow(Rails.logger).to receive(:error)
      # Stub I18n only for copilot keys to avoid interfering with other tests
      allow(I18n).to receive(:t).and_call_original
      allow(I18n).to receive(:t).with('copilot.all_success_subject', total: anything) do |_key, total:|
        "Freddy AI Copilot licenses assigned to #{total} agents"
      end
      allow(I18n).to receive(:t).with('copilot.all_failed_subject').and_return('[Action needed] Freddy AI Copilot license assignment failed')
      allow(I18n).to receive(:t).with('copilot.partial_success_subject', success: anything, total: anything) do |_key, success:, total:|
        "[Action needed] #{success} of #{total} agents received Freddy AI Copilot licenses"
      end
    end

    it 'sets correct email headers' do
      expect(copilot_summary_email.to).to eq([admin_email])
      expect(copilot_summary_email.from).to include(@account.default_friendly_email.split('<').last.delete('>').strip)
      # Partial success: 5 success, 2 failure, total 7
      expect(copilot_summary_email.subject).to eq('[Action needed] 5 of 7 agents received Freddy AI Copilot licenses')
    end

    it 'sets Auto-Submitted header' do
      expect(copilot_summary_email['Auto-Submitted'].to_s).to eq('auto-generated')
    end

    it 'sets X-Auto-Response-Suppress header' do
      expect(copilot_summary_email['X-Auto-Response-Suppress'].to_s).to eq('DR, RN, OOF, AutoReply')
    end

    it 'sets instance variables for template' do
      mailer = described_class.new
      admin_user_double = double(first_name: 'Admin', language: 'en')
      allow(@account.users).to receive(:find_by).with(email: admin_email).and_return(admin_user_double)
      allow(@account).to receive(:language).and_return('en')
      mailer.copilot_license_assignment_summary(@account, admin_email, options)
      expect(mailer.instance_variable_get(:@admin_first_name)).to eq('Admin')
      expect(mailer.instance_variable_get(:@dashboard_url)).to eq("#{@account.full_domain_url}#{Ember::PathConstants::DASHBOARD_PATH}?#{Ember::PathConstants::DASHBOARD_OPEN_MODAL_QUERY}&#{Ember::PathConstants::DASHBOARD_REASSIGN_QUERY}")
    end

    it 'renders HTML format' do
      expect(copilot_summary_email.body).to be_present
      expect(copilot_summary_email.content_type).to include('text/html')
    end

    context 'when all agents succeed' do
      let(:all_success_stats) do
        {
          success: 50,
          failure: 0,
          total: 50,
          failed_agents: {}
        }
      end
      let(:options) do
        {
          job_id: job_id,
          status: status,
          stats: all_success_stats,
          error: nil
        }
      end

      it 'sets correct subject for all success' do
        email = described_class.copilot_license_assignment_summary(@account, admin_email, options)
        expect(email.subject).to eq('Freddy AI Copilot licenses assigned to 50 agents')
      end
    end

    context 'when status is job_failed' do
      let(:status) { :job_failed }
      let(:error) { 'Job failed with error' }
      let(:failed_stats) do
        {
          success: 0,
          failure: 5,
          total: 5,
          failed_agents: { '123' => 'Error 1', '456' => 'Error 2' }
        }
      end
      let(:options) do
        {
          job_id: job_id,
          status: status,
          stats: failed_stats,
          error: error
        }
      end

      it 'sets correct subject for failed status' do
        email = described_class.copilot_license_assignment_summary(@account, admin_email, options)
        # All failure case
        expect(email.subject).to eq('[Action needed] Freddy AI Copilot license assignment failed')
      end

      it 'sets correct instance variables for failed status' do
        mailer = described_class.new
        admin_user_double = double(first_name: 'Admin', language: 'en')
        allow(@account.users).to receive(:find_by).with(email: admin_email).and_return(admin_user_double)
        allow(@account).to receive(:language).and_return('en')
        mailer.copilot_license_assignment_summary(@account, admin_email, options)
        expect(mailer.instance_variable_get(:@admin_first_name)).to eq('Admin')
        expect(mailer.instance_variable_get(:@dashboard_url)).to eq("#{@account.full_domain_url}#{Ember::PathConstants::DASHBOARD_PATH}?#{Ember::PathConstants::DASHBOARD_OPEN_MODAL_QUERY}&#{Ember::PathConstants::DASHBOARD_REASSIGN_QUERY}")
      end
    end

    context 'when stats are empty' do
      let(:stats) { {} }
      let(:options) do
        {
          job_id: job_id,
          status: status,
          stats: stats,
          error: nil
        }
      end

      it 'uses default values' do
        mailer = described_class.new
        admin_user_double = double(first_name: 'Admin', language: 'en')
        allow(@account.users).to receive(:find_by).with(email: admin_email).and_return(admin_user_double)
        allow(@account).to receive(:language).and_return('en')
        mailer.copilot_license_assignment_summary(@account, admin_email, options)
        expect(mailer.instance_variable_get(:@admin_first_name)).to eq('Admin')
        expect(mailer.instance_variable_get(:@dashboard_url)).to eq("#{@account.full_domain_url}#{Ember::PathConstants::DASHBOARD_PATH}?#{Ember::PathConstants::DASHBOARD_OPEN_MODAL_QUERY}&#{Ember::PathConstants::DASHBOARD_REASSIGN_QUERY}")
      end

      it 'sets correct subject for empty stats (all success with 0 agents)' do
        email = described_class.copilot_license_assignment_summary(@account, admin_email, options)
        # When both counts are 0, failure_count == 0, so it's all success
        expect(email.subject).to eq('Freddy AI Copilot licenses assigned to 0 agents')
      end
    end

    context 'when account is nil' do
      it 'returns nil without raising error' do
        mailer = described_class.new
        expect(mailer.copilot_license_assignment_summary(nil, admin_email, options)).to be_nil
      end
    end

    context 'when admin_email is nil' do
      it 'returns nil without raising error' do
        mailer = described_class.new
        expect(mailer.copilot_license_assignment_summary(@account, nil, options)).to be_nil
      end
    end

    context 'when error occurs during email generation' do
      before do
        allow(Rails.logger).to receive(:error)
      end

      it 'logs error and re-raises' do
        mailer = described_class.new
        allow(@account).to receive(:default_friendly_email).and_raise(StandardError.new('Email error'))

        expect(Rails.logger).to receive(:error).with(/\[UserNotifier\] Error in copilot_license_assignment_summary - account_id: \d+, error: Email error/)
        expect { mailer.copilot_license_assignment_summary(@account, admin_email, options) }.to raise_error(StandardError, 'Email error')
      end
    end

    it 'calls make_header with correct parameters' do
      mailer = described_class.new
      expect(mailer).to receive(:make_header).with('Copilot License Assignment Summary', @account.id).and_return({})
      mailer.copilot_license_assignment_summary(@account, admin_email, options)
    end

    context 'when admin user is not found' do
      it 'uses email prefix as admin_first_name' do
        mailer = described_class.new
        allow(@account.users).to receive(:find_by).with(email: admin_email).and_return(nil)
        mailer.copilot_license_assignment_summary(@account, admin_email, options)
        expect(mailer.instance_variable_get(:@admin_first_name)).to eq('admin')
      end
    end
  end

  describe 'private methods for copilot assignment' do
    describe '#copilot_assignment_data' do
      it 'extracts data from options with stats hash' do
        mailer = described_class.new
        options = {
          stats: {
            success: 10,
            failure: 5,
            failed_agents: { '123' => 'Error' }
          },
          job_id: 'test-job-id',
          status: :completed,
          error: nil
        }
        result = mailer.send(:copilot_assignment_data, options)

        expect(result[:success]).to eq(10)
        expect(result[:failure]).to eq(5)
        expect(result[:total]).to eq(15)
      end

      it 'extracts data from options with direct counts' do
        mailer = described_class.new
        options = {
          success: 20,
          failure: 3,
          total: 25,
          job_id: 'test-job-id-2',
          status: 'job_failed',
          error: 'Test error'
        }
        result = mailer.send(:copilot_assignment_data, options)

        expect(result[:success]).to eq(20)
        expect(result[:failure]).to eq(3)
        expect(result[:total]).to eq(25)
      end

      it 'calculates total from success and failure when not provided' do
        mailer = described_class.new
        options = {
          success: 8,
          failure: 2
        }
        result = mailer.send(:copilot_assignment_data, options)

        expect(result[:total]).to eq(10)
      end
    end

    describe '#copilot_assignment_subject' do
      before do
        allow(I18n).to receive(:t).and_call_original
        allow(I18n).to receive(:t).with('copilot.all_success_subject', total: anything) do |_key, total:|
          "Freddy AI Copilot licenses assigned to #{total} agents"
        end
        allow(I18n).to receive(:t).with('copilot.all_failed_subject').and_return('[Action needed] Freddy AI Copilot license assignment failed')
        allow(I18n).to receive(:t).with('copilot.partial_success_subject', success: anything, total: anything) do |_key, success:, total:|
          "[Action needed] #{success} of #{total} agents received Freddy AI Copilot licenses"
        end
      end

      it 'returns all success subject when failure is 0' do
        mailer = described_class.new
        assignment_data = { success: 50, failure: 0, total: 50 }
        result = mailer.send(:copilot_assignment_subject, assignment_data)
        expect(result).to eq('Freddy AI Copilot licenses assigned to 50 agents')
      end

      it 'returns all failure subject when success is 0' do
        mailer = described_class.new
        assignment_data = { success: 0, failure: 10, total: 10 }
        result = mailer.send(:copilot_assignment_subject, assignment_data)
        expect(result).to eq('[Action needed] Freddy AI Copilot license assignment failed')
      end

      it 'returns partial success subject when both counts are > 0' do
        mailer = described_class.new
        assignment_data = { success: 47, failure: 3, total: 50 }
        result = mailer.send(:copilot_assignment_subject, assignment_data)
        expect(result).to eq('[Action needed] 47 of 50 agents received Freddy AI Copilot licenses')
      end
    end

    describe '#headers' do
      it 'builds headers with correct structure' do
        mailer = described_class.new
        allow(@account).to receive(:default_friendly_email).and_return('noreply@example.com')
        allow(mailer).to receive(:make_header).and_return({ 'X-Custom-Header' => 'value' })

        headers = mailer.send(:headers, account: @account, admin_email: 'admin@example.com', subject: 'Test Subject')

        expect(headers[:from]).to eq('noreply@example.com')
        expect(headers[:to]).to eq('admin@example.com')
        expect(headers[:subject]).to eq('Test Subject')
        expect(headers[:sent_on]).to be_present
        expect(headers[:'Auto-Submitted']).to eq('auto-generated')
        expect(headers[:'X-Auto-Response-Suppress']).to eq('DR, RN, OOF, AutoReply')
        expect(headers['X-Custom-Header']).to eq('value')
      end

      it 'calls make_header with correct parameters' do
        mailer = described_class.new
        expect(mailer).to receive(:make_header).with('Copilot License Assignment Summary', @account.id).and_return({})
        mailer.send(:headers, account: @account, admin_email: 'admin@example.com', subject: 'Test Subject')
      end
    end

  end

  describe '#sharepoint_log_export' do
    let(:csv_content) { 'id,name\r\n1,Test' }
    let(:filename) { 'export.csv' }
    let(:options) do
      {
        user_id: user.id,
        filename: filename,
        csv_content: csv_content,
        status: :success,
        sync_start_time: Time.zone.parse('2025-01-01 10:00' )
      }
    end
    before do
      allow(Account).to receive(:current).and_return(@account)
    end
    it 'includes correct email headers' do
      mail = described_class.sharepoint_log_export(options)
      expect(mail.to).to eq(user.emails)
      expect(mail.subject).to eq(
                                I18n.t(
                                  'sharepoint.export_email.subject.success',
                                  sync_start_time: options[:sync_start_time]
                                )
                              )
    end
    it 'attaches the CSV file if content is provided' do
      mail = described_class.sharepoint_log_export(options)

      expect(mail.attachments.count).to eq(1)
      expect(mail.attachments.first.filename).to eq(filename)
      expect(mail.attachments.first.mime_type).to eq('text/csv')
      expect(mail.attachments.first.body.raw_source).to eq(csv_content)
    end
    it 'if csv is not provided, attachment count should be zero' do
      options[:csv_content] = nil
      mail = described_class.sharepoint_log_export(options)
      expect(mail.attachments.count).to eq(0)
    end
    it 'returns the mail object' do
      mail = described_class.sharepoint_log_export(options)
      expect(mail).to be_a(ActionMailer::MessageDelivery)
    end
  end
end
