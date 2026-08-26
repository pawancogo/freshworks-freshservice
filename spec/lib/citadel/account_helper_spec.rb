# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Citadel::AccountHelper, type: :lib do
  # Create a test class that includes the module
  let(:test_class) do
    Class.new do
      include Citadel::AccountHelper
    end
  end

  # Shared test data
  let(:account_helper) { test_class.new }
  # Plain doubles (not instance_double): verifying AR models triggers DB/sharding via rspec-rails
  let(:sample_organisation) { double('Organisation', org_uid: 9_988_776_655) }
  let(:sample_account) do
    double('Account',
      id: 123,
      full_domain: 'test.freshservice.com',
      freshid_account_id: 10001,
      organisation_domain: 'org.example.com',
      cloud_type: 'ITSM',
      organisation: sample_organisation
    )
  end
  let(:sample_subscription) do
    double('Subscription',
      state: 'active',
      subscription_plan_id: 2,
      plan_id: 2,
      cmrr: 5000,
      agent_limit: 10
    )
  end
  let(:mock_client) { instance_double('Citadel::Client') }
  let(:mapping_id) { '12345' }
  let(:existing_mapping) { { 'id' => mapping_id, 'tenantId' => sample_account.id.to_s } }

  before do
    # Mock Citadel::Client globally to prevent real initialization
    allow(Citadel::Client).to receive(:new).and_return(mock_client)

    # Mock sharding to yield without real database calls
    allow(Sharding).to receive(:select_shard_of).and_yield
  end

  describe '#initialize' do
    it 'creates a new Citadel::Client instance' do
      expect(Citadel::Client).to receive(:new).with(no_args).and_return(mock_client)

      helper = test_class.new
      expect(helper.client).to eq(mock_client)
    end
  end

  describe '#create_account' do
    context 'when account is found' do
      before do
        # Nil branch for ActiveRecord::Base.current_shard_selection&.shard (see shard example for non-nil)
        allow(ActiveRecord::Base).to receive(:current_shard_selection).and_return(nil)
        setup_account_mocks
        setup_portals_mock
      end

      it 'creates citadel mapping for account with correct parameters' do
        allow(sample_account).to receive(:subscription_from_cache).and_return(sample_subscription)
        expect(Rails.logger).to receive(:info).with("Citadel account created for account #{sample_account.id}")
        expect(mock_client).to receive(:create_mapping).with(expected_create_params)
        account_helper.create_account
      end

      it 'adds alert management extraDomains on create when alert_management feature is enabled' do
        allow(sample_account).to receive(:subscription_from_cache).and_return(sample_subscription)
        allow(sample_account).to receive(:features_included?) { |feature| feature == :alert_management }
        allow(sample_account).to receive(:domain).and_return('tenant')
        setup_portals_mock([])
        allow(ShardMapping).to receive(:fetch_by_account_id).with(sample_account.id).and_return(double(pod_info: 'poduseast1'))
        alerts_host = Citadel::Constants::ALERT_MANAGEMENT_HOST_US
        expect(mock_client).to receive(:create_mapping).with(
          hash_including(
            extraDomains: ["tenant.#{alerts_host}"]
          )
        )
        account_helper.create_account
      end

      it 'passes current shard selection as tenantShard when ActiveRecord shard selection is set' do
        shard_selection = Struct.new(:shard).new('eu-west-1')
        allow(sample_account).to receive(:subscription_from_cache).and_return(sample_subscription)
        allow(ActiveRecord::Base).to receive(:current_shard_selection).and_return(shard_selection)
        expect(mock_client).to receive(:create_mapping).with(
          hash_including(tenantShard: 'eu-west-1')
        )
        expect(Rails.logger).to receive(:info).with("Citadel account created for account #{sample_account.id}")
        account_helper.create_account
      end
    end

    context 'when account is not found' do
      it 'handles account not found gracefully' do
        allow(Account).to receive(:current).and_return(nil)
        expect { account_helper.create_account }.to raise_error(NoMethodError)
      end
    end
  end

  describe '#update_account' do
    let(:args) { { domain: 'new.freshservice.com' } }

    before do
      allow(Account).to receive(:current).and_return(sample_account)
      allow(account_helper).to receive(:find_existing_mapping).with(sample_account.id).and_return(existing_mapping)
    end

    it 'updates existing mapping with domain' do
      expect(mock_client).to receive(:update_mapping).with(mapping_id, { tenantDomain: 'new.freshservice.com' })
      account_helper.update_account(args)
    end

    it 'updates existing mapping with plan' do
      args[:plan] = 1
      expect(mock_client).to receive(:update_mapping).with(mapping_id, { accountPlan: 1, tenantDomain: 'new.freshservice.com' })
      account_helper.update_account(args)
    end

    it 'updates existing mapping with metadata' do
      args[:metadata] = { subscription_plan_id: 2, cmrr: 3000 }
      expect(mock_client).to receive(:update_mapping).with(
        mapping_id,
        hash_including(
          metadata: '{"subscription_plan_id":"2","cmrr":"3000"}',
          tenantDomain: 'new.freshservice.com'
        )
      )
      account_helper.update_account(args)
    end

    it 'updates existing mapping with extraDomains from extra_domains_action' do
      args[:extra_domains_action] = 'remove_alert_management_domains'
      mapping_with_domains = existing_mapping.merge('extraDomains' => ["https://x.#{Citadel::Constants::ALERT_MANAGEMENT_HOST_US}"])
      allow(account_helper).to receive(:find_existing_mapping).with(sample_account.id).and_return(mapping_with_domains)
      setup_portals_mock(['https://portal.freshservice.com'])
      expect(mock_client).to receive(:update_mapping).with(
        mapping_id,
        hash_including(
          tenantDomain: 'new.freshservice.com',
          extraDomains: ['https://portal.freshservice.com']
        )
      )
      account_helper.update_account(args)
    end

    it 'updates existing mapping with plan and extra_domains_action' do
      args.merge!(plan: 1, extra_domains_action: 'remove_alert_management_domains')
      allow(account_helper).to receive(:find_existing_mapping).with(sample_account.id).and_return(existing_mapping)
      setup_portals_mock(['https://portal.freshservice.com'])
      expect(mock_client).to receive(:update_mapping).with(
        mapping_id,
        hash_including(
          tenantDomain: 'new.freshservice.com',
          accountPlan: 1,
          extraDomains: ['https://portal.freshservice.com']
        )
      )
      account_helper.update_account(args)
    end

    it 'adds alert domain from ShardMapping pod when add_alert_management_domains and no alert URLs yet' do
      args[:extra_domains_action] = 'add_alert_management_domains'
      allow(sample_account).to receive(:domain).and_return('tenant')
      allow(ShardMapping).to receive(:fetch_by_account_id).with(sample_account.id).and_return(double(pod_info: 'poduseast1'))
      setup_portals_mock([])
      alerts_host = Citadel::Constants::ALERT_MANAGEMENT_HOST_US
      expect(mock_client).to receive(:update_mapping).with(
        mapping_id,
        hash_including(
          tenantDomain: 'new.freshservice.com',
          extraDomains: ["tenant.#{alerts_host}"]
        )
      )
      account_helper.update_account(args)
    end

    it 'creates new account when no existing mapping found' do
      allow(Account).to receive(:current).and_return(sample_account)
      allow(account_helper).to receive(:find_existing_mapping).with(sample_account.id).and_return(nil)
      expect(account_helper).to receive(:create_account).with(no_args)
      account_helper.update_account(args)
    end

    it 'skips API update when domain is nil and no other fields change' do
      args[:domain] = nil
      expect(mock_client).not_to receive(:update_mapping)
      account_helper.update_account(args)
    end

    it 'includes empty string when domain is explicitly set to empty' do
      args[:domain] = ''
      expect(mock_client).to receive(:update_mapping).with(mapping_id, { tenantDomain: '' })
      account_helper.update_account(args)
    end
  end

  describe '#delete_account' do
    it 'deletes existing mapping' do
      allow(Account).to receive(:current).and_return(sample_account)
      allow(account_helper).to receive(:find_existing_mapping).with(sample_account.id).and_return(existing_mapping)
      expect(mock_client).to receive(:delete_mapping).with(mapping_id)
      account_helper.delete_account(account_id: sample_account.id)
    end

    it 'handles missing mapping gracefully' do
      allow(Account).to receive(:current).and_return(sample_account)
      allow(account_helper).to receive(:find_existing_mapping).with(sample_account.id).and_return(nil)
      expect(mock_client).not_to receive(:delete_mapping)
      account_helper.delete_account(account_id: sample_account.id)
    end
  end

  describe '#build_metadata' do
    let(:meta_organisation) { double('Organisation', org_uid: 12_345) }
    let(:account_for_meta) do
      double('Account',
        id: 42,
        freshid_account_id: 99,
        organisation_domain: 'acme.freshservice.com',
        cloud_type: 'ESM',
        organisation: meta_organisation
      )
    end

    it 'returns JSON with fw-otel keys, account_type, mrr, and subscribed_agents' do
      sub = double('Subscription', cmrr: 2500.5, agent_limit: 25, subscription_plan_id: 14)
      raw = account_helper.send(:build_metadata, account_for_meta, sub)
      result = JSON.parse(raw)
      expect(result).to include(
        'account_type' => 'ESM',
        'mrr' => '2500.5',
        'subscribed_agents' => '25',
        'fw-otel-organisation-domain' => 'acme.freshservice.com',
        'fw-otel-product-name' => Citadel::Constants::PRODUCT,
        'fw-otel-product-account-id' => '42',
        'fw-otel-freshid-account-id' => '99',
        'fw-otel-acc-plan' => '14',
        'fw-otel-organisation-id' => 12_345
      )
      expect(raw).to match(/"fw-otel-organisation-id":12345[,\}]/)
    end

    it 'uses subscribed_agents zero when agent_limit is nil' do
      sub = double('Subscription', cmrr: 0, agent_limit: nil, subscription_plan_id: nil)
      result = JSON.parse(account_helper.send(:build_metadata, account_for_meta, sub))
      expect(result['subscribed_agents']).to eq('0')
      expect(result['mrr']).to eq('0')
      expect(result).not_to have_key('fw-otel-acc-plan')
    end

    it 'includes subscription_plan_id in metadata when it is set' do
      sub = double('Subscription', cmrr: 1, agent_limit: 7, subscription_plan_id: 88)
      result = JSON.parse(account_helper.send(:build_metadata, account_for_meta, sub))
      expect(result['subscribed_agents']).to eq('7')
      expect(result['fw-otel-acc-plan']).to eq('88')
    end

    it 'does not include organisation-id in metadata when organisation is absent' do
      acct = double('Account',
        id: 7,
        freshid_account_id: 1,
        organisation_domain: 'solo.freshservice.com',
        cloud_type: 'ITSM',
        organisation: nil
      )
      sub = double('Subscription', cmrr: 1, agent_limit: 1, subscription_plan_id: 1)
      result = JSON.parse(account_helper.send(:build_metadata, acct, sub))
      expect(result).not_to have_key('fw-otel-organisation-id')
    end

    it 'omits keys when cloud_type, cmrr, plan, and freshid are nil' do
      acct = double('Account',
        id: 7,
        freshid_account_id: nil,
        organisation_domain: 'acme.freshservice.com',
        cloud_type: nil,
        organisation: meta_organisation
      )
      sub = double('Subscription', subscription_plan_id: nil, cmrr: nil, agent_limit: 3)
      result = JSON.parse(account_helper.send(:build_metadata, acct, sub))
      expect(result).not_to have_key('account_type')
      expect(result).not_to have_key('fw-otel-acc-plan')
      expect(result).not_to have_key('mrr')
      expect(result['subscribed_agents']).to eq('3')
      expect(result).not_to have_key('fw-otel-freshid-account-id')
      expect(result['fw-otel-product-account-id']).to eq('7')
    end

    it 'omits fw-otel-organisation-domain when organisation_domain is nil (safe navigation)' do
      acct = double('Account',
        id: 1,
        freshid_account_id: 1,
        organisation_domain: nil,
        cloud_type: 'ITSM',
        organisation: meta_organisation
      )
      sub = double('Subscription', cmrr: 1, agent_limit: 1, subscription_plan_id: 1)
      result = JSON.parse(account_helper.send(:build_metadata, acct, sub))
      expect(result).not_to have_key('fw-otel-organisation-domain')
    end

    it 'omits fw-otel-product-account-id when account id is nil (safe navigation)' do
      acct = double('Account',
        id: nil,
        freshid_account_id: 1,
        organisation_domain: 'x.example.com',
        cloud_type: 'ITSM',
        organisation: meta_organisation
      )
      sub = double('Subscription', cmrr: 1, agent_limit: 1, subscription_plan_id: 1)
      result = JSON.parse(account_helper.send(:build_metadata, acct, sub))
      expect(result).not_to have_key('fw-otel-product-account-id')
    end
  end

  describe '#update_metadata' do
    it 'merges new fields into existing mapping JSON' do
      existing = { 'metadata' => '{"freshid_account_id":12345,"mrr":"100"}' }
      result = account_helper.send(:update_metadata, existing, { subscribed_agents: 5 })
      expect(JSON.parse(result)).to include(
        'freshid_account_id' => 12345,
        'mrr' => '100',
        'subscribed_agents' => '5'
      )
    end

    it 'starts from empty object when mapping metadata is blank' do
      existing = { 'id' => '1' }
      result = account_helper.send(:update_metadata, existing, { mrr: 42 })
      expect(JSON.parse(result)).to eq('mrr' => '42')
    end

    it 'applies value&.to_s so nil values stay nil in the merged hash' do
      existing = { 'metadata' => '{}' }
      result = account_helper.send(:update_metadata, existing, { note: nil })
      expect(JSON.parse(result)).to eq('note' => nil)
    end
  end

  describe '#build_extra_domains' do
    it 'builds extra domains from account portals' do
      setup_portals_mock(['https://portal.freshservice.com'])

      result = account_helper.send(:build_extra_domains, sample_account)
      expect(result).to eq(['https://portal.freshservice.com'])
    end

    it 'uses existing_mapping extraDomains when merging with portal URLs' do
      setup_portals_mock(['https://portal.freshservice.com'])
      alert_url = "https://a.#{Citadel::Constants::ALERT_MANAGEMENT_HOST_US}"
      existing = { 'extraDomains' => [alert_url] }
      result = account_helper.send(:build_extra_domains, sample_account, 'portal_url_update', existing)
      expect(result).to eq(['https://portal.freshservice.com', alert_url])
    end
  end

  describe '#handle_alert_management_domains' do
    let(:alerts_host) { Citadel::Constants::ALERT_MANAGEMENT_HOST_US }

    it 'returns only alert host URLs for portal_url_update' do
      alert_url = "https://p.#{alerts_host}"
      current = [alert_url, 'https://other.com']
      result = account_helper.send(:handle_alert_management_domains, sample_account, 'portal_url_update', current)
      expect(result).to eq([alert_url])
    end

    it 'keeps existing alert URLs when add_alert_management_domains and alerts already present' do
      alert_url = "https://keep.#{alerts_host}"
      result = account_helper.send(:handle_alert_management_domains, sample_account, 'add_alert_management_domains', [alert_url])
      expect(result).to eq([alert_url])
    end

    it 'returns empty list for remove_alert_management_domains' do
      result = account_helper.send(:handle_alert_management_domains, sample_account, 'remove_alert_management_domains', ["https://x.#{alerts_host}"])
      expect(result).to eq([])
    end

    it 'returns filtered alert URLs for unknown extra_domains_action (else branch)' do
      alert_url = "https://z.#{alerts_host}"
      result = account_helper.send(:handle_alert_management_domains, sample_account, 'unknown_action', [alert_url, 'https://normal.com'])
      expect(result).to eq([alert_url])
    end
  end

  describe '#get_alert_service_url' do
    let(:account_with_domain) { double('Account', id: 456, domain: 'myacct') }

    it 'uses bare US alerts host when pod maps to us' do
      allow(ShardMapping).to receive(:fetch_by_account_id).with(456).and_return(double(pod_info: 'poduseast1'))
      host = Citadel::Constants::ALERT_MANAGEMENT_HOST_US
      expect(account_helper.send(:get_alert_service_url, account_with_domain)).to eq("myacct.#{host}")
    end

    it 'prefixes regional subdomain when pod maps to non-us region' do
      allow(ShardMapping).to receive(:fetch_by_account_id).with(456).and_return(double(pod_info: 'podeuwest1'))
      host = Citadel::Constants::ALERT_MANAGEMENT_HOST_US
      expect(account_helper.send(:get_alert_service_url, account_with_domain)).to eq("myacct.eu.#{host}")
    end

    it 'uses nil pod key when ShardMapping has no row for account' do
      allow(ShardMapping).to receive(:fetch_by_account_id).with(456).and_return(nil)
      host = Citadel::Constants::ALERT_MANAGEMENT_HOST_US
      expect(account_helper.send(:get_alert_service_url, account_with_domain)).to eq("myacct..#{host}")
    end
  end

  describe '#find_existing_mapping' do
    let(:mappings_response) { { 'mappings' => [existing_mapping] } }
    let(:mock_response) { instance_double('Faraday::Response', body: mappings_response) }

    it 'finds existing mapping by tenant ID' do
      allow(mock_client).to receive(:get_mapping_by_tenant_id).with(sample_account.id).and_return(mock_response)
      result = account_helper.send(:find_existing_mapping, sample_account.id)
      expect(result).to eq(existing_mapping)
    end

    it 'returns nil when no mappings found' do
      empty_response = { 'mappings' => [] }
      allow(mock_client).to receive(:get_mapping_by_tenant_id).with(sample_account.id).and_return(instance_double('Faraday::Response', body: empty_response))
      result = account_helper.send(:find_existing_mapping, sample_account.id)
      expect(result).to be_nil
    end

    it 'returns nil when client returns nil' do
      allow(mock_client).to receive(:get_mapping_by_tenant_id).with(sample_account.id).and_return(nil)
      result = account_helper.send(:find_existing_mapping, sample_account.id)
      expect(result).to be_nil
    end

    it 'handles nil response body gracefully' do
      mock_response = instance_double('Faraday::Response', body: nil)
      allow(mock_client).to receive(:get_mapping_by_tenant_id).with(sample_account.id).and_return(mock_response)
      result = account_helper.send(:find_existing_mapping, sample_account.id)
      expect(result).to be_nil
    end
  end

  # Helper methods to reduce duplication
  def setup_account_mocks
    allow(Account).to receive(:fetch_by_id).with(sample_account.id).and_return(sample_account)
    allow(sample_account).to receive(:make_current).and_return(sample_account)
    allow(sample_account).to receive(:subscription_from_cache).and_return(sample_subscription)
    allow(sample_account).to receive(:features_included?).and_return(false)
    allow(Account).to receive(:current).and_return(sample_account)
  end

  def setup_portals_mock(portal_urls = [])
    mock_portals = double('portals')
    allow(mock_portals).to receive(:filter_map).and_return(portal_urls)
    allow(sample_account).to receive(:portals).and_return(mock_portals)
  end

  def expected_create_params
    meta = {
      'account_type' => 'ITSM',
      'mrr' => '5000',
      'subscribed_agents' => '10',
      'fw-otel-organisation-domain' => 'org.example.com',
      'fw-otel-product-name' => Citadel::Constants::PRODUCT,
      'fw-otel-product-account-id' => '123',
      'fw-otel-freshid-account-id' => '10001',
      'fw-otel-acc-plan' => '2',
      'fw-otel-organisation-id' => 9_988_776_655
    }.to_json
    {
      tenantId: sample_account.id.to_s,
      tenantDomain: sample_account.full_domain,
      targetShell: 'default',
      accountPlan: Subscription::CITADEL_SUBSCRIPTION_TYPES[sample_subscription.state],
      product: 'freshservice',
      metadata: meta,
      tenantShard: nil,
      extraDomains: []
    }
  end
end
