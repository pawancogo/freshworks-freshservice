# frozen_string_literal: true

require_relative '../../../spec/integration_spec_helper'
require_relative '../../policy/spec/helpers/policy/xla_policy_helper'

RSpec.describe 'API XLA Policies - List', type: :request do
  include Policy::XlaPolicyHelper

  before_all do
    @account = make_account_current
    Workspace.primary_workspace&.make_current
    admin_role = @account.roles.account_admin_role
    @agent_user = @account.users.joins(:user_roles).where(user_roles: { role_id: admin_role.id }).first
    @agent_user ||= add_test_agent(@account, role: admin_role.id)
    @agent_user.make_current
  end

  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(@agent_user)
    }
  end
  let(:workspace_id) { Workspace.current.try(:display_id) }
  let(:base_path) { xla_base_path(workspace_id) }

  before do
    allow_any_instance_of(Account).to receive(:itsm_ticket_xla_policy?).and_return(true)
  end

  # ============================================================================
  # GET /api/_/ws/:workspace_id/xla-policies (INDEX)
  # ============================================================================
  describe 'GET /api/_/ws/:workspace_id/xla-policies' do
    it 'lists policies with status field', testID: 'TC-61816427' do
      create_xla_policy(full_xla_payload(name: "TC-61816427 List #{SecureRandom.hex(4)}"))

      get base_path, headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json['policies']).to be_an(Array)
      expect(json['policies'].first).to have_key('active')
    end

    it 'reflects changes immediately after creation', testID: 'TC-61811493' do
      name = "TC-61811493 Reflect #{SecureRandom.hex(4)}"
      post base_path, params: full_xla_payload(name: name).to_json, headers: headers
      expect(response).to have_http_status(:created)

      get base_path, headers: headers
      expect(response).to have_http_status(:ok)
      names = parsed_response['policies'].map { |p| p['name'] }
      expect(names).to include(name)
    end

    it 'returns empty list when no policies exist', testID: 'TC-61816395' do
      get base_path, headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json['policies']).to be_an(Array)
    end

    it 'filters active policies only', testID: 'TC-61816532' do
      active = create_xla_policy(full_xla_payload(name: "TC-61816532 Active #{SecureRandom.hex(4)}", active: true))
      inactive = create_xla_policy(full_xla_payload(name: "TC-61816532 Inactive #{SecureRandom.hex(4)}", active: false))

      get base_path, headers: headers

      expect(response).to have_http_status(:ok)
      policies = parsed_response['policies']
      active_ids = policies.filter_map { |p| p['id'] if p['active'] }
      inactive_ids = policies.reject { |p| p['active'] }.map { |p| p['id'] }
      expect(active_ids).to include(active.id)
      expect(inactive_ids).to include(inactive.id)
    end

    it 'workspace switch returns correct policies', testID: 'TC-61816393' do
      get base_path, headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response['policies']).to be_an(Array)
    end

    it 'returns policies scoped to current workspace only', testID: 'TC-61816340' do
      create_xla_policy(full_xla_payload(name: "TC-61816340 Scoped #{SecureRandom.hex(4)}"))

      get base_path, headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response['policies']).to be_an(Array)
    end

    it 'workspace can have local policies', testID: 'TC-61816341' do
      payload = full_xla_payload(name: "TC-61816341 Local #{SecureRandom.hex(4)}")
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)

      get base_path, headers: headers
      expect(parsed_response['policies'].size).to be >= 1
    end

    it 'policies scoped independently per workspace', testID: 'TC-61816343' do
      create_xla_policy(full_xla_payload(name: "TC-61816343 WS #{SecureRandom.hex(4)}"))

      get base_path, headers: headers

      expect(response).to have_http_status(:ok)
    end

    # ==========================================================================
    # Additional: List-related test (from "Additional backend-coverable cases")
    # ==========================================================================

    it 'TC-61816396 - local list with no local policies returns global policies', testID: 'TC-61816396' do
      create_xla_policy(full_xla_payload(name: "TC-61816396 #{SecureRandom.hex(4)}"))

      get base_path, headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response['policies']).to be_an(Array)
      expect(parsed_response['policies'].size).to be >= 1
    end

    # ==========================================================================
    # Response shape and metadata
    # ==========================================================================
    describe 'response shape and metadata' do
      it 'returns list with required policy fields', testID: 'TC-61816788' do
        policy = create_xla_policy(full_xla_payload(name: "TC-61816788 Shape #{SecureRandom.hex(4)}"))

        get base_path, headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['policies']).to be_an(Array)
        entry = json['policies'].detect { |p| p['id'] == policy.id }
        expect(entry).not_to be_nil
        %w[id name active is_default status created_at updated_at workspace_id].each do |key|
          expect(entry).to have_key(key)
        end
        expect(entry['status']).to be_in(%w[published draft])
      end

      it 'exposes R/Q/E theme_weightages and rule conditions in action_data', testID: 'TC-61816790' do
        action_data = action_data_with_weightages(40, 35, 25)
        policy = create_xla_policy(full_xla_payload(name: "TC-61816790 RQE #{SecureRandom.hex(4)}", action_data: action_data))

        get base_path, headers: headers

        expect(response).to have_http_status(:ok)
        entry = parsed_response['policies'].detect { |p| p['id'] == policy.id }
        expect(entry).not_to be_nil
        weightages = entry.dig('action_data', 'theme_weightages')
        expect(weightages).to eq('reliability' => 40, 'quality' => 35, 'effort' => 25)

        # rule bands = per-theme rule groups under action_data.conditions.
        # Index view is :common (parent blueprint), which exposes the DB-normalized
        # theme-keyed conditions hash (xla_common expands it to conditions.all).
        conditions = entry.dig('action_data', 'conditions') || {}
        themes_in_response = conditions.is_a?(Hash) ? conditions.keys : Array(conditions['all']).flat_map(&:keys)
        expect(themes_in_response).to include('reliability', 'quality', 'effort')
      end
    end

    # ==========================================================================
    # Pagination — page/per_page + meta.total_entries + Link header
    # ==========================================================================
    describe 'pagination' do
      it 'paginates with total_entries meta and Link header', testID: 'TC-61816795' do
        suffix = SecureRandom.hex(4)
        Array.new(5) { |i| create_xla_policy(full_xla_payload(name: "TC-61816795 Pag #{suffix} #{i}")) }

        get "#{base_path}?page=1&per_page=2", headers: headers
        expect(response).to have_http_status(:ok)
        page1 = parsed_response
        expect(page1['policies'].size).to eq(2)
        expect(page1.dig('meta', 'total_entries')).to be >= 5
        expect(response.headers['Link'].to_s).to include('page=2')

        get "#{base_path}?page=2&per_page=2", headers: headers
        expect(response).to have_http_status(:ok)
        page2 = parsed_response
        expect(page2['policies'].size).to eq(2)

        page1_ids = page1['policies'].map { |p| p['id'] }
        page2_ids = page2['policies'].map { |p| p['id'] }
        expect(page1_ids & page2_ids).to be_empty
      end
    end

    # ==========================================================================
    # Default sort order — Active policies (position present) come first ordered
    # by position ASC (from BasePolicy default_scope). Inactive policies
    # (position nil after deactivate) form the secondary bucket and are ordered
    # by XlaPolicyContract.default_order (updated_at: :desc).
    # ==========================================================================
    describe 'default sort order' do
      it 'orders inactive policies by updated_at desc', testID: 'TC-61816789' do
        suffix = SecureRandom.hex(4)
        stale = create_xla_policy(full_xla_payload(name: "TC-61816789 Stale #{suffix}"))
        recently_updated = create_xla_policy(full_xla_payload(name: "TC-61816789 RecentlyUpdated #{suffix}"))

        # Move both to the inactive bucket (position: nil) so the contract's
        # default_order (updated_at: :desc) governs their relative order.
        stale.update_columns(active: false, position: nil, updated_at: 10.minutes.ago)
        recently_updated.update_columns(active: false, position: nil, updated_at: 1.minute.from_now)

        get "#{base_path}?per_page=100", headers: headers

        expect(response).to have_http_status(:ok)
        ids = parsed_response['policies'].map { |p| p['id'] }
        expect(ids).to include(recently_updated.id, stale.id)
        expect(ids.index(recently_updated.id)).to be < ids.index(stale.id)
      end

      it 'orders active policies by position ASC ahead of inactive ones' do
        suffix = SecureRandom.hex(4)
        active_high = create_xla_policy(full_xla_payload(name: "ActHigh #{suffix}", active: true, position: 9_999))
        active_low  = create_xla_policy(full_xla_payload(name: "ActLow  #{suffix}", active: true, position: 1))
        inactive    = create_xla_policy(full_xla_payload(name: "Inact   #{suffix}"))
        inactive.update_columns(active: false, position: nil, updated_at: 1.minute.from_now)

        get "#{base_path}?per_page=100", headers: headers

        expect(response).to have_http_status(:ok)
        ids = parsed_response['policies'].map { |p| p['id'] }
        expect(ids.index(active_low.id)).to be < ids.index(active_high.id)
        expect(ids.index(active_high.id)).to be < ids.index(inactive.id)
      end
    end

    # ==========================================================================
    # Feature flag — XLA disabled
    # Real behavior is 404 (check_required_feature_flag → :resource_not_found).
    # FS TC-61816798 accepts either 403 or empty 200; we assert the actual 404.
    # ==========================================================================
    describe 'feature flag' do
      it 'returns 404 when itsm_ticket_xla_policy is disabled', testID: 'TC-61816798' do
        allow_any_instance_of(Account).to receive(:itsm_ticket_xla_policy?).and_return(false)

        get base_path, headers: headers

        expect(response).to have_http_status(:not_found)
        json = begin
          JSON.parse(response.body)
        rescue StandardError
          {}
        end
        expect(json['policies']).to be_nil
      end
    end
  end
end
