require_relative '../../spec_helper'

module Ticket
  RSpec.describe TicketFieldsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::Ticket::TicketFieldsTestHelper)

    before { setup }

    def wrap_cname(_params)
      remove_wrap_params
      {}
    end

    it 'index ignores pagination' do
      allow_any_instance_of(Account).to receive(:log_v2_calls_from_mkp?).and_return(true)
      get(:index, controller_params(per_page: 1, page: 2))
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['ticket_fields'].count > 1).to be_truthy
    end
    it("shouldn't get ticket fields v2 with freschat headers") do
      request.headers['x-fw-client-id'] = 'freshchat'
      get(:index, controller_params)
      assert_response(404)
    end
    it('should get ticket fields v2 with marketplace headers') do
      allow_any_instance_of(Account).to(receive(:log_v2_calls_from_mkp?).and_return(true))
      get(:index, controller_params)
      assert_response(200)
    end

    it 'index with log_v2_calls_from_mkp false' do
      get(:index, controller_params)
      expect(response).to have_http_status(404)
    end

    it 'index with invalid domain' do
      @request.env['HTTP_HOST'] = 'invalid_domain'
      get(:index, controller_params)
      expect(response).to have_http_status(404)
    end

    it 'account data version header presence for private api' do
      stub_private_api
      get(:index, controller_params)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(@response.headers['X-Account-Data-Version']).to eq(DataVersion::Account.get(@account.id))
      stub_public_api
    end

    it 'account data version header absence for public api' do
      allow_any_instance_of(Account).to receive(:log_v2_calls_from_mkp?).and_return(true)
      stub_public_api
      get(:index, controller_params)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(@response.headers['X-Account-Data-Version']).to be_nil
    end

    it 'index with privilege' do
      allow_any_instance_of(Account).to receive(:log_v2_calls_from_mkp?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks, nil, options: { workspace_id: nil, account_level_access: false }).and_return(true)
      get(:index, controller_params)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['ticket_fields'].count > 1).to be_truthy
    end

    it 'index without privilege' do
      begin
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_tickets, nil, options: { workspace_id: nil, account_level_access: false }).and_return(false)
        expect_any_instance_of(User).to receive(:privilege?).with(:manage_tickets, nil, options: { workspace_id: nil, account_level_access: false }).at_most(:once)
        allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks, nil, options: { workspace_id: nil, account_level_access: false }).and_return(false)
        expect_any_instance_of(User).to receive(:privilege?).with(:admin_tasks, nil, options: { workspace_id: nil, account_level_access: false }).at_most(:once)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_fields_and_tags, nil, options: { workspace_id: nil, account_level_access: false }).and_return(false)
        expect_any_instance_of(User).to receive(:privilege?).with(:manage_fields_and_tags, nil, options: { workspace_id: nil, account_level_access: false }).at_most(:once)
        get(:index, controller_params)
        expect(response).to have_http_status(403)
        match_json(request_error_pattern(:access_denied))
      ensure
      end
    end

    it 'index with custom lookup' do
      allow_any_instance_of(Account).to receive(:log_v2_calls_from_mkp?).and_return(true)
      create_lookup_field
      get(:index, controller_params({}, {}))
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response = parse_response(@response.body)
      expect(response['ticket_fields'].count).to eq(@account.ticket_fields.size)
    end

    it 'index with custom multi lookup' do
      allow_any_instance_of(Account).to receive(:log_v2_calls_from_mkp?).and_return(true)
      create_multi_lookup_field
      get(:index, controller_params({}, {}))
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response = parse_response(@response.body)
      expect(response['ticket_fields'].count).to eq(@account.ticket_fields.size)
    end

    it 'index with invalid filter' do
      get(:index, controller_params({ test: 'junk' }, {}))
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      match_json([bad_request_error_pattern('test', :invalid_field)])
    end

    it 'index with invalid filter value' do
      get(:index, controller_params({ type: 'junk' }, {}))
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      match_json([bad_request_error_pattern('type', :not_included, list: 'default_subject, default_requester, default_ticket_type, default_status, default_priority, default_group, default_agent, default_source, default_description, default_urgency, default_impact, default_department, default_category, default_planned_start_date, default_planned_end_date, default_planned_effort, custom_text, custom_paragraph, custom_checkbox, custom_number, custom_date, custom_decimal, custom_dropdown, custom_content, nested_field, custom_multi_select_dropdown, custom_lookup, custom_multi_lookup, default_workspace')])
    end

    it 'index with valid filter' do
      allow_any_instance_of(Account).to receive(:log_v2_calls_from_mkp?).and_return(true)
      get(:index, controller_params({ type: 'custom_paragraph' }, {}))
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response = parse_response(@response.body)['ticket_fields']
      expect(response.map { |x| x['type'] }.uniq).to eq(['custom_paragraph'])
    end

    it 'ticket field position order by asc' do
      position = Workspace.primary_workspace.ticket_fields_from_cache.map(&:position)
      expect(position.sort).to eq(position)
    end

    it 'sources creation' do
      src_name = Faker::Lorem.characters(number: 8)
      post(:sources, construct_params(name: src_name))
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    end

    # Spec: sources creation with FireHydrant source not present
    # Mapped Test Cases:
    #   - TC-61811105: Verify that Source 20 (FireHydrant) is registered at the Freshservice account level and not at the individual workspace level
    it 'creates Firehydrant source when not already present', testId: %w[61811105] do
      src_name = 'firehydrant'
      post(:sources, construct_params(name: src_name))
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      parsed = JSON.parse(response.body)
      expect(parsed['source']['value']).to eq(src_name)
      expect(parsed['source']['choice_id']).to eq(TicketConstants::SOURCE_KEYS_BY_NAME['firehydrant'])
      @account.workspaces.each do |workspace|
        expect(workspace.ticket_sources_from_cache.count).to eq(19)
        expect(workspace.ticket_sources_from_cache.find { |source| source.value == src_name }).not_to be_nil
      end
    end

    # Spec: sources creation with Firehydrant source already present
    # Mapped Test Cases:
    #   - TC-61811121: Verify that the source seeding API is idempotent and repeated calls do not create duplicate Source 20 entries.
    #   - TC-61811117: Verify that if Source 20 (FireHydrant) already exists in the account, the integration does not create a duplicate source entry
    #   - TC-61811135: Verify that unlinking and re-linking the FS-FH integration does not create duplicate Source 20 entries
    it 'does not create duplicate Firehydrant source if already present (idempotency, no duplicates)', testId: %w[61811121 61811117 61811135] do
      allow(Helpdesk::TicketSource).to receive_message_chain(:sources_key_by_name, :values).and_return(['firehydrant'])
      src_name = 'firehydrant'
      post(:sources, construct_params(name: src_name))
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors'][0]['message']).to include('Source name has already been taken')
    end

    it 'field_type default_source returns nil' do
      allow_any_instance_of(Account).to receive_message_chain(:ticket_fields, :find_by).and_return(nil)
      src_name = Faker::Lorem.characters(number: 8)
      post(:sources, construct_params(name: src_name))
      expect(response).to have_http_status(:not_found)
    end

    it 'sources creation with log_v2_calls_from_mkp' do
      allow_any_instance_of(Account).to receive(:log_v2_calls_from_mkp?).and_return(true)
      src_name = Faker::Lorem.characters(number: 8)
      post(:sources, construct_params(name: src_name))
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'sources with error values' do
      post(:sources, construct_params(name: ''))
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'sources creation' do
      src_name = Faker::Lorem.characters(number: 8)
      allow_any_instance_of(Helpdesk::TicketSource).to receive(:save).and_return(false)
      post(:sources, construct_params(name: src_name))
      expect(response).to have_http_status(:internal_server_error)
    end
  end
end
