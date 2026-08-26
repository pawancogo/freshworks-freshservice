# frozen_string_literal: true
require 'spec_helper'

describe FreddyLegacyFeature do
  include RolesHelper

  ROLE_NAME =  Itil::RolesConstants::FREDDY_LEGACY_ROLE_NAME
  USER_ROLE = Helpdesk::Roles::FREDDY_LEGACY_ROLE

  context 'feature create' do
    before(:each) do
      @account.features.freddy_legacy.destroy if @account.features_included?(:freddy_legacy)
      @account.roles.find_by(name: ROLE_NAME)&.destroy!
      @account.clear_account_features_cache
      @account.reload
    end

    it 'Should create copilot roles post feature create' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      expect(@account.roles.where(name:ROLE_NAME)).to be_empty
      @account.features.freddy_legacy.create
      expect(@account.reload.roles.where(name: ROLE_NAME).count).to eq(1)
    end

    it 'Should skip create copilot roles post feature create when role already present' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      user_role = Helpdesk::Roles::FREDDY_LEGACY_ROLE
      Role.seed(:account_id, :name) do |role|
        role.account_id = Account.current.id
        role.name = user_role[0]
        role.default = false
        role.privilege_list = user_role[1]
        role.description = user_role[2]
        role.modules_scope = Role.get_scopes(user_role[1])
        role.role_type = user_role[4]
      end
      expect(@account.roles.where(name: ROLE_NAME).count).to eq(1)
      @account.features.freddy_legacy.create
      expect(@account.roles.where(name: ROLE_NAME).count).to eq(1)
      end
  end

  context 'feature destroy' do
    before(:each) do
      @account.features.freddy_legacy.create unless @account.features_included?(:freddy_legacy)
      @account.clear_account_features_cache
      @account.reload
    end

    it 'Should destroy freddy legacy roles post feature destroy' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      expect(@account.roles.where(name: ROLE_NAME).count).to eq(1)
      @account.features.freddy_legacy.destroy
      expect(@account.reload.roles.where(name: ROLE_NAME).count).to eq(0)
    end

    it 'Should not destroy freddy legacy role if it does not exist' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      allow_any_instance_of(FreddyLegacyFeature).to receive(:freddy_legacy_role).and_return(nil)
      @account.features.freddy_legacy.destroy
      expect(@account.reload.roles.where(name: ROLE_NAME).count).to eq(1)
    end

    it 'Should destroy legacy roles only in all custom roles post feature destroy when legacy feature present' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      create_role({ name: "test co pilot only #{(Time.now.to_f * 1000).to_i}", privilege_list: Helpdesk::Roles::CO_PILOT_ONLY_PRIVILEGES})
      create_role({ name: "test co pilot with legacy #{(Time.now.to_f * 1000).to_i}", privilege_list: Helpdesk::Roles::FREDDY_AI_PRIVILEGES})
      create_role({ name: "test co pilot legacy #{(Time.now.to_f * 1000).to_i}", privilege_list: Helpdesk::Roles::FREDDY_MIGRATION_PRIVILEGES})
      expect(@account.roles.select { |role| role.abilities.include?(:freddy_co_pilot) }.count).to eq(2)
      @account.features.freddy_legacy.destroy
      expect(@account.reload.roles.select { |role| role.abilities.include?(:freddy_co_pilot) }.count).to eq(2)
      expect(@account.reload.roles.select { |role| (!role.abilities.include?(:freddy_co_pilot) && role.abilities.include?(:ticket_field_suggester)) }.count).to eq(0)
      expect(@account.reload.roles.select { |role| (!role.abilities.include?(:freddy_co_pilot) && role.abilities.include?(:similar_incident_suggester)) }.count).to eq(0)
    end
  end
end



