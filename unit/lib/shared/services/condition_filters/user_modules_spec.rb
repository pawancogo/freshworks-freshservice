# frozen_string_literal: true

require "#{ROOT}/lib/shared/services/condition_filters/user_modules"

RSpec.describe Shared::Services::ConditionFilters::UserModules, type: :unit do
  subject(:service) { described_class.allocate }

  before do
    stub_const('I18n', Module.new) unless defined?(I18n)
    allow(I18n).to receive(:t) { |k| "t:#{k}" }

    stub_const('Account', Module.new) unless defined?(Account)
    allow(Account).to receive(:current).and_return(double('AccountCurrent', features_included?: false))

    # Stub Roles and Groups public interfaces
    roles_interface = instance_double('Roles::Services::PublicInterface')
    groups_interface = instance_double('Groups::Services::PublicInterface')

    roles_public_interface_class = class_double('Roles::Services::PublicInterface').as_stubbed_const
    groups_public_interface_class = class_double('Groups::Services::PublicInterface').as_stubbed_const

    allow(roles_public_interface_class).to receive(:new).and_return(roles_interface)
    allow(groups_public_interface_class).to receive(:new).and_return(groups_interface)

    allow(roles_interface).to receive(:admin_and_data_roles_name_by_id).and_return({ 1 => 'Admin', 2 => 'Analyst' })
    allow(groups_interface).to receive(:agent_groups_name_by_id).and_return({ 11 => 'AG1' })
    allow(groups_interface).to receive(:requester_groups_name_by_id).and_return({ 21 => 'RG1' })
  end

  describe '#roles_choices' do
    it 'returns roles mapping from Roles::Services::PublicInterface' do
      expect(service.send(:roles_choices)).to eq({ 1 => 'Admin', 2 => 'Analyst' })
    end
  end

  describe '#agent_group_choices' do
    it 'returns agent group mapping from Groups::Services::PublicInterface' do
      expect(service.send(:agent_group_choices)).to eq({ 11 => 'AG1' })
    end
  end

  describe '#requester_group_choices' do
    it 'returns requester group mapping from Groups::Services::PublicInterface' do
      expect(service.send(:requester_group_choices)).to eq({ 21 => 'RG1' })
    end
  end

  describe '#user_association_fields_hash' do
    it 'builds lambdas for each user association field with correct attributes and choices' do
      hash = service.send(:user_association_fields_hash)

      # role_ids
      expect(hash[:role_ids].call).to eq({
        name: 'role_ids',
        label: 't:agent.roles',
        field_type: 'multiselect_choicelist',
        dom_type: 'dropdown_blank',
        choices: { 1 => 'Admin', 2 => 'Analyst' }
      })

      # group_ids
      expect(hash[:group_ids].call).to eq({
        name: 'group_ids',
        label: 't:admin.groups',
        field_type: 'multiselect_choicelist',
        dom_type: 'dropdown_blank',
        choices: { 11 => 'AG1' }
      })

      # requester_group_ids
      expect(hash[:requester_group_ids].call).to eq({
        name: 'requester_group_ids',
        label: 't:admin.groups',
        field_type: 'multiselect_choicelist',
        dom_type: 'dropdown_blank',
        choices: { 21 => 'RG1' }
      })

      # department_ids when msp_plugin disabled
      expect(hash[:department_ids].call).to eq({
        name: 'department_ids',
        label: 't:user.department',
        field_type: 'multiselect_choicelist',
        dom_type: 'dropdown_blank',
        choices: {}
      })

      # reporting_manager_id
      expect(hash[:reporting_manager_id].call).to eq({
        name: 'reporting_manager_id',
        label: 't:user.reporting_manager',
        field_type: 'choicelist',
        dom_type: 'dropdown_blank',
        choices: {}
      })
    end

    it 'uses department_msp label when msp_plugin is enabled' do
      allow(Account).to receive(:current).and_return(double('AccountCurrent', features_included?: true))
      label = service.send(:user_association_fields_hash)[:department_ids].call[:label]
      expect(label).to eq('t:user.department_msp')
    end
  end
end
