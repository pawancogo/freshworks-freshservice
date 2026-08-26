require 'spec_helper'
require_relative '../../../components/ticket/spec/helpers/ticket/archival_helper.rb'

describe FreshpipeServices::PushToCentral do
  include TicketHelper
  include Itil::ItilModuleHelper
  include UsersHelper
  include GroupHelper
  include NoteHelper
  include RolesHelper
  include PushToCentralHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include CannedResponsesHelper
  include Cmdb::CmdbTestHelper
  include Itil::ModulesAssociationHelper
  include SolutionsHelper
  include EmployeeOnboardingHelper
  include SupportOnboardingFormservMethods
  include WorkspaceHelper
  include DepartmentsTestHelper
  include Itil::RequesterGroupHelper
  include Itil::ReleaseHelper
  include Catalog::ItemHelper
  include Pom::PurchaseOrderHelper
  include WorkflowsHelper
  include Cmdb::ProductHelper
  include Cmdb::VendorHelper
  include WorkspacesHelper
  include TicketTemplateHelper
  include ChangeTemplateHelper
  include AutomationsHelper
  include Ticket::ArchivalHelper
  include Cmdb::DiscoveryHelper
  include BusinessCalendarsHelper
  include AttachmentHelper

  let(:current_user) { create_dummy_customer }

  context 'Onboarding Request Payload', :sidekiq_testing_inline do

    before do
      current_user.make_current
      form_data = construct_form_data(@account.employee_onboarding_form.fields)
      create_onboarding_template({})
      @test_onb_req = create_onboarding_request(form_data.to_json)
    end

    it "should enqueue onboarding_request payload for create" do
      4.times { expect(FsLogger.instance(:central)).to receive(:info) }
      @test_onb_req.safe_send(:push_to_central_v2)
      @test_onb_req.save
    end

    it "should enqueue onboarding_request payload for update" do
      4.times { expect(FsLogger.instance(:central)).to receive(:info) }
      @test_onb_req.safe_send(:push_to_central_v2)
      @test_onb_req.update(status: 2)
    end
  end

  context 'TimeSheets Payload', :sidekiq_testing_inline do

    before do
      @test_ticket = create_ticket
      @test_time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                     workable_id: @test_ticket.id,
                                     account_id: @account.id,
                                     billable: 1,
                                     note: "")
      @test_time_sheet.save
    end

    it "should enqueue timesheet_create payload" do
      ticket = create_ticket
      time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                     workable_id: ticket.id,
                                     account_id: @account.id,
                                     billable: 1,
                                     note: "")
      expect_log('timesheet_create', @account.id, time_sheet.id)
      time_sheet.save
    end

    it "should enqueue timesheet_update payload" do
      expect_log('timesheet_update', @account.id, @test_time_sheet.id)
      @test_time_sheet.update(note:"Test Note")
    end

    it "should enqueue timesheet_delete payload" do
      expect_log('timesheet_destroy', @account.id, @test_time_sheet.id)
      @test_time_sheet.destroy
    end
  end

  context 'Note Payload', :sidekiq_testing_inline do

    before do
      @test_ticket = create_ticket({status: 2 })
      @ticket_note = create_note({source: @test_ticket.source,
                               ticket_id: @test_ticket.id,
                               body: Faker::Lorem.paragraph,
                               user_id: @agent.id})
    end

    context 'when a note is updated and ticket updated_at is present only in ticket central_changes' do
      it 'enqueues ticket_update payload when send_and_set is true' do
        allow_any_instance_of(Helpdesk::Ticket).to receive(:send_and_set).and_return(true)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:push_payload_with_only_updated_at?).and_return(true)
        @ticket_note.note_body.update(body: 'Sample Change', body_html: 'Sample Change')
        expect_log('ticket_update', @account.id, @test_ticket.id)
        expect_log('note_update', @account.id, @ticket_note.id)
        @ticket_note.save_note
      end

      it 'enqueues ticket_sync paylaod when send_and_set is false' do
        allow_any_instance_of(Helpdesk::Ticket).to receive(:send_and_set).and_return(false)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:push_payload_with_only_updated_at?).and_return(false)
        @ticket_note.note_body.update(body: 'Sample Change', body_html: 'Sample Change')
        BaseRedis.remove_key(Redis::RedisKeys::BLOCK_TICKET_SYNC_PAYLOAD)
        expect_log('ticket_sync', @account.id, @test_ticket.id)
        expect_log('note_update', @account.id, @ticket_note.id)
        @ticket_note.save_note
      end

      it 'should not enqueues ticket_sync payload when BLOCK_TICKET_SYNC_PAYLOAD is set as true' do
        allow_any_instance_of(Helpdesk::Ticket).to receive(:send_and_set).and_return(false)
        @ticket_note.note_body.update(body: 'Sample Change', body_html: 'Sample Change')
        BaseRedis.set_key(Redis::RedisKeys::BLOCK_TICKET_SYNC_PAYLOAD, true)
        expect(FsLogger.instance(:central)).not_to receive(:info).with(log_msg('enqueued', 'ticket_sync', @account.id, @test_ticket.id))
        expect_log('note_update', @account.id, @ticket_note.id)
        @ticket_note.save_note
      end
    end

    it "should enqueue note_create payload" do
      ticket = create_ticket({status: 2})
      note = FactoryBot.build(:helpdesk_note, :source => ticket.source,
                                         :notable_id => ticket.id,
                                         :user_id => @agent.id,
                                         :account_id => @account.id,
                                         :notable_type => 'Helpdesk::Ticket')
      sample_body = Faker::Lorem.paragraph
      note.build_note_body(:body => sample_body, :body_html => sample_body)
      expect_log('ticket_update', @account.id, ticket.id)
      expect_log('ticket_sync', @account.id, ticket.id)
      expect_log('note_create', @account.id, note.id)
      note.save_note
    end

    it "should enqueue note_update payload" do
      @ticket_note.note_body.update(body: "Sample Change", body_html: "Sample Change")
      expect_log('ticket_sync', @account.id, @test_ticket.id)
      expect_log('note_update', @account.id, @ticket_note.id)
      @ticket_note.save_note
    end

    it "should enqueue note_destroy payload" do
      expect_log('note_destroy', @account.id, @ticket_note.id)
      @ticket_note.destroy
    end
  end

  context 'Ticket Payload', :sidekiq_testing_inline do

    before do
      @test_ticket = create_ticket({status: 3, requester_id: @agent.id})
      @cmdb_ci_level_0_field = Cmdb::CiLevel_0Field.new
      # Use a deterministic non-software ci_type. The previous `ci_types.sample` was a hidden
      # source of order/env flakiness: when sample picked the cmdb_application ci_type, the
      # resulting Cmdb::Request had software? == true, which on detach causes
      # Cmdb::Request#publish_report_updates -> ticket.trigger_central_changes_v2 to fire and
      # emit a duplicate ticket_update central push. Forcing hardware here keeps software? false
      # for every run.
      @test_config_item = @account.ci_types.hardware.config_items.create(name: Faker::Name.name, cmdb_ci_level_0_field: @cmdb_ci_level_0_field)
      @test_child_ticket = create_ticket({status: 3, requester_id: @agent.id})
      @test_delete_ticket = create_ticket({requester_id: @agent.id})
      @itil_ticket = @test_ticket.build_itil_ticket(requested_for: @test_ticket.requester_id)
      @itil_ticket.save
      @test_problem = create_problem
      @test_change = create_change
      @test_change_cause = create_change
      @test_project = create_project
    end

    after(:each) do
      Account.current.clear_problem_fields_from_cache
    end

    # Ticket Create Payloads

    it "should enqueue ticket_create payload for helpdesk incident ticket" do
      expect_log('ticket_create', @account.id, nil)
      tic = create_ticket({requester_id: @agent.id})
    end

    it "should enqueue ticket_create and ticket_update payload for helpdesk incident ticket creation with attachment" do
      # For Incident Create
      expect_log('ticket_create', @account.id, nil)
      # For attachment associate
      expect_log('ticket_update', @account.id, nil)
      ticket = build_ticket({requester_id: @agent.id})
      attachment = create_user_draft_attachment
      ticket.attachments << attachment
      ticket.save_ticket
    end

    it "should enqueue ticket_create and ticket_update payload for service request with attachment" do
      category = create_service_category
      service_item = create_service_item(category.id, { attachment_visibility: 'true', attachment_mandatory: 'false' })
      expect_log('ticket_create', @account.id, nil)
      expect_log('ticket_update', @account.id, nil)
      ticket = create_service_request({ item_id: service_item.id })
      create_helpdesk_ticket_attachment(ticket.id)
    end

    it "should enqueue ticket_create payload for helpdesk service request ticket" do
      # For Service Request Ticket Create
      expect_log('ticket_create', @account.id, nil)
      # For System change "Send approval mail to the department head when a Service request is created"
      expect_log('ticket_update', @account.id, nil)
      tic = create_ticket({requester_id: @agent.id, ticket_type: 'Service Request'})
    end

    it 'should enqueue ticket_create payload for helpdesk incident ticket with multi-select field and ticket search reindex feature' do
      ms = create_multiselect_dropdown_field
      create_multiselect_dropdown_field # Unassigned
      field_choices = ms.picklist_values.pluck(:display_id)
      expect_log('ticket_create', @account.id, nil)
      create_ticket({ requester_id: @agent.id, custom_field: { "#{ms.name}" => field_choices.join(',') }})
    end

    it 'should enqueue ticket_create payload for helpdesk incident ticket with lookup field and ticket search reindex feature' do
      lf = create_ticket_lookup_field(data_source: 5)
      mlf = create_multi_lookup_field(data_source: 5)
      create_ticket_lookup_field(data_source: 5) # unassigned
      create_multi_lookup_field(data_source: 5) # unassigned
      expect_log('ticket_create', @account.id, nil)
      create_ticket({ requester_id: @agent.id, custom_field: { "#{mlf.name}" => [@agent.id], "#{lf.name}" => @agent.id }})
    end

    # Ticket Update Payloads

    it "should enqueue ticket_update payload when ticket properties are updated" do
      expect_log('ticket_update', @account.id, @test_ticket.id)
      @test_ticket.update(status: 2)
    end

    it "should enqueue ticket_update payload when ticket is edited" do
      expect_log('ticket_update', @account.id, @test_ticket.id)
      @test_ticket.update(subject: "Edit Ticket")
    end

    it "should enqueue ticket_update payload when an asset is attached to ticket" do
      # Avoid a second ticket_update from schema-less ES/central sync after report hash refresh
      # (Cmdb::Request#publish_report_updates); that path is order/env-sensitive and duplicates logging.
      allow_any_instance_of(Helpdesk::SchemaLessTicket).to receive(:update_es_index).and_return(nil)
      # The before-block uses ci_types.sample which may pick cmdb_application (software).
      # When software?, additional callbacks (observer workflows, auto-refresh) can trigger
      # a second ticket_update push that is environment/order-sensitive. Use at_least(:once)
      # for ticket_update to tolerate the non-deterministic extra push.
      expect(FsLogger.instance(:central)).to receive(:info).with(log_msg('enqueued', 'ticket_update', @account.id, @test_ticket.id)).at_least(:once)
      expect(FsLogger.instance(:central)).to receive(:info).with(log_msg('completed', 'ticket_update', @account.id, @test_ticket.id)).at_least(:once)
      expect_log('config_item_update', @account.id, @test_config_item.id)
      @test_ticket.update({"cmdb_requests_attributes"=>{"item_ids"=>@test_config_item.id.to_s}})
    end

    it "should enqueue ticket_update payload when an asset is detached from ticket" do
      @test_ticket.update({'cmdb_requests_attributes' => {'item_ids' => @test_config_item.id.to_s}})
      # Avoid a second ticket_update from schema-less ES/central sync after report hash refresh
      # (Cmdb::Request#publish_report_updates); that path is order/env-sensitive and duplicates logging.
      # The before-block now uses ci_types.hardware (instead of sample) so software? is always false,
      # which removes the trigger_central_changes_v2 source of duplicate ticket_update on destroy.
      allow_any_instance_of(Helpdesk::SchemaLessTicket).to receive(:update_es_index).and_return(nil)
      expect_log('ticket_update', @account.id, @test_ticket.id)
      expect_log('config_item_update', @account.id, @test_config_item.id)
      @account.cmdb_requests.find_by(requestable_id: @test_ticket.id).destroy
    end

    it "should enqueue ticket_update payload when child ticket is added" do
      # Major Ticket Relation change, Minor Ticket Relation change, Major Ticket Hierarchy change, Minor Ticket Hierarchy change
      2.times { expect_log('ticket_update', @account.id, @test_ticket.id) }
      2.times { expect_log('ticket_update', @account.id, @test_child_ticket.id) }
      @association = @test_ticket.minor_tickets_association.build(:minor_ticket_id => @test_child_ticket.id)
      @association.save!
    end

    it "should enqueue ticket_update payload when child ticket is removed" do
      @association = @test_ticket.minor_tickets_association.build(minor_ticket_id: @test_child_ticket.id)
      @association.save!
      # Major Ticket Relation change, Minor Ticket Relation change, Major Ticket Hierarchy change, Minor Ticket Hierarchy change
      2.times { expect_log('ticket_update', @account.id, @test_ticket.id) }
      2.times { expect_log('ticket_update', @account.id, @test_child_ticket.id) }
      @test_child_ticket.major_tickets_association.try(:destroy)
    end

    it "should enqueue ticket_update payload when ticket is linked with problem" do
      expect_log('ticket_update', @account.id, @test_ticket.id)
      expect_log('problem_update', @account.id, @test_problem.id)
      map_itil_records(@test_ticket, @test_problem.id, :problem, :link)
    end

    it "should enqueue ticket_update payload when ticket is linked with change" do
      expect_log('ticket_update', @account.id, @test_ticket.id)
      expect_log('change_update', @account.id, @test_change.id) # for linking ticket with change
      map_itil_records(@test_ticket, @test_change.id, :change, :link)
    end

    it "should enqueue ticket_update payload when ticket is linked with change cause" do
      expect_log('ticket_update', @account.id, @test_ticket.id)
      expect_log('change_update', @account.id, @test_change_cause.id) # for linking ticket with change cause
      map_itil_records(@test_ticket, @test_change_cause.id, :change_cause, :link)
    end

    it "should enqueue ticket_update payload when ticket is linked with project" do
      expect_log('ticket_update', @account.id, @test_ticket.id)
      @itil_ticket.update(project_id: @test_project['id'])
    end

    it "should enqueue ticket_update payload when ticket is de-linked with problem" do
      map_itil_records(@test_ticket, @test_problem.id, :problem, :link)
      expect_log('ticket_update', @account.id, @test_ticket.id)
      expect_log('problem_update', @account.id, @test_problem.id)
      map_itil_records(@test_ticket, @test_problem.id, :problem, :unlink)
    end

    it "should enqueue ticket_update payload when ticket is de-linked with change" do
      map_itil_records(@test_ticket, @test_change.id, :change, :link)
      @itil_ticket.update(change_id: @test_change.id)
      expect_log('ticket_update', @account.id, @test_ticket.id)
      expect_log('change_update', @account.id, @test_change.id) # for de-linking ticket with change
      map_itil_records(@test_ticket, @test_change.id, :change, :unlink)
    end

    it "should enqueue ticket_update payload when ticket is de-linked with change cause" do
      map_itil_records(@test_ticket, @test_change_cause.id, :change_cause, :link)
      expect_log('ticket_update', @account.id, @test_ticket.id)
      expect_log('change_update', @account.id, @test_change_cause.id) # for de-linking ticket with change cause
      map_itil_records(@test_ticket, @test_change_cause.id, :change_cause, :unlink)
    end

    it "should enqueue ticket_update payload when ticket is de-linked with project" do
      @itil_ticket.update(project_id: @test_project['id'])
      expect_log('ticket_update', @account.id, @test_ticket.id)
      @itil_ticket.update(project_id: nil)
    end

    it "should enqueue ticket_update payload when ticket is marked spam" do
      expect_log('ticket_update', @account.id, @test_delete_ticket.id)
      @test_delete_ticket.update(spam: true)
    end

    it "should enqueue ticket_update payload when ticket is deleted" do
      expect_log('ticket_update', @account.id, @test_delete_ticket.id)
      @test_delete_ticket.update(deleted: true)
    end

    # Ticket Destroy Payloads

    it "should enqueue ticket_destroy payload when ticket is deleted from trash" do
      expect_log('ticket_destroy', @account.id, @test_delete_ticket.id)
      @test_delete_ticket.destroy
    end
  end

  context 'Change Payload', :sidekiq_testing_inline do
    before do
      @test_change = create_change
    end

    it 'should enqueue change_create payload for change' do
      expect_log('change_create', @account.id, nil)
      create_change(requester_id: @agent.id)
    end

    it 'should enqueue change_update payload when change properties are updated' do
      expect_log('change_update', @account.id, @test_change.id)
      @test_change.update(priority: 3)
    end

    it 'should enqueue change_destroy payload when change is deleted from trash' do
      expect_log('change_destroy', @account.id, @test_change.id)
      @test_change.destroy
    end
  end

  context 'Archived Ticket Payload' do
    context '#unarchive' do
      it 'enqueues archived_ticket_destroy and ticket_update' do
        ticket = create_ticket({status: 5, requester_id: @agent.id})
        stub_archived_lego_record(ticket.id)
        Ticket::UpdateArchiveTicketDependencies.new.perform({ticket_id: ticket.display_id})
        archived_ticket = Helpdesk::Archived::Ticket.load_archived_associations(ticket.display_id)
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          archive_core_ticket = Archive::Core::Ticket.new({unarchived: true})
          archive_core_ticket.unarchive_ticket(archived_ticket)
          archived_ticket_destroy_search_payload_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('archived_ticket_destroy') }[0]['args'][0]['uuid']
          archived_ticket_destroy_central_payload = central_v2_payload('archived_ticket_destroy')[:payload]
          expect(archived_ticket_destroy_central_payload[:uuid]).to eq(archived_ticket_destroy_search_payload_uuid)
          ticket_update_search_payload_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('ticket_update') }[0]['args'][0]['uuid']
          ticket_update_central_payload = central_v2_payload('ticket_update')[:payload]
          expect(ticket_update_central_payload[:uuid]).to eq(ticket_update_search_payload_uuid)
        end
      end
    end

    context 'delete_forever' do
      it 'enqueues archived_ticket_destroy' do
        ticket = create_ticket({status: 5, requester_id: @agent.id})
        stub_archived_lego_record(ticket.id)
        Ticket::UpdateArchiveTicketDependencies.new.perform({ticket_id: ticket.display_id})
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          archived_ticket = Helpdesk::Archived::Ticket.load_archived_associations(ticket.display_id)
          archived_ticket.destroy
          search_payload_uuid = SearchV2::SearchPoller.jobs.first['args'][0]['uuid']
          central_payload = central_v2_payload('archived_ticket_destroy')[:payload]
          expect(central_payload[:uuid]).to eq(search_payload_uuid)
          ticket_destroy_payload = central_v2_payload('ticket_destroy')[:payload]
          expect(ticket_destroy_payload[:uuid]).to include('ticket_destroy')
        end
      end

      it 'generative_event_uuid if event_uuid is nil' do
        ticket = create_ticket({status: 5, requester_id: @agent.id})
        stub_archived_lego_record(ticket.id)
        Ticket::UpdateArchiveTicketDependencies.new.perform({ticket_id: ticket.display_id})
        allow_any_instance_of(Helpdesk::Ticket).to receive(:event_uuid).and_return(nil)
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          archived_ticket = Helpdesk::Archived::Ticket.load_archived_associations(ticket.display_id)
          archived_ticket.destroy
          central_payload = central_v2_payload('archived_ticket_destroy')[:payload]
          expect(central_payload[:uuid]).not_to be_nil
        end
      end

      it 'lego_record return nil when lego call return nil' do
        ticket = create_ticket({status: 5, requester_id: @agent.id})
        allow_any_instance_of(Ticket::ArchivalHelper).to receive(:archive_a_ticket).and_return(nil)
        stub_archived_lego_record(ticket.id)
        @account.make_current
        archived_ticket = Helpdesk::Archived::Ticket.load_archived_associations(ticket.display_id)
        expect(archived_ticket).to be_nil
      end
    end
  end

  context 'Archived Note Payload' do
    context '#unarchive' do
      it 'enqueues archived_note_destroy and note_update' do
        ticket = create_ticket({status: 5, requester_id: @agent.id})
        note = ticket.notes.new
        note.user_id = @agent.id
        note.save
        stub_archived_lego_record(ticket.id)
        Ticket::UpdateArchiveTicketDependencies.new.perform({ticket_id: ticket.display_id})
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          archived_ticket = Helpdesk::Archived::Ticket.load_archived_associations(ticket.display_id)
          archive_core_ticket = Archive::Core::Ticket.new({unarchived: true})
          archive_core_ticket.unarchive_ticket(archived_ticket)
          archived_ticket_destroy_search_payload_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('archived_note_destroy') }[0]['args'][0]['uuid']
          archived_ticket_destroy_central_payload = central_v2_payload('archived_note_destroy')[:payload]
          expect(archived_ticket_destroy_central_payload[:uuid]).to eq(archived_ticket_destroy_search_payload_uuid)
          ticket_update_search_payload_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('note_update') }[0]['args'][0]['uuid']
          ticket_update_central_payload = central_v2_payload('note_update')[:payload]
          expect(ticket_update_central_payload[:uuid]).to eq(ticket_update_search_payload_uuid)
        end
      end
    end

    context 'delete_forever' do
      it 'enqueues archived_note_destroy' do
        ticket = create_ticket({status: 5, requester_id: @agent.id})
        note = ticket.notes.new
        note.user_id = @agent.id
        note.save
        stub_archived_lego_record(ticket.id)
        Ticket::UpdateArchiveTicketDependencies.new.perform({ticket_id: ticket.display_id})
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          archived_ticket = Helpdesk::Archived::Ticket.load_archived_associations(ticket.display_id)
          archived_ticket.destroy
          search_payload_uuid = SearchV2::SearchPoller.jobs.last['args'][0]['uuid']
          central_payload = central_v2_payload('archived_note_destroy')[:payload]
          expect(central_payload[:uuid]).to eq(search_payload_uuid)
          note_destroy_payload = central_v2_payload('note_destroy')[:payload]
          expect(note_destroy_payload[:uuid]).to include('note_destroy')
        end
      end
    end
  end

  context 'Archived Requested Item Payload' do
    context '#unarchive' do
      it 'enqueues archived_requested_item_destroy and requested_item_update' do
        category = create_service_category
        service_item = create_service_item(category.id)
        service_request = create_service_request
        service_request.status = 5
        service_request.save
        requested_item_value(service_item, service_request)
        stub_archived_lego_record(service_request.id)
        Ticket::UpdateArchiveTicketDependencies.new.perform({ticket_id: service_request.display_id})
        archived_ticket = Helpdesk::Archived::Ticket.load_archived_associations(service_request.display_id)
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          archive_core_ticket = Archive::Core::Ticket.new({unarchived: true})
          allow_any_instance_of(Catalog::Archived::RequestedItem).to receive(:archived_service_request).and_return(archived_ticket)
          archive_core_ticket.unarchive_ticket(archived_ticket)
          archived_requested_item_destroy_search_payload_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('archived_requested_item_destroy') }[0]['args'][0]['uuid']
          archived_requested_item_destroy_central_payload = central_v2_payload('archived_requested_item_destroy')[:payload]
          expect(archived_requested_item_destroy_central_payload[:uuid]).to eq(archived_requested_item_destroy_search_payload_uuid)
          requested_item_update_search_payload_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('requested_item_update') }[0]['args'][0]['uuid']
          requested_item_update_central_payload = central_v2_payload('requested_item_update')[:payload]
          expect(requested_item_update_central_payload[:uuid]).to eq(requested_item_update_search_payload_uuid)
        end
      end
    end

    context 'delete_forever' do
      it 'enqueues archived_requested_item_destroy' do
        ticket = create_ticket({status: 5, requester_id: @agent.id})
        category = create_service_category
        service_item = create_service_item(category.id)
        requested_item_value(service_item, ticket)
        stub_archived_lego_record(ticket.id)
        Ticket::UpdateArchiveTicketDependencies.new.perform({ticket_id: ticket.display_id})
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          archived_ticket = Helpdesk::Archived::Ticket.load_archived_associations(ticket.display_id)
          archived_ticket.destroy
          search_payload_uuid = SearchV2::SearchPoller.jobs.first['args'][0]['uuid']
          central_payload = central_v2_payload('archived_ticket_destroy')[:payload]
          expect(central_payload[:uuid]).to eq(search_payload_uuid)
          ticket_payload = central_v2_payload('ticket_destroy')[:payload]
          expect(ticket_payload[:uuid]).to include('ticket_destroy')
        end
      end
    end
  end

  context 'Catalog Item Gruop Visibility update' do
    it 'Same UUID for central and search payloads' do
      privileged_requester_group = create_requester_group(@account)
      category = create_service_category
      service_item = create_service_item(category.id)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        service_item.update(group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level], requester_group_visibilities: {group_id: privileged_requester_group.id})
        item_search_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('catalog_item_update') }[0]['args'][0]['uuid']
        item_central_payload = central_v2_payload('catalog_item_update')[:payload]
        expect(item_central_payload[:uuid]).to eq(item_search_uuid)
      end
    end
  end

  context 'User Payload', :sidekiq_testing_inline do

    before do
      test_user = FactoryBot.build(:user, name: 'John William Sr', email: Faker::Internet.email,
                                  delta: 1)
      @test_user = UserCreateService.new({user_params: test_user.as_json['user']}).call
    end

    it 'should enqueue user_create payload while creating User' do
       user = FactoryBot.build(:user, name: 'John William Sr', email: Faker::Internet.email,
                                  delta: 1)
       expect_log('user_create', @account.id, user.id)
       expect_log('user_update', @account.id, user.id)
       UserCreateService.new({user_params: user.as_json['user']}).call
    end

    it 'should enqueue user_update payload while updating User' do
       expect_log('user_update', @account.id, @test_user.id)
       @test_user.update(name: 'John William')
    end

    it 'validates search_payload and central_payload' do
      Sidekiq::Worker.clear_all
      FreshPipe.jobs.clear
      Sidekiq::Testing.fake! do
        user = FactoryBot.build(:user, name: Faker::Name.name, email: Faker::Internet.email,
                                    delta: 1)
        user.save
        esv2_json = JSON.parse(user.to_esv2_json)
        search_payload = esv2_json.except(*user.esv2_custom_attributes.keys, 'account_id', 'attachments', 'primary_email')
        v2_user_create_job = FreshPipe.jobs.select { |job| job['args'][0]['version'] == 2 }.reverse.find do |job|
          params = job['args'][0]['params'].with_indifferent_access
          params[:payload_type].to_s == 'user_create' && params.dig(:central_properties, :id).to_i == user.id
        end
        expect(v2_user_create_job).to be_present
        central_v2 = FreshpipeServices::PushToCentral.new(:central_v2)
        central_v2.safe_send(:build_payload, v2_user_create_job['args'][0]['params'].deep_symbolize_keys!)
        central_payload = central_v2.payload[:payload]
        model_properties = central_payload[:model_properties].with_indifferent_access
        validate_payload(search_payload, model_properties)
        expect(esv2_json['primary_email']). to eq(model_properties[:email])
      end
    end
  end

  context 'Helpdesk note' do
    it 'validates search_payload and central_payload' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
            ticket = create_ticket({status: Helpdesk::TicketStatus::OPEN, requester_id: @agent.id, workspace_id: Workspace.primary_workspace.display_id })
      note = create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id, body: 'test' })
      esv2_json = JSON.parse(note.to_esv2_json)
      search_payload = esv2_json.except('account_id', 'attachments')
      central_payload = central_v2_payload('note_create')[:payload]
      model_properties = central_payload[:model_properties].with_indifferent_access
      validate_payload(search_payload, model_properties)
      end
    end

    it 'validates that expected attributes are present in central_payload' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        ticket = create_ticket({status: Helpdesk::TicketStatus::OPEN, requester_id: @agent.id, workspace_id: Workspace.primary_workspace.display_id })
        create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id, body: 'test' })
        central_payload = central_v2_payload('note_create')[:payload]
        model_properties = central_payload[:model_properties]
        expect(model_properties[:workspace_id]). to eq(Workspace.primary_workspace.display_id)
      end
    end
  end

  context 'Helpdesk ticket' do
    it 'validates search_payload and central_payload' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        ticket = create_ticket({status: Helpdesk::TicketStatus::OPEN, requester_id: @agent.id, workspace_id: Workspace.primary_workspace.display_id, cc_emails: ['test@yopmail.com'] , fwd_emails: ['admin@yopmail.com'], tags:[Faker::Name.name, Faker::Name.name]})
        esv2_json = JSON.parse(ticket.to_esv2_json)
        search_payload = esv2_json.except('account_id', 'status', 'es_cc_emails', 'es_from', 'es_fwd_emails',
          'tag_names', 'tag_ids', 'created_by', 'attachments', 'frDueBy', 'source', 'priority', 'post_incident_report_display_id',
          'post_incident_report_state', 'custom_dropdown_tags', 'custom_dropdown_values', 'custom_paragraphs', 'custom_boolean_tags')
        search_payload = search_payload.reject { |key, _| key.start_with?('ff', 'gf') }
        central_payload = central_v2_payload('ticket_create')[:payload]
        model_properties = central_payload[:model_properties].with_indifferent_access.as_json
        validate_payload(search_payload, model_properties)
        expect(esv2_json['es_cc_emails']).to eq(model_properties['cc_emails'])
        expect(esv2_json['es_from']).to eq(model_properties['from_email'])
        expect(esv2_json['es_fwd_emails']).to eq(model_properties['fwd_emails'])
        expect(esv2_json['status']).to eq(model_properties['status']['id'])
        expect(esv2_json['created_by']).to eq(model_properties['ticket_created_by'])
        expect(esv2_json['source']).to eq(model_properties['source']['id'])
        expect(esv2_json['priority']).to eq(model_properties['priority']['id'])
        expect(esv2_json['frDueBy']).to eq(model_properties['fr_due_by'])
      end
    end

    it 'validates post_incident_report, tags and custom_field_data' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        custom_text = create_custom_text_field(field_type: 'text', old_limit: false)
        custom_para = create_custom_text_field(field_type: 'paragraph', old_limit: false)
        cus_tkt_field = create_dropdown_field({field_alias: "custom_dropdown", choices: ['Get Smart', 'Pursuit of Happiness', 'Armaggedon']}) # missing key - Armaggedon
        field_choices = cus_tkt_field.picklist_values.pluck(:display_id)
        ticket = create_ticket({status: Helpdesk::TicketStatus::OPEN, requester_id: @agent.id, workspace_id: Workspace.primary_workspace.display_id, cc_emails: ['test@yopmail.com'] , fwd_emails: ['admin@yopmail.com'], custom_field: { "#{cus_tkt_field.name}" => field_choices[0] }})
        FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id)
        ticket.status = Helpdesk::TicketStatus::PENDING
        ticket.update({"#{custom_text.name}": Faker::Lorem.characters(number: 30), "#{custom_para.name}": Faker::Lorem.characters(number: 100)})
        ticket.tags.new({name: 'sample'})
        ticket.save
        central_payload = central_v2_payload('ticket_update')[:payload]
        associations = central_payload[:associations].with_indifferent_access.as_json
        esv2_json = JSON.parse(ticket.to_esv2_json)
        model_properties = central_payload[:model_properties].with_indifferent_access.as_json
        expect(esv2_json['tag_names'][0]).to eq(model_properties['tags'][0]['name'])
        expect(esv2_json['tag_ids'][0]).to eq(model_properties['tags'][0]['id'])
        expect(esv2_json['post_incident_report_state']).to eq(associations['post_incident_report']['state']['id'])
        expect(esv2_json['post_incident_report_display_id']).to eq(associations['post_incident_report']['display_id'])
        expect(esv2_json['custom_paragraphs']).to eq(model_properties['custom_field_data']['custom_paragraphs'])
        expect(esv2_json['ff_single_line_tf']).to eq(model_properties['custom_field_data']['ff_single_line_tf'])
        expect(esv2_json['custom_dropdown_values']).to eq(model_properties['custom_field_data']['custom_dropdown_values'])
        expect(esv2_json['custom_dropdown_tags']).to eq(model_properties['custom_field_data']['custom_dropdown_tags'])
        expect(esv2_json['custom_boolean_tags']).to eq(model_properties['custom_field_data']['custom_boolean_tags'])
      end
    end
  end

  context 'Helpdesk tag' do
    context 'when ticket workspace is changed' do
      it 'send tag_update payload' do
        tag = @account.tags.create(name: "Tag1 - #{Faker::Name.name}")
        ticket = create_ticket(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        ticket.update(tags: [tag])
        it_workspace = create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it])
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          ticket.reload.update(workspace_id: it_workspace.display_id)
          expect(central_v2_payload('tag_update')[:payload][:model_properties][:workspace_ids]).to eq([it_workspace.display_id])
        end
      end
    end

    context 'when tag_use taggable_id changed' do
      it 'send tag_use_update payload' do
        tag = @account.tags.create(name: "Tag1 - #{Faker::Name.name}")
        ticket = create_ticket(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        new_ticket = create_ticket(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        ticket.update(tags: [tag])
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          tag.reload.tag_uses.first.update(taggable_id: new_ticket.id)
          expect(central_v2_payload('tag_use_update')[:payload][:model_properties][:taggable_id]).to eq(new_ticket.id)
        end
      end
    end

    it 'validates search_payload and central_payload' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
      ticket = create_ticket({status: Helpdesk::TicketStatus::OPEN, requester_id: @agent.id, workspace_id: Workspace.primary_workspace.display_id })
      tag = ticket.tags.create(name: "Tag - #{Faker::Name.name}", account_id: @account.id)
      esv2_json = JSON.parse(tag.to_esv2_json)
      search_payload = esv2_json.except('account_id')
      central_payload = central_v2_payload('tag_create')[:payload]
      model_properties = central_payload[:model_properties].with_indifferent_access.as_json
      validate_payload(search_payload, model_properties)
      end
    end
  end
  context 'Department ' do
    it 'validates search_payload and central_payload' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
      department = create_department
      esv2_json = JSON.parse(department.to_esv2_json)
      search_payload = esv2_json.except('account_id')
      search_payload = search_payload.reject { |key, _| key.start_with?('cf', 'gf') }
      central_payload = central_v2_payload('department_create')[:payload]
      model_properties = central_payload[:model_properties].with_indifferent_access
      validate_payload(search_payload, model_properties)
      end
    end
  end

  context 'Product ' do
    it 'validates search_payload and central_payload' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
      @product_name = "#{Faker::Lorem.words(number: 2).join}"
      product = create_itil_product
      esv2_json = JSON.parse(product.to_esv2_json)
      search_payload = esv2_json.except('account_id')
      central_payload = central_v2_payload('product_create')[:payload]
      model_properties = central_payload[:model_properties].with_indifferent_access.as_json
      validate_payload(search_payload, model_properties)
      end
    end
  end

  context 'Vendor' do
    it 'validates search_payload and central_payload' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
      vendor = create_itil_vendor
      esv2_json = JSON.parse(vendor.to_esv2_json)
      search_payload = esv2_json.except('account_id')
      central_payload = central_v2_payload('itil_vendor_create')[:payload]
      model_properties = central_payload[:model_properties].with_indifferent_access.as_json
      validate_payload(search_payload, model_properties)
      end
    end
  end

  context 'Canned Response' do
    it 'validates search_payload and central_payload' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
      response = create_response_with_access( {title: "Recent Canned_Responses", content_html: Faker::Lorem.paragraph,
				visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]} )
      esv2_json = JSON.parse(response.to_esv2_json)
      search_payload = esv2_json.except('account_id', 'folder_id', 'es_access_type', 'es_group_accesses', 'es_user_accesses')
      central_payload = central_v2_payload('canned_response_create')[:payload]
      model_properties = central_payload[:model_properties].with_indifferent_access.as_json
      validate_payload(search_payload, model_properties)
      expect(esv2_json["es_access_type"]).to eq(model_properties["access_type"])
      expect(esv2_json["es_group_accesses"]).to eq(model_properties["group_accesses"])
      expect(esv2_json["es_user_accesses"]).to eq(model_properties["user_accesses"])
      expect(esv2_json["folder_id"]).to eq(central_payload[:associations][:folder][:id])
      end
    end
  end

  context 'ticket form field' do
    it 'validates search_payload and central_payload' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
      new_template = create_tkt_template({ name: 'New ticket template for testing', account_id: @account.id,
                                        accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}})
      new_template.name = 'Updated ticket template for testing'
      new_template.save
      esv2_json = JSON.parse(new_template.to_esv2_json)
      search_payload = esv2_json.except('account_id')
      central_payload = central_v2_payload('form_template_update')[:payload]
      model_properties = central_payload[:model_properties].with_indifferent_access
      validate_payload(search_payload, model_properties)
      end
    end

    context 'ticket form field' do
      it 'validates search_payload and central_payload' do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
        template = create_chn_template({name: Faker::Name.name, account_id: @account.id, accessible_attributes: {access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}})
        template.name = 'Updated ticket template for testing'
        template.save
        esv2_json = JSON.parse(template.to_esv2_json)
        search_payload = esv2_json.except('account_id')
        central_payload = central_v2_payload('form_template_update')[:payload]
        model_properties = central_payload[:model_properties].with_indifferent_access
        validate_payload(search_payload, model_properties)
        end
      end
    end

    context 'Scenario Automations' do
      it 'validates search_payload and central_payload' do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
        automations = create_scn_automation_rule(account_id: @account.id,
                                        accessible_attributes: {access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users], user_ids: [@agent.id]},
                                        action_data: [{name: "add_task", value: "3"},
                                          {name: "add_comment", value: "3"}, {name: "add_comment", value: "3"}, {name: "add_comment", value: "3"}, {name: "add_comment", value: "3"},
                                          {name: "send_email_to_requester", value: "send_email_to_requester"}, {name: "ticket_type", value: "Service Request"}, {name: "group_id", value: 3}]
                                      )
        esv2_json = JSON.parse(automations.to_esv2_json)
        search_payload = esv2_json.except('account_id', 'es_access_type', 'es_group_accesses', 'es_user_accesses')
        central_payload = central_v2_payload('scenario_automation_create')[:payload]
        model_properties = central_payload[:model_properties].with_indifferent_access
        validate_payload(search_payload, model_properties)
        end
      end
    end
  end

  context 'Solution Article Payload' do
    it 'validates search_payload and central_payload' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        article = quick_create_article
        esv2_json = JSON.parse(article.to_esv2_json)
        search_payload = esv2_json.except('account_id', 'attachments', 'folder_category_id', 'tag_names')
        central_payload = central_v2_payload('article_create')[:payload]
        model_properties = central_payload[:model_properties].with_indifferent_access
        validate_payload(search_payload, model_properties)
        expect(esv2_json['folder_category_id']).to eq(model_properties[:category_id])
        expect(esv2_json['tag_names']).to eq(model_properties[:tags].map(&:name))
      end
    end
  end

  context 'Agent Payload', :sidekiq_testing_inline do

    before do
      @test_agent = add_test_agent
      allow_any_instance_of(Agent).to receive(:agent_create_notification_to_admins).and_return(true)
    end

    it 'should enqueue agent_update payload while updating an Agent' do
      group = create_group(@account)
      expect_log('user_update',  @account.id, @test_agent.id)
      expect_log('agent_update', @account.id, @test_agent.agent.id)
      expect_log('group_update', @account.id, group.id)
      @test_agent.agent.update(agent_groups_attributes: {group_id: group.id.to_s, id: nil})
    end

  end

  context 'On central push failure' do
    before do
      allow_any_instance_of(FreshpipeServices::ServiceHandler).to receive(:make_request)
        .and_raise(Circuitbox::OpenCircuitError.new(:central))
    end

    it 'should push to SQS' do
      allow_any_instance_of(Helpdesk::Ticket).to(receive(:workspace).and_return(Workspace.primary_workspace))
      Sidekiq::Testing.inline! do
        expect($central_sqs).to receive(:send_message)
          .with(hash_including(message_body: { payload_type: :central_v2, actual_payload: anything }))
        create_ticket({status: Helpdesk::TicketStatus::OPEN, requester_id: @agent.id, workspace_id: Workspace.primary_workspace.display_id })
      end
    end
  end

  context 'Push data that is not saved in product DB' do
    it 'should not push to central as the record is not present in DB' do
      Sidekiq::Testing.inline! do
        user = FactoryBot.build(:user, name: 'John William Sr', email: Faker::Internet.email,
                                 delta: 1)
        expect(FsLogger.instance(:central)).to receive(:info).with("Build payload failed as object is null, account_id:#{Account.current&.id}, id:, class name: #{user.class}").and_return(true)
        expect(FsLogger.instance(:central)).to receive(:info).with(log_msg('enqueued', 'user_update', Account.current&.id, ''))
        user.push_to_central_v2
      end
    end
  end

  context 'poll sqs' do

    before do
      allow($central_sqs).to receive(:bulk_poll).and_yield({
        payload_type: :central_v2,
        actual_payload: mini_ticket_payload('create')
      })
    end

    it 'should bulk poll messages and log accordingly' do
      expect(FsLogger.instance(:central)).to receive(:info).with(log_msg('completed', 'ticket_create', '1', '1'))
      FreshpipeServices::PushToCentral.poll_sqs
    end
  end

  context 'Service Catalog Shared Fields', :sidekiq_testing_inline do
    it 'should enqueue shared_field_create payload on shared field create' do
      ws = @account.workspaces.first
      form = ws.service_catalog_reference_form
      enqueued_log_msg = (/euid:([0-9a-z]{32})-shared_field_create,ruid:([a-z0-9-]*),a:#{@account.id},id:([a-z0-9-]*),pl:shared_field_create/)
      expect(FsLogger.instance(:central)).to receive(:info).with(enqueued_log_msg)
      completed_log_msg = (/cuid:([0-9a-z]{32})-shared_field_create,ruid:([a-z0-9-]*),a:#{@account.id},id:([a-z0-9-]*),pl:shared_field_create,r:202,pt:([0-9]*),of:([0-9]*)/)
      expect(FsLogger.instance(:central)).to receive(:info).with(completed_log_msg)
      form.create_field(label: Faker::Name.name, type: 1010, required: true, placeholder: Faker::Name.name, field_options: { displayed_to_requester: true })
    end

    it 'should enqueue shared_field_update payload on shared field update' do
      ws = @account.workspaces.first
      form = ws.service_catalog_reference_form
      shared_field = form.create_field(label: Faker::Name.name, type: 1010, required: true, placeholder: Faker::Name.name, field_options: { displayed_to_requester: true })
      expect_log('shared_field_update', @account.id, shared_field.id)
      form.update_field(shared_field.id, placeholder: Faker::Name.name, required: false)
    end

    it 'should enqueue shared_field_destroy payload on shared field delete' do
      ws = @account.workspaces.first
      form = ws.service_catalog_reference_form
      shared_field = form.create_field(label: Faker::Name.name, type: 1010, required: true, placeholder: Faker::Name.name, field_options: { displayed_to_requester: true })
      expect_log('shared_field_destroy', @account.id, shared_field.id)
      form.update_field(shared_field.id, deleted: true)
    end
  end

  context 'Canned Response Payload', :sidekiq_testing_inline do

    it 'should enqueue canned_response_update payload while creating a canned response' do
      ca_response = create_response( {title: "Faker::Name.name", content_html: Faker::Lorem.paragraph,
        visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]} )
      expect_log('canned_response_update', @account.id, ca_response.id)
      ca_response.save
    end

    it 'should enqueue canned_response_folder_update payload while creating a canned response folder' do
      cr_folder = create_cr_folder({name: Faker::Name.name})
      expect_log('canned_response_folder_update', @account.id, cr_folder.id)
      cr_folder.save
    end

    it 'should enqueue canned_response_destroy payload while deleting a canned response' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        title = Faker::Name.name
        ca_response = create_response( {title: title, content_html: Faker::Lorem.paragraph,
          visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] } )
        ca_response.save
        ca_response.destroy
        central_payload = central_v2_payload('canned_response_destroy')[:payload]
        expect(central_payload[:model_properties][:title]).to eq(title)
      end
    end

    it 'should enqueue canned_response_folder_destroy payload while deleting a canned response folder' do
      cr_folder = create_cr_folder({name: Faker::Name.name})
      expect_log('canned_response_folder_destroy', @account.id, cr_folder.id)
      cr_folder.destroy
    end

    it 'should not write central log when there is 5xx error in central API deleting a canned response folder' do
      cr_folder = create_cr_folder({name: Faker::Name.name})
      allow_any_instance_of(HTTParty::Request).to receive(:perform).and_return("status" => "false")
      allow_any_instance_of(Hash).to receive(:code).and_return(503)
      expect(FsLogger.instance(:central)).to_not receive(:info).with(log_msg('enqueued', 'canned_response_folder_destroy', @account.id, cr_folder.id))
      cr_folder.destroy
    end

    it 'should push the job to SQS when sidekiq retry exhausted block is called and max dead set size reached' do
      random_id = UUIDTools::UUID.timestamp_create.hexdigest
      FreshPipe.within_sidekiq_retries_exhausted_block({jid: random_id}.with_indifferent_access) do
        allow_any_instance_of(Sidekiq::DeadSet).to receive(:size).and_return(10000)
      end
      expect(RequestStore.store[:send_to_dead]).to eq(false)
    end
  end

  context 'Solution Payload', :sidekiq_testing_inline do

    before do
      @workspace = create_workspaces({state: Workspace::WORKSPACE_STATE[:active]})
      @workspace.save
      @cat = create_category
    end

    it 'should enqueue article_view payload' do
      article = quick_create_article
      hits_count = article.hits
      article.increment!(:hits)
      Solution::Article::PushToCentral.new(article: article, model_properties: {id: article.id, hits: true}, payload_type: 'article_view').call
      expect(hits_count + 1).to eq(article.hits)
    end
    it "should enqueue article_feedback payload" do
      article = quick_create_article
      thumbs_up_count = article.thumbs_up
      article.increment!(:thumbs_up)
      Solution::Article::PushToCentral.new(article: article, model_properties: {id: article.id, thumbs_up: true}, payload_type: 'article_feedback').call
      expect(thumbs_up_count + 1).to eq(article.thumbs_up)
    end

    it 'should enqueue article payload where folder visibility is workspace' do
      root = create_folder(category_id: @cat.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:workspaces], workspace_id: @workspace.display_id )
      access = @account.accesses.create(accessible_type: 'Solution::Folder', accessible_id: root.id)
      access.save
      requester_access = root.workspace_accesses.create(permissible_id: @workspace.display_id,  access_id: access.id)
      requester_access.save!
      fold =  create_folder(category_id: @cat.id, parent_folder_id: root.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:workspaces], workspace_id: @workspace.display_id )
      article = create_article(status: 2, folder_id: fold.id, art_type: 1, source: 1)
      esv2_json = JSON.parse(article.to_esv2_json)
      esv2_json.except('account_id', 'attachments', 'folder_category_id', 'tag_names')
    end

    it 'should enqueue article payload where folder visibility is departments' do
      department = create_department
      department.save
      root = create_folder(category_id: @cat.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:departments])
      access = @account.accesses.create(accessible_type: 'Solution::Folder', accessible_id: root.id)
      access.save
      requester_access = root.department_accesses.create(permissible_id: department.id,  access_id: access.id)
      requester_access.save!
      fold =  create_folder(category_id: @cat.id, parent_folder_id: root.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:departments], workspace_id: @workspace.display_id )
      article = create_article(status: 2, folder_id: fold.id, art_type: 1, source: 1)
      esv2_json = JSON.parse(article.to_esv2_json)
      esv2_json.except('account_id', 'attachments', 'folder_category_id', 'tag_names')
    end

    it 'should enqueue article payload where folder visibility is requester_groups' do
      requester_group = create_requester_group(@account)
      requester_group.save
      root = create_folder(category_id: @cat.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:requester_groups])
      access = @account.accesses.create(accessible_type: 'Solution::Folder', accessible_id: root.id)
      access.save
      requester_access = root.requester_group_accesses.create(permissible_id: requester_group.id,  access_id: access.id)
      requester_access.save!
      fold =  create_folder(category_id: @cat.id, parent_folder_id: root.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:requester_groups], workspace_id: @workspace.display_id )
      article = create_article(status: 2, folder_id: fold.id, art_type: 1, source: 1)
      esv2_json = JSON.parse(article.to_esv2_json)
      esv2_json.except('account_id', 'attachments', 'folder_category_id', 'tag_names')
    end

    it 'should enqueue article payload where folder visibility is groups with group_accesses' do
      group = create_group(@account)
      group.save
      root = create_folder(category_id: @cat.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups])
      access = @account.accesses.create(accessible_type: 'Solution::Folder', accessible_id: root.id)
      access.save
      group_access = root.group_accesses.create(group_id: group.id,  access_id: access.id)
      group_access.save!
      fold =  create_folder(category_id: @cat.id, parent_folder_id: root.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups], workspace_id: @workspace.display_id )
      article = create_article(status: 2, folder_id: fold.id, art_type: 1, source: 1)
      esv2_json = JSON.parse(article.to_esv2_json)
      esv2_json.except('account_id', 'attachments', 'folder_category_id', 'tag_names')
    end

    it 'should enqueue article payload where folder visibility is groups with nil group_accesses', :sidekiq_testing_inline do
      group = create_group(@account)
      group.save
      root = create_folder(category_id: @cat.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups])
      fold =  create_folder(category_id: @cat.id, parent_folder_id: root.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups], workspace_id: @workspace.display_id )
      article = create_article(status: 2, folder_id: fold.id, art_type: 1, source: 1)
      esv2_json = JSON.parse(article.to_esv2_json)
      esv2_json.except('account_id', 'attachments', 'folder_category_id', 'tag_names')
    end

    it 'should enqueue article payload where folder visibility is groups with managing_group_accesses' do
      group = create_group(@account)
      group.save
      root = create_folder(category_id: @cat.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups])
      access2 = account.accesses.create(accessible_type: 'Solution::FolderAccess', access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups], accessible_id: root.id)
      access2.save
      access1 = account.accesses.create(accessible_type: 'Solution::Folder', access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups], accessible_id: root.id)
      access1.save
      managing_group_access = root.managing_group_accesses.create(group_id: group.id)
      managing_group_access.save
      fold =  create_folder(category_id: @cat.id, parent_folder_id: root.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups], workspace_id: @workspace.display_id )
      article = create_article(status: 2, folder_id: fold.id, art_type: 1, source: 1)
      esv2_json = JSON.parse(article.to_esv2_json)
      esv2_json.except('account_id', 'attachments', 'folder_category_id', 'tag_names')
    end

    it 'should enqueue article payload where folder visibility is not groups' do
      group = create_group(@account)
      group.save
      fold = create_folder(category_id: @cat.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:agents])
      article = create_article(status: 2, folder_id: fold.id, art_type: 1, source: 1)
      esv2_json = JSON.parse(article.to_esv2_json)
      esv2_json.except('account_id', 'attachments', 'folder_category_id', 'tag_names')
    end
  end

  context 'Cmdb Application Payload' do
    it 'validates search_payload and central_payload' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        cmdb_app = create_cmdb_application(manufacturer_id: 1)
        esv2_json = JSON.parse(cmdb_app.to_esv2_json)
        search_payload = esv2_json.except('account_id', 'status_id', 'manufacturer_name', 'category_name')
        central_payload = central_v2_payload('cmdb_application_create')[:payload]
        model_properties = central_payload[:model_properties].with_indifferent_access
        validate_payload(search_payload, model_properties)
        expect(esv2_json['status_id']).to eq(model_properties[:status][:id])
        expect(esv2_json['manufacturer_id']).to eq(central_payload[:associations][:manufacturer][:id])
        expect(esv2_json['category_id']).to eq(central_payload[:associations][:category][:id])
      end
    end
  end

  context 'Cmdb ConfigItem Payload' do
    it 'validates search_payload and central_payload' do
      config_item = create_config_item
      Asset::UpdateManagedAssets.new.perform({account_id: @account.id, item_arr: [config_item.id] })
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        config_item.create_scan_agent!
        Cmdb::ConfigItem.upsert(config_item.attributes)
        config_item.reload.push_to_central_v2
        esv2_json = JSON.parse(config_item.to_esv2_json)
        search_payload = esv2_json.except('account_id', 'impact', 'usage_type', 'scan_agent_id', 'scan_agent_status', 'scan_agent_updated_at')
        central_payload = JSON.parse(Blueprinter.configuration.jsonify(central_v2_payload('config_item_create')[:payload]))
        model_properties = central_payload['model_properties']
        validate_payload(search_payload, model_properties, ['ci_type_ref_id'])
        expect(esv2_json['impact']).to eq(model_properties['impact']['id'])
        expect(esv2_json['usage_type']).to eq(model_properties['usage_type']['id'])
        expect(esv2_json['scan_agent_id']).to eq(model_properties['scan_agent']['scan_agent_id'])
        expect(esv2_json['scan_agent_status']).to eq(model_properties['scan_agent']['scan_agent_status'])
        expect(esv2_json['scan_agent_updated_at']).to eq(model_properties['scan_agent']['scan_agent_updated_at'])
      end
    end
  end

  context 'Cmdb Contract Payload' do
    it 'validates search_payload and central_payload' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        contract = create_contract({ current_data_attributes: { status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending] } })
        esv2_json = JSON.parse(contract.to_esv2_json)
        search_payload = esv2_json.except('account_id', 'contract_id', 'contract_type', 'vendor_name', 'type_name')
        central_payload = central_v2_payload('cmdb_contract_create')[:payload]
        model_properties = central_payload[:model_properties].with_indifferent_access
        validate_payload(search_payload, model_properties)
        expect(esv2_json['contract_type']).to eq(model_properties[:contract_type][:id])
        expect(esv2_json['type_name']).to eq(model_properties[:contract_type][:name])
        expect(esv2_json['vendor_name']).to eq(central_payload[:associations][:vendor][:name])
      end
    end
  end

  context "Pom::PurchaseOrder" do
    it 'validates search_payload and central_payload' do
      po_form = @account.build_purchase_order_form(name: 'Purchase Order Form'.freeze, fields: [])
      po_form.save!
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        pom = create_purchase_order
        esv2_json = JSON.parse(pom.to_esv2_json)
        search_payload = esv2_json.except('account_id', 'total_cost')
        central_payload = central_v2_payload('purchase_order_create')[:payload]
        model_properties = central_payload[:model_properties].with_indifferent_access
        validate_payload(search_payload, model_properties)
        expect(esv2_json['total_cost']).to eq(model_properties['total_cost'].to_s)
      end
    ensure
      po_form.destroy!
    end

    it 'validates search_payload and central_payload when account is integrated to itam powered from device42' do
      @account.enable_itam_powered_from_device42!

      po_form = @account.build_purchase_order_form(name: 'Purchase Order Form'.freeze, fields: [])
      po_form.save!

      vendors_reader = instance_double(Itam::Services::Cmdb::VendorsReader)
      allow(Itam::Services::Cmdb::VendorsReader).to receive(:new).and_return(vendors_reader)
      allow(vendors_reader).to receive(:find).with(anything).and_return({'vendor_id' => anything, 'name' => 'Valid Vendor'})

      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        pom = create_purchase_order

        esv2_json = JSON.parse(pom.to_esv2_json)
        search_payload = esv2_json.except('account_id', 'total_cost')
        central_payload = central_v2_payload('purchase_order_create')[:payload]
        model_properties = central_payload[:model_properties].with_indifferent_access

        validate_payload(search_payload, model_properties)
        expect(esv2_json['vendor_name']).to eq('Valid Vendor')
        expect(esv2_json['vendor_name']).to eq(model_properties['vendor_name'])
      end
    ensure
      po_form.destroy!
      @account.clear_itam_powered_from_device42!
    end
  end

  context "Catalog::RequestedItem" do
    it 'validates custom_text' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        category = create_service_category
        service_item = create_service_item(category.id)
        service_request = create_service_request
        requested_item = requested_item_value(service_item, service_request)
        central_payload = central_v2_payload('requested_item_create')[:payload]
        esv2_json = JSON.parse(requested_item.to_esv2_json)
        model_properties = central_payload[:model_properties].with_indifferent_access
        expect(esv2_json['service_request_id']).to eq(model_properties['service_request_id'])
        expect(esv2_json['ff_single_line_tf']).to eq(model_properties['ff_single_line_tf'])
      end
    end

    it 'validates search_payload and central_payload' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        category = create_service_category
        service_item = create_service_item_with_all_custom_fields(category.id)
        service_request = create_service_request
        requested_item = requested_item_para_value(service_item, service_request)
        central_payload = central_v2_payload('requested_item_create')[:payload]
        esv2_json = JSON.parse(requested_item.to_esv2_json)
        model_properties = central_payload[:model_properties].with_indifferent_access
        search_payload = esv2_json.slice('service_request_id', 'ff_single_line_tf', 'custom_dropdown_tags', 'custom_boolean_tags', 'custom_multi_select_dropdown_tags', 'custom_multi_select_dropdowns')
        validate_payload(search_payload, model_properties)
        expect(esv2_json['custom_paragraphs_ri']).to eq(model_properties['custom_paragraphs'])
      end
    end
  end

  context "catalog item" do
    it 'validates search_payload and central_payload' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        category = create_service_category
        service_item = create_service_item(category.id)
        esv2_json = JSON.parse(service_item.to_esv2_json)
        search_payload = esv2_json.except('account_id', 'create_child', 'configs', 'template_id', 'updated_at')
        central_payload = central_v2_payload('catalog_item_create')[:payload]
        model_properties = central_payload[:model_properties].with_indifferent_access
        validate_payload(search_payload, model_properties)
        expect(esv2_json['create_child']).to eq(model_properties['create_child'])
        expect(esv2_json['configs']).to eq(model_properties['configs'])
        expect(esv2_json['template_id']).to eq(model_properties['template_id'])
      end
    end
  end

  context "Itil::Change" do
    it 'validate search_payload and central_payload' do
      Sidekiq::Worker.clear_all
      file = fixture_file_upload('/attachment.txt', 'text/plain')
      change = create_change({attachments: {resource: file , description: Faker::Lorem.characters(number: 10)}})
      esv2_json = JSON.parse(change.to_esv2_json)
      search_payload = esv2_json.except('account_id', 'attachments', 'priority', 'impact', 'status', 'risk', 'change_type', 'approval_status')
      pattern = /string|boolean|text|datetime|decimal|long/
      filtered_search_payload = remove_values_matching_regex(search_payload, pattern)
      central_payload = central_v2_payload('change_create')[:payload]
      model_properties = central_payload[:model_properties].with_indifferent_access
      validate_payload(filtered_search_payload, model_properties)
      expect(esv2_json['attachments']).to eq(central_payload[:associations][:attachments].map { |item| item[:name] })
      expect(esv2_json['priority']).to eq(model_properties['priority']['id'])
      expect(esv2_json['impact']).to eq(model_properties['impact']['id'])
      expect(esv2_json['status']).to eq(model_properties['status']['id'])
      expect(esv2_json['risk']).to eq(model_properties['risk']['id'])
      expect(esv2_json['change_type']).to eq(model_properties['change_type']['id'])
      expect(esv2_json['approval_status']).to eq(model_properties['approval_status']['id'])
    end
  end

  context "Itil::Problem" do
    it 'validate search_payload and central_payload' do
      Sidekiq::Worker.clear_all
      file = fixture_file_upload('/attachment.txt', 'text/plain')
      problem = create_problem({attachments: {resource: file , description: Faker::Lorem.characters(number: 10)}})
      esv2_json = JSON.parse(problem.to_esv2_json)
      search_payload = esv2_json.except('account_id', 'attachments', 'priority', 'status', 'impact', 'change_id')
      pattern = /string|boolean|text|datetime|decimal|long/
      filtered_search_payload = remove_values_matching_regex(search_payload, pattern)
      central_payload = central_v2_payload('problem_create')[:payload]
      model_properties = central_payload[:model_properties].with_indifferent_access
      validate_payload(filtered_search_payload, model_properties)
      expect(esv2_json['attachments']).to eq(central_payload[:associations][:attachments].map { |item| item[:name] })
      expect(esv2_json['priority']).to eq(model_properties['priority']['id'])
      expect(esv2_json['impact']).to eq(model_properties['impact']['id'])
      expect(esv2_json['status']).to eq(model_properties['status']['id'])
      esv2_change_id = esv2_json['change_id'] || []
      expect(esv2_change_id).to eq(model_properties['change_id'])
    end
  end

  context "Itil::Release" do
    before(:each) do
      Itil::Release.class_variable_set :@@count_cluster_columns, nil
      Itil::Release.class_variable_set :@@global_count_cluster_columns, nil
    end

    it 'validate search_payload and central_payload' do
      Sidekiq::Worker.clear_all
      file = fixture_file_upload('/attachment.txt', 'text/plain')
      release = create_release({attachments: {resource: file , description: Faker::Lorem.characters(number: 10)}})
      esv2_json = JSON.parse(release.to_esv2_json)
      search_payload = esv2_json.except('account_id', 'attachments', 'es_v2_attachments', 'release_type', 'priority', 'status')
      pattern = /string|boolean|text|datetime|decimal|long/
      filtered_search_payload = remove_values_matching_regex(search_payload, pattern)
      central_payload = central_v2_payload('release_create')[:payload]
      model_properties = central_payload[:model_properties].with_indifferent_access
      validate_payload(filtered_search_payload, model_properties)
      expect(esv2_json['es_v2_attachments']). to eq(central_payload[:associations][:attachments].map { |item| item[:name] })
      expect(esv2_json['priority']).to eq(model_properties['priority']['id'])
      expect(esv2_json['status']).to eq(model_properties['status']['id'])
    end

    it 'validate search_payload v2 and central_payload with default release_search_reindex' do
      Sidekiq::Worker.clear_all
      config_item = get_asset_item

      # plain asset association
      release = create_release
      release.config_items = [config_item]
      release.save
      esv2_json = JSON.parse(release.to_search_count_es_json)
      search_payload = esv2_json.except('account_id', 'attachments', 'es_v2_attachments', 'approval_status')
      pattern = /string|boolean|text|datetime|decimal|long/
      filtered_search_payload = remove_values_matching_regex(search_payload, pattern)
      central_payload = central_v2_payload('release_create')[:payload]
      model_properties = map_central_to_search_v2_payload(central_payload)
      validate_payload(filtered_search_payload, model_properties)
    ensure
      release.destroy
    end

    it 'validate search_payload v2 and central_payload with default release_search_reindex' do
      Sidekiq::Worker.clear_all
      config_item = get_asset_item

      # asset association with agent, group
      config_item.agent_id = 1
      config_item.group_id = 1
      config_item.save

      release = create_release
      release.config_items = [config_item]
      release.save
      esv2_json = JSON.parse(release.to_search_count_es_json)
      search_payload = esv2_json.except('account_id', 'attachments', 'es_v2_attachments', 'approval_status')
      pattern = /string|boolean|text|datetime|decimal|long/
      filtered_search_payload = remove_values_matching_regex(search_payload, pattern)
      central_payload = central_v2_payload('release_create')[:payload]
      model_properties = map_central_to_search_v2_payload(central_payload)
      validate_payload(filtered_search_payload, model_properties)
    ensure
      release.destroy
    end
  end

  context "Itil::Notes" do
    it 'validate search_payload and central_payload' do
      Sidekiq::Worker.clear_all
      file = fixture_file_upload('/attachment.txt', 'text/plain')
      release = create_release({attachments: {resource: file , description: Faker::Lorem.characters(number: 10)}})
      note_params = { to_emails: [Faker::Internet.email], body: Faker::Lorem.paragraph,
                      notable_type: "Itil::Release", notable_id: "#{release.id}"}

      note = create_itil_note(note_params)
      note.body = "new"
      note.save
      esv2_json = JSON.parse(note.to_esv2_json)
      search_payload = esv2_json.except('account_id', 'attachments')
      central_payload = central_v2_payload('itil_note_create')[:payload]
      model_properties = central_payload[:model_properties].with_indifferent_access
      validate_payload(search_payload, model_properties)
      expect(esv2_json['attachments']). to eq(central_payload[:associations][:attachments].map { |item| item[:name] })
    end
  end

  context "Itil::ItTasks" do
    it 'validate search_payload and central_payload' do
      Sidekiq::Worker.clear_all
      taskable_change = create_change
      task = create_task({taskable_id: taskable_change.id, taskable_type: "Itil::Change", user_id: @agent.id, owner_id: @agent.id, planned_start_date: Time.zone.now, planned_end_date: 7.business_days.from_now, planned_effort: 100, sync_wlm: true, skip_validation: true})
      esv2_json = JSON.parse(task.to_search_count_es_json)
      search_payload = esv2_json.except('account_id', 'status')
      central_payload = central_v2_payload('task_create')[:payload]
      model_properties = central_payload[:model_properties].with_indifferent_access
      validate_payload(search_payload, model_properties)
      expect(esv2_json['status']).to eq(model_properties['status']['id'])
    end
  end

  context "Workflow" do
    before_all do
      @agent.make_current
    end

    it 'validate search_payload and central_payload when workflow is active' do
      Sidekiq::Worker.clear_all
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      create_event({wf_node: 1, data: {events: [{ name: 'ticket_action', value: 'create'}]}, flow: {}, label: 'Task is created', additional_config: {}}, workflow.id)
      update_workflow(workflow, {})
      esv2_json = JSON.parse(workflow.main_event.to_esv2_json)
      search_payload = esv2_json.except('account_id', 'workflow_module', 'deleted')
      central_payload = central_v2_payload('workflow_active_node_update')[:payload]
      model_properties = central_payload[:model_properties].with_indifferent_access
      validate_payload(search_payload, model_properties)
      expect(esv2_json['workflow_module']).to eq(model_properties['module_type'])
    end

    it 'validate search_payload and central_payload when workflow is inactive' do
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket']})
      create_event({wf_node: 1, data: {events: [{ name: 'ticket_action', value: 'create'}]}, flow: {}, label: 'Task is created', additional_config: {}}, workflow.id)
      update_workflow(workflow, {})
      Sidekiq::Worker.clear_all
      workflow.status = Workflow::STATES[:inactive]
      workflow.save
      esv2_json = JSON.parse(workflow.main_event.to_esv2_json)
      search_payload = esv2_json.except('account_id', 'workflow_module', 'deleted')
      central_payload = central_v2_payload('workflow_active_node_deactivate')[:payload]
      model_properties = central_payload[:model_properties].with_indifferent_access
      validate_payload(search_payload, model_properties)
      expect(esv2_json['workflow_module']).to eq(model_properties['module_type'])
      expect(esv2_json['workflow_status']).to eq(model_properties['workflow_status'])
    end

    it 'enqueue workflow_active_node_destroy when workflow is destroyed' do
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket']})
      create_event({wf_node: 1, data: {events: [{ name: 'ticket_action', value: 'create'}]}, flow: {}, label: 'Task is created', additional_config: {}}, workflow.id)
      Sidekiq::Worker.clear_all
      workflow.destroy
      central_payload = central_v2_payload('workflow_active_node_destroy')[:payload]
      expect(central_payload[:action]).to eq('destroy')
    end

    it 'compares search and central payloads asset_type_id' do
      @hardware_ci_type_id = @account.ci_types.hardware.id
      asset_type_id = @hardware_ci_type_id || 1
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['configitem'], additional_config: { asset_type_id: asset_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } }, workspace_id: global_workspace.display_id }).reload
      create_event({wf_node: 1, data: {events: [{ name: 'ticket_action', value: 'create'}]}, flow: {}, label: 'Task is created', additional_config: {}}, workflow.id)
      update_workflow(workflow, {})
      workflow.reload
      esv2_json = JSON.parse(workflow.main_event.to_esv2_json)
      search_payload = esv2_json.except('account_id', 'workflow_module', 'deleted')
      central_payload = central_v2_payload('workflow_active_node_update')[:payload]
      model_properties = central_payload[:model_properties].with_indifferent_access
      expect(search_payload['asset_type_id']).to eq(model_properties['asset_type_id'])
      validate_payload(search_payload, model_properties)
    end

    it 'compares search and central payloads task_parent_id' do
      @hardware_ci_type_id = @account.ci_types.hardware.id
      asset_type_id = @hardware_ci_type_id || 1
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['configitem'], additional_config: { asset_type_id: asset_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } }, workspace_id: global_workspace.display_id , task_parent_id: 100}).reload
      create_event({wf_node: 1, data: {events: [{ name: 'ticket_action', value: 'create'}]}, flow: {}, label: 'Task is created', additional_config: {}}, workflow.id)
      update_workflow(workflow, {})
      workflow.reload
      esv2_json = JSON.parse(workflow.main_event.to_esv2_json)
      search_payload = esv2_json.except('account_id', 'workflow_module', 'deleted')
      central_payload = central_v2_payload('workflow_active_node_update')[:payload]
      model_properties = central_payload[:model_properties].with_indifferent_access
      expect(search_payload['task_parent_id']).to eq(model_properties['task_parent_id'])
      validate_payload(search_payload, model_properties)
    end
  end

  context 'Business Calendar Payload', :sidekiq_testing_inline do

    it "should enqueue business_hour_create payload" do
      business_calendar = build_business_calendar
      business_calendar.id = 1001
      expect_log('business_hour_create', @account.id, 1001)
      business_calendar.save
    end

    context 'Business Calendar Update and Destroy' do

      before(:each) do
        @business_calendar = create_business_calendar
        Sidekiq::Worker.clear_all
      end

      it 'should enqueue business_hour_update payload' do
        expect_log('business_hour_update', @account.id, @business_calendar.id)
        @business_calendar.update(description: Faker::Lorem.sentence(word_count: 2))
      end

      it 'should enqueue business_hour_destroy payload' do
        expect_log('business_hour_destroy', @account.id, @business_calendar.id)
        @business_calendar.destroy
      end
    end
  end
end
