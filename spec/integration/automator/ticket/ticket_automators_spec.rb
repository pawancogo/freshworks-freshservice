# frozen_string_literal: true

require_relative '../../../integration_spec_helper'
require Rails.root.join('components/ticket/spec/helpers/ticket/ticket_fields_test_helper.rb')

RSpec.describe 'Admin Ticket Automators', type: :request do
  include Integration::Core::TicketApiHelper
  include Integration::Automator::TicketAutomatorApiHelper

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }

  before do
    make_account_current do
      enable_feature(:workflow)
    end
    headers['HTTP_COOKIE'] = generate_cookie(admin_user)
    headers['Content-Type'] = 'application/x-www-form-urlencoded'
  end

  after do
    make_account_current do
      disable_feature(:workflow)
    end
  end

  after(:all) do
    make_account_current do
      Account.current.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
    end
  end

  describe 'POST /ws/:workspace_id/admin/ticket_automators' do
    it 'creates a ticket automator, publishes it, and verifies it runs on ticket create', testID: 'FR-XXXX' do
      workspace_id = Account.current.workspaces.first.display_id

      ticket_create_event = { performer: { type: '3' }, events: [{ name: 'ticket_action', value: 'create' }] }
      set_priority_action = { target: 'ticket', actions: [{ name: 'priority', value: '1' }] }
      ticket_workflow_builder(workspace_id: workspace_id, name: 'test_wf', headers: headers)
        .on_event(ticket_create_event)
        .then_action(set_priority_action)
        .publish!

      api_headers = {
        'Authorization' => generate_authorization_header(admin_user),
        'Content-Type' => 'application/json'
      }

      Sidekiq::Testing.inline! do
        create_ticket(
          subject: 'Automator test ticket',
          description: 'Testing that automator sets priority to low',
          email: admin_user.email,
          priority: 2,
          status: 2,
          headers: api_headers
        )
      end

      expect(response).to have_http_status(:created)
      ticket_json = JSON.parse(response.body)
      ticket_id = ticket_json.dig('ticket', 'id')
      expect(ticket_id).to be_present

      get_ticket(ticket_id: ticket_id, headers: api_headers)

      expect(response).to have_http_status(:ok)
      fetched_ticket = JSON.parse(response.body)
      expect(fetched_ticket.dig('ticket', 'priority')).to eq(1)
    end
  end

  describe 'system_event sla_violated' do
    before do
      Account.current.enable_er_system_events!
      # Sidekiq inline runs jobs after middleware clears tenant; ensure ProcessExecution runs with account set.
      # Worker uses ActsAsTenant.current_tenant (not only Account.current), so set both.
      # Normalize args so worker can read user_id (and other keys) regardless of string/symbol keys from Sidekiq.
      allow_any_instance_of(Workflow::ProcessExecution).to receive(:perform).and_wrap_original do |method, args|
        args = args.with_indifferent_access if args.is_a?(Hash)
        account_id = args[:account_id]
        if account_id.present?
          Sharding.select_shard_of(account_id) do
            account = Account.fetch_by_id(account_id)
            account.make_current
            ActsAsTenant.current_tenant = account
            method.call(args)
          end
        else
          make_account_current do |account|
            ActsAsTenant.current_tenant = account
            method.call(args)
          end
        end
      end
    end

    it 'creates a ticket automator on sla_violated, publishes it, and verifies it runs when ticket SLA is violated', testID: %w[61796731] do
      api_headers = {
        'Authorization' => generate_authorization_header(admin_user),
        'Content-Type' => 'application/json'
      }

      make_account_current do
        workspace_id = Account.current.workspaces.first.display_id

        sla_violated_event = {
          performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:system_event].to_s },
          events: [{ name: 'sla_violated', value: 'sla_violated' }]
        }
        set_priority_action = { target: 'ticket', actions: [{ name: 'priority', value: '3' }] }
        ticket_workflow_builder(workspace_id: workspace_id, name: 'sla_violated_wf', headers: headers)
          .on_event(sla_violated_event)
          .then_action(set_priority_action)
          .publish!

        Sidekiq::Testing.inline! do
          create_ticket(
            subject: 'SLA violator ticket',
            description: 'Ticket that will violate resolution SLA',
            email: admin_user.email,
            priority: 2,
            status: 2,
            headers: api_headers
          )
        end
      end

      expect(response).to have_http_status(:created)
      ticket_json = JSON.parse(response.body)
      ticket_id = ticket_json.dig('ticket', 'id')
      expect(ticket_id).to be_present

      # API returns display_id as "id"; find ticket by display_id (Account.current may be nil in spec context)
      ticket = Helpdesk::Ticket.find_by(account_id: admin_user.account_id, display_id: ticket_id)
      expect(ticket).to be_present, "Ticket with display_id #{ticket_id} not found"
      # Backdate created_at so due_by/frDueBy can be in the past (for SLA violation) but still > created_at (validation)
      ticket.update_columns(created_at: 3.hours.ago, updated_at: 3.hours.ago)
      ticket.update_columns(due_by: 1.hour.ago, frDueBy: 2.hours.ago)
      ticket.ticket_states&.update_columns(first_response_time: nil, resolved_at: nil)

      make_account_current do
        Sidekiq::Testing.inline! do
          ticket.set_sla_violation_flags(manual_workflow_trigger: true, sneaky_save: true)
        end
      end

      get_ticket(ticket_id: ticket_id, headers: api_headers)
      expect(response).to have_http_status(:ok)
      fetched_ticket = JSON.parse(response.body)
      expect(fetched_ticket.dig('ticket', 'priority')).to eq(3)
    end

    context 'when er_subflows is enabled' do
      before do
        make_account_current do
          Account.current.enable_er_wf_execution_job_id!
          Account.current.enable_er_subflows!
        end
      end

      after do
        make_account_current do
          Account.current.clear_er_wf_execution_job_id!
          Account.current.clear_er_subflows!
        end
      end

      it 'creates a ticket automator on sla_violated, publishes it, and verifies it runs when ticket SLA is violated (via WorkflowExecutor)', testID: %w[61796726] do
        api_headers = {
          'Authorization' => generate_authorization_header(admin_user),
          'Content-Type' => 'application/json'
        }

        make_account_current do
          workspace_id = Account.current.workspaces.first.display_id

          sla_violated_event = {
            performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:system_event].to_s },
            events: [{ name: 'sla_violated', value: 'sla_violated' }]
          }
          set_priority_action = { target: 'ticket', actions: [{ name: 'priority', value: '3' }] }
          ticket_workflow_builder(workspace_id: workspace_id, name: 'sla_violated_wf', headers: headers)
            .on_event(sla_violated_event)
            .then_action(set_priority_action)
            .publish!

          Sidekiq::Testing.inline! do
            create_ticket(
              subject: 'SLA violator ticket',
              description: 'Ticket that will violate resolution SLA',
              email: admin_user.email,
              priority: 2,
              status: 2,
              headers: api_headers
            )
          end
        end

        expect(response).to have_http_status(:created)
        ticket_json = JSON.parse(response.body)
        ticket_id = ticket_json.dig('ticket', 'id')
        expect(ticket_id).to be_present

        ticket = Helpdesk::Ticket.find_by(account_id: admin_user.account_id, display_id: ticket_id)
        expect(ticket).to be_present, "Ticket with display_id #{ticket_id} not found"
        ticket.update_columns(created_at: 3.hours.ago, updated_at: 3.hours.ago)
        ticket.update_columns(due_by: 1.hour.ago, frDueBy: 2.hours.ago)
        ticket.ticket_states&.update_columns(first_response_time: nil, resolved_at: nil)

        make_account_current do
          Sidekiq::Testing.inline! do
            ticket.set_sla_violation_flags(manual_workflow_trigger: true, sneaky_save: true)
          end
        end

        get_ticket(ticket_id: ticket_id, headers: api_headers)
        expect(response).to have_http_status(:ok)
        fetched_ticket = JSON.parse(response.body)
        expect(fetched_ticket.dig('ticket', 'priority')).to eq(3)
      end
    end
  end

  describe 'system_event fr_response_sla_violated' do
    before do
      Account.current.enable_er_system_events!
      # Sidekiq inline runs jobs after middleware clears tenant; ensure ProcessExecution runs with account set.
      allow_any_instance_of(Workflow::ProcessExecution).to receive(:perform).and_wrap_original do |method, args|
        args = args.with_indifferent_access if args.is_a?(Hash)
        account_id = args[:account_id]
        if account_id.present?
          Sharding.select_shard_of(account_id) do
            account = Account.fetch_by_id(account_id)
            account.make_current
            ActsAsTenant.current_tenant = account
            method.call(args)
          end
        else
          make_account_current do |account|
            ActsAsTenant.current_tenant = account
            method.call(args)
          end
        end
      end
    end

    it 'creates a ticket automator on fr_response_sla_violated, publishes it, and verifies it runs when first response SLA is violated', testID: %w[61807682 61807681 61797492] do
      api_headers = {
        'Authorization' => generate_authorization_header(admin_user),
        'Content-Type' => 'application/json'
      }

      make_account_current do
        workspace_id = Account.current.workspaces.first.display_id

        fr_response_sla_violated_event = {
          performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:system_event].to_s },
          events: [{ name: 'fr_response_sla_violated', value: 'fr_response_sla_violated' }]
        }
        set_priority_action = { target: 'ticket', actions: [{ name: 'priority', value: '3' }] }
        ticket_workflow_builder(workspace_id: workspace_id, name: 'fr_response_sla_violated_wf', headers: headers)
          .on_event(fr_response_sla_violated_event)
          .then_action(set_priority_action)
          .publish!

        Sidekiq::Testing.inline! do
          create_ticket(
            subject: 'FR SLA violator ticket',
            description: 'Ticket that will violate first response SLA',
            email: admin_user.email,
            priority: 2,
            status: 2,
            headers: api_headers
          )
        end
      end

      expect(response).to have_http_status(:created)
      ticket_json = JSON.parse(response.body)
      ticket_id = ticket_json.dig('ticket', 'id')
      expect(ticket_id).to be_present

      # API returns display_id as "id"; find ticket by display_id (Account.current may be nil in spec context)
      ticket = Helpdesk::Ticket.find_by(account_id: admin_user.account_id, display_id: ticket_id)
      expect(ticket).to be_present, "Ticket with display_id #{ticket_id} not found"
      # Backdate created_at so frDueBy can be in the past (for FR SLA violation) but still > created_at (validation)
      ticket.update_columns(created_at: 2.hours.ago, updated_at: 2.hours.ago)
      # First response SLA violated: frDueBy in past, no first response yet. Resolution SLA not violated.
      ticket.update_columns(frDueBy: 1.hour.ago, due_by: 1.day.from_now)
      ticket.ticket_states&.update_columns(first_response_time: nil, resolved_at: nil)

      make_account_current do
        Sidekiq::Testing.inline! do
          ticket.set_sla_violation_flags(manual_workflow_trigger: true, sneaky_save: true)
        end
      end

      get_ticket(ticket_id: ticket_id, headers: api_headers)
      expect(response).to have_http_status(:ok)
      fetched_ticket = JSON.parse(response.body)
      expect(fetched_ticket.dig('ticket', 'priority')).to eq(3)
    end

    context 'when er_subflows is enabled' do
      before do
        make_account_current do
          Account.current.enable_er_wf_execution_job_id!
          Account.current.enable_er_subflows!
        end
      end

      after do
        make_account_current do
          Account.current.clear_er_wf_execution_job_id!
          Account.current.clear_er_subflows!
        end
      end

      it 'creates a ticket automator on fr_response_sla_violated, publishes it, and verifies it runs when first response SLA is violated (via WorkflowExecutor)', testID: %w[61797491] do
        api_headers = {
          'Authorization' => generate_authorization_header(admin_user),
          'Content-Type' => 'application/json'
        }

        make_account_current do
          workspace_id = Account.current.workspaces.first.display_id

          fr_response_sla_violated_event = {
            performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:system_event].to_s },
            events: [{ name: 'fr_response_sla_violated', value: 'fr_response_sla_violated' }]
          }
          set_priority_action = { target: 'ticket', actions: [{ name: 'priority', value: '3' }] }
          ticket_workflow_builder(workspace_id: workspace_id, name: 'fr_response_sla_violated_wf', headers: headers)
            .on_event(fr_response_sla_violated_event)
            .then_action(set_priority_action)
            .publish!

          Sidekiq::Testing.inline! do
            create_ticket(
              subject: 'FR SLA violator ticket',
              description: 'Ticket that will violate first response SLA',
              email: admin_user.email,
              priority: 2,
              status: 2,
              headers: api_headers
            )
          end
        end

        expect(response).to have_http_status(:created)
        ticket_json = JSON.parse(response.body)
        ticket_id = ticket_json.dig('ticket', 'id')
        expect(ticket_id).to be_present

        ticket = Helpdesk::Ticket.find_by(account_id: admin_user.account_id, display_id: ticket_id)
        expect(ticket).to be_present, "Ticket with display_id #{ticket_id} not found"
        ticket.update_columns(created_at: 2.hours.ago, updated_at: 2.hours.ago)
        ticket.update_columns(frDueBy: 1.hour.ago, due_by: 1.day.from_now)
        ticket.ticket_states&.update_columns(first_response_time: nil, resolved_at: nil)

        make_account_current do
          Sidekiq::Testing.inline! do
            ticket.set_sla_violation_flags(manual_workflow_trigger: true, sneaky_save: true)
          end
        end

        get_ticket(ticket_id: ticket_id, headers: api_headers)
        expect(response).to have_http_status(:ok)
        fetched_ticket = JSON.parse(response.body)
        expect(fetched_ticket.dig('ticket', 'priority')).to eq(3)
      end
    end
  end

  it 'creates a ticket without automator setup in example, and verifies published automator runs on ticket create', testID: 'FR-XXXX' do
    workspace_id = Account.current.workspaces.find_by!(primary: true).display_id

    ticket_create_event = { performer: { type: '3' }, events: [{ name: 'ticket_action', value: 'create' }] }
    set_priority_action = { target: 'ticket', actions: [{ name: 'priority', value: '1' }] }
    ticket_workflow_builder(workspace_id: workspace_id, name: "test_wf_#{SecureRandom.hex(4)}", headers: headers)
      .on_event(ticket_create_event)
      .then_action(set_priority_action)
      .publish!

    api_headers = {
      'Authorization' => generate_authorization_header(admin_user),
      'Content-Type' => 'application/json'
    }

    Sidekiq::Testing.inline! do
      create_ticket(
        subject: 'Automator test ticket',
        description: 'Testing that automator sets priority to low',
        email: admin_user.email,
        priority: 2,
        status: 2,
        headers: api_headers
      )
    end

    expect(response).to have_http_status(:created)
    ticket_json = JSON.parse(response.body)
    ticket_id = ticket_json.dig('ticket', 'id')
    expect(ticket_id).to be_present

    get_ticket(ticket_id: ticket_id, headers: api_headers)

    expect(response).to have_http_status(:ok)
    fetched_ticket = JSON.parse(response.body)
    expect(fetched_ticket.dig('ticket', 'priority')).to eq(1)
  end

  describe 'archived cross-workspace ticket custom field placeholders' do
    include WorkspaceHelper
    include Ticket::TicketFieldsTestHelper
    include WorkflowsHelper

    def api_name_for_field(field_name)
      field_name.to_s.split('_')[0...-1].join('_')
    end

    def refresh_field_caches!(workspace)
      Account.current.clear_ticket_fields_from_cache
      Account.current.clear_all_ticket_custom_fields if Account.current.respond_to?(:clear_all_ticket_custom_fields)
      workspace.clear_ticket_fields_from_cache
      workspace.clear_all_ticket_custom_fields if workspace.respond_to?(:clear_all_ticket_custom_fields)
      Cache::Memcache::Workspace.clear_field_caches(
        account_id: Account.current.id,
        entity: 'Helpdesk::TicketField',
        workspace_id: workspace.display_id
      )
    end

    it 'includes custom field value in workflow note when duplicate name field is archived only in another workspace',
       testID: 'TC-CF-ARCHIVED-CROSS-WS-PLACEHOLDER' do
      workflow = nil
      primary_ws = Workspace.primary_workspace
      secondary_ws = create_workspaces(
        name: "CF-PH-WS-#{SecureRandom.hex(4)}",
        template_type: Workspace::TEMPLATE_TYPE[:it]
      )
      expect(secondary_ws).to be_persisted

      field_slug = "cfph#{SecureRandom.hex(5)}"

      primary_ws.make_current
      field_primary = create_custom_field(field_slug, 'text', { workspace_id: primary_ws.display_id })

      secondary_ws.make_current
      field_secondary = create_custom_field(field_slug, 'text', { workspace_id: secondary_ws.display_id })

      expect(field_primary.name).to eq(field_secondary.name)

      field_secondary.reload
      field_secondary.state = Helpdesk::TicketField::FIELD_STATES[:archived]
      field_secondary.save!

      refresh_field_caches!(primary_ws)
      refresh_field_caches!(secondary_ws)

      token = api_name_for_field(field_primary.name)
      note_marker = "NOTE_MARKER_#{SecureRandom.hex(4)}"
      note_html = "<p>#{note_marker}{{ticket.#{token}}}</p>"
      expected_value = "PlaceholderValue#{SecureRandom.hex(4)}"

      allow_any_instance_of(Account).to receive(:workflow_feature_enabled?).and_return(true)

      workflow = create_consolidated_workflow(
        name: "CF cross-ws placeholder #{SecureRandom.hex(4)}",
        description: 'Regression: ticket create adds note with custom field placeholder',
        status: Workflow::STATES[:active],
        position: 1,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        workspace_id: primary_ws.display_id,
        additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1,
          data: {
            performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s },
            events: [{ name: 'ticket_action', value: 'create' }]
          },
          flow: { 1 => 40_001 },
          label: 'On ticket create',
          nodes: [{
            wf_node: 40_001,
            label: 'Add note with placeholder',
            data: {
              target: 'ticket',
              actions: [{
                name: 'add_note',
                body_html_add_note0: note_html,
                identity: 'add_note0',
                private: 'true'
              }]
            }
          }]
        }]
      )
      expect(workflow).to be_present
      expect(workflow.status).to eq(Workflow::STATES[:active])

      api_headers = {
        'Content-Type' => 'application/json',
        'Accept' => 'application/json',
        'Authorization' => generate_authorization_header(admin_user)
      }

      create_ticket(
        subject: "CF cross-workspace placeholder #{SecureRandom.hex(4)}",
        description: '<p>integration</p>',
        email: admin_user.email,
        status: 2,
        priority: 1,
        source: 2,
        type: 'Incident',
        workspace_id: primary_ws.display_id,
        custom_fields: { token.to_sym => expected_value },
        headers: api_headers
      )

      expect(response).to have_http_status(:created)

      parsed = JSON.parse(response.body)
      display_id = parsed.dig('ticket', 'id')
      ticket = Helpdesk::Ticket.find_by(display_id: display_id)
      expect(ticket).to be_present

      @account.make_current
      ActsAsTenant.current_tenant = @account
      Sidekiq::Testing.inline! do
        @account.make_current
        ActsAsTenant.current_tenant = @account
        enqueue_workflow({ 'ticket_action' => 'create' }, ticket.id, admin_user.id, 'Helpdesk::Ticket')
      end

      workflow_note = ticket.notes.reload.find { |n| n.body_html.to_s.include?(note_marker) }
      expect(workflow_note).to be_present
      expect(workflow_note.body_html).to include(expected_value)
    ensure
      workflow&.destroy rescue nil
    end
  end

end
