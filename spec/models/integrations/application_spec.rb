# frozen_string_literal: true

require 'spec_helper'

describe Integrations::Application, type: :model do
  include HashUtil
  include IntegrationsHelper

  setup :activate_authlogic

  before_all do
    @account = create_test_account
    @account.make_current
  end

  before(:each) do
    login_admin
  end

  let_it_be(:application) { Integrations::Application.find_by(name: 'salesforce') }
  let_it_be(:cti_application) { Integrations::Application.find_by(name: 'cti') }
  let_it_be(:msteams_application) { Integrations::Application.find_by(name: 'msteams') }
  let_it_be(:pagerduty_application) { Integrations::Application.find_by(name: 'pagerduty') }
  let_it_be(:yammer_application) { Integrations::Application.find_by(name: 'yammer') }

  let(:oauth_hash) do
    {
      account_id: @account.id,
      portal_id: 1,
      user_id: 1,
      full_domain: 'test.freshservice.com',
      integration_url: +'https://integration.test.com',
      protocol: 'https'
    }
  end

  describe '#oauth_url' do
    context 'when application is yammer' do
      it 'renders oauth_url template with account_id and portal_id' do
        yammer_application.options[:oauth_url] = '/auth/yammer?account_id={{account_id}}&portal_id={{portal_id}}'
        yammer_application.save

        result = yammer_application.oauth_url(oauth_hash)

        expect(result).to include("account_id=#{@account.id}")
        expect(result).to include('portal_id=1')
      end
    end

    context 'when application is cti' do
      it 'renders oauth_url template with account_id and portal_id' do
        cti_application.options[:oauth_url] = '/auth/cti?account_id={{account_id}}&portal_id={{portal_id}}'
        cti_application.save

        result = cti_application.oauth_url(oauth_hash)

        expect(result).to include("account_id=#{@account.id}")
        expect(result).to include('portal_id=1')
      end
    end

    context 'when application is pagerduty' do
      it 'renders oauth_url template with app_id when oauth_url includes app_id' do
        pagerduty_application.options[:oauth_url] = '/auth/pagerduty?app_id={{app_id}}&account_id={{account_id}}'
        pagerduty_application.save
        allow(AppConfig).to receive(:[]).with('pagerduty').and_return({ Rails.env => { 'app_id' => 'test_app_id' } })

        result = pagerduty_application.oauth_url(oauth_hash)

        expect(result).to include('app_id=test_app_id')
        expect(result).to include("account_id=#{@account.id}")
      end

      it 'uses full_domain when oauth_url includes full_domain' do
        pagerduty_application.options[:oauth_url] = '/auth/pagerduty?domain={{full_domain}}'
        pagerduty_application.save

        result = pagerduty_application.oauth_url(oauth_hash)

        expect(result).to include('domain=test.freshservice.com')
      end

      it 'uses integration_url when oauth_url does not include full_domain' do
        pagerduty_application.options[:oauth_url] = '/auth/pagerduty?domain={{integration_url}}'
        pagerduty_application.save

        result = pagerduty_application.oauth_url(oauth_hash)

        expect(result).to include('domain=https://integration.test.com')
      end

      it 'appends port 3000 in development environment' do
        pagerduty_application.options[:oauth_url] = '/auth/pagerduty?domain={{integration_url}}'
        pagerduty_application.save
        allow(Rails.env).to receive(:development?).and_return(true)

        result = pagerduty_application.oauth_url(oauth_hash)

        expect(result).to include('domain=https://integration.test.com:3000')
      end
    end

    context 'when application is msteams' do
      it 'delegates to msteams_oauth_url method' do
        expect(msteams_application).to receive(:msteams_oauth_url).with(oauth_hash).and_return('/a/admin/msteams')

        result = msteams_application.oauth_url(oauth_hash)

        expect(result).to eq('/a/admin/msteams')
      end
    end

    context 'when application is not special case' do
      it 'returns integrations_url with rendered oauth_url for user specific apps' do
        application.options[:oauth_url] = '/auth/salesforce?account_id={{account_id}}&portal_id={{portal_id}}&user_id={{user_id}}'
        application.save
        stub_const('USER_SPECIFIC_APPS', ['salesforce'])
        allow(AppConfig).to receive(:[]).with('integrations_url').and_return({ Rails.env => 'https://integrations.test.com' })

        result = application.oauth_url(oauth_hash, 'salesforce')

        expect(result).to start_with('https://integrations.test.com')
        expect(result).to include("account_id=#{@account.id}")
        expect(result).to include('portal_id=1')
        expect(result).to include('user_id=')
      end

      it 'returns integrations_url with rendered oauth_url for non-user specific apps' do
        application.options[:oauth_url] = '/auth/salesforce?account_id={{account_id}}&portal_id={{portal_id}}'
        application.save
        stub_const('USER_SPECIFIC_APPS', [])
        allow(AppConfig).to receive(:[]).with('integrations_url').and_return({ Rails.env => 'https://integrations.test.com' })

        result = application.oauth_url(oauth_hash, 'salesforce')

        expect(result).to start_with('https://integrations.test.com')
        expect(result).to include("account_id=#{@account.id}")
        expect(result).to include('portal_id=1')
        expect(result).not_to include('user_id=')
      end
    end
  end

  describe '#cti?' do
    context 'when application_type is cti_integration' do
      it 'returns true' do
        cti_application.application_type = 'cti_integration'
        cti_application.save

        expect(cti_application.cti?).to be true
      end
    end

    context 'when application_type is not cti_integration' do
      it 'returns false' do
        application.application_type = 'salesforce'
        application.save

        expect(application.cti?).to be false
      end
    end
  end

  describe '#msteams_oauth_url' do
    context 'when msteams_v2_and_freshid_v2_enabled returns true' do
      it 'returns admin msteams path' do
        allow(msteams_application).to receive(:msteams_v2_and_freshid_v2_enabled).and_return(true)

        result = msteams_application.msteams_oauth_url(oauth_hash)

        expect(result).to eq('/a/admin/msteams')
      end
    end

    context 'when msteams_v2_and_freshid_v2_enabled returns false' do
      it 'returns integrations_url with rendered oauth_url template' do
        msteams_application.options[:oauth_url] = '/auth/msteams?account_id={{account_id}}&portal_id={{portal_id}}&user_id={{user_id}}'
        msteams_application.save
        allow(msteams_application).to receive(:msteams_v2_and_freshid_v2_enabled).and_return(false)
        allow(AppConfig).to receive(:[]).with('integrations_url').and_return({ Rails.env => 'https://integrations.test.com' })

        result = msteams_application.msteams_oauth_url(oauth_hash)

        expect(result).to start_with('https://integrations.test.com')
        expect(result).to include("account_id=#{@account.id}")
        expect(result).to include('portal_id=1')
        expect(result).to include('user_id=1')
      end
    end
  end

  describe '#msteams_v2_and_freshid_v2_enabled' do
    let(:account_mock) { double('Account') }

    before do
      allow(Account).to receive(:current).and_return(account_mock)
    end

    context 'when both ms_teams_v2? and freshid_org_v2_enabled? return true' do
      it 'returns true' do
        allow(account_mock).to receive(:ms_teams_v2?).and_return(true)
        allow(account_mock).to receive(:freshid_org_v2_enabled?).and_return(true)

        result = msteams_application.send(:msteams_v2_and_freshid_v2_enabled)

        expect(result).to be true
      end
    end

    context 'when ms_teams_v2? returns false' do
      it 'returns false' do
        allow(account_mock).to receive(:ms_teams_v2?).and_return(false)
        allow(account_mock).to receive(:freshid_org_v2_enabled?).and_return(true)

        result = msteams_application.send(:msteams_v2_and_freshid_v2_enabled)

        expect(result).to be false
      end
    end

    context 'when freshid_org_v2_enabled? returns false' do
      it 'returns false' do
        allow(account_mock).to receive(:ms_teams_v2?).and_return(true)
        allow(account_mock).to receive(:freshid_org_v2_enabled?).and_return(false)

        result = msteams_application.send(:msteams_v2_and_freshid_v2_enabled)

        expect(result).to be false
      end
    end

    context 'when both ms_teams_v2? and freshid_org_v2_enabled? return false' do
      it 'returns false' do
        allow(account_mock).to receive(:ms_teams_v2?).and_return(false)
        allow(account_mock).to receive(:freshid_org_v2_enabled?).and_return(false)

        result = msteams_application.send(:msteams_v2_and_freshid_v2_enabled)

        expect(result).to be false
      end
    end
  end
end
