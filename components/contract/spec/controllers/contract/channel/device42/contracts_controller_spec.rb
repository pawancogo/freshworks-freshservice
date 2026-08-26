# frozen_string_literal: true
require_relative '../../../../spec_helper'
require_relative '../../shared_contracts_controller_spec'
require Rails.root.join('components/software/spec/helpers/software/applications_test_helper.rb')

module Contract
  module Channel
    module Device42
      RSpec.describe ContractsController, type: :controller, v2_controller: true do
        routes { Contract::Engine.routes }
        include(JsonPattern)
        include(::Software::ApplicationsTestHelper)
        include(::Contract::ContractsTestHelper)
        include(::ControllerTestHelper)
        include(::Contract::ApiContractsTestHelper)
        include(::Contract::ApiContractTypeFieldsTestHelper)
        include(GroupHelper)
        include(::Cmdb::VendorHelper)
        include(AttachmentHelper)
        include Cmdb::CmdbTestHelper

        before_all do
          secret = Psych.load_file(
            Rails.root.join('config/service_configs.yml')
          )[Rails.env]['service_configs']['device_42']

          body = {
            "iss": 'device_42',
            "iat": (Time.now.utc.to_f * 1000).to_i,
            "exp": ((Time.now.utc + 7.days).to_f * 1000).to_i,
            "aud": 'Freshservice'
          }

          @token = JWT.encode(body, secret)
          @account.make_current
        end

        context '#contracts create' do
          before(:each) do
            setup
            request.headers['Authorization'] = "Token #{@token}"
            @params = create_contract_params(type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], visible_to: Workspace.primary_workspace.groups.first.id)
          end

          include_examples 'contracts_create'

          it('without value for a mandatory custom field') do
            create_custom_field_for_contract_type(Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], field_type: 'custom_checkbox', column_name: 'cf_boolean01', field_name: 'check', position: 3, required: true)
            post(:create, construct_params(@params))
            assert_response(201)
            contract = Cmdb::Contract.find_by(contract_id: @params[:contract_number])
            expect(contract).to_not(be_nil)
            match_json(contracts_pattern(contract, Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]))
          end
        end

        context '#contracts update' do
          before(:each) do
            setup
            request.headers['Authorization'] = "Token #{@token}"
          end

          include_examples 'contracts_update'

          it('without value for a mandatory custom field') do
            contract = create_license({contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]})
            create_custom_field_for_contract_type(Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], field_name: 'tex', position: 1, required: true)
            put(:update, construct_params({id: contract.display_id, name: "#{Faker::Lorem.words(number: 1).join}"}))
            assert_response(200)
            contract = Cmdb::Contract.find_by(contract_id: contract.contract_id)
            expect(contract).to_not(be_nil)
            match_json(contracts_pattern(contract, Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]))
          end
        end

        context '#contracts associated assets' do
          before(:each) do
            setup
            request.headers['Authorization'] = "Token #{@token}"
          end

          include_examples 'contracts_associated_assets'
        end
      end
    end
  end
end
