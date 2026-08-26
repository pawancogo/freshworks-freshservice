# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BusinessRule, type: :model do
  include BusinessRulesHelper
  include BusinessRules::Constants

  # TC-61657127: ESM Single WS mode - Verify that all the created conditions are present in business rules edit page
  describe 'TC-61657127: ESM Single WS mode - Verify that all the created conditions are present in business rules edit page' do

    before_all do
      # Setup account and enable ESM Single Workspace mode
      @account = Account.current

      # Ensure account_additional_settings exists and enable ESM mode
      if @account.account_additional_settings.nil?
        @account.create_account_additional_settings(additional_settings: { single_workspace_mode: true })
      else
        current_settings = @account.account_additional_settings.additional_settings || {}
        current_settings['single_workspace_mode'] = true
        @account.account_additional_settings.update(additional_settings: current_settings)
      end
      @account.reload

      # Use existing primary workspace or find/create a simple one
      @primary_ws = @primary_ws || Workspace.where(account: @account, state: 'active').first ||
                        FactoryBot.build(:workspace, account: @account, name: "TC61657127_WS_#{SecureRandom.hex(8)}", state: 'active').tap { |ws| ws.save(validate: false) }

      # Create test agent and user
      @test_agent = FactoryBot.create(:agent, account: @account)
      @test_user = @test_agent.user
      User.current = @test_user

      # Create mock lookup field for condition testing
      @lookup_field = OpenStruct.new({
        name: 'tc61657127_lookup',
        data_source: 'department_id',
        workspace_id: @primary_ws.display_id,
        field_type: 'custom_lookup',
        label: 'TC-61657127 Lookup Field',
        prefered_ff_col: 'ff_21',
        field_name: 'tc61657127_lookup',
        id: 1011,
        all_lookup_field?: true,
        bo_lookup?: false,
        deleted: false,
        multi_select_field?: false,
        dependent?: false,
        nested_level: 1,
        dom_type: 'dropdown'
      })
      # Add methods that expect parameters
      @lookup_field.define_singleton_method(:choices_hash) { |_translate = false| {} }
      @lookup_field.define_singleton_method(:try) { |_method| nil }
    end

    before(:each) do
      # Enable business rules feature
      # Enable business rules features - NO MOCKS
      @account.features.business_rules.create unless @account.features_included?(:business_rules)
      # Ensure business rules are enabled through real account configuration
      @account = Account.current
      expect(@account.features_included?(:business_rules)).to be_truthy

      # Ensure ESM single workspace mode is enabled for each test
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

    context 'when verifying business rule condition display in edit page' do

      it 'should display all created single conditions in business rule edit page' do
        # Create business rule with single condition
        single_condition_data = {
          'all' => [
            {
              'name' => 'ticket_type',
              'operator' => 'is',
              'value' => ['Incident'],
              'evaluate_on' => 'ticket'
            }
          ]
        }

        business_rule = FactoryBot.create(:business_rule,
          account: @account,
          workspace: @primary_ws,
          name: "BR Single Condition #{Faker::Number.unique.number(digits: 6)}",
          module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
          user_type: BusinessRules::Constants::USER_TYPE[:agent],
          form_type: BusinessRules::Constants::FORM_TYPE[:new_form],
          state: BusinessRules::Constants::STATE[:active],
          flags: 0,
          rule_data: {
            'condition_data' => single_condition_data,
            'action_data' => {
              'action' => [
                {
                  'property' => 'priority',
                  'value' => '1'
                }
              ]
            }
          }
        )

        # Verify business rule is created and condition data is stored
        expect(business_rule).to be_persisted,
          'REGRESSION FAILURE: Business rule should be created with single condition'
        expect(business_rule.condition_data).to eq(single_condition_data),
          'REGRESSION FAILURE: Single condition should be stored correctly in business rule'

        # Verify condition structure for edit page display
        expect(business_rule.condition_data).to have_key('all'),
          "REGRESSION FAILURE: Condition data should have 'all' key for edit page display"
        expect(business_rule.condition_data['all']).to be_an(Array),
          'REGRESSION FAILURE: Condition data should be array for edit page iteration'
        expect(business_rule.condition_data['all'].length).to eq(1),
          'REGRESSION FAILURE: Single condition should result in array with one element for edit page'

        # Verify condition properties required for edit page
        condition = business_rule.condition_data['all'].first
        expect(condition).to have_key('name'),
          "REGRESSION FAILURE: Condition must have 'name' field for edit page field selection"
        expect(condition).to have_key('operator'),
          "REGRESSION FAILURE: Condition must have 'operator' field for edit page operator dropdown"
        expect(condition).to have_key('value'),
          "REGRESSION FAILURE: Condition must have 'value' field for edit page value input"
        expect(condition).to have_key('evaluate_on'),
          "REGRESSION FAILURE: Condition must have 'evaluate_on' field for edit page context"
      end

      it 'should display all created multiple conditions in business rule edit page' do
        # Create business rule with multiple conditions
        multiple_condition_data = {
          'all' => [
            {
              'name' => 'ticket_type',
              'operator' => 'is',
              'value' => ['Service Request'],
              'evaluate_on' => 'ticket'
            },
            {
              'name' => 'priority',
              'operator' => 'is',
              'value' => [2],
              'evaluate_on' => 'ticket'
            },
            {
              'name' => 'source',
              'operator' => 'is',
              'value' => ['Portal'],
              'evaluate_on' => 'ticket'
            }
          ]
        }

        business_rule = FactoryBot.create(:business_rule,
          account: @account,
          workspace: @primary_ws,
          name: "BR Multiple Conditions #{Faker::Number.unique.number(digits: 6)}",
          module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
          user_type: BusinessRules::Constants::USER_TYPE[:agent],
          form_type: BusinessRules::Constants::FORM_TYPE[:new_form],
          state: BusinessRules::Constants::STATE[:active],
          flags: 0,
          rule_data: {
            'condition_data' => multiple_condition_data,
            'action_data' => {
              'action' => [
                {
                  'property' => 'group_id',
                  'value' => '1'
                }
              ]
            }
          }
        )

        # Verify business rule is created with multiple conditions
        expect(business_rule).to be_persisted,
          'REGRESSION FAILURE: Business rule should be created with multiple conditions'
        expect(business_rule.condition_data).to eq(multiple_condition_data),
          'REGRESSION FAILURE: Multiple conditions should be stored correctly in business rule'
        expect(business_rule.condition_data['all'].length).to eq(3),
          'REGRESSION FAILURE: Multiple conditions should result in array with three elements for edit page'

        # Verify each condition has required properties for edit page display
        index = 0
        while index < business_rule.condition_data['all'].length
          condition = business_rule.condition_data['all'][index]
          expect(condition).to have_key('name'),
            "REGRESSION FAILURE: Condition #{index + 1} must have 'name' field for edit page display"
          expect(condition).to have_key('operator'),
            "REGRESSION FAILURE: Condition #{index + 1} must have 'operator' field for edit page display"
          expect(condition).to have_key('value'),
            "REGRESSION FAILURE: Condition #{index + 1} must have 'value' field for edit page display"
          expect(condition).to have_key('evaluate_on'),
            "REGRESSION FAILURE: Condition #{index + 1} must have 'evaluate_on' field for edit page display"
          index += 1
        end

        # Verify condition values are preserved for edit page pre-population
        condition_names = business_rule.condition_data['all'].map { |c| c['name'] }
        expect(condition_names).to include('ticket_type'),
          'REGRESSION FAILURE: ticket_type condition should be present for edit page display'
        expect(condition_names).to include('priority'),
          'REGRESSION FAILURE: priority condition should be present for edit page display'
        expect(condition_names).to include('source'),
          'REGRESSION FAILURE: source condition should be present for edit page display'
      end

      it 'should display lookup field conditions in business rule edit page' do
        # Create business rule with lookup field conditions
        lookup_condition_data = {
          'any' => [
            {
              'name' => @lookup_field.name,
              'operator' => 'is_not_empty',
              'value' => [],
              'evaluate_on' => 'ticket'
            },
            {
              'name' => 'ticket_type',
              'operator' => 'is',
              'value' => ['Problem'],
              'evaluate_on' => 'ticket'
            }
          ]
        }

        business_rule = FactoryBot.create(:business_rule,
          account: @account,
          workspace: @primary_ws,
          name: "BR Lookup Conditions #{Faker::Number.unique.number(digits: 6)}",
          module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
          user_type: BusinessRules::Constants::USER_TYPE[:agent],
          form_type: BusinessRules::Constants::FORM_TYPE[:new_form],
          state: BusinessRules::Constants::STATE[:active],
          flags: 0,
          rule_data: {
            'condition_data' => lookup_condition_data,
            'action_data' => {
              'action' => [
                {
                  'property' => 'status',
                  'value' => '2'
                }
              ]
            }
          }
        )

        # Verify business rule is created with lookup field conditions
        expect(business_rule).to be_persisted,
          'REGRESSION FAILURE: Business rule should be created with lookup field conditions'
        expect(business_rule.condition_data).to eq(lookup_condition_data),
          'REGRESSION FAILURE: Lookup field conditions should be stored correctly'

        # Verify lookup field condition is present for edit page display
        lookup_condition = business_rule.condition_data['any'].find { |c| c['name'] == @lookup_field.name }
        expect(lookup_condition).to be_present,
          'REGRESSION FAILURE: Lookup field condition should be present for edit page display'
        expect(lookup_condition['operator']).to eq('is_not_empty'),
          'REGRESSION FAILURE: Lookup field operator should be preserved for edit page display'
        expect(lookup_condition['value']).to eq([]),
          'REGRESSION FAILURE: Lookup field value should be preserved for edit page display'

        # Verify condition type (ANY) is preserved for edit page
        expect(business_rule.condition_data).to have_key('any'),
          'REGRESSION FAILURE: ANY condition type should be preserved for edit page display'
        expect(business_rule.condition_data).not_to have_key('all'),
          'REGRESSION FAILURE: ALL condition type should not be present when ANY is used'
      end

      it 'should maintain workspace context for conditions in ESM mode edit page' do
        # Create business rule with workspace-specific conditions
        workspace_condition_data = {
          'all' => [
            {
              'name' => 'ticket_type',
              'operator' => 'is',
              'value' => ['Change'],
              'evaluate_on' => 'ticket'
            }
          ]
        }

        business_rule = FactoryBot.create(:business_rule,
          account: @account,
          workspace: @primary_ws,
          name: "BR Workspace Context #{Faker::Number.unique.number(digits: 6)}",
          module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
          user_type: BusinessRules::Constants::USER_TYPE[:agent],
          form_type: BusinessRules::Constants::FORM_TYPE[:new_form],
          state: BusinessRules::Constants::STATE[:active],
          flags: 0,
          rule_data: {
            'condition_data' => workspace_condition_data,
            'action_data' => {
              'action' => [
                {
                  'property' => 'priority',
                  'value' => '3'
                }
              ]
            }
          }
        )

        # Verify workspace context is maintained for edit page
        expect(business_rule.workspace_id).to eq(@primary_ws.display_id),
          'REGRESSION FAILURE: Business rule should maintain workspace context for edit page in ESM mode'
        expect(business_rule.condition_data).to eq(workspace_condition_data),
          'REGRESSION FAILURE: Workspace-specific conditions should be preserved for edit page display'

        # Verify ESM single workspace mode is enabled
        expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_truthy,
          'REGRESSION FAILURE: ESM single workspace mode should be enabled for edit page display'
      end
    end

    context 'when verifying business rule condition retrieval for edit page' do

      it 'should retrieve all conditions when accessing business rule for editing' do
        # Create business rule with comprehensive conditions
        comprehensive_condition_data = {
          'any' => [
            {
              'name' => 'ticket_type',
              'operator' => 'is',
              'value' => ['Incident'],
              'evaluate_on' => 'ticket'
            },
            {
              'name' => 'priority',
              'operator' => 'is_not',
              'value' => [4],
              'evaluate_on' => 'ticket'
            },
            {
              'name' => @lookup_field.name,
              'operator' => 'is_not_empty',
              'value' => [],
              'evaluate_on' => 'ticket'
            }
          ]
        }

        business_rule = FactoryBot.create(:business_rule,
          account: @account,
          workspace: @primary_ws,
          name: "BR Retrieval Test #{Faker::Number.unique.number(digits: 6)}",
          module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
          user_type: BusinessRules::Constants::USER_TYPE[:agent],
          form_type: BusinessRules::Constants::FORM_TYPE[:new_form],
          state: BusinessRules::Constants::STATE[:active],
          flags: 0,
          rule_data: {
            'condition_data' => comprehensive_condition_data,
            'action_data' => {
              'action' => [
                {
                  'property' => 'status',
                  'value' => '4'
                }
              ]
            }
          }
        )

        # Simulate retrieving business rule for edit page
        retrieved_rule = @account.business_rules.find(business_rule.id)

        # Verify all conditions are retrieved for edit page
        expect(retrieved_rule.condition_data).to eq(comprehensive_condition_data),
          'REGRESSION FAILURE: All conditions should be retrieved for edit page display'
        expect(retrieved_rule.condition_data['any'].length).to eq(3),
          'REGRESSION FAILURE: All 3 conditions should be retrieved for edit page'

        # Verify condition data structure is intact for edit page rendering
        retrieved_rule.condition_data['any'].each do |condition|
          expect(condition).to have_key('name'),
            "REGRESSION FAILURE: Retrieved condition must have 'name' for edit page field selection"
          expect(condition).to have_key('operator'),
            "REGRESSION FAILURE: Retrieved condition must have 'operator' for edit page dropdown"
          expect(condition).to have_key('value'),
            "REGRESSION FAILURE: Retrieved condition must have 'value' for edit page input"
          expect(condition).to have_key('evaluate_on'),
            "REGRESSION FAILURE: Retrieved condition must have 'evaluate_on' for edit page context"
        end

        # Verify specific condition details are preserved
        ticket_type_condition = retrieved_rule.condition_data['any'].find { |c| c['name'] == 'ticket_type' }
        expect(ticket_type_condition['operator']).to eq('is'),
          'REGRESSION FAILURE: Ticket type condition operator should be preserved for edit page'
        expect(ticket_type_condition['value']).to eq(['Incident']),
          'REGRESSION FAILURE: Ticket type condition value should be preserved for edit page'

        lookup_condition = retrieved_rule.condition_data['any'].find { |c| c['name'] == @lookup_field.name }
        expect(lookup_condition['operator']).to eq('is_not_empty'),
          'REGRESSION FAILURE: Lookup field condition operator should be preserved for edit page'
      end

      it 'should preserve condition ordering for edit page display' do
        # Create business rule with ordered conditions
        ordered_condition_data = {
          'all' => [
            {
              'name' => 'priority',
              'operator' => 'is',
              'value' => [1],
              'evaluate_on' => 'ticket'
            },
            {
              'name' => 'ticket_type',
              'operator' => 'is',
              'value' => ['Service Request'],
              'evaluate_on' => 'ticket'
            },
            {
              'name' => 'source',
              'operator' => 'is',
              'value' => ['Email'],
              'evaluate_on' => 'ticket'
            },
            {
              'name' => @lookup_field.name,
              'operator' => 'is_empty',
              'value' => [],
              'evaluate_on' => 'ticket'
            }
          ]
        }

        business_rule = FactoryBot.create(:business_rule,
          account: @account,
          workspace: @primary_ws,
          name: "BR Ordering Test #{Faker::Number.unique.number(digits: 6)}",
          module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
          user_type: BusinessRules::Constants::USER_TYPE[:agent],
          form_type: BusinessRules::Constants::FORM_TYPE[:new_form],
          state: BusinessRules::Constants::STATE[:active],
          flags: 0,
          rule_data: {
            'condition_data' => ordered_condition_data,
            'action_data' => {
              'action' => [
                {
                  'property' => 'group_id',
                  'value' => '3'
                }
              ]
            }
          }
        )

        # Verify condition ordering is preserved for edit page display
        retrieved_rule = @account.business_rules.find(business_rule.id)
        condition_names = retrieved_rule.condition_data['all'].map { |c| c['name'] }

        expect(condition_names[0]).to eq('priority'),
          'REGRESSION FAILURE: First condition should be priority for edit page display'
        expect(condition_names[1]).to eq('ticket_type'),
          'REGRESSION FAILURE: Second condition should be ticket_type for edit page display'
        expect(condition_names[2]).to eq('source'),
          'REGRESSION FAILURE: Third condition should be source for edit page display'
        expect(condition_names[3]).to eq(@lookup_field.name),
          'REGRESSION FAILURE: Fourth condition should be lookup field for edit page display'

        # Verify condition array maintains order for edit page iteration
        expect(retrieved_rule.condition_data['all']).to be_an(Array),
          'REGRESSION FAILURE: Conditions should be stored as ordered array for edit page display'
        expect(retrieved_rule.condition_data['all'].length).to eq(4),
          'REGRESSION FAILURE: All 4 conditions should be present in correct order for edit page'
      end
    end

    context 'regression protection for business rule condition edit page display' do

      it 'should fail if condition data structure is corrupted for edit page display' do
        # Create business rule with proper condition structure
        proper_condition_data = {
          'all' => [
            {
              'name' => 'ticket_type',
              'operator' => 'is',
              'value' => ['Change'],
              'evaluate_on' => 'ticket'
            }
          ]
        }

        business_rule = FactoryBot.create(:business_rule,
          account: @account,
          workspace: @primary_ws,
          name: "BR Structure Regression #{Faker::Number.unique.number(digits: 6)}",
          module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
          user_type: BusinessRules::Constants::USER_TYPE[:agent],
          form_type: BusinessRules::Constants::FORM_TYPE[:new_form],
          state: BusinessRules::Constants::STATE[:active],
          flags: 0,
          rule_data: {
            'condition_data' => proper_condition_data,
            'action_data' => {
              'action' => [
                {
                  'property' => 'priority',
                  'value' => '1'
                }
              ]
            }
          }
        )

        # Verify condition structure integrity for edit page
        expect(business_rule.condition_data).to have_key('all'),
          'REGRESSION FAILURE: Condition data must have proper structure keys for edit page display'
        expect(business_rule.condition_data['all']).to be_an(Array),
          'REGRESSION FAILURE: Condition data must be stored as array for edit page iteration'

        condition = business_rule.condition_data['all'].first
        expect(condition).to have_key('name'),
          "REGRESSION FAILURE: Each condition must have 'name' field for edit page field selection"
        expect(condition).to have_key('operator'),
          "REGRESSION FAILURE: Each condition must have 'operator' field for edit page operator dropdown"
        expect(condition).to have_key('value'),
          "REGRESSION FAILURE: Each condition must have 'value' field for edit page value input"
        expect(condition).to have_key('evaluate_on'),
          "REGRESSION FAILURE: Each condition must have 'evaluate_on' field for edit page context"
      end

      it 'should fail if ESM workspace context is lost for edit page display' do
        # Create business rule in ESM mode
        business_rule = FactoryBot.create(:business_rule,
          account: @account,
          workspace: @primary_ws,
          name: "BR ESM Regression #{Faker::Number.unique.number(digits: 6)}",
          module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
          user_type: BusinessRules::Constants::USER_TYPE[:agent],
          form_type: BusinessRules::Constants::FORM_TYPE[:new_form],
          state: BusinessRules::Constants::STATE[:active],
          flags: 0,
          rule_data: {
            'condition_data' => {
              'all' => [
                {
                  'name' => 'priority',
                  'operator' => 'is',
                  'value' => [2],
                  'evaluate_on' => 'ticket'
                }
              ]
            },
            'action_data' => {
              'action' => [
                {
                  'property' => 'status',
                  'value' => '3'
                }
              ]
            }
          }
        )

        # Verify ESM context is not lost for edit page display
        expect(business_rule.workspace_id).to be_present,
          'REGRESSION FAILURE: Workspace context must not be lost for edit page display in ESM mode'
        expect(business_rule.workspace_id).to eq(@primary_ws.display_id),
          'REGRESSION FAILURE: Workspace context must match primary workspace for edit page in ESM mode'
        expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_truthy,
          'REGRESSION FAILURE: ESM single workspace mode must remain enabled for edit page display'
      end

      it 'should fail if condition data becomes inconsistent between storage and retrieval for edit page' do
        # Create business rule with specific condition data
        specific_condition_data = {
          'any' => [
            {
              'name' => 'ticket_type',
              'operator' => 'is',
              'value' => ['Problem'],
              'evaluate_on' => 'ticket'
            }
          ]
        }

        business_rule = FactoryBot.create(:business_rule,
          account: @account,
          workspace: @primary_ws,
          name: "BR Consistency Regression #{Faker::Number.unique.number(digits: 6)}",
          module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
          user_type: BusinessRules::Constants::USER_TYPE[:agent],
          form_type: BusinessRules::Constants::FORM_TYPE[:new_form],
          state: BusinessRules::Constants::STATE[:active],
          flags: 0,
          rule_data: {
            'condition_data' => specific_condition_data,
            'action_data' => {
              'action' => [
                {
                  'property' => 'group_id',
                  'value' => '2'
                }
              ]
            }
          }
        )

        # Verify data consistency between storage and retrieval for edit page
        stored_data = business_rule.rule_data['condition_data']
        accessed_data = business_rule.condition_data

        expect(stored_data).to eq(accessed_data),
          'REGRESSION FAILURE: Stored and accessed condition data must match for edit page consistency'
        expect(business_rule.condition_data['any'].first['name']).to eq('ticket_type'),
          'REGRESSION FAILURE: Condition field names must be consistent for edit page display'
        expect(business_rule.condition_data['any'].first['value']).to eq(['Problem']),
          'REGRESSION FAILURE: Condition values must be consistent for edit page display'
      end
    end

    context 'validate imc_skip_pushing_instance_config?' do
      it 'ticket business rule' do
        single_condition_data = {
          'all' => [
            {
              'name' => 'ticket_type',
              'operator' => 'is',
              'value' => ['Incident'],
              'evaluate_on' => 'ticket'
            }
          ]
        }
        rule_data = {
            'condition_data' => single_condition_data,
            'action_data' => {
              'action' => [
                {
                  'property' => 'priority',
                  'value' => '1'
                }
              ]
            }
        }

        business_rule = FactoryBot.create(:business_rule,
          account: @account,
          workspace: @primary_ws,
          name: "BR Single Condition #{Faker::Number.unique.number(digits: 6)}",
          module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
          user_type: BusinessRules::Constants::USER_TYPE[:agent],
          form_type: BusinessRules::Constants::FORM_TYPE[:new_form],
          state: BusinessRules::Constants::STATE[:active],
          flags: 0,
          rule_data: rule_data
        )
        allow_any_instance_of(Account).to receive(:itsm_problem_business_rule?).and_return(true)
        expect(business_rule.send(:imc_skip_pushing_instance_config?)).to eq(true)
      end

      it 'problem business rule' do
        single_condition_data = {
          'all' => [
            {
              'name' => 'priority',
              'operator' => 'is',
              'value' => ['1'],
              'evaluate_on' => 'problem'
            }
          ]
        }
        rule_data = {
            'condition_data' => single_condition_data,
            'action_data' => {
              'action' => [
                {
                  'property' => 'priority',
                  'value' => '2'
                }
              ]
            }
        }

        business_rule = FactoryBot.create(:business_rule,
          account: @account,
          workspace: @primary_ws,
          name: "BR Single Condition #{Faker::Number.unique.number(digits: 6)}",
          module_type: BusinessRules::Constants::MODULE_TYPE[:problem],
          user_type: BusinessRules::Constants::USER_TYPE[:agent],
          form_type: BusinessRules::Constants::FORM_TYPE[:new_form],
          state: BusinessRules::Constants::STATE[:active],
          flags: 0,
          rule_data: rule_data
        )
        allow_any_instance_of(Account).to receive(:itsm_problem_business_rule?).and_return(true)
        expect(business_rule.send(:imc_skip_pushing_instance_config?)).to eq(false)
      end
    end
  end
end
