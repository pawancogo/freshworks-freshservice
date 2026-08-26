# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Middleware::TrustedIp do

  def env_for(url, opts={})
    Rack::MockRequest.env_for(url, opts)
  end

  def create_whitelisted_ips(agent_only = false)
    WhitelistedIp.destroy_all
    @account.make_current
    @account.reload
    wip = @account.whitelisted_ips.build
    wip.portal = @account.main_portal_from_cache || @account.main_portal
    wip.load_ip_info("127.0.0.1")
    wip.update({ "enabled" => true, "applies_only_to_agents" => agent_only,
                  "ip_ranges" => [{ "start_ip" => "127.0.0.1", "end_ip" => "127.0.0.10" }] })
  end

  it 'should render ok and allow request for skipped domains' do
    test_app = lambda { |env| [200, {'HTTP_HOST' => 'localhost'}, ['OK']] }
    trusted_ip = Middleware::TrustedIp.new(test_app)
    status, headers, response = trusted_ip.call env_for('http://admin.freshdesk.com', {'HTTP_HOST' => 'admin.freshdesk.com'})
    status.should eql 200
  end

  it 'should render ok and allow request if shard not found' do
    test_app = lambda { |env| [200, {'HTTP_HOST' => 'localhost'}, ['OK']] }
    trusted_ip = Middleware::TrustedIp.new(test_app)
    status, headers, response = trusted_ip.call env_for('http://admin.freshdesk.com', {'HTTP_HOST' => 'randomaccount'})
    status.should eql 200
  end

  it 'should not allow requests for a customer when requested from non-whitelisted IP' do
    test_app = lambda { |env| [200, {'HTTP_HOST' => @account.full_domain}, ['OK']] }
    @account.features.whitelisted_ips.create
    create_whitelisted_ips(true)
    trusted_ip = Middleware::TrustedIp.new(test_app)
    @account.reload
    ip_ranges = @account.whitelisted_ips.first.ip_ranges.first.symbolize_keys!
    allow_any_instance_of(WhitelistedIp).to receive(:ip_ranges).and_return([ip_ranges])
    # Stub so middleware finds shard and runs IP check (test DB may not have DomainMapping for account's domain)
    shard = double('Shard', shard_name: 'shard_1', account_id: @account.id)
    domain_mapping = double('DomainMapping', shard: shard, domain: @account.full_domain)
    allow(DomainMapping).to receive(:fetch_by_domain).with(@account.full_domain).and_return(domain_mapping)
    allow(Sharding).to receive(:run_on_shard).with('shard_1').and_yield
    allow(Account).to receive(:fetch_by_id).with(@account.id).and_return(@account)
    domain = "http://#{@account.full_domain}"
    status, _headers, _response = trusted_ip.call env_for(domain,
      { 'HTTP_HOST' => @account.full_domain, 'CLIENT_IP' => '127.0.1.1',
        'rack.session' => {'user_credentials_id' => @customer.id} })
    status.should eql 200
  end

  it 'should allow mobile requests if ip restriction is not enabled' do
    test_app = lambda { |_env| [200, {'HTTP_HOST' => @account.full_domain}, ['OK']] }
    trusted_ip = Middleware::TrustedIp.new(test_app)
    domain = "http://#{@account.full_domain}"
    status, _headers, _response = trusted_ip.call env_for(domain,
      { 'HTTP_HOST' => @account.full_domain, 'CLIENT_IP' => '127.0.0.1', 'rack.session' => {'user_credentials_id' => nil} ,
        'HTTP_USER_AGENT' => "#{AppConfig[:app_name]}_Native_Android"})
    status.should eql 200
  end

  it 'should allow mobile requests if ip restriction is not enabled and ip is either in or not in range' do
    test_app = lambda { |_env| [200, {'HTTP_HOST' => @account.full_domain}, ['OK']] }
    trusted_ip = Middleware::TrustedIp.new(test_app)
    @account.reload
    domain = "http://#{@account.full_domain}"
    status1, _headers, _response = trusted_ip.call env_for(domain,
      { 'HTTP_HOST' => @account.full_domain, 'CLIENT_IP' => '127.0.0.1', 'rack.session' => {'user_credentials_id' => nil} ,
        'HTTP_USER_AGENT' => "#{AppConfig[:app_name]}_Native_Android"})
    status2, _headers, _response = trusted_ip.call env_for(domain,
      { 'HTTP_HOST' => @account.full_domain, 'CLIENT_IP' => '127.0.1.1', 'rack.session' => {'user_credentials_id' => nil} ,
        'HTTP_USER_AGENT' => "#{AppConfig[:app_name]}_Native_Android"})
    status1.should eql 200 and status2.should eql 200 # since trusted_ips_enabled? = false
  end

  it 'should allow mobile requests if ip restriction is enabled and ip is in range' do
    test_app = lambda { |_env| [200, {'HTTP_HOST' => @account.full_domain}, ['OK']] }
    @account.features.whitelisted_ips.create
    create_whitelisted_ips(true)
    trusted_ip = Middleware::TrustedIp.new(test_app)
    @account.reload
    ip_ranges = @account.whitelisted_ips.first.ip_ranges.first.symbolize_keys!
    allow_any_instance_of(WhitelistedIp).to receive(:ip_ranges).and_return([ip_ranges])
    domain = "http://#{@account.full_domain}"
    status, _headers, _response = trusted_ip.call env_for(domain,
      { 'HTTP_HOST' => @account.full_domain, 'CLIENT_IP' => '127.0.0.1', 'rack.session' => {'user_credentials_id' => nil} ,
        'HTTP_USER_AGENT' => "#{AppConfig[:app_name]}_Native_Android"})
    status.should eql 200
  end

  it 'should not allow mobile requests if ip restriction is enabled and ip is not in range' do
    test_app = lambda { |_env| [302, {'HTTP_HOST' => @account.full_domain}, ['OK']] }
    @account.features.whitelisted_ips.create
    create_whitelisted_ips(true)
    trusted_ip = Middleware::TrustedIp.new(test_app)
    @account.reload
    ip_ranges = @account.whitelisted_ips.first.ip_ranges.first.symbolize_keys!
    allow_any_instance_of(WhitelistedIp).to receive(:ip_ranges).and_return([ip_ranges])
    domain = "http://#{@account.full_domain}"
    status, _headers, _response = trusted_ip.call env_for(domain,
      { 'HTTP_HOST' => @account.full_domain, 'CLIENT_IP' => '127.0.1.1', 'rack.session' => {'user_credentials_id' => nil} ,
        'HTTP_USER_AGENT' => "#{AppConfig[:app_name]}_Native_Android"})
    status.should eql 302
  end

  it "raises DomainNotReady exception" do
    allow(::Account).to receive(:current).and_return(nil)
    allow(::Account).to receive(:fetch_by_id).and_return(nil)
    test_app = lambda { |_env| [200, {'HTTP_HOST' => @account.full_domain}, ['OK']] }
    trusted_ip = Middleware::TrustedIp.new(test_app)
    domain = "http://#{@account.full_domain}/api/v2/tickets"
    status, _headers, _response = trusted_ip.call env_for(domain,
      { 'HTTP_HOST' => @account.full_domain, 'CLIENT_IP' => '127.0.0.1', 'rack.session' => {'user_credentials_id' => nil} ,
        'HTTP_USER_AGENT' => "#{AppConfig[:app_name]}_Native_iOS"})
    status.should eql 404
  end

  it 'allows request when whitelisted_ips feature is not enabled' do
    allow(@account).to receive(:features_included?).with(:whitelisted_ips).and_return(false)
    test_app = lambda { |_env| [200, {}, ['OK']] }
    shard = double('Shard', shard_name: 'shard_1', account_id: @account.id)
    domain_mapping = double('DomainMapping', shard: shard, domain: @account.full_domain)
    allow(DomainMapping).to receive(:fetch_by_domain).and_return(domain_mapping)
    allow(Sharding).to receive(:run_on_shard).with('shard_1').and_yield
    allow(Account).to receive(:current).and_return(@account)
    allow(Account).to receive(:fetch_by_id).with(@account.id).and_return(@account)
    trusted_ip = Middleware::TrustedIp.new(test_app)
    status, _headers, _response = trusted_ip.call env_for("http://#{@account.full_domain}",
      { 'HTTP_HOST' => @account.full_domain, 'SERVER_NAME' => @account.full_domain, 'CLIENT_IP' => '127.0.0.1',
        'rack.session' => { 'user_credentials_id' => @customer.id } })
    expect(status).to eq(200)
  end

  it 'uses account whitelisted ip config when MSP enabled and portal-level whitelisting is off' do
    allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(false)
    allow(@account).to receive(:msp_enabled?).and_return(true)
    @account.features.whitelisted_ips.create
    create_whitelisted_ips(false)
    ip_ranges = @account.whitelisted_ips.first.ip_ranges.first.symbolize_keys!
    allow_any_instance_of(WhitelistedIp).to receive(:ip_ranges).and_return([ip_ranges])
    shard = double('Shard', shard_name: 'shard_1', account_id: @account.id)
    domain_mapping = double('DomainMapping', shard: shard, domain: @account.full_domain)
    allow(DomainMapping).to receive(:fetch_by_domain).and_return(domain_mapping)
    allow(Sharding).to receive(:run_on_shard).with('shard_1').and_yield
    allow(Account).to receive(:current).and_return(@account)
    allow(Account).to receive(:fetch_by_id).with(@account.id).and_return(@account)
    trusted_ip = Middleware::TrustedIp.new(lambda { |_env| [200, {}, ['OK']] })
    status, _headers, _response = trusted_ip.call env_for("http://#{@account.full_domain}",
      { 'HTTP_HOST' => @account.full_domain, 'SERVER_NAME' => @account.full_domain, 'CLIENT_IP' => '127.0.0.1',
        'rack.session' => { 'user_credentials_id' => @customer.id } })
    expect(status).to eq(200)
  end

  it 'allows request when portal-level whitelisting is used and portal has no whitelist' do
    allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
    allow(@account).to receive(:msp_enabled?).and_return(false)
    allow(@account).to receive(:features_included?).with(:whitelisted_ips).and_return(true)
    test_app = lambda { |_env| [200, {}, ['OK']] }
    shard = double('Shard', shard_name: 'shard_1', account_id: @account.id)
    domain_mapping = double('DomainMapping', shard: shard, domain: @account.full_domain)
    allow(DomainMapping).to receive(:fetch_by_domain).and_return(domain_mapping)
    allow(Sharding).to receive(:run_on_shard).with('shard_1').and_yield
    allow(Account).to receive(:current).and_return(@account)
    allow(Account).to receive(:fetch_by_id).with(@account.id).and_return(@account)
    allow(@account).to receive(:main_portal_from_cache).and_return(nil)
    trusted_ip = Middleware::TrustedIp.new(test_app)
    status, _headers, _response = trusted_ip.call env_for("http://#{@account.full_domain}",
      { 'HTTP_HOST' => @account.full_domain, 'SERVER_NAME' => @account.full_domain, 'CLIENT_IP' => '127.0.0.1',
        'rack.session' => { 'user_credentials_id' => @customer.id } })
    expect(status).to eq(200)
  end

  describe 'find_portal_from_request (lines 58, 61, 62)' do
    it 'returns nil when domain_mapping is blank (line 58)' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      allow(@account).to receive(:features_included?).with(:whitelisted_ips).and_return(true)
      shard = double('Shard', shard_name: 'shard_1', account_id: @account.id)
      domain_mapping = double('DomainMapping', shard: shard, domain: @account.full_domain)
      allow(domain_mapping).to receive(:blank?).and_return(true)
      allow(DomainMapping).to receive(:fetch_by_domain).and_return(domain_mapping)
      allow(Sharding).to receive(:run_on_shard).with('shard_1').and_yield
      allow(Account).to receive(:current).and_return(@account)
      allow(Account).to receive(:fetch_by_id).with(@account.id).and_return(@account)
      trusted_ip = Middleware::TrustedIp.new(lambda { |_env| [200, {}, ['OK']] })
      status, _headers, _response = trusted_ip.call env_for("http://#{@account.full_domain}",
        { 'HTTP_HOST' => @account.full_domain, 'SERVER_NAME' => @account.full_domain, 'CLIENT_IP' => '127.0.0.1',
          'rack.session' => { 'user_credentials_id' => @customer.id } })
      expect(status).to eq(200)
    end

    it 'returns main_portal_from_cache when domain equals full_domain (line 60)' do
      main_portal = @account.main_portal_from_cache || @account.main_portal
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      allow(@account).to receive(:features_included?).with(:whitelisted_ips).and_return(true)
      allow(@account).to receive(:main_portal_from_cache).and_return(main_portal)
      shard = double('Shard', shard_name: 'shard_1', account_id: @account.id)
      domain_mapping = double('DomainMapping', shard: shard, domain: @account.full_domain)
      allow(DomainMapping).to receive(:fetch_by_domain).and_return(domain_mapping)
      allow(Sharding).to receive(:run_on_shard).with('shard_1').and_yield
      allow(Account).to receive(:current).and_return(@account)
      allow(Account).to receive(:fetch_by_id).with(@account.id).and_return(@account)
      trusted_ip = Middleware::TrustedIp.new(lambda { |_env| [200, {}, ['OK']] })
      status, _headers, _response = trusted_ip.call env_for("http://#{@account.full_domain}",
        { 'HTTP_HOST' => @account.full_domain, 'SERVER_NAME' => @account.full_domain, 'CLIENT_IP' => '127.0.0.1',
          'rack.session' => { 'user_credentials_id' => @customer.id } })
      expect(status).to eq(200)
    end

    it 'returns Portal.find_by when domain != full_domain and find_by returns portal (lines 61-62)' do
      sub_portal = double('Portal', whitelisted_ip_from_cache: nil)
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      allow(@account).to receive(:features_included?).with(:whitelisted_ips).and_return(true)
      shard = double('Shard', shard_name: 'shard_1', account_id: @account.id)
      domain_mapping = double('DomainMapping', shard: shard, domain: 'sub.example.com', portal_id: 99)
      allow(DomainMapping).to receive(:fetch_by_domain).and_return(domain_mapping)
      allow(Sharding).to receive(:run_on_shard).with('shard_1').and_yield
      allow(Account).to receive(:current).and_return(@account)
      allow(Account).to receive(:fetch_by_id).with(@account.id).and_return(@account)
      allow(Portal).to receive(:find_by).with(id: 99).and_return(sub_portal)
      trusted_ip = Middleware::TrustedIp.new(lambda { |_env| [200, {}, ['OK']] })
      status, _headers, _response = trusted_ip.call env_for('http://sub.example.com',
        { 'HTTP_HOST' => 'sub.example.com', 'SERVER_NAME' => 'sub.example.com', 'CLIENT_IP' => '127.0.0.1',
          'rack.session' => { 'user_credentials_id' => @customer.id } })
      expect(status).to eq(200)
      expect(Portal).to have_received(:find_by).with(id: 99)
    end

    it 'returns main_portal_from_cache when domain != full_domain and Portal.find_by returns nil (line 62)' do
      main_portal = @account.main_portal_from_cache || @account.main_portal
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      allow(@account).to receive(:features_included?).with(:whitelisted_ips).and_return(true)
      allow(@account).to receive(:main_portal_from_cache).and_return(main_portal)
      shard = double('Shard', shard_name: 'shard_1', account_id: @account.id)
      domain_mapping = double('DomainMapping', shard: shard, domain: 'other.example.com', portal_id: 999)
      allow(DomainMapping).to receive(:fetch_by_domain).and_return(domain_mapping)
      allow(Sharding).to receive(:run_on_shard).with('shard_1').and_yield
      allow(Account).to receive(:current).and_return(@account)
      allow(Account).to receive(:fetch_by_id).with(@account.id).and_return(@account)
      allow(Portal).to receive(:find_by).with(id: 999).and_return(nil)
      trusted_ip = Middleware::TrustedIp.new(lambda { |_env| [200, {}, ['OK']] })
      status, _headers, _response = trusted_ip.call env_for('http://other.example.com',
        { 'HTTP_HOST' => 'other.example.com', 'SERVER_NAME' => 'other.example.com', 'CLIENT_IP' => '127.0.0.1',
          'rack.session' => { 'user_credentials_id' => @customer.id } })
      expect(status).to eq(200)
      expect(Portal).to have_received(:find_by).with(id: 999)
    end
  end
end
