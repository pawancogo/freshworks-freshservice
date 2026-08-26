# frozen_string_literal: true
require 'spec_helper'

RSpec.describe SampleDataLoaderController, type: :controller, v2_controller: true do
  include WorkspacesHelper
  include Catalog::ItemHelper
  describe '#load_sample_data' do
    let(:modules) { %w[ticket change] }

    before do
      setup
      stub_private_api
    end

    it 'calls populate_seed for each module' do
      allow_any_instance_of(Account).to receive(:na_region_signup?).and_return(true)
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)
      allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
      expect(SeedFu::PopulateSeed).to receive(:populate).with(anything, ['change.rb'])
      post :load_sample_data, params: { modules: modules }, format: :json
      assert_response 200
      assert_equal JSON.parse(response.body)['success_modules'].count, 2
    end

    it 'handle errors for each module' do
      allow_any_instance_of(Account).to receive(:na_region_signup?).and_return(true)
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)
      allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
      allow(controller).to receive(:populate_seed).with(anything).and_raise(StandardError)
      post :load_sample_data, params: { modules: modules }, format: :json
      assert_response 200
      assert_equal JSON.parse(response.body)['failed_modules'].count, 2
    end

    it 'renders json_response with error message if module_name is not correct' do
      allow(controller).to receive(:valid_module_names?).and_return(false)
      post :load_sample_data, params: { modules: modules }, format: :json
      json_response = JSON.parse(response.body)
      expect(json_response['success']).to be_falsey
      expect(json_response['message']).to eq('Invalid Module')
    end

    it 'renders json_response with error message if account is not in single WS mode' do
      allow_any_instance_of(Account).to receive(:na_region_signup?).and_return(true)
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
      post :load_sample_data, params: { modules: modules }, format: :json
      json_response = JSON.parse(response.body)
      expect(json_response['success']).to be_falsey
      expect(json_response['message']).to eq('Account is not in single WS mode')
    end

    it 'renders json_response with error message if account is not in NA region' do
      allow_any_instance_of(Account).to receive(:na_region_signup?).and_return(false)
      post :load_sample_data, params: { modules: modules }, format: :json
      json_response = JSON.parse(response.body)
      expect(json_response['success']).to be_falsey
      expect(json_response['message']).to eq('Account is not in NA region')
    end

    it 'renders json_response with error message if account is not in trial mode' do
      allow_any_instance_of(Account).to receive(:na_region_signup?).and_return(true)
      allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
      post :load_sample_data, params: { modules: modules }, format: :json
      json_response = JSON.parse(response.body)
      expect(json_response['success']).to be_falsey
      expect(json_response['message']).to eq('Account is not in trial mode')
    end

    context 'when account mode is ITSM' do
      before_all do
        Account.find_by(mode: 1).make_current
        @category = create_service_category
        create_service_item(@category.id, name: 'Logitech Wireless Mouse')
        create_service_item(@category.id, name: 'Dell Monitor')
      end

      before do
        allow_any_instance_of(Account).to receive(:na_region_signup?).and_return(true)
        allow(::Workspace).to receive(:single_workspace_mode).and_return(true)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
        @account.tickets.destroy_all
      end

      context 'when module is ticket' do
        context 'and catalog items are present' do
          it 'seeds ESM flow tickets' do
            post :load_sample_data, params: { modules: %w[ticket] }, format: :json
            expect(response).to have_http_status(:ok)
            expect(@account.tickets.reload.count).to eq(3)
            expect(JSON.parse(response.body)['success_modules'].count).to eq(1)
            expect(@account.tickets.pluck(:subject)).to eq([
                                                             'What’s wrong with my email?',
                                                             'Request for Support : Logitech Wireless Mouse',
                                                             'Request for Support : Dell Monitor'
                                                           ])
          end
        end

        context 'and catalog items are blank' do
          before { Workspace.current.catalog_items.destroy_all }

          it 'seeds only the incident ticket' do
            post :load_sample_data, params: { modules: %w[ticket] }, format: :json
            expect(response).to have_http_status(:ok)
            expect(@account.tickets.reload.count).to eq(1)
            expect(JSON.parse(response.body)['success_modules'].count).to eq(1)
            expect(@account.tickets.pluck(:subject)).to eq(['What’s wrong with my email?'])
          end
        end

        context 'when current user is nil' do
          before do
            allow_any_instance_of(Seeds::Workspace::Itsm::Ticket).to receive(:current_user).and_return(nil)
          end

          it 'does not seed tickets' do
            post :load_sample_data, params: { modules: %w[ticket] }, format: :json
            expect(response).to have_http_status(:ok)
            expect(@account.tickets.reload.count).to eq(0)
            expect(JSON.parse(response.body)['failed_modules'].count).to eq(1)
          end

          it 'raises an error when creating a service request' do
            expect do
              Seeds::Workspace::Itsm::Ticket.new.send(:create_service_request, 'Logitech Wireless Mouse', 3)
            end.to raise_error(RuntimeError)
          end
        end

        context 'when tickets already exist' do
          before do
            allow_any_instance_of(Seeds::Workspace::Itsm::Ticket).to receive_message_chain(:current_account, :tickets, :exists?).and_return(true)
          end

          it 'does not seed duplicate tickets' do
            post :load_sample_data, params: { modules: %w[ticket] }, format: :json
            expect(response).to have_http_status(:ok)
            expect(@account.tickets.count).to eq(0)
          end
        end
      end

      context 'when msp_ticket flag is true' do
        context 'and catalog items are present' do
          it 'seeds ESM flow tickets' do
            post :load_sample_data, params: { modules: %w[ticket] }, format: :json
            expect(response).to have_http_status(:ok)
            expect(@account.tickets.reload.count).to eq(3)
            expect(JSON.parse(response.body)['success_modules'].count).to eq(1)
            expect(@account.tickets.pluck(:subject)).to eq([
                                                             'What’s wrong with my email?',
                                                             'Request for Support : Logitech Wireless Mouse',
                                                             'Request for Support : Dell Monitor'
                                                           ])
          end
        end
      end
    end

    context 'when account mode is msp', account_mode: :msp do
      let!(:msp_client) { create_workspace(name: 'MSP Client') }

      before do
        @account.tickets.destroy_all
        allow_any_instance_of(Account).to receive(:na_region_signup?).and_return(true)
        allow(::Workspace).to receive(:single_workspace_mode).and_return(true)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
      end

      context 'when module is ticket' do
        context 'when service catalog is not enabled' do
          before do
            allow_any_instance_of(Account).to receive(:features_included?).and_call_original
            allow_any_instance_of(Account).to receive(:features_included?).with(:service_catalog).and_return(false)
          end

          it 'seeds three incident tickets only for the ticket module' do
            post :load_sample_data, params: { modules: %w[ticket] }, format: :json
            expect(response).to have_http_status(:ok)
            expect(@account.tickets.reload.count).to eq(3)
            expect(parsed_response['success_modules'].count).to eq(1)
            expect(@account.tickets.pluck(:subject)).to eq([
                                                             'Internet Connectivity Issue',
                                                             'Software Application Crash',
                                                             'Printer Not Working'
                                                           ])
          end
        end

        context 'when service catalog is enabled' do
          before do
            # Ensure account context is set before creating catalog items
            @account.make_current
            @category = create_service_category(nil, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
            create_service_item(@category.id, name: 'Dell Monitor', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
            create_service_item(@category.id, name: 'Logitech Wireless Mouse', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
            allow_any_instance_of(Account).to receive(:features_included?).and_call_original
            allow_any_instance_of(Account).to receive(:features_included?).with(:service_catalog).and_return(true)
          end

          it 'seeds incident and service request tickets' do
            post :load_sample_data, params: { modules: %w[ticket] }, format: :json
            expect(response).to have_http_status(:ok)
            expect(@account.tickets.reload.count).to eq(5)
            expect(parsed_response['success_modules'].count).to eq(1)

            incident_subjects = [
              'Internet Connectivity Issue',
              'Software Application Crash',
              'Printer Not Working'
            ]

            # Service request subjects use current user's name
            current_user_name = User.current&.name || 'Support'
            service_request_subjects = [
              "Request for #{current_user_name} : Dell Monitor",
              "Request for #{current_user_name} : Logitech Wireless Mouse"
            ]

            expect(@account.tickets.pluck(:subject)).to match_array(incident_subjects + service_request_subjects)
          end
        end

        it 'does not seed tickets when current_user is nil' do
          allow_any_instance_of(Seeds::Workspace::Msp::Ticket).to receive(:current_user).and_return(nil)
          post :load_sample_data, params: { modules: %w[ticket] }, format: :json
          expect(response).to have_http_status(:ok)
          expect(@account.tickets.reload).to be_empty
          expect(parsed_response['failed_modules'].count).to eq(1)
        end

        it 'does not seed tickets if they already exist' do
          allow_any_instance_of(Seeds::Workspace::Msp::Ticket)
            .to receive_message_chain(:current_account, :tickets, :exists?).and_return(true)
          post :load_sample_data, params: { modules: %w[ticket] }, format: :json
          expect(response).to have_http_status(:ok)
          expect(@account.tickets.count).to eq(0)
        end
      end

      context 'when account is not in single workspace mode' do
        before { allow(Workspace).to receive(:single_workspace_mode).and_return(false) }

        it 'returns a success response with success_modules' do
          post :load_sample_data, params: { modules: %w[ticket] }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parsed_response['success_modules'].count).to eq(1)
        end
      end

      def parsed_response
        JSON.parse(response.body)
      end
    end

    context 'ESM Cloud validation' do
      # Classification: High Importance
      # Type: Edge Case
      # Scenario: Validating unsupported modules for ESM Cloud accounts
      # Impact: Business logic for ESM Cloud account restrictions

      before do
        allow(::Account.current).to receive(:na_region_signup?).and_return(true)
        allow(::Workspace).to receive(:single_workspace_mode).and_return(true)
        allow(::Account.current.subscription_from_cache).to receive(:trial?).and_return(true)
      end

      it 'allows supported modules for ESM Cloud accounts' do
        ::Subscription::CloudTypes.set_current_as(:esm)
        allow(controller).to receive(:populate_seed).and_return(true)

        post :load_sample_data, params: { modules: %w[ticket solution_article] }, format: :json

        expect(response).to have_http_status(:ok)
        json_response = ::JSON.parse(response.body)
        expect(json_response['success_modules']).to eq(%w[ticket solution_article])
      end

      it 'rejects unsupported modules for ESM Cloud accounts' do
        ::Subscription::CloudTypes.set_current_as(:esm)

        post :load_sample_data, params: { modules: %w[ticket change] }, format: :json

        expect(response).to have_http_status(:bad_request)
        expect(::JSON.parse(response.body)['message']).to eq('Unsupported Module')
      end

      it 'allows all modules for non-ESM Cloud accounts' do
        allow(controller).to receive(:populate_seed).and_return(true)

        post :load_sample_data, params: { modules: %w[ticket change problem] }, format: :json

        expect(response).to have_http_status(:ok)
        json_response = ::JSON.parse(response.body)
        expect(json_response['success_modules']).to eq(%w[ticket change problem])
      end
    end
  end
end
