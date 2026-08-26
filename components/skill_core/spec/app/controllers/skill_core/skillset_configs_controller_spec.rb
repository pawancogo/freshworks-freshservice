# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe SkillCore::SkillsetConfigsController, type: :controller, v2_controller: true do
  routes { SkillCore::Engine.routes }

  include ControllerHelper

  setup :activate_authlogic

  before do
    @account = Account.fetch_by_id(@account.id).make_current
    login_admin
    @account.features.freddy_skillsets.create
    allow(controller).to receive(:requires_temp_feature).and_return(true)
    stub_private_api
  end

  let(:workspace) { Workspace.current }
  let(:workspace_id) { workspace.try(:display_id) }

  describe '#show' do
    context 'when fetch skill set config is called' do
      context 'when ws_skillset config is not present' do
        before do
          allow(::Config).to receive(:ws_skillset).and_return(nil)
        end

        it 'returns config with default structure' do
          get :show, params: controller_params(workspace_id: workspace_id)[:params]

          expect(::Config).to have_received(:ws_skillset).at_least(:once)
          expect(response).to have_http_status(:ok)
          response_body = JSON.parse(response.body)
          expect(response_body).to have_key('config')
          cfg = response_body['config']
          expect(cfg).to include('published_exists', 'ticket', 'draft_exists', 'last_modified_at')
          expect(cfg['published_exists']).to be_nil
          expect(cfg['ticket']).to be_nil
          expect(cfg['draft_exists']).to be_in([true, false])
          expect(cfg['last_modified_at']).to be_nil.or(be_a(String))
        end
      end

      context 'when ws_skillset config is present' do
        before do
          ::Config.ws_skillset = { workspace: workspace }.merge(SkillCore::Skillsets::Constants::WS_SKILLSET_CONFIG)
        end

        it 'returns config hash' do
          get :show, params: controller_params(workspace_id: workspace_id)[:params]

          expect(response).to have_http_status(:ok)
          response_body = JSON.parse(response.body)
          expect(response_body).to have_key('config')
          expect(response_body['config']).to have_key('published_exists')
          expect(response_body['config']).to have_key('ticket')
          expect(response_body['config']['published_exists']).to be_in([true, false])
          expect(response_body['config']['ticket']).to be_a(Hash)
        end

        it 'uses last_published_at for last_modified_at when published_exists is true' do
          published_at = Time.zone.parse('2021-06-01 12:00:00')
          ::Config.ws_skillset = {
            workspace: workspace,
            published_exists: true,
            last_published_at: published_at,
            ticket: { migration_completed: true, computation_completed: false }
          }

          get :show, params: controller_params(workspace_id: workspace_id)[:params]

          expect(response).to have_http_status(:ok)
          raw = JSON.parse(response.body)['config']['last_modified_at']
          expect(Time.zone.parse(raw.to_s)).to eq(published_at)
        end
      end
    end

    context 'when temp feature flag is disabled' do
      before do
        allow(controller).to receive(:requires_temp_feature).and_call_original
        allow(@account).to receive(:account_additional_settings_from_cache).and_return(
          double(flags: { 'freddy_skillsets' => false })
        )
      end

      it 'returns 403 forbidden error' do
        get :show, params: controller_params(workspace_id: workspace_id)[:params]

        expect(response).to have_http_status(:forbidden)
        response_body = JSON.parse(response.body)
        expect(response_body).to have_key('code')
      end
    end
  end
end
