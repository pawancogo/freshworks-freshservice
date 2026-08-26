# frozen_string_literal: true

require_relative '../../spec_helper'
module Ticket
  RSpec.describe MergeTicketsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::Ticket::TicketsTestHelper)
    include(::AttachmentHelper)
    include WorkspaceTestHelper
    include ControllerTestHelper
    include ClientHelper

    before do
      setup
      stub_private_api
      allow_any_instance_of(Portal).to receive(:validate_cert_request_needed?).and_return(false)
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
      allow_any_instance_of(Client).to receive(:create_or_update_workspace_at_fid).and_return(true)
    end
    def request_params
      { format: :json }
    end

    def timesheet_form_setup
      @account.time_sheet_form.destroy if @account.time_sheet_form
      time_sheet_form = @account.build_time_sheet_form(name:  'Time Sheet Form'.freeze, fields: FormService::TimeSheetFields.get_default_fields)
      time_sheet_form.save!
    end

    let(:group) { create_group(@account) }
    let(:target_ticket) { create_ticket }
    let(:source_tickets) do
      tickets = []
      2.times do
        tickets << create_ticket
      end
      tickets
    end

    def create_msp_client
      msp_client = Client.msp_client || Client.create!({ name: Faker::Name.name, state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, template_type: Workspace::TEMPLATE_TYPE[:it], primary: false, display_id: Client::MSP_CLIENT_DISPLAY_ID, workspace_strategy_attributes: { strategy_type: WorkspaceStrategy.strategy_types[:client], meta_data: {}, location_attributes: { name: Faker::Name.name } } })
      unless msp_client.portal
        msp_client_portal = Portal.create!({ name: Faker::Name.name, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" })
        WorkspaceSharedSetting.create!({account: @account, workspace: msp_client, setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal], setting_id: msp_client_portal.id, created_by: @account.users.last.email})
      end
      msp_client
    end

    describe 'POST #merge' do
      shared_context 'merge tickets valid scenarios' do
        it 'validates tickets for merge successfully' do
          params = { source: ({ ticket_ids: source_tickets.map(&:display_id) }), target: ({ ticket_id: target_ticket.display_id }) }
          post :merge, construct_params(params)
          expect(response).to have_http_status(:ok)
          expect(parsed_response['target']['ticket_id']).to eq(params[:target][:ticket_id])
          expect(parsed_response['source']['ticket_ids'].sort).to eq(params[:source][:ticket_ids].sort)
        end
      end

      context 'invalid cases' do
        context 'when target params are absent' do
          it 'should return error' do
            params = { source: ({ ticket_ids: ([source_tickets.first.display_id]) }) }
            post :merge, construct_params(params)
            expect(response).to have_http_status(:bad_request)
            match_json([bad_request_error_pattern('target', :missing_field)])
          end
        end

        context 'when source params are absent' do
          it 'should return error' do
            params = { target: ({ ticket_id: target_ticket.display_id }) }
            post :merge, construct_params(params)
            expect(response).to have_http_status(:bad_request)
            match_json([bad_request_error_pattern('source', :missing_field)])
          end
        end

        context 'when source and target params are absent' do
          it 'should return error' do
            post :merge, construct_params({})
            expect(response).to have_http_status(:bad_request)
            match_json([bad_request_error_pattern('source', :missing_field), bad_request_error_pattern('target', :missing_field)])
          end
        end

        context 'when source and target tickets are the same' do
          it 'should return error' do
            params = { source: ({ ticket_ids: ([source_tickets.first.display_id]) }), target: ({ ticket_id: source_tickets.first.display_id }) }
            post :merge, construct_params(params)
            expect(response).to have_http_status(:bad_request)
            match_json([bad_request_error_pattern(:duplicate_value, nil, append_msg: I18n.t('api_error_messages.merge.duplicate_ticket'), code: :invalid_value)])
          end
        end

        context 'when source tickets have negative values' do
          it 'should return error' do
            params = { source: ({ ticket_ids: ([-1]) }), target: ({ ticket_id: Faker::Number.number(digits: 8).to_i }) }
            post :merge, construct_params(params)
            expect(response).to have_http_status(:bad_request)
            match_json([bad_request_error_pattern(:source_ticket_ids, nil, append_msg: "It should contain elements that are in the 'positive integers array' format", code: :array_invalid_format)])
          end
        end

        context 'when target ticket is negative' do
          it 'should return error' do
            params = { source: ({ ticket_ids: ([source_tickets.first.display_id]) }), target: ({ ticket_id: -1 }) }
            post :merge, construct_params(params)
            expect(response).to have_http_status(:bad_request)
            match_json([bad_request_error_pattern(:target_ticket_id, nil, append_msg: 'It should contain elements of type positive integer only', code: :array_datatype_mismatch)])
          end
        end

        context 'when source tickets are invalid' do
          let(:invalid_ticket_display_id1) { Faker::Number.number(digits: 8).to_i }
          let(:invalid_ticket_display_id2) { Faker::Number.number(digits: 9).to_i }

          it 'should return error' do
            params = { source: ({ ticket_ids: ([invalid_ticket_display_id1, invalid_ticket_display_id2 ]) }), target: ({ ticket_id: target_ticket.display_id }) }
            post :merge, construct_params(params)
            match_json([bad_request_error_pattern(:source_tickets, nil, append_msg: I18n.t('api_error_messages.merge.invalid_tickets', list: [invalid_ticket_display_id1, invalid_ticket_display_id2].join(', ')), code: :invalid_value)])
          end
        end

        context 'when target ticket is invalid' do
          let(:invalid_ticket_display_id) { Faker::Number.number(digits: 8).to_i }

          it 'should return error' do
            params = { source: ({ ticket_ids: ([source_tickets.first.display_id]) }), target: ({ ticket_id: invalid_ticket_display_id }) }
            post :merge, construct_params(params)
            match_json([bad_request_error_pattern(:target_tickets, nil, append_msg: I18n.t('api_error_messages.merge.invalid_tickets', list: invalid_ticket_display_id), code: :invalid_value)])
          end
        end

        context 'when more than 100 ticket IDs are provided' do
          it 'should return error' do
            ids = (1..110).to_a
            params = { source: { ticket_ids: ids }, target: { ticket_id: source_tickets.first.display_id } }
            post :merge, params: construct_params(params)[:params]
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors'][0]['message']).to eq('max_ticket_count_limit_exceeded')
          end
        end

        context 'when source tickets are empty' do
          it 'should return error' do
            params = { source: ({ ticket_ids: ([]) }), target: ({ ticket_id: target_ticket.display_id }) }
            post :merge, construct_params(params)
            expect(response).to have_http_status(:bad_request)
            match_json([bad_request_error_pattern(:source_ticket_ids, nil, append_msg: 'It should not be blank as this is a mandatory field', code: :invalid_value)])
          end
        end

        context 'when account mode is MSP', account_mode: :msp do
          before do
            allow(account).to receive(:workspace_form_from_cache).and_return(workspace_form)
            allow(workspace_form).to receive_messages(fields: [], active_multi_select_fields: [], custom_fields: [], flat_fields: [])
          end

          let(:workspace_form) { instance_double('WorkspaceForm', id: 1) }
          let!(:msp_client) { create_msp_client }
          let!(:test_workspace) { Client.create!({ name: Faker::Name.name, state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, primary: false, workspace_strategy_attributes: { strategy_type: WorkspaceStrategy.strategy_types[:client], meta_data: {}, location_attributes: { name: Faker::Name.name } } }) }

          context 'when source and target tickets are in different workspaces' do
            before do
              allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
              source_tickets
              source_tickets.last.update(workspace_id: msp_client.display_id)
              target_ticket
              test_role = @account.roles.find_by(name: 'IT Supervisor')
              ws_info = {
                workspace_info: [
                  { workspace_id: msp_client.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] },
                  { workspace_id: test_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] }
                ]
              }
              allow_any_instance_of(WorkspacePrivilege).to receive(:skip_user_workspace_addition_email).and_return(true)
              @agent = add_test_esm_agent(@account, ws_info)
              login_as(@agent)
            end

            # it 'should return error' do
            #   params = { source: ({ ticket_ids: source_tickets.map(&:display_id) }), target: ({ ticket_id: target_ticket.display_id }) }
            #   post :merge, construct_params(params)
            #   expect(response).to have_http_status(:bad_request)
            #   match_json([bad_request_error_pattern(:source_tickets, nil, append_msg: I18n.t('api_error_messages.merge.client_mismatch'), code: :invalid_value)])
            # end
          end
        end
      end
      context 'valid cases' do
        include_context 'merge tickets valid scenarios'

        context 'when account is MSP', account_mode: :msp do
          before do
            allow(account).to receive(:workspace_form_from_cache).and_return(workspace_form)
            allow(workspace_form).to receive_messages(fields: [], active_multi_select_fields: [], custom_fields: [], flat_fields: [])
          end

          let(:workspace_form) { instance_double('WorkspaceForm', id: 1) }
          let!(:msp_client) { create_msp_client }

          include_context 'merge tickets valid scenarios'
        end
      end
    end

    describe 'POST #complete_merge' do
      shared_context 'complete merge valid scenarios' do
        it 'merges tickets successfully' do
          params = construct_complete_merge_params(source_tickets.first, target_ticket)
          Sidekiq::Testing.inline! { post :complete_merge, params }
          expect(response).to have_http_status(:ok)
        end

        context 'when tickets have private notes' do
          it 'merges tickets successfully with private notes' do
            params = { target: ({ ticket_id: target_ticket.display_id, note: ("Tickets with ids #{source_tickets.first.display_id} and #{source_tickets.last.display_id} are merged into this ticket."), is_private: true }), source: ({ ticket_ids: source_tickets.map(&:display_id), note: ("This ticket is closed and merged into ticket #{target_ticket.display_id}"), is_private: true }) }
            Sidekiq::Testing.inline! do
              post :complete_merge, params: construct_params(params)[:params]
            end
            expect(response).to have_http_status(:ok)
            expect(params[:source][:ticket_ids].count).to(eq(parsed_response['count']))
            expect(params[:target][:ticket_id]).to(eq(parsed_response['target']['ticket_id']))
            expect(params[:source][:ticket_ids].sort).to(eq(parsed_response['source']['ticket_ids'].sort))
            merged_tickets = @account.tickets.find([target_ticket.id, source_tickets.first.id, source_tickets.last.id])
            last_target_note = merged_tickets[0].notes.last
            expect(last_target_note.full_text).to eq("Tickets with ids #{source_tickets.first.display_id} and #{source_tickets.last.display_id} are merged into this ticket.")
            expect(last_target_note.private).to be_truthy
            expect(merged_tickets[1].status).to(eq(Ticket::TicketField::TicketStatus::CLOSED))
            last_source1_note = merged_tickets[1].notes.last
            expect(last_source1_note.full_text).to eq("This ticket is closed and merged into ticket #{target_ticket.display_id}")
            expect(last_source1_note.private).to be_truthy
            expect(merged_tickets[2].status).to(eq(Ticket::TicketField::TicketStatus::CLOSED))
            last_source2_note = merged_tickets[2].notes.last
            expect(last_source2_note.full_text).to eq("This ticket is closed and merged into ticket #{target_ticket.display_id}")
            expect(last_source2_note.private).to be_truthy
          end
        end

        context 'when tickets have private notes and timesheets' do
          before do
            timesheet_form_setup
            allow(Current::SidekiqPayloadToS3).to receive(:sidekiq_payload_to_s3_enabled?).and_return(false)
          end

          it 'merges tickets successfully with private notes and timesheets' do
            timesheet = FactoryBot.create(:time_sheet, user_id: @agent.id, workable_id: source_tickets.first.id, account_id: @account.id, billable: 1, note: 'tkt timer')
            params = { target: ({ ticket_id: target_ticket.display_id, note: ("Tickets with ids #{source_tickets.first.display_id} and #{source_tickets.last.display_id} are merged into this ticket."), is_private: true }), source: ({ ticket_ids: source_tickets.map(&:display_id), note: ("This ticket is closed and merged into ticket #{target_ticket.display_id}"), is_private: true }) }
            Sidekiq::Testing.inline! do
              post :complete_merge, params: construct_params(params)[:params]
            end
            expect(response).to have_http_status(:ok)
            expect(params[:source][:ticket_ids].count).to(eq(parsed_response['count']))
            expect(params[:target][:ticket_id]).to(eq(parsed_response['target']['ticket_id']))
            expect(params[:source][:ticket_ids].sort).to(eq(parsed_response['source']['ticket_ids'].sort))
            merged_tickets = @account.tickets.find([target_ticket.id, source_tickets.first.id, source_tickets.last.id])
            last_target_note = merged_tickets[0].notes.last
            expect(last_target_note.full_text).to eq("Tickets with ids #{source_tickets.first.display_id} and #{source_tickets.last.display_id} are merged into this ticket.")
            expect(last_target_note.private).to be_truthy
            expect(merged_tickets[1].status).to(eq(Ticket::TicketField::TicketStatus::CLOSED))
            last_source1_note = merged_tickets[1].notes.last
            expect(last_source1_note.full_text).to eq("This ticket is closed and merged into ticket #{target_ticket.display_id}")
            expect(last_source1_note.private).to be_truthy
            expect(merged_tickets[2].status).to(eq(Ticket::TicketField::TicketStatus::CLOSED))
            last_source2_note = merged_tickets[2].notes.last
            expect(last_source2_note.full_text).to eq("This ticket is closed and merged into ticket #{target_ticket.display_id}")
            expect(last_source2_note.private).to be_truthy
            expect(timesheet.reload.workable_id).to eq(target_ticket.id)
          end

          it 'merges tickets successfully with timesheets when advanced_time_tracking enabled (MSP)' do
            stub_request(:put, "#{TimeTracking::Constants::Base::TTAAS_MGMT_CONFIG[:endpoint]}#{TimeTracking::Constants::Base::TT_BASE_URI}/time-entries/bulk-update")
              .with(
              headers: { 'Content-Type' => 'application/json' },
              body: hash_including(
              'action' => 'merge',
              'payload' => hash_including(
                'target_parent_workable_id' => target_ticket.display_id,
                'target_parent_workable_db_id' => target_ticket.id,
                'source_parent_workable_id' => source_tickets.map(&:display_id),
                'workable_type' => 'Helpdesk::Ticket',
                'updated_at' => Time.zone.now
              )
              )
              )
              .to_return(status: 202, body: '', headers: { 'Content-Type' => 'application/json' })
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return({})
            allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
            allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
            params = { target: ({ ticket_id: target_ticket.display_id, note: ("Tickets with ids #{source_tickets.first.display_id} and #{source_tickets.last.display_id} are merged into this ticket."), is_private: true }), source: ({ ticket_ids: source_tickets.map(&:display_id), note: ("This ticket is closed and merged into ticket #{target_ticket.display_id}"), is_private: true }) }
            Sidekiq::Testing.inline! do
              post :complete_merge, params: construct_params(params)[:params]
            end
            expect(response).to have_http_status(:ok)
            expect(params[:source][:ticket_ids].count).to(eq(parsed_response['count']))
            expect(params[:target][:ticket_id]).to(eq(parsed_response['target']['ticket_id']))
            expect(params[:source][:ticket_ids].sort).to(eq(parsed_response['source']['ticket_ids'].sort))
            merged_tickets = @account.tickets.find([target_ticket.id, source_tickets.first.id, source_tickets.last.id])
            last_target_note = merged_tickets[0].notes.last
            expect(last_target_note.full_text).to eq("Tickets with ids #{source_tickets.first.display_id} and #{source_tickets.last.display_id} are merged into this ticket.")
            expect(last_target_note.private).to be_truthy
            expect(merged_tickets[1].status).to(eq(Ticket::TicketField::TicketStatus::CLOSED))
            last_source1_note = merged_tickets[1].notes.last
            expect(last_source1_note.full_text).to eq("This ticket is closed and merged into ticket #{target_ticket.display_id}")
            expect(last_source1_note.private).to be_truthy
            expect(merged_tickets[2].status).to(eq(Ticket::TicketField::TicketStatus::CLOSED))
            last_source2_note = merged_tickets[2].notes.last
            expect(last_source2_note.full_text).to eq("This ticket is closed and merged into ticket #{target_ticket.display_id}")
            expect(last_source2_note.private).to be_truthy
          end
        end

        context 'when tickets have public notes' do
          it 'merges tickets with public notes' do
            params = { target: ({ ticket_id: target_ticket.display_id, note: ("Tickets with ids #{source_tickets.first.display_id} and #{source_tickets.last.display_id} are merged into this ticket."), is_private: false }), source: ({ ticket_ids: source_tickets.map(&:display_id), note: ("This ticket is closed and merged into ticket #{target_ticket.display_id}"), is_private: false }) }
            Sidekiq::Testing.inline! { post :complete_merge, construct_params(params) }
            expect(response).to have_http_status(:ok)
            merged_tickets = @account.tickets.find([target_ticket.id, source_tickets.first.id, source_tickets.last.id])
            last_target_note = merged_tickets[0].notes.last
            expect("Tickets with ids #{source_tickets.first.display_id} and #{source_tickets.last.display_id} are merged into this ticket.").to(eq(last_target_note.full_text))
            expect(last_target_note.private).to be_falsey
            expect(merged_tickets[1].status).to(eq(Ticket::TicketField::TicketStatus::CLOSED))
            last_source1_note = merged_tickets[1].notes.last
            expect(last_source1_note.full_text).to(eq("This ticket is closed and merged into ticket #{target_ticket.display_id}"))
            expect(last_source1_note.private).to be_falsey
            expect(merged_tickets[2].status).to(eq(Ticket::TicketField::TicketStatus::CLOSED))
            last_source2_note = merged_tickets[2].notes.last
            expect(last_source2_note.full_text).to(eq("This ticket is closed and merged into ticket #{target_ticket.display_id}"))
            expect(last_source2_note.private).to be_falsey
          end
        end

        context 'when tickets have private notes' do
          it 'merges tickets successfully with private notes' do
            params = { target: ({ ticket_id: target_ticket.display_id, note: ("Tickets with ids #{source_tickets.first.display_id} and #{source_tickets.last.display_id} are merged into this ticket."), is_private: true }), source: ({ ticket_ids: source_tickets.map(&:display_id), note: ("This ticket is closed and merged into ticket #{target_ticket.display_id}"), is_private: true }) }
            Sidekiq::Testing.inline! do
              post :complete_merge, params: construct_params(params)[:params]
            end
            expect(response).to have_http_status(:ok)
            expect(params[:source][:ticket_ids].count).to(eq(parsed_response['count']))
            expect(params[:target][:ticket_id]).to(eq(parsed_response['target']['ticket_id']))
            expect(params[:source][:ticket_ids].sort).to(eq(parsed_response['source']['ticket_ids'].sort))
            merged_tickets = @account.tickets.find([target_ticket.id, source_tickets.first.id, source_tickets.last.id])
            last_target_note = merged_tickets[0].notes.last
            expect(last_target_note.full_text).to eq("Tickets with ids #{source_tickets.first.display_id} and #{source_tickets.last.display_id} are merged into this ticket.")
            expect(last_target_note.private).to be_truthy
            expect(merged_tickets[1].status).to(eq(Ticket::TicketField::TicketStatus::CLOSED))
            last_source1_note = merged_tickets[1].notes.last
            expect(last_source1_note.full_text).to eq("This ticket is closed and merged into ticket #{target_ticket.display_id}")
            expect(last_source1_note.private).to be_truthy
            expect(merged_tickets[2].status).to(eq(Ticket::TicketField::TicketStatus::CLOSED))
            last_source2_note = merged_tickets[2].notes.last
            expect(last_source2_note.full_text).to eq("This ticket is closed and merged into ticket #{target_ticket.display_id}")
            expect(last_source2_note.private).to be_truthy
          end
        end

        context 'when tickets have attachments' do
          let(:file) { fixture_file_upload('/attachment.txt', 'text/plain', :binary) }

          before do
            allow_any_instance_of(Helpdesk::Attachment).to receive(:resource).and_return(file)
            stub_attachment_virus_check_test
          end
          let(:source_ticket_with_attachment) { create_ticket({ status: 2, attachments: ({ resource: file, description: Faker::Lorem.characters(number: 10) }) }) }

          it 'merges ticket with attachments' do
            Sidekiq::Testing.inline! do
              post :complete_merge, construct_params(target: ({ ticket_id: target_ticket.display_id, note: ("Tickets with ids #{source_tickets.first.display_id} and #{source_ticket_with_attachment.display_id} are merged into this ticket."), is_private: false }), source: ({ ticket_ids: [source_tickets.first.display_id, source_ticket_with_attachment.display_id], note: ("This ticket is closed and merged into ticket #{target_ticket.display_id}"), is_private: false }))
            end
            expect(response).to have_http_status(:ok)
            target_ticket.reload
            first_target_note_attachment = target_ticket.notes.exclude_source('meta')[1].attachments
            note_attachment = first_target_note_attachment.first
            expect(note_attachment).not_to be_nil
            expect(note_attachment.attachable_type).to eq('Helpdesk::Note')
          end
        end

        context 'for public API' do
          before { stub_public_api }
          after { stub_private_api }

          it 'merges tickets successfully' do
            params = { source: { ticket_ids: source_tickets.map(&:display_id) }, target: { ticket_id: target_ticket.display_id } }
            post :complete_merge, params: params, format: :json
            expect(response).to have_http_status(:ok)
          end

          context 'when private notes are present' do
            it 'merges tickets with notes' do
              Sidekiq::Testing.inline! do
                post :complete_merge, construct_complete_merge_params(source_tickets.first, target_ticket)
              end
              expect(response).to have_http_status(:ok)
              expect(target_ticket.reload.notes.last.full_text).to eq("Ticket with id #{source_tickets.first.display_id} is merged into this ticket.")
              expect(source_tickets.first.reload.notes.last.full_text).to eq("This ticket is closed and merged into ticket #{target_ticket.display_id}.")
              expect(source_tickets.first.reload.status).to eq(Ticket::TicketField::TicketStatus::CLOSED)
            end
          end
        end
      end

      context 'invalid scenarios' do
        context 'for public API' do
          before { stub_public_api }
          after { stub_private_api }

          context 'when more than 99 source ticket IDs are provided' do
            it 'should return error' do
              params = { source: { ticket_ids: (1..100).to_a }, target: { ticket_id: target_ticket.display_id } }
              post :complete_merge, params: params, format: :json
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response['errors'][0]['message']).to eq('max_ticket_count_limit_exceeded')
            end
          end

          context 'when source and target tickets are invalid' do
            let(:fake_source_ticket_id) { Faker::Number.number(digits: 8).to_i }
            let(:fake_source_ticket_id2) { Faker::Number.number(digits: 9).to_i }
            let(:fake_target_ticket_id) { Faker::Number.number(digits: 7).to_i }

            it 'raises error' do
              params = { source: ({ ticket_ids: ([fake_source_ticket_id, fake_source_ticket_id2]) }), target: ({ ticket_id: fake_target_ticket_id }) }
              post :complete_merge, params: params, format: :json
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern(:source_tickets, nil, append_msg: I18n.t('api_error_messages.merge.invalid_tickets', list: [fake_source_ticket_id, fake_source_ticket_id2].join(', ')), code: :invalid_value), bad_request_error_pattern(:target_tickets, nil, append_msg: I18n.t('api_error_messages.merge.invalid_tickets', list: fake_target_ticket_id), code: :invalid_value)])
            end
          end

          context 'when target ticket is empty' do
            let(:fake_source_ticket_id) { Faker::Number.number(digits: 8).to_i }
            let(:fake_source_ticket_id2) { Faker::Number.number(digits: 9).to_i }
            it 'raises error' do
              params = { source: ({ ticket_ids: ([fake_source_ticket_id, fake_source_ticket_id2]) }), target: ({}) }
              post :complete_merge, params: params, format: :json
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern(:target, nil, append_msg: 'It should not be blank as this is a mandatory field', code: :invalid_value)])
            end
          end

          context 'when source tickets are empty' do
            it 'raises error' do
              params = { source: ({ ticket_ids: ([]) }), target: ({ ticket_id: target_ticket.display_id }) }
              post :complete_merge, params: params, format: :json
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern(:source_ticket_ids, nil, append_msg: 'It should not be blank as this is a mandatory field', code: :invalid_value)])
            end
          end

          context 'when target ticket is negative' do
            it 'raises error' do
              params = { source: ({ ticket_ids: ([source_tickets.first.display_id]) }), target: ({ ticket_id: -1 }) }
              post :complete_merge, params: params, format: :json
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern(:target_ticket_id, nil, append_msg: 'It should contain elements of type positive integer only', code: :array_datatype_mismatch)])
            end
          end

          context 'when source tickets are negative' do
            it 'raises error' do
              params = { source: ({ ticket_ids: ([-1]) }), target: ({ ticket_id: target_ticket.display_id }) }
              post :complete_merge, params: params, format: :json
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern(:source_ticket_ids, nil, append_msg: "It should contain elements that are in the 'positive integers array' format", code: :array_invalid_format)])
            end
          end

          context 'when source and target tickets are negative' do
            it 'raises error' do
              params = { source: ({ ticket_ids: ([-1]) }), target: ({ ticket_id: -2 }) }
              post :complete_merge, params: params, format: :json
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern(:source_ticket_ids, nil, append_msg: "It should contain elements that are in the 'positive integers array' format", code: :array_invalid_format)])
            end
          end

          context 'when source and target tickets are the same' do
            it 'raises error' do
              params = { source: ({ ticket_ids: ([source_tickets.first.display_id]) }), target: ({ ticket_id: source_tickets.first.display_id }) }
              post :complete_merge, params: params, format: :json
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern(:duplicate_value, nil, append_msg: I18n.t('api_error_messages.merge.duplicate_ticket'), code: :invalid_value)])
            end
          end

          context 'when target param is missing' do
            it 'raises error' do
              params = { source: ({ ticket_ids: ([source_tickets.first.display_id]) }) }
              post :complete_merge, params: params, format: :json
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern('target', :missing_field)])
            end
          end
        end
      end
      context 'valid scenarios' do
        include_context 'complete merge valid scenarios'

        context 'when account is MSP', account_mode: :msp do
          before do
            allow(account).to receive(:workspace_form_from_cache).and_return(workspace_form)
            allow(workspace_form).to receive_messages(fields: [], active_multi_select_fields: [], custom_fields: [], flat_fields: [])
          end

          let(:workspace_form) { instance_double('WorkspaceForm', id: 1) }
          let!(:msp_client) { create_msp_client }

          # include_context 'complete merge valid scenarios'
        end
      end

    end

    context 'when account is MSP', account_mode: :msp do
      context 'when msp_client_acl is enabled' do
        before do
          @account.enable_msp_client_acl!
        end

        after do
          @account.clear_msp_client_acl!
        end

        let(:role) { create_role(privilege_list: %w[manage_tickets merge_or_split_ticket]) }
        let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
        let(:client) { create_client }
        let(:group) { create_group(@account, { workspace_id: global_workspace_id }) }
        let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, group_id: group_id, workspace_info: workspace_info }) }
        let(:msp_target_ticket) { create_ticket({workspace_id: client.display_id}) }
        let(:msp_source_tickets) do
          tickets = []
          2.times do
            tickets << create_ticket({workspace_id: client.display_id})
          end
          tickets
        end
        let(:group_id) { nil }
        let(:workspace_info) { [] }

        before do
          login_as(user)
        end

        # Shared examples for merge ticket specs
        shared_examples 'successful merge ticket' do
          it 'validates tickets for merge successfully' do
            params = { source: ({ ticket_ids: msp_source_tickets.map(&:display_id) }), target: ({ ticket_id: msp_target_ticket.display_id }) }
            post :merge, construct_params(params)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['target']['ticket_id']).to eq(params[:target][:ticket_id])
            expect(parsed_response['source']['ticket_ids'].sort).to eq(params[:source][:ticket_ids].sort)
          end
        end

        shared_examples 'access denied for merge ticket' do
          it 'renders access denied for merge validation' do
            params = { source: ({ ticket_ids: msp_source_tickets.map(&:display_id) }), target: ({ ticket_id: msp_target_ticket.display_id }) }
            post :merge, construct_params(params)
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to be_present
            expect(parsed_response['errors']).to include(bad_request_error_pattern(:target_tickets, nil, append_msg: "Either you do not have access to following ticket or they do not exist: #{msp_target_ticket.display_id}", code: 'invalid_value').stringify_keys!)
            expect(parsed_response['errors']).to include(bad_request_error_pattern(:source_tickets, nil, append_msg: "Either you do not have access to following ticket or they do not exist: #{msp_source_tickets.map(&:display_id).join(', ')}", code: 'invalid_value').stringify_keys!)
          end
        end

        shared_examples 'successful complete merge ticket' do
          it 'merges tickets successfully' do
            params = construct_complete_merge_params(msp_source_tickets.first, msp_target_ticket)
            Sidekiq::Testing.inline! { post :complete_merge, params }
            expect(response).to have_http_status(:ok)
            expect(parsed_response['target']['ticket_id']).to eq(msp_target_ticket.display_id)
            expect(parsed_response['source']['ticket_ids']).to include(msp_source_tickets.first.display_id)
          end
        end

        shared_examples 'access denied for complete merge ticket' do
          it 'renders access denied for complete merge' do
            params = construct_complete_merge_params(msp_source_tickets.first, msp_target_ticket)
            post :complete_merge, params
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to be_present
            expect(parsed_response['errors']).to include(bad_request_error_pattern(:target_tickets, nil, append_msg: "Either you do not have access to following ticket or they do not exist: #{msp_target_ticket.display_id}", code: 'invalid_value').stringify_keys!)
            expect(parsed_response['errors']).to include(bad_request_error_pattern(:source_tickets, nil, append_msg: "Either you do not have access to following ticket or they do not exist: #{msp_source_tickets.first.display_id}", code: 'invalid_value').stringify_keys!)
          end
        end

        # Shared examples for merge ticket scope behaviors
        shared_examples 'merge ticket scope behaviors' do
          context 'when scope is entire_helpdesk' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

            include_examples 'successful merge ticket'
            include_examples 'successful complete merge ticket'
          end

          context 'when scope is specified_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
            let(:msp_target_ticket) { create_ticket({workspace_id: client.display_id}, group) }
            let(:msp_source_tickets) do
              tickets = []
              2.times do
                tickets << create_ticket({workspace_id: client.display_id}, group)
              end
              tickets
            end
            let(:group_id) { group.id }

            include_examples 'successful merge ticket'
            include_examples 'successful complete merge ticket'

            context 'when group is not assigned to the tickets' do
              let(:msp_target_ticket) { create_ticket({workspace_id: client.display_id}) }
              let(:msp_source_tickets) do
                tickets = []
                2.times do
                  tickets << create_ticket({workspace_id: client.display_id})
                end
                tickets
              end
              let(:workspace_info) do
                [
                  {
                    workspace_id: global_workspace_id,
                    observer_of: [],
                    member_of: [group_id],
                    roles: [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: group_id }]
                  }
                ]
              end

              include_examples 'access denied for merge ticket'
              include_examples 'access denied for complete merge ticket'
            end
          end

          context 'when scope is assigned_items' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
            let(:msp_target_ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }
            let(:msp_source_tickets) do
              tickets = []
              2.times do
                tickets << create_ticket({workspace_id: client.display_id, responder_id: user.id})
              end
              tickets
            end

            include_examples 'successful merge ticket'
            include_examples 'successful complete merge ticket'

            context 'when responder is not assigned to the tickets' do
              let(:msp_target_ticket) { create_ticket({workspace_id: client.display_id, responder_id: nil}) }
              let(:msp_source_tickets) do
                tickets = []
                2.times do
                  tickets << create_ticket({workspace_id: client.display_id, responder_id: nil})
                end
                tickets
              end

              include_examples 'access denied for merge ticket'
              include_examples 'access denied for complete merge ticket'
            end
          end

          context 'when scope is member_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
            let(:msp_target_ticket) { create_ticket({workspace_id: client.display_id}, group) }
            let(:msp_source_tickets) do
              tickets = []
              2.times do
                tickets << create_ticket({workspace_id: client.display_id}, group)
              end
              tickets
            end
            let(:group_id) { group.id }

            include_examples 'successful merge ticket'
            include_examples 'successful complete merge ticket'

            context 'when group is not assigned to the tickets' do
              let(:msp_target_ticket) { create_ticket({workspace_id: client.display_id}) }
              let(:msp_source_tickets) do
                tickets = []
                2.times do
                  tickets << create_ticket({workspace_id: client.display_id})
                end
                tickets
              end

              include_examples 'access denied for merge ticket'
              include_examples 'access denied for complete merge ticket'
            end
          end
        end

        shared_examples 'merge ticket scope behaviors with access denied' do
          context 'when scope is entire_helpdesk' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

            include_examples 'access denied for merge ticket'
            include_examples 'access denied for complete merge ticket'
          end

          context 'when scope is specified_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
            let(:msp_target_ticket) { create_ticket({workspace_id: client.display_id}, group) }
            let(:msp_source_tickets) do
              tickets = []
              2.times do
                tickets << create_ticket({workspace_id: client.display_id}, group)
              end
              tickets
            end
            let(:group_id) { group.id }

            include_examples 'access denied for merge ticket'
            include_examples 'access denied for complete merge ticket'
          end

          context 'when scope is assigned_items' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
            let(:msp_target_ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }
            let(:msp_source_tickets) do
              tickets = []
              2.times do
                tickets << create_ticket({workspace_id: client.display_id, responder_id: user.id})
              end
              tickets
            end

            include_examples 'access denied for merge ticket'
            include_examples 'access denied for complete merge ticket'
          end

          context 'when scope is member_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
            let(:msp_target_ticket) { create_ticket({workspace_id: client.display_id}, group) }
            let(:msp_source_tickets) do
              tickets = []
              2.times do
                tickets << create_ticket({workspace_id: client.display_id}, group)
              end
              tickets
            end
            let(:group_id) { group.id }

            include_examples 'access denied for merge ticket'
            include_examples 'access denied for complete merge ticket'
          end
        end

        describe 'POST #merge' do
          context 'when user has access to all clients' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: scope }
              ]
            end

            include_examples 'merge ticket scope behaviors'
          end

          context 'when user has access to both specific client and all clients' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
                { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
              ]
            end

            include_examples 'merge ticket scope behaviors'
          end

          context "when user has access only to the ticket's client" do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope }
              ]
            end

            include_examples 'merge ticket scope behaviors'
          end

          context 'when user has access to a different client' do
            let(:new_client) { create_client }
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope }
              ]
            end

            include_examples 'merge ticket scope behaviors with access denied'
          end
        end

        describe 'POST #complete_merge' do
          context 'when user has access to all clients' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: scope }
              ]
            end

            include_examples 'merge ticket scope behaviors'
          end

          context 'when user has access to both specific client and all clients' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
                { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
              ]
            end

            include_examples 'merge ticket scope behaviors'
          end

          context "when user has access only to the ticket's client" do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope }
              ]
            end

            include_examples 'merge ticket scope behaviors'
          end

          context 'when user has access to a different client' do
            let(:new_client) { create_client }
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope }
              ]
            end

            include_examples 'merge ticket scope behaviors with access denied'
          end
        end
      end

      context 'when msp_client_acl is disabled' do
        let(:role) { create_role(privilege_list: %w[manage_tickets merge_or_split_ticket]) }
        let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
        let(:client) { create_client }
        let(:group) { create_group(@account, { workspace_id: global_workspace_id }) }
        let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, group_id: group_id, workspace_info: workspace_info }) }
        let(:msp_target_ticket) { create_ticket({workspace_id: client.display_id}) }
        let(:msp_source_tickets) do
          tickets = []
          2.times do
            tickets << create_ticket({workspace_id: client.display_id})
          end
          tickets
        end
        let(:group_id) { nil }
        let(:workspace_info) { [] }

        before do
          login_as(user)
        end
        let(:user_role_attributes) do
          [
            { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
          ]
        end

        context 'when scope is specified_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
          let(:msp_target_ticket) { create_ticket({workspace_id: client.display_id}, group) }
          let(:msp_source_tickets) do
            tickets = []
            2.times do
              tickets << create_ticket({workspace_id: client.display_id}, group)
            end
            tickets
          end
          let(:group_id) { group.id }

          it 'validates tickets for merge successfully' do
            params = { source: ({ ticket_ids: msp_source_tickets.map(&:display_id) }), target: ({ ticket_id: msp_target_ticket.display_id }) }
            post :merge, construct_params(params)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['target']['ticket_id']).to eq(params[:target][:ticket_id])
            expect(parsed_response['source']['ticket_ids'].sort).to eq(params[:source][:ticket_ids].sort)
          end
        end

        context 'when scope is assigned_items' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
          let(:msp_target_ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }
          let(:msp_source_tickets) do
            tickets = []
            2.times do
              tickets << create_ticket({workspace_id: client.display_id, responder_id: user.id})
            end
            tickets
          end

          it 'validates tickets for merge successfully' do
            params = { source: ({ ticket_ids: msp_source_tickets.map(&:display_id) }), target: ({ ticket_id: msp_target_ticket.display_id }) }
            post :merge, construct_params(params)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['target']['ticket_id']).to eq(params[:target][:ticket_id])
            expect(parsed_response['source']['ticket_ids'].sort).to eq(params[:source][:ticket_ids].sort)
          end
        end
      end
    end
    it('complete merge api with source target tickets') do
      params = { source: ({ ticket_ids: ([-1]) }), target: ({ ticket_id: -2 }) }
      post(:complete_merge, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern(:source_ticket_ids, nil, append_msg: "It should contain elements that are in the 'positive integers array' format", code: :array_invalid_format), bad_request_error_pattern(:source_note, nil, append_msg: 'It should contain elements of type string only', code: :array_datatype_mismatch), bad_request_error_pattern(:source_is_private, nil, append_msg: 'It should contain elements of type boolean only', code: :array_datatype_mismatch), bad_request_error_pattern(:target_note, nil, append_msg: 'It should contain elements of type string only', code: :array_datatype_mismatch), bad_request_error_pattern(:target_is_private, nil, append_msg: 'It should contain elements of type boolean only', code: :array_datatype_mismatch)])
    end
    it('complete api without params') do
      post(:complete_merge, construct_params({}))
      assert_response(400)
      match_json([bad_request_error_pattern(:source, nil, append_msg: 'This field cannot be empty', code: :missing_field), bad_request_error_pattern(:target, nil, append_msg: 'This field cannot be empty', code: :missing_field)])
    end
    it('api with invalid data types') do
      post(:complete_merge, construct_params(target: '12', source: '12'))
      assert_response(400)
      match_json([bad_request_error_pattern(:source, :datatype_mismatch, expected_data_type: 'key/value pair', given_data_type: (String), prepend_msg: :input_received), bad_request_error_pattern(:target, :datatype_mismatch, expected_data_type: 'key/value pair', given_data_type: (String), prepend_msg: :input_received)])
    end
    it('access denied merge') do
      requester = add_new_user(@account)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(requester.single_access_token, 'X')
      params = { source: ({ ticket_ids: source_tickets.map(&:display_id) }), target: ({ ticket_id: target_ticket.display_id }) }
      post(:merge, construct_params(params))
      match_json(request_error_pattern(:access_denied))
    end
    it('access denied agent with restricted access') do
      role = create_role(name: Faker::Name.name, privilege_list: (%w[manage_tickets 0 merge_or_split_ticket]))
      role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }]
      restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
      params = { source: ({ ticket_ids: source_tickets.map(&:display_id) }), target: ({ ticket_id: target_ticket.display_id }) }
      post(:merge, construct_params(params))
      match_json([bad_request_error_pattern(:source_tickets, nil, append_msg: I18n.t('api_error_messages.merge.invalid_tickets', list: source_tickets.map(&:display_id).join(', ')), code: :invalid_value), bad_request_error_pattern(:target_tickets, nil, append_msg: I18n.t('api_error_messages.merge.invalid_tickets', list: target_ticket.display_id), code: :invalid_value)])
    end
    it('agent with group access') do
      role = create_role(name: Faker::Name.name, privilege_list: (%w[manage_tickets 0 merge_or_split_ticket]), modules_scope: ({ tickets_scope: '1' }))
      restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, role_ids: ([role.id]), group_id: group.id)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
      params = { source: ({ ticket_ids: source_tickets.map(&:display_id) }), target: ({ ticket_id: target_ticket.display_id }) }
      post(:merge, construct_params(params))
      assert_response(200)
      result = JSON.parse(response.body)
      expect(params[:target][:ticket_id]).to(eq(result['target']['ticket_id']))
      expect(source_tickets.map(&:display_id).sort).to(eq(result['source']['ticket_ids'].sort))
    end
    it('agent specific group with access control enabled') do
      stub_access_control
      source_tickets.each do |ticket|
        ticket.update(group: group)
      end
      target_ticket.update(group: group)
      ticket_role1 = create_role(name: Faker::Name.name, privilege_list: %w(manage_tickets 0 merge_or_split_ticket))
      ticket_role2 = create_role(name: Faker::Name.name, privilege_list: %w(manage_tickets 0))
      group1 = create_group(@account)
      ticket_without_merge_access = create_ticket({ status: 2 }, group1)
      primary_ws = Workspace.primary_workspace
      ws_info = {
        workspace_info: [
          { workspace_id: primary_ws.display_id, observer_of: [], name: Faker::Name.name, active: 1, member_of: [group.id, group1.id], role_ids: [ticket_role1.id, ticket_role2.id], roles: [{ role_id: ticket_role1.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: group.id }, { role_id: ticket_role2.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: group1.id }] }
        ]
      }
      restricted_agent = add_test_agent(@account, ws_info)
      restricted_agent.clear_privilege_group_cache
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
      params = { source: ({ ticket_ids: ([source_tickets.first.display_id, ticket_without_merge_access.display_id]) }), target: ({ ticket_id: target_ticket.display_id }) }
      post(:merge, construct_params(params))
      result = JSON.parse(response.body)
      expect(params[:target][:ticket_id]).to(eq(result['target']['ticket_id']))
      expect([source_tickets.first.display_id]).to(eq(result['source']['ticket_ids']))
    end

    private

    def construct_complete_merge_params(source_ticket, target_ticket)
      { params: ({ target: ({ ticket_id: target_ticket.display_id, note: ("Ticket with id #{source_ticket.display_id} is merged into this ticket."), is_private: true }), source: ({ ticket_ids: ([source_ticket.display_id]), note: ("This ticket is closed and merged into ticket #{target_ticket.display_id}"), is_private: true }) }), format: :json }
    end

    def stub_attachment_virus_check_test
      allow_any_instance_of(Helpdesk::Attachment).to receive(:attachment_has_virus?).and_return(false)
      allow_any_instance_of(Itil::Attachment).to receive(:attachment_has_virus?).and_return(false)
    end
  end
end
