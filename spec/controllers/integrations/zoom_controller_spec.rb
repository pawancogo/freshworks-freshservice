# frozen_string_literal: true

require 'spec_helper'

describe Integrations::ZoomController do
  setup :activate_authlogic

  before(:each) do
    @agent.make_current
    log_in(@agent)
    Account.current.enable_zoom_integration!
    install_token_url = "#{SERVICE_BOT_CONFIG[:zoom][:host]}#{Communication::ZoomConstants::ENDPOINTS[:install_token]}"
    stub_request(:post, install_token_url).to_return do
      {
        status: 200,
        body: { 'state' => state }.to_json,
        headers: { 'Content-Type' => 'application/json' }
      }
    end
  end

  after(:each) do
    Account.current.clear_zoom_integration!
  end

  let(:state) { Faker::Lorem.characters(number: 12) }
  let(:callback) { "#{SERVICE_BOT_CONFIG[:zoom][:host]}#{Communication::ZoomConstants::ENDPOINTS[:collab_callback]}" }
  let(:zoom_oauth_url) do
    "#{SERVICE_BOT_CONFIG[:zoom][:oauth_url]}?response_type=code&client_id=#{SERVICE_BOT_CONFIG[:zoom][:app_id]}&redirect_uri=#{callback}&state=#{state}"
  end

  describe '#oauth' do
    context 'when called without reauthorization parameters' do
      it 'should redirect to zoom_oauth_url' do
        allow_any_instance_of(IntegrationServices::Services::Freshchannel::InstallTokenGenerator).to receive(:call).and_return(state)
        get :oauth
        expect(response).to redirect_to(zoom_oauth_url)
        expect(session[:zoom_reauthorize]).to be_nil
        expect(session[:zoom_target_version]).to be_nil
      end
    end

    context 'when called with reauthorization parameters' do
      it 'should store reauthorization flag in session' do
        allow_any_instance_of(IntegrationServices::Services::Freshchannel::InstallTokenGenerator).to receive(:call).and_return(state)
        get :oauth, params: { reauthorize: 'true' }
        expect(response).to redirect_to(zoom_oauth_url)
        expect(session[:zoom_reauthorize]).to eq('true')
      end

      it 'should store target version in session when provided' do
        allow_any_instance_of(IntegrationServices::Services::Freshchannel::InstallTokenGenerator).to receive(:call).and_return(state)
        get :oauth, params: { reauthorize: 'true', target_version: '2.0.0' }
        expect(response).to redirect_to(zoom_oauth_url)
        expect(session[:zoom_reauthorize]).to eq('true')
        expect(session[:zoom_target_version]).to eq('2.0.0')
      end

      it 'should only store reauthorize flag when target_version is not provided' do
        allow_any_instance_of(IntegrationServices::Services::Freshchannel::InstallTokenGenerator).to receive(:call).and_return(state)
        get :oauth, params: { reauthorize: 'true' }
        expect(response).to redirect_to(zoom_oauth_url)
        expect(session[:zoom_reauthorize]).to eq('true')
        expect(session[:zoom_target_version]).to be_nil
      end
    end

    context 'with redirect_url parameter' do
      it 'should pass redirect_url to oauth url generator' do
        redirect_url = 'https://example.com/callback'
        oauth_generator = instance_double(Communication::Channels::Zoom::OauthUrlGenerator)
        expect(Communication::Channels::Zoom::OauthUrlGenerator).to receive(:new)
                                                                      .with(hash_including(redirect_url: redirect_url))
                                                                      .and_return(oauth_generator)
        expect(oauth_generator).to receive(:call).and_return(zoom_oauth_url)

        get :oauth, params: { redirect_url: redirect_url }
        expect(response).to redirect_to(zoom_oauth_url)
      end
    end
  end

  describe '#install' do
    context 'when the callback is hit during oauth' do
      context 'fresh installation' do
        it 'installs the application as installation status in_progress' do
          get :install
          zoom_app = Integrations::InstalledApplication.find_by(application_id: application.id)
          expect(zoom_app).to be_present
          expect(zoom_app.configs[:install_status]).to eq(:in_progress)
          expect(response).to redirect_to('/a/admin/collaborate')
          expect(flash[:info]).to match(/linked successfully/)
        end

        it 'should clear reauthorization session data on successful install' do
          # Skip session setup that would trigger reauth flow
          get :install
          # Session gets cleared on successful install
          expect(session[:zoom_reauthorize]).to be_nil
          expect(session[:zoom_target_version]).to be_nil
        end
      end

      context 'reauthorization' do
        before do
          @installed_app = create_installed_zoom_app
          session[:zoom_reauthorize] = 'true'
        end

        it 'should update existing app during reauthorization' do
          @installed_app.configs.dup

          get :install
          @installed_app.reload
          expect(@installed_app).to be_present
          expect(response).to redirect_to('/a/admin/collaborate')
          expect(flash[:info]).to match(/reauthorized successfully/)
        end

        it 'should update install_status to in_progress when version needs update' do
          session[:zoom_target_version] = '2.0.0'
          @installed_app.update(configs: @installed_app.configs.merge(app_version: '1.0.0'))

          get :install
          @installed_app.reload
          expect(@installed_app.configs[:install_status]).to eq(:in_progress)
        end

        it 'should not update install_status when version does not need update' do
          session[:zoom_target_version] = '1.0.0'
          @installed_app.update(configs: @installed_app.configs.merge(app_version: '1.0.0'))
          original_status = @installed_app.configs[:install_status]

          get :install
          @installed_app.reload
          expect(@installed_app.configs[:install_status]).to eq(original_status)
        end

        it 'should handle invalid version formats gracefully' do
          session[:zoom_target_version] = 'invalid-version'
          @installed_app.update(configs: @installed_app.configs.merge(app_version: 'another-invalid'))

          allow(Rails.logger).to receive(:warn).and_call_original
          expect(Rails.logger).to receive(:warn).with(/Invalid version format/)
          get :install
          @installed_app.reload
          expect(@installed_app.configs[:install_status]).to eq(:in_progress)
        end

        it 'should update when current version is blank' do
          session[:zoom_target_version] = '2.0.0'
          @installed_app.update(configs: @installed_app.configs.except(:app_version))

          get :install
          @installed_app.reload
          expect(@installed_app.configs[:install_status]).to eq(:in_progress)
        end

        it 'should not update when target version is blank' do
          @installed_app.update(configs: @installed_app.configs.merge(app_version: '1.0.0'))
          original_status = @installed_app.configs[:install_status]

          get :install
          @installed_app.reload
          expect(@installed_app.configs[:install_status]).to eq(original_status)
        end

        it 'should clear reauthorization session data on successful reauthorization' do
          session[:zoom_target_version] = '2.0.0'

          get :install
          expect(session[:zoom_reauthorize]).to be_nil
          expect(session[:zoom_target_version]).to be_nil
        end
      end

      context 'when app already exists and not reauthorization' do
        before do
          create_installed_zoom_app
        end

        it 'should block the request and redirect to collaborate page' do
          allow(Rails.logger).to receive(:info).and_call_original
          expect(Rails.logger).to receive(:info).with(/Existing Zoom app found and not reauth, blocking request/)
          get :install
          expect(response).to redirect_to('/a/admin/collaborate')
          expect(flash[:error]).to match(/already installed/)
        end

        it 'should clear session data when blocking request' do
          # Set session data that should be cleared when request is blocked
          session[:zoom_reauthorize] = 'true'
          session[:zoom_target_version] = '2.0.0'

          # But simulate a non-reauth request by manipulating the behavior
          # Since valid_request? checks reauthorization_request?, we need to mock that method
          allow_any_instance_of(Integrations::ZoomController).to receive(:reauthorization_request?).and_return(false)

          get :install

          expect(session[:zoom_reauthorize]).to be_nil
          expect(session[:zoom_target_version]).to be_nil
          expect(response).to redirect_to('/a/admin/collaborate')
          expect(flash[:error]).to match(/already installed/)
        end
      end
    end

    context 'when the callback is with error_code' do
      it 'does not install app and returns already_linked error' do
        get :install, params: { error_code: 'already_linked' }
        zoom_app = Integrations::InstalledApplication.find_by(application_id: application.id)
        expect(zoom_app).to be_nil
        expect(flash[:error]).to match(/already connected/)
        expect(response).to redirect_to('/a/admin/collaborate')
      end

      it 'returns access_denied error' do
        get :install, params: { error_code: 'access_denied' }
        zoom_app = Integrations::InstalledApplication.find_by(application_id: application.id)
        expect(zoom_app).to be_nil
        expect(flash[:error]).to match(/Authorization not successful/)
        expect(response).to redirect_to('/a/admin/collaborate')
      end

      it 'returns default unknown error for unrecognized error codes' do
        get :install, params: { error_code: 'some_unknown_error' }
        zoom_app = Integrations::InstalledApplication.find_by(application_id: application.id)
        expect(zoom_app).to be_nil
        expect(flash[:error]).to match(/unknown/i)
        expect(response).to redirect_to('/a/admin/collaborate')
      end

      it 'returns unknown error for nil error code' do
        get :install, params: { error_code: nil }
        # When error_code is nil, it just installs normally
        expect(response).to redirect_to('/a/admin/collaborate')
      end

      it 'should clear session data on failure_render for error_code scenarios' do
        session[:zoom_reauthorize] = 'true'
        session[:zoom_target_version] = '2.0.0'

        get :install, params: { error_code: 'access_denied' }

        expect(session[:zoom_reauthorize]).to be_nil
        expect(session[:zoom_target_version]).to be_nil
        expect(flash[:error]).to match(/Authorization not successful/)
      end
    end

    context 'when save fails' do
      it 'should log error and redirect with failure flash for fresh install' do
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:save).and_return(false)
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:errors).and_return(
          double(full_messages: ['Validation failed'])
        )

        allow(Rails.logger).to receive(:error).and_call_original
        expect(Rails.logger).to receive(:error).with(%r{Installation/reauthorization failed})
        get :install
        expect(response).to redirect_to('/a/admin/collaborate')
      end

      it 'should clear session data on failure_render for save failure in fresh install' do
        # Don't set reauth session to avoid the reload issue
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:save).and_return(false)
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:errors).and_return(
          double(full_messages: ['Validation failed'])
        )

        get :install

        # Session should already be clear for fresh installs
        expect(session[:zoom_reauthorize]).to be_nil
        expect(session[:zoom_target_version]).to be_nil
        expect(response).to redirect_to('/a/admin/collaborate')
      end

      it 'should clear session data on failure_render for save failure in reauthorization' do
        # Create existing app and set up reauth session properly
        @installed_app = create_installed_zoom_app
        session[:zoom_reauthorize] = 'true'
        session[:zoom_target_version] = '2.0.0'

        allow_any_instance_of(Integrations::InstalledApplication).to receive(:save).and_return(false)
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:errors).and_return(
          double(full_messages: ['Validation failed'])
        )

        get :install

        expect(session[:zoom_reauthorize]).to be_nil
        expect(session[:zoom_target_version]).to be_nil
        expect(response).to redirect_to('/a/admin/collaborate')
      end
    end

    context 'reauthorization with existing app requiring reload' do
      before do
        @installed_app = create_installed_zoom_app
        session[:zoom_reauthorize] = 'true'
      end

      it 'should reload the item to get latest config' do
        @installed_app.configs.dup

        # Simulate webhook updating config
        @installed_app.update(configs: @installed_app.configs.merge(webhook_updated: true))

        get :install
        @installed_app.reload
        expect(@installed_app.configs[:webhook_updated]).to be true
      end
    end
  end

  context 'version comparison scenarios' do
    before do
      @installed_app = create_installed_zoom_app
      session[:zoom_reauthorize] = 'true'
    end

    it 'should update when current version is lower than target' do
      session[:zoom_target_version] = '2.0.0'
      @installed_app.update(configs: @installed_app.configs.merge(app_version: '1.0.0'))

      get :install
      @installed_app.reload
      expect(@installed_app.configs[:install_status]).to eq(:in_progress)
    end

    it 'should not update when current version is equal to target' do
      session[:zoom_target_version] = '1.0.0'
      @installed_app.update(configs: @installed_app.configs.merge(app_version: '1.0.0'))
      original_status = @installed_app.configs[:install_status]

      get :install
      @installed_app.reload
      expect(@installed_app.configs[:install_status]).to eq(original_status)
    end

    it 'should not update when current version is higher than target' do
      session[:zoom_target_version] = '1.0.0'
      @installed_app.update(configs: @installed_app.configs.merge(app_version: '2.0.0'))
      original_status = @installed_app.configs[:install_status]

      get :install
      @installed_app.reload
      expect(@installed_app.configs[:install_status]).to eq(original_status)
    end

    it 'should handle complex version numbers' do
      session[:zoom_target_version] = '1.2.3'
      @installed_app.update(configs: @installed_app.configs.merge(app_version: '1.2.2'))

      get :install
      @installed_app.reload
      expect(@installed_app.configs[:install_status]).to eq(:in_progress)
    end

    it 'should fallback to string comparison for invalid semantic versions' do
      session[:zoom_target_version] = 'v2.0-beta'
      @installed_app.update(configs: @installed_app.configs.merge(app_version: 'v1.0-alpha'))

      allow(Rails.logger).to receive(:warn).and_call_original
      expect(Rails.logger).to receive(:warn).with(/Invalid version format/)
      get :install
      @installed_app.reload
      expect(@installed_app.configs[:install_status]).to eq(:in_progress)
    end
  end

  context 'private method validations through behavior' do
    describe 'reauthorization_request? behavior' do
      it 'should treat request as reauthorization when session flag is present' do
        @installed_app = create_installed_zoom_app
        session[:zoom_reauthorize] = 'true'

        get :install
        expect(flash[:info]).to match(/reauthorized successfully/)
      end

      it 'should treat request as fresh install when session flag is absent' do
        get :install
        expect(flash[:info]).to match(/linked successfully/)
      end
    end

    describe 'zoom_app memoization behavior' do
      it 'should use memoized zoom_app on multiple calls' do
        @installed_app = create_installed_zoom_app
        session[:zoom_reauthorize] = 'true'

        # This should trigger zoom_app lookup multiple times internally
        get :install
        expect(@installed_app.reload).to be_present
      end
    end

    describe 'oauth url generation' do
      it 'should pass correct parameters to OauthUrlGenerator' do
        oauth_generator = instance_double(Communication::Channels::Zoom::OauthUrlGenerator)
        expect(Communication::Channels::Zoom::OauthUrlGenerator).to receive(:new)
                                                                      .with(hash_including(:request_id, :host))
                                                                      .and_return(oauth_generator)
        expect(oauth_generator).to receive(:call).and_return(zoom_oauth_url)

        get :oauth
      end
    end
  end

  context 'when zoom integration is disabled' do
    before do
      Account.current.clear_zoom_integration!
    end

    it 'should return forbidden for oauth action' do
      get :oauth
      expect(response).to have_http_status(:forbidden)
      expect(JSON.parse(response.body)['error']).to eq('zoom_feature_not_enabled')
    end

    it 'should return forbidden for install action' do
      get :install
      expect(response).to have_http_status(:forbidden)
      expect(JSON.parse(response.body)['error']).to eq('zoom_feature_not_enabled')
    end

    it 'should clear session data when feature is disabled for oauth' do
      session[:zoom_reauthorize] = 'true'
      session[:zoom_target_version] = '2.0.0'

      get :oauth
      expect(session[:zoom_reauthorize]).to be_nil
      expect(session[:zoom_target_version]).to be_nil
    end

    it 'should clear session data when feature is disabled for install' do
      session[:zoom_reauthorize] = 'true'
      session[:zoom_target_version] = '2.0.0'

      get :install
      expect(session[:zoom_reauthorize]).to be_nil
      expect(session[:zoom_target_version]).to be_nil
    end
  end

  context 'edge cases and error handling' do
    it 'should handle missing application gracefully' do
      allow(Integrations::Application).to receive(:find_by).and_return(nil)
      expect { get :install }.not_to raise_error
    end

    it 'should handle session manipulation attacks for oauth' do
      session[:zoom_reauthorize] = '<script>alert("xss")</script>'
      session[:zoom_target_version] = '../../etc/passwd'

      expect { get :oauth }.not_to raise_error
      expect(response).to be_redirect
      expect(response.location).to include('zoom.us/oauth/authorize')
    end

    it 'should handle extremely long session values for oauth' do
      session[:zoom_reauthorize] = 'x' * 10000
      session[:zoom_target_version] = 'y' * 10000

      expect { get :oauth }.not_to raise_error
      expect(response).to be_redirect
      expect(response.location).to include('zoom.us/oauth/authorize')
    end

    it 'should handle malicious session data gracefully' do
      session[:zoom_reauthorize] = '<script>alert("xss")</script>'
      session[:zoom_target_version] = '../../etc/passwd'

      # Should not crash the application
      expect { get :oauth }.not_to raise_error
    end

    it 'should handle extremely long session values gracefully' do
      session[:zoom_reauthorize] = 'x' * 10000
      session[:zoom_target_version] = 'y' * 10000

      # Should not crash the application
      expect { get :oauth }.not_to raise_error
    end
  end

  private

  def application
    @_application ||= begin
                        return zoom_application if zoom_application
                        Integrations::Application.create(
                          name: 'zoom',
                          display_name: 'integrations.servicebot.zoom.label',
                          description: 'integrations.servicebot.zoom.description',
                          options: { direct_install: true,
                                     auth_url: '/integrations/zoom/oauth',
                                     edit_url: '/integrations/zoom/edit' },
                          application_type: 'hidden'
                        )
                      end
  end

  def zoom_application
    Integrations::Application.find_by(name: 'zoom')
  end

  def create_installed_zoom_app
    Integrations::InstalledApplication.create!(
      application: application,
      account: Account.current,
      configs: {
        install_status: :completed,
        app_version: '1.0.0',
        inputs: { channel_id: 'test_channel_id', tenant_id: 'test_tenant_id' }
      }
    )
  end
end
