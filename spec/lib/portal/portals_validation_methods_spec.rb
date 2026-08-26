# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Portal::PortalsValidationMethods, type: :unit do
  include WorkspaceTestHelper

  let(:controller_class) do
    Class.new do
      include Portal::PortalsValidationMethods
      attr_accessor :params, :current_account, :portal, :action_name

      def portal_params
        h = params[:portal] || params || {}
        h.respond_to?(:to_h) ? h.to_h.with_indifferent_access : ActiveSupport::HashWithIndifferentAccess.new(h)
      end

      def render_request_error(_key, _status); end
      def render_custom_errors(_obj); end
      def visible_workspace_ids
        @visible_workspace_ids || current_account.workspaces_from_cache.visible.pluck(:display_id)
      end
      def account_has_single_portal?
        current_account.present? && current_account.total_portals == 1
      end
      def new_portal
        @new_portal ||= Portal.new
      end

      def action
        action_name.to_sym
      end
    end
  end
  let(:controller) { controller_class.new }

  before do
    allow(Account).to receive(:current).and_return(@account)
    controller.current_account = @account
    controller.params = { portal: {} }
    controller.action_name = 'update'
  end

  describe '#validate_access_permission' do
    it 'returns true when can_manage_workspace? and not msp and esm_multiple_portals_itsm?' do
      allow(WorkspaceStrategies::Helpers::Workspace).to receive(:fetch).with('can_manage_workspace?').and_return(true)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      expect(controller.send(:validate_access_permission)).to be true
    end

    it 'calls render_request_error when access denied' do
      allow(WorkspaceStrategies::Helpers::Workspace).to receive(:fetch).with('can_manage_workspace?').and_return(false)
      expect(controller).to receive(:render_request_error).with(:access_denied, 403)
      controller.send(:validate_access_permission)
    end
  end

  describe '#validate_main_portal_deletion' do
    it 'adds error when portal is main_portal' do
      portal = double('Portal', main_portal?: true, errors: double('Errors', add: nil))
      allow(controller).to receive(:portal).and_return(portal)
      controller.send(:validate_main_portal_deletion)
      expect(portal.errors).to have_received(:add).with(:portal, I18n.t('flash.portal.destroy.default_portal'))
    end

    it 'does not add error when portal is not main_portal' do
      portal = double('Portal', main_portal?: false, errors: double('Errors', add: nil))
      allow(controller).to receive(:portal).and_return(portal)
      controller.send(:validate_main_portal_deletion)
      expect(portal.errors).not_to have_received(:add)
    end
  end

  describe '#validate_main_portal_configured_for_single_portal' do
    it 'returns early when total_portals is not 2' do
      allow(@account).to receive(:total_portals).and_return(3)
      portal = double('Portal', errors: double('Errors', add: nil))
      allow(controller).to receive(:portal).and_return(portal)
      expect(@account).not_to receive(:main_portal)
      controller.send(:validate_main_portal_configured_for_single_portal)
      expect(portal.errors).not_to have_received(:add)
    end

    it 'adds error when total_portals 2 and main_portal not global_workspace_mapped' do
      allow(@account).to receive(:total_portals).and_return(2)
      main_portal = double('Portal', global_workspace_mapped?: false, login_config: double(login_type_all?: true))
      allow(@account).to receive(:main_portal).and_return(main_portal)
      portal = double('Portal', main_portal?: false, errors: double('Errors', add: nil, any?: true))
      allow(controller).to receive(:portal).and_return(portal)
      expect(controller).to receive(:render_custom_errors).with(portal)
      controller.send(:validate_main_portal_configured_for_single_portal)
      expect(portal.errors).to have_received(:add).with(:portal, I18n.t('flash.portal.destroy.main_portal_all_workspaces_required'))
    end

    it 'adds error when main_portal login_config not login_type_all? (hits lines 23 then, 24-28, 29 then)' do
      allow(@account).to receive(:total_portals).and_return(2)
      login_config = double('LoginConfig')
      allow(login_config).to receive(:login_type_all?).and_return(false)
      main_portal = double('Portal', global_workspace_mapped?: true, login_config: login_config)
      allow(@account).to receive(:main_portal).and_return(main_portal)
      portal_errors = double('Errors', add: nil)
      allow(portal_errors).to receive(:any?).and_return(true)
      portal = double('Portal', main_portal?: false, errors: portal_errors)
      allow(controller).to receive(:portal).and_return(portal)
      expect(controller).to receive(:render_custom_errors).with(portal)
      controller.send(:validate_main_portal_configured_for_single_portal)
      expect(portal_errors).to have_received(:add).with(:portal, I18n.t('flash.portal.destroy.main_portal_login_config_all_required'))
      expect(login_config).to have_received(:login_type_all?)
    end

    it 'calls render_custom_errors when one error added from first unless only (hits line 29 then)' do
      allow(@account).to receive(:total_portals).and_return(2)
      main_portal = double('Portal', global_workspace_mapped?: false, login_config: double(login_type_all?: true))
      allow(@account).to receive(:main_portal).and_return(main_portal)
      portal = double('Portal', main_portal?: false, errors: double('Errors', add: nil, any?: true))
      allow(controller).to receive(:portal).and_return(portal)
      expect(controller).to receive(:render_custom_errors).with(portal)
      controller.send(:validate_main_portal_configured_for_single_portal)
    end

    it 'does not add login_config error when main_portal login_type_all? is true (hits line 23 else)' do
      allow(@account).to receive(:total_portals).and_return(2)
      main_portal = double('Portal', global_workspace_mapped?: true, login_config: double(login_type_all?: true))
      allow(@account).to receive(:main_portal).and_return(main_portal)
      portal = double('Portal', main_portal?: false, errors: double('Errors', add: nil, any?: false))
      allow(controller).to receive(:portal).and_return(portal)
      controller.send(:validate_main_portal_configured_for_single_portal)
      expect(portal.errors).not_to have_received(:add)
    end

    it 'adds error when main_portal login_config is nil (covers login_config&. safe navigation branch)' do
      allow(@account).to receive(:total_portals).and_return(2)
      main_portal = double('Portal', global_workspace_mapped?: true, login_config: nil)
      allow(@account).to receive(:main_portal).and_return(main_portal)
      portal_errors = double('Errors', add: nil)
      allow(portal_errors).to receive(:any?).and_return(true)
      portal = double('Portal', main_portal?: false, errors: portal_errors)
      allow(controller).to receive(:portal).and_return(portal)
      expect(controller).to receive(:render_custom_errors).with(portal)
      controller.send(:validate_main_portal_configured_for_single_portal)
      expect(portal_errors).to have_received(:add).with(:portal, I18n.t('flash.portal.destroy.main_portal_login_config_all_required'))
    end
  end

  describe '#validate_no_orphan_workspaces' do
    it 'returns early when portal.workspace_shared_settings does not exist' do
      portal = double('Portal', workspace_shared_settings: double(exists?: false))
      allow(controller).to receive(:portal).and_return(portal)
      expect(controller).not_to receive(:check_portal_less_workspaces)
      expect(controller).not_to receive(:render_custom_errors)
      controller.send(:validate_no_orphan_workspaces)
    end

    it 'returns early when another portal maps the global workspace (skips orphan check)' do
      portal = double('Portal', id: 9, workspace_shared_settings: double(exists?: true))
      allow(controller).to receive(:portal).and_return(portal)
      allow(controller).to receive(:other_portal_maps_global_workspace?).and_return(true)
      expect(controller).not_to receive(:check_portal_less_workspaces)
      controller.send(:validate_no_orphan_workspaces)
    end

    it 'calls render_custom_errors when portal has errors after check_portal_less_workspaces (hits line 33 then, 35 then)' do
      portal = double(
        'Portal',
        id: 1,
        errors: double('Errors', add: nil),
        workspace_shared_settings: double(exists?: true),
        workspaces: double(pluck: [1, 2, 3])
      )
      allow(controller).to receive(:portal).and_return(portal)
      allow(controller).to receive(:other_portal_maps_global_workspace?).and_return(false)
      account = @account
      allow(controller).to receive(:current_account).and_return(account)
      allow(account).to receive(:workspaces_from_cache_by_display_ids).and_return({ 1 => double(name: 'Workspace A') })
      allow(controller).to receive(:visible_workspace_ids).and_return([1, 2, 3])
      controller.params = { portal: { mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC, workspace_display_ids: [2, 3] } }
      allow(WorkspaceSharedSetting).to receive_message_chain(:where, :where, :not, :pluck).and_return([2])
      allow(portal.errors).to receive(:any?).and_return(true)
      expect(controller).to receive(:render_custom_errors).with(portal)
      controller.send(:validate_no_orphan_workspaces)
    end

    it 'does not call render_custom_errors when portal has no errors' do
      portal = double(
        'Portal',
        id: 1,
        workspace_shared_settings: double(exists?: true),
        workspaces: double(pluck: [1, 2, 3]),
        errors: double('Errors', add: nil, any?: false)
      )
      allow(controller).to receive(:portal).and_return(portal)
      allow(controller).to receive(:other_portal_maps_global_workspace?).and_return(false)
      account = @account
      allow(controller).to receive(:current_account).and_return(account)
      allow(account).to receive(:workspaces_from_cache_by_display_ids).and_return({ 1 => double(name: 'WS') })
      allow(controller).to receive(:visible_workspace_ids).and_return([1, 2, 3])
      controller.params = { portal: { mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC, workspace_display_ids: [2, 3] } }
      allow(WorkspaceSharedSetting).to receive_message_chain(:where, :where, :not, :pluck)
        .and_return([Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID, 1, 2, 3])
      expect(controller).not_to receive(:render_custom_errors)
      controller.send(:validate_no_orphan_workspaces)
    end
  end

  describe '#affected_workspace_ids_by_portal_change' do
    it 'returns [] on update when mapped_workspaces is ALL' do
      controller.action_name = 'update'
      controller.params = { portal: { mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL } }
      portal = double('Portal')
      allow(controller).to receive(:portal).and_return(portal)
      expect(controller.send(:affected_workspace_ids_by_portal_change)).to eq([])
    end

    it 'does not short-circuit on destroy when mapped_workspaces is ALL' do
      controller.action_name = 'destroy'
      controller.params = { portal: { mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL } }
      portal = double('Portal', workspaces: double(pluck: [2, 3]))
      allow(controller).to receive(:portal).and_return(portal)
      expect(controller.send(:affected_workspace_ids_by_portal_change)).to eq([2, 3])
    end

    it 'returns current_ids - workspace_display_ids on update when not ALL' do
      controller.action_name = 'update'
      controller.params = { portal: { mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC, workspace_display_ids: [3, 4] } }
      portal = double('Portal', workspaces: double(pluck: [2, 3, 4]))
      allow(controller).to receive(:portal).and_return(portal)
      allow(controller).to receive(:visible_workspace_ids).and_return([2, 3, 4])
      expect(controller.send(:affected_workspace_ids_by_portal_change)).to eq([2])
    end

    it 'subtracts one workspace_display_id from current_ids' do
      controller.action_name = 'update'
      controller.params = { portal: { mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC, workspace_display_ids: [4] } }
      portal = double('Portal', workspaces: double(pluck: [2, 3, 4]))
      allow(controller).to receive(:portal).and_return(portal)
      allow(controller).to receive(:visible_workspace_ids).and_return([2, 3, 4])
      expect(controller.send(:affected_workspace_ids_by_portal_change)).to eq([2, 3])
    end

    it 'uses visible_workspace_ids when portal maps global workspace (update)' do
      controller.action_name = 'update'
      controller.params = { portal: { mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC, workspace_display_ids: [2, 3] } }
      portal = double('Portal', workspaces: double(pluck: [Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID, 2, 3]))
      allow(controller).to receive(:portal).and_return(portal)
      allow(controller).to receive(:visible_workspace_ids).and_return([1, 2, 3])
      expect(controller.send(:affected_workspace_ids_by_portal_change)).to eq([1])
    end

    it 'on update subtracts empty workspace_display_ids array from current_ids' do
      controller.action_name = 'update'
      controller.params = { portal: { mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC, workspace_display_ids: [] } }
      portal = double('Portal', workspaces: double(pluck: [2, 3]))
      allow(controller).to receive(:portal).and_return(portal)
      allow(controller).to receive(:visible_workspace_ids).and_return([2, 3])
      expect(controller.send(:affected_workspace_ids_by_portal_change)).to eq([2, 3])
    end

    it 'on destroy returns visible_workspace_ids when portal maps global workspace' do
      controller.action_name = 'destroy'
      controller.params = { portal: {} }
      portal = double('Portal', workspaces: double(pluck: [Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID, 2]))
      allow(controller).to receive(:portal).and_return(portal)
      allow(controller).to receive(:visible_workspace_ids).and_return([1, 2, 3])
      expect(controller.send(:affected_workspace_ids_by_portal_change)).to eq([1, 2, 3])
    end

    it 'on destroy returns current workspace ids when portal does not map global' do
      controller.action_name = 'destroy'
      controller.params = { portal: {} }
      portal = double('Portal', workspaces: double(pluck: [2, 3]))
      allow(controller).to receive(:portal).and_return(portal)
      expect(controller.send(:affected_workspace_ids_by_portal_change)).to eq([2, 3])
    end
  end

  describe '#validate_single_portal_has_all_workspaces' do
    it 'returns early when account does not have single portal' do
      allow(@account).to receive(:total_portals).and_return(2)
      controller.params = { portal: { mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC } }
      portal = double('Portal', errors: double('Errors', add: nil))
      allow(controller).to receive(:portal).and_return(portal)
      controller.send(:validate_single_portal_has_all_workspaces)
      expect(portal.errors).not_to have_received(:add)
    end

    it 'returns early when mapped_workspaces is ALL' do
      allow(@account).to receive(:total_portals).and_return(1)
      controller.params = { portal: { mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL } }
      portal = double('Portal', errors: double('Errors', add: nil))
      allow(controller).to receive(:portal).and_return(portal)
      controller.send(:validate_single_portal_has_all_workspaces)
      expect(portal.errors).not_to have_received(:add)
    end

    it 'adds error when single portal and mapped_workspaces not ALL' do
      allow(@account).to receive(:total_portals).and_return(1)
      controller.params = { portal: { mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC } }
      portal = double('Portal', errors: double('Errors', add: nil))
      allow(controller).to receive(:portal).and_return(portal)
      controller.send(:validate_single_portal_has_all_workspaces)
      expect(portal.errors).to have_received(:add).with(:portal, I18n.t('flash.portal.create.single_portal_all_workspaces'))
    end
  end

  describe '#validate_portal_limit and #portal_for_limit_error' do
    it 'returns early when portal_limit_reached? is false' do
      allow(@account).to receive(:portals).and_return(double('Portals', count: 1))
      allow(@account).to receive(:max_workspaces_limit).and_return(10)
      allow(@account).to receive_message_chain(:subscription_from_cache, :trial?).and_return(false)
      portal = double('Portal', errors: double('Errors', add: nil))
      allow(controller).to receive(:portal).and_return(portal)
      allow(controller).to receive(:new_portal).and_return(portal)
      expect(controller).not_to receive(:render_custom_errors)
      controller.send(:validate_portal_limit)
      expect(portal.errors).not_to have_received(:add)
    end

    it 'adds error and render_custom_errors when portal_limit_reached' do
      allow(@account).to receive(:portals).and_return(double('Portals', count: 10))
      allow(@account).to receive(:max_workspaces_limit).and_return(10)
      allow(@account).to receive_message_chain(:subscription_from_cache, :trial?).and_return(false)
      portal = double('Portal', errors: double('Errors', add: nil))
      allow(controller).to receive(:portal).and_return(portal)
      allow(controller).to receive(:new_portal).and_return(portal)
      expect(controller).to receive(:render_custom_errors).with(portal)
      controller.send(:validate_portal_limit)
      expect(portal.errors).to have_received(:add).with(:portal, I18n.t('flash.portal.create.portal_limit_reached', count: 10))
    end

    it 'adds error when trial subscription and portal count reaches trial cap before workspace limit' do
      allow(@account).to receive(:portals).and_return(double('Portals', count: 3))
      allow(@account).to receive(:max_workspaces_limit).and_return(25)
      allow(@account).to receive_message_chain(:subscription_from_cache, :trial?).and_return(true)
      portal = double('Portal', errors: double('Errors', add: nil))
      allow(controller).to receive(:portal).and_return(portal)
      allow(controller).to receive(:new_portal).and_return(portal)
      expect(controller).to receive(:render_custom_errors).with(portal)
      controller.send(:validate_portal_limit)
      expect(portal.errors).to have_received(:add).with(:portal, I18n.t('flash.portal.create.portal_limit_reached', count: 3))
    end

    it 'returns early when trial subscription and under trial portal cap' do
      allow(@account).to receive(:portals).and_return(double('Portals', count: 2))
      allow(@account).to receive(:max_workspaces_limit).and_return(25)
      allow(@account).to receive_message_chain(:subscription_from_cache, :trial?).and_return(true)
      portal = double('Portal', errors: double('Errors', add: nil))
      allow(controller).to receive(:portal).and_return(portal)
      allow(controller).to receive(:new_portal).and_return(portal)
      expect(controller).not_to receive(:render_custom_errors)
      controller.send(:validate_portal_limit)
      expect(portal.errors).not_to have_received(:add)
    end

    it 'portal_for_limit_error returns portal for clone action' do
      controller.action_name = 'clone'
      portal = double('Portal')
      allow(controller).to receive(:portal).and_return(portal)
      expect(controller.send(:portal_for_limit_error)).to eq(portal)
    end

    it 'portal_for_limit_error returns new_portal for create action' do
      controller.action_name = 'create'
      new_p = double('Portal')
      allow(controller).to receive(:new_portal).and_return(new_p)
      expect(controller.send(:portal_for_limit_error)).to eq(new_p)
    end
  end

  describe '#check_portal_less_workspaces' do
    it 'adds error when portal_less_workspace_ids present and names found (update action)' do
      portal = double('Portal', id: 1, errors: double('Errors', add: nil))
      allow(controller).to receive(:portal).and_return(portal)
      account = @account
      allow(controller).to receive(:current_account).and_return(account)
      allow(WorkspaceSharedSetting).to receive_message_chain(:where, :where, :not, :pluck).and_return([2])
      w = double('Workspace', name: 'Workspace A')
      allow(account).to receive(:workspaces_from_cache_by_display_ids).and_return({ 1 => w })
      controller.action_name = 'update'
      controller.send(:check_portal_less_workspaces, [1, 2])
      expect(portal.errors).to have_received(:add).with(:portal, I18n.t('flash.portal.update.workspace_portal_less', workspaces: 'Workspace A'))
    end

    it 'adds error with destroy i18n key when action is destroy' do
      portal = double('Portal', id: 1, errors: double('Errors', add: nil))
      allow(controller).to receive(:portal).and_return(portal)
      account = @account
      allow(controller).to receive(:current_account).and_return(account)
      allow(WorkspaceSharedSetting).to receive_message_chain(:where, :where, :not, :pluck).and_return([2])
      w = double('Workspace', name: 'Workspace B')
      allow(account).to receive(:workspaces_from_cache_by_display_ids).and_return({ 1 => w })
      controller.action_name = 'destroy'
      controller.send(:check_portal_less_workspaces, [1, 2])
      expect(portal.errors).to have_received(:add).with(:portal, I18n.t('flash.portal.destroy.workspace_portal_less', workspaces: 'Workspace B'))
    end

    it 'returns early when workspace_ids empty (hits line 52 then branch)' do
      portal = double('Portal', errors: double('Errors', add: nil))
      allow(controller).to receive(:portal).and_return(portal)
      expect(WorkspaceSharedSetting).not_to receive(:where)
      controller.send(:check_portal_less_workspaces, [])
    end

    it 'returns early when portal_less_workspace_ids empty (global covered)' do
      portal = double('Portal', id: 1, errors: double('Errors', add: nil))
      allow(controller).to receive(:portal).and_return(portal)
      allow(controller).to receive(:current_account).and_return(@account)
      allow(WorkspaceSharedSetting).to receive_message_chain(:where, :where, :not, :pluck)
        .and_return([Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID, 1, 2])
      controller.send(:check_portal_less_workspaces, [1, 2])
      expect(portal.errors).not_to have_received(:add)
    end

    it 'adds error with empty workspace name list when cache has no matching workspace rows' do
      portal = double('Portal', id: 1, errors: double('Errors', add: nil))
      allow(controller).to receive(:portal).and_return(portal)
      account = @account
      allow(controller).to receive(:current_account).and_return(account)
      allow(WorkspaceSharedSetting).to receive_message_chain(:where, :where, :not, :pluck).and_return([2])
      allow(account).to receive(:workspaces_from_cache_by_display_ids).and_return({})
      controller.action_name = 'update'
      controller.send(:check_portal_less_workspaces, [1, 2])
      expect(portal.errors).to have_received(:add).with(:portal, I18n.t('flash.portal.update.workspace_portal_less', workspaces: ''))
    end
  end
end
