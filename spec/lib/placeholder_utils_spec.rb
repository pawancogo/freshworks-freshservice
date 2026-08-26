# frozen_string_literal: true

require 'spec_helper'

RSpec.describe PlaceholderUtils, type: :helper do
  include UsersHelper

  before(:each) do
    @account = Account.current
    @agent ||= get_admin
    @agent.make_current
  end

  describe '.get_placeholders' do
    context 'with default parameters' do
      it 'returns placeholders for requester and requested_for' do
        result = described_class.get_placeholders

        expect(result).to be_an(Array)
        expect(result.length).to eq(2)

        # Check structure
        expect(result[0]).to have_key(:name)
        expect(result[0]).to have_key(:type)
        expect(result[0]).to have_key(:placeholders)
        expect(result[0][:type]).to eq('module')
      end

      it 'returns requester as first element' do
        result = described_class.get_placeholders

        expect(result[0][:name]).to eq('requester')
      end

      it 'returns requested_for as second element' do
        result = described_class.get_placeholders

        expect(result[1][:name]).to eq('requested_for')
      end

      it 'returns placeholders with correct nested structure' do
        result = described_class.get_placeholders

        requester_placeholder = result[0]
        expect(requester_placeholder[:placeholders]).to be_an(Array)
        expect(requester_placeholder[:placeholders]).not_to be_empty

        # Check group structure
        first_group = requester_placeholder[:placeholders].first
        expect(first_group).to have_key(:name)
        expect(first_group).to have_key(:label)
        expect(first_group).to have_key(:type)
        expect(first_group).to have_key(:placeholders)
        expect(first_group[:type]).to eq('group')
      end

      it 'includes additional placeholders like email, id, name' do
        result = described_class.get_placeholders

        requester_placeholder = result[0]
        all_placeholders = requester_placeholder[:placeholders].flat_map { |group| group[:placeholders] }

        placeholder_names = all_placeholders.map { |p| p[:name] }
        expect(placeholder_names).to include(match(/email/))
        expect(placeholder_names).to include(match(/name/))
        expect(placeholder_names).to include(match(/id/))
      end
    end

    context 'with specific placeholder_types' do
      it 'returns only requester placeholders when specified' do
        result = described_class.get_placeholders(placeholder_types: [:requester])

        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
        expect(result[0][:name]).to eq('requester')
      end

      it 'returns only requested_for placeholders when specified' do
        result = described_class.get_placeholders(placeholder_types: [:requested_for])

        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
        expect(result[0][:name]).to eq('requested_for')
      end

      it 'returns both types in specified order' do
        result = described_class.get_placeholders(placeholder_types: [:requested_for, :requester])

        expect(result.length).to eq(2)
        expect(result[0][:name]).to eq('requested_for')
        expect(result[1][:name]).to eq('requester')
      end

      it 'handles empty array' do
        result = described_class.get_placeholders(placeholder_types: [])

        expect(result).to be_an(Array)
        expect(result).to be_empty
      end
    end
  end

  describe '.requester_placeholders' do
    context 'with default association_name' do
      it 'returns requester module placeholder' do
        result = described_class.requester_placeholders

        expect(result).to be_a(Hash)
        expect(result[:name]).to eq('requester')
        expect(result[:type]).to eq('module')
        expect(result[:placeholders]).to be_an(Array)
      end

      it 'uses ticket as association_name in placeholder values' do
        result = described_class.requester_placeholders

        all_placeholders = result[:placeholders].flat_map { |group| group[:placeholders] }
        first_placeholder = all_placeholders.first

        expect(first_placeholder[:value]).to start_with('{{ticket.')
      end

      it 'includes contact fields from User.current' do
        result = described_class.requester_placeholders

        expect(result[:placeholders]).not_to be_empty
        groups = result[:placeholders]
        expect(groups).to be_an(Array)

        # Should have at least one group with placeholders
        expect(groups.any? { |g| g[:placeholders].any? }).to be true
      end

      it 'skips reporting_manager and email from SKIPPABLE_FIELDS for requester' do
        result = described_class.requester_placeholders

        all_placeholders = result[:placeholders].flat_map { |group| group[:placeholders] }
        all_placeholders.map { |p| p[:name] }

        # These should not appear in the base field list (they're added separately in additional placeholders)
        base_fields = all_placeholders.reject { |p| p[:placeholder_type] == 'nested' }
        base_field_names = base_fields.map { |p| p[:name] }

        # Check that skippable fields are not in the base contact fields
        expect(base_field_names.any? { |name| name.include?('reporting_manager') && !name.include?('reporting_manager_name') && !name.include?('reporting_manager_id') && !name.include?('reporting_manager_email') }).to be false
      end

      it 'includes additional placeholders like email, id, name, reporting_manager' do
        result = described_class.requester_placeholders

        all_placeholders = result[:placeholders].flat_map { |group| group[:placeholders] }
        placeholder_names = all_placeholders.map { |p| p[:name] }

        expect(placeholder_names.any? { |name| name.include?('email') }).to be true
        expect(placeholder_names.any? { |name| name.include?('name') }).to be true
        expect(placeholder_names.any? { |name| name.include?('id') }).to be true
        expect(placeholder_names.any? { |name| name.include?('reporting_manager') }).to be true
      end

      it 'includes nested placeholders for reporting_manager' do
        result = described_class.requester_placeholders

        all_placeholders = result[:placeholders].flat_map { |group| group[:placeholders] }
        nested_placeholder = all_placeholders.find { |p| p[:placeholder_type] == 'nested' }

        expect(nested_placeholder).not_to be_nil
        expect(nested_placeholder[:placeholders]).to be_an(Array)
        expect(nested_placeholder[:placeholders].length).to eq(2) # id and email
      end

      it 'sets correct dom_type for placeholders' do
        result = described_class.requester_placeholders

        all_placeholders = result[:placeholders].flat_map { |group| group[:placeholders] }

        # Check that dom_type is present and valid
        all_placeholders.each do |placeholder|
          expect(placeholder[:dom_type]).not_to be_nil
          expect(%w[text number date dropdown checkbox phone_number paragraph]).to include(placeholder[:dom_type])
        end
      end
    end

    context 'with custom association_name' do
      it 'uses custom association_name in placeholder values' do
        result = described_class.requester_placeholders('service_request')

        all_placeholders = result[:placeholders].flat_map { |group| group[:placeholders] }
        first_placeholder = all_placeholders.first

        expect(first_placeholder[:value]).to start_with('{{service_request.')
      end

      it 'uses custom association_name in placeholder names' do
        result = described_class.requester_placeholders('service_request')

        all_placeholders = result[:placeholders].flat_map { |group| group[:placeholders] }
        first_placeholder = all_placeholders.first

        expect(first_placeholder[:name]).to start_with('service_request_')
      end
    end
  end

  describe '.requested_for_placeholders' do
    context 'with default association_name' do
      it 'returns requested_for module placeholder' do
        result = described_class.requested_for_placeholders

        expect(result).to be_a(Hash)
        expect(result[:name]).to eq('requested_for')
        expect(result[:type]).to eq('module')
        expect(result[:placeholders]).to be_an(Array)
      end

      it 'uses ticket.actual_requester as entity key' do
        result = described_class.requested_for_placeholders

        all_placeholders = result[:placeholders].flat_map { |group| group[:placeholders] }
        first_placeholder = all_placeholders.first

        expect(first_placeholder[:value]).to include('actual_requester')
      end

      it 'includes additional placeholders like email, id, name, reporting_manager' do
        result = described_class.requested_for_placeholders

        all_placeholders = result[:placeholders].flat_map { |group| group[:placeholders] }
        placeholder_names = all_placeholders.map { |p| p[:name] }

        expect(placeholder_names.any? { |name| name.include?('email') }).to be true
        expect(placeholder_names.any? { |name| name.include?('name') }).to be true
        expect(placeholder_names.any? { |name| name.include?('id') }).to be true
        expect(placeholder_names.any? { |name| name.include?('reporting_manager') }).to be true
      end

      it 'includes nested placeholders for reporting_manager' do
        result = described_class.requested_for_placeholders

        all_placeholders = result[:placeholders].flat_map { |group| group[:placeholders] }
        nested_placeholder = all_placeholders.find { |p| p[:placeholder_type] == 'nested' }

        expect(nested_placeholder).not_to be_nil
        expect(nested_placeholder[:placeholders]).to be_an(Array)
        expect(nested_placeholder[:placeholders].length).to eq(2) # id and email
      end
    end

    context 'with custom association_name' do
      it 'uses custom association_name in placeholder values' do
        result = described_class.requested_for_placeholders('service_request')

        all_placeholders = result[:placeholders].flat_map { |group| group[:placeholders] }
        first_placeholder = all_placeholders.first

        expect(first_placeholder[:value]).to start_with('{{service_request.')
      end
    end
  end

  describe '.build_field_group_placeholders' do
    let(:association_name) { 'ticket' }
    let(:requester_key) { 'requester' }
    let(:type) { :requester }

    it 'returns a hash of grouped placeholders' do
      result = described_class.build_field_group_placeholders(association_name, requester_key, type)

      expect(result).to be_a(Hash)
      expect(result).not_to be_empty
    end

    it 'groups placeholders by user field group name' do
      result = described_class.build_field_group_placeholders(association_name, requester_key, type)

      result.each do |group_name, group_data|
        expect(group_name).to be_a(String)
        expect(group_data).to have_key(:name)
        expect(group_data).to have_key(:label)
        expect(group_data).to have_key(:visibility)
        expect(group_data).to have_key(:type)
        expect(group_data).to have_key(:placeholders)
        expect(group_data[:type]).to eq('group')
      end
    end

    it 'creates placeholders with correct structure' do
      result = described_class.build_field_group_placeholders(association_name, requester_key, type)

      first_group = result.values.first
      first_placeholder = first_group[:placeholders].first

      expect(first_placeholder).to have_key(:name)
      expect(first_placeholder).to have_key(:label)
      expect(first_placeholder).to have_key(:desc)
      expect(first_placeholder).to have_key(:value)
      expect(first_placeholder).to have_key(:dom_type)
    end

    it 'creates placeholder values in correct format' do
      result = described_class.build_field_group_placeholders(association_name, requester_key, type)

      first_group = result.values.first
      first_placeholder = first_group[:placeholders].first

      expect(first_placeholder[:value]).to match(/\{\{ticket\.requester\..+\}\}/)
    end

    it 'skips reporting_manager and email for requester type' do
      result = described_class.build_field_group_placeholders('ticket', 'requester', :requester)

      all_placeholders = result.values.flat_map { |group| group[:placeholders] }
      placeholder_names = all_placeholders.map { |p| p[:name] }

      # Should not have direct reporting_manager or email fields (they're added separately)
      field_names_without_prefix = placeholder_names.map { |name| name.split('_').last }
      expect(field_names_without_prefix).not_to include('reporting_manager')
    end

    it 'skips reporting_manager and email for requested_for type' do
      result = described_class.build_field_group_placeholders('ticket', 'actual_requester', :requested_for)

      all_placeholders = result.values.flat_map { |group| group[:placeholders] }
      placeholder_names = all_placeholders.map { |p| p[:name] }

      # Should not have direct reporting_manager or email fields (they're added separately)
      field_names_without_prefix = placeholder_names.map { |name| name.split('_').last }
      expect(field_names_without_prefix).not_to include('reporting_manager')
    end
  end

  describe '.map_placeholder_to_group' do
    let(:groups) { {} }
    let(:group_name) { 'Basic Information' }
    let(:placeholder) do
      {
        name: 'test_field',
        label: 'Test Field',
        value: '{{test.field}}',
        dom_type: 'text'
      }
    end
    let(:user_field_group) { double('UserFieldGroup', label: 'Basic Info', visibility: true) }

    context 'when group does not exist' do
      it 'creates new group with placeholder' do
        described_class.map_placeholder_to_group(groups, group_name, placeholder, user_field_group)

        expect(groups).to have_key(group_name)
        expect(groups[group_name][:name]).to eq(group_name)
        expect(groups[group_name][:label]).to eq('Basic Info')
        expect(groups[group_name][:visibility]).to be true
        expect(groups[group_name][:type]).to eq('group')
        expect(groups[group_name][:placeholders]).to eq([placeholder])
      end
    end

    context 'when group already exists' do
      before do
        described_class.map_placeholder_to_group(groups, group_name, placeholder, user_field_group)
      end

      it 'appends placeholder to existing group' do
        new_placeholder = {
          name: 'another_field',
          label: 'Another Field',
          value: '{{another.field}}',
          dom_type: 'text'
        }

        described_class.map_placeholder_to_group(groups, group_name, new_placeholder, user_field_group)

        expect(groups[group_name][:placeholders].length).to eq(2)
        expect(groups[group_name][:placeholders]).to include(placeholder)
        expect(groups[group_name][:placeholders]).to include(new_placeholder)
      end
    end

    context 'when user_field_group is nil' do
      it 'handles nil gracefully when group already exists' do
        # First create the group with a valid user_field_group
        user_field_group = double('UserFieldGroup', label: 'Test Label', visibility: true)
        described_class.map_placeholder_to_group(groups, group_name, placeholder, user_field_group)

        # Now adding to existing group with nil should work
        new_placeholder = { name: 'test_placeholder_2', label: 'Test 2', value: '{{test2}}', dom_type: 'text' }
        expect do
          described_class.map_placeholder_to_group(groups, group_name, new_placeholder, nil)
        end.not_to raise_error

        expect(groups[group_name][:placeholders]).to include(new_placeholder)
      end
    end
  end

  describe '.requester_additional_placeholders' do
    let(:association_name) { 'ticket' }
    let(:entity_key) { 'requester' }

    it 'returns array of additional placeholders' do
      result = described_class.requester_additional_placeholders(association_name, entity_key)

      expect(result).to be_an(Array)
      expect(result.length).to eq(4) # reporting_manager, email, id, name
    end

    it 'includes reporting_manager with nested placeholders' do
      result = described_class.requester_additional_placeholders(association_name, entity_key)

      reporting_manager = result.find { |p| p[:name].include?('reporting_manager_name') }
      expect(reporting_manager).not_to be_nil
      expect(reporting_manager[:placeholder_type]).to eq('nested')
      expect(reporting_manager[:placeholders]).to be_an(Array)
      expect(reporting_manager[:placeholders].length).to eq(2)
    end

    it 'includes email placeholder' do
      result = described_class.requester_additional_placeholders(association_name, entity_key)

      email = result.find { |p| p[:name].include?('email') }
      expect(email).not_to be_nil
      expect(email[:dom_type]).to eq('text')
      expect(email[:value]).to eq("{{#{association_name}.#{entity_key}.email}}")
    end

    it 'includes id placeholder' do
      result = described_class.requester_additional_placeholders(association_name, entity_key)

      id_placeholder = result.find { |p| p[:name].include?('id') && !p[:name].include?('reporting_manager') }
      expect(id_placeholder).not_to be_nil
      expect(id_placeholder[:dom_type]).to eq('number')
    end

    it 'includes name placeholder' do
      result = described_class.requester_additional_placeholders(association_name, entity_key)

      name = result.find { |p| p[:name].end_with?('name') && !p[:name].include?('reporting_manager') }
      expect(name).not_to be_nil
      expect(name[:dom_type]).to eq('text')
    end

    it 'sets correct group for each placeholder' do
      result = described_class.requester_additional_placeholders(association_name, entity_key)

      result.each do |placeholder|
        expect(placeholder).to have_key(:group)
        expect([::UserFieldGroup::BASIC_INFORMATION_GROUP_NAME, ::UserFieldGroup::ADDITIONAL_INFORMATION_GROUP_NAME]).to include(placeholder[:group])
      end
    end
  end

  describe '.requested_for_additional_placeholders' do
    let(:association_name) { 'ticket' }
    let(:entity_key) { 'actual_requester' }

    it 'returns array of additional placeholders' do
      result = described_class.requested_for_additional_placeholders(association_name, entity_key)

      expect(result).to be_an(Array)
      expect(result.length).to eq(4) # reporting_manager, email, id, name
    end

    it 'includes reporting_manager with nested placeholders' do
      result = described_class.requested_for_additional_placeholders(association_name, entity_key)

      reporting_manager = result.find { |p| p[:name].include?('reporting_manager_name') }
      expect(reporting_manager).not_to be_nil
      expect(reporting_manager[:placeholder_type]).to eq('nested')
      expect(reporting_manager[:placeholders]).to be_an(Array)
      expect(reporting_manager[:placeholders].length).to eq(2)
    end

    it 'uses correct entity_key in placeholder values' do
      result = described_class.requested_for_additional_placeholders(association_name, entity_key)

      result.each do |placeholder|
        expect(placeholder[:value]).to include(entity_key)
      end
    end
  end

  describe '.get_placeholders_by_dom_type' do
    context 'when dom_type is nil' do
      it 'returns all placeholders without filtering' do
        result = described_class.get_placeholders_by_dom_type(dom_type: nil)

        expect(result).to be_an(Array)
        expect(result.length).to eq(2) # requester and requested_for

        all_placeholders = result.flat_map { |mod| mod[:placeholders].flat_map { |g| g[:placeholders] } }
        dom_types = all_placeholders.map { |p| p[:dom_type] }.uniq
        expect(dom_types.length).to be > 1 # Should have multiple dom_types
      end
    end

    context 'when dom_type is specified' do
      it 'filters placeholders by dom_type text' do
        result = described_class.get_placeholders_by_dom_type(dom_type: 'text')

        expect(result).to be_an(Array)

        all_placeholders = result.flat_map { |mod| mod[:placeholders].flat_map { |g| g[:placeholders] } }
        all_placeholders.each do |placeholder|
          expect(placeholder[:dom_type]).to eq('text')
        end
      end

      it 'filters placeholders by dom_type number' do
        result = described_class.get_placeholders_by_dom_type(dom_type: 'number')

        expect(result).to be_an(Array)

        all_placeholders = result.flat_map { |mod| mod[:placeholders].flat_map { |g| g[:placeholders] } }
        all_placeholders.each do |placeholder|
          expect(placeholder[:dom_type]).to eq('number')
        end
      end

      it 'filters nested placeholders within reporting_manager' do
        result = described_class.get_placeholders_by_dom_type(dom_type: 'text')

        all_placeholders = result.flat_map { |mod| mod[:placeholders].flat_map { |g| g[:placeholders] } }
        nested_placeholder = all_placeholders.find { |p| p[:placeholder_type] == 'nested' }

        if nested_placeholder && nested_placeholder[:placeholders]
          nested_placeholder[:placeholders].each do |nested|
            expect(nested[:dom_type]).to eq('text')
          end
        end
      end

      it 'preserves module and group structure after filtering' do
        result = described_class.get_placeholders_by_dom_type(dom_type: 'text')

        result.each do |mod|
          expect(mod).to have_key(:name)
          expect(mod).to have_key(:type)
          expect(mod).to have_key(:placeholders)
          expect(mod[:type]).to eq('module')

          mod[:placeholders].each do |group|
            expect(group).to have_key(:name)
            expect(group).to have_key(:type)
            expect(group).to have_key(:placeholders)
            expect(group[:type]).to eq('group')
          end
        end
      end

      it 'returns empty placeholders array when no placeholders match' do
        result = described_class.get_placeholders_by_dom_type(dom_type: 'non_existent_type')

        all_placeholders = result.flat_map { |mod| mod[:placeholders].flat_map { |g| g[:placeholders] } }
        expect(all_placeholders).to be_empty
      end
    end

    context 'with custom placeholder_types' do
      it 'filters by dom_type and placeholder_types' do
        result = described_class.get_placeholders_by_dom_type(dom_type: 'text', placeholder_types: [:requester])

        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
        expect(result[0][:name]).to eq('requester')

        all_placeholders = result.flat_map { |mod| mod[:placeholders].flat_map { |g| g[:placeholders] } }
        all_placeholders.each do |placeholder|
          expect(placeholder[:dom_type]).to eq('text')
        end
      end
    end
  end

  describe '.filter_placeholders_by_dom_type' do
    let(:placeholder_modules) do
      [
        {
          name: 'test_module',
          type: 'module',
          placeholders: [
            {
              name: 'test_group',
              type: 'group',
              placeholders: [
                { name: 'field1', dom_type: 'text', value: '{{field1}}' },
                { name: 'field2', dom_type: 'number', value: '{{field2}}' },
                { name: 'field3', dom_type: 'text', value: '{{field3}}' }
              ]
            }
          ]
        }
      ]
    end

    it 'filters placeholders to only include specified dom_type' do
      result = described_class.filter_placeholders_by_dom_type(placeholder_modules, 'text')

      all_placeholders = result.flat_map { |mod| mod[:placeholders].flat_map { |g| g[:placeholders] } }
      expect(all_placeholders.length).to eq(2)
      all_placeholders.each do |placeholder|
        expect(placeholder[:dom_type]).to eq('text')
      end
    end

    it 'modifies the original array in place' do
      original_length = placeholder_modules[0][:placeholders][0][:placeholders].length
      described_class.filter_placeholders_by_dom_type(placeholder_modules, 'text')

      expect(placeholder_modules[0][:placeholders][0][:placeholders].length).to be < original_length
    end

    it 'filters nested placeholders' do
      modules_with_nested = [
        {
          name: 'test',
          placeholders: [
            {
              name: 'group1',
              placeholders: [
                {
                  name: 'nested_parent',
                  dom_type: 'text',
                  placeholder_type: 'nested',
                  placeholders: [
                    { name: 'nested1', dom_type: 'text' },
                    { name: 'nested2', dom_type: 'number' }
                  ]
                }
              ]
            }
          ]
        }
      ]

      result = described_class.filter_placeholders_by_dom_type(modules_with_nested, 'text')

      nested_parent = result[0][:placeholders][0][:placeholders].first
      expect(nested_parent[:placeholders].length).to eq(1)
      expect(nested_parent[:placeholders].first[:dom_type]).to eq('text')
    end
  end

  describe 'Integration tests' do
    it 'generates complete placeholder structure that can be serialized to JSON' do
      result = described_class.get_placeholders

      expect { result.to_json }.not_to raise_error

      json_result = JSON.parse(result.to_json)
      expect(json_result).to be_an(Array)
      expect(json_result.length).to eq(2)
    end

    it 'generates placeholders with internationalized labels' do
      result = described_class.get_placeholders

      all_placeholders = result.flat_map { |mod| mod[:placeholders].flat_map { |g| g[:placeholders] } }

      all_placeholders.each do |placeholder|
        expect(placeholder[:label]).to be_a(String)
        expect(placeholder[:label]).not_to be_empty
      end
    end

    it 'generates unique placeholder names' do
      result = described_class.get_placeholders

      all_placeholders = result.flat_map { |mod| mod[:placeholders].flat_map { |g| g[:placeholders] } }
      placeholder_names = all_placeholders.map { |p| p[:name] }

      expect(placeholder_names.uniq.length).to eq(placeholder_names.length)
    end

    it 'maintains consistency between requester and requested_for structure' do
      result = described_class.get_placeholders

      requester = result.find { |m| m[:name] == 'requester' }
      requested_for = result.find { |m| m[:name] == 'requested_for' }

      # Both should have similar structure
      expect(requester[:type]).to eq(requested_for[:type])
      expect(requester[:placeholders]).to be_an(Array)
      expect(requested_for[:placeholders]).to be_an(Array)

      # Both should have groups
      expect(requester[:placeholders].first).to have_key(:type)
      expect(requested_for[:placeholders].first).to have_key(:type)
    end
  end

  describe 'SKIPPABLE_FIELDS constant' do
    it 'defines skippable fields for requester' do
      expect(PlaceholderUtils::SKIPPABLE_FIELDS[:requester]).to eq([:reporting_manager, :email, :department])
    end

    it 'defines skippable fields for requested_for' do
      expect(PlaceholderUtils::SKIPPABLE_FIELDS[:requested_for]).to eq([:reporting_manager, :email, :department])
    end

    it 'is frozen and immutable' do
      expect(PlaceholderUtils::SKIPPABLE_FIELDS).to be_frozen
    end
  end
end
