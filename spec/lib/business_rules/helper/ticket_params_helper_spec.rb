# frozen_string_literal: true
require 'spec_helper'

RSpec.describe BusinessRules::Helper::TicketParamsHelper do
  include TicketHelper
  include Ticket::TicketFieldsSpecHelper
  include AutomationsHelper
  include WorkspaceHelper

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @cus_tkt_field = create_custom_field_ticket('custom_text', :text)
    @account.clear_ticket_fields_from_cache
    @scn_with_default_fld = create_scn_automation_rule(account_id: @account.id,
        accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
        action_data: [{ name: 'priority' , value: 1}])
    @scn_with_custom_fld = create_scn_automation_rule(account_id: @account.id,
        accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
        action_data: [{ name: @cus_tkt_field.name , value: '1'}])
    @scn_with_tag_fld = create_scn_automation_rule(account_id: @account.id,
        accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
        action_data: [{ name: 'add_tag' , value: '1'}])
    @ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN })
    @ticket_with_custom_field = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@cus_tkt_field.name}" => 'value_for_custom_text' }})
    @cus_tkt_lkp_field = create_ticket_lookup_field
    @scn_with_custom_lkp_fld = create_scn_automation_rule(account_id: @account.id,
        accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
        action_data: [{ name: @cus_tkt_lkp_field.name , value: '1'}])
    # Create a custom nested field with L2 and L3 for nested fields tests
    @custom_nested_field = create_custom_nested_field(labels: %w[Location State City])
    @account.clear_ticket_fields_from_cache
    @ticket_with_nested_field = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN })
  end

  context 'TicketParamsHelper - convert scenario actions to param' do
    it '#when action field is default field' do
      params = Object.new.extend(BusinessRules::Helper::TicketParamsHelper).convert_scenario_actions_to_param(@scn_with_default_fld, @ticket)
      expect(params.dig('priority').present?).to eq(true)
    end

    it '#when action field is custom field' do
      params = Object.new.extend(BusinessRules::Helper::TicketParamsHelper).convert_scenario_actions_to_param(@scn_with_custom_fld, @ticket_with_custom_field)
      result = params[:custom_field]
      expect(result).not_to be_nil
      expect(result.dig(@cus_tkt_field.name).present?).to eq(true)
    end

    it '#when action field is add_tag' do
      params = Object.new.extend(BusinessRules::Helper::TicketParamsHelper).convert_scenario_actions_to_param(@scn_with_tag_fld, @ticket)
      helpdesk = params.dig('helpdesk')
      expect(helpdesk).not_to be_nil
      expect(helpdesk.dig('tags').present?).to eq(true)
    end

    it '#when action field is custom field - lookup field' do
      Account.current.clear_all_ticket_custom_fields
      params = Object.new.extend(BusinessRules::Helper::TicketParamsHelper).convert_scenario_actions_to_param(@scn_with_custom_lkp_fld, @ticket_with_custom_field)
      result = params[:custom_field]
      expect(result).not_to be_nil
      expect(result.dig(@cus_tkt_lkp_field.name).present?).to eq(true)
    end
  end

  context 'TicketParamsHelper - nested fields extraction for set_nested_fields' do
    before do
      allow(Account.current).to receive(:er_scenario_nested_fields?).and_return(true)
    end

    describe 'positive cases' do
      it '#extracts L2 and L3 values from nested_rules for custom nested field' do
        l1_field_name = @custom_nested_field.ticket_field.name
        l2_field_name = @custom_nested_field.name
        l3_field = @custom_nested_field.ticket_field.nested_ticket_fields.find_by(level: 3)
        l3_field_name = l3_field.name if l3_field

        action_data = [{
          name: 'set_nested_fields',
          category_name: l1_field_name,
          value: 'USA',
          nested_rules: [
            { name: l2_field_name, value: 'California' },
            { name: l3_field_name, value: 'San Francisco' }
          ]
        }]

        scenario = create_scn_automation_rule(
          account_id: @account.id,
          accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
          action_data: action_data
        )

        params = Object.new.extend(BusinessRules::Helper::TicketParamsHelper).convert_scenario_actions_to_param(scenario, @ticket_with_nested_field)

        # L1 should be in custom_field
        expect(params[:custom_field]).not_to be_nil
        expect(params[:custom_field][l1_field_name]).to eq('USA')

        # L2 should be in custom_field
        expect(params[:custom_field][l2_field_name]).to eq('California')

        # L3 should be in custom_field if it exists
        expect(params[:custom_field][l3_field_name]).to eq('San Francisco') if l3_field_name
      end

      it '#extracts nested fields for default category field' do
        action_data = [{
          name: 'set_nested_fields',
          category_name: 'category',
          value: 'Network',
          nested_rules: [
            { name: 'sub_category', value: 'Connectivity' },
            { name: 'item_category', value: 'Router' }
          ]
        }]

        scenario = create_scn_automation_rule(
          account_id: @account.id,
          accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
          action_data: action_data
        )

        params = Object.new.extend(BusinessRules::Helper::TicketParamsHelper).convert_scenario_actions_to_param(scenario, @ticket)

        # L1 (category) should be at root level (default field)
        expect(params['category']).to eq('Network')

        # L2 (sub_category) should be at root level (default field)
        expect(params['sub_category']).to eq('Connectivity')

        # L3 (item_category) should be at root level (default field)
        expect(params['item_category']).to eq('Router')
      end

      it '#handles nested fields with string keys in nested_rules (symbolization)' do
        l1_field_name = @custom_nested_field.ticket_field.name
        l2_field_name = @custom_nested_field.name

        action_data = [{
          'name' => 'set_nested_fields',
          'category_name' => l1_field_name,
          'value' => 'USA',
          'nested_rules' => [
            { 'name' => l2_field_name, 'value' => 'California' }
          ]
        }]

        scenario = create_scn_automation_rule(
          account_id: @account.id,
          accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
          action_data: action_data
        )

        params = Object.new.extend(BusinessRules::Helper::TicketParamsHelper).convert_scenario_actions_to_param(scenario, @ticket_with_nested_field)

        expect(params[:custom_field][l1_field_name]).to eq('USA')
        expect(params[:custom_field][l2_field_name]).to eq('California')
      end
    end

    describe 'negative cases' do
      it '#does not extract nested fields when nested_rules is empty' do
        l1_field_name = @custom_nested_field.ticket_field.name

        action_data = [{
          name: 'set_nested_fields',
          category_name: l1_field_name,
          value: 'USA',
          nested_rules: []
        }]

        scenario = create_scn_automation_rule(
          account_id: @account.id,
          accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
          action_data: action_data
        )

        params = Object.new.extend(BusinessRules::Helper::TicketParamsHelper).convert_scenario_actions_to_param(scenario, @ticket_with_nested_field)

        # L1 should be extracted
        expect(params[:custom_field][l1_field_name]).to eq('USA')

        # No nested fields should be extracted
        expect(params[:custom_field].keys).to match_array([l1_field_name])
      end

      it '#does not extract nested fields when nested_rules is nil' do
        l1_field_name = @custom_nested_field.ticket_field.name

        action_data = [{
          name: 'set_nested_fields',
          category_name: l1_field_name,
          value: 'USA',
          nested_rules: nil
        }]

        scenario = create_scn_automation_rule(
          account_id: @account.id,
          accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
          action_data: action_data
        )

        params = Object.new.extend(BusinessRules::Helper::TicketParamsHelper).convert_scenario_actions_to_param(scenario, @ticket_with_nested_field)

        # L1 should be extracted
        expect(params[:custom_field][l1_field_name]).to eq('USA')

        # No nested fields should be extracted
        expect(params[:custom_field].keys).to match_array([l1_field_name])
      end

      it '#does not extract nested fields when action is not set_nested_fields' do
        l1_field_name = @custom_nested_field.ticket_field.name

        action_data = [{
          name: 'set_custom_field', # Not set_nested_fields
          category_name: l1_field_name,
          value: 'USA',
          nested_rules: [
            { name: 'some_field', value: 'Some Value' }
          ]
        }]

        scenario = create_scn_automation_rule(
          account_id: @account.id,
          accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
          action_data: action_data
        )

        params = Object.new.extend(BusinessRules::Helper::TicketParamsHelper).convert_scenario_actions_to_param(scenario, @ticket_with_nested_field)

        # nested_rules should be ignored when action is not set_nested_fields
        expect(params[:custom_field]&.[]('some_field')).to be_nil
      end

      it '#does not extract nested fields when er_scenario_nested_fields flag is disabled' do
        allow(Account.current).to receive(:er_scenario_nested_fields?).and_return(false)

        l1_field_name = @custom_nested_field.ticket_field.name
        l2_field_name = @custom_nested_field.name

        action_data = [{
          name: 'set_nested_fields',
          category_name: l1_field_name,
          value: 'USA',
          nested_rules: [
            { name: l2_field_name, value: 'California' }
          ]
        }]

        scenario = create_scn_automation_rule(
          account_id: @account.id,
          accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
          action_data: action_data
        )

        params = Object.new.extend(BusinessRules::Helper::TicketParamsHelper).convert_scenario_actions_to_param(scenario, @ticket_with_nested_field)

        expect(params[:custom_field][l1_field_name]).to eq('USA')
        expect(params[:custom_field][l2_field_name]).to be_nil
      end

      it '#does not extract nested field if ticket does not respond_to it' do
        l1_field_name = @custom_nested_field.ticket_field.name

        action_data = [{
          name: 'set_nested_fields',
          category_name: l1_field_name,
          value: 'USA',
          nested_rules: [
            { name: 'non_existent_field_123', value: 'Some Value' }
          ]
        }]

        scenario = create_scn_automation_rule(
          account_id: @account.id,
          accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
          action_data: action_data
        )

        params = Object.new.extend(BusinessRules::Helper::TicketParamsHelper).convert_scenario_actions_to_param(scenario, @ticket_with_nested_field)

        # L1 should be extracted
        expect(params[:custom_field][l1_field_name]).to eq('USA')

        # Non-existent nested field should NOT be extracted (respond_to? check fails)
        expect(params[:custom_field]&.[]('non_existent_field_123')).to be_nil
      end

      it '#skips nested_rule entries with blank name (line 39) and skips when ticket does not respond_to (line 40)' do
        l1_field_name = @custom_nested_field.ticket_field.name
        l2_field_name = @custom_nested_field.name

        action_data = [{
          name: 'set_nested_fields',
          category_name: l1_field_name,
          value: 'USA',
          nested_rules: [
            { name: '', value: 'ignored' },           # blank name -> next (line 39)
            { name: 'unknown_field_xyz', value: 'x' }, # ticket does not respond_to -> next (line 40)
            { name: l2_field_name, value: 'California' } # valid -> added
          ]
        }]

        scenario = create_scn_automation_rule(
          account_id: @account.id,
          accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
          action_data: action_data
        )

        params = Object.new.extend(BusinessRules::Helper::TicketParamsHelper).convert_scenario_actions_to_param(scenario, @ticket_with_nested_field)

        expect(params[:custom_field][l1_field_name]).to eq('USA')
        expect(params[:custom_field][l2_field_name]).to eq('California')
        expect(params[:custom_field]&.[]('unknown_field_xyz')).to be_nil
      end
    end

    describe 'when customer sends L2/L3 empty or blank (key present with value nil so BR runs)' do
      it '#adds L2 to params with value nil when scenario sends L2 empty (custom nested); L1 and L3 unchanged' do
        l1_field_name = @custom_nested_field.ticket_field.name
        l2_field_name = @custom_nested_field.name
        l3_field = @custom_nested_field.ticket_field.nested_ticket_fields.find_by(level: 3)
        l3_field_name = l3_field&.name

        allow(@ticket_with_nested_field).to receive(:respond_to?).with(l1_field_name).and_return(true)
        allow(@ticket_with_nested_field).to receive(:respond_to?).and_call_original

        action_data = [{
          name: 'set_nested_fields',
          category_name: l1_field_name,
          value: 'USA',
          nested_rules: [
            { name: l2_field_name, value: '' },
            l3_field_name ? { name: l3_field_name, value: 'San Francisco' } : nil
          ].compact
        }]

        scenario = create_scn_automation_rule(
          account_id: @account.id,
          accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
          action_data: action_data
        )

        params = Object.new.extend(BusinessRules::Helper::TicketParamsHelper).convert_scenario_actions_to_param(scenario, @ticket_with_nested_field)

        expect(params[:custom_field][l1_field_name]).to eq('USA')
        expect(params[:custom_field]).to have_key(l2_field_name)
        expect(params[:custom_field][l2_field_name]).to be_nil
        expect(params[:custom_field][l3_field_name]).to eq('San Francisco') if l3_field_name
      end

      it '#adds sub_category to params with value nil when scenario sends it empty (default category)' do
        allow(@ticket).to receive(:respond_to?).with('category').and_return(true)
        allow(@ticket).to receive(:respond_to?).and_call_original

        action_data = [{
          name: 'set_nested_fields',
          category_name: 'category',
          value: 'Network',
          nested_rules: [
            { name: 'sub_category', value: '' },
            { name: 'item_category', value: 'Router' }
          ]
        }]

        scenario = create_scn_automation_rule(
          account_id: @account.id,
          accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
          action_data: action_data
        )

        params = Object.new.extend(BusinessRules::Helper::TicketParamsHelper).convert_scenario_actions_to_param(scenario, @ticket)

        expect(params['category']).to eq('Network')
        expect(params).to have_key('sub_category')
        expect(params['sub_category']).to be_nil
        expect(params['item_category']).to eq('Router')
      end

      it '#adds L2 to params with value nil when scenario sends L2 value nil (treated as blank)' do
        l1_field_name = @custom_nested_field.ticket_field.name
        l2_field_name = @custom_nested_field.name

        allow(@ticket_with_nested_field).to receive(:respond_to?).with(l1_field_name).and_return(true)
        allow(@ticket_with_nested_field).to receive(:respond_to?).and_call_original

        action_data = [{
          name: 'set_nested_fields',
          category_name: l1_field_name,
          value: 'USA',
          nested_rules: [
            { name: l2_field_name, value: nil }
          ]
        }]

        scenario = create_scn_automation_rule(
          account_id: @account.id,
          accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
          action_data: action_data
        )

        params = Object.new.extend(BusinessRules::Helper::TicketParamsHelper).convert_scenario_actions_to_param(scenario, @ticket_with_nested_field)

        expect(params[:custom_field][l1_field_name]).to eq('USA')
        expect(params[:custom_field]).to have_key(l2_field_name)
        expect(params[:custom_field][l2_field_name]).to be_nil
      end
    end

    describe 'edge cases for nested field values' do
      it '#treats whitespace-only L2 value as blank and sets nil in params' do
        l1_field_name = @custom_nested_field.ticket_field.name
        l2_field_name = @custom_nested_field.name

        allow(@ticket_with_nested_field).to receive(:respond_to?).with(l1_field_name).and_return(true)
        allow(@ticket_with_nested_field).to receive(:respond_to?).and_call_original

        action_data = [{
          name: 'set_nested_fields',
          category_name: l1_field_name,
          value: 'USA',
          nested_rules: [
            { name: l2_field_name, value: '   ' }
          ]
        }]

        scenario = create_scn_automation_rule(
          account_id: @account.id,
          accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
          action_data: action_data
        )

        params = Object.new.extend(BusinessRules::Helper::TicketParamsHelper).convert_scenario_actions_to_param(scenario, @ticket_with_nested_field)

        expect(params[:custom_field]).to have_key(l2_field_name)
        expect(params[:custom_field][l2_field_name]).to be_nil
      end

      it '#sets L2 with value and L3 as nil when only L3 is empty (mixed)' do
        allow(@ticket).to receive(:respond_to?).with('category').and_return(true)
        allow(@ticket).to receive(:respond_to?).and_call_original

        action_data = [{
          name: 'set_nested_fields',
          category_name: 'category',
          value: 'Network',
          nested_rules: [
            { name: 'sub_category', value: 'Connectivity' },
            { name: 'item_category', value: '' }
          ]
        }]

        scenario = create_scn_automation_rule(
          account_id: @account.id,
          accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
          action_data: action_data
        )

        params = Object.new.extend(BusinessRules::Helper::TicketParamsHelper).convert_scenario_actions_to_param(scenario, @ticket)

        expect(params['sub_category']).to eq('Connectivity')
        expect(params).to have_key('item_category')
        expect(params['item_category']).to be_nil
      end

      it '#handles nested_rules entry with missing :value key (nil)' do
        l1_field_name = @custom_nested_field.ticket_field.name
        l2_field_name = @custom_nested_field.name

        allow(@ticket_with_nested_field).to receive(:respond_to?).with(l1_field_name).and_return(true)
        allow(@ticket_with_nested_field).to receive(:respond_to?).and_call_original

        action_data = [{
          name: 'set_nested_fields',
          category_name: l1_field_name,
          value: 'USA',
          nested_rules: [
            { name: l2_field_name }
          ]
        }]

        scenario = create_scn_automation_rule(
          account_id: @account.id,
          accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
          action_data: action_data
        )

        params = Object.new.extend(BusinessRules::Helper::TicketParamsHelper).convert_scenario_actions_to_param(scenario, @ticket_with_nested_field)

        expect(params[:custom_field]).to have_key(l2_field_name)
        expect(params[:custom_field][l2_field_name]).to be_nil
      end
    end

    describe 'when customer sends L2/L3 empty or blank (key present with value nil so BR runs)' do
      it '#adds L2 to params with value nil when scenario sends L2 empty (custom nested); L1 and L3 unchanged' do
        l1_field_name = @custom_nested_field.ticket_field.name
        l2_field_name = @custom_nested_field.name
        l3_field = @custom_nested_field.ticket_field.nested_ticket_fields.find_by(level: 3)
        l3_field_name = l3_field&.name

        allow(@ticket_with_nested_field).to receive(:respond_to?).with(l1_field_name).and_return(true)
        allow(@ticket_with_nested_field).to receive(:respond_to?).and_call_original

        action_data = [{
          name: 'set_nested_fields',
          category_name: l1_field_name,
          value: 'USA',
          nested_rules: [
            { name: l2_field_name, value: '' },
            l3_field_name ? { name: l3_field_name, value: 'San Francisco' } : nil
          ].compact
        }]

        scenario = create_scn_automation_rule(
          account_id: @account.id,
          accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
          action_data: action_data
        )

        params = Object.new.extend(BusinessRules::Helper::TicketParamsHelper).convert_scenario_actions_to_param(scenario, @ticket_with_nested_field)

        expect(params[:custom_field][l1_field_name]).to eq('USA')
        expect(params[:custom_field]).to have_key(l2_field_name)
        expect(params[:custom_field][l2_field_name]).to be_nil
        expect(params[:custom_field][l3_field_name]).to eq('San Francisco') if l3_field_name
      end

      it '#adds sub_category to params with value nil when scenario sends it empty (default category)' do
        allow(@ticket).to receive(:respond_to?).with('category').and_return(true)
        allow(@ticket).to receive(:respond_to?).and_call_original

        action_data = [{
          name: 'set_nested_fields',
          category_name: 'category',
          value: 'Network',
          nested_rules: [
            { name: 'sub_category', value: '' },
            { name: 'item_category', value: 'Router' }
          ]
        }]

        scenario = create_scn_automation_rule(
          account_id: @account.id,
          accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
          action_data: action_data
        )

        params = Object.new.extend(BusinessRules::Helper::TicketParamsHelper).convert_scenario_actions_to_param(scenario, @ticket)

        expect(params['category']).to eq('Network')
        expect(params).to have_key('sub_category')
        expect(params['sub_category']).to be_nil
        expect(params['item_category']).to eq('Router')
      end

      it '#adds L2 to params with value nil when scenario sends L2 value nil (treated as blank)' do
        l1_field_name = @custom_nested_field.ticket_field.name
        l2_field_name = @custom_nested_field.name

        allow(@ticket_with_nested_field).to receive(:respond_to?).with(l1_field_name).and_return(true)
        allow(@ticket_with_nested_field).to receive(:respond_to?).and_call_original

        action_data = [{
          name: 'set_nested_fields',
          category_name: l1_field_name,
          value: 'USA',
          nested_rules: [
            { name: l2_field_name, value: nil }
          ]
        }]

        scenario = create_scn_automation_rule(
          account_id: @account.id,
          accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
          action_data: action_data
        )

        params = Object.new.extend(BusinessRules::Helper::TicketParamsHelper).convert_scenario_actions_to_param(scenario, @ticket_with_nested_field)

        expect(params[:custom_field][l1_field_name]).to eq('USA')
        expect(params[:custom_field]).to have_key(l2_field_name)
        expect(params[:custom_field][l2_field_name]).to be_nil
      end
    end
  end
end
