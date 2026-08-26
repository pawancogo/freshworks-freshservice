# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ApplicationController, type: :controller do
  setup :activate_authlogic

  controller do
    def index
      head :ok
    end
  end

  it 'test before action clear thread data and set right data' do
    request.env['CLIENT_IP'] = '127.0.0.1'
    get :index
    request.env['CLIENT_IP'].should be_eql Thread.current[:client_ip]
    @account.should be_eql Thread.current[:account]
    ShardMapping.find(@account.id).shard_name.to_s.should be_eql Thread.current[:shard_name_payload].to_s
    expect(Thread.current[:portal]).to be_nil
    expect(Thread.current[:user]).to be_nil
    expect(Thread.current[:message_uuid]).to be_nil
    expect(Thread.current[:custom_labels]).to be_nil
    expect(Thread.current[:custom_request_store]).to be_nil
    expect(Thread.current[:original_user_rec]).to be_nil
    expect(Thread.current[:email_config]).to be_nil
  end

  it 'test before action clear thread data' do
    Thread.current[:client_ip] = '127.0.0.1'
    Thread.current[:portal] = 'test portal'
    Thread.current[:user] = 'test user'
    Thread.current[:message_uuid] = 'test message uuid'
    Thread.current[:custom_labels] = 'test custom labels'
    Thread.current[:custom_request_store] = 'test custom request'
    Thread.current[:original_user_rec] = 'test original user'
    Thread.current[:email_config] = 'test email config'
    get :index
    expect(Thread.current[:client_ip]).to be_nil
    expect(Thread.current[:portal]).to be_nil
    expect(Thread.current[:user]).to be_nil
    expect(Thread.current[:message_uuid]).to be_nil
    expect(Thread.current[:custom_labels]).to be_nil
    expect(Thread.current[:custom_request_store]).to be_nil
    expect(Thread.current[:original_user_rec]).to be_nil
    expect(Thread.current[:email_config]).to be_nil
  end

  it 'logs a message to application.log' do
    expect(FsLogger.instance(:application)).to receive(:info).with(%r{p=/anonymous, c=AnonymousController, acn=index})
    get :index
  end

  it 'should check if script-src directive is present in the content security policy header for Ember, React, Vue asset host urls' do
    allow_any_instance_of(ApplicationController).to receive(:allowed_to_access?).and_return(true)
    allow_any_instance_of(ApplicationController).to receive(:csp_strict_mode?).and_return(true)
    log_in(@agent)
    get :index
    ember_urls = $ember_asset_host_url_https.join(' ')
    react_urls = $react_asset_host_url_https.join(' ')
    vue_urls = $vue_asset_host_url_https.join(' ')
    expect(response.headers['Content-Security-Policy']).to match(/script-src[^;]*#{Regexp.escape(ember_urls)}[^;]*;/)
    expect(response.headers['Content-Security-Policy']).to match(/script-src[^;]*#{Regexp.escape(react_urls)}[^;]*;/)
    expect(response.headers['Content-Security-Policy']).to match(/script-src[^;]*#{Regexp.escape(vue_urls)}[^;]*;/)
  end

  it 'check mkp header addition for custom app token' do
    test_instance = Object.new.extend(::ApplicationConcern)
    test_token = '12345678ABDCHAEF'
    allow_any_instance_of(Account).to receive(:get_mkp_app_type).and_return('custom')
    test_instance.send(:allowlist_mkp_header?, test_token)
    expect(@account.get_mkp_blocklist_tokens).to include(test_token)
  end

  it 'check mkp header addition for marketplace app token' do
    test_instance = Object.new.extend(::ApplicationConcern)
    test_token = '12345678ABDCHAEFMKP'
    allow_any_instance_of(Account).to receive(:get_mkp_app_type).and_return('marketplace')
    test_instance.send(:allowlist_mkp_header?, test_token)
    expect(@account.get_mkp_allowlist_tokens).to include(test_token)
  end

  describe '#set_trace_baggage' do
    # Create a dummy controller for testing
    controller(ApplicationController) do
      def index
        head :ok
      end
    end

    before do
      # Set up the account
      @account = Account.first
      allow(Account).to receive(:current).and_return(@account)
      @account.make_current
    end

    it 'has set_trace_baggage as a before_action' do
      expect(subject._process_action_callbacks.map(&:filter)).to include(:set_trace_baggage)
    end

    it 'has the correct condition for set_trace_baggage' do
      callback = subject._process_action_callbacks.find { |c| c.filter == :set_trace_baggage }
      expect(callback.instance_variable_get(:@if)).to be_present
    end
  end

  describe '#redirect_to_workspace_selection' do
    it 'redirects to GET_STARTED_URL' do
      expect(controller).to receive(:redirect_to).with(Admin::GettingStartedHelper::GET_STARTED_URL)
      controller.send(:redirect_to_workspace_selection)
    end
  end
end
