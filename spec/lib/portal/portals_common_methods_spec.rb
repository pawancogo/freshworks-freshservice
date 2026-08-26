# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Portal::PortalsCommonMethods, type: :unit do
  include WorkspaceTestHelper

  # Minimal controller-like double that includes the module
  let(:controller_class) do
    Class.new do
      include Portal::PortalsCommonMethods
      attr_accessor :params, :current_account, :portal, :current_portal, :attributes

      def render_custom_errors(_obj); end
      def fetch_authconfig_from_org(_portal); {}; end
    end
  end
  let(:controller) { controller_class.new }

  before do
    allow(Account).to receive(:current).and_return(@account)
    controller.current_account = @account
    controller.params = {}
    controller.attributes = {}
  end

  describe '#parse_sso_default_params' do
    it 'returns early when freshid_org_v2_enabled? is false' do
      allow(@account).to receive(:freshid_org_v2_enabled?).and_return(false)
      controller.params = { product: { portal_attributes: { preferences: { sso_redirect: 'x' } } } }
      expect { controller.send(:parse_sso_default_params) }.not_to raise_error
    end

    it 'when freshid_org_v2 and sso_default present, updates portal_params with selected_sso (line 13)' do
      allow(@account).to receive(:freshid_org_v2_enabled?).and_return(true)
      controller.params = { product: { portal_attributes: { preferences: { sso_redirect: 'key1' } } } }
      current_portal = double('Portal')
      allow(controller).to receive(:current_portal).and_return(current_portal)
      allow(controller).to receive(:portal).and_return(nil)
      selected_sso = { id: '1', name: 'SSO1' }
      allow(current_portal).to receive(:get_sso_config).with('key1', anything).and_return(selected_sso)
      allow(current_portal).to receive(:get_module_data).and_return({})
      controller.send(:parse_sso_default_params)
      expect(controller.params.dig(:product, :portal_attributes, :preferences, 'sso_redirect')).to eq({ 'id' => '1', 'name' => 'SSO1' })
    end

    it 'calls sso_default_validate_error when sso_default present but get_sso_config returns nil (line 12 then)' do
      allow(@account).to receive(:freshid_org_v2_enabled?).and_return(true)
      controller.params = { product: { portal_attributes: { preferences: { sso_redirect: 'key1' } } } }
      current_portal = double('Portal')
      portal = double('Portal', errors: double('Errors', add: nil))
      allow(controller).to receive(:current_portal).and_return(current_portal)
      allow(controller).to receive(:portal).and_return(portal)
      allow(current_portal).to receive(:get_sso_config).with('key1', anything).and_return(nil)
      allow(current_portal).to receive(:get_module_data).and_return({})
      expect(controller).to receive(:sso_default_validate_error).with(portal)
      controller.send(:parse_sso_default_params)
    end

    it 'assigns portal_params[:preferences][\"sso_redirect\"] when sso_default present and selected_sso returned (line 13)' do
      allow(@account).to receive(:freshid_org_v2_enabled?).and_return(true)
      controller.params = { product: { portal_attributes: { preferences: { sso_redirect: 'key1' } } } }
      current_portal = double('Portal')
      allow(controller).to receive(:current_portal).and_return(current_portal)
      allow(controller).to receive(:portal).and_return(nil)
      selected_sso = { tenant_id: 't1', name: 'SSO' }
      allow(current_portal).to receive(:get_sso_config).with('key1', anything).and_return(selected_sso)
      allow(current_portal).to receive(:get_module_data).and_return({})
      controller.send(:parse_sso_default_params)
      prefs = controller.send(:portal_params)[:preferences]
      expect(prefs).to be_present
      expect(prefs['sso_redirect']).to eq({ 'tenant_id' => 't1', 'name' => 'SSO' })
    end

    it 'runs elsif and deletes sso_redirect when sso_default blank and portal.default_sso present (lines 14-15)' do
      allow(@account).to receive(:freshid_org_v2_enabled?).and_return(true)
      controller.params = { product: { portal_attributes: { preferences: {} } } }
      prefs = { 'sso_redirect' => 'old' }
      default_sso = double('DefaultSso', present?: true)
      portal = double('Portal')
      allow(portal).to receive(:default_sso).and_return(default_sso)
      allow(portal).to receive(:preferences).and_return(prefs)
      allow(controller).to receive(:portal).and_return(portal)
      allow(controller).to receive(:current_portal).and_return(portal)
      controller.send(:parse_sso_default_params)
      expect(prefs).not_to have_key('sso_redirect')
    end

    it 'hits elsif portal&.default_sso&.present? and runs portal.preferences.delete (lines 14-15) with stubs' do
      allow(@account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow(controller).to receive(:portal_params).and_return({ preferences: {} })
      prefs = { 'sso_redirect' => 'old' }
      portal = double('Portal')
      allow(portal).to receive(:default_sso).and_return('sso_id')
      allow(portal).to receive(:preferences).and_return(prefs)
      controller.portal = portal
      controller.send(:parse_sso_default_params)
      expect(prefs).not_to have_key('sso_redirect')
    end

    it 'when portal has default_sso and sso_default blank, deletes sso_redirect from preferences' do
      allow(@account).to receive(:freshid_org_v2_enabled?).and_return(true)
      controller.params = { product: { portal_attributes: { preferences: {} } } }
      prefs = { 'sso_redirect' => 'old' }
      portal = double('Portal', default_sso: 'sso1')
      allow(portal).to receive(:preferences).and_return(prefs)
      expect(prefs).to receive(:delete).with('sso_redirect')
      allow(controller).to receive(:portal).and_return(portal)
      allow(controller).to receive(:current_portal).and_return(portal)
      controller.send(:parse_sso_default_params)
    end

    it 'does not delete sso_redirect when portal is nil (line 14 elsif condition false)' do
      allow(@account).to receive(:freshid_org_v2_enabled?).and_return(true)
      controller.params = { product: { portal_attributes: { preferences: {} } } }
      allow(controller).to receive(:portal).and_return(nil)
      expect(controller).not_to receive(:apply_sso_selection)
      controller.send(:parse_sso_default_params)
      # No portal, so portal.preferences.delete is never called; params unchanged
      expect(controller.params.dig(:product, :portal_attributes, :preferences)).to eq({})
    end

    it 'does not delete sso_redirect when portal present but default_sso is nil (line 14 elsif condition false)' do
      allow(@account).to receive(:freshid_org_v2_enabled?).and_return(true)
      controller.params = { product: { portal_attributes: { preferences: { 'sso_redirect' => 'old' } } } }
      prefs = { 'sso_redirect' => 'old' }
      portal = double('Portal')
      allow(portal).to receive(:default_sso).and_return(nil)
      allow(portal).to receive(:preferences).and_return(prefs)
      allow(controller).to receive(:portal).and_return(portal)
      expect(controller).not_to receive(:apply_sso_selection)
      controller.send(:parse_sso_default_params)
      expect(prefs).to have_key('sso_redirect')
      expect(prefs['sso_redirect']).to eq('old')
    end
  end

  describe '#va_controlled_rollout_permitted?' do
    it 'delegates to Account.current' do
      allow(@account).to receive(:va_controlled_rollout_permitted?).and_return(true)
      expect(controller.send(:va_controlled_rollout_permitted?)).to be true
    end
  end

  describe '#account_has_single_portal?' do
    it 'returns true when total_portals is 1' do
      allow(@account).to receive(:total_portals).and_return(1)
      expect(controller.send(:account_has_single_portal?)).to be true
    end

    it 'returns false when total_portals is 2' do
      allow(@account).to receive(:total_portals).and_return(2)
      expect(controller.send(:account_has_single_portal?)).to be false
    end
  end

  describe '#clear_logo_and_fav_icon' do
    it 'destroys logo when delete_logo? and portal.logo present' do
      portal = double('Portal')
      logo = double('Logo')
      allow(logo).to receive(:destroy)
      allow(portal).to receive(:logo).and_return(logo)
      allow(portal).to receive(:fav_icon).and_return(nil)
      allow(controller).to receive(:portal).and_return(portal)
      allow(controller).to receive(:delete_logo?).and_return(true)
      allow(controller).to receive(:delete_fav_icon?).and_return(false)
      controller.send(:clear_logo_and_fav_icon)
      expect(logo).to have_received(:destroy)
    end

    it 'destroys fav_icon when delete_fav_icon? and portal.fav_icon present' do
      portal = double('Portal')
      fav_icon = double('FavIcon')
      allow(fav_icon).to receive(:destroy)
      allow(portal).to receive(:logo).and_return(nil)
      allow(portal).to receive(:fav_icon).and_return(fav_icon)
      allow(controller).to receive(:portal).and_return(portal)
      allow(controller).to receive(:delete_logo?).and_return(false)
      allow(controller).to receive(:delete_fav_icon?).and_return(true)
      controller.send(:clear_logo_and_fav_icon)
      expect(fav_icon).to have_received(:destroy)
    end
  end

  describe '#delete_logo? and #logo_reset?' do
    it 'delete_logo? true when multiple_portals_flag_enabled and logo_reset? and no logo_attributes' do
      allow(Account.current).to receive(:mee_multiple_portals_erm?).and_return(true)
      controller.attributes = {}
      controller.params = { product: { portal_attributes: { logo_delete: '1' } } }
      expect(controller.send(:delete_logo?)).to be true
    end

    it 'fav_icon_reset? casts portal_params fav_icon_delete' do
      controller.params = { product: { portal_attributes: { fav_icon_delete: 'true' } } }
      expect(controller.send(:fav_icon_reset?)).to be true
    end
  end

  describe '#sso_default_validate_error' do
    it 'adds error and calls render_custom_errors' do
      portal_obj = double('Portal', errors: double('Errors', add: nil))
      expect(controller).to receive(:render_custom_errors).with(portal_obj)
      controller.send(:sso_default_validate_error, portal_obj)
      expect(portal_obj.errors).to have_received(:add).with(:sso_default, I18n.t('admin.security.invalid_sso'))
    end
  end

  describe '#portal_params' do
    it 'returns product.portal_attributes or {}' do
      controller.params = { product: { portal_attributes: { name: 'P' } } }
      expect(controller.send(:portal_params)).to eq({ name: 'P' })
    end

    it 'returns {} when product.portal_attributes blank' do
      controller.params = {}
      expect(controller.send(:portal_params)).to eq({})
    end
  end
end
