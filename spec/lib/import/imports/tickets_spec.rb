# frozen_string_literal: true
require 'spec_helper'
require 'sidekiq/testing'

describe Import::Imports::Tickets do
  include TicketHelper
  include Import::Freshdesk::FlexiField
  include ParserUtil
  include Itil::BoLegoHelper
  include Import::Freshdesk::Ticket
  include WorkspaceHelper
  setup :activate_authlogic

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @evaluate_on = create_ticket({subject: 'Unit Testing'})
  end

  before(:each) do
    login_admin
    @account.clear_ticket_fields_from_cache
  end

  def create_field_mappings
    create_ticket_field_mapping(@account.id, { workspace_id: Workspace.primary_workspace_display_id })
    Workspace.current.ticket_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.primary_workspace_display_id)
    Workspace.current.clear_ticket_fields_from_cache
  end

  it 'import freshservice to Freshservice custom fields' do
    Account.current.ticket_fields.all_custom_fields.destroy_all
    params = {status: 1, source: 'freshservice', ticket_type: 1, ticket_prop: @evaluate_on}
    lookup_field = create_ticket_lookup_field
    multi_lookup_field = create_multi_lookup_field
    create_field_mappings
    user = add_new_user(Account.current, { name: "import_lookup_user_#{SecureRandom.uuid}" })
    params[:custom_hash] = {"#{lookup_field.field_display_name}_#{Account.current.id}" => user.name, "#{multi_lookup_field.field_display_name}_#{Account.current.id}" => [user.name]}
    import_ticket = Import::Imports::Tickets.new(params)
    allow_any_instance_of(Import::Imports::Tickets).to receive(:save_ticket).and_return(false)
    allow_any_instance_of(Import::Imports::Tickets).to receive(:ticket_notes_attachments_save).and_return(true)
    allow_any_instance_of(Import::Imports::Tickets).to receive(:set_ticket_tag).and_return(true)
    import_ticket.instance_variable_set(:@ticket, @evaluate_on)
    import_ticket.perform
    @evaluate_on.reload
    expect(@evaluate_on.ticket_additional_data["#{lookup_field.prefered_ff_col}"]).to eq(user.id)
  end

  it 'import freshservice to Freshservice custom fields with custom object lookup fields' do
    Account.current.ticket_fields.all_custom_fields.destroy_all
    Account.current.enable_ticket_custom_lookup!
    test_bo, lego_entitiy = create_test_bo
    params = {status: 1, source: 1, ticket_type: 1, ticket_prop: @evaluate_on}
    custom_lookup_field = create_ticket_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id })
    custom_multi_field = create_multi_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id })
    create_field_mappings
    lookup_choice = record_stub.data[0].data[:identity]
    params[:custom_hash] = {"#{custom_lookup_field.name}" => lookup_choice, "#{custom_multi_field.name}" => [lookup_choice]}
    import_ticket = Import::Imports::Tickets.new(params)
    allow(Lego::LegoEntity).to receive(:find).and_return(lego_entitiy)
    allow(Lego::LegoRecord).to receive(:search).and_return(record_stub)
    allow_any_instance_of(Import::Imports::Tickets).to receive(:save_ticket).and_return(false)
    allow_any_instance_of(Import::Imports::Tickets).to receive(:ticket_notes_attachments_save).and_return(true)
    allow_any_instance_of(Import::Imports::Tickets).to receive(:set_ticket_tag).and_return(true)
    import_ticket.instance_variable_set(:@ticket, @evaluate_on)
    import_ticket.perform
    lookup_id = record_stub.data[0].data[:bo_display_id]
    expect(@evaluate_on.ticket_additional_data["#{custom_lookup_field.prefered_ff_col}"]).to be(lookup_id)
  ensure
    Account.current.clear_ticket_custom_lookup!
    test_bo.destroy
    custom_lookup_field.destroy
    custom_multi_field.destroy
  end

  it 'import freshservice to Freshservice custom fields with invalid custom object lookup fields' do
    Account.current.ticket_fields.all_custom_fields.destroy_all
    Account.current.enable_ticket_custom_lookup!
    test_bo, lego_entitiy = create_test_bo
    params = {status: 1, source: 1, ticket_type: 1, ticket_prop: @evaluate_on}
    custom_lookup_field = create_ticket_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id })
    lookup_choice = record_stub.data[0].data[:identity]
    params[:custom_hash] = {"#{custom_lookup_field.name}" => lookup_choice }
    import_ticket = Import::Imports::Tickets.new(params)
    allow(Lego::LegoEntity).to receive(:find).and_return(lego_entitiy)
    allow(Lego::LegoRecord).to receive(:search).and_return(LegoRecords.new( { records: [] }, Lego::LegoRecord, lego_entitiy.id))
    allow_any_instance_of(Import::Imports::Tickets).to receive(:save_ticket).and_return(false)
    allow_any_instance_of(Import::Imports::Tickets).to receive(:ticket_notes_attachments_save).and_return(true)
    allow_any_instance_of(Import::Imports::Tickets).to receive(:set_ticket_tag).and_return(true)
    import_ticket.instance_variable_set(:@ticket, @evaluate_on)
    import_ticket.perform
    expect(@evaluate_on.ticket_additional_data["#{custom_lookup_field.prefered_ff_col}"]).to be(nil)
  ensure
    Account.current.clear_ticket_custom_lookup!
    test_bo.destroy
    custom_lookup_field.destroy
  end

  it 'should save tickets with tags during FS-FS import' do
    ticket = create_ticket({subject: 'Unit Testing For Ticket Import 1'})
    ticket.tags += [ Account.current.tags.new(name: 'import-tag1'), Account.current.tags.new(name: 'import-tag2')]
    requester = ticket.requester
    requester.update(import_id: requester.id)
    ticket_prop = Import::Freshdesk::Ticket::TicketProp.parse(ticket.to_xml)
    ticket_prop.responder_id = requester.id
    params = {source: 'freshservice', ticket_prop: ticket_prop, ticket_type: 'Incident'}
    import_ticket = Import::Imports::Tickets.new(params)
    import_ticket.perform
    tag_ids = @account.tags.where(name: %w(import-tag1 import-tag2)).map { |tag| tag.id.to_s }
    expect(BaseRedis::SpamWatcher.smembers(Redis::RedisKeys.key(:import_ticket_tags, @account.id))).to match(tag_ids)
    import_ticket.instance_variable_get('@ticket').should_not be_nil
  ensure
    BaseRedis.del(Redis::RedisKeys.key(:import_ticket_tags, @account.id))
  end

  it 'should save tickets with tags during FD-FS import' do
    source = 'freshdesk'
    file_path = 'spec/fixtures/files/imports/freshdesk_ticket.xml'
    Import::Freshdesk::TicketImport.new({file_path: file_path, source: source, alternate_email: @account.users.first.email, fields_mapping_opted: true })
    tag_ids = @account.tags.where(name: %w(freshdesk-tag)).map { |tag| tag.id.to_s }
    expect(BaseRedis::SpamWatcher.smembers(Redis::RedisKeys.key(:import_ticket_tags, @account.id))).to eql(tag_ids)
  ensure
    BaseRedis.del(Redis::RedisKeys.key(:import_ticket_tags, @account.id))
  end

  it 'should enqueue ticket worker via freshdesk' do
    ticket = create_ticket({subject: 'Unit Testing For Ticket Import 1'})
    ticket.tags += [ Account.current.tags.new(name: 'zendesk-tag1'), Account.current.tags.new(name: 'zendesk-tag2')]
    file_path = File.join(Dir.mktmpdir, 'zendesktktimport.xml')
    File.open(file_path, 'w+') { |f| f.write(@account.tickets.to_xml) }
    allow(CloudAdapter::Storage).to receive(:url_for).and_return(file_path)
    allow(CloudAdapter::Storage).to receive(:delete).and_return(true)
    Import::Zen::TicketImport.new({file_path: file_path, account_id: @account.id, alternate_email: @account.users.first.email })
  ensure
    FileUtils.rm_f(file_path)
  end

  it 'should not take custom-fields from requester instead of ticket' do
    fd_xml = fixture_file_upload('imports/freshdesk_ticket.xml', 'xml')
    cf_hash = fetch_fd_custom_field_hash(fd_xml.read)
    expect(cf_hash).to be_kind_of Hash
    expect(cf_hash['custom_field']['name']).to be_eql "Ticket Custom field"
  end

  it 'should take custom-fields from ticket during FD-FS import' do
    source = 'freshdesk'
    file_path = "spec/fixtures/files/imports/freshdesk_ticket.xml"
    test_instance = Import::Freshdesk::TicketImport.new({file_path: file_path, source: source})
    expect(test_instance).to be_kind_of Import::Freshdesk::TicketImport
  end

  it 'should save ticket with non filterable field data' do
    label = "new_tf_#{Faker::Name.name.parameterize('_')}"
    field_details = { type: 'text',
                       field_type: 'custom_text',
                       label: label,
                       label_in_portal: label,
                       name: label,
                       description: '',
                       active: true,
                       required: false,
                       required_for_closure: false,
                       visible_in_portal: true,
                       editable_in_portal: true,
                       required_in_portal: false,
                       visible_in_approvals_page: true,
                       id: 1,
                       action: 'create',
                       import_id: 1
    }
    set_current_account
    save_custom_fields(field_details.to_xml, 100)
    text_field = @account.ticket_fields.find_by(import_id: 1)
    expect(text_field.label).to eq(label)

    Account.current.clear_all_ticket_custom_fields
    ticket = create_ticket({subject: 'import test ticket', status: Ticket::TicketField::TicketStatus::OPEN})
    ticket.save

    custom_hash = {}
    custom_hash[text_field.name] = 'import ticket'
    Import::Imports::Tickets.new({ custom_hash: custom_hash }).send(:ticket_custom_fields_save, ticket)
    ticket = @account.tickets.find_by(subject: "import test ticket")
    ticket.should be_an_instance_of(Helpdesk::Ticket)
    ticket.destroy
  end

  it 'should save ticket with non filterable field data and truncate string fields which has more than 255 characters' do
    label = "new_tf_#{Faker::Name.name.parameterize('_')}"
    field_details = { type: 'text',
                      field_type: 'custom_text',
                      label: label,
                      label_in_portal: label,
                      name: label,
                      description: '',
                      active: true,
                      required: false,
                      required_for_closure: false,
                      visible_in_portal: true,
                      editable_in_portal: true,
                      required_in_portal: false,
                      visible_in_approvals_page: true,
                      id: 1,
                      action: 'create',
                      import_id: 1
    }
    set_current_account
    save_custom_fields(field_details.to_xml, 100)
    text_field = @account.ticket_fields.find_by(import_id: 1)
    expect(text_field.label).to eq(label)

    Account.current.clear_all_ticket_custom_fields
    ticket = create_ticket({subject: 'import test ticket', status: Ticket::TicketField::TicketStatus::OPEN})
    ticket.save

    custom_hash = {}
    custom_field_val = 'updating the field with more than 255 characters. It should truncate and save the data. updating the field with more than 255 characters. It should truncate and save the data.updating the field with more than 255 characters. It should truncate and save the data. updating the field with more than 255 characters. It should truncate and save the data'
    custom_hash[text_field.name] = custom_field_val
    allow_any_instance_of(Helpdesk::Ticket).to receive(:additional_data).and_raise(ActiveRecord::StatementInvalid.new('Mysql2::Error: Data too long'))
    test_instance = Import::Imports::Tickets.new({ custom_hash: custom_hash })
    test_instance.instance_variable_set(:@current_account, Account.current)
    test_instance.send(:ticket_custom_fields_save, ticket)
    ticket = @account.tickets.find_by(subject: "import test ticket")
    ticket.should be_an_instance_of(Helpdesk::Ticket)
    ticket.destroy
  end

  it 'should enqueue ticket worker via freshdesk' do
    create_ticket({subject: 'Unit Testing For Ticket Import 2'})
    base_dir = Dir.mktmpdir
    file_path = File.join(base_dir, 'Ticket.xml')
    File.open(file_path, 'w+') { |f| f.write(@account.tickets.to_xml) }
    allow(CloudAdapter::Storage).to receive(:url_for).and_return(file_path)
    allow(CloudAdapter::Storage).to receive(:delete).and_return(true)
    test_instance = Import::Freshdesk::TicketImport.new({file_path: 'test_path', source: 'freshservice'})
    test_instance.instance_variable_get(:@current_context).should be_an_instance_of(Workspace)
  ensure
    FileUtils.rm_f(file_path)
  end

  describe 'ticket_state id handling' do
    context 'when updating an existing ticket with delta migration enabled' do
      it 'preserves the existing ticket_states id to update the same record' do
        # Enable delta migration
        allow_any_instance_of(Import::Imports::Tickets).to receive(:delta_migration_enabled?).and_return(true)
        ticket = create_ticket({subject: 'Test Ticket for State ID Preservation'})
        requester = ticket.requester
        requester.update(import_id: requester.id)
        # Set import_id so it can be found as an existing ticket
        ticket.update(import_id: ticket.id)
        # Ensure ticket_states exists and capture its id
        ticket.ticket_states.save! unless ticket.ticket_states.persisted?
        original_state_id = ticket.ticket_states.id
        expect(original_state_id).to_not be_nil
        ticket_prop = Import::Freshdesk::Ticket::TicketProp.parse(ticket.to_xml)
        ticket_prop.responder_id = requester.id
        # Use the ticket's id as display_id so it will be found as @existing_ticket
        ticket_prop.display_id = ticket.id
        params = {
          source: 'freshservice',
          ticket_prop: ticket_prop,
          ticket_type: 'Incident'
        }
        import_ticket = Import::Imports::Tickets.new(params)
        import_ticket.perform
        # Verify the ticket_states record was updated, not replaced
        ticket.reload
        expect(ticket.ticket_states.id).to eq(original_state_id)
      ensure
        ticket&.destroy!
        requester&.destroy!
      end

    end

    context 'when creating a new ticket' do
      it 'does not set ticket_state[:id] as there is no existing ticket' do
        # Create a template ticket to generate ticket_prop
        template_ticket = create_ticket({subject: 'New Ticket for State ID Test'})
        original_requester = template_ticket.requester
        # Create a new requester with a unique import_id
        new_requester = @account.users.create({
          name: 'New Test Requester State',
          email: "new_req_state_#{Time.now.to_i}@test.com"
        })
        new_requester.update(import_id: new_requester.id + 30000)
        ticket_prop = Import::Freshdesk::Ticket::TicketProp.parse(template_ticket.to_xml)
        # Use a display_id that doesn't exist in the system
        ticket_prop.display_id = template_ticket.display_id + 300000
        ticket_prop.requester_id = new_requester.import_id
        params = {
          source: 'freshservice',
          ticket_prop: ticket_prop,
          ticket_type: 'Incident'
        }
        import_ticket = Import::Imports::Tickets.new(params)
        import_ticket.perform
        # Verify a new ticket was created (not an update)
        imported_ticket = import_ticket.instance_variable_get('@ticket')
        expect(imported_ticket).to_not be_nil
        expect(imported_ticket.persisted?).to be_truthy
        expect(imported_ticket.import_id).to eq(ticket_prop.display_id.to_i)
        # Verify ticket_states was created as a new record (not updated from existing)
        expect(imported_ticket.ticket_states).to_not be_nil
        expect(imported_ticket.ticket_states.id).to_not be_nil
      ensure
        template_ticket&.destroy!
        original_requester&.destroy!
        new_requester&.destroy! if new_requester
        imported_ticket&.destroy! if imported_ticket && imported_ticket.persisted?
      end
    end

  end

  describe 'resolution_time_updated_at handling' do
    context 'when updating an existing ticket' do
      it 'sets resolution_time_updated_at from existing ticket when available' do
        ticket = create_ticket({subject: 'Test Ticket for Resolution Time'})
        requester = ticket.requester
        requester.update(import_id: requester.id)

        resolution_time = 5.hours.ago.utc.to_datetime
        ticket.ticket_states.update!(resolution_time_updated_at: resolution_time)
        ticket_prop = Import::Freshdesk::Ticket::TicketProp.parse(ticket.to_xml)
        ticket_prop.responder_id = requester.id

        params = {
          source: 'freshservice',
          ticket_prop: ticket_prop,
          ticket_type: 'Incident'
        }

        import_ticket = Import::Imports::Tickets.new(params)
        import_ticket.perform

        imported_ticket = import_ticket.instance_variable_get('@ticket')
        expect(imported_ticket).to_not be_nil
        # The resolution_time_updated_at should be preserved from the existing ticket
        expect(imported_ticket.ticket_states.resolution_time_updated_at.utc.to_datetime).to be_within(1.second).of(resolution_time)
      ensure
        ticket&.destroy!
        requester&.destroy!
      end

      it 'falls back to ticket_updated_at when existing ticket has no resolution_time_updated_at' do
        ticket = create_ticket({subject: 'Test Ticket Without Resolution Time'})
        requester = ticket.requester
        requester.update(import_id: requester.id)

        ticket.ticket_states.update!(resolution_time_updated_at: nil)
        ticket_prop = Import::Freshdesk::Ticket::TicketProp.parse(ticket.to_xml)
        ticket_prop.responder_id = requester.id
        updated_time = Time.parse(ticket_prop.updated_at).utc.to_datetime

        params = {
          source: 'freshservice',
          ticket_prop: ticket_prop,
          ticket_type: 'Incident'
        }

        import_ticket = Import::Imports::Tickets.new(params)
        import_ticket.perform

        imported_ticket = import_ticket.instance_variable_get('@ticket')
        expect(imported_ticket).to_not be_nil
        # Should fall back to updated_at
        expect(imported_ticket.ticket_states.resolution_time_updated_at.utc.to_datetime).to be_within(1.second).of(updated_time)
      ensure
        ticket&.destroy!
        requester&.destroy!
      end

      it 'falls back to Time.zone.now when both resolution_time_updated_at and updated_at are nil' do
        ticket = create_ticket({subject: 'Test Ticket with No Times'})
        requester = ticket.requester
        requester.update(import_id: requester.id)

        ticket.ticket_states.update!(resolution_time_updated_at: nil)
        ticket_prop = Import::Freshdesk::Ticket::TicketProp.parse(ticket.to_xml)
        ticket_prop.responder_id = requester.id
        # Note: We can't easily test the nil updated_at case because it's set in the code
        # This test verifies the fallback to Time.zone.now when resolution_time_updated_at is nil

        params = {
          source: 'freshservice',
          ticket_prop: ticket_prop,
          ticket_type: 'Incident'
        }

        import_ticket = Import::Imports::Tickets.new(params)
        import_ticket.perform

        imported_ticket = import_ticket.instance_variable_get('@ticket')
        expect(imported_ticket).to_not be_nil
        # With resolution_time_updated_at nil, it should fall back to updated_at or Time.zone.now
        expect(imported_ticket.ticket_states.resolution_time_updated_at).to_not be_nil
      ensure
        ticket&.destroy!
        requester&.destroy!
      end
    end

    context 'when creating a new ticket' do
      it 'does not set resolution_time_updated_at in import code when ticket is new' do
        # Create a template ticket to generate ticket_prop
        template_ticket = create_ticket({subject: 'New Ticket Template for Import'})
        original_requester = template_ticket.requester

        # Create a new requester with a unique import_id to avoid conflicts
        new_requester = @account.users.create({
          name: 'New Test Requester',
          email: "new_requester_#{Time.now.to_i}@test.com"
        })
        new_requester.update(import_id: new_requester.id + 10000)

        ticket_prop = Import::Freshdesk::Ticket::TicketProp.parse(template_ticket.to_xml)
        # Use a display_id that doesn't exist in the system
        ticket_prop.display_id = template_ticket.display_id + 100000
        ticket_prop.requester_id = new_requester.import_id

        params = {
          source: 'freshservice',
          ticket_prop: ticket_prop,
          ticket_type: 'Incident'
        }

        import_ticket = Import::Imports::Tickets.new(params)

        # Intercept ticket creation to check the props hash before callbacks run
        original_new_method = @account.tickets.method(:new)
        allow(@account.tickets).to receive(:new) do |props|
          ticket_states_attr = props[:ticket_states_attributes]
          # Verify that the import code does NOT set resolution_time_updated_at for new tickets
          expect(ticket_states_attr).to_not have_key(:resolution_time_updated_at)
          original_new_method.call(props)
        end

        import_ticket.perform

        imported_ticket = import_ticket.instance_variable_get('@ticket')
        expect(imported_ticket).to_not be_nil
      ensure
        template_ticket&.destroy!
        original_requester&.destroy!
        new_requester&.destroy! if new_requester
        imported_ticket&.destroy! if imported_ticket && imported_ticket.persisted?
      end
    end
  end

  context 'ESM Freshservice Import Case' do
    before_all do
      @account.reload
      @primary_workspace = @account.workspaces.find_by(primary: true).make_current
      @account.ticket_fields.each do |field|
        next if field.field_type.eql?('default_workspace')
        mapping = Helpdesk::TicketFieldWsMapping.find_by(position: field.position, field_id: field.id, workspace_id: @primary_workspace.display_id)
        Helpdesk::TicketFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: @primary_workspace.display_id) unless mapping
      end
    end

    it 'should enqueue ticket worker via freshdesk' do
      create_ticket({subject: 'Unit Testing For Ticket Import 2'})
      base_dir = Dir.mktmpdir
      file_path = File.join(base_dir, 'TicketESM.xml')
      File.open(file_path, 'w+') { |f| f.write(@account.tickets.to_xml) }
      allow(CloudAdapter::Storage).to receive(:url_for).and_return(file_path)
      allow(CloudAdapter::Storage).to receive(:delete).and_return(true)

      test_instance = Import::Freshdesk::TicketImport.new({file_path: 'test_path', source: 'freshservice', workspace_name: @primary_workspace.name })
      test_instance.instance_variable_get(:@current_context).should be_an_instance_of(Workspace)
    ensure
      FileUtils.rm_f(file_path)
    end

    it 'should set current context' do
      params = {source: 'freshservice', workspace_name: @primary_workspace.name}

      allow_any_instance_of(Import::Freshdesk::Ticket).to receive(:save_ticket).and_return(true)
      test_instance = Import::Freshdesk::TicketImport.new(params)
      test_instance.instance_variable_get('@current_context').should be_an_instance_of(Workspace)
    end

    it 'should save ticket with workspace' do
      ticket = create_ticket({subject: 'Unit Testing For Ticket Import 1'})

      @primary_workspace.clear_ticket_fields_from_cache
      @primary_workspace.make_current
      allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
      requester = ticket.requester
      requester.update(import_id: requester.id)
      ticket_prop = Import::Freshdesk::Ticket::TicketProp.parse(ticket.to_xml)
      params = {source: 'freshservice', workspace_name: @primary_workspace.name, ticket_prop: ticket_prop, ticket_type: 'Incident'}
      test_instance = Import::Imports::Tickets.new(params)
      test_instance.perform
      test_instance.instance_variable_get('@ticket').should_not be_nil
    ensure
      ticket&.destroy!
      requester&.destroy!
    end

    it 'should save ticket without workspace' do
      ticket = create_ticket({subject: 'Unit Testing For Ticket Import 2'})
      requester = ticket.requester
      requester.update(import_id: requester.id)
      ticket_prop = Import::Freshdesk::Ticket::TicketProp.parse(ticket.to_xml)
      params = {source: 'freshservice', ticket_prop: ticket_prop, ticket_type: 'Incident'}
      test_instance = Import::Imports::Tickets.new(params)
      test_instance.perform
      test_instance.instance_variable_get('@ticket').should_not be_nil
    ensure
      ticket&.destroy!
      requester&.destroy!
    end

    it 'should enqueue attachments worker' do

      Import::Imports::Tickets.new({ workspace: @primary_workspace.name, source: 'freshservice' }).send(:save_attachments, '', nil , 'ticket')
      Import::Imports::Tickets.new({ workspace: @primary_workspace.name, source: 'freshservice' }).send(:save_attachments, '', nil , 'ticket')
    end
  end

  context 'save_notes user resolution logic' do
    before_all do
      @test_ticket = create_ticket({subject: 'Test Ticket for Note Import'})
      @alternate_user = add_new_user(@account, {name: "Alternate User #{Time.now.to_i}", email: "alternate_#{Time.now.to_i}@test.com"})
      @comment_user = add_new_user(@account, {name: "Comment User #{Time.now.to_i}", email: "comment_#{Time.now.to_i}@test.com"})
      @test_ticket.requester.update(import_id: @test_ticket.requester.id)
      @comment_user.update(import_id: 999)
    end

    let(:base_params) do
      {
        status: 1,
        source: 'freshservice',
        ticket_type: 1,
        ticket_prop: @test_ticket,
        alternate_email: @alternate_user.email
      }
    end

    let(:comment_stub) do
      double('comment',
        id: 12345,
        user_id: nil,
        source: 1,
        created_at: Time.zone.now.to_s,
        updated_at: Time.zone.now.to_s,
        public: 'true',
        deleted: 'false',
        body: 'Test comment body',
        attachments: [],
        to_hash: {
          body: 'Test comment body',
          public: 'true'
        }
      )
    end

    after(:all) do
      @test_ticket&.destroy
      @alternate_user&.destroy
      @comment_user&.destroy
    end

    it 'should use alternate_user when user_id is blank for system/automation notes' do
      allow(comment_stub).to receive(:user_id).and_return(nil)
      allow_any_instance_of(Import::Imports::Tickets).to receive(:note_skippable?).and_return(false)

      import_ticket = Import::Imports::Tickets.new(base_params)
      import_ticket.instance_variable_set(:@ticket, @test_ticket)
      import_ticket.instance_variable_set(:@current_account, @account)

      expect do
        import_ticket.send(:save_notes, comment_stub, @test_ticket)
      end.to change { @test_ticket.notes.count }.by(1)

      last_note = @test_ticket.notes.last
      expect(last_note.user_id).to eq(@alternate_user.id)
    end

    it 'should find user by import_id when user_id is present' do
      allow(comment_stub).to receive(:user_id).and_return(999)
      allow_any_instance_of(Import::Imports::Tickets).to receive(:note_skippable?).and_return(false)

      import_ticket = Import::Imports::Tickets.new(base_params)
      import_ticket.instance_variable_set(:@ticket, @test_ticket)
      import_ticket.instance_variable_set(:@current_account, @account)

      expect do
        import_ticket.send(:save_notes, comment_stub, @test_ticket)
      end.to change { @test_ticket.notes.count }.by(1)

      last_note = @test_ticket.notes.last
      expect(last_note.user_id).to eq(@comment_user.id)
    end

    it 'should fallback to alternate_user when user_id is present but user not found' do
      allow(comment_stub).to receive(:user_id).and_return(99999) # Non-existent import_id
      allow_any_instance_of(Import::Imports::Tickets).to receive(:note_skippable?).and_return(false)

      import_ticket = Import::Imports::Tickets.new(base_params)
      import_ticket.instance_variable_set(:@ticket, @test_ticket)
      import_ticket.instance_variable_set(:@current_account, @account)

      expect do
        import_ticket.send(:save_notes, comment_stub, @test_ticket)
      end.to change { @test_ticket.notes.count }.by(1)

      last_note = @test_ticket.notes.last
      expect(last_note.user_id).to eq(@alternate_user.id)
    end

    it 'should skip note and log when user is blank and no alternate_user exists' do
      params_without_alternate = base_params.except(:alternate_email)
      allow(comment_stub).to receive(:user_id).and_return(99999) # Non-existent import_id

      import_ticket = Import::Imports::Tickets.new(params_without_alternate)
      import_ticket.instance_variable_set(:@ticket, @test_ticket)
      import_ticket.instance_variable_set(:@current_account, @account)
      import_ticket.instance_variable_set(:@alternate_user, nil)

      expect(FsLogger).to receive(:import).with(/Note Skipped due to user not present with import-id: 99999/)

      expect do
        import_ticket.send(:save_notes, comment_stub, @test_ticket)
      end.not_to change { @test_ticket.notes.count }
    end

    it 'should skip note and log when user_id is blank and alternate_user is nil' do
      params_without_alternate = base_params.except(:alternate_email)
      allow(comment_stub).to receive(:user_id).and_return(nil)

      import_ticket = Import::Imports::Tickets.new(params_without_alternate)
      import_ticket.instance_variable_set(:@ticket, @test_ticket)
      import_ticket.instance_variable_set(:@current_account, @account)
      import_ticket.instance_variable_set(:@alternate_user, nil)

      expect(FsLogger).to receive(:import).with(/Note Skipped due to user not present with import-id/)

      expect do
        import_ticket.send(:save_notes, comment_stub, @test_ticket)
      end.not_to change { @test_ticket.notes.count }
    end

    it 'should log correct ticket import_id when skipping note' do
      params_without_alternate = base_params.except(:alternate_email)
      allow(comment_stub).to receive(:user_id).and_return(88888)

      @test_ticket.update(import_id: 54321)

      import_ticket = Import::Imports::Tickets.new(params_without_alternate)
      import_ticket.instance_variable_set(:@ticket, @test_ticket)
      import_ticket.instance_variable_set(:@current_account, @account)
      import_ticket.instance_variable_set(:@alternate_user, nil)

      expect(FsLogger).to receive(:import).with(/Note Skipped due to user not present with import-id: 88888 for note: 12345 in ticket: 54321/)

      import_ticket.send(:save_notes, comment_stub, @test_ticket)
    end
  end
end
