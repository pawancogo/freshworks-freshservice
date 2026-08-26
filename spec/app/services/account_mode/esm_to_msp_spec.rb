# frozen_string_literal: true
require 'spec_helper'
require_relative '../../../support/integration/account_mode/account_mode_department_spec_helper'
RSpec.describe AccountMode::EsmToMsp, type: :service do
  include FactoryBot::Syntax::Methods; include SolutionsHelper; include Integration::AccountMode::AccountModeDepartmentSpecHelper
  shared_context 'with PortalAccess central push stubbed' do
    before { allow_any_instance_of(PortalAccess).to receive(:push_to_central_v2).and_return(true) }
  end
  let(:account_double) { instance_double(Account, id: 99_999) }
  describe '#precheck' do
    subject(:service) { described_class.new(account_double) }
    it 'returns not-applicable with empty lists when ITSM multi-portal is off' do
      allow(account_double).to receive(:multiple_portals_itsm_enabled?).and_return(false)
      expect(service.precheck).to eq(applicable: false, valid: true, portals_to_review: [], solution_categories_to_review: [])
    end
    context 'when ITSM multi-portal is on' do
      before { allow(account_double).to receive(:multiple_portals_itsm_enabled?).and_return(true) }
      it 'returns valid when folder visibility and portal login checks are clean' do
        allow(service).to receive(:compute_solution_folder_portal_visibility).and_return([]); allow(service).to receive(:compute_portal_login_config).and_return([])
        expect(service.precheck).to eq(applicable: true, valid: true, portals_to_review: [], solution_categories_to_review: [])
      end
      it 'returns invalid when solution categories need review' do
        allow(service).to receive(:compute_solution_folder_portal_visibility).and_return([{ id: 2, name: 'Cat A' }]); allow(service).to receive(:compute_portal_login_config).and_return([])
        expect(service.precheck).to include(applicable: true, valid: false, solution_categories_to_review: [{ id: 2, name: 'Cat A' }], portals_to_review: [])
      end
      it 'returns invalid when portals need login-config review' do
        allow(service).to receive(:compute_solution_folder_portal_visibility).and_return([]); allow(service).to receive(:compute_portal_login_config).and_return([{ id: 5, name: 'Portal X' }])
        expect(service.precheck).to include(applicable: true, valid: false, portals_to_review: [{ id: 5, name: 'Portal X' }], solution_categories_to_review: [])
      end
      it 'returns invalid when both checks have findings' do
        allow(service).to receive(:compute_solution_folder_portal_visibility).and_return([{ id: 1, name: 'C' }]); allow(service).to receive(:compute_portal_login_config).and_return([{ id: 2, name: 'P' }])
        expect(service.precheck).to include(applicable: true, valid: false, solution_categories_to_review: [{ id: 1, name: 'C' }], portals_to_review: [{ id: 2, name: 'P' }])
      end
    end
  end
  describe '#call' do
    subject(:service) { described_class.new(@account) }
    before do
      @account.make_current; allow(Rails.logger).to receive(:info)
    end
    context 'when multiple_portals_feature_enabled? is false' do
      before { allow(@account).to receive(:multiple_portals_feature_enabled?).and_return(false) }
      it 'does not bump portal cache version (migration skipped)' do
        expect(@account).not_to receive(:incr_portal_cache_version)
        service.call
      end
    end
    context 'when multiple_portals_feature_enabled? is true' do
      include_context 'with PortalAccess central push stubbed'
      before do
        allow(@account).to receive(:multiple_portals_feature_enabled?).and_return(true)
        allow(@account).to receive(:features_included?).and_wrap_original { |m, name| (name == :multiple_portals_itsm) ? true : m.call(name) }
        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true); allow(@account).to receive(:msp_enabled?).and_return(false)
        @agent.make_current
        allow_any_instance_of(WhitelistedIp).to receive_messages(create_notification_to_admins: nil, update_notification_to_admins: nil)
      end
      after { User.reset_current_user }
      let!(:dept) { build_itil_department_for_account_mode_spec!('a') }
      let!(:secondary_dept) { build_itil_department_for_account_mode_spec!('b') }
      let(:main_portal) { @account.main_portal_from_cache }
      let!(:secondary_portal) { @account.portals.create!(name: "Sec #{SecureRandom.hex(4)}", portal_url: "sec-#{SecureRandom.hex(6)}.example.com", main_portal: false, department_id: dept.id, language: main_portal.language, account_id: @account.id) }
      let(:login_tree) { service.send(:build_itsm_login_config, secondary_dept.id) }
      let!(:secondary_login_config) { secondary_portal.reload.login_config.tap { |lc| lc.update!(login_type: :specific, login_configs: login_tree) } }
      let!(:secondary_whitelist) { WhitelistedIp.create!(account_id: @account.id, portal_id: secondary_portal.id, enabled: false, ip_ranges: [], applies_only_to_agents: false) }
      it 'migrates secondary portal: drops whitelist, applies department from login_config, removes login_config' do
        expect(secondary_portal.reload.department_id).to eq(dept.id)
        service.call
        expect(WhitelistedIp.find_by(id: secondary_whitelist.id)).to be_nil; expect(secondary_portal.reload.login_config).to be_nil; expect(secondary_portal.reload.department_id).to eq(secondary_dept.id)
      end
      it 'keeps whitelisted_ip on the main portal' do
        main = main_portal
        main_whitelist = main.whitelisted_ip || WhitelistedIp.create!(account_id: @account.id, portal_id: main.id, enabled: false, ip_ranges: [], applies_only_to_agents: false)
        service.call
        expect(WhitelistedIp.find_by(id: main_whitelist.id)).to be_present
      end
      it 'syncs solution category portal_ids from root folder when mode is all' do
        category = create_category(name: 'EsmToMsp cat', is_default: false)
        create_folder(category_id: category.id, name: 'Root folder').update!(portal_access_mode: :all)
        service.call
        expect(category.reload.portal_ids.sort).to eq(@account.portals.ids.sort)
      end
      it 'leaves category unchanged when it has no folders (nothing to map)' do
        category = create_category(name: 'Empty cat', is_default: false)
        before_ids = category.reload.portal_ids
        service.call
        expect(category.reload.portal_ids).to eq(before_ids)
      end
      it 'increments portal cache version after category sync' do
        expect(@account).to receive(:incr_portal_cache_version).at_least(:once).and_call_original
        service.call
      end
      it 'does not remove the main portal login_config when access is login_type_all' do
        main = main_portal
        main.login_config.update!(login_type: :all, login_configs: {})
        service.call
        expect(main.reload.login_config).to be_present; expect(main.login_config.login_type).to eq('all')
      end
      it 'maps solution category portals from root folder specific portal_accesses' do
        p1 = secondary_portal
        p2 = @account.portals.create!(name: "EsmMap #{SecureRandom.hex(4)}", portal_url: "esm-map-#{SecureRandom.hex(6)}.example.com", main_portal: false, department_id: dept.id, language: main_portal.language, account_id: @account.id)
        folder = create_folder(category_id: create_category(name: 'Specific vis', is_default: false).id, name: 'Root specific')
        folder.update_columns(portal_access_mode: Solution::Folder.portal_access_modes[:specific])
        folder.portal_ids = [p1.id]; folder.save!(validate: false)
        service.call
        expect(folder.category.reload.portal_ids.sort).to eq([p1.id]); expect(@account.portals.ids).to include(p2.id)
      end
    end
  end
  describe 'private helpers (via send)' do
    subject(:service) { described_class.new(@account) }
    before { @account.make_current }
    describe '#portal_visibility_signature_for_itsm' do
      it 'returns mode integer and sorted portal ids for specific access' do
        pa = double('portal_access', portal_id: 9)
        folder = instance_double(Solution::Folder, portal_access_mode: 'specific', portal_access_mode_specific?: true, portal_accesses: [pa, double('portal_access', portal_id: 3)])
        allow(Solution::Folder).to receive(:portal_access_modes).and_return({ 'specific' => 2 })
        expect(service.send(:portal_visibility_signature_for_itsm, folder)).to eq([2, [3, 9]])
      end
      it 'returns mode key or token and empty ids for non-specific access' do
        folder = instance_double(Solution::Folder, portal_access_mode: 'all', portal_access_mode_specific?: false, portal_accesses: [])
        allow(Solution::Folder).to receive(:portal_access_modes).and_return({ 'all' => 1 })
        expect(service.send(:portal_visibility_signature_for_itsm, folder)).to eq([1, []])
      end
    end
    describe '#compute_solution_folder_portal_visibility' do
      include_context 'with PortalAccess central push stubbed'
      before { allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(true) }
      it 'returns empty when ITSM multi-portal is disabled' do
        allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        expect(service.send(:compute_solution_folder_portal_visibility)).to eq([])
      end
      it 'skips categories with no root folders (next if roots.empty?)' do
        category = create_category(name: 'Category no roots', is_default: false)
        expect(service.send(:compute_solution_folder_portal_visibility)).not_to include(hash_including(id: category.id))
      end
      it 'flags categories whose root folders disagree on portal visibility' do
        category = create_category(name: 'Mixed roots', is_default: false)
        create_folder(category_id: category.id, name: 'Root all').update_columns(portal_access_mode: Solution::Folder.portal_access_modes[:all])
        create_folder(category_id: category.id, name: 'Root spec').update_columns(portal_access_mode: Solution::Folder.portal_access_modes[:specific])
        expect(service.send(:compute_solution_folder_portal_visibility)).to include(hash_including(id: category.id, name: category.name))
      end
    end
    describe '#compute_portal_login_config' do
      before do
        @agent.make_current; allow(Fcm::ApiWrapper).to receive(:enqueue_status_poller).and_return(true)
      end
      after { User.reset_current_user }
      it 'returns empty when ITSM multi-portal is disabled' do
        allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        expect(service.send(:compute_portal_login_config)).to eq([])
      end
      context 'when ITSM multi-portal is enabled' do
        before { allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(true) }
        it 'lists portals whose ITSM login config is not valid' do
          mp = @account.main_portal_from_cache
          sec = @account.portals.create!(name: "LoginRev #{SecureRandom.hex(4)}", portal_url: "login-rev-#{SecureRandom.hex(6)}.example.com", main_portal: false, language: mp.language, account_id: @account.id)
          sec.login_config.update!(login_type: :specific, login_configs: { 'any' => [] })
          expect(service.send(:compute_portal_login_config)).to include(hash_including(id: sec.id))
        end
        it 'skips main portal when login_config is login_type_all' do
          main = @account.main_portal_from_cache
          main.login_config.update!(login_type: :all, login_configs: {})
          expect(service.send(:compute_portal_login_config).map { |h| h[:id] }).not_to include(main.id)
        end
        it 'does not skip main portal when login_config is specific but invalid' do
          main = @account.main_portal_from_cache
          main.login_config.update!(login_type: :specific, login_configs: { 'any' => [] })
          expect(service.send(:compute_portal_login_config).map { |h| h[:id] }).to include(main.id)
        end
        it 'does not skip main when login_config is nil (safe-nav branch)' do
          main = @account.main_portal_from_cache
          main.login_config.destroy!; main.reload
          expect(main.login_config).to be_nil
          expect(service.send(:compute_portal_login_config).map { |h| h[:id] }).to include(main.id)
        end
        it 'skips portals that already pass valid_itsm_portal_login_config?' do
          main = @account.main_portal_from_cache
          dept_row = build_itil_department_for_account_mode_spec!('valid-lc')
          sec = @account.portals.create!(name: "ValidLc #{SecureRandom.hex(4)}", portal_url: "valid-lc-#{SecureRandom.hex(6)}.example.com", main_portal: false, department_id: dept_row.id, language: main.language, account_id: @account.id)
          sec.login_config.update!(login_type: :specific, login_configs: JSON.parse(service.send(:build_itsm_login_config, dept_row.id).to_json))
          expect(service.send(:compute_portal_login_config).map { |h| h[:id] }).not_to include(sec.id)
        end
      end
    end
    describe '#ordered_root_folders_for_portal_visibility' do
      it 'returns [] when the category has no folders' do
        category = create_category(name: 'No roots', is_default: false)
        expect(service.send(:ordered_root_folders_for_portal_visibility, category)).to eq([])
      end
    end
  end
end
