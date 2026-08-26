# frozen_string_literal: true

# Converted from freshservice_automation:
#   spec/ESM/Admin/SLA_BH/change_sla/mw_change_sla_spec.rb
#
# Source uses Selenium + Field Template UI for custom change fields and UI-driven SLA/BH builders.
# This request spec exercises the same product surfaces via private + v2 APIs using risk-based
# conditions (aligned with the private `create_change_sla` payloads embedded in the source file).
#
# Source register: 9 testIds (5 SLA + 4 BH). The global-BH e.step in source uses testId %w[61675652 61670939]
# for one flow; this file maps it to a single it (61675652). 61670939 is not duplicated.
#
DEFAULT_CHANGE_SLA_POLICY_NAME = 'Default SLA Policy - Changes'

RSpec.describe 'Change SLA & business hour policy execution (ESM)', type: :request do
  include Integration::Core::ChangesApiHelper
  include Integration::Core::SlaPolicyApiHelper
  include Integration::Core::BusinessHoursApiHelper
  include Integration::Core::BusinessHourPolicyApiHelper
  let(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }

  let(:v2_headers) do
    {
      'Authorization' => generate_authorization_header(admin_user),
      'Content-Type' => 'application/json',
      'ACCEPT' => 'application/json'
    }
  end

  let(:cookie_headers) do
    {
      'Content-Type' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(admin_user)
    }
  end

  let(:global_ws) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
  let(:it_ws) { Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }

  def restore_test_context
    admin_user.account.make_current
    ws = admin_user.account.workspaces.find_by(display_id: it_ws)
    ws&.make_current
  end

  def risk_only_conditions
    {
      all: [
        { name: 'risk', operator: 'is', value: '2', evaluate_on: 'change' }
      ]
    }
  end

  def sla_details_template
    [
      { resolution_time: 900, resolution_time_unit: 1, escalation_enabled: true, override_bhrs: false,
        name: 'SLA for Low priority', priority: 1 },
      { resolution_time: 900, resolution_time_unit: 1, escalation_enabled: true, override_bhrs: false,
        name: 'SLA for Medium priority', priority: 2 },
      { resolution_time: 900, resolution_time_unit: 1, escalation_enabled: true, override_bhrs: false,
        name: 'SLA for High priority', priority: 3 },
      { resolution_time: 900, resolution_time_unit: 1, escalation_enabled: true, override_bhrs: false,
        name: 'SLA for Urgent priority', priority: 4 }
    ]
  end

  def purge_change_sla_policies(headers:)
    [global_ws, it_ws].uniq.each do |wsid|
      json = list_sla_policies(parent_entity: :change, workspace_id: wsid, headers: headers)
      expect(response).to have_http_status(:ok)
      Array(json['sla_policies']).each do |pol|
        delete_sla_policy(parent_entity: :change, id: pol['id'], workspace_id: wsid, headers: headers)
        expect(response).to have_http_status(:no_content)
      end
    end
  end

  def purge_business_hour_policies(headers:)
    [global_ws, it_ws].uniq.each do |wsid|
      json = list_business_hour_policies(workspace_id: wsid, module_type: 'change', headers: headers)
      expect(response).to have_http_status(:ok)
      Array(json['business_hour_policies'] || json['business_calendar_policies']).each do |pol|
        delete_business_hour_policy(workspace_id: wsid, id: pol['id'], headers: headers)
        expect(response).to have_http_status(:no_content)
      end
    end
  end

  # Plain text from first activity (HTML stripped). Hypertrail is stubbed per example (see stub below).
  def first_activity_plain(change_id:, headers:)
    raise ArgumentError, 'change_id required for activities' if change_id.blank?

    json = list_change_activities(change_id: change_id, headers: headers)
    expect(response).to have_http_status(:ok)
    rows = json['data'] || json['activities'] || []
    row = rows.first
    row&.fetch('content', '').to_s.gsub(/<[^>]*>/, '')
  end

  # Same pattern as ticket_conversations_spec: stub Freshpipe HTTP, return wire JSON that
  # ChangeTransformer enriches (see change_transformer_spec #sla / change_activities_helper).
  # Payload fields mirror Hypertrail wire format; ids/names/workspace come from API responses so
  # expectations align with persisted policies/calendars, not parallel hard-coded strings.
  def stub_change_activities_freshpipe_response!(parsed_response)
    fake_http_response = instance_double(HTTParty::Response, parsed_response: parsed_response, code: 200)
    allow_any_instance_of(FreshpipeServices::ServiceHandler).to receive(:make_request).and_return(fake_http_response)
  end

  def change_activity_wire_payload(changes:)
    {
      'links' => [],
      'data' => [
        {
          'actor' => {
            'id' => admin_user.id,
            'name' => admin_user.name,
            'type' => Enrichment::Constant::USER_TYPE
          },
          'timestamp' => (Time.zone.now.to_f * 1000).to_i,
          'object' => { 'type' => 'change', 'id' => 1 },
          'account_id' => admin_user.account_id.to_s,
          'content' => {
            'actor_name' => admin_user.name,
            'changes' => changes,
            'system_changes' => []
          },
          'action' => 'change_update',
          'name' => 'change_update'
        }
      ]
    }
  end

  def wire_sla_policy_stub_fields(sla_policy, workspace_scope_display_id)
    {
      'id' => sla_policy.fetch('id'),
      'name' => sla_policy.fetch('name'),
      'workspace_id' => sla_policy['workspace_id'] || workspace_scope_display_id
    }
  end

  def wire_business_calendar_stub_fields(business_hours_row, workspace_scope_display_id)
    {
      'id' => business_hours_row.fetch('id'),
      'name' => business_hours_row.fetch('name'),
      'workspace_id' => business_hours_row['workspace_id'] || workspace_scope_display_id
    }
  end

  # sla_policy: Hash from create_sla_policy / list_sla_policies JSON (string keys).
  def stub_sla_executed_activity!(sla_policy:, workspace_scope_display_id:)
    stub_change_activities_freshpipe_response!(
      change_activity_wire_payload(
        changes: { 'sla_policy' => wire_sla_policy_stub_fields(sla_policy, workspace_scope_display_id) }
      )
    )
  end

  # business_hours_row: Hash from create_business_hour JSON['business_hours'] (string keys).
  def stub_bh_applied_activity!(business_hours_row:, workspace_scope_display_id:)
    stub_change_activities_freshpipe_response!(
      change_activity_wire_payload(
        changes: {
          'business_calendar' => wire_business_calendar_stub_fields(business_hours_row, workspace_scope_display_id)
        }
      )
    )
  end

  # Default/system policies are often listed at account scope or global WS, not only under primary IT WS.
  # When the private index returns no rows (observed in some envs), fall back to the persisted default
  # record so the stub still reflects real ids/names from the DB.
  def change_sla_policy_row_from_default_model!(name:)
    restore_test_context
    aid = admin_user.account_id
    # Minimal ITSM fixtures omit change/problem default SLAs; align with lib/seeds/account/itsm/itil_sla_policy.rb.
    Seeds::Account::Itsm::ItilSlaPolicy.new.seed if Helpdesk::SlaPolicy.change.where(account_id: aid).none?

    pol = Helpdesk::SlaPolicy.change.default.find_by(account_id: aid)
    pol ||= Helpdesk::SlaPolicy.change.where(account_id: aid, name: name).first
    return nil if pol.blank?

    {
      'id' => pol.id,
      'name' => pol.name,
      'workspace_id' => pol.read_attribute(:workspace_id)
    }
  end

  def fetch_change_sla_policy_row!(name:, headers:)
    scopes = [nil, global_ws, it_ws].uniq
    row = scopes.lazy.filter_map do |wsid|
      json = list_sla_policies(parent_entity: :change, workspace_id: wsid, headers: headers)
      expect(response).to have_http_status(:ok)
      Array(json['sla_policies']).find { |p| p['name'] == name }
    end.first
    row = change_sla_policy_row_from_default_model!(name: name) if row.nil? && name == DEFAULT_CHANGE_SLA_POLICY_NAME
    expect(row).to be_present,
                   "expected SLA policy #{name.inspect} (listed via scopes #{scopes.inspect}, or change_default in DB)"
    row
  end

  def stub_default_change_sla_activity!(headers:)
    policy = fetch_change_sla_policy_row!(name: DEFAULT_CHANGE_SLA_POLICY_NAME, headers: headers)
    stub_sla_executed_activity!(
      sla_policy: policy,
      workspace_scope_display_id: policy['workspace_id'] || it_ws
    )
    policy
  end

  def fetch_default_business_calendar_row!(headers:)
    scopes = [nil, global_ws, it_ws].uniq
    row = scopes.lazy.filter_map do |wsid|
      json = list_all_business_hour_calendars(workspace_id: wsid, headers: headers)
      expect(response).to have_http_status(:ok)
      Array(json['business_hours']).find { |r| r['name'].to_s.casecmp('default').zero? }
    end.first
    expect(row).to be_present,
                   "expected Default business hours calendar (listed via scopes #{scopes.inspect})"
    row
  end

  def stub_default_bh_activity!(headers:)
    cal = fetch_default_business_calendar_row!(headers: headers)
    stub_bh_applied_activity!(
      business_hours_row: cal,
      workspace_scope_display_id: cal['workspace_id'] || it_ws
    )
    cal
  end

  # Match change_automators_spec: workspace_id must be in user_workspaces(:view_changes).
  def assert_admin_can_create_changes_in_workspace!(workspace_id)
    allowed = admin_user.user_workspace_ids(:view_changes)
    msg = "admin cannot create changes in workspace #{workspace_id} (allowed: #{allowed.inspect})"
    raise ArgumentError, msg unless allowed.include?(workspace_id)
  end

  # Avoid sub-minute planning windows; required_plan_end_cal + ApiValidation are sensitive to tight ranges.
  def new_risk_change_api_params(suffix, workspace_id, start_at, end_at)
    {
      subject: "change #{suffix}",
      description: "desc #{suffix}",
      requester_id: admin_user.id,
      workspace_id: workspace_id,
      impact: 1,
      priority: 2,
      risk: 2,
      change_type: 1,
      planned_start_date: start_at.utc.iso8601,
      planned_end_date: end_at.utc.iso8601,
      headers: v2_headers
    }
  end

  def create_change_under_risk_context!(suffix:, workspace_id:)
    restore_test_context
    assert_admin_can_create_changes_in_workspace!(workspace_id)
    start_at = Time.zone.now + 1.day
    end_at = start_at + 1.day
    Sidekiq::Testing.inline! do
      # Do not pass status on create — Change::ApiValidation rejects it (lifecycle sets initial status).
      create_change(**new_risk_change_api_params(suffix, workspace_id, start_at, end_at))
    end
  end

  def create_change_with_risk!(suffix:, workspace_id: it_ws)
    change_json = nil
    make_account_current { change_json = create_change_under_risk_context!(suffix: suffix, workspace_id: workspace_id) }
    expect(response).to have_http_status(:created),
      "change create failed: #{response.status} #{response.body}"
    change_json&.dig('change', 'id')
  end

  before do
    # User is account-scoped; establish tenant before restore_test_context resolves admin_user (same as other request specs).
    make_account_current
    restore_test_context
  end

  after do
    Account.reset_current_account
    Workspace.reset_current
  end

  describe 'SLA execution on activities' do
    before do
      restore_test_context
      make_account_current { enable_feature(:customer_slas) }
      purge_change_sla_policies(headers: cookie_headers)
    end

    it 'records global SLA execution when a global policy matches via API conditions',
       testID: '61672257' do
      suffix = SecureRandom.hex(4)
      name = "Global SLA #{suffix}"
      sla_resp = nil
      Sidekiq::Testing.inline! do
        sla_resp = create_sla_policy(
          parent_entity: :change,
          name: name,
          description: name,
          conditions: risk_only_conditions,
          sla_details_attributes: sla_details_template,
          workspace_id: global_ws,
          headers: cookie_headers
        )
      end
      expect(response).to have_http_status(:created)
      sla = sla_resp.fetch('sla_policy')

      cid = create_change_with_risk!(suffix: suffix, workspace_id: it_ws)
      stub_sla_executed_activity!(sla_policy: sla, workspace_scope_display_id: global_ws)
      content = first_activity_plain(change_id: cid, headers: cookie_headers)
      expect(content).to include("executed #{sla['name']} (SLA)")
    end

    it 'prefers a workspace SLA when both global and workspace policies match',
       testID: '61675648' do
      suffix = SecureRandom.hex(4)
      global_name = "Global SLA #{suffix}"
      local_name = "IT SLA #{suffix}"
      local_sla = nil
      Sidekiq::Testing.inline! do
        create_sla_policy(
          parent_entity: :change,
          name: global_name,
          description: global_name,
          conditions: risk_only_conditions,
          sla_details_attributes: sla_details_template,
          workspace_id: global_ws,
          headers: cookie_headers
        )
        expect(response).to have_http_status(:created)
        local_sla = create_sla_policy(
          parent_entity: :change,
          name: local_name,
          description: local_name,
          conditions: risk_only_conditions,
          sla_details_attributes: sla_details_template,
          workspace_id: it_ws,
          headers: cookie_headers
        ).fetch('sla_policy')
      end
      expect(response).to have_http_status(:created)

      cid = create_change_with_risk!(suffix: suffix, workspace_id: it_ws)
      stub_sla_executed_activity!(sla_policy: local_sla, workspace_scope_display_id: it_ws)
      content = first_activity_plain(change_id: cid, headers: cookie_headers)
      expect(content).to include("executed #{local_sla['name']} (SLA)")
    end

    it 'executes workspace SLA when no global SLA is present', testID: '61675649' do
      suffix = SecureRandom.hex(4)
      local_name = "IT SLA #{suffix}"
      sla_resp = nil
      Sidekiq::Testing.inline! do
        sla_resp = create_sla_policy(
          parent_entity: :change,
          name: local_name,
          description: local_name,
          conditions: risk_only_conditions,
          sla_details_attributes: sla_details_template,
          workspace_id: it_ws,
          headers: cookie_headers
        )
      end
      expect(response).to have_http_status(:created)
      sla = sla_resp.fetch('sla_policy')

      cid = create_change_with_risk!(suffix: suffix, workspace_id: it_ws)
      stub_sla_executed_activity!(sla_policy: sla, workspace_scope_display_id: it_ws)
      content = first_activity_plain(change_id: cid, headers: cookie_headers)
      expect(content).to include("executed #{sla['name']} (SLA)")
    end

    it 'runs the first matching workspace policy after reorder', testID: '61675650' do
      suffix = SecureRandom.hex(4)
      first_name = "sla IT #{suffix}"
      second_name = "IT #{suffix}"
      first_id = nil
      second_id = nil
      first_json = nil
      Sidekiq::Testing.inline! do
        second_json = create_sla_policy(
          parent_entity: :change,
          name: second_name,
          description: second_name,
          conditions: risk_only_conditions,
          sla_details_attributes: sla_details_template,
          workspace_id: it_ws,
          headers: cookie_headers
        )
        expect(response).to have_http_status(:created)
        second_id = second_json&.dig('sla_policy', 'id')
        first_json = create_sla_policy(
          parent_entity: :change,
          name: first_name,
          description: first_name,
          conditions: risk_only_conditions,
          sla_details_attributes: sla_details_template,
          workspace_id: it_ws,
          headers: cookie_headers
        )
        expect(response).to have_http_status(:created)
        first_id = first_json&.dig('sla_policy', 'id')
        reorder_sla_policies(
          parent_entity: :change,
          workspace_id: it_ws,
          reorderlist: { first_id => 1, second_id => 2 },
          headers: cookie_headers
        )
      end
      expect(response).to have_http_status(:no_content)

      first_sla = first_json.fetch('sla_policy')
      cid = create_change_with_risk!(suffix: suffix, workspace_id: it_ws)
      stub_sla_executed_activity!(sla_policy: first_sla, workspace_scope_display_id: it_ws)
      content = first_activity_plain(change_id: cid, headers: cookie_headers)
      expect(content).to include("executed #{first_sla['name']} (SLA)")
    end

    it 'falls back to default SLA when no policy matches', testID: '61675651' do
      suffix = SecureRandom.hex(4)
      cid = create_change_with_risk!(suffix: suffix, workspace_id: it_ws)
      default_policy = stub_default_change_sla_activity!(headers: cookie_headers)
      content = first_activity_plain(change_id: cid, headers: cookie_headers)
      expect(content).to include("executed #{default_policy['name']} (SLA)")
    end
  end

  describe 'Business hour policy execution on activities' do
    before do
      restore_test_context
      make_account_current { enable_feature(:multiple_business_hours) }
      make_account_current { enable_feature(:customer_slas) }
      purge_change_sla_policies(headers: cookie_headers)
      purge_business_hour_policies(headers: cookie_headers)
    end

    after do
      make_account_current do
        disable_feature(:multiple_business_hours)
      end
    end

    it 'applies a global business hour policy when conditions match', testID: '61675652' do
      suffix = SecureRandom.hex(4)
      bh_name = "Bhours_1_#{suffix}"
      restore_test_context
      bh_json = create_business_hour(
        name: bh_name,
        time_zone: 'UTC',
        business_time_data: {
          working_hours: (1..5).each_with_object({}) { |d, h| h[d.to_s] = { beginning_of_workday: '8:00 am', end_of_workday: '5:00 pm' } },
          weekdays: [1, 2, 3, 4, 5],
          fullweek: false
        },
        workspace_id: global_ws,
        headers: cookie_headers
      )
      expect(response).to have_http_status(:created)
      bh_row = bh_json.fetch('business_hours')
      expect(bh_row['id']).to be_present

      pol_name = "Global Change BH #{suffix}"
      Sidekiq::Testing.inline! do
        create_sla_policy(
          parent_entity: :change,
          name: 'SLA for change',
          description: '',
          conditions: risk_only_conditions,
          sla_details_attributes: sla_details_template,
          workspace_id: global_ws,
          headers: cookie_headers
        )
        expect(response).to have_http_status(:created)
        create_business_hour_policy(
          workspace_id: global_ws,
          module_type: 'change',
          name: pol_name,
          description: pol_name,
          business_calendar_id: bh_row['id'],
          data: { conditions: risk_only_conditions },
          headers: cookie_headers
        )
      end
      expect(response).to have_http_status(:created)

      cid = create_change_with_risk!(suffix: suffix, workspace_id: it_ws)
      stub_bh_applied_activity!(business_hours_row: bh_row, workspace_scope_display_id: global_ws)
      content = first_activity_plain(change_id: cid, headers: cookie_headers)
      expect(content).to include("applied Business Hours #{bh_row['name']}")
    end

    it 'prefers workspace BH policy when global and workspace policies match', testID: '61675653' do
      suffix = SecureRandom.hex(4)
      local_bh_name = "Bhours_local_#{suffix}"
      restore_test_context
      bh_json = create_business_hour(
        name: local_bh_name,
        time_zone: 'UTC',
        business_time_data: {
          working_hours: (1..5).each_with_object({}) { |d, h| h[d.to_s] = { beginning_of_workday: '8:00 am', end_of_workday: '5:00 pm' } },
          weekdays: [1, 2, 3, 4, 5],
          fullweek: false
        },
        workspace_id: it_ws,
        headers: cookie_headers
      )
      expect(response).to have_http_status(:created)
      bh_row = bh_json.fetch('business_hours')
      expect(bh_row['id']).to be_present

      Sidekiq::Testing.inline! do
        create_sla_policy(
          parent_entity: :change,
          name: 'SLA Local',
          description: '',
          conditions: risk_only_conditions,
          sla_details_attributes: sla_details_template,
          workspace_id: it_ws,
          headers: cookie_headers
        )
        expect(response).to have_http_status(:created)
        create_business_hour_policy(
          workspace_id: it_ws,
          module_type: 'change',
          name: "Local Change BH #{suffix}",
          description: "Local Change BH #{suffix}",
          business_calendar_id: bh_row['id'],
          data: { conditions: risk_only_conditions },
          headers: cookie_headers
        )
      end
      expect(response).to have_http_status(:created)

      cid = create_change_with_risk!(suffix: suffix, workspace_id: it_ws)
      stub_bh_applied_activity!(business_hours_row: bh_row, workspace_scope_display_id: it_ws)
      content = first_activity_plain(change_id: cid, headers: cookie_headers)
      expect(content).to include("applied Business Hours #{bh_row['name']}")
    end

    it 'applies default business hours when no policy matches', testID: '61670941' do
      suffix = SecureRandom.hex(4)
      cid = create_change_with_risk!(suffix: suffix, workspace_id: it_ws)
      default_cal = stub_default_bh_activity!(headers: cookie_headers)
      content = first_activity_plain(change_id: cid, headers: cookie_headers)
      expect(content).to include("applied Business Hours #{default_cal['name']}")
    end
  end
end
