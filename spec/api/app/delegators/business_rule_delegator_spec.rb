# frozen_string_literal: true

require 'rails_helper'

describe BusinessRuleDelegator do
  include BusinessRuleHelper

  let(:account) { @account }
  let(:global_workspace) { Workspace.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE) }
  let(:module_type) { 'incident' }

  before do
    allow(Account).to receive(:current).and_return(@account)
  end

  context 'when Workspace.current is global' do
    it 'validates uniqueness within the local workspace with same module type' do
      local_workspace = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      local_workspace.make_current
      local_workspace.save!
      rule = create_business_rule(name: 'Rule3', workspace_id: local_workspace&.display_id)
      delegator = described_class.new(rule)
      delegator.valid?
      expect(delegator.errors[:base]).to be_empty
      global_workspace.make_current
      rule_two = create_business_rule(name: 'Rule3', workspace_id: global_workspace&.display_id)
      delegator = described_class.new(rule_two)
      delegator.valid?
      expect(delegator.errors[:base]).to include(I18n.t('js_translations.employee_onboarding.errors.name_already_exists', field_name: 'Rule3'))
    end

    it 'does not validate uniqueness within the local workspace with different module type' do
      local_workspace = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      local_workspace.make_current
      local_workspace.save!
      rule = create_business_rule(name: 'Rule3', workspace_id: local_workspace&.display_id, module_type: BusinessRules::Constants::MODULE_TYPE[:service_request])
      delegator = described_class.new(rule)
      delegator.valid?
      expect(delegator.errors[:base]).to be_empty
      global_workspace.make_current
      rule_two = create_business_rule(name: 'Rule3', workspace_id: local_workspace&.display_id)
      delegator = described_class.new(rule_two)
      delegator.valid?
      expect(delegator.errors[:base]).to be_empty
    end

    it 'does not validate uniqueness when the local workspace is archived with same module type' do
      local_workspace = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      local_workspace.make_current
      local_workspace.save!
      rule = create_business_rule(name: 'Rule3', workspace_id: local_workspace&.display_id)
      delegator = described_class.new(rule)
      delegator.valid?
      expect(delegator.errors[:base]).to be_empty
      local_workspace&.update(state: Workspace::WORKSPACE_STATE[:archived])
      global_workspace.make_current
      rule_two = create_business_rule(name: 'Rule3', workspace_id: global_workspace&.display_id)
      delegator = described_class.new(rule_two)
      delegator.valid?
      expect(delegator.errors[:base]).to be_empty
    end
  end

  context 'when Workspace.current is local' do
    it 'validates uniqueness in global workspace with same module type' do
      rule = create_business_rule(name: 'Rule3', workspace_id: global_workspace&.display_id)
      delegator = described_class.new(rule)
      delegator.valid?
      expect(delegator.errors[:base]).to be_empty
      local_workspace = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      local_workspace.make_current
      local_workspace.save!
      rule_two = create_business_rule(name: 'Rule3', workspace_id: local_workspace&.display_id)
      delegator = described_class.new(rule_two)
      delegator.valid?
      expect(delegator.errors[:base]).to include(I18n.t('js_translations.employee_onboarding.errors.name_already_exists', field_name: 'Rule3'))
    end

    it 'does not validate uniqueness within the local workspace with different module type' do
      local_workspace = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      local_workspace.make_current
      local_workspace.save!
      rule = create_business_rule(name: 'Rule3', workspace_id: local_workspace&.display_id)
      delegator = described_class.new(rule)
      delegator.valid?
      expect(delegator.errors[:base]).to be_empty
      rule_two = create_business_rule(name: 'Rule3', workspace_id: local_workspace&.display_id, module_type: BusinessRules::Constants::MODULE_TYPE[:service_request])
      delegator = described_class.new(rule_two)
      delegator.valid?
      expect(delegator.errors[:base]).to be_empty
    end
  end

  context 'when Workspace.current is nil' do
    it 'validates uniqueness across all non-archived workspaces' do
      local_workspace = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      local_workspace.make_current
      local_workspace.save!
      allow(Workspace).to receive(:current).and_return(nil)
      rule = create_business_rule(name: 'Rule3', workspace_id: local_workspace&.display_id)
      delegator = described_class.new(rule)
      delegator.valid?
      expect(delegator.errors[:base]).to be_empty
    end
  end

  context 'when global_workspace is nil' do
    it 'validates uniqueness only with current workspace if global_workspace is nil' do
      local_workspace = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      local_workspace.make_current
      local_workspace.save!
      workspaces_from_cache = double('workspaces_from_cache')
      allow(Account.current).to receive(:workspaces_from_cache).and_return(workspaces_from_cache)
      allow(workspaces_from_cache).to receive(:find_by).with(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).and_return(nil)
      rule = create_business_rule(name: 'Rule3', workspace_id: local_workspace.display_id)
      delegator = described_class.new(rule)
      delegator.valid?
      expect(delegator.errors[:base]).to be_empty
    end
  end
end
