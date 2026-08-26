# frozen_string_literal: true

# Provide minimal parents to satisfy inheritance without requiring other files
module Shared
  module Services
    module ConditionFilters
      class Base; end
      class UserModules < Base; end
    end
  end
end

require "#{ROOT}/lib/users/services/condition_filters/current_user"

RSpec.describe Users::Services::ConditionFilters::CurrentUser, type: :unit do
  subject(:service) { described_class.allocate }

  before do
    # Stub I18n in case any labels get built by parent classes
    stub_const('I18n', Module.new) unless defined?(I18n)
    allow(I18n).to receive(:t) { |k| "t:#{k}" }
  end

  describe '#conditions_data' do
    it 'loads conditions and returns @module_data' do
      expect(service).to receive(:load_conditions) do
        service.instance_variable_set(:@module_data, { data: :ok })
      end
      expect(service.conditions_data).to eq({ data: :ok })
    end
  end

  describe '#module_name' do
    it 'returns :current_user' do
      expect(service.send(:module_name)).to eq(:current_user)
    end
  end

  describe '#fields_in_module' do
    it 'returns result from user_fields' do
      allow(service).to receive(:user_fields).and_return([:f1, :f2])
      expect(service.send(:fields_in_module)).to eq([:f1, :f2])
    end
  end

  describe '#user_fields' do
    it 'returns privileged user fields excluding whitelisted fields' do
      # Build field doubles with name attribute
      fld1 = double('Field', name: 'email')
      fld2 = double('Field', name: 'location')
      fld3 = double('Field', name: 'phone')

      # Stub Users::Services::PublicInterface
      users_pub = instance_double('Users::Services::PublicInterface')
      users_pub_class = class_double('Users::Services::PublicInterface').as_stubbed_const
      allow(users_pub_class).to receive(:new).and_return(users_pub)
      allow(users_pub).to receive(:contact_fields_for_privileged_user).and_return([fld1, fld2, fld3])

      # Stub whitelist constant
      whitelist_mod = Module.new
      stub_const('Users::Services::ConditionFilters::FieldsData::Constants', whitelist_mod)
      allow(whitelist_mod).to receive(:const_get).with(:USER_WHITELISTED_FIELDS).and_return(['email'])
      # Direct constant is referenced as Constants::USER_WHITELISTED_FIELDS, so also define it
      whitelist_mod.const_set(:USER_WHITELISTED_FIELDS, ['email']) unless whitelist_mod.const_defined?(:USER_WHITELISTED_FIELDS)

      expect(service.send(:user_fields)).to eq([fld2, fld3])
    end
  end

  describe '#meta_fields_present?' do
    it 'returns true' do
      expect(service.send(:meta_fields_present?)).to eq(true)
    end
  end

  describe '#meta_fields_detailed_info' do
    it 'pushes meta fields that are present in the hash' do
      allow(service).to receive(:user_association_fields_hash).and_return({
        role_ids: -> { { name: 'role_ids' } },
        group_ids: -> { { name: 'group_ids' } }
      })
      allow(service).to receive(:meta_fields_list).and_return(%w[role_ids unknown group_ids])
      allow(service).to receive(:workspace_meta_info)

      expect(service).to receive(:push_field_info_to_choices).with({ name: 'role_ids' })
      expect(service).to receive(:push_field_info_to_choices).with({ name: 'group_ids' })

      service.send(:meta_fields_detailed_info)
    end
  end

  describe '#meta_fields_list' do
    it 'fetches list from WorkspaceStrategies::Helpers::UserField' do
      helper = Module.new
      stub_const('WorkspaceStrategies::Helpers::UserField', helper)
      expect(helper).to receive(:fetch).with(:filter_component_meta_fields).and_return(['x'])
      expect(service.send(:meta_fields_list)).to eq(['x'])
    end
  end
end
