# frozen_string_literal: true
require 'spec_helper'

describe BusinessRules::TicketDropdownHandler do
  include TicketHelper
  include WorkspaceHelper

  let(:dd_handler) { BusinessRules::TicketDropdownHandler.new(@ticket) }

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @multiselect = create_multiselect_dropdown_field
    @dropdown = create_dropdown_field
    @field_choices1 = @multiselect.picklist_values.pluck(:display_id)
    @field_choices_value = @multiselect.picklist_values.pluck(:value)
    @lookup = create_ticket_lookup_field
    @multi_lookup_field = create_multi_lookup_field
    @ticket = create_ticket(status: 3, group_id: @account.groups.first.id, custom_field: {"#{@multiselect.name}" => @field_choices1[1, 2].join(','), "#{@lookup.name}" => @agent.id,  "#{@multi_lookup_field.name}" => [@agent.id].join(',')})
    category_value = @account.category_picklist_values.first
    @ticket.category = category_value.value
    @ticket.sub_category = category_value.sub_picklist_values.first.value
    @ticket.item_category = category_value.sub_picklist_values.first.sub_picklist_values.first.value
    @ticket.save
  end

  context 'TicketDropdownHandler - Normal dropdown' do
    it '#dd_field_type should give the correct dropdown field type' do
      result = dd_handler.dd_field_type('priority')

      expect(result).to eq(BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:dropdown])
    end

    it '#configured_dd_value? should return true if value configured' do
      result = dd_handler.configured_dd_value?(2, [2, 3], BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:dropdown], :populate)

      expect(result).to eq(true)
    end

    it '#reconcile_choices should return the merged list of choices' do
      result = dd_handler.reconcile_choices(BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:dropdown], [1, 2], [3, 4])

      expect(([1, 2, 3, 4] - result).blank?).to eq(true)
    end

    it '#dd_value should return value of the dropdown field' do
      result = dd_handler.dd_value('status', BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:dropdown], @ticket)

      expect(result).to eq(3)
    end
  end

  context 'TicketDropdownHandler - Lookup dropdown' do
    it '#dd_field_type should give the correct dropdown field type' do
      result = dd_handler.dd_field_type(@lookup.name)
      expect(result).to eq(BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:lookup])
    end

    it '#configured_dd_value? should return true if value configured' do
      result = dd_handler.configured_dd_value?(2, [2, 3], BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:lookup], :populate)
      expect(result).to eq(true)
    end

    it '#reconcile_choices should return the merged list of choices' do
      result = dd_handler.reconcile_choices(BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:lookup], [1, 2], [3, 4])
      expect(([1, 2, 3, 4] - result).blank?).to eq(true)
    end

    it '#dd_value should return value of the lookup field' do
      create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      Workspace.current.ticket_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
      Workspace.current.clear_ticket_fields_from_cache
      result = dd_handler.dd_value(@lookup.name, BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:lookup], @ticket)
      expect(result).to eq(@agent.id)
    end
  end

  context 'TicketDropdownHandler - multidropdown dropdown' do
    it '#dd_field_type should give the correct dropdown field type' do
      result = dd_handler.dd_field_type(@multiselect.name)
      expect(result).to eq(BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:multiselect_dropdown])
    end

    it '#configured_dd_value? should return true if value configured' do
      result = dd_handler.configured_dd_value?(@field_choices1[1, 2], @field_choices1[0, 3], BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:multiselect_dropdown], :populate)
      expect(result).to eq(true)
    end

    it '#reconcile_choices should return the merged list of choices' do
      result = dd_handler.reconcile_choices(BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:multiselect_dropdown], @field_choices1[0, 1], @field_choices1)
      expect((@field_choices1 - result).blank?).to eq(true)
    end

    it '#dd_value should return value of the multidropdown field' do
      result = dd_handler.dd_value(@multiselect.name, BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:multiselect_dropdown], @ticket)
      expect(result).to match_array(@field_choices1[1, 2])
    end
  end

  context 'TicketDropdownHandler - multi-lookup dropdown' do
    it '#dd_field_type should give the correct dropdown field type' do
      result = dd_handler.dd_field_type(@multi_lookup_field.name)
      expect(result).to eq(BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:multiselect_lookup])
    end

    it '#configured_dd_value? should return true if value configured' do
      result = dd_handler.configured_dd_value?([1, 2], [3, 4], BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:multiselect_lookup], :populate)
      expect(result).to eq(false)
    end

    it '#configured_dd_value? should return true if value configured' do
      result = dd_handler.configured_dd_value?([1, 2], [1, 4], BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:multiselect_lookup], :remove)
      expect(result).to eq(true)
    end

    it '#reconcile_choices should return the merged list of choices' do
      result = dd_handler.reconcile_choices(BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:multiselect_lookup], [1, 2], [3, 4])
      expect(([1, 2, 3, 4] - result).blank?).to eq(true)
    end

    it '#dd_value should return value of the multidropdown field' do
      create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      Workspace.current.ticket_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
      Workspace.current.clear_ticket_fields_from_cache
      result = dd_handler.dd_value(@multi_lookup_field.name, BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:multiselect_lookup], @ticket)
      expect(result).to eq([@agent.id])
    end
  end

  context 'TicketDropdownHandler - Nested dropdown' do
    it '#dd_field_type should give the correct dropdown field type' do
      result = dd_handler.dd_field_type('category')

      expect(result).to eq(BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:nested_dropdown])
    end

    it '#configured_dd_value? should return true if value configured' do
      actual_value = {1 => 1, 2 => 2}
      configured_options = [{'display_id' => 1, 'nested_options' => [{'display_id' => 2, 'nested_options' => []}]}]

      result = dd_handler.configured_dd_value?(actual_value, configured_options, BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:nested_dropdown], :populate)

      expect(result).to eq(true)
    end

    it '#reconcile_choices should return the merged list of choices' do
      list = [{'display_id' => 1, 'nested_options' => [{'display_id' => 2, 'nested_options' => []}]}]
      other_list = [{'display_id' => 1, 'nested_options' => []}, {'display_id' => 3, 'nested_options' => []}]

      result = dd_handler.reconcile_choices(BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:nested_dropdown], list, other_list)

      new_l1_choice = result&.detect { |c| c['display_id'].eql?(3) }

      l1_for_new_l2 = result&.detect { |c| c['display_id'].eql?(1) }
      new_l2_choice = l1_for_new_l2&.dig('nested_options')&.detect { |c| c['display_id'].eql?(2) }

      expect(new_l1_choice.present?).to eq(true)
      expect(new_l2_choice.present?).to eq(true)
    end

    it '#dd_value should return value of the dropdown field' do
      choices = @account.shared_picklist_value_from_cache

      # form the expected value
      lvl = 1
      expected_value = {}
      [@ticket.category, @ticket.sub_category, @ticket.item_category].each do |lc|
        c_option = choices.detect { |i| i[:value].eql?(lc) }
        expected_value[lvl] = c_option[:display_id]

        choices = c_option[:nested_options]
        lvl += 1
      end

      result = dd_handler.dd_value('category', BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:nested_dropdown], @ticket)

      expected_value.each do |k, v|
        expect(result[k]).to eq(v)
      end
    end
  end
end
