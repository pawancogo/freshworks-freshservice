# frozen_string_literal: true
require 'spec_helper'

module GettingStarted
  RSpec.describe AccountOnboardingController, type: :controller, v2_controller: true do
    before { setup }

    describe '#API' do
      before(:each) do
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
        allow_any_instance_of(Account).to receive(:personalized_onboarding?).and_return(true)
        Config.destroy_nuo_progress!
        Config.clear_cache_for(:nuo_progress)
        @account.reload
      end

      describe 'GET #meta' do
        context 'when personalization data is present' do
          it 'returns all steps in response data' do
            Config.nuo_progress = {"personalization": { "q2": ['option4'], "q3": ['option2'] }} # segment: enterprise, Industry: education
            get :meta, format: :json
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            expect(assigns(:response_data)).not_to be_nil
          end
        end

        context 'when personalization data is not present' do
          it 'returns default steps' do
            default_step = {'onboarding' => { 'customize_agent_portal' => false, 'invite_agents' => false, 'setup_email' => false, 'setup_portal' => false}, 'recommended_features' => {'ticketing' => {'create_ticket' => false, 'resolve_ticket' => false}, 'helpdesk_management' => {'create_article' => false, 'create_custom_fields' => false}, 'asset_management' => {'create_asset' => false, 'create_software_asset' => false, 'automate_asset_discovery' => false}, 'it_management' => {'create_schedule' => false}, 'change_management' => {'create_change' => false, 'setup_cab' => false, 'associate_change' => false}, 'esm' => {'create_workspace' => false, 'setup_email_channel' => false}}, 'more_recommendations' => {'popular_integrations' => false}}
            get :meta, format: :json
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            expect(JSON.parse(response.body)).to eq(default_step)
          end
        end

        context 'with esm, when personalization data is not present' do
          it 'returns default steps for esm' do
            ::Subscription::CloudTypes.set_current_as(:esm)
            default_step = {
              'onboarding' => { 'customize_agent_portal' => false, 'invite_agents' => false, 'setup_email' => false, 'setup_portal' => false },
              'recommended_features' => {
                'ticketing' => { 'create_ticket' => false, 'resolve_ticket' => false, 'view_ticket_dashboard' => false },
                'helpdesk_management' => { 'create_article' => false, 'create_custom_fields' => false, 'create_ticket_report' => false },
                'doc_management' => { 'create_doc_template' => false },
                'journey' => {'create_journey' => false, 'initiate_journey' => false},
                'esm' => { 'create_workspace' => false, 'setup_email_channel' => false }
              },
              'more_recommendations' => { 'popular_integrations' => false }
            }
            get :meta, format: :json
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            expect(JSON.parse(response.body)).to eq(default_step)
          end
        end
      end

      describe 'POST #save_progress' do
        context 'with valid parameters' do
          it 'saves progress and returns a success response' do
            progress_params = { onboarding: { setup_portal: true } }
            post :save_progress, format: :json, params: progress_params
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            expect(Config.nuo_progress[:config]['onboarding']['setup_portal']).to be_truthy
          end
        end

        context 'with invalid progress parameters' do
          it 'returns a 400 response' do
            progress_params = { onboarding: { invalid_step: true } }
            post :save_progress, format: :json, params: progress_params
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          end
        end
      end

      # One MSP group so global before(:all, account_mode: :msp) runs once (duplicate groups re-ran SeedFu).
      context 'when account is in MSP mode', account_mode: :msp do
        describe 'GET #meta' do
          let(:msp_default_steps) { {'onboarding' => {'invite_agents' => false, 'setup_email' => false, 'setup_portal' => false, 'create_workspace' => false}, 'recommended_features' => {'ticketing' => {'create_ticket' => false, 'resolve_ticket' => false}, 'helpdesk_management' => {'create_article' => false, 'automate_ticket_resolution' => false, 'create_custom_fields' => false}}, 'more_recommendations' => {}} }

          it 'returns default steps' do
            get :meta, format: :json
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            expect(parsed_response).to eq(msp_default_steps)
          end
        end

        describe 'POST #save_progress' do
          context 'with valid parameters' do
            it 'saves progress and returns a success response' do
              post :save_progress, format: :json, params: { onboarding: { setup_portal: true } }
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              expect(Config.nuo_progress[:config]['onboarding']['setup_portal']).to be_truthy
            end
          end

          context 'with invalid progress parameters' do
            it 'returns a 400 response' do
              post :save_progress, format: :json, params: { onboarding: { invalid_step: true } }
              expect(response).to have_http_status(:bad_request)
            end
          end
        end
      end

      describe '#GET get_progress' do

        let(:completed_steps) { 3 }
        let(:incomplete_steps) { 2 }
        let(:total_steps) { completed_steps + incomplete_steps }

        it 'returns percentage completed with a step completed' do
          allow(controller).to receive(:group_steps_by_completion_status).and_return({
            completed_steps: Array.new(completed_steps, double),
            incomplete_steps: Array.new(incomplete_steps, double)
          })
          get :get_progress, format: :json
          expect(assigns(:response_data)).to eq({progress_percentage: (completed_steps * 100 / total_steps)})
          expect(response).to have_http_status(:ok)
        end

        it 'returns completed percentage as 100 if total step is less than 0' do
          allow(controller).to receive(:group_steps_by_completion_status).and_return({ completed_steps: [], incomplete_steps: [] })
          get :get_progress, format: :json
          expect(JSON.parse(response.body)['progress_percentage']).to eq(100)
        end
      end

      describe 'PATCH #change_helpdesk_url' do
        # AccountConstants::NAME_REGEX requires a lowercase letter; Faker::Lorem.characters can be digits-only and then ChangeUrl rejects the URL.
        def valid_new_subdomain
          "x#{SecureRandom.hex(2)}"
        end

        context 'when rebranding is successful' do
          it 'should change helpdesk url' do
            new_url = valid_new_subdomain
            patch :change_helpdesk_url, format: :json, params: { old_url: @account.full_domain, new_url: new_url, account: {
              main_portal_attributes: { name: 'Test Account', id: @account.id }}, workspace_id: @account.workspaces.primary_workspace&.display_id}
            @account.reload
            expect(@account.full_domain).to eq("#{new_url}.#{AppConfig[:base_domain][Rails.env]}")
          end
        end

        context 'when URL change validation fails' do
          it 'should not change helpdesk url with same portal url' do
            patch :change_helpdesk_url, format: :json, params: { old_url: @account.full_domain, new_url: @account.full_domain.sub(".#{AppConfig[:base_domain][Rails.env]}", ''), name: Faker::Lorem.characters(number: 5), account: { main_portal_attributes: { name: 'Test Account', id: @account.id } }, workspace_id: @account.workspaces.primary_workspace&.display_id }
            @account.reload
            expect(JSON.parse(response.body)['url']).to eq(@account.full_domain)
          end

          it 'should not change helpdesk url if new url is empty' do
            patch :change_helpdesk_url, format: :json, params: { old_url: "#{@account.full_domain}.#{AppConfig[:base_domain][Rails.env]}", name: Faker::Lorem.characters(number: 5), account: { main_portal_attributes: { name: 'Test Account', id: @account.id } }, workspace_id: @account.workspaces.primary_workspace&.display_id }
            expect(JSON.parse(response.body)['url']).to eq(@account.full_domain)
          end

          it 'should not change helpdesk url if new url is blank' do
            patch :change_helpdesk_url, format: :json, params: { old_url: ".#{AppConfig[:base_domain][Rails.env]}", new_url: '', workspace_id: @account.workspaces.primary_workspace&.display_id }
            expect(JSON.parse(response.body)['url']).to eq(@account.full_domain)
          end

          it 'should not change helpdesk url if new url and old url is blank' do
            patch :change_helpdesk_url, format: :json, params: { old_url: '', new_url: '', workspace_id: @account.workspaces.primary_workspace&.display_id }
            expect(JSON.parse(response.body)['url']).to eq(@account.full_domain)
          end
        end

        context 'when rebranding fails' do
          it 'should return failure response' do
            allow(controller).to receive(:rebrand_helpdesk).and_return(false)
            patch :change_helpdesk_url, format: :json, params: { old_url: @account.full_domain, new_url: valid_new_subdomain, account: {
              main_portal_attributes: { name: 'Test Account', id: @account.id }}, workspace_id: @account.workspaces.primary_workspace&.display_id}
            expect(JSON.parse(response.body)['status']).to eq(false)
          end
        end

        context 'when #can_save_progress? returns true' do
          it 'should save progress' do
            allow(controller).to receive(:can_save_progress?).and_return(true)
            new_url = valid_new_subdomain
            patch :change_helpdesk_url, format: :json, params: { old_url: @account.full_domain, new_url: new_url, account: {
              main_portal_attributes: { name: 'Test Account', id: @account.id }}, workspace_id: @account.workspaces.primary_workspace&.display_id}
            @account.reload
            expect(@account.full_domain).to eq("#{new_url}.#{AppConfig[:base_domain][Rails.env]}")
            expect(Config.nuo_progress[:config]['onboarding']).to include({'setup_portal' => true})
          end
        end

        context 'when #can_save_progress? returns false' do
          it 'should not save progress' do
            allow(controller).to receive(:can_save_progress?).and_return(false)
            new_url = valid_new_subdomain
            patch :change_helpdesk_url, format: :json, params: { old_url: @account.full_domain, new_url: new_url, account: {
              main_portal_attributes: { name: 'Test Account', id: @account.id }}, workspace_id: @account.workspaces.primary_workspace&.display_id}
            @account.reload
            expect(@account.full_domain).to eq("#{new_url}.#{AppConfig[:base_domain][Rails.env]}")
            expect(Config.nuo_progress).to be_nil
          end
        end
      end
    end

    describe 'Callbacks' do
      describe 'before_action :ensure_trial_account' do
        it 'renders base error if account is not in trial mode' do
          allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
          get :meta, format: :json
          expect(response).to have_http_status(:bad_request)
          expect(JSON.parse(response.body)['message']).to include('Account is not in trial mode')
        end
      end

      describe 'before_action :feature_enabled?' do
        it 'renders base error if personalized onboarding is not enabled' do
          allow_any_instance_of(Account).to receive(:personalized_onboarding?).and_return(false)
          get :meta, format: :json
          expect(response).to have_http_status(:forbidden)
          expect(JSON.parse(response.body)['message']).to include('Personalized Onboarding not enabled')
        ensure
          allow_any_instance_of(Account).to receive(:personalized_onboarding?).and_call_original
        end
      end
    end

    describe 'GET #calendly_invite_url' do
      let(:email) { 'sample@freshservice.com' }
      let(:request_body) { { email: email } }
      let(:headers) { { 'API-Token': INTERSTELLAR_CONFIG['crm_lookup_api_token'], 'Content-Type': 'application/json' } }
      let(:url) { INTERSTELLAR_CONFIG['crm_lookup_url'] }
      let(:cache_key) { "demo_scheduling_endpoints:#{@account.id}" }

      before do
        BaseRedis.remove_key(cache_key) # Clear cache before each test
        allow_any_instance_of(Interstellar::Integration).to receive(:make_proxy_request).with(
          body: request_body,
          params: nil,
          request_method: :post,
          headers: headers,
          url: url
        ).and_return(proxy_response)
      end

      context 'when the request is successful with owner email assigned' do
        let(:proxy_response) do
          OpenStruct.new(
            body: {
              'email' => 'sample@freshservice.com',
              'calendly' => "{\"calendly\": {\n  \"default\": {\n    \"30 Minute Meeting\": \"https://calendly.com/user-freshworks/30min\", \n    \"Second Event\": \"https://calendly.com/user-freshworks/second-event\"\n  }\n}}"
            },
            status: 200
          )
        end

        it 'returns event details' do
          allow(controller).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(Account).to receive(:grow_calendly_req_demo?).and_return(true)
          allow_any_instance_of(Interstellar::Integration).to receive(:make_proxy_request).and_return(proxy_response)
          get :calendly_invite_url, format: :json
          expect(response).to have_http_status(:ok)
          json_response = JSON.parse(response.body)
          expect(json_response['event_details']).to eq([
                                                         {
                                                           'event_url' => 'https://calendly.com/user-freshworks/30min',
                                                           'event_name' => '30 Minute Meeting'
                                                         },
                                                         {
                                                           'event_url' => 'https://calendly.com/user-freshworks/second-event',
                                                           'event_name' => 'Second Event'
                                                         }
                                                       ])
        end

        it 'caches the response with 24 hour TTL when event details are present' do
          allow(controller).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(Account).to receive(:grow_calendly_req_demo?).and_return(true)
          allow_any_instance_of(Interstellar::Integration).to receive(:make_proxy_request).and_return(proxy_response)

          expect(BaseRedis).to receive(:set_key_and_expiry).with(
            cache_key,
            anything,
            24.hours.to_i
          )

          get :calendly_invite_url, format: :json
          expect(response).to have_http_status(:ok)
        end

        it 'returns cached data on subsequent requests' do
          allow(controller).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(Account).to receive(:grow_calendly_req_demo?).and_return(true)
          allow_any_instance_of(Interstellar::Integration).to receive(:make_proxy_request).and_return(proxy_response)

          # First request - should fetch from API
          get :calendly_invite_url, format: :json
          first_response = JSON.parse(response.body)

          # Second request - should fetch from cache without calling API
          expect_any_instance_of(Interstellar::Integration).not_to receive(:make_proxy_request)
          get :calendly_invite_url, format: :json
          second_response = JSON.parse(response.body)

          expect(first_response).to eq(second_response)
        end
      end

      context 'when the request is successful but owner email is unassigned' do
        let(:proxy_response) do
          OpenStruct.new(
            body: {
              'email' => 'Unassigned',
              'calendly' => '',
              'FW_Enrichment_Source__c' => '',
              'FW_Enriched_Company_Size_Range__c' => '51-250'
            },
            status: 200
          )
        end

        it 'returns an empty event details' do
          allow(controller).to receive(:allowed_to_access?).and_return(true)
          allow(controller).to receive(:calendly_request_demo?).and_return(true)
          allow_any_instance_of(Account).to receive(:grow_calendly_req_demo?).and_return(true)
          allow_any_instance_of(Interstellar::Integration).to receive(:make_proxy_request).and_return(proxy_response)
          get :calendly_invite_url, format: :json
          expect(response).to have_http_status(:ok)
          json_response = JSON.parse(response.body)
          expect(json_response['event_details']).to eq([])
        end

        it 'caches the response with 15 minute TTL when event details are empty' do
          allow(controller).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(Account).to receive(:grow_calendly_req_demo?).and_return(true)
          allow_any_instance_of(Interstellar::Integration).to receive(:make_proxy_request).and_return(proxy_response)

          expect(BaseRedis).to receive(:set_key_and_expiry).with(
            cache_key,
            anything,
            15.minutes.to_i
          )

          get :calendly_invite_url, format: :json
          expect(response).to have_http_status(:ok)
        end
      end

      context 'when the contact is not present in CRM' do
        let(:proxy_response) do
          OpenStruct.new(
            body: {
              'message': 'Contact does not exist in CRM.'
            },
            status: 400
          )
        end

        it 'returns an empty event details' do
          allow(controller).to receive(:allowed_to_access?).and_return(true)
          allow(controller).to receive(:calendly_request_demo?).and_return(true)
          allow_any_instance_of(Account).to receive(:grow_calendly_req_demo?).and_return(true)
          allow_any_instance_of(Interstellar::Integration).to receive(:make_proxy_request).and_return(proxy_response)
          get :calendly_invite_url, format: :json
          expect(response).to have_http_status(:ok)
          json_response = JSON.parse(response.body)
          expect(json_response['event_details']).to eq([])
        end

        it 'caches the empty response with 15 minute TTL' do
          allow(controller).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(Account).to receive(:grow_calendly_req_demo?).and_return(true)
          allow_any_instance_of(Interstellar::Integration).to receive(:make_proxy_request).and_return(proxy_response)

          expect(BaseRedis).to receive(:set_key_and_expiry).with(
            cache_key,
            anything,
            15.minutes.to_i
          )

          get :calendly_invite_url, format: :json
          expect(response).to have_http_status(:ok)
        end
      end

      context 'when the calendly attribute is not present in response' do
        let(:proxy_response) do
          OpenStruct.new(
            body: {
              'email' => 'sample@freshservice.com'
            },
            status: 200
          )
        end

        it 'returns an empty event details' do
          allow(controller).to receive(:allowed_to_access?).and_return(true)
          allow(controller).to receive(:calendly_request_demo?).and_return(true)
          allow_any_instance_of(Account).to receive(:grow_calendly_req_demo?).and_return(true)
          allow_any_instance_of(Interstellar::Integration).to receive(:make_proxy_request).and_return(proxy_response)
          get :calendly_invite_url, format: :json
          expect(response).to have_http_status(:ok)
          json_response = JSON.parse(response.body)
          expect(json_response['event_details']).to eq([])
        end

        it 'caches the empty response with 15 minute TTL' do
          allow(controller).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(Account).to receive(:grow_calendly_req_demo?).and_return(true)
          allow_any_instance_of(Interstellar::Integration).to receive(:make_proxy_request).and_return(proxy_response)

          expect(BaseRedis).to receive(:set_key_and_expiry).with(
            cache_key,
            anything,
            15.minutes.to_i
          )

          get :calendly_invite_url, format: :json
          expect(response).to have_http_status(:ok)
        end
      end
    end
  end
end
