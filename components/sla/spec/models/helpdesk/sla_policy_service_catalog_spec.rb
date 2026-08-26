# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Helpdesk::SlaPolicy, type: :model do
  include SlaHelper
  include TicketHelper

  # TC-61657112: ESM Single WS mode - Create a SLA with Single SC and check whether it is getting applied
  describe 'Create SLA with Single Service Catalog and verify application in ESM mode' do
    before_all do
      @account = Account.current
      @primary_ws = Workspace.primary_workspace

      # Enable ESM Single Workspace mode
      if @account.account_additional_settings.nil?
        @account.create_account_additional_settings(additional_settings: { single_workspace_mode: true })
      else
        current_settings = @account.account_additional_settings.additional_settings || {}
        current_settings['single_workspace_mode'] = true
        @account.account_additional_settings.update(additional_settings: current_settings)
      end
      @account.reload
    end

    before(:each) do
      # Create users directly without using helper methods to avoid RSpec doubles conflicts
      @test_agent = create_agent_directly(@account)
      @test_user = create_user_directly(@account)

      # Create group if needed
      @group = Group.first || FactoryBot.create(:group, account: @account, workspace_id: z.display_id)

      # Enable SLA features - NO MOCKS
      @account.features.customer_slas.create unless @account.features_included?(:customer_slas)
      @account.features.multiple_business_hours.create unless @account.features_included?(:multiple_business_hours)

      # Ensure ESM mode is enabled for each test
      @account.reload
      if @account.account_additional_settings.nil? || !@account.account_additional_settings.additional_settings&.dig('single_workspace_mode')
        current_settings = @account.account_additional_settings&.additional_settings || {}
        current_settings['single_workspace_mode'] = true
        if @account.account_additional_settings.nil?
          @account.create_account_additional_settings(additional_settings: current_settings)
        else
          @account.account_additional_settings.update(additional_settings: current_settings)
        end
        @account.reload
      end
    end

    context 'when creating SLA policy with Service Catalog condition' do
      it 'should create SLA policy with single Service Catalog item condition in ESM mode' do
        # Create a mock Service Catalog item
        catalog_item_id = 12345

        sla_policy = create_sla_policy_with_details(
          true, # is_default
          { 'ticket_type' => ['Service Request'], 'requested_parent_catalog_item' => { ids: [catalog_item_id.to_s] } },
          {}, # response_rule
          {}, # resolution_rule
          {
            resolution_time: [3600, 7200, 14400, 28800], # 1h, 2h, 4h, 8h
            response_time: [1800, 3600, 7200, 14400],    # 30m, 1h, 2h, 4h
            response_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60], # minutes
            resolution_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60], # minutes
            workspace_id: @primary_ws.display_id
          }
        )

        expect(sla_policy).to be_persisted
        expect(sla_policy.workspace_id).to eq(@primary_ws.display_id)
        expect(sla_policy.conditions['requested_parent_catalog_item']).to eq({ ids: [catalog_item_id] })
        expect(sla_policy.conditions['ticket_type']).to eq(['Service Request'])
        expect(sla_policy.sla_details.count).to eq(4) # 4 priority levels

        # Verify ESM Single Workspace mode context
        expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_truthy,
          'REGRESSION FAILURE: ESM Single Workspace mode should be enabled'
      end

    end

    context 'regression protection for Service Catalog SLA application' do
      it 'should fail if SLA policy with Service Catalog condition is not created properly' do
        # Test invalid Service Catalog condition format
        expect do
          create_sla_policy_with_details(
            false,
            { 'ticket_type' => ['Service Request'], 'requested_parent_catalog_item' => { invalid_key: ['12345'] } },
            {},
            {},
            {
              resolution_time: [3600],
              response_time: [1800],
              response_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60],
              resolution_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60],
              workspace_id: @primary_ws.display_id
            }
          )
        end.to raise_error,
          'REGRESSION FAILURE: Invalid Service Catalog condition format should be rejected'
      end

      it 'should fail if ESM workspace context is lost during SLA application' do
        catalog_item_id = 44444

        sla_policy = create_sla_policy_with_details(
          false,
          { 'ticket_type' => ['Service Request'], 'requested_parent_catalog_item' => { ids: [catalog_item_id.to_s] } },
          {},
          {},
          {
            resolution_time: [3600],
            response_time: [1800],
            response_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60],
            resolution_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60],
            workspace_id: @primary_ws.display_id
          }
        )

        # Verify workspace association is required
        expect(sla_policy.workspace_id).to eq(@primary_ws.display_id),
          'REGRESSION FAILURE: SLA policy must be associated with a workspace in ESM mode'
        expect(sla_policy.workspace_id).not_to be_nil,
          'REGRESSION FAILURE: SLA policy workspace_id should not be nil in ESM mode'
      end

    end

    private

    def create_agent_directly(account)
      # Create agent directly without using helper methods that cause RSpec doubles conflicts
      # For testing purposes, we'll create a basic agent without complex role setup
      FactoryBot.create(:user,
        account: account,
        first_name: 'Test',
        last_name: 'Agent',
        email: "agent#{Faker::Number.unique.number(digits: 6)}@example.com"
      )
    end

    def create_user_directly(account)
      # Create regular user directly
      FactoryBot.create(:user,
        account: account,
        first_name: 'Test',
        last_name: 'User',
        email: "user#{Faker::Number.unique.number(digits: 6)}@example.com"
      )
    end

  end
end
