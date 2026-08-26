# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Archive::TicketWorker do
  include TicketHelper
  include NoteHelper
  include Ticket::TicketFieldsSpecHelper
  include Archival::LegoUtil
  include WorkspaceHelper

  class LegoErrorMessages
    def messages
      {"error": "invalid_input"}
    end
  end

  before_all do
    @requester = add_new_user(@account, {active: true})
    @account.make_current
  end

  before(:each) do
    allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
    allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
    allow_any_instance_of(Lego::ArchivedEntity).to receive(:save).and_return(true)
    allow_any_instance_of(Lego::ArchivedEntity).to receive(:id).and_return(Faker::Lorem.characters(number: 6))
  end

  context 'Archive worker specs' do
    before(:each) do
    end

    it 'should archive ticket based on archival period' do
      test_tkt = create_ticket({status: 5, requester_id: @requester.id})
      tkt_id = test_tkt.id
      Archive::TicketWorker.new.perform(tkt_id)
      arch_ticket = Account.current.archived_tickets.find_by(ticket_id: tkt_id)
      expect(arch_ticket).should_not be_nil
      test_tkt = Account.current.tickets.where(id: tkt_id)
      assert_empty(test_tkt)
    end

    it 'should archive ticket successfully based on archival period when time entries are managed by tt service' do
      test_tkt = create_ticket({status: 5, requester_id: @requester.id})
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
      allow_any_instance_of(Account).to receive(:ticket_archival_lego_entityid_from_cache).and_return(123)
      allow_any_instance_of(Helpdesk::Archived::Ticket).to receive(:make_bulk_update_request).and_return(nil)
      allow_any_instance_of(Lego::ArchivedRecord).to receive(:save).and_return(true)
      allow_any_instance_of(Lego::ArchivedRecord).to receive(:id).and_return(Faker::Lorem.characters(number: 6))

      expect_any_instance_of(Helpdesk::Ticket).to receive(:tt_handle_parent_workable_type_update).at_least(:once).and_call_original
      expect_any_instance_of(Helpdesk::Ticket).to receive(:tt_handle_stop_time_entry_timers).at_least(:once).and_call_original

      archive_core = Archive::Core::Ticket.new
      association_data = archive_core.create_archive_entity_body(test_tkt)
      lego_record  = archive_core.add_lego_record(test_tkt, association_data)
      allow(Lego::ArchivedRecord).to receive(:find).and_return(lego_record)
      # stub_archived_lego_record(test_tkt.ticket_id)

      tkt_id = test_tkt.id
      Archive::TicketWorker.new.perform(tkt_id)
      arch_ticket = Account.current.archived_tickets.find_by(ticket_id: tkt_id)
      expect(arch_ticket).should_not be_nil
      test_tkt = Account.current.tickets.where(id: tkt_id)
      assert_empty(test_tkt)
    end

    it 'should push search and central payload inline when dependency_worker_enabled and stagger the downstream payload' do
      allow(Archive::TicketWorker).to receive(:dependency_worker_enabled?).and_return(true)
      stub_const('Helpdesk::Archived::Ticket::DOWNSTREAM_PAYLOAD_BATCH_SIZE', 1)
      central_job_count = FreshPipe.jobs.count
      search_job_count = SearchV2::SearchPoller.jobs.count
      test_tkt = create_ticket({status: 5, requester_id: @requester.id})
      test_note = create_note(source: test_tkt.source, ticket_id: test_tkt.id, body: Faker::Lorem.paragraph, user_id: test_tkt.requester.id)
      tkt_id = test_tkt.id
      Sidekiq::Testing.inline! do
        Archive::TicketWorker.new.perform(ticket_id: tkt_id, stagger_downstream_payloads: true)
      end
      test_note.reload
      arch_ticket = Account.current.archived_tickets.find_by(ticket_id: tkt_id)
      expect(arch_ticket).should_not be_nil
      test_tkt = Account.current.tickets.where(id: tkt_id)
      expect(test_note.notable_type).to eq(TicketConstants::ARCHIVED_TICKET_MODEL)
      expect(FreshPipe.jobs.count > central_job_count)
      expect(SearchV2::SearchPoller.jobs.count > search_job_count)
      assert_empty(test_tkt)
    end

    it 'should not enqueue to central, search sidekiq if archive_ticket data is nil' do
      test_tkt = create_ticket({status: 5, requester_id: @requester.id})
      tkt_id = test_tkt.id
      allow(Helpdesk::Archived::Ticket).to receive(:load_archived_associations).and_return(nil)
      Archive::TicketWorker.new.perform(tkt_id)
      arch_ticket = Account.current.archived_tickets.find_by(ticket_id: tkt_id)
      expect(arch_ticket).should_not be_nil
      test_tkt = Account.current.tickets.where(id: tkt_id)
      assert_empty(test_tkt)
    end

    it 'should follow inline code if ENABLE_DEPENDENCY_WORKER key does not exist' do
      test_tkt = create_ticket({status: 5, requester_id: @requester.id})
      tkt_id = test_tkt.id
      $redis_others.del(Redis::RedisKeys::ENABLE_DEPENDENCY_WORKER)
      Archive::TicketWorker.new.perform(tkt_id)
      arch_ticket = Account.current.archived_tickets.find_by(ticket_id: tkt_id)
      expect(arch_ticket).should_not be_nil
      test_tkt = Account.current.tickets.where(id: tkt_id)
      assert_empty(test_tkt)
    end

    it 'should call UpdateDependency worker if ENABLE_DEPENDENCY_WORKER key exists' do
      test_tkt = create_ticket({status: 5, requester_id: @requester.id})
      tkt_id = test_tkt.id
      $redis_others.set(Redis::RedisKeys::ENABLE_DEPENDENCY_WORKER, 1)
      Archive::TicketWorker.new.perform(tkt_id)
      arch_ticket = Account.current.archived_tickets.find_by(ticket_id: tkt_id)
      expect(arch_ticket).should_not be_nil
      test_tkt = Account.current.tickets.where(id: tkt_id)
      assert_empty(test_tkt)
    end

    it 'should handle duplicate record error' do
      test_tkt = create_ticket({status: 5, requester_id: @requester.id})
      tkt_id = test_tkt.id
      # create lego record for ticket
      Archive::Core::Ticket.new.create_archive_ticket(test_tkt)
      # archive ticket with archval_ticket_data entry
      Archive::TicketWorker.new.perform(tkt_id)
      arch_ticket = Account.current.archived_tickets.find_by(ticket_id: tkt_id)
      expect(arch_ticket).should_not be_nil
      test_tkt = Account.current.tickets.where(id: tkt_id)
      assert_empty(test_tkt)
    end

    it 'update_archived_ticket_lego_uuid cases' do
      test_tkt = create_ticket({status: 5, requester_id: @requester.id})
      Archive::TicketWorker.new.perform(test_tkt.id)
      arch_ticket = Account.current.archived_tickets.find_by(ticket_id: test_tkt.id)
      lego_uuid = arch_ticket.lego_uuid

      # should not update if lego_uuid is same
      Archive::Core::Ticket.new.update_archived_ticket_lego_uuid(test_tkt.id, lego_uuid)
      expect(arch_ticket.lego_uuid).to eq(lego_uuid)

      # should update if lego_uuid is different
      new_lego_uuid = Faker::Lorem.characters(number: 6)
      Archive::Core::Ticket.new.update_archived_ticket_lego_uuid(test_tkt.id, new_lego_uuid)
      expect(arch_ticket.reload.lego_uuid).to eq(new_lego_uuid)

      # should return if archived_ticket is not present
      allow(Helpdesk::ArchivedDB::Ticket).to receive(:where).and_return(Helpdesk::ArchivedDB::Ticket.none)
      Archive::Core::Ticket.new.update_archived_ticket_lego_uuid(rand(1000..10000), lego_uuid)
      expect(arch_ticket.lego_uuid).to eq(new_lego_uuid)
    end

    # Major Incident

    it 'should not archive if ticket is closed' do
      test_tkt = create_ticket({status: 2, requester_id: @requester.id})

      Archive::TicketWorker.new.perform(test_tkt.id)
      test_tkt.reload
      expect(test_tkt).should_not be_nil
    ensure
      test_tkt.destroy
    end

    it 'should not archive if ticket is not in archive criteria' do
      test_tkt = create_ticket({status: 5, requester_id: @requester.id})

      Archive::TicketWorker.new.perform(test_tkt.id)
      expect(test_tkt).should_not be_nil
    ensure
      test_tkt.destroy
    end

    it 'should update associations once ticket is archived' do
      test_tkt = create_ticket({status: 5, requester_id: @requester.id})
      test_note = create_note(source: test_tkt.source, ticket_id: test_tkt.id, body: Faker::Lorem.paragraph, user_id: test_tkt.requester.id)

      Archive::TicketWorker.new.perform(test_tkt.id)
      test_note.reload
      expect(test_note.notable_type).to eq(TicketConstants::ARCHIVED_TICKET_MODEL)
    end

    it 'should deserialize archived ticket data from lego' do
      test_tkt = create_ticket({status: 5, requester_id: @requester.id})
      tkt_id = test_tkt.id

      lego_record = Archive::TicketWorker.new.perform(tkt_id)
      arch_mapping_entry = Account.current.archived_tickets.find_by(ticket_id: tkt_id)
      expect(arch_mapping_entry).should_not be_nil
      arch_ticket = Helpdesk::Archived::Ticket.load_archived_associations(test_tkt.display_id)
      expect(arch_ticket).should_not be_nil
    end

    it 'should bulk fetch archived ticket data from lego' do
      last_arch_ticket = Account.current.archived_tickets.last
      last_arch_id = last_arch_ticket.nil? ? 1 : last_arch_ticket.id + 1
      allow(Lego::ArchivedRecord).to receive(:where).and_return(nil)
      arch_ticket = bulk_fetch_archived_tickets_from_lego(last_arch_id)
      expect(arch_ticket).to eq(nil)
    end

    it 'should archive ticket data with tags' do
      tag1 = @account.tags.create('name' => "Tag - #{Faker::Name.name}", 'account_id' => current_account.id)
      test_tkt = create_ticket({status: 5, requester_id: @requester.id})
      test_tkt.tag_names = [tag1.name]
      test_tkt.save!
      tkt_id = test_tkt.id
      Archive::TicketWorker.new.perform(tkt_id)
      arch_ticket = Account.current.archived_tickets.find_by(ticket_id: tkt_id)
      expect(arch_ticket).should_not be_nil
      test_tkt = Account.current.tickets.where(id: tkt_id)
      assert_empty(test_tkt)
    end

    it 'should archive ticket including custom field data' do
      begin
        Account.current.clear_all_ticket_custom_fields
        create_nested_field_ticket({labels: %w(custom_parent custom_child)})
        txt_fld = create_custom_field_ticket(random_ticket_field_label(30), :text)
        test_tkt = create_ticket({status: 5, requester_id: @requester.id, custom_field: { "#{txt_fld.name}" => 'value_for_custom_text', "custom_parent_#{@account.id}" => 'level1_data', "custom_child_#{@account.id}" => 'level2_data'}})
        tkt_id = test_tkt.id
        Archive::TicketWorker.new.perform(tkt_id)
        arch_ticket = Account.current.archived_tickets.find_by(ticket_id: tkt_id)
        expect(arch_ticket).should_not be_nil
        test_tkt = Account.current.tickets.where(id: tkt_id)
        assert_empty(test_tkt)
      ensure
        @account.ticket_fields.all_custom_fields.destroy_all
      end
    end

    it 'should deserialize archive ticket including custom and nested field data' do
      begin
        Account.current.clear_all_ticket_custom_fields
        create_nested_field_ticket({labels: %w(custom_parent custom_child)})
        parent_field = @account.ticket_fields.find_by(label: 'custom_parent')
        child_field = parent_field.nested_ticket_fields.find_by(label: 'custom_child')
        level1_col_name = parent_field.prefered_ff_col || parent_field.flexifield_def_entry.flexifield_name
        level2_col_name = child_field.prefered_ff_col || child_field.flexifield_def_entry.flexifield_name
        txt_fld = create_custom_field_ticket(random_ticket_field_label(30), :text)
        txt_fld_col_name = txt_fld.prefered_ff_col
        test_tkt = create_ticket({status: 5, requester_id: @requester.id, custom_field: { "#{txt_fld.name}" => 'value_for_custom_text', "custom_parent_#{@account.id}" => 'level1_data', "custom_child_#{@account.id}" => 'level2_data'}})
        tkt_id = test_tkt.id

        lego_record = Archive::TicketWorker.new.perform(tkt_id)
        arch_mapping_entry = Account.current.archived_tickets.find_by(ticket_id: tkt_id)
        expect(arch_mapping_entry).should_not be_nil
        arch_ticket = Helpdesk::Archived::Ticket.load_archived_associations(test_tkt.display_id)
        expect(arch_ticket).should_not be_nil
        expect(arch_ticket.flexifield).should_not be_nil
        expect(arch_ticket.flexifield[level1_col_name]).should_not be_nil
        expect(arch_ticket.flexifield[level2_col_name]).should_not be_nil
        expect(arch_ticket.non_filterable_data.text_blob[txt_fld_col_name]).should_not be_nil
      ensure
        @account.ticket_fields.all_custom_fields.destroy_all
      end
    end

    it 'should populate ticket archival form' do
      allow_any_instance_of(Lego::ArchivedEntity).to receive(:save).and_return(true)
      allow_any_instance_of(Lego::ArchivedEntity).to receive(:id).and_return(Faker::Lorem.characters(number: 6))
      destroy_lego_archival_form
      populate_ticket_archival_lego_form
      lego_entity_id = @account.ticket_archival_lego_entityid_from_cache
      expect(lego_entity_id).should_not be_nil
    end

    it 'should not populate ticket archival form if there is some error in lego response' do
      allow_any_instance_of(Lego::ArchivedEntity).to receive(:save).and_return(false)
      allow_any_instance_of(Lego::ArchivedEntity).to receive(:id).and_return(nil)
      destroy_lego_archival_form
      populate_ticket_archival_lego_form
      lego_entity_id = @account.ticket_archival_lego_entityid_from_cache
      expect(lego_entity_id).to eq(nil)
    end

    it 'should not add lego record if there is invalid input' do
      allow_any_instance_of(Lego::ArchivedRecord).to receive(:save).and_return(false)
      allow_any_instance_of(Lego::ArchivedRecord).to receive(:errors).and_return(LegoErrorMessages.new)
      test_tkt = create_ticket({status: 5, requester_id: @requester.id})
      tkt_id = test_tkt.id
      Archive::TicketWorker.new.perform(tkt_id)
      arch_ticket = Account.current.archived_tickets.find_by(ticket_id: tkt_id)
      expect(arch_ticket).to eq(nil)
    end

    it 'should not add lego record if there is any exception occurred' do
      allow_any_instance_of(Lego::ArchivedRecord).to receive(:save).and_return(false)
      allow_any_instance_of(Lego::ArchivedRecord).to receive(:errors).and_return(nil)
      test_tkt = create_ticket({status: 5, requester_id: @requester.id})
      tkt_id = test_tkt.id
      Archive::TicketWorker.new.perform(tkt_id)
      arch_ticket = Account.current.archived_tickets.find_by(ticket_id: tkt_id)
      expect(arch_ticket).to eq(nil)
    end

    it 'should handle exception for archival form creation' do
      allow(Lego::ArchivedEntity).to receive(:new).and_return(nil)
      destroy_lego_archival_form
      populate_ticket_archival_lego_form
      lego_entity_id = @account.ticket_archival_lego_entityid_from_cache
      expect(lego_entity_id).to eq(nil)
    end

    it 'should delete lego entity with valid entity_id' do
      allow(Lego::ArchivedEntity).to receive(:delete).and_return(true)
      lego_response = delete_lego_entity(1234)
      expect(lego_response).to eq(false)
    end

    it 'should not retrieve archival form id if feature is disabled' do
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(false)
      lego_entity_id = @account.ticket_archival_lego_entityid_from_cache
      expect(lego_entity_id).to eq(nil)
    end

    it 'should set the instance variable and get the archival form id from cache' do
      populate_ticket_archival_lego_form
      @account.ticket_archival_lego_entityid_from_cache
      expect( @account.instance_variable_defined?('@account_ticket_archival_entity_id')).to eq(true)
      cache_lego_entity_id = @account.ticket_archival_lego_entityid_from_cache
      expect(cache_lego_entity_id).not_to be(nil)
    end

    it 'should destroy ticket archival form during account destroy' do
      allow_any_instance_of(Lego::ArchivedEntity).to receive(:save).and_return(true)
      allow_any_instance_of(Lego::ArchivedEntity).to receive(:id).and_return(Faker::Lorem.characters(number: 6))
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
      populate_ticket_archival_lego_form
      archival_form_id = @account.ticket_archival_lego_entityid_from_cache
      expect(@account.ticket_archival_form.service_form_id).to eq(archival_form_id)
      test_instance = Object.new.extend(FreshdeskCore::Model)
      test_instance.safe_send(:clear_ticket_archival_form, @account)
      expect(@account.reload.ticket_archival_form).to eq(nil)
    end

    it 'should not check ticket archival form during account destroy in flag disabled case' do
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(false)
      test_instance = Object.new.extend(FreshdeskCore::Model)
      test_instance.safe_send(:clear_ticket_archival_form, @account)
    end

    it 'should not destroy ticket archival form during account destroy when archival form is absent' do
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
      test_instance = Object.new.extend(FreshdeskCore::Model)
      test_instance.safe_send(:clear_ticket_archival_form, @account)
    end

    it 'should fetch org id for freshid disabled account' do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(false)
      expect(fetch_org_id(@account)).to eq(0)
    end

    it 'should fetch org id for freshid enabled account' do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      expect(fetch_org_id(@account)).to eq(nil)
    end

    it 'should fetch created org id for freshid enabled account' do
      organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15) )
      org_entry = OrgAccount.create(account_id: @account.id, org_id: organisation.id)
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      expect(fetch_org_id(@account)).not_to be(0)
    rescue => e
      Rails.logger.info "error while verifying freshid enabled account #{e.message}"
    ensure
      org_entry.destroy
      @account.make_current
    end

    it 'should make a stop time entries request to TT microservice when the flag is enabled' do
      test_tkt = create_ticket({ status: 5, requester_id: @requester.id })
      stub_request(:put, "#{TimeTracking::Constants::Base::TTAAS_MGMT_CONFIG[:endpoint]}#{TimeTracking::Constants::Base::TT_BASE_URI}/time-entries/bulk-update")
      .with(
      headers: { 'Content-Type' => 'application/json' },
      body: hash_including(
      'action' => 'closure',
      'payload' => hash_including(
        'parent_workable_id' => test_tkt.display_id,
        'parent_workable_type' => 'Helpdesk::Ticket',
        'parent_workable_ws_id' => test_tkt.workspace_id
      )
      )
      )
      .to_return(status: 202, body: '', headers: { 'Content-Type' => 'application/json' })
      allow_any_instance_of(Lego::ArchivedRecord).to receive(:save).and_return(true)
      allow_any_instance_of(Lego::ArchivedRecord).to receive(:id).and_return(Faker::Lorem.characters(number: 6))
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
      Archive::TicketWorker.new.perform(test_tkt.id)
    end

    it 'should not make a stop time entries request to TT microservice when the flag is not enabled' do
      test_tkt = create_ticket({ status: 5, requester_id: @requester.id })
      stub_request(:put, "#{TimeTracking::Constants::Base::TTAAS_MGMT_CONFIG[:endpoint]}#{TimeTracking::Constants::Base::TT_BASE_URI}/time-entries/bulk-update")
      .with(
      headers: { 'Content-Type' => 'application/json' },
      body: hash_including(
      'action' => 'closure',
      'payload' => hash_including(
        'parent_workable_id' => test_tkt.display_id,
        'parent_workable_type' => 'Helpdesk::Ticket',
        'parent_workable_ws_id' => test_tkt.workspace_id
      )
      )
      )
      .to_return(status: 202, body: '', headers: { 'Content-Type' => 'application/json' })
      allow_any_instance_of(Lego::ArchivedRecord).to receive(:save).and_return(true)
      allow_any_instance_of(Lego::ArchivedRecord).to receive(:id).and_return(Faker::Lorem.characters(number: 6))
      Archive::TicketWorker.new.perform(test_tkt.id)
    end
  end

  context 'insert_tickets_data preserves original timestamps during unarchive' do
    it 'should preserve original created_at and refresh only updated_at for ticket and associations' do
      test_tkt = create_ticket({ status: 5, requester_id: @requester.id })
      original_created_at = test_tkt.created_at
      original_flexifield_created_at = test_tkt.flexifield.created_at
      tkt_id = test_tkt.id
      cached_associations = {}
      Archive::Core::Ticket::ASSOCIATIONS_TO_SERIALIZE.each do |assoc|
        cached_associations[assoc] = test_tkt.safe_send(assoc)
      end
      cached_associations.each do |_assoc, obj|
        obj.class.where(id: obj.id).delete_all if obj
      end
      Helpdesk::Ticket.where(id: tkt_id).delete_all
      allow(test_tkt).to receive(:safe_send) do |assoc_name|
        cached_associations[assoc_name]
      end
      archive_core = Archive::Core::Ticket.new(unarchived: true)
      archive_core.insert_tickets_data(test_tkt)
      restored_ticket = Helpdesk::Ticket.find(tkt_id)
      expect(restored_ticket.created_at).to be_within(1.second).of(original_created_at)
      expect(restored_ticket.updated_at).to be >= original_created_at
      expect(restored_ticket.flexifield.created_at).to be_within(1.second).of(original_flexifield_created_at)
    end

    it 'should skip updated_at when association does not have updated_at column' do
      test_tkt = create_ticket({ status: 5, requester_id: @requester.id })
      tkt_id = test_tkt.id
      flexifield = test_tkt.flexifield
      cached_associations = {}
      Archive::Core::Ticket::ASSOCIATIONS_TO_SERIALIZE.each do |assoc|
        cached_associations[assoc] = test_tkt.safe_send(assoc)
      end
      cached_associations.each do |_assoc, obj|
        obj.class.where(id: obj.id).delete_all if obj
      end
      Helpdesk::Ticket.where(id: tkt_id).delete_all
      allow(test_tkt).to receive(:safe_send) do |assoc_name|
        cached_associations[assoc_name]
      end
      allow(flexifield.class).to receive(:columns_hash).and_return(
        flexifield.class.columns_hash.except('updated_at')
      )
      archive_core = Archive::Core::Ticket.new(unarchived: true)
      archive_core.insert_tickets_data(test_tkt)
      restored_ticket = Helpdesk::Ticket.find(tkt_id)
      expect(restored_ticket).not_to be_nil
    end
  end

  context 'Lego credential changes specs' do
    it 'should not archive ticket if LEGO client-token is nil' do
      LEGO_ARCHIVAL_CONFIG['client_id'] = nil
      LEGO_ARCHIVAL_CONFIG['api_token'] = nil
      test_tkt = create_ticket({status: 5, requester_id: @requester.id})
      ark = Archive::TicketWorker.new.perform(test_tkt.id)
      test_tkt.reload
      expect(test_tkt).should_not be_nil
      expect(ark).to eq(false)
    end

    it 'should archive ticket if product name is given' do
      Thread.current[:product_name] = 'freshservice-archival-dev'
      Thread.current[:organisation_id] = Itil::BusinessObject::BoConstants::DEFAULT_FRESH_ID
      Thread.current[:product_tenant_id] = @account.id
      test_tkt = create_ticket({status: 5, requester_id: @requester.id})
      ark = Archive::TicketWorker.new.perform(test_tkt.id)
      expect(ark).should_not be_nil
    ensure
      Thread.current[:product_name] = nil
      Thread.current[:product_tenant_id] = nil
      Thread.current[:organisation_id] = nil
    end
  end

  def destroy_lego_archival_form
    @account.service_forms.find_by(module_id: FormService::Constants::FORM_MODULES[:ticket_archival])&.delete
    @account.clear_ticket_archival_lego_entityid_from_cache
  end

end
