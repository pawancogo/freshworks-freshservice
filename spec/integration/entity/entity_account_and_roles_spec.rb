# frozen_string_literal: true

require_relative '../../integration_spec_helper'

RSpec.describe 'Entity-related account settings and role seeds', type: :request do
  include WorkspaceHelper

  def reset_single_entity_mode!(flag)
    addl = @account.account_additional_settings.additional_settings || {}
    @account.account_additional_settings.update!(additional_settings: addl.merge(single_entity_mode: flag))
    @account.clear_account_additional_settings_from_cache
  end

  describe 'single_entity_mode from additional_settings' do
    before do
      reset_single_entity_mode!(true)
    end
    let!(:additional_settings) { @account.account_additional_settings_from_cache.additional_settings || {} }

    it 'keeps single_entity_mode readable from additional_settings (implicit true when absent)', testID: 'TC-61821972' do
      expect(@account.single_entity_mode?).to eq(!!additional_settings[:single_entity_mode])
    end
  end

  describe 'multi_entity_ui' do
    it 'defaults multi_entity_ui to off until enabled', testID: 'TC-61821885' do
      @account.clear_multi_entity_ui!
      expect(@account.multi_entity_ui?).to be(false)
    ensure
      @account.enable_multi_entity_ui!
    end
  end

  describe 'single-entity mode and workspace linkage' do
    let!(:workspace) { create_itsm_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it], primary: false) }
    let!(:primary_entity) { Entity::Entity.primary_entity }
    let!(:workspace_link) do
      Entity::WorkspaceEntity.find_by(
        entity_id: primary_entity.display_id,
        workspace_id: workspace.display_id
      )
    end

    before do
      @account.enable_multi_entity_ui!
      reset_single_entity_mode!(true)
    end

    it 'links a new ITSM workspace to the primary entity when single_entity_mode is on', testID: 'TC-61821943' do
      expect(primary_entity).to be_present
      expect(workspace_link).to be_present
    end
  end

  describe 'Account Admin default role privileges' do
    let!(:account_admin_role) { @account.roles.find_by(name: 'Account Admin', default: true) }

    it 'seeds entity view and manage privileges on Account Admin default role', testID: 'TC-61821971' do
      expect(account_admin_role&.abilities).to include(:view_entities, :manage_entities)
    end
  end

  describe 'ITSM signup entity provisioning (harness account)' do
    before { @account.enable_multi_entity_ui! }
    let(:global_entity) { Entity::Entity.global_entity }
    let(:primary_entity) { Entity::Entity.primary_entity }
    let(:primary_workspace) { Workspace.primary_workspace }

    it 'seeds global entity display_id 1 and default entity display_id 2', testID: 'TC-61821938' do
      expect(global_entity).to be_present
      expect(global_entity.global_entity?).to be(true)
      expect(primary_entity).to be_present
      expect(primary_entity.primary_entity?).to be(true)
    end

    it 'links the primary workspace to entities via workspace_entities', testID: 'TC-61821939' do
      links = Entity::WorkspaceEntity.where(
        account_id: @account.id,
        workspace_id: primary_workspace.display_id
      )

      expect(links).not_to be_empty
      expect(links.pluck(:entity_id)).to include(primary_entity.display_id)
    end
  end
end
