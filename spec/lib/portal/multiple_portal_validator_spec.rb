# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Portal::MultiplePortalValidator, type: :unit do
  include WorkspaceTestHelper

  before do
    allow(Account).to receive(:current).and_return(@account)
  end

  describe '#initialize' do
    it 'does not overwrite portal id with preferences[sso_redirect] nested id (FreshID resolved hash)' do
      portal_pk = 42
      auth_module_id = '959699622288032502'
      params = {
        name: 'P',
        portal_url: 'child.example.com',
        preferences: {
          'sso_redirect' => {
            'id' => auth_module_id,
            'uri' => 'https://idp.example/sso',
            'display_name' => 'Okta'
          }
        }
      }
      validator = described_class.new(params: params, id: portal_pk)
      expect(validator.instance_variable_get(:@id)).to eq(portal_pk)
      expect(validator.instance_variable_get(:@id)).not_to eq(auth_module_id)
    end

    it 'resolves skip_main_portal_validation using portal id, not auth module id inside sso_redirect' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      portal_pk = 23_671_361
      auth_module_id = '959699622288032502'
      portal = instance_double(Portal, main_portal?: true, portal_url: 'main.example.com')
      expect(@account.portals).to receive(:find_by).with(id: portal_pk).and_return(portal)

      params = {
        name: 'Main',
        portal_url: '',
        mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL,
        preferences: {
          'sso_redirect' => {
            'id' => auth_module_id,
            'uri' => 'https://idp.example/sso',
            'display_name' => 'Okta'
          }
        }
      }
      validator = described_class.new(params: params, id: portal_pk)
      expect(validator).to be_valid
      expect(validator.errors[:portal_url]).to be_empty
    end

    it 'preserves nil id when nested sso_redirect hash includes id (create flow)' do
      params = {
        name: 'New',
        portal_url: 'new.example.com',
        preferences: {
          'sso_redirect' => { 'id' => '123', 'uri' => 'https://x', 'display_name' => 'X' }
        }
      }
      validator = described_class.new(params: params, id: nil)
      expect(validator.instance_variable_get(:@id)).to be_nil
    end
  end

  describe 'invalid_workspaces_itsm' do
    it 'adds error when workspaces do not include global and size does not match passed' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      passed_workspaces = double('PassedWorkspaces', size: 2)
      allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with('passed_workspaces_query', @account, [2]).and_return(passed_workspaces)
      validator = described_class.new(params: { name: 'P', portal_url: 'u.com', workspaces: [2], mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC }, id: nil)
      validator.send(:invalid_workspaces_itsm)
      expect(validator.errors[:workspaces]).not_to be_empty
    end

    it 'does not add error when mapped_workspaces is all' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with('passed_workspaces_query', @account, []).and_return(double(size: 0))
      validator = described_class.new(params: { name: 'P', portal_url: 'u.com', workspaces: [], mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL }, id: nil)
      validator.send(:invalid_workspaces_itsm)
      expect(validator.errors[:workspaces]).to be_empty
    end

    it 'does not add error when update and params lack workspace_display_ids' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      validator = described_class.new(params: { name: 'P', portal_url: 'u.com', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC }, id: 1)
      validator.send(:invalid_workspaces_itsm)
      expect(validator.errors[:workspaces]).to be_empty
    end

    it 'does not add error when workspaces include global and size matches passed' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      passed_workspaces = double('PassedWorkspaces', size: 1)
      allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with('passed_workspaces_query', @account, [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]).and_return(passed_workspaces)
      validator = described_class.new(params: { name: 'P', portal_url: 'u.com', workspaces: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID], mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC }, id: nil)
      validator.send(:invalid_workspaces_itsm)
      expect(validator.errors[:workspaces]).to be_empty
    end
  end

  describe 'workspaces_mandatory' do
    it 'adds error when mapped_workspaces is specific and workspaces blank' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      validator = described_class.new(params: { name: 'P', portal_url: 'u.com', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC, workspaces: [] }, id: nil)
      expect(validator).not_to be_valid
      expect(validator.errors[:workspaces]).not_to be_empty
    end
  end

  describe 'name_validation' do
    it 'adds error when name blank on create' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      validator = described_class.new(params: { name: '', portal_url: 'u.com', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL }, id: nil)
      expect(validator).not_to be_valid
      expect(validator.errors[:name]).not_to be_empty
    end
  end

  describe 'mapped_workspaces_mandatory' do
    it 'adds error when mapped_workspaces missing' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      validator = described_class.new(params: { name: 'P', portal_url: 'u.com', workspaces: [1] }, id: nil)
      expect(validator).not_to be_valid
      expect(validator.errors[:mapped_workspaces]).not_to be_empty
    end

    it 'does not add error when mapped_workspaces is ALL or SPECIFIC' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with('passed_workspaces_query', @account, [1]).and_return(double(size: 1))
      validator = described_class.new(params: { name: 'P', portal_url: 'u.com', workspaces: [1], mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC }, id: nil)
      expect(validator).to be_valid
      expect(validator.errors[:mapped_workspaces]).to be_empty
    end
  end

  describe 'workspaces_mandatory' do
    it 'does not add error when mapped_workspaces is SPECIFIC and workspaces present' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with('passed_workspaces_query', @account, [1]).and_return(double(size: 1))
      validator = described_class.new(params: { name: 'P', portal_url: 'u.com', workspaces: [1], mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC }, id: nil)
      expect(validator).to be_valid
      expect(validator.errors[:workspaces]).to be_empty
    end
  end

  describe 'virtual_agent_all_workspaces_validation' do
    it 'adds configs error when virtual_agent enabled and not all workspaces mapped' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      passed_ws = [double(display_id: 2)]
      allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with('passed_workspaces_query', @account, [2]).and_return(passed_ws)
      allow(@account.workspaces).to receive_message_chain(:visible, :pluck).with(:display_id).and_return([1, 2, 3])
      validator = described_class.new(
        params: {
          name: 'P', portal_url: 'u.com', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC,
          workspaces: [2], configs: { virtual_agent: { enabled: 'true' } }
        },
        id: nil
      )
      expect(validator).not_to be_valid
      expect(validator.errors[:configs]).not_to be_empty
    end
  end

  describe 'portal_url_validation' do
    it 'adds error when portal_url blank and MSP enabled' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(true)
      portal = double('Portal', main_portal?: false, portal_url: 'x.com')
      allow(@account.portals).to receive(:find_by).with(id: 1).and_return(portal)
      validator = described_class.new(params: { name: 'P', portal_url: '', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL }, id: 1)
      expect(validator).not_to be_valid
      expect(validator.errors[:portal_url]).not_to be_empty
    end

    it 'adds error on update when portal_url key present and blank' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      portal = double('Portal', main_portal?: false, portal_url: 'existing.com')
      allow(@account.portals).to receive(:find_by).with(id: 1).and_return(portal)
      validator = described_class.new(params: { name: 'P', portal_url: '', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL }, id: 1)
      expect(validator).not_to be_valid
      expect(validator.errors[:portal_url]).not_to be_empty
    end

    it 'adds error when portal_url is auto-generated (ends with base_domain)' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      base_domain = 'app.example.com'
      host_hash = (Helpdesk::HOST.respond_to?(:merge) ? Helpdesk::HOST : {}).merge(Rails.env.to_sym => base_domain)
      stub_const('Helpdesk::HOST', host_hash)
      portal = double('Portal', main_portal?: false, portal_url: 'existing-custom.com')
      allow(@account.portals).to receive(:find_by).with(id: 1).and_return(portal)
      validator = described_class.new(params: { name: 'P', portal_url: "portal.#{base_domain}", mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL }, id: 1)
      expect(validator).not_to be_valid
      expect(validator.errors[:portal_url]).not_to be_empty
    end

    it 'does not add portal_url error when portal is main_portal' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      portal = double('Portal', main_portal?: true, portal_url: 'main.com')
      allow(@account.portals).to receive(:find_by).with(id: 1).and_return(portal)
      validator = described_class.new(params: { name: 'P', portal_url: '', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL }, id: 1)
      expect(validator).to be_valid
      expect(validator.errors[:portal_url]).to be_empty
    end

    it 'adds error in validate_blank_portal_url when update has portal_url key but value blank' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      portal = double('Portal', main_portal?: false, portal_url: 'existing.com')
      allow(@account.portals).to receive(:find_by).with(id: 1).and_return(portal)
      validator = described_class.new(params: { name: 'P', portal_url: '', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL, portal_url: '' }, id: 1)
      expect(validator).not_to be_valid
      expect(validator.errors[:portal_url]).not_to be_empty
    end

    it 'portal_url_changed? returns true on create' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      validator = described_class.new(params: { name: 'P', portal_url: 'u.com', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL }, id: nil)
      expect(validator.send(:portal_url_changed?)).to be true
    end

    it 'portal_url_changed? returns false when portal url unchanged on update' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      portal = double('Portal', main_portal?: false, portal_url: 'same.com')
      allow(@account.portals).to receive(:find_by).with(id: 1).and_return(portal)
      validator = described_class.new(params: { name: 'P', portal_url: 'same.com', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL, portal_url: 'same.com' }, id: 1)
      expect(validator.send(:portal_url_changed?)).to be false
    end

    it 'portal_url_changed? returns true when portal url changed on update' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      portal = double('Portal', main_portal?: false, portal_url: 'old.com')
      allow(@account.portals).to receive(:find_by).with(id: 1).and_return(portal)
      validator = described_class.new(params: { name: 'P', portal_url: 'new.com', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL, portal_url: 'new.com' }, id: 1)
      expect(validator.send(:portal_url_changed?)).to be true
    end

    it 'portal_url_changed? returns false when update but params lack portal_url key' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      portal = double('Portal', main_portal?: false, portal_url: 'x.com')
      allow(@account.portals).to receive(:find_by).with(id: 1).and_return(portal)
      validator = described_class.new(params: { name: 'P', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL }, id: 1)
      expect(validator.send(:portal_url_changed?)).to be false
    end

    it 'validate_update_portal_url runs validate_blank_portal_url and validate_auto_generated_portal_url when params have portal_url and url changed (hits line 168 then, 169 then)' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      portal = double('Portal', main_portal?: false, portal_url: 'old.com')
      allow(@account.portals).to receive(:find_by).with(id: 1).and_return(portal)
      params_with_portal_url = { name: 'P', portal_url: 'new.com', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL }
      validator = described_class.new(params: params_with_portal_url, id: 1)
      expect(validator.instance_variable_get(:@params)).to have_key(:portal_url)
      validator.send(:validate_update_portal_url)
      expect(validator.errors[:portal_url]).to be_empty
    end

    it 'runs validate_update_portal_url with @params containing :portal_url via valid? (line 168 branch)' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      allow(@account).to receive(:features_included?).with(:multiple_portals).and_return(false)
      portal = double('Portal', main_portal?: false, portal_url: 'old.com')
      allow(@account.portals).to receive(:find_by).with(id: 1).and_return(portal)
      validator = described_class.new(
        params: {
          name: 'P',
          portal_url: 'new.com',
          mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL
        },
        id: 1
      )
      expect(validator).to be_valid
      expect(validator.errors[:portal_url]).to be_empty
    end

    it 'validate_update_portal_url returns early when @params does not have :portal_url key (line 167 branch)' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      portal = double('Portal', main_portal?: false, portal_url: 'existing.com')
      allow(@account.portals).to receive(:find_by).with(id: 1).and_return(portal)
      params_without_portal_url = { name: 'P', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL }
      validator = described_class.new(params: params_without_portal_url, id: 1)
      expect(validator.instance_variable_get(:@params)).not_to have_key(:portal_url)
      expect(validator).not_to receive(:validate_blank_portal_url)
      validator.send(:validate_update_portal_url)
      expect(validator.errors[:portal_url]).to be_empty
    end

    it 'validate_update_portal_url triggers validate_auto_generated_portal_url error when new url is auto-generated' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      base_domain = 'app.example.com'
      host_hash = (Helpdesk::HOST.respond_to?(:merge) ? Helpdesk::HOST : {}).merge(Rails.env.to_sym => base_domain)
      stub_const('Helpdesk::HOST', host_hash)
      portal = double('Portal', main_portal?: false, portal_url: 'old.com')
      allow(@account.portals).to receive(:find_by).with(id: 1).and_return(portal)
      validator = described_class.new(
        params: { name: 'P', portal_url: "portal.#{base_domain}", mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL },
        id: 1
      )
      validator.send(:validate_update_portal_url)
      expect(validator.errors[:portal_url]).not_to be_empty
      expect(validator.errors[:portal_url].first).to include(I18n.t('flash.portal.update.cannot_edit_auto_generated_portal_url'))
    end

    it 'validate_auto_generated_portal_url returns without adding error when portal_url does not end with base_domain (hits line 183 else)' do
      base_domain = 'app.example.com'
      host_hash = (Helpdesk::HOST.respond_to?(:merge) ? Helpdesk::HOST : {}).merge(Rails.env.to_sym => base_domain)
      stub_const('Helpdesk::HOST', host_hash)
      validator = described_class.new(
        params: { name: 'P', portal_url: 'https://custom-portal.com', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL },
        id: nil
      )
      validator.send(:validate_auto_generated_portal_url)
      expect(validator.errors[:portal_url]).to be_empty
    end
  end

  describe 'fetch_portal_workspace_ids' do
    it 'returns portal workspaces when @workspaces blank and portal present (update path)' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      portal = double('Portal', main_portal?: false, portal_url: 'x.com', workspaces: double(pluck: [1, 2]))
      allow(@account.portals).to receive(:find_by).with(id: 1).and_return(portal)
      allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with('passed_workspaces_query', @account, nil).and_return([])
      validator = described_class.new(params: { name: 'P', portal_url: 'x.com', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL }, id: 1)
      expect(validator.send(:fetch_portal_workspace_ids)).to eq([1, 2])
    end
  end

  describe 'validate_all_workspaces_required' do
    it 'does not add error when virtual_agent enabled but all workspaces already mapped' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with('passed_workspaces_query', @account, [1, 2, 3]).and_return([double(display_id: 1), double(display_id: 2), double(display_id: 3)])
      allow(@account.workspaces).to receive_message_chain(:visible, :pluck).with(:display_id).and_return([1, 2, 3])
      validator = described_class.new(
        params: {
          name: 'P', portal_url: 'u.com', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC,
          workspaces: [1, 2, 3], configs: { virtual_agent: { enabled: 'true' } }
        },
        id: nil
      )
      expect(validator).to be_valid
      expect(validator.errors[:configs]).to be_empty
    end

    it 'does not add error when virtual_agent config key present but enabled is false' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with('passed_workspaces_query', @account, [2]).and_return([double(display_id: 2)])
      validator = described_class.new(
        params: {
          name: 'P', portal_url: 'u.com', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC,
          workspaces: [2], configs: { virtual_agent: { enabled: 'false' } }
        },
        id: nil
      )
      expect(validator).to be_valid
      expect(validator.errors[:configs]).to be_empty
    end

    it 'returns early when config_value for config_key is blank (line 113 then branch)' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      validator = described_class.new(
        params: {
          name: 'P', portal_url: 'u.com', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC,
          workspaces: [2], configs: { virtual_agent: nil }
        },
        id: nil
      )
      expect(validator).not_to receive(:fetch_portal_workspace_ids)
      validator.send(:validate_all_workspaces_required, :virtual_agent, 'flash.portal.update.virtual_agent_requires_all_workspaces')
      expect(validator.errors[:configs]).to be_empty
    end

    it 'does not add error when configs present but fetch_portal_workspace_ids returns nil' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with('passed_workspaces_query', @account, []).and_return([])
      allow(@account.portals).to receive(:find_by).and_return(nil)
      validator = described_class.new(
        params: {
          name: 'P', portal_url: 'u.com', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC,
          workspaces: [], configs: { virtual_agent: { enabled: 'true' } }
        },
        id: nil
      )
      validator.send(:virtual_agent_all_workspaces_validation)
      expect(validator.errors[:configs]).to be_empty
    end

    it 'adds error when config_value present and enabled true but unmapped workspaces exist' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      passed_ws = [double(display_id: 2)]
      allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with('passed_workspaces_query', @account, [2]).and_return(passed_ws)
      allow(@account.workspaces).to receive_message_chain(:visible, :pluck).with(:display_id).and_return([1, 2, 3])
      validator = described_class.new(
        params: {
          name: 'P', portal_url: 'u.com', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC,
          workspaces: [2], configs: { virtual_agent: { enabled: 'true' } }
        },
        id: nil
      )
      validator.send(:validate_all_workspaces_required, :virtual_agent, 'flash.portal.update.virtual_agent_requires_all_workspaces')
      expect(validator.errors[:configs]).not_to be_empty
    end

    it 'runs validate_all_workspaces_required with config_value present via valid? (line 114 branch)' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      allow(@account).to receive(:features_included?).with(:multiple_portals).and_return(false)
      passed_ws = [double(display_id: 1, portal: nil), double(display_id: 2, portal: nil), double(display_id: 3, portal: nil)]
      allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with('passed_workspaces_query', @account, [1, 2, 3]).and_return(passed_ws)
      allow(@account.workspaces).to receive_message_chain(:visible, :pluck).with(:display_id).and_return([1, 2, 3])
      validator = described_class.new(
        params: {
          name: 'P',
          portal_url: 'u.com',
          mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC,
          workspaces: [1, 2, 3],
          configs: { virtual_agent: { enabled: 'true' } }
        },
        id: nil
      )
      expect(validator).to be_valid
      expect(validator.errors[:configs]).to be_empty
    end

    it 'does not return at line 113 when config_value[:enabled] is true and runs fetch_portal_workspace_ids' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with('passed_workspaces_query', @account, [2]).and_return([double(display_id: 2)])
      allow(@account.workspaces).to receive_message_chain(:visible, :pluck).with(:display_id).and_return([1, 2, 3])
      validator = described_class.new(
        params: {
          name: 'P', portal_url: 'u.com', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC,
          workspaces: [2], configs: { virtual_agent: { enabled: 'true' } }
        },
        id: nil
      )
      expect(validator).to receive(:fetch_portal_workspace_ids).and_call_original
      validator.send(:validate_all_workspaces_required, :virtual_agent, 'flash.portal.update.virtual_agent_requires_all_workspaces')
      expect(validator.errors[:configs]).not_to be_empty
    end
  end

  describe 'name_validation (update, ITSM, non-MSP)' do
    it 'adds error when name key present and blank on update' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      portal = double('Portal', main_portal?: false, portal_url: 'x.com')
      allow(@account.portals).to receive(:find_by).with(id: 1).and_return(portal)
      validator = described_class.new(params: { name: '', portal_url: 'x.com', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL, name: '' }, id: 1)
      expect(validator).not_to be_valid
      expect(validator.errors[:name]).not_to be_empty
    end

    it 'does not add name error when name key not in params on update' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      portal = double('Portal', main_portal?: false, portal_url: 'x.com')
      allow(@account.portals).to receive(:find_by).with(id: 1).and_return(portal)
      validator = described_class.new(params: { portal_url: 'x.com', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL }, id: 1)
      validator.send(:name_validation)
      expect(validator.errors[:name]).to be_empty
    end
  end

  describe 'portal_url_mandatory_validation' do
    it 'adds error when non-main portal and portal_url blank' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(true)
      portal = double('Portal', main_portal?: false, portal_url: '')
      allow(@account.portals).to receive(:find_by).with(id: 1).and_return(portal)
      validator = described_class.new(params: { name: 'P', portal_url: '', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL }, id: 1)
      validator.send(:portal_url_mandatory_validation)
      expect(validator.errors[:portal_url]).not_to be_empty
    end

    it 'returns early when skip_main_portal_validation? is true (main portal)' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(true)
      portal = double('Portal', main_portal?: true, portal_url: '')
      allow(@account.portals).to receive(:find_by).with(id: 1).and_return(portal)
      validator = described_class.new(params: { name: 'P', portal_url: '', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL }, id: 1)
      validator.send(:portal_url_mandatory_validation)
      expect(validator.errors[:portal_url]).to be_empty
    end

    it 'returns early when portal_url_present? is true' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(true)
      portal = double('Portal', main_portal?: false, portal_url: 'https://custom.com')
      allow(@account.portals).to receive(:find_by).with(id: 1).and_return(portal)
      validator = described_class.new(params: { name: 'P', portal_url: 'https://custom.com', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL }, id: 1)
      validator.send(:portal_url_mandatory_validation)
      expect(validator.errors[:portal_url]).to be_empty
    end
  end

  describe 'validate_blank_portal_url' do
    it 'adds error when portal_url key present but value blank on update' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      portal = double('Portal', main_portal?: false, portal_url: 'existing.com')
      allow(@account.portals).to receive(:find_by).with(id: 1).and_return(portal)
      validator = described_class.new(params: { name: 'P', portal_url: '', mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL, portal_url: '' }, id: 1)
      validator.send(:validate_blank_portal_url)
      expect(validator.errors[:portal_url]).not_to be_empty
    end
  end
end
