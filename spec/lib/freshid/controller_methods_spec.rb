# frozen_string_literal: true
require 'spec_helper'

class ControllerMethodsClass
  extend Freshid::ControllerMethods

  def self.current_portal
    Portal.new({name: 'Sample Portal'})
  end
end

describe Freshid::ControllerMethods do

  it 'should get slug from entry point url' do
    entry_point_url = 'http://xyz.freshservice.com/3463533'
    slug = ControllerMethodsClass.get_slug_from_entry_point(entry_point_url)
    Rails.logger.info("Slug:- #{slug}")
    expect(slug).to eql('3463533')
  end

  it 'should return nil when target portal is not present' do
    allow_any_instance_of(Account).to receive(:mode).and_return('msp')
    allow_any_instance_of(Portal).to receive(:portal_url).and_return(nil)

    result = ControllerMethodsClass.get_target_portal
    expect(result).to be_nil
  end

  it 'returns nil when er signup complete suppress target portal redis key is present' do
    account = instance_double(Account, id: 42)
    allow(Account).to receive(:current).and_return(account)
    allow(BaseRedis).to receive(:key_exists?).with(
      Redis::RedisKeys.key(:er_signup_complete_suppress_target_portal, 42)
    ).and_return(true)

    result = ControllerMethodsClass.get_target_portal
    expect(result).to be_nil
  end

  it 'should return schema + target portal when target portal is present' do
    allow_any_instance_of(Account).to receive(:mode).and_return('msp')
    allow_any_instance_of(Portal).to receive(:portal_url).and_return('example.com')
    allow(Rails.env).to receive(:test?).and_return(true)
    allow(Rails.env).to receive(:development?).and_return(false)

    result = ControllerMethodsClass.get_target_portal
    expect(result).to eq('http://example.com')
  end

  it 'should use https schema in production environment' do
    allow_any_instance_of(Account).to receive(:mode).and_return('msp')
    allow_any_instance_of(Portal).to receive(:portal_url).and_return('example.com')
    allow(Rails.env).to receive(:test?).and_return(false)
    allow(Rails.env).to receive(:development?).and_return(false)

    result = ControllerMethodsClass.get_target_portal
    expect(result).to eq('https://example.com')
  end

  it 'should use http schema in development environment' do
    allow_any_instance_of(Account).to receive(:mode).and_return('msp')
    allow_any_instance_of(Portal).to receive(:portal_url).and_return('example.com')
    allow(Rails.env).to receive(:test?).and_return(false)
    allow(Rails.env).to receive(:development?).and_return(true)

    result = ControllerMethodsClass.get_target_portal
    expect(result).to eq('http://example.com')
  end

  it 'should return account full domain for main portal' do
    allow_any_instance_of(Account).to receive(:mode).and_return('msp')
    allow_any_instance_of(Account).to receive(:full_domain).and_return('account.com')
    allow_any_instance_of(Portal).to receive(:main_portal?).and_return(true)
    allow_any_instance_of(Portal).to receive(:portal_url).and_return('example.com')
    allow(Rails.env).to receive(:test?).and_return(false)
    allow(Rails.env).to receive(:development?).and_return(false)

    result = ControllerMethodsClass.get_target_portal
    expect(result).to eq('https://account.com')
  end
end
describe "#authenticate_with_freshid" do
  let(:controller_class) do
    Class.new do
      include Freshid::ControllerMethods
      include RSpec::Mocks::ExampleMethods

      attr_accessor :session, :flash, :request
      attr_reader :redirected_to

      def initialize
        @session = {}
        @flash = {}
        @request = double(original_fullpath: '/test_path', host: 'test.example.com')
      end

      def redirect_to(url)
        @redirected_to = url
      end

      def current_account
        double(full_domain: 'test.example.com', freshid_account_id: 123)
      end

      def freshid_logout_url
        'http://logout.url'
      end

      def current_portal
        double(slug: 'test_portal', default_sso_url: nil, host: 'test_portal_host')
      end

      def account
        current_account
      end

      def freshid_authorize_callback_url(options = {})
        "http://callback.url#{options[:params] ? "?#{options[:params].to_query}" : ""}"
      end
    end
  end

  let(:controller) { controller_class.new }

  before do
    allow(controller).to receive(:freshid_org_v2_enabled?).and_return(false)
    allow(controller).to receive(:freshid_authorize).and_return('http://freshid.authorize.url')
    allow(controller).to receive(:get_target_portal).and_return(nil)
  end

  it 'should set flash message in session' do
    controller.flash[:notice] = 'Test notice'
    controller.authenticate_with_freshid
    expect(controller.session[:flash_message]).to eq('Test notice')
  end

  it 'should set failure return path in session' do
    controller.authenticate_with_freshid
    expect(controller.session[:freshid_auth_failure_return_to]).to eq('/test_path?fl=1')
  end

  it 'should set correct failure return path when original path already has query params' do
    allow(controller.request).to receive(:original_fullpath).and_return('/test_path?param=value')
    controller.authenticate_with_freshid
    expect(controller.session[:freshid_auth_failure_return_to]).to eq('/test_path?param=value&fl=1')
  end

  it 'should redirect to freshid authorize when freshid_org_v2_enabled is false' do
    controller.authenticate_with_freshid
    expect(controller.redirected_to).to eq('http://freshid.authorize.url')
  end

  context 'when freshid_org_v2_enabled is true' do
    before do
      allow(controller).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow(Freshid::V2::UrlGenerator).to receive(:freshid_authorize).and_return('http://v2.freshid.authorize.url')
    end

    it 'should redirect to Freshid::V2::UrlGenerator.freshid_authorize' do
      controller.authenticate_with_freshid
      expect(controller.redirected_to).to eq('http://v2.freshid.authorize.url')
    end

    it 'should set initiate_login in session when sso is true' do
      controller.authenticate_with_freshid(true)
      expect(controller.session[:initiate_login]).to be true
    end

    it 'should not set initiate_login in session when sso is false' do
      controller.authenticate_with_freshid(false)
      expect(controller.session[:initiate_login]).to be_nil
    end

    it 'should include target_portal in options if available' do
      allow(controller).to receive(:get_target_portal).and_return('http://target.portal')
      expect(Freshid::V2::UrlGenerator).to receive(:freshid_authorize) do |_redirect_uri, _account_url, _sso_flag, _account_id, _portal_slug, options|
        expect(options[:target_portal]).to eq('http://target.portal')
        'http://v2.freshid.authorize.url'
      end
      controller.authenticate_with_freshid
    end
  end
end
describe "#redirect_to_freshid_login" do
  let(:controller_class) do
    Class.new do
      include Freshid::ControllerMethods
      include RSpec::Mocks::ExampleMethods

      attr_accessor :session, :flash, :request
      attr_reader :redirected_to

      def initialize
        @session = {}
        @flash = {}
        @request = double(original_fullpath: '/test_path', host: 'test.example.com')
      end

      def redirect_to(url)
        @redirected_to = url
      end

      def current_account
        double(full_domain: 'test.example.com', freshid_account_id: 123)
      end

      def freshid_logout_url
        'http://logout.url'
      end

      def current_portal
        @current_portal ||= double(
          slug: 'test_portal',
          default_sso_url: nil,
          host: 'test_portal_host',
          main_portal: true,
          preferences: {},
          build_entrypoint_url: 'http://entrypoint.url'
        )
      end

      def account
        current_account
      end

      def freshid_authorize_callback_url(options = {})
        "http://callback.url#{options[:params] ? "?#{options[:params].to_query}" : ""}"
      end
    end
  end

  let(:controller) { controller_class.new }

  before do
    allow(controller).to receive(:freshid_enabled?).and_return(false)
    allow(controller).to receive(:freshid_org_v2_enabled?).and_return(false)
    allow(controller).to receive(:get_target_portal).and_return(nil)
    allow(controller).to receive(:generate_authorize_callback_url).and_return('http://generated.callback.url')
    allow(controller).to receive(:generate_default_sso_url).and_return('http://default.sso.url')
  end

  context 'when freshid is enabled' do
    before do
      allow(controller).to receive(:freshid_enabled?).and_return(true)
      allow(Freshid::Config).to receive(:login_url).and_return('http://freshid.login.url')
    end

    it 'should redirect to Freshid::Config login_url' do
      controller.redirect_to_freshid_login
      expect(controller.redirected_to).to eq('http://freshid.login.url')
    end

    it 'should pass options to login_url' do
      options = { test_option: 'value' }
      expect(Freshid::Config).to receive(:login_url).with('http://generated.callback.url', 'http://logout.url', options)
      controller.redirect_to_freshid_login(options)
    end
  end

  context 'when freshid_org_v2 is enabled' do
    before do
      allow(controller).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow(Freshid::V2::UrlGenerator).to receive(:login_url).and_return('http://v2.login.url')
    end

    it 'should set fid_account_id and show_login in options' do
      expect(Freshid::V2::UrlGenerator).to receive(:login_url) do |_callback_url, options|
        expect(options[:fid_account_id]).to eq(123)
        expect(options[:show_login]).to be true
        'http://v2.login.url'
      end
      controller.redirect_to_freshid_login
    end

    it 'should include target_portal in options if available' do
      allow(controller).to receive(:get_target_portal).and_return('http://target.portal')
      expect(Freshid::V2::UrlGenerator).to receive(:login_url) do |_callback_url, options|
        expect(options[:target_portal]).to eq('http://target.portal')
        'http://v2.login.url'
      end
      controller.redirect_to_freshid_login
    end

    it 'should redirect to default_sso_url if present and not skipping sso redirection' do
      allow(controller.current_portal).to receive(:default_sso_url).and_return('http://sso.url')
      controller.redirect_to_freshid_login
      expect(controller.redirected_to).to eq('http://default.sso.url')
    end

    it 'should not redirect to default_sso_url if skip_sso_redirection is true' do
      allow(controller.current_portal).to receive(:default_sso_url).and_return('http://sso.url')
      controller.redirect_to_freshid_login(skip_sso_redirection: true)
      expect(controller.redirected_to).to_not eq('http://default.sso.url')
    end

    context 'when entrypoint id is not present' do
      before do
        allow(controller.current_portal).to receive(:preferences).and_return({ freshid_portal: { entrypoint: { id: nil } } })
      end

      it 'should redirect to Freshid::V2::UrlGenerator login_url' do
        controller.redirect_to_freshid_login
        expect(controller.redirected_to).to eq('http://v2.login.url')
      end
    end

    context 'when entrypoint id is present' do
      before do
        allow(controller.current_portal).to receive(:preferences).and_return({ freshid_portal: { entrypoint: { id: 'entry123' } } })
        allow(controller.current_portal).to receive(:build_entrypoint_url).and_return('http://custom.entrypoint.url')
      end

      it 'should redirect to custom entrypoint url' do
        controller.redirect_to_freshid_login
        expect(controller.redirected_to).to eq('http://custom.entrypoint.url')
      end

      it 'should append mobile_login to redirect_uri if present' do
        expect(controller.current_portal).to receive(:build_entrypoint_url) do |redirect_uri, _options|
          expect(redirect_uri).to eq('http://generated.callback.url?mobile_login=true')
          'http://custom.entrypoint.url'
        end
        controller.redirect_to_freshid_login(mobile_login: true)
      end
    end
  end
end
describe "#generate_default_sso_url" do
  let(:controller_class) do
    Class.new do
      include Freshid::ControllerMethods
      include RSpec::Mocks::ExampleMethods

      attr_accessor :session, :request

      def initialize
        @session = {}
        @request = double(host: 'test.example.com')
      end

      def current_account
        double(freshid_account_id: 12345, full_domain: 'test.example.com')
      end

      def account
        current_account
      end

      def current_portal
        double(default_sso_url: 'https://sso.freshid.com/login', slug: 'test_portal')
      end

      def freshid_authorize_callback_url(options = {})
        "http://callback.url#{options[:params] ? "?#{options[:params].to_query}" : ""}"
      end
    end
  end

  let(:controller) { controller_class.new }

  before do
    stub_const("FRESHID_V2_CLIENT_ID", "client123")
    allow(controller).to receive(:get_target_portal).and_return(nil)
    allow(controller).to receive(:freshid_org_v2_enabled?).and_return(true)
  end

  it 'should build URL with correct host and path' do
    url = controller.generate_default_sso_url
    uri = URI.parse(url)
    expect(uri.scheme).to eq('https')
    expect(uri.host).to eq('sso.freshid.com')
    expect(uri.path).to eq('/login')
  end

  it 'should include client_id in query params' do
    url = controller.generate_default_sso_url
    query_params = URI.decode_www_form(URI.parse(url).query).to_h
    expect(query_params['client_id']).to eq('client123')
  end

  it 'should include redirect_uri in query params' do
    expect(controller).to receive(:generate_authorize_callback_url).and_return('http://test.callback.url')
    url = controller.generate_default_sso_url
    query_params = URI.decode_www_form(URI.parse(url).query).to_h
    expect(query_params['redirect_uri']).to eq('http://test.callback.url')
  end

  it 'should include account_id in query params' do
    url = controller.generate_default_sso_url
    query_params = URI.decode_www_form(URI.parse(url).query).to_h
    expect(query_params['account_id']).to eq('12345')
  end

  it 'should include target_portal in options if available' do
    allow(controller).to receive(:get_target_portal).and_return('http://target.portal')
    url = controller.generate_default_sso_url
    query_params = URI.decode_www_form(URI.parse(url).query).to_h
    expect(query_params['target_portal']).to eq('http://target.portal')
  end
end

describe '#set_portal_authorization_cookie' do
  let(:controller_class) do
    Class.new do
      include Freshid::ControllerMethods
      attr_accessor :cookies
      def initialize
        @cookies = {}
      end
    end
  end

  let(:controller) { controller_class.new }
  let(:account)    { double('Account') }

  before { allow(Account).to receive(:current).and_return(account) }

  context 'when multiple_portals_itsm_enabled? is true and a secondary portal exists' do
    before do
      allow(account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow(Portal).to receive(:secondary_portal_exists?).and_return(true)
    end

    it 'sets the portal_authorization cookie to true' do
      controller.set_portal_authorization_cookie
      expect(controller.cookies[:portal_authorization]).to eq(true)
    end
  end

  context 'when multiple_portals_itsm_enabled? is false' do
    before { allow(account).to receive(:multiple_portals_itsm_enabled?).and_return(false) }

    it 'does not set the cookie when it is absent' do
      controller.set_portal_authorization_cookie
      expect(controller.cookies).not_to have_key(:portal_authorization)
    end

    it 'clears the cookie to false when it was previously set' do
      controller.cookies[:portal_authorization] = true
      controller.set_portal_authorization_cookie
      expect(controller.cookies[:portal_authorization]).to eq(false)
    end
  end

  context 'when multiple_portals_itsm_enabled? is true but no secondary portal exists' do
    before do
      allow(account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow(Portal).to receive(:secondary_portal_exists?).and_return(false)
    end

    it 'does not set the cookie when it is absent' do
      controller.set_portal_authorization_cookie
      expect(controller.cookies).not_to have_key(:portal_authorization)
    end

    it 'clears the cookie to false when it was previously set' do
      controller.cookies[:portal_authorization] = true
      controller.set_portal_authorization_cookie
      expect(controller.cookies[:portal_authorization]).to eq(false)
    end
  end
end
