# frozen_string_literal: true

require 'spec_helper'

class DummyClass
  include GoogleLoginHelper
  include GoogleOauth

  def flash
    @flash ||= {}
  end

  def render(template)
    @rendered_template = template
  end

  attr_reader :rendered_template, :gadget_error

  def set_domain(r_domain)
    @request_domain = r_domain
  end

  def login_account
    @account
  end

  def set_gadget_error(error)
    @gadget_error = error
  end
end

RSpec.describe GoogleLoginHelper, type: :helper do
  let(:dummy_class) { DummyClass.new }

  before do
    @auth_hash = {
      'uid' => '12345',
      'info' => { 'name' => 'John Doe', 'email' => 'john.doe@example.com' },
      'credentials' => double('token' => 'token123'),
      'extra' => { 'raw_info' => { 'hd' => 'example.com' } }
    }
    allow(dummy_class).to receive(:request)
      .and_return(OpenStruct.new('env' => { 'omniauth.auth' => @auth_hash }, 'host_with_port' => 'host_with_port'))
  end

  describe '#uid' do
    it 'returns the uid from the auth hash' do
      expect(dummy_class.uid).to eq('12345')
    end
  end

  describe '#name' do
    it 'returns the name from the auth hash' do
      expect(dummy_class.name).to eq('John Doe')
    end
  end

  describe '#email' do
    it 'returns the email from the auth hash' do
      expect(dummy_class.email).to eq('john.doe@example.com')
    end
  end

  describe '#access_token' do
    it 'returns the access token from the auth hash' do
      expect(dummy_class.access_token).to eq('token123')
    end
  end

  describe '#request_domain' do
    it 'returns the request domain from the auth hash' do
      expect(dummy_class.request_domain).to eq('example.com')
    end

    it 'returns the request domain if already present' do
      dummy_class.set_domain('sample.com')
      expect(dummy_class.request_domain).to eq('sample.com')
    end
  end

  describe '#construct_google_auth_url' do
    let(:oauth_keys) do
      {
        'consumer_token' => 'consumer_token123',
        'callback' => 'http://example.com/callback',
        'options' => { 'scope' => 'email profile' }
      }
    end

    before do
      allow(Integrations::OauthHelper).to receive(:get_oauth_keys).and_return(oauth_keys)
      allow(dummy_class).to receive(:current_account).and_return(OpenStruct.new(full_domain: 'example.com'))
      allow(dummy_class).to receive(:fetch_portal_url).and_return('http://example.com/portal')
    end

    it 'constructs the google auth url with sendHost as true' do
      expected_url = 'https://accounts.google.com/o/oauth2/auth?response_type=code&client_id=consumer_token123&redirect_uri=http://example.com/callback&scope=email+profile&state=full_domain%3Dexample.com%26portal_url%3Dhttp://example.com/portal%26mode%3D1'
      expect(dummy_class.construct_google_auth_url(true, 'google')).to eq(expected_url)
    end

    it 'constructs the google auth url with sendHost as false' do
      expected_url = 'https://accounts.google.com/o/oauth2/auth?response_type=code&client_id=consumer_token123&redirect_uri=http://example.com/callback&scope=email+profile&state=mode%3D1'
      expect(dummy_class.construct_google_auth_url(false, 'google')).to eq(expected_url)
    end
  end

  describe '#find_account_by_google_domain' do
    let(:google_domain) { double('GoogleDomain', account_id: 1) }

    it 'returns nil if google domain is blank' do
      expect(dummy_class.find_account_by_google_domain('')).to be_nil
    end

    it 'returns account_id if google domain exists' do
      allow(GoogleDomain).to receive(:find_by).with(domain: 'example.com').and_return(google_domain)
      expect(dummy_class.find_account_by_google_domain('example.com')).to eq(1)
    end

    it 'returns nil if google domain does not exist' do
      allow(GoogleDomain).to receive(:find_by).with(domain: 'example.com').and_return(nil)
      expect(dummy_class.find_account_by_google_domain('example.com')).to be_nil
    end
  end

  describe '#create_account_user' do
    before do
      allow(dummy_class).to receive(:request_domain).and_return('example.com')
      allow(dummy_class).to receive(:name).and_return('John Doe')
      allow(dummy_class).to receive(:email).and_return('john.doe@example.com')
      allow(dummy_class).to receive(:uid).and_return('12345')
    end

    it 'creates account and user if request_domain is present' do
      expect(dummy_class).to receive(:render).with('google_signup/signup_google')
      dummy_class.create_account_user
    end

    it 'renders error if request_domain is not present' do
      allow(dummy_class).to receive(:request_domain).and_return(nil)
      allow(dummy_class).to receive_message_chain(:flash, :now).and_return(dummy_class.flash)
      expect(dummy_class).to receive(:render).with('google_signup/signup_google_error')
      dummy_class.create_account_user
    end
  end

  describe '#verify_domain_user' do
    let(:login_account) { double('Account', id: 1) }
    let(:domain_user) { double('User', id: 1, email: 'john.doe@example.com', agent?: true) }

    before do
      allow(dummy_class).to receive(:login_account).and_return(login_account)
      allow(dummy_class).to receive(:has_signup_permission?).and_return(true)
      allow(login_account).to receive_message_chain(:user_emails, :user_for_email).and_return(domain_user)
      allow(login_account).to receive(:restricted_helpdesk?).and_return(false)
      allow(dummy_class).to receive(:create_user).and_return(domain_user)
      allow(dummy_class).to receive(:create_auth).and_return(true)
      allow(dummy_class).to receive(:make_user_active).with(domain_user).and_return(true)
    end

    it 'returns domain user if already exists' do
      allow(dummy_class).to receive(:has_valid_domain?).and_return(true)
      expect(dummy_class.verify_domain_user).to eq(domain_user)
    end

    it 'creates and returns domain user if not exists and has valid domain' do
      allow(login_account).to receive_message_chain(:user_emails, :user_for_email).and_return(nil)
      expect(dummy_class.verify_domain_user).to eq(domain_user)
    end

    it 'when valid domain is not present' do
      allow(login_account).to receive_message_chain(:user_emails, :user_for_email).and_return(nil)
      allow(dummy_class).to receive(:has_valid_domain).and_return(false)
      expect(dummy_class.verify_domain_user).to eq(domain_user)
    end
  end

  describe '#google_gadget_auth' do
    let(:login_account) { double('Account', id: 1) }
    let(:domain_user) { double('User', id: 1, email: 'john.doe@example.com', agent?: true) }
    let(:google_viewer_id_hash) { 'viewer_id_hash' }

    before do
      allow(dummy_class).to receive(:login_account).and_return(login_account)
      allow(login_account).to receive_message_chain(:user_emails,
                                                    :user_for_email).with('john.doe@example.com').and_return(domain_user)
      allow(dummy_class).to receive(:verify_gadget_user).with(domain_user).and_return(true)
      allow(dummy_class).to receive(:verify_gadget_viewer_id).with(google_viewer_id_hash, domain_user).and_return(true)
      allow(dummy_class).to receive(:create_auth).with(domain_user, '12345', login_account.id).and_return(true)
    end

    it 'verifies and authenticates gadget user' do
      expect(dummy_class.google_gadget_auth(google_viewer_id_hash)).to be_truthy
    end
  end

  # Start of Test case for lib/google_oauth.rb#create_user
  describe '#create_user' do
    let(:account) { double('Account', users: users_association, language: 'en') }
    let(:users_association) { double('UsersAssociation') }
    let(:user) { double('User', active: false, save: true) }
    let(:portal) { double('Portal', language: 'fr') }

    before do
      allow(dummy_class).to receive(:msp_enabled?).and_return(false)
      allow(users_association).to receive(:new).and_return(user)
      allow(user).to receive(:active=)
      allow(user).to receive(:save)
    end

    it 'creates user with account language when MSP is disabled' do
      result = dummy_class.create_user(account, 'John Doe', 'john@example.com')

      expect(users_association).to have_received(:new).with(name: 'John Doe', email: 'john@example.com', language: 'en')
      expect(user).to have_received(:active=).with(true)
      expect(user).to have_received(:save)
      expect(result).to eq(user)
    end

    it 'creates user with portal language when MSP is enabled and portal exists' do
      allow(dummy_class).to receive(:msp_enabled?).and_return(true)
      allow(Rails.env).to receive(:development?).and_return(false)
      allow(dummy_class).to receive(:requested_portal_url).and_return('portal.example.com')
      allow(Portal).to receive(:find_by).with(portal_url: 'portal.example.com').and_return(portal)

      result = dummy_class.create_user(account, 'John Doe', 'john@example.com')

      expect(users_association).to have_received(:new).with(name: 'John Doe', email: 'john@example.com', language: 'fr')
      expect(result).to eq(user)
    end

    it 'handles development environment portal URL correctly when MSP is enabled' do
      allow(dummy_class).to receive(:msp_enabled?).and_return(true)
      allow(Rails.env).to receive(:development?).and_return(true)
      allow(dummy_class).to receive(:requested_portal_url).and_return('portal.example.com:3000')
      allow(Portal).to receive(:find_by).with(portal_url: 'portal.example.com').and_return(portal)

      result = dummy_class.create_user(account, 'John Doe', 'john@example.com')

      expect(Portal).to have_received(:find_by).with(portal_url: 'portal.example.com')
      expect(users_association).to have_received(:new).with(name: 'John Doe', email: 'john@example.com', language: 'fr')
      expect(result).to eq(user)
    end

    it 'uses account language when MSP is enabled but portal not found' do
      allow(dummy_class).to receive(:msp_enabled?).and_return(true)
      allow(dummy_class).to receive(:requested_portal_url).and_return('nonexistent.example.com')
      allow(Portal).to receive(:find_by).with(portal_url: 'nonexistent.example.com').and_return(nil)

      result = dummy_class.create_user(account, 'John Doe', 'john@example.com')

      expect(users_association).to have_received(:new).with(name: 'John Doe', email: 'john@example.com', language: 'en')
      expect(result).to eq(user)
    end
  end
  # End of Test case for lib/google_oauth.rb#create_user

  # Start of Test case for lib/google_oauth.rb#create_auth
  describe '#create_auth' do
    let(:user) { double('User', authorizations: authorizations_association) }
    let(:authorizations_association) { double('AuthorizationsAssociation') }
    let(:auth_user) { double('Authorization', account_id: nil, save: true) }

    before do
      allow(authorizations_association).to receive(:where).with(provider: 'oauth').and_return([])
      allow(authorizations_association).to receive(:new).and_return(auth_user)
      allow(auth_user).to receive(:account_id=)
      allow(auth_user).to receive(:save)
    end

    it 'creates OAuth authorization when user has no existing OAuth authorizations' do
      dummy_class.create_auth(user, '12345', 100)

      expect(authorizations_association).to have_received(:where).with(provider: 'oauth')
      expect(authorizations_association).to have_received(:new).with(provider: 'oauth', uid: '12345')
      expect(auth_user).to have_received(:account_id=).with(100)
      expect(auth_user).to have_received(:save)
    end

    it 'does not create OAuth authorization when user already has OAuth authorization' do
      existing_auth = double('ExistingAuth')
      allow(authorizations_association).to receive(:where).with(provider: 'oauth').and_return([existing_auth])

      dummy_class.create_auth(user, '12345', 100)

      expect(authorizations_association).not_to have_received(:new)
      expect(auth_user).not_to have_received(:save)
    end
  end
  # End of Test case for lib/google_oauth.rb#create_auth

  describe '#private methods' do
    it '#consumer_token' do
      expect(dummy_class.send(:consumer_token, 'key', {'key' => {'consumer_token' => 'token'}})).to eq('token')
    end

    it '#callback_url' do
      expect(dummy_class.send(:callback_url, 'app_name')).to include('app_name')
    end

    it '#scopes' do
      expect(dummy_class.send(:scopes, 'key',
                              {'key' => {'options' => {'scope' => 'scope1,scope2,scope3'}}})).to include('scope1,scope2,scope3')
    end

    it '#options_name' do
      expect(dummy_class.send(:options_name, 'app_name')).to include('app_name')
    end

    it '#verify_gadget_user' do
      dummy_class.send(:verify_gadget_user, '')
      expect(dummy_class.gadget_error).to be_truthy
    end

    it '#verify_gadget_viewer_id - error' do
      dummy_class.set_gadget_error(false)
      allow(dummy_class).to receive(:login_account).and_return(@account)
      dummy_class.send(:verify_gadget_viewer_id, 'google_viewer_id_hash', @agent)
      expect(dummy_class.gadget_error).to be_truthy
    end

    it '#verify_gadget_viewer_id' do
      dummy_class.set_gadget_error(false)
      allow(dummy_class).to receive(:login_account).and_return(@account)
      allow_any_instance_of(Redis::KeyValueStore).to receive(:get_key).and_return('key')
      expect(dummy_class.send(:verify_gadget_viewer_id, 'google_viewer_id_hash', @agent)).to be_truthy
      expect(dummy_class.gadget_error).to be_falsy
    end

    it '#fetch_portal_url when portal url is present' do
      allow(dummy_class).to receive(:current_portal).and_return(double('portal_url' => 'portal_url'))
      result = dummy_class.send(:fetch_portal_url, 'google_gadget_oauth2')
      expect(result).to eq('portal_url')
    end

    it '#fetch_portal_url when portal url is absent' do
      allow(dummy_class).to receive(:current_account).and_return(@account)
      allow(dummy_class).to receive_message_chain(:current_portal, :portal_url).and_return(nil)
      result = dummy_class.send(:fetch_portal_url, 'google_gadget_oauth2')
      expect(result).to eq(@account.full_domain)
    end

    it '#fetch_portal_url when key is not google_gadget_oauth2' do
      result = dummy_class.send(:fetch_portal_url, 'randome_key')
      expect(result).to eq('host_with_port')
    end

    it '#make_user_active' do
      user = @agent
      user.active = false
      user.save!
      dummy_class.send(:make_user_active, user)
      expect(user.active).to be_truthy
    end

    it '#set_agent_google_viewer_id' do
      user = @agent
      allow_any_instance_of(User).to receive(:agent).and_return(nil)
      dummy_class.set_gadget_error(false)
      expect(dummy_class.gadget_error).to be_falsy
      dummy_class.send(:set_agent_google_viewer_id, 'viewer_id', user)
      expect(dummy_class.gadget_error).to be_truthy
    end
  end
end
