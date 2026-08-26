# frozen_string_literal: true

require_relative '../../integration_spec_helper'

# PayloadToS3 may PUT during enqueue; stub when exercising FreshPipe / Sidekiq client.
WebMock.stub_request(:any, %r{\Ahttps://staging-sidekiq-payload-us\.s3\.amazonaws\.com/}).to_return(
  status: 200,
  body: '',
  headers: {}
)

RSpec.describe 'Portal audit log central push', type: :request do
  include ActiveSupport::Testing::TimeHelpers
  include ContactFieldsHelper
  include Itil::ItilModuleHelper
  include Integration::Portal::PortalAuditLogCentralPushHelper

  let(:user) { User.find_by(email: 'sample@freshservice.com') }

  let(:headers) do
    { 'Content-Type' => 'application/json', 'Accept' => 'application/json' }
  end

  let(:account) { Account.current }

  before_all do
    make_account_current { setup_multiple_portals_account }
  end

  before { setup_portal_assumptions }

  def create_mapped_portal_via_api(portal_name:, portal_url:)
    create_portal_via_api(
      headers: headers,
      payload: portal_payload_for_all_workspaces(portal_name: portal_name, portal_url: portal_url)
    )
    expect(response).to have_http_status(:created)
    JSON.parse(response.body)['portal']
  end

  def create_specific_mapped_portal_via_api(portal_name:, portal_url:, workspace_ids:)
    create_portal_via_api(
      headers: headers,
      payload: portal_payload_for_specific_workspaces(
        portal_name: portal_name,
        portal_url: portal_url,
        workspace_ids: workspace_ids
      )
    )
    expect(response).to have_http_status(:created)
    JSON.parse(response.body)['portal']
  end

  def capture_fresh_pipe_enqueues
    fresh_pipe_payloads = []
    allow(LoadBalancedSidekiqWorker).to receive(:enqueue).and_wrap_original do |original, *args|
      if args[0] == FreshPipe
        fresh_pipe_payloads << args[1]
        nil
      else
        original.call(*args)
      end
    end
    fresh_pipe_payloads
  end

  def expect_central_actor_and_timestamp(central_params, actor_user = nil)
    actor_user ||= user
    actor = central_params[:actor_payload].symbolize_keys
    expect(actor[:id]).to eq(actor_user.id)
    expect(actor[:name]).to eq(actor_user.name)

    expect(central_params[:event_timestamp]).to be_present
    expect { Time.iso8601(central_params[:event_timestamp]) }.not_to raise_error
  end

  def portal_auth_headers(actor_user)
    headers.merge(
      'HTTP_COOKIE' => generate_cookie(actor_user),
      'Content-Type' => 'application/json',
      'Accept' => 'application/json'
    )
  end

  def update_portal_via_api_with_client_ip(portal_id:, headers:, payload:, client_ip: Integration::Portal::PortalAuditLogCentralPushHelper::DEFAULT_CLIENT_IP)
    hdrs = headers.dup
    hdrs['HTTP_COOKIE'] ||= generate_cookie(user)
    hdrs['Content-Type'] = 'application/json'
    put "/api/_/portals/#{portal_id}", params: payload, as: :json, headers: hdrs, env: { 'CLIENT_IP' => client_ip }
  end

  describe 'FreshPipe portal payloads (private API)' do
    before { stub_turbo_assets_request_path! }

    it 'Verify when new portal is created, audit log for portal creation is present with portal name and url details',
       testID: 'TC-61812290' do
      original_label = "Audit Portal #{SecureRandom.hex(4)}"
      portal_url = "#{SecureRandom.hex(4)}.example.com"
      new_name = "Renamed #{SecureRandom.hex(4)}"

      portal_json = create_mapped_portal_via_api(portal_name: original_label, portal_url: portal_url)
      portal_id = portal_json['id']
      stored_name = portal_json['name']
      stored_domain = portal_url.downcase

      fresh_pipe_payloads = capture_fresh_pipe_enqueues

      update_portal_via_api(
        portal_id: portal_id,
        headers: headers,
        payload: portal_patch_json(name: new_name)
      )
      expect(response).to have_http_status(:ok)

      update_push = find_fresh_pipe_portal_env(fresh_pipe_payloads) do |_p, mc|
        mc[:name] == [stored_name, new_name]
      end
      expect(update_push).to be_present, "expected a FreshPipe portal_update payload with name #{[stored_name, new_name].inspect}"

      central_params = fresh_pipe_env_params(update_push)
      model_changes = central_params[:central_changes][:model_changes].symbolize_keys

      expect(model_changes[:name]).to eq([stored_name, new_name])
      expect(central_params[:central_properties][:name]).to eq(new_name)
      expect(central_params[:central_properties][:portal_url].to_s).to include(stored_domain)

      expect_central_actor_and_timestamp(central_params)
    end

    # User A: seeded sample@. User B: admin on all workspaces incl. global (+Account#workspaces+, not +.visible+).
    describe 'TC-61812337' do
      before { @user_b_portal_audit = create_portal_audit_user_b! }

      it 'Verify audit log shows correct actor (user) who made the change',
         testID: 'TC-61812337' do
        user_a = User.find_by!(account_id: Account.current.id, email: 'sample@freshservice.com')
        user_b = @user_b_portal_audit.reload

        portal_json = create_mapped_portal_via_api(
          portal_name: "Actor Audit #{SecureRandom.hex(4)}",
          portal_url: "#{SecureRandom.hex(4)}.example.com"
        )
        portal_id = portal_json['id']
        stored_name = portal_json['name']
        new_name_by_a = "Renamed By A #{SecureRandom.hex(4)}"
        new_description_by_b = "Description by B #{SecureRandom.hex(4)}"

        fresh_pipe_payloads = capture_fresh_pipe_enqueues

        update_portal_via_api(
          portal_id: portal_id,
          headers: portal_auth_headers(user_a),
          payload: portal_patch_json(name: new_name_by_a)
        )
        expect(response).to have_http_status(:ok)

        update_portal_via_api(
          portal_id: portal_id,
          headers: portal_auth_headers(user_b),
          payload: portal_patch_json(name: new_name_by_a, description: new_description_by_b)
        )
        expect(response).to have_http_status(:ok)

        name_push = find_fresh_pipe_portal_env(fresh_pipe_payloads) do |_p, mc|
          mc[:name] == [stored_name, new_name_by_a]
        end
        expect(name_push).to be_present,
                             "expected portal_update with name change #{[stored_name, new_name_by_a].inspect}"

        expect_central_actor_and_timestamp(fresh_pipe_env_params(name_push), user_a)

        desc_push = find_fresh_pipe_portal_env(fresh_pipe_payloads) do |_p, mc|
          next unless mc[:description].is_a?(Array)

          mc[:description].last.to_s == new_description_by_b
        end
        expect(desc_push).to be_present,
                             "expected portal_update with description ending in #{new_description_by_b.inspect}"

        desc_central = fresh_pipe_env_params(desc_push)
        expect(desc_central[:central_changes][:model_changes].symbolize_keys[:description].last.to_s).to eq(new_description_by_b)
        expect_central_actor_and_timestamp(desc_central, user_b)
      end
    end

    it 'Verify audit log entries have correct timestamp', testID: 'TC-61812338' do
      portal_json = create_mapped_portal_via_api(
        portal_name: "Timestamp Audit #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      portal_id = portal_json['id']
      base_name = portal_json['name']

      assert_travelled_push = lambda do |at:, name:, prev_name:|
        travel_to at do
          fresh_pipe_payloads = capture_fresh_pipe_enqueues
          update_portal_via_api(portal_id: portal_id, headers: headers, payload: portal_patch_json(name: name))
          expect(response).to have_http_status(:ok)

          push = find_fresh_pipe_portal_env(fresh_pipe_payloads) { |_p, mc| mc[:name] == [prev_name, name] }
          expect(push).to be_present

          central_params = fresh_pipe_env_params(push)
          expect(central_params[:event_timestamp]).to eq(at.utc.iso8601(3))
          expect_central_actor_and_timestamp(central_params)
        end
      end

      first_at = Time.utc(2026, 3, 12, 14, 0, 0)
      first_name = 'Portal TS First Rename'
      assert_travelled_push.call(at: first_at, name: first_name, prev_name: base_name)

      second_at = Time.utc(2026, 3, 12, 18, 30, 45)
      second_name = 'Portal TS Second Rename'
      assert_travelled_push.call(at: second_at, name: second_name, prev_name: first_name)
    end

    it 'Verify audit log for portal name change',
       testID: 'TC-61812291' do
      portal_json = create_mapped_portal_via_api(
        portal_name: "Name Audit Portal #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      portal_id = portal_json['id']
      stored_name = portal_json['name']
      new_name = "Renamed Portal #{SecureRandom.hex(4)}"

      fresh_pipe_payloads = capture_fresh_pipe_enqueues

      update_portal_via_api(portal_id: portal_id, headers: headers, payload: portal_patch_json(name: new_name))
      expect(response).to have_http_status(:ok)

      name_change_push = find_fresh_pipe_portal_env(fresh_pipe_payloads) do |_p, mc|
        mc[:name] == [stored_name, new_name]
      end
      expect(name_change_push).to be_present,
                                  "expected a FreshPipe portal_update with name #{[stored_name, new_name].inspect}"

      central_params = fresh_pipe_env_params(name_change_push)
      model_changes = central_params[:central_changes][:model_changes].symbolize_keys

      expect(model_changes[:name]).to eq([stored_name, new_name])
      expect(central_params[:central_properties][:name]).to eq(new_name)

      expect_central_actor_and_timestamp(central_params)
    end

    it 'Verify audit log for IP restriction enabled',
       testID: 'TC-61812311' do
      test_account = account_with_whitelisted_ips_enabled
      portal_json = create_mapped_portal_via_api(
        portal_name: "IP Audit Portal #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      portal_id = portal_json['id']

      expect(test_account.portals.find(portal_id).whitelisted_ip).to be_blank
      fresh_pipe_payloads = capture_fresh_pipe_enqueues

      update_portal_via_api_with_client_ip(
        portal_id: portal_id,
        headers: headers,
        payload: portal_patch_json(
          name: portal_json['name'],
          whitelisted_ip: {
            enabled: true,
            applies_only_to_agents: false,
            ip_ranges: [Integration::Portal::PortalAuditLogCentralPushHelper::TRUSTED_LOCALHOST_IP_RANGE]
          }
        )
      )
      expect(response).to have_http_status(:ok)

      ip_push = find_fresh_pipe_portal_env(fresh_pipe_payloads) { |_p, mc| mc[:whitelisted_ip_enabled].present? }
      expect(ip_push).to be_present, 'expected a FreshPipe portal_update with whitelisted_ip_enabled in model_changes'

      central_params = fresh_pipe_env_params(ip_push)
      model_changes = central_params[:central_changes][:model_changes].symbolize_keys
      prior, current = model_changes[:whitelisted_ip_enabled]
      expect(current).to be true
      expect([false, nil]).to include(prior)

      expect_central_actor_and_timestamp(central_params)
    end

    it 'Verify audit log for IP restriction disabled',
       testID: 'TC-61812312' do
      test_account = account_with_whitelisted_ips_enabled
      portal_json = create_mapped_portal_via_api(
        portal_name: "IP Off Audit Portal #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      portal_id = portal_json['id']

      update_portal_via_api_with_client_ip(
        portal_id: portal_id,
        headers: headers,
        payload: portal_patch_json(
          name: portal_json['name'],
          whitelisted_ip: {
            enabled: true,
            applies_only_to_agents: false,
            ip_ranges: [Integration::Portal::PortalAuditLogCentralPushHelper::TRUSTED_LOCALHOST_IP_RANGE]
          }
        )
      )
      expect(response).to have_http_status(:ok)
      expect(test_account.portals.find(portal_id).whitelisted_ip).to be_present
      expect(test_account.portals.find(portal_id).whitelisted_ip.enabled).to be true

      fresh_pipe_payloads = capture_fresh_pipe_enqueues

      update_portal_via_api(
        portal_id: portal_id,
        headers: headers,
        payload: portal_patch_json(name: portal_json['name'], whitelisted_ip: { enabled: false })
      )
      expect(response).to have_http_status(:ok)

      ip_push = find_fresh_pipe_portal_env(fresh_pipe_payloads) do |_p, mc|
        mc[:whitelisted_ip_enabled] == [true, false]
      end
      expect(ip_push).to be_present, 'expected a FreshPipe portal_update with whitelisted_ip_enabled [true, false]'

      central_params = fresh_pipe_env_params(ip_push)
      expect(central_params[:central_changes][:model_changes].symbolize_keys[:whitelisted_ip_enabled]).to eq([true, false])

      expect_central_actor_and_timestamp(central_params)
    end

    it 'Verify when new portal is created, audit log for workspace mapping is present with details of mapped workspace',
       testID: 'TC-61812289' do
      fresh_pipe_payloads = capture_fresh_pipe_enqueues

      create_mapped_portal_via_api(
        portal_name: "Workspace Map Portal #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )

      mapping_push = find_fresh_pipe_portal_env(fresh_pipe_payloads, payload_type: nil) do |_p, mc|
        mc[:workspace_display_ids].present?
      end
      expect(mapping_push).to be_present, 'expected a FreshPipe Portal payload with workspace_display_ids (workspace mapping)'

      central_params = fresh_pipe_env_params(mapping_push)
      model_changes = central_params[:central_changes][:model_changes].symbolize_keys

      expect(model_changes[:workspace_display_ids]).to eq([[], [global_workspace_id]])
      expect(model_changes.keys).to eq([:workspace_display_ids])

      expect_central_actor_and_timestamp(central_params)
    end

    it 'Verify audit log for portal creation with All Workspaces mapping', testID: 'TC-61812342' do
      portal_url = "#{SecureRandom.hex(4)}.example.com"
      stored_domain = portal_url.downcase
      gid = global_workspace_id

      fresh_pipe_payloads = capture_fresh_pipe_enqueues

      portal_json = create_mapped_portal_via_api(
        portal_name: "All Workspaces Create #{SecureRandom.hex(4)}",
        portal_url: portal_url
      )
      persisted_name = portal_json['name']

      creation_push = find_fresh_pipe_portal_env(fresh_pipe_payloads, payload_type: 'portal_create') do |p, _mc|
        p[:central_properties].to_h.symbolize_keys[:name].to_s == persisted_name.to_s
      end
      expect(creation_push).to be_present, 'expected FreshPipe portal_create for new portal (portal creation log)'

      creation_params = fresh_pipe_env_params(creation_push)
      cprops = creation_params[:central_properties].to_h.symbolize_keys
      expect(cprops[:name].to_s).to eq(persisted_name.to_s)
      expect(cprops[:portal_url].to_s).to include(stored_domain)

      mc_create = fresh_pipe_model_changes(creation_params)
      expect(mc_create[:name].last.to_s).to eq(persisted_name.to_s)
      expect(mc_create[:portal_url].last.to_s).to include(stored_domain)

      mapping_push = find_fresh_pipe_portal_env(fresh_pipe_payloads, payload_type: nil) do |_p, mc|
        mc[:workspace_display_ids] == [[], [gid]]
      end
      expect(mapping_push).to be_present, 'expected FreshPipe payload with all-workspaces mapping (workspace mapping log)'

      mapping_params = fresh_pipe_env_params(mapping_push)
      expect(mapping_params[:central_changes][:model_changes].symbolize_keys[:workspace_display_ids]).to eq([[], [gid]])

      expect_central_actor_and_timestamp(creation_params)
      expect_central_actor_and_timestamp(mapping_params)
    end

    it 'Verify audit log for portal creation with Specific Workspace(s) mapping', testID: 'TC-61812343' do
      portal_url = "#{SecureRandom.hex(4)}.example.com"
      stored_domain = portal_url.downcase

      extra_ws = create_active_legal_workspace!(account, name: "Spec Create WS #{SecureRandom.hex(4)}")
      specific_ids = [primary_workspace_id, extra_ws.display_id]
      specific_ids_sorted = specific_ids.sort

      fresh_pipe_payloads = capture_fresh_pipe_enqueues

      portal_json = create_specific_mapped_portal_via_api(
        portal_name: "Specific WS Create #{SecureRandom.hex(4)}",
        portal_url: portal_url,
        workspace_ids: specific_ids
      )
      persisted_name = portal_json['name']

      creation_push = find_fresh_pipe_portal_env(fresh_pipe_payloads, payload_type: 'portal_create') do |p, _mc|
        p[:central_properties].to_h.symbolize_keys[:name].to_s == persisted_name.to_s
      end
      expect(creation_push).to be_present, 'expected FreshPipe portal_create for new portal (portal creation log)'

      creation_params = fresh_pipe_env_params(creation_push)
      cprops = creation_params[:central_properties].to_h.symbolize_keys
      expect(cprops[:name].to_s).to eq(persisted_name.to_s)
      expect(cprops[:portal_url].to_s).to include(stored_domain)

      mc_create = fresh_pipe_model_changes(creation_params)
      expect(mc_create[:name].last.to_s).to eq(persisted_name.to_s)
      expect(mc_create[:portal_url].last.to_s).to include(stored_domain)

      mapping_push = find_fresh_pipe_portal_env(fresh_pipe_payloads, payload_type: nil) do |_p, mc|
        mc[:workspace_display_ids] == [[], specific_ids_sorted]
      end
      expect(mapping_push).to be_present, 'expected FreshPipe payload with specific-workspaces mapping (workspace mapping log)'

      mapping_params = fresh_pipe_env_params(mapping_push)
      expect(mapping_params[:central_changes][:model_changes].symbolize_keys[:workspace_display_ids]).to eq([[], specific_ids_sorted])

      mapped_by_display_id = account.workspaces.where(display_id: specific_ids_sorted).index_by(&:display_id)
      expect(mapped_by_display_id.keys.sort).to eq(specific_ids_sorted)
      expect(mapped_by_display_id[extra_ws.display_id].name).to eq(extra_ws.name)

      expect_central_actor_and_timestamp(creation_params)
      expect_central_actor_and_timestamp(mapping_params)
    end

    it 'Verify audit log for workspace mapping change - All Workspaces to Specific Workspace(s)',
       testID: 'TC-61812293' do
      extra_ws = create_active_legal_workspace!(account, name: "Map Audit WS #{SecureRandom.hex(4)}")
      specific_ids = [primary_workspace_id, extra_ws.display_id]
      specific_ids_sorted = specific_ids.sort
      gid = global_workspace_id

      portal_json = create_mapped_portal_via_api(
        portal_name: "All Then Specific #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      portal_id = portal_json['id']

      fresh_pipe_payloads = capture_fresh_pipe_enqueues

      update_portal_via_api(
        portal_id: portal_id,
        headers: headers,
        payload: {
          portal: {
            name: portal_json['name'],
            mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC,
            workspace_display_ids: specific_ids
          }
        }
      )
      expect(response).to have_http_status(:ok)

      mapping_push = find_fresh_pipe_portal_env(fresh_pipe_payloads) do |_p, mc|
        next if mc[:workspace_display_ids].blank?

        mc[:workspace_display_ids] == [[gid], specific_ids_sorted]
      end
      expect(mapping_push).to be_present,
                              "expected portal_update with workspace_display_ids #{[[gid], specific_ids_sorted].inspect}"

      central_params = fresh_pipe_env_params(mapping_push)
      model_changes = central_params[:central_changes][:model_changes].symbolize_keys

      expect(model_changes[:workspace_display_ids]).to eq([[gid], specific_ids_sorted])
      expect(model_changes.keys).to eq([:workspace_display_ids])

      expect_central_actor_and_timestamp(central_params)
    end

    it 'Verify audit log for workspace mapping change - Specific Workspace(s) to All Workspaces',
       testID: 'TC-61812294' do
      specific_ids = [primary_workspace_id]

      portal_json = create_specific_mapped_portal_via_api(
        portal_name: "Specific Then All #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com",
        workspace_ids: specific_ids
      )
      portal_id = portal_json['id']

      fresh_pipe_payloads = capture_fresh_pipe_enqueues

      update_portal_via_api(portal_id: portal_id, headers: headers, payload: portal_patch_json(name: portal_json['name']))
      expect(response).to have_http_status(:ok)

      expected_transition = [specific_ids.sort, [global_workspace_id]]
      mapping_push = find_fresh_pipe_portal_env(fresh_pipe_payloads) do |_p, mc|
        next if mc[:workspace_display_ids].blank?

        mc[:workspace_display_ids] == expected_transition
      end
      expect(mapping_push).to be_present,
                              "expected portal_update with workspace_display_ids #{expected_transition.inspect}"

      central_params = fresh_pipe_env_params(mapping_push)
      model_changes = central_params[:central_changes][:model_changes].symbolize_keys

      expect(model_changes[:workspace_display_ids]).to eq(expected_transition)
      expect(model_changes.keys).to eq([:workspace_display_ids])

      expect_central_actor_and_timestamp(central_params)
    end
  end
end
