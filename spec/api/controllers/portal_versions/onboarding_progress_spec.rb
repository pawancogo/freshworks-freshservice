# frozen_string_literal: true

require 'spec_helper'

RSpec.describe PortalVersionsController, type: :controller, v2_controller: true do
  include ControllerTestHelper
  include PortalVersionsHelpers

  def draft_params(overriden_params = {})
    { content: Portal::Version.default_version(@account.main_portal).content }.deep_merge(overriden_params)
  end

  def publish_params
    { description: 'Default Version - Use this version to Reset to Default', title: 'Default' }
  end

  def request_params
    { version: '_', format: :json }
  end

  before do
    setup
    stub_private_api
  end

  describe 'onboarding progress tracking' do
    let(:test_role) { @account.roles.find_by(name: 'Account Admin') }
    let(:ws_info) do
      {
        role: test_role.id,
        workspace_info: [
          { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] },
          { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] }
        ]
      }
    end
    let(:admin) { add_test_esm_agent(@account, ws_info) }

    before do
      login_as(admin)
      stub_portal_designer_feature_rspec
    end

    describe 'after_action :save_onboarding_progress' do
      context 'when can_save_progress? returns true' do
        before do
          # Mock the onboarding concern methods
          allow(controller).to receive(:can_save_progress?).and_return(true)
          allow(controller).to receive(:save_onboarding_progress).and_call_original
        end

        context 'for #draft action' do
          it 'calls save_onboarding_progress after successful draft creation' do
            discard_draft(admin)
            expect(controller).to receive(:save_onboarding_progress)

            post :draft, params: construct_params(draft_params)[:params]
            expect(response).to have_http_status(:ok)
          end

          it 'calls save_onboarding_progress after successful draft update' do
            create_draft(admin)
            expect(controller).to receive(:save_onboarding_progress)

            post :draft, params: construct_params(draft_params(content: { pages: { portal_home: 'Updated home' } }))[:params]
            expect(response).to have_http_status(:ok)
            discard_draft(admin)
          end

          it 'does not call save_onboarding_progress when draft fails' do
            allow_any_instance_of(Portal::Version).to receive(:draft!).and_raise(StandardError, 'Draft failed')
            expect(controller).not_to receive(:save_onboarding_progress)

            expect do
              post :draft, params: construct_params(draft_params)[:params]
            end.to raise_error(StandardError, 'Draft failed')
          end
        end

        context 'for #publish action' do
          it 'calls save_onboarding_progress after successful publish' do
            create_draft(admin)
            expect(controller).to receive(:save_onboarding_progress)

            post :publish, params: construct_params(publish_params)[:params]
            expect(response).to have_http_status(:ok)
            discard_draft(admin)
          end

          it 'does not call save_onboarding_progress when publish fails' do
            allow(controller).to receive(:can_save_progress?).and_return(false)
            allow_any_instance_of(Portal::Version::Publish).to receive(:call).and_return(false)
            expect(controller).not_to receive(:save_onboarding_progress)

            post :publish, params: construct_params(publish_params)[:params]
            expect(response).to have_http_status(:not_found)
          end
        end
      end

      context 'when can_save_progress? returns false' do
        before do
          allow(controller).to receive(:can_save_progress?).and_return(false)
        end

        it 'does not call save_onboarding_progress for draft action' do
          discard_draft(admin)
          expect(controller).not_to receive(:save_onboarding_progress)

          post :draft, params: construct_params(draft_params)[:params]
          expect(response).to have_http_status(:ok)
        end

        it 'does not call save_onboarding_progress for publish action' do
          create_draft(admin)
          expect(controller).not_to receive(:save_onboarding_progress)

          post :publish, params: construct_params(publish_params)[:params]
          expect(response).to have_http_status(:ok)
          discard_draft(admin)
        end
      end

      context 'when can_save_progress? returns nil' do
        before do
          allow(controller).to receive(:can_save_progress?).and_return(nil)
        end

        it 'does not call save_onboarding_progress for draft action' do
          discard_draft(admin)
          expect(controller).not_to receive(:save_onboarding_progress)

          post :draft, params: construct_params(draft_params)[:params]
          expect(response).to have_http_status(:ok)
        end

        it 'does not call save_onboarding_progress for publish action' do
          create_draft(admin)
          expect(controller).not_to receive(:save_onboarding_progress)

          post :publish, params: construct_params(publish_params)[:params]
          expect(response).to have_http_status(:ok)
          discard_draft(admin)
        end
      end
    end

    describe 'onboarding progress integration' do
      context 'with personalized onboarding enabled' do
        before do
          # Mock the account and subscription to enable onboarding progress
          allow(Account.current).to receive(:personalized_onboarding?).and_return(true)
          allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)

          # Mock the step completion mapping to include portal setup steps
          step_mapping = [
            { step_name: 'setup_portal', category: 'onboarding' }
          ]
          allow_any_instance_of(PortalVersionsController).to receive(:controller_mapping).and_return(step_mapping)
          allow_any_instance_of(PortalVersionsController).to receive(:get_step_mapping).and_return(step_mapping.first)
          allow_any_instance_of(PortalVersionsController).to receive(:incomplete_steps).and_return(['setup_portal'])
        end

        it 'saves progress when drafting portal changes' do
          discard_draft(admin)

          expect do
            post :draft, params: construct_params(draft_params)[:params]
          end.to change { Config.nuo_progress_config }

          expect(response).to have_http_status(:ok)
        end

        it 'saves progress when publishing portal changes' do
          create_draft(admin)

          expect do
            post :publish, params: construct_params(publish_params)[:params]
          end.to change { Config.nuo_progress_config }

          expect(response).to have_http_status(:ok)
          discard_draft(admin)
        end
      end

      context 'with personalized onboarding disabled' do
        before do
          allow(Account.current).to receive(:personalized_onboarding?).and_return(false)
        end

        it 'does not save progress when drafting portal changes' do
          discard_draft(admin)

          expect do
            post :draft, params: construct_params(draft_params)[:params]
          end.not_to change { Config.nuo_progress_config }

          expect(response).to have_http_status(:ok)
        end

        it 'does not save progress when publishing portal changes' do
          create_draft(admin)

          expect do
            post :publish, params: construct_params(publish_params)[:params]
          end.not_to change { Config.nuo_progress_config }

          expect(response).to have_http_status(:ok)
          discard_draft(admin)
        end
      end

      context 'with account mode differences' do
        context 'when account is MSP mode', account_mode: :msp do
          before do
            allow(Account.current).to receive(:personalized_onboarding?).and_return(true)
            allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
            allow_any_instance_of(PortalVersionsController).to receive(:incomplete_steps).and_return(['setup_portal'])

            # Mock MSP specific step completion mapping
            allow(WorkspaceStrategies::Helpers::AccountOnboarding).to receive(:fetch).with('step_completion_mapping').and_return({
              'portal_versions#draft' => [{ step_name: 'setup_portal', category: 'onboarding' }],
              'portal_versions#publish' => [{ step_name: 'setup_portal', category: 'onboarding' }]
            })
          end

          it 'saves progress for MSP portal setup step when drafting' do
            discard_draft(admin)

            expect do
              post :draft, params: construct_params(draft_params)[:params]
            end.to change { Config.nuo_progress_config }

            expect(response).to have_http_status(:ok)
          end

          it 'saves progress for MSP portal setup step when publishing' do
            create_draft(admin)

            expect do
              post :publish, params: construct_params(publish_params)[:params]
            end.to change { Config.nuo_progress_config }

            expect(response).to have_http_status(:ok)
            discard_draft(admin)
          end
        end

        context 'when account is ITSM mode', account_mode: :itsm do
          before do
            allow(Account.current).to receive(:personalized_onboarding?).and_return(true)
            allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
            allow_any_instance_of(PortalVersionsController).to receive(:incomplete_steps).and_return([])

            # Mock ITSM specific step completion mapping (portal_versions actions not in ITSM mapping)
            allow(WorkspaceStrategies::Helpers::AccountOnboarding).to receive(:fetch).with('step_completion_mapping').and_return({})
          end

          it 'does not save progress for ITSM accounts (portal setup not in ITSM mapping)' do
            discard_draft(admin)

            expect do
              post :draft, params: construct_params(draft_params)[:params]
            end.not_to change { Config.nuo_progress_config }

            expect(response).to have_http_status(:ok)
          end
        end
      end

      context 'with account subscription states' do
        before do
          allow(Account.current).to receive(:personalized_onboarding?).and_return(true)
          allow_any_instance_of(PortalVersionsController).to receive(:incomplete_steps).and_return(['setup_portal'])
          allow_any_instance_of(PortalVersionsController).to receive(:get_step_mapping).and_return({ step_name: 'setup_portal', category: 'onboarding' })
        end

        it 'does not save progress when subscription is not trial' do
          allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)

          discard_draft(admin)

          expect do
            post :draft, params: construct_params(draft_params)[:params]
          end.not_to change { Config.nuo_progress_config }

          expect(response).to have_http_status(:ok)
        end
      end

      context 'with step completion status' do
        before do
          allow(Account.current).to receive(:personalized_onboarding?).and_return(true)
          allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
          allow_any_instance_of(PortalVersionsController).to receive(:get_step_mapping).and_return({ step_name: 'setup_portal', category: 'onboarding' })
        end

        it 'does not save progress when step is already completed' do
          allow_any_instance_of(PortalVersionsController).to receive(:incomplete_steps).and_return([])  # setup_portal not in incomplete steps

          discard_draft(admin)

          expect do
            post :draft, params: construct_params(draft_params)[:params]
          end.not_to change { Config.nuo_progress_config }

          expect(response).to have_http_status(:ok)
        end

        it 'saves progress when step is incomplete' do
          allow_any_instance_of(PortalVersionsController).to receive(:incomplete_steps).and_return(['setup_portal'])

          discard_draft(admin)

          expect do
            post :draft, params: construct_params(draft_params)[:params]
          end.to change { Config.nuo_progress_config }

          expect(response).to have_http_status(:ok)
        end
      end
    end
  end

  describe 'actions not triggering onboarding progress' do
    let(:test_role) { @account.roles.find_by(name: 'Account Admin') }
    let(:ws_info) do
      {
        role: test_role.id,
        workspace_info: [
          { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] },
          { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] }
        ]
      }
    end
    let(:admin) { add_test_esm_agent(@account, ws_info) }

    before do
      login_as(admin)
      stub_portal_designer_feature_rspec
      allow(controller).to receive(:can_save_progress?).and_return(true)
    end

    it 'does not call save_onboarding_progress for show action' do
      expect(controller).not_to receive(:save_onboarding_progress)

      get :show, params: { id: 'draft' }.merge(request_params)
      expect(response).to have_http_status(:ok)
    end

    it 'does not call save_onboarding_progress for preview action' do
      expect(controller).not_to receive(:save_onboarding_progress)

      put :preview, params: request_params
      expect(response).to have_http_status(:no_content)
    end

    it 'does not call save_onboarding_progress for destroy action' do
      create_draft(admin)
      expect(controller).not_to receive(:save_onboarding_progress)

      delete :destroy, params: { id: 'draft' }.merge(request_params)
      expect(response).to have_http_status(:no_content)
    end

    it 'does not call save_onboarding_progress for reset action' do
      expect(controller).not_to receive(:save_onboarding_progress)

      put :reset, params: request_params
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end
end
