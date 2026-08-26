# frozen_string_literal: true
require 'spec_helper'
require_relative '../../spec_helper'
require_relative '../../document_generator_helper.rb'

describe ESignature::EsignAppsController do
  routes { DocumentGenerator::Engine.routes }
  include WorkspaceHelper
  include DocumentGeneratorHelper
  before { setup }

  def setup
    super
    @account.reload
    @agent.make_current
    @primary_ws = Workspace.primary_workspace
    @primary_ws.make_current
  end

  def setup_org_v2
    organisation = Organisation.create(
      name: "org-#{SecureRandom.hex(4)}",
      org_uid: SecureRandom.alphanumeric(15),
      domain: org_domain
    )
    OrgAccount.create(account_id: @account.id, org_id: organisation.id)
  end

  def setup_user_in_freshid
    user = @agent
    user.string_uc05 = freshid_user_id
    user.build_freshid_authorization(uid: freshid_user_id)
    user.save
    user
  end

  let(:esign_provider) { 'docusign_esign' }
  let(:esign_provider_id) { 10151 }

  before do
    allow_any_instance_of(ESignature::EsignAppsController).to receive(:sanitized_esign_apps).and_return(esign_apps)
    stub_const('MarketplaceConfig::MKP_EXTENSION_IDS', { 'docusign_esign' => esign_provider_id })
  end

  describe 'GET #stats' do
    context 'with valid esign_provider' do
      it 'returns stats for the provider' do
        get :stats, format: :json, params: { esign_provider: esign_provider }
        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body['provider']).to eq('docusign_esign')
        expect(body).to have_key('workspace_count')
        expect(body).to have_key('template_count')
      end

      it 'returns counts for the provider' do
        build_doc_template({ attachment: true, esign_app_id: 10151 })
        Config.update_esign_provider(Workspace.current, 10151)
        get :stats, format: :json, params: { esign_provider: esign_provider }
        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body['provider']).to eq('docusign_esign')
        expect(body['workspace_count']).to eq(1)
        expect(body['template_count']).to eq(1)
      end
    end

    context 'should create esign_setting for the workspace' do
      it 'should create esign_setting while creating new workspace' do
        new_ws = create_workspaces
        config = Config.esign_settings(new_ws)
        expect(config.config[:esign_app_id]).to eq(0)
      ensure
        new_ws.destroy
      end
    end

    context 'with invalid esign_provider' do
      it 'returns bad request' do
        get :stats, format: :json, params: { esign_provider: 'invalid_provider' }
        expect(response).to have_http_status(:bad_request)
        body = JSON.parse(response.body)
        expect(body['error']).to eq(I18n.t('js_translations.document_template.invalid_e_sign_provider'))
      end
    end

    context 'OAuth cases' do
      before do
        get :stats, format: :json, params: { esign_provider: esign_provider }
        setup_org_v2
        @account.clear_organisation_from_cache
        @oauth_user = setup_user_in_freshid
        BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        @controller.request.env['HTTP_AUTHORIZATION'] = "Bearer fwoauth_#{random_token}"
        allow(@controller).to receive(:current_user_session).and_return(false)
        allow(AuthHelper).to receive(:get_decoded_jwt_token).and_return(random_token)
        allow_any_instance_of(ESignature::EsignAppsController).to receive(:marketplace_installed_esign_apps).and_return([{ id: esign_provider_id }])
      end

      let(:org_domain) { "#{SecureRandom.hex(4)}.example.test" }
      let(:freshid_user_id) { format('%010d', SecureRandom.random_number(10**10)) }
      let(:random_token) { SecureRandom.alphanumeric(12) }

      context 'when path is /esign_apps/stats' do
        before do
          allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:path).and_return('/esign_apps/stats')
        end

        context 'when user has freshservice.documents.view scope' do
          it 'should return 200 for query parameter format' do
            valid_jwt = [{
              'user_email': @oauth_user.email,
              'organisation_id': @account.organisation.org_uid,
              'account_id': @account.id,
              'organisation_domain': org_domain,
              'scope': %w[freshservice.documents.view],
              'sub': freshid_user_id
            }.transform_keys(&:to_s)]
            allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return(valid_jwt)
            get :stats, format: :json, params: { esign_provider: esign_provider }
            expect(response).to have_http_status(:ok)
            body = JSON.parse(response.body)
            expect(body['provider']).to eq('docusign_esign')
          end
        end

        context 'when user does not have freshservice.documents.view scope' do
          it 'should return 403' do
            valid_jwt = [{
              'user_email': @oauth_user.email,
              'organisation_id': @account.organisation.org_uid,
              'account_id': @account.id,
              'organisation_domain': org_domain,
              'scope': %w[freshservice.documents.delete],
              'sub': freshid_user_id
            }.transform_keys(&:to_s)]
            allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return(valid_jwt)
            get :stats, format: :json, params: { esign_provider: esign_provider }
            expect(response).to have_http_status(:forbidden)
          end
        end
      end

      context 'when path is /esign_apps/:esign_provider/stats' do
        before do
          allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:path).and_return('/esign_apps/:esign_provider/stats')
        end
        it 'should not allow access' do
          valid_jwt = [{
            'user_email': @oauth_user.email,
            'organisation_id': @account.organisation.org_uid,
            'account_id': @account.id,
            'organisation_domain': org_domain,
            'scope': %w[freshservice.documents.view],
            'sub': freshid_user_id
          }.transform_keys(&:to_s)]
          allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return(valid_jwt)
          get :stats, format: :json, params: { esign_provider: esign_provider }
          expect(response).to have_http_status(:forbidden)
        end
      end
    end
  end

  describe 'GET #index' do
    it 'returns a list of esign apps' do
      get :index, format: :json
      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body, symbolize_names: true)
      expect(body[:esign_apps]).to eq(esign_apps)
    end

    it 'returns internal server error' do
      allow_any_instance_of(ESignature::EsignAppsController).to receive(:sanitized_esign_apps).and_return({ error: 'something went wrong' })
      get :index, format: :json
      expect(response).to have_http_status(:internal_server_error)
    end
  end

  describe 'DELETE #destroy' do
    before do
      allow(SidekiqWorker).to receive(:enqueue)
      allow_any_instance_of(ESignature::EsignAppsController).to receive(:marketplace_installed_esign_apps).and_return([{ id: esign_provider_id }])
    end

    it 'enqueues EsignDataDestroyer and returns accepted' do
      delete :destroy, format: :json, params: { esign_provider: esign_provider }
      expect(response).to have_http_status(:accepted)
      expect(SidekiqWorker).to have_received(:enqueue).with(ESignature::EsignDataDestroyer, hash_including(esign_provider_app_id: esign_provider_id))
    end

    it 'with invalid esign_provider returns bad request' do
      delete :destroy, format: :json, params: { esign_provider: 'invalid_provider' }
      expect(response).to have_http_status(:bad_request)
      body = JSON.parse(response.body)
      expect(body['error']).to eq(I18n.t('js_translations.document_template.invalid_e_sign_provider'))
    end

    context 'OAuth cases' do
      before do
        delete :destroy, format: :json, params: { esign_provider: 'invalid_provider' }
        setup_org_v2
        @account.clear_organisation_from_cache
        @oauth_user = setup_user_in_freshid
        BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        @controller.request.env['HTTP_AUTHORIZATION'] = "Bearer fwoauth_#{random_token}"
        allow(@controller).to receive(:current_user_session).and_return(false)
        allow(AuthHelper).to receive(:get_decoded_jwt_token).and_return(random_token)
      end

      let(:org_domain) { "#{SecureRandom.hex(4)}.example.test" }
      let(:freshid_user_id) { format('%010d', SecureRandom.random_number(10**10)) }
      let(:random_token) { SecureRandom.alphanumeric(12) }

      context 'when path is /esign_apps' do
        before do
          allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:path).and_return('/esign_apps')
        end

        context 'when user has freshservice.documents.delete scope' do
          it 'should return 202 for query parameter format' do
            valid_jwt = [{
              'user_email': @oauth_user.email,
              'organisation_id': @account.organisation.org_uid,
              'account_id': @account.id,
              'organisation_domain': org_domain,
              'scope': %w[freshservice.documents.delete],
              'sub': freshid_user_id
            }.transform_keys(&:to_s)]
            allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return(valid_jwt)
            delete :destroy, format: :json, params: { esign_provider: esign_provider }
            expect(response).to have_http_status(:accepted)
            expect(SidekiqWorker).to have_received(:enqueue).with(ESignature::EsignDataDestroyer, hash_including(esign_provider_app_id: esign_provider_id))
          end
        end

        context 'when user does not have freshservice.documents.delete scope' do
          it 'should return 403' do
            valid_jwt = [{
            'user_email': @oauth_user.email,
            'organisation_id': @account.organisation.org_uid,
            'account_id': @account.id,
            'organisation_domain': org_domain,
            'scope': %w[freshservice.documents.view],
            'sub': freshid_user_id
            }.transform_keys(&:to_s)]
            allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return(valid_jwt)
            delete :destroy, format: :json, params: { esign_provider: esign_provider }
            expect(response).to have_http_status(:forbidden)
          end
        end
      end

      context 'when path is /esign_apps/:esign_provider' do
        before do
          allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:path).and_return('/esign_apps/:esign_provider')
        end

        it 'should not allow access' do
          valid_jwt = [{
            'user_email': @oauth_user.email,
            'organisation_id': @account.organisation.org_uid,
            'account_id': @account.id,
            'organisation_domain': org_domain,
            'scope': %w[freshservice.documents.delete],
            'sub': freshid_user_id
          }.transform_keys(&:to_s)]
          allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return(valid_jwt)
          delete :destroy, format: :json, params: { esign_provider: esign_provider }
          expect(response).to have_http_status(:forbidden)
        end
      end
    end
  end
end
