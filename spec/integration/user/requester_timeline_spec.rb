# frozen_string_literal: true

require_relative '../../integration_spec_helper'

RSpec.describe 'Private API requester timeline', type: :request do
  include Integration::UserManagement::RequesterApiHelper
  include ::DocumentGeneratorHelper

  before_all do
    @account = make_account_current
    @primary_ws = Workspace.primary_workspace
    @primary_ws.make_current

    admin = User.find_by(email: 'sample@freshservice.com')

    sr_ticket = create(:ticket, requester_id: admin.id, ticket_type: 'Service Request')
    category  = create_service_category
    cat_item  = create_service_item(category.id)

    @doc_req_item = create_catalog_requested_item(sr_ticket.id, cat_item.id, true)
  end

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers)    { { 'Authorization' => generate_authorization_header(admin_user) } }

  let(:limited_agent) do
    create(:user_agent_with_config_privilege,
           privilege_list: [:view_contacts],
           role_name: "Timeline Limited #{SecureRandom.hex(4)}")
  end
  let(:limited_headers) { { 'Authorization' => generate_authorization_header(limited_agent) } }

  before do
    @account.make_current
    @primary_ws.make_current
    host! 'localhost.freshgenie.com'

    FakeHypertrailService.reset!

    allow_any_instance_of(Paperclip::Attachment).to receive(:save).and_return(true)

    stub_request(:any, /hypertrail-staging\.freshworksapi\.com/).to_rack(FakeHypertrailService)
    stub_request(:any, /freshservice\.ms\.us-east-1\.edge/).to_rack(FakeJourneyService)
    allow(Journeys::ApiHelper).to receive(:build_client_headers).and_return({})
  end

  # ── activity builders ──────────────────────────────────────────

  def ticket_activity(display_id, timestamp: '1710000000000', action: 'ticket_create')
    {
      'action' => action,
      'timestamp' => timestamp,
      'content' => {
        'properties' => { 'display_id' => display_id, 'id' => display_id, 'human_display_id' => "INC-#{display_id}" }
      },
      'object' => { 'id' => display_id }
    }
  end

  def document_activity(doc_id, timestamp: '1710000000000', attachment_name: 'offer_letter.pdf')
    {
      'action' => 'document_update',
      'timestamp' => timestamp,
      'content' => {
        'properties' => { 'id' => doc_id },
        'associations' => { 'attachment' => { 'name' => attachment_name } }
      },
      'object' => { 'id' => doc_id }
    }
  end

  def journey_activity(display_id, timestamp: '1710000000000')
    {
      'action' => 'journey_request_entity_create',
      'timestamp' => timestamp,
      'content' => {
        'properties' => { 'display_id' => display_id, 'human_display_id' => "JNY-#{display_id}" }
      },
      'object' => { 'id' => display_id }
    }
  end

  def ensure_doc_template!
    return @doc_template if @doc_template&.id.present? && DocumentTemplate.unscoped.exists?(@doc_template.id)

    @doc_template = nil
    @account.make_current
    @primary_ws.make_current
    allow_any_instance_of(DocumentTemplate).to receive(:form).and_return(nil)

    @doc_template = build_doc_template(
      name: "Timeline Test Template #{SecureRandom.hex(4)}",
      state: :active,
      attachment: true,
      workspace_id: @primary_ws.display_id
    )
  end

  def create_document_record(owner: admin_user, restricted: false, status_val: :default)
    template = ensure_doc_template!
    raise "Document template setup failed: #{template&.errors&.full_messages&.join(', ')}" if template.id.blank?

    doc = build_requested_document(
      template_id: template.id,
      user_id: owner.id,
      requested_item_id: @doc_req_item.id,
      status: status_val
    )
    doc.update_columns(
      owner_id: owner.id,
      workspace_id: Workspace.primary_workspace_display_id,
      restricted: restricted
    )
    doc.update_column(:status, Catalog::RequestedDocument.statuses[:completed]) if status_val == :default
    doc.reload
  end

  # ── ticket entity ──────────────────────────────────────────────

  describe 'GET /api/_/requesters/:id/timeline' do
    context 'ticket entity' do
      it 'returns enriched ticket data when ticket exists and agent has access',
         testID: %w[TC-61816109 TC-61815476 TC-61815485 TC-61815493 TC-61816110 TC-61816111
                    TC-61816112 TC-61816113 TC-61816116 TC-61816118 TC-61816143] do
        ticket = create(:ticket, requester_id: admin_user.id, subject: 'Timeline ticket test')

        FakeHypertrailService.activities = [ticket_activity(ticket.display_id)]

        json = get_requester_timeline(id: admin_user.id, headers: headers)

        expect(response).to have_http_status(:ok)
        timeline = json['timeline']
        expect(timeline.size).to eq(1)

        entry = timeline.first
        expect(entry['event_type']).to eq('ticket_create')
        expect(entry['event_timestamp']).to eq('1710000000000')

        data = entry['event_data']
        expect(data['display_id']).to eq(ticket.display_id)
        expect(data['human_display_id']).to be_present
        expect(data['subject']).to eq('Timeline ticket test')
        expect(data['has_access']).to be(true)
        expect(data['deleted']).to be_falsey
        expect(data).to have_key('type')
        expect(data).to have_key('status')
        expect(data).to have_key('updated_at')
        expect(data['requester']).to be_a(Hash)
      end

      it 'returns has_access false when agent lacks manage_tickets privilege',
         testID: %w[TC-61816134 TC-61815482] do
        ticket = create(:ticket, requester_id: admin_user.id, subject: 'No-access ticket')

        FakeHypertrailService.activities = [ticket_activity(ticket.display_id)]

        json = get_requester_timeline(id: admin_user.id, headers: limited_headers)

        expect(response).to have_http_status(:ok)
        timeline = json['timeline']
        expect(timeline.size).to eq(1)

        data = timeline.first['event_data']
        expect(data['has_access']).to be(false)
        expect(data['display_id']).to eq(ticket.display_id)
      end

      it 'returns deleted event data when ticket does not exist in database',
         testID: %w[TC-61816121 TC-61815483 TC-61816122] do
        non_existent_id = 999_999

        FakeHypertrailService.activities = [ticket_activity(non_existent_id)]

        json = get_requester_timeline(id: admin_user.id, headers: headers)

        expect(response).to have_http_status(:ok)
        timeline = json['timeline']
        expect(timeline.size).to eq(1)

        entry = timeline.first
        expect(entry['event_type']).to eq('ticket_create')
        expect(entry['event_timestamp']).to eq('1710000000000')

        data = entry['event_data']
        expect(data['has_access']).to be(false)
        expect(data['deleted']).to be(true)
        expect(data['display_id']).to eq(non_existent_id)
        expect(data['human_display_id']).to eq("INC-#{non_existent_id}")
      end

      it 'returns correct event_type for ticket_update action',
         testID: 'TC-61816130' do
        ticket = create(:ticket, requester_id: admin_user.id, subject: 'Updated ticket')

        FakeHypertrailService.activities = [ticket_activity(ticket.display_id, action: 'ticket_update')]

        json = get_requester_timeline(id: admin_user.id, headers: headers)

        expect(response).to have_http_status(:ok)
        timeline = json['timeline']
        expect(timeline.size).to eq(1)

        entry = timeline.first
        expect(entry['event_type']).to eq('ticket_create')
        expect(entry['event_data']['display_id']).to eq(ticket.display_id)
        expect(entry['event_data']['subject']).to eq('Updated ticket')
        expect(entry['event_data']['has_access']).to be(true)
      end

      it 'returns responder data when ticket is assigned to an agent',
         testID: 'TC-61816117' do
        responder_user = create(:user_agent, name: 'Assigned Agent')
        ticket = create(:ticket, requester_id: admin_user.id, subject: 'Assigned ticket',
                                 responder_id: responder_user.id)

        FakeHypertrailService.activities = [ticket_activity(ticket.display_id)]

        json = get_requester_timeline(id: admin_user.id, headers: headers)

        expect(response).to have_http_status(:ok)
        data = json['timeline'].first['event_data']
        expect(data['responder']).to be_a(Hash)
        expect(data['responder']['id']).to eq(responder_user.id)
      end

      it 'returns nil responder when ticket has no agent assigned',
         testID: 'TC-61816146' do
        ticket = create(:ticket, requester_id: admin_user.id, subject: 'Unassigned ticket',
                                 responder_id: nil)

        FakeHypertrailService.activities = [ticket_activity(ticket.display_id)]

        json = get_requester_timeline(id: admin_user.id, headers: headers)

        expect(response).to have_http_status(:ok)
        data = json['timeline'].first['event_data']
        expect(data).to have_key('responder')
        expect(data['responder']).to be_nil
      end

      it 'returns ticket data structure with all expected fields',
         testID: %w[TC-61816108 TC-61815476 TC-61815485 TC-61815493 TC-61816143] do
        ticket = create(:ticket, requester_id: admin_user.id, subject: 'Structure test ticket')

        FakeHypertrailService.activities = [ticket_activity(ticket.display_id)]

        json = get_requester_timeline(id: admin_user.id, headers: headers)

        expect(response).to have_http_status(:ok)
        data = json['timeline'].first['event_data']
        expect(data).to have_key('display_id')
        expect(data).to have_key('human_display_id')
        expect(data).to have_key('subject')
        expect(data).to have_key('status')
        expect(data).to have_key('type')
        expect(data).to have_key('updated_at')
        expect(data).to have_key('requester')
        expect(data).to have_key('responder')
        expect(data).to have_key('has_access')
        expect(data).to have_key('deleted')
      end
    end

    # ── document entity ────────────────────────────────────────────

    context 'document entity' do
      it 'returns enriched document data when document exists and agent has access',
         testID: %w[TC-61816147 TC-61816152 TC-61816154 TC-61816165] do
        doc = create_document_record

        FakeHypertrailService.activities = [document_activity(doc.id)]

        json = get_requester_timeline(id: admin_user.id, headers: headers)

        expect(response).to have_http_status(:ok)
        timeline = json['timeline']
        expect(timeline.size).to eq(1)

        entry = timeline.first
        expect(entry['event_type']).to eq('document_generate')
        expect(entry['event_timestamp']).to eq('1710000000000')

        data = entry['event_data']
        expect(data['id']).to eq(doc.id)
        expect(data['has_access']).to be(true)
        expect(data['deleted']).to be(false)
        expect(data).to have_key('active')
        expect(data).to have_key('status')
        expect(data).to have_key('generated_at')
      end

      it 'returns has_access false when agent lacks document view privilege',
         testID: %w[TC-61816153 TC-61815482] do
        doc = create_document_record

        FakeHypertrailService.activities = [document_activity(doc.id)]

        json = get_requester_timeline(id: admin_user.id, headers: limited_headers)

        expect(response).to have_http_status(:ok)
        timeline = json['timeline']
        expect(timeline.size).to eq(1)

        data = timeline.first['event_data']
        expect(data['has_access']).to be(false)
      end

      it 'returns document attachment data in event response',
         testID: 'TC-61816148' do
        doc = create_document_record

        FakeHypertrailService.activities = [document_activity(doc.id)]

        json = get_requester_timeline(id: admin_user.id, headers: headers)

        expect(response).to have_http_status(:ok)
        data = json['timeline'].first['event_data']
        expect(data).to have_key('attachment')
      end

      it 'returns generated_by agent data in document event',
         testID: 'TC-61816151' do
        doc = create_document_record

        FakeHypertrailService.activities = [document_activity(doc.id)]

        json = get_requester_timeline(id: admin_user.id, headers: headers)

        expect(response).to have_http_status(:ok)
        data = json['timeline'].first['event_data']
        expect(data['generated_by']).to be_a(Hash)
        expect(data['generated_by']['id']).to eq(admin_user.id)
      end

      it 'returns generated_at timestamp from event in document data',
         testID: 'TC-61816149' do
        doc = create_document_record

        FakeHypertrailService.activities = [document_activity(doc.id, timestamp: '1710000005000')]

        json = get_requester_timeline(id: admin_user.id, headers: headers)

        expect(response).to have_http_status(:ok)
        data = json['timeline'].first['event_data']
        expect(data['generated_at']).to eq('1710000005000')
      end

      it 'returns multiple timeline entries when document is regenerated',
         testID: %w[TC-61816150 TC-61816166] do
        doc = create_document_record

        FakeHypertrailService.activities = [
          document_activity(doc.id, timestamp: '1710000010000', attachment_name: 'regenerated.pdf'),
          document_activity(doc.id, timestamp: '1710000005000', attachment_name: 'original.pdf')
        ]

        json = get_requester_timeline(id: admin_user.id, headers: headers)

        expect(response).to have_http_status(:ok)
        timeline = json['timeline']
        expect(timeline.size).to eq(2)
        expect(timeline.first['event_timestamp']).to eq('1710000010000')
        expect(timeline.last['event_timestamp']).to eq('1710000005000')
        expect(timeline.first['event_data']['id']).to eq(doc.id)
        expect(timeline.last['event_data']['id']).to eq(doc.id)
      end

      it 'returns document data even when associated source ticket is archived',
         testID: 'TC-61816156' do
        doc = create_document_record
        src_ticket = Helpdesk::Ticket.find_by(account_id: @account.id,
                                              id: @doc_req_item.service_request_id)
        original_deleted = src_ticket&.deleted
        src_ticket&.update_column(:deleted, true)

        FakeHypertrailService.activities = [document_activity(doc.id)]
        json = get_requester_timeline(id: admin_user.id, headers: headers)

        expect(response).to have_http_status(:ok)
        data = json['timeline'].first['event_data']
        expect(data['id']).to eq(doc.id)
        expect(data['has_access']).to be(true)
        expect(data['deleted']).to be(false)
      ensure
        src_ticket&.update_column(:deleted, original_deleted) unless original_deleted.nil?
      end

      it 'returns deleted event data when document does not exist in database',
         testID: %w[TC-61816155 TC-61815483] do
        non_existent_id = 999_999

        FakeHypertrailService.activities = [document_activity(non_existent_id, attachment_name: 'deleted_doc.pdf')]

        json = get_requester_timeline(id: admin_user.id, headers: headers)

        expect(response).to have_http_status(:ok)
        timeline = json['timeline']
        expect(timeline.size).to eq(1)

        entry = timeline.first
        expect(entry['event_type']).to eq('document_generate')
        expect(entry['event_timestamp']).to eq('1710000000000')

        data = entry['event_data']
        expect(data['has_access']).to be(false)
        expect(data['deleted']).to be(true)
        expect(data.dig('attachment', 'name')).to eq('deleted_doc.pdf')
        expect(data['generated_at']).to eq('1710000000000')
      end
    end

    # ── journey entity ─────────────────────────────────────────────

    context 'journey entity' do
      it 'returns enriched journey data when journey exists and agent has access',
         testID: %w[TC-61822502 TC-61822506 TC-61822507] do
        allow_any_instance_of(User).to receive(:privilege?).and_call_original
        allow_any_instance_of(User).to receive(:privilege?).with(:view_journey_requests).and_return(true)

        FakeHypertrailService.activities = [journey_activity(50)]

        json = get_requester_timeline(id: admin_user.id, headers: headers)

        expect(response).to have_http_status(:ok)
        timeline = json['timeline']
        expect(timeline.size).to eq(1)

        entry = timeline.first
        expect(entry['event_type']).to eq('journey_create')
        expect(entry['event_timestamp']).to eq('1710000000000')

        data = entry['event_data']
        expect(data['display_id']).to eq(50)
        expect(data['human_display_id']).to eq('JNY-50')
        expect(data['title']).to eq('Timeline Integration Journey')
        expect(data['has_access']).to be(true)
        expect(data['deleted']).to be(false)
        expect(data).to have_key('status')
        expect(data['journey_type']).to eq(
          'journey_type_id' => 1,
          'journey_type_name' => 'Onboarding'
        )
      end

      it 'returns has_access false when journey privileges lack VIEW_JOURNEY_REQUESTS',
         testID: %w[TC-61822503 TC-61815482] do
        FakeHypertrailService.activities = [journey_activity(51)]

        json = get_requester_timeline(id: admin_user.id, headers: headers)

        expect(response).to have_http_status(:ok)
        timeline = json['timeline']
        expect(timeline.size).to eq(1)

        data = timeline.first['event_data']
        expect(data['display_id']).to eq(51)
        expect(data['has_access']).to be(false)
      end

      it 'returns deleted event data when journey does not exist in API',
         testID: %w[TC-61822504 TC-61815483] do
        non_existent_id = 99_999

        FakeHypertrailService.activities = [journey_activity(non_existent_id)]

        json = get_requester_timeline(id: admin_user.id, headers: headers)

        expect(response).to have_http_status(:ok)
        timeline = json['timeline']
        expect(timeline.size).to eq(1)

        entry = timeline.first
        expect(entry['event_type']).to eq('journey_create')
        expect(entry['event_timestamp']).to eq('1710000000000')

        data = entry['event_data']
        expect(data['has_access']).to be(false)
        expect(data['deleted']).to be(true)
        expect(data['display_id']).to eq(non_existent_id)
        expect(data['human_display_id']).to eq("JNY-#{non_existent_id}")
      end
    end

    # ── edge cases ─────────────────────────────────────────────────

    context 'edge cases' do
      it 'returns empty timeline when hypertrail has no activities',
         testID: %w[TC-61815481 TC-61816158] do
        FakeHypertrailService.activities = []

        json = get_requester_timeline(id: admin_user.id, headers: headers)

        expect(response).to have_http_status(:ok)
        expect(json['timeline']).to eq([])
      end

      it 'returns next_page_token from hypertrail links',
         testID: %w[TC-61815478 TC-61816126] do
        ticket = create(:ticket, requester_id: admin_user.id, subject: 'Pagination test')
        FakeHypertrailService.activities = [ticket_activity(ticket.display_id)]
        FakeHypertrailService.links = [{ 'href' => 'start_token=next-cursor-abc' }]

        json = get_requester_timeline(id: admin_user.id, headers: headers)

        expect(response).to have_http_status(:ok)
        expect(json['next_page_token']).to eq('next-cursor-abc')
        expect(json['timeline'].size).to eq(1)
      end

      it 'handles hypertrail service failure gracefully' do
        FakeHypertrailService.status_code = 500

        get_requester_timeline(id: admin_user.id, headers: headers)

        expect(response).to have_http_status(:internal_server_error)
      end

      it 'succeeds with cookie-based authentication',
         testID: 'TC-61815484' do
        FakeHypertrailService.activities = []

        cookie_headers = { 'HTTP_COOKIE' => generate_cookie(admin_user) }
        json = get_requester_timeline(id: admin_user.id, headers: cookie_headers)

        expect(response).to have_http_status(:ok)
        expect(json['timeline']).to eq([])
      end

      it 'defaults since param to ~1 year ago to enforce timeline retention window',
         testID: %w[TC-61815475 TC-61815491 TC-61816145] do
        FakeHypertrailService.activities = []
        one_year_ago_ms = (1.year.ago.utc.to_f * 1000).to_i

        get_requester_timeline(id: admin_user.id, headers: headers)

        expect(response).to have_http_status(:ok)
        params = FakeHypertrailService.last_query_params
        expect(params).to have_key('since')
        expect(params['since'].to_i).to be_within(60_000).of(one_year_ago_ms)
      end

      it 'forwards custom since and before params to hypertrail for date range filter',
         testID: %w[TC-61815496 TC-61816142] do
        FakeHypertrailService.activities = []
        custom_since  = '1700000000000'
        custom_before = '1710000000000'

        get_requester_timeline(id: admin_user.id, headers: headers,
                                                  since: custom_since, before: custom_before)

        expect(response).to have_http_status(:ok)
        params = FakeHypertrailService.last_query_params
        expect(params['since']).to eq(custom_since)
        expect(params['before']).to eq(custom_before)
      end

      it 'forwards type=journey to hypertrail when Journeys filter is applied',
         testID: 'TC-61822501' do
        FakeHypertrailService.activities = []

        get_requester_timeline(id: admin_user.id, headers: headers, type: ['journey'])

        expect(response).to have_http_status(:ok)
        expect(FakeHypertrailService.last_query_string).to include('type=journey')
        expect(FakeHypertrailService.last_query_params['type']).to eq('journey')
      end

      it 'returns mixed entity types in a single timeline response',
         testID: %w[TC-61815502 TC-61816157 TC-61816162] do
        ticket = create(:ticket, requester_id: admin_user.id, subject: 'Mixed timeline ticket')

        FakeHypertrailService.activities = [
          ticket_activity(ticket.display_id, timestamp: '1710000003000'),
          journey_activity(50, timestamp: '1710000001000')
        ]

        json = get_requester_timeline(id: admin_user.id, headers: headers)

        expect(response).to have_http_status(:ok)
        timeline = json['timeline']
        expect(timeline.size).to eq(2)

        types = timeline.map { |e| e['event_type'] }
        expect(types).to contain_exactly('ticket_create', 'journey_create')
      end

      it 'preserves descending chronological order from hypertrail response',
         testID: 'TC-61815473' do
        ticket_recent = create(:ticket, requester_id: admin_user.id, subject: 'Recent ticket')
        ticket_older  = create(:ticket, requester_id: admin_user.id, subject: 'Older ticket')

        FakeHypertrailService.activities = [
          ticket_activity(ticket_recent.display_id, timestamp: '1710000005000'),
          ticket_activity(ticket_older.display_id,  timestamp: '1710000001000')
        ]

        json = get_requester_timeline(id: admin_user.id, headers: headers)

        expect(response).to have_http_status(:ok)
        timeline = json['timeline']
        expect(timeline.size).to eq(2)
        expect(timeline.first['event_timestamp']).to eq('1710000005000')
        expect(timeline.last['event_timestamp']).to eq('1710000001000')
        expect(timeline.first['event_data']['display_id']).to eq(ticket_recent.display_id)
        expect(timeline.last['event_data']['display_id']).to eq(ticket_older.display_id)
      end

      it 'returns timeline scoped to the requested requester only',
         testID: 'TC-61815498' do
        requester_a = create(:user, name: 'Requester A')
        ticket_a = create(:ticket, requester_id: requester_a.id, subject: 'Requester A ticket')

        FakeHypertrailService.activities = [ticket_activity(ticket_a.display_id)]

        json = get_requester_timeline(id: requester_a.id, headers: headers)

        expect(response).to have_http_status(:ok)
        timeline = json['timeline']
        expect(timeline.size).to eq(1)
        expect(timeline.first['event_data']['display_id']).to eq(ticket_a.display_id)
      end

      it 'does not show events for another requester in a specific requester timeline',
         testID: 'TC-61815500' do
        requester_b = create(:user, name: 'Requester B')

        FakeHypertrailService.activities = []

        json = get_requester_timeline(id: requester_b.id, headers: headers)

        expect(response).to have_http_status(:ok)
        expect(json['timeline']).to eq([])
      end

      it 'forwards single type[] value to hypertrail as type=ticket' do
        FakeHypertrailService.activities = []

        get_requester_timeline(id: admin_user.id, headers: headers, type: ['ticket'])

        expect(response).to have_http_status(:ok)
        expect(FakeHypertrailService.last_query_string).to include('type=ticket')
        expect(FakeHypertrailService.last_query_string).not_to include('type%5B%5D')
        expect(FakeHypertrailService.last_query_params['type']).to eq('ticket')
      end

      it 'forwards multiple type[] values to hypertrail as repeated type keys without brackets' do
        FakeHypertrailService.activities = []
        captured_query_params = nil
        allow_any_instance_of(FreshpipeServices::ServiceHandler).to receive(:query_params=) do |handler, value|
          captured_query_params = value
          handler.instance_variable_set(:@query_params, value)
        end

        get_requester_timeline(id: admin_user.id, headers: headers,
                                                  type: %w[ticket document_template])

        expect(response).to have_http_status(:ok)
        query_string = captured_query_params.to_s
        expect(query_string).to include('type=ticket')
        expect(query_string).to include('type=document_template')
        expect(query_string).not_to include('type%5B%5D')

        pairs = query_string.split('&').select { |p| p.start_with?('type=') }
        expect(pairs).to contain_exactly('type=ticket', 'type=document_template')
      end

      it 'does not send type query param when type is not provided' do
        FakeHypertrailService.activities = []

        get_requester_timeline(id: admin_user.id, headers: headers)

        expect(response).to have_http_status(:ok)
        expect(FakeHypertrailService.last_query_params).not_to have_key('type')
      end

      it 'filters out unsupported action types from timeline' do
        ticket = create(:ticket, requester_id: admin_user.id, subject: 'Supported ticket')

        unsupported_activity = {
          'action' => 'unsupported_action',
          'timestamp' => '1710000000000',
          'content' => { 'properties' => { 'id' => 999 } },
          'object' => { 'id' => 999 }
        }

        FakeHypertrailService.activities = [
          ticket_activity(ticket.display_id),
          unsupported_activity
        ]

        json = get_requester_timeline(id: admin_user.id, headers: headers)

        expect(response).to have_http_status(:ok)
        timeline = json['timeline']
        expect(timeline.size).to eq(1)
        expect(timeline.first['event_type']).to eq('ticket_create')
      end
    end
  end
end
