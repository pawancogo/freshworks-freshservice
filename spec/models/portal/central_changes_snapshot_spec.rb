# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Portal::CentralChangesSnapshot, type: :model do
  include AccountHelper

  # Mirrors portal_audit_log_spec: portal create + CentralChangesSnapshot (DB snapshot vs in-memory portal).
  before do
    allow(BaseRedis).to receive(:key_exists?).and_call_original
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    allow(Fcm::ApiWrapper).to receive(:enqueue_status_poller).and_return(true)
    allow_any_instance_of(Portal).to receive(:delete_cert).and_return(true)
    allow_any_instance_of(Portal).to receive(:freshid_phase3_check?).and_return(false)
    allow(Rails.env).to receive(:staging?).and_return(true)
    allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(true)
    stub_user = double('User', id: 1)
    allow(stub_user).to receive(:name).and_return('Test User')
    allow(stub_user).to receive(:make_current).and_return(true)
    allow(stub_user).to receive(:privilege?).with(:admin_tasks).and_return(false)
    allow(stub_user).to receive(:privilege?).with(anything).and_return(false)
    allow(stub_user).to receive(:get_freshid_user_tokens_from_cache).and_return(nil)
    allow(stub_user).to receive(:refresh_token).and_return(nil)
    allow(stub_user).to receive(:cache_freshid_user_tokens).and_return(nil)
    allow(stub_user).to receive(:analytics_disabled?).and_return(false)
    allow(stub_user).to receive(:email).and_return('test@example.com')
    allow(stub_user).to receive(:agent).and_return(nil)
    allow(stub_user).to receive(:agent?).and_return(false)
    allow(stub_user).to receive(:present?).and_return(true)
    allow(stub_user).to receive(:accessible_workspace_ids).and_return([])
    allow(stub_user).to receive(:time_zone).and_return('UTC')
    allow(User).to receive(:current).and_return(stub_user)
    allow_any_instance_of(Workspace).to receive(:enqueue_workspace_seed).and_return(true)
  end

  let(:account) { create_test_account }

  before { account.make_current }

  describe '#changes' do
    context 'when portal is not persisted' do
      it 'still runs per-field diff; configs differs from nil baseline vs in-memory default' do
        portal = Portal.new(name: 'Draft', account: account)
        expect(described_class.new(portal).changes).to eq({ configs: [nil, {}] })
      end
    end

    context 'when Account.current.portals.find_by returns nil' do
      it 'does not load @old_portal but still computes changes without raising' do
        portal = account.portals.create!(
          name: 'No Baseline Row',
          portal_url: "#{Faker::Internet.domain_name}.com",
          main_portal: false
        )
        portals_scope = account.portals
        allow(account).to receive(:portals).and_return(portals_scope)
        allow(portals_scope).to receive(:find_by).with(id: portal.id).and_return(nil)
        allow(Account).to receive(:current).and_return(account)

        snapshot = described_class.new(portal)
        expect(snapshot.instance_variable_get(:@old_portal)).to be_nil
        expect { snapshot.changes }.not_to raise_error
        expect(snapshot.changes).to be_a(Hash)
      end
    end

    context 'when portal is persisted with child records' do
      let(:portal) do
        account.portals.create!(
          name: 'Snapshot Portal',
          portal_url: "#{Faker::Internet.domain_name}.com",
          main_portal: false,
          preferences: { 'tab_color' => '#111111' },
          configs: { open_solutions: true }
        ).tap do |p|
          p.login_config&.update!(login_type: :all, login_configs: {}) || p.create_login_config!(login_type: :all, login_configs: {})
          p.create_whitelisted_ip!(enabled: false, ip_ranges: [{ 'start_ip' => '10.0.0.1', 'end_ip' => '10.0.0.2' }], applies_only_to_agents: false)
        end
      end

      it 'includes login_config when login fields differ (DB snapshot vs in-memory assign_attributes)' do
        portal.login_config.assign_attributes(login_type: :specific, login_configs: { 'user_ids' => [1] })

        snapshot = described_class.new(portal)
        expect(snapshot.changes[:login_config]).to eq([
          { login_type: 'all', login_configs: {} },
          { login_type: 'specific', login_configs: { 'user_ids' => [1] } }
        ])
      end

      it 'includes whitelisted_ip_ranges when ip_ranges differ' do
        portal.whitelisted_ip.assign_attributes(
          ip_ranges: [{ 'start_ip' => '192.168.0.1', 'end_ip' => '192.168.0.2' }]
        )

        snapshot = described_class.new(portal)
        expect(snapshot.changes[:whitelisted_ip_ranges]).to eq([
          [{ 'start_ip' => '10.0.0.1', 'end_ip' => '10.0.0.2' }],
          [{ 'start_ip' => '192.168.0.1', 'end_ip' => '192.168.0.2' }]
        ])
      end

      it 'includes preferences when preferences differ' do
        portal.assign_attributes(preferences: { 'tab_color' => '#222222' })

        snapshot = described_class.new(portal)
        expect(snapshot.changes[:preferences]).to eq([
          { 'tab_color' => '#111111' },
          { 'tab_color' => '#222222' }
        ])
      end

      it 'omits keys when old and new match' do
        snapshot = described_class.new(portal.reload)
        expect(snapshot.changes).not_to have_key(:login_config)
        expect(snapshot.changes).not_to have_key(:whitelisted_ip_ranges)
        expect(snapshot.changes).not_to have_key(:preferences)
        expect(snapshot.changes).not_to have_key(:configs)
      end

      it 'includes whitelisted_ip_enabled when enabled toggles' do
        portal.whitelisted_ip.assign_attributes(enabled: true, ip_ranges: [{ 'start_ip' => '10.0.0.1', 'end_ip' => '10.0.0.2' }])

        snapshot = described_class.new(portal)
        expect(snapshot.changes[:whitelisted_ip_enabled]).to eq([false, true])
      end

      it 'includes whitelisted_ip_applies_to_agents when that flag toggles' do
        portal.whitelisted_ip.assign_attributes(applies_only_to_agents: true)

        snapshot = described_class.new(portal)
        expect(snapshot.changes[:whitelisted_ip_applies_to_agents]).to eq([false, true])
      end

      it 'normalizes nil ip_ranges to [] and omits whitelisted_ip_ranges when still equal' do
        portal.reload
        portal.whitelisted_ip.update!(enabled: false, ip_ranges: [])
        portal.whitelisted_ip.assign_attributes(ip_ranges: nil)

        snapshot = described_class.new(portal)
        expect(snapshot.changes).not_to have_key(:whitelisted_ip_ranges)
      end

      it 'includes configs when old and new configs differ' do
        portal.assign_attributes(configs: { open_solutions: false })

        snapshot = described_class.new(portal)
        expect(snapshot.changes[:configs]).to eq([{ 'open_solutions' => true }, { 'open_solutions' => false }])
      end

      context 'when @old_portal is cleared after initialize (configs_changes safe navigation)' do
        it 'returns [nil, current configs] when old portal is nil but current has configs' do
          snapshot = described_class.new(portal)
          snapshot.instance_variable_set(:@old_portal, nil)
          expect(snapshot.send(:configs_changes)).to eq([nil, { 'open_solutions' => true }])
        end

        it 'returns [nil, {}] when old portal is nil and DB configs are nil (serialize reads as {})' do
          portal.update_column(:configs, nil)
          snapshot = described_class.new(portal.reload)
          snapshot.instance_variable_set(:@old_portal, nil)
          # configs_changes only skips when both sides are equal; nil != {} so a row is emitted.
          expect(snapshot.send(:configs_changes)).to eq([nil, {}])
        end
      end

    end

    context 'logo / fav_icon (central audit: DB snapshot vs in-memory portal)' do
      let(:portal) do
        account.portals.create!(
          name: 'Branding Portal',
          portal_url: "#{Faker::Internet.domain_name}.com",
          main_portal: false
        ).tap do |p|
          p.create_login_config!(login_type: :all, login_configs: {}) if p.login_config.blank?
        end
      end

      it 'sets logo when an unsaved logo replaces nothing in DB' do
        portal.reload
        portal.association(:logo).build(
          account_id: portal.account_id,
          content_file_name: 'new.png',
          content_content_type: 'image/png',
          content_file_size: 1
        )

        expect(described_class.new(portal).changes[:logo]).to be true
      end

      it 'sets logo when attachment content tracker fields change on current logo' do
        att = Helpdesk::Attachment.new(
          account_id: portal.account_id,
          attachable_id: portal.id,
          attachable_type: 'Portal',
          description: 'logo',
          content_file_name: 'a.png',
          content_content_type: 'image/png',
          content_file_size: 1
        )
        allow(att).to receive(:saved_changes).and_return({ 'content_file_name' => %w[a.png b.png] })
        portal.association(:logo).target = att
        portal.association(:logo).loaded!

        expect(described_class.new(portal).changes[:logo]).to be true
      end

      it 'does not set logo when there is no change vs DB snapshot' do
        expect(described_class.new(portal.reload).changes).not_to have_key(:logo)
      end

      it 'uses portal.fav_icon when fav_icon association is loaded (no unscoped lookup for current portal)' do
        portal.reload
        att = Helpdesk::Attachment.new(
          account_id: portal.account_id,
          attachable_id: portal.id,
          attachable_type: 'Portal',
          description: 'fav_icon',
          content_file_name: 'f.ico',
          content_content_type: 'image/x-icon',
          content_file_size: 1
        )
        portal.association(:fav_icon).target = att
        portal.association(:fav_icon).loaded!

        expect(described_class.new(portal).changes[:fav_icon]).to be true
      end

      it 'uses portal.logo when logo association is loaded (no unscoped lookup for current portal)' do
        portal.reload
        att = Helpdesk::Attachment.new(
          account_id: portal.account_id,
          attachable_id: portal.id,
          attachable_type: 'Portal',
          description: 'logo',
          content_file_name: 'in-memory.png',
          content_content_type: 'image/png',
          content_file_size: 1
        )
        portal.association(:logo).target = att
        portal.association(:logo).loaded!

        expect(described_class.new(portal).changes[:logo]).to be true
      end

      # logo_changes / fav_icon_changes OR short-circuits on @old_* != current before branding_*_reset_requested?,
      # so delete-flag coverage requires old and current to be the same attachment (or stubbed equal).

      describe 'portal_branding_delete_flag? and branding_*_reset_requested?' do
        it 'casts raw from @logo_delete when portal does not define logo_delete (instance_variable_get branch)' do
          portal.instance_variable_set(:@logo_delete, '1')
          snapshot = described_class.new(portal)

          expect(snapshot.send(:portal_branding_delete_flag?, :@logo_delete, :logo_delete)).to be true
        end

        it 'casts raw from logo_delete when portal responds to logo_delete (send branch)' do
          allow(portal).to receive(:logo_delete).and_return(true)
          snapshot = described_class.new(portal)

          expect(snapshot.send(:portal_branding_delete_flag?, :@logo_delete, :logo_delete)).to be true
        end

        it 'casts raw from @fav_icon_delete when portal does not define fav_icon_delete (instance_variable_get branch)' do
          portal.instance_variable_set(:@fav_icon_delete, '1')
          snapshot = described_class.new(portal)

          expect(snapshot.send(:portal_branding_delete_flag?, :@fav_icon_delete, :fav_icon_delete)).to be true
        end

        it 'casts raw from fav_icon_delete when portal responds to fav_icon_delete (send branch)' do
          allow(portal).to receive(:fav_icon_delete).and_return(true)
          snapshot = described_class.new(portal)

          expect(snapshot.send(:portal_branding_delete_flag?, :@fav_icon_delete, :fav_icon_delete)).to be true
        end

        it 'returns false from branding_logo_reset_requested? when @old_logo is blank (before portal_branding_delete_flag?)' do
          snapshot = described_class.new(portal.reload)
          snapshot.instance_variable_set(:@old_logo, nil)
          portal.instance_variable_set(:@logo_delete, true)

          expect(snapshot.send(:branding_logo_reset_requested?)).to be false
        end

        it 'returns false from branding_fav_icon_reset_requested? when @old_fav_icon is blank (before portal_branding_delete_flag?)' do
          snapshot = described_class.new(portal.reload)
          snapshot.instance_variable_set(:@old_fav_icon, nil)
          portal.instance_variable_set(:@fav_icon_delete, true)

          expect(snapshot.send(:branding_fav_icon_reset_requested?)).to be false
        end

        it 'sets logo when delete is requested and snapshot baseline matches current logo (reaches delete flag)' do
          portal.reload
          same_logo = instance_double(Helpdesk::Attachment, blank?: false)
          allow(same_logo).to receive(:saved_changes).and_return({})
          snapshot = described_class.new(portal)
          snapshot.instance_variable_set(:@old_logo, same_logo)
          allow(snapshot).to receive(:portal_logo_for_snapshot).with(portal).and_return(same_logo)
          portal.instance_variable_set(:@logo_delete, true)

          expect(snapshot.changes[:logo]).to be true
        end

        it 'sets fav_icon when delete is requested and snapshot baseline matches current fav_icon (reaches delete flag)' do
          portal.reload
          same_icon = instance_double(Helpdesk::Attachment, blank?: false)
          allow(same_icon).to receive(:saved_changes).and_return({})
          snapshot = described_class.new(portal)
          snapshot.instance_variable_set(:@old_fav_icon, same_icon)
          allow(snapshot).to receive(:portal_fav_icon_for_snapshot).with(portal).and_return(same_icon)
          portal.instance_variable_set(:@fav_icon_delete, true)

          expect(snapshot.changes[:fav_icon]).to be true
        end
      end
    end
  end
end
