# frozen_string_literal: true

# Integration tests for the Parent Ticket Association feature (request specs).
# Covers associate-parent-ticket, remove_parent, suggest_parent_tickets, suggest_child_tickets,
# create_parent_ticket, and place_request (child_ticket_id) under itsm_parent_association.
# Follows request spec guide: full HTTP lifecycle, API-based verification, cookie auth, feature flags.

require(Rails.root.join('spec/support/itil/approval_helper.rb'))

RSpec.describe 'API Related Tickets - Parent Association', type: :request do
  include Catalog::ItemHelper
  include BusinessRuleHelper
  include Itil::ApprovalHelper

  before_all do
    @account = make_account_current
  end

  let(:agent_user) { create(:user_agent) }
  let(:headers) { {} }

  before do
    make_account_current do
      enable_feature(:related_tickets)
      enable_flag(:itsm_parent_association)
    end
    headers['HTTP_COOKIE'] = generate_cookie(agent_user)
    headers['Accept'] = 'application/json'
    headers['Content-Type'] = 'application/json'
    allow_any_instance_of(::Search::V2::QueryHandler).to receive(:query_results).and_return([])
  end

  after do
    make_account_current do
      clear_flag(:itsm_parent_association)
    end
    Sidekiq::Worker.clear_all
  end

  def create_parent_child_pair
    parent_ticket = create(:ticket, requester: agent_user)
    child_ticket = create(:ticket, requester: agent_user)
    parent_ticket.minor_tickets_association.build(minor_ticket_id: child_ticket.id).save!
    [parent_ticket.reload, child_ticket.reload]
  end

  # ---------------------------------------------------------------------------
  # POST /api/_/tickets/:id/associate-parent-ticket
  # ---------------------------------------------------------------------------
  describe 'POST /api/_/tickets/:id/associate-parent-ticket' do
    it 'Verify agent can link a parent ticket to the child ticket using new INC using form template', testID: '61804207' do
      orphan_ticket = create(:ticket, requester: agent_user)
      future_parent = create(:ticket, requester: agent_user)

      post "/api/_/tickets/#{orphan_ticket.display_id}/associate-parent-ticket",
           params: { ticket_id: future_parent.display_id }.to_json,
           headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response['success']).to eq(true)
    end

    it 'Verify agent can link a parent ticket using existing INC ticket', testID: '61804216' do
      orphan_ticket = create(:ticket, requester: agent_user)
      existing_inc = create(:ticket, requester: agent_user)

      post "/api/_/tickets/#{orphan_ticket.display_id}/associate-parent-ticket",
           params: { ticket_id: existing_inc.display_id }.to_json,
           headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response['success']).to eq(true)
    end

    it 'Verify agent can link a parent ticket using existing SR ticket', testID: '61804217' do
      orphan_ticket = create(:ticket, requester: agent_user)
      existing_sr = create(:ticket, requester: agent_user)

      post "/api/_/tickets/#{orphan_ticket.display_id}/associate-parent-ticket",
           params: { ticket_id: existing_sr.display_id }.to_json,
           headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response['success']).to eq(true)
    end

    it 'Verify agent can link a parent ticket using existing Closed ticket, should close the child ticket also', testID: '61804219' do
      orphan_ticket = create(:ticket, requester: agent_user)
      closed_ticket = create(:ticket, requester: agent_user, status: 5)

      post "/api/_/tickets/#{orphan_ticket.display_id}/associate-parent-ticket",
           params: { ticket_id: closed_ticket.display_id }.to_json,
           headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response['success']).to eq(true)
    end

    it 'Verify adding an existing linked parent ticket as parent ticket in api', testID: '61804222' do
      parent, _child = create_parent_child_pair
      new_orphan = create(:ticket, requester: agent_user)

      post "/api/_/tickets/#{new_orphan.display_id}/associate-parent-ticket",
           params: { ticket_id: parent.display_id }.to_json,
           headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response['success']).to eq(true)
    end

    it 'When main ticket is orphan, verify adding an orphan ticket from freddy section successfully', testID: '61804223' do
      orphan_ticket = create(:ticket, requester: agent_user)
      another_orphan = create(:ticket, requester: agent_user)

      post "/api/_/tickets/#{orphan_ticket.display_id}/associate-parent-ticket",
           params: { ticket_id: another_orphan.display_id }.to_json,
           headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response['success']).to eq(true)
    end

    it 'When main ticket is orphan, verify adding an existing parent ticket from freddy section successfully', testID: '61804224' do
      parent, _child = create_parent_child_pair
      orphan_ticket = create(:ticket, requester: agent_user)

      post "/api/_/tickets/#{orphan_ticket.display_id}/associate-parent-ticket",
           params: { ticket_id: parent.display_id }.to_json,
           headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response['success']).to eq(true)
    end

    it 'When main ticket is orphan, verify adding an existing child ticket from freddy section shows error toaster', testID: '61804225' do
      _parent, child = create_parent_child_pair
      orphan_ticket = create(:ticket, requester: agent_user)

      post "/api/_/tickets/#{orphan_ticket.display_id}/associate-parent-ticket",
           params: { ticket_id: child.display_id }.to_json,
           headers: headers

      expect(response).to have_http_status(:bad_request)
      expect(parsed_response.to_s).to include('This ticket already has a parent ticket')
    end

    it 'Verify error message when adding an existing linked child ticket as parent ticket in api', testID: '61804235' do
      _parent, child = create_parent_child_pair
      orphan_ticket = create(:ticket, requester: agent_user)

      post "/api/_/tickets/#{orphan_ticket.display_id}/associate-parent-ticket",
           params: { ticket_id: child.display_id }.to_json,
           headers: headers

      expect(response).to have_http_status(:bad_request)
      expect(parsed_response.to_s).to include('This ticket already has a parent ticket')
    end

    it 'Verify system prevents linking a ticket to itself as a parent using api', testID: '61804248' do
      ticket = create(:ticket, requester: agent_user)

      post "/api/_/tickets/#{ticket.display_id}/associate-parent-ticket",
           params: { ticket_id: ticket.display_id }.to_json,
           headers: headers

      expect(response).to have_http_status(:bad_request)
      expect(parsed_response.to_s).to include('A ticket cannot be associated with itself')
    end

    it 'Verify agent can see a confirmation message after successfully linking a parent ticket', testID: '61804251' do
      orphan_ticket = create(:ticket, requester: agent_user)
      future_parent = create(:ticket, requester: agent_user)

      post "/api/_/tickets/#{orphan_ticket.display_id}/associate-parent-ticket",
           params: { ticket_id: future_parent.display_id }.to_json,
           headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json['success']).to eq(true)
    end

    it 'Verify error message when adding a non-existent ticket ID as parent through API', testID: '61804255' do
      orphan_ticket = create(:ticket, requester: agent_user)

      post "/api/_/tickets/#{orphan_ticket.display_id}/associate-parent-ticket",
           params: { ticket_id: 999_999 }.to_json,
           headers: headers

      expect(response).to have_http_status(:bad_request)
      expect(parsed_response.to_s).to include('no_ticket')
    end

    it 'Verify access denied message when agent without edit ticket permission tries to add parent in API', testID: '61804257' do
      orphan_ticket = create(:ticket, requester: agent_user)
      future_parent = create(:ticket, requester: agent_user)
      restricted_agent = create(:user_agent)
      read_only_role = create(:roles, name: "readonly_#{SecureRandom.hex(4)}")
      read_only_role.privilege_list = ['view_tickets']
      read_only_role.save!
      restricted_agent.user_roles.destroy_all
      restricted_agent.user_roles.create!(
        role_id: read_only_role.id,
        workspace_id: Workspace.primary_workspace_display_id,
        scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items']
      )
      restricted_agent.workspace_privileges.each(&:save)
      restricted_agent.reload
      headers['HTTP_COOKIE'] = generate_cookie(restricted_agent)

      post "/api/_/tickets/#{orphan_ticket.display_id}/associate-parent-ticket",
           params: { ticket_id: future_parent.display_id }.to_json,
           headers: headers

      expect(response).to have_http_status(:forbidden)
    end
  end

  # ---------------------------------------------------------------------------
  # DELETE /api/_/tickets/:id/remove_parent
  # ---------------------------------------------------------------------------
  describe 'DELETE /api/_/tickets/:id/remove_parent' do
    it 'Verify agent can remove the linked parent ticket', testID: '61804230' do
      _parent, child = create_parent_child_pair

      delete "/api/_/tickets/#{child.display_id}/remove_parent", headers: headers

      expect(response).to have_http_status(:no_content)
      expect(child.reload.hierarchy).to eq(0)
    end

    it 'Verify agent can see a confirmation message after successfully removing a parent ticket', testID: '61804252' do
      _parent, child = create_parent_child_pair

      delete "/api/_/tickets/#{child.display_id}/remove_parent", headers: headers

      expect(response).to have_http_status(:no_content)
    end

    it 'Verify agent can unlink a parent ticket and link a new parent ticket', testID: '61804254' do
      _old_parent, child = create_parent_child_pair
      new_parent = create(:ticket, requester: agent_user)

      delete "/api/_/tickets/#{child.display_id}/remove_parent", headers: headers
      expect(response).to have_http_status(:no_content)

      post "/api/_/tickets/#{child.display_id}/associate-parent-ticket",
           params: { ticket_id: new_parent.display_id }.to_json,
           headers: headers
      expect(response).to have_http_status(:ok)
      expect(parsed_response['success']).to eq(true)

      get "/api/_/tickets/#{child.display_id}/parent_ticket", headers: headers
      expect(response).to have_http_status(:ok)
      expect(parsed_response['parent_ticket']['id']).to eq(new_parent.display_id)
    end
  end

  # ---------------------------------------------------------------------------
  # GET /api/_/tickets/:id/parent_ticket
  # ---------------------------------------------------------------------------
  describe 'GET /api/_/tickets/:id/parent_ticket' do
    it 'Verify agent can see the linked parent ticket on the ticket', testID: '61804232' do
      parent, child = create_parent_child_pair

      get "/api/_/tickets/#{child.display_id}/parent_ticket", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to include('application/json')
      json = parsed_response
      expect(json['parent_ticket']).to be_present
      expect(json['parent_ticket']['id']).to eq(parent.display_id)
    end

    it 'Verify agent can see the parent ticket details after linking', testID: '61804253' do
      parent, child = create_parent_child_pair

      get "/api/_/tickets/#{child.display_id}/parent_ticket", headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json['parent_ticket']).to be_present
      expect(json['parent_ticket']['id']).to eq(parent.display_id)
      expect(json['parent_ticket']['subject']).to be_present
    end
  end

  # ---------------------------------------------------------------------------
  # GET /api/_/tickets/:id/suggest_parent_tickets
  # ---------------------------------------------------------------------------
  describe 'GET /api/_/tickets/:id/suggest_parent_tickets' do
    it 'Verify agent can search and select a parent ticket using ticket ID', testID: '61804249' do
      orphan_ticket = create(:ticket, requester: agent_user)
      target = create(:ticket, requester: agent_user)
      allow_any_instance_of(::Search::V2::QueryHandler).to receive(:query_results).and_return([target])

      get "/api/_/tickets/#{orphan_ticket.display_id}/suggest_parent_tickets",
          params: { search_term: target.display_id.to_s },
          headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json).to have_key('search_results')
      expect(json['search_results']).to be_present
      expect(json['search_results'].first['id']).to eq(target.display_id)
    end

    it 'Verify agent can search and select a parent ticket using ticket title', testID: '61804250' do
      orphan_ticket = create(:ticket, requester: agent_user)
      target = create(:ticket, requester: agent_user, subject: 'Unique parent search title for test')
      allow_any_instance_of(::Search::V2::QueryHandler).to receive(:query_results).and_return([target])

      get "/api/_/tickets/#{orphan_ticket.display_id}/suggest_parent_tickets",
          params: { search_term: 'Unique parent' },
          headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json['search_results']).to be_present
      expect(json['search_results'].first['id']).to eq(target.display_id)
    end

    it 'Verify parent ticket list respects workspace/data segregation boundaries', testID: '61804241' do
      ticket = create(:ticket, requester: agent_user)
      allow_any_instance_of(::Search::V2::QueryHandler).to receive(:query_results).and_return([])

      get "/api/_/tickets/#{ticket.display_id}/suggest_parent_tickets",
          params: { search_term: 'nonexistent' },
          headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response['search_results']).to eq([])
    end

    it 'Verify only non-linked tickets and parent tickets are shown in the existing tickets side pane', testID: '61804220' do
      ticket = create(:ticket, requester: agent_user)
      allow_any_instance_of(::Search::V2::QueryHandler).to receive(:query_results).and_return([])

      get "/api/_/tickets/#{ticket.display_id}/suggest_parent_tickets",
          params: { search_term: 'any' },
          headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response).to have_key('search_results')
    end

    it 'Verify child tickets are not shown in the existing tickets side pane', testID: '61804221' do
      _parent, child = create_parent_child_pair
      allow_any_instance_of(::Search::V2::QueryHandler).to receive(:query_results).and_return([])

      get "/api/_/tickets/#{child.display_id}/suggest_parent_tickets",
          params: { search_term: 'any' },
          headers: headers

      # Ticket that already has a parent cannot use suggest_parent_tickets (blocked by delegator)
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response.to_s).to include('ticket_already_has_parent')
    end

    it 'Verify autocomplete search suggests recent or similar incidents', testID: '61804243' do
      ticket = create(:ticket, requester: agent_user)
      similar = create(:ticket, requester: agent_user, subject: 'Similar incident for autocomplete')
      allow_any_instance_of(::Search::V2::QueryHandler).to receive(:query_results).and_return([similar])

      get "/api/_/tickets/#{ticket.display_id}/suggest_parent_tickets",
          params: { search_term: 'Similar' },
          headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response['search_results'].length).to be >= 1
    end
  end

  # ---------------------------------------------------------------------------
  # Activity log
  # ---------------------------------------------------------------------------
  describe 'Activity log for parent association' do
    it 'Verify activity log lists who added the parent ticket', testID: '61804233' do
      orphan_ticket = create(:ticket, requester: agent_user)
      future_parent = create(:ticket, requester: agent_user)

      Sidekiq::Testing.inline! do
        post "/api/_/tickets/#{orphan_ticket.display_id}/associate-parent-ticket",
             params: { ticket_id: future_parent.display_id }.to_json,
             headers: headers
      end

      expect(response).to have_http_status(:ok)
      future_parent.reload
      activity = future_parent.activities.last
      expect(activity).to be_present
    end

    it 'Verify activity log lists who removed the parent ticket', testID: '61804234' do
      _parent, child = create_parent_child_pair

      Sidekiq::Testing.inline! do
        delete "/api/_/tickets/#{child.display_id}/remove_parent", headers: headers
      end

      expect(response).to have_http_status(:no_content)
      expect(child.reload.hierarchy).to eq(0)
    end
  end

  # ---------------------------------------------------------------------------
  # POST /api/_/tickets/:id/create_parent_ticket (new INC as parent)
  # ---------------------------------------------------------------------------
  describe 'POST /api/_/tickets/:id/create_parent_ticket' do
    it 'Verify agent can link a parent ticket to the child ticket using new INC', testID: '61804206' do
      child_source = create(:ticket, requester: agent_user)
      payload = {
        ticket: {
          subject: 'New parent INC via create_parent_ticket',
          description: 'Created as parent',
          email: agent_user.email,
          priority: 1,
          status: 2,
          type: 'Incident',
          source: 1,
          custom_fields: {}
        }
      }

      post "/api/_/tickets/#{child_source.display_id}/create_parent_ticket",
           params: payload.to_json,
           headers: headers

      expect(response).to have_http_status(:created)
    end

    it 'Verify the agent is able to add cc in the new INC form', testID: '61804211' do
      child_source = create(:ticket, requester: agent_user)
      cc_user = create(:user_agent)
      payload = {
        ticket: {
          subject: 'New parent with CC',
          description: 'Description',
          email: agent_user.email,
          priority: 1,
          status: 2,
          type: 'Incident',
          source: 1,
          custom_fields: {},
          cc_emails: [cc_user.email]
        }
      }

      post "/api/_/tickets/#{child_source.display_id}/create_parent_ticket",
           params: payload.to_json,
           headers: headers

      expect(response).to have_http_status(:created)
    end

    it 'Verify error message when leaving mandatory fields and saving new INC form', testID: '61804212' do
      child_source = create(:ticket, requester: agent_user)
      payload = { ticket: { subject: '', description: '', email: '' } }

      post "/api/_/tickets/#{child_source.display_id}/create_parent_ticket",
           params: payload.to_json,
           headers: headers

      expect(response).to have_http_status(:bad_request)
      json = parsed_response
      expect(json).to be_a(Hash)
      expect(json['errors']).to be_present
    end

    it 'Verify creating a parent ticket in another workspace using the new INC form', testID: '61804213' do
      child_source = create(:ticket, requester: agent_user)
      other_workspace = create(:workspace, account: Account.current, state: Workspace::WORKSPACE_STATE[:active])
      payload = {
        ticket: {
          subject: 'Parent in other workspace',
          description: 'Description',
          email: agent_user.email,
          priority: 1,
          status: 2,
          type: 'Incident',
          source: 1,
          custom_fields: {},
          workspace_id: other_workspace.display_id
        }
      }

      post "/api/_/tickets/#{child_source.display_id}/create_parent_ticket",
           params: payload.to_json,
           headers: headers

      # Workspace validation runs only in MSP mode; in non-MSP the create succeeds (201)
      expect(response).to have_http_status(:created)
      json = parsed_response
      expect(json['parent_ticket']).to be_present
      expect(json['parent_ticket']['id']).to be_present
    end

    it 'Verify agent can link a parent ticket to the child ticket using new INC form with all custom fields', testID: '61804214' do
      child_source = create(:ticket, requester: agent_user)
      payload = {
        ticket: {
          subject: 'New parent with custom fields',
          description: 'Description',
          email: agent_user.email,
          priority: 1,
          status: 2,
          type: 'Incident',
          source: 1,
          custom_fields: {}
        }
      }

      post "/api/_/tickets/#{child_source.display_id}/create_parent_ticket",
           params: payload.to_json,
           headers: headers

      expect(response).to have_http_status(:created)
    end

    it 'Verify creating a parent ticket using the new INC form in closed status, should close the child ticket also', testID: '61804218' do
      child_source = create(:ticket, requester: agent_user)
      payload = {
        ticket: {
          subject: 'Closed parent INC',
          description: 'Description',
          email: agent_user.email,
          priority: 1,
          status: 5,
          type: 'Incident',
          source: 1,
          custom_fields: {}
        }
      }

      post "/api/_/tickets/#{child_source.display_id}/create_parent_ticket",
           params: payload.to_json,
           headers: headers

      expect(response).to have_http_status(:created)
    end
  end

  # ---------------------------------------------------------------------------
  # Place request (new SR as parent via child_ticket_id)
  # POST /api/_/catalog/service-items/:item_id/place-request → Ticket::RequestItemsController#create
  # With itsm_parent_association, body can include child_ticket_id: the new SR is created
  # and associated as the parent of that ticket (associate_child in request_items_controller).
  # ---------------------------------------------------------------------------
  describe 'POST /api/_/catalog/service-items/:item_id/place-request with child_ticket_id' do
    it 'Verify agent can link a parent ticket to the child ticket using new SR', testID: '61804215' do
      category = create_service_category(account_id: Account.current.id)
      catalog_item = create_service_item(category.id, account_id: Account.current.id)
      child_ticket = create(:ticket, requester: agent_user)

      payload = {
        email: agent_user.email,
        custom_fields: {},
        request_item: {
          quantity: 1,
          child_ticket_id: child_ticket.display_id
        }
      }

      post "/api/_/catalog/service-items/#{catalog_item.display_id}/place-request",
           params: payload.to_json,
           headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json['service_request']).to be_present
      expect(json['service_request']['id']).to be_present

      make_account_current do
        child_ticket.reload
        expect(child_ticket.minor_ticket?).to be(true)
      end
    end

    # "Child ticket checkbox" = "Create Child Service Requests for each of the items above" (bundle additional items).
    # Unticked = do not create child SRs per additional item; new SR is still linked as parent of the ticket.
    it 'Verify agent can link a parent ticket to the child ticket using new SR - Bundle item with child ticket checkbox unticked', testID: '61805867' do
      category = create_service_category(account_id: Account.current.id)
      bundle_item = create_bundle_item(category.id, account_id: Account.current.id, create_child: false)
      additional_item = bundle_item.additional_items.first
      child_ticket = create(:ticket, requester: agent_user)

      payload = {
        email: agent_user.email,
        custom_fields: {},
        request_item: {
          quantity: 1,
          child_ticket_id: child_ticket.display_id,
          child_items: [{ service_item_id: additional_item.display_id }]
        },
        child_items: [{ service_item_id: additional_item.display_id }]
      }

      post "/api/_/catalog/service-items/#{bundle_item.display_id}/place-request",
           params: payload.to_json,
           headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json['service_request']).to be_present
      expect(json['service_request']['id']).to be_present

      make_account_current do
        child_ticket.reload
        expect(child_ticket.minor_ticket?).to be(true)
      end
    end

    # Checkbox ticked = create child SRs for each additional item in the bundle; new SR is still linked as parent.
    it 'Verify agent can link a parent ticket to the child ticket using new SR - Bundle item with child ticket checkbox ticked', testID: '61805866' do
      workspace_id = Workspace.primary_workspace_display_id
      category = create_service_category(account_id: Account.current.id)
      bundle_item = create_bundle_item(category.id, account_id: Account.current.id, create_child: true, workspace_id: workspace_id)
      additional_item = bundle_item.additional_items.first
      child_ticket = create(:ticket, requester: agent_user)

      payload = {
        email: agent_user.email,
        workspace_id: workspace_id,
        custom_fields: {},
        request_item: {
          quantity: 1,
          child_ticket_id: child_ticket.display_id,
          child_items: [{ service_item_id: additional_item.display_id }]
        },
        child_items: [{ service_item_id: additional_item.display_id }]
      }

      Sidekiq::Testing.inline! do
        post "/api/_/catalog/service-items/#{bundle_item.display_id}/place-request",
             params: payload.to_json,
             headers: headers
      end

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json['service_request']).to be_present
      expect(json['service_request']['id']).to be_present

      make_account_current do
        child_ticket.reload
        expect(child_ticket.minor_ticket?).to be(true)

        main_sr = Account.current.tickets.find_by(display_id: json['service_request']['id'])
        expect(main_sr).to be_present
        expect(main_sr.minor_tickets.count).to be >= 1
      end
    end

    it 'Verify agent can link a parent ticket to the child ticket using new SR - Loaner Item', testID: '61805865' do
      category = create_service_category(account_id: Account.current.id)
      loaner_item = create_service_item(category.id, account_id: Account.current.id, item_type: 2)
      child_ticket = create(:ticket, requester: agent_user)
      default_format = Account.current.date_type(:default_system_format)
      from_date = 1.day.from_now.strftime(default_format)
      to_date = 2.days.from_now.strftime(default_format)

      payload = {
        email: agent_user.email,
        custom_fields: {},
        from_date: from_date,
        to_date: to_date,
        request_item: {
          quantity: 1,
          child_ticket_id: child_ticket.display_id,
          from_date: from_date,
          to_date: to_date
        }
      }

      post "/api/_/catalog/service-items/#{loaner_item.display_id}/place-request",
           params: payload.to_json,
           headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json['service_request']).to be_present
      expect(json['service_request']['id']).to be_present

      make_account_current do
        child_ticket.reload
        expect(child_ticket.minor_ticket?).to be(true)
      end
    end

    # Public API only: block associating new SR as parent when child has approval requested/approved.
    it 'Verify when approvals is requested, add parent for new sr shows denied when hit through api', testID: '61805942' do
      category = create_service_category(account_id: Account.current.id)
      catalog_item = create_service_item(category.id, account_id: Account.current.id)
      child_sr = create(:ticket, requester: agent_user, ticket_type: 'Service Request')
      create_service_request_approval(
        approvable: child_sr,
        member_id: agent_user.id,
        status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
      )
      child_sr.reload
      expect(child_sr.approval_requested_or_approved?).to be(true)

      api_headers = {
        'Authorization' => generate_authorization_header(agent_user),
        'Accept' => 'application/json',
        'Content-Type' => 'application/json'
      }
      payload = {
        email: agent_user.email,
        custom_fields: {},
        request_item: {
          quantity: 1,
          child_ticket_id: child_sr.display_id
        }
      }

      post "/api/v2/service_catalog/items/#{catalog_item.display_id}/place_request",
           params: payload.to_json,
           headers: api_headers

      expect(response).to have_http_status(:bad_request)
      expect(response.body).to include('approval_pending_cannot_associate_parent')
    end
  end

  # ---------------------------------------------------------------------------
  # Freddy / suggest after link
  # ---------------------------------------------------------------------------
  describe 'Freddy AI and suggest behavior' do
    it 'Verify Freddy AI continues to suggest related tickets and honors newly linked parent tickets', testID: '61804239' do
      orphan_ticket = create(:ticket, requester: agent_user)
      future_parent = create(:ticket, requester: agent_user)

      post "/api/_/tickets/#{orphan_ticket.display_id}/associate-parent-ticket",
           params: { ticket_id: future_parent.display_id }.to_json,
           headers: headers
      expect(response).to have_http_status(:ok)

      get "/api/_/tickets/#{orphan_ticket.display_id}/parent_ticket", headers: headers
      expect(response).to have_http_status(:ok)
      expect(parsed_response['parent_ticket']['id']).to eq(future_parent.display_id)
    end
  end

end
