# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('components/ticket/spec/helpers/ticket/requested_items_test_helper.rb')
require Sla::Engine.root.join('spec/support/sla_policy_helper')
RSpec.describe Workspace::TicketDataMigration do
  include WorkspaceHelper
  include Ticket::TicketFieldsTestHelper
  include Ticket::TicketsTestHelper
  include Catalog::ItemHelper
  include Ticket::RequestedItemsTestHelper
  include GroupHelper
  include DataMigrationHelper
  include SlaPolicyHelper
  include WorkspacesHelper
  include UsersHelper
  include TicketHelper

  before_all do
    @account.reload
    setup_source_ws
    setup_target_ws
    setup_groups
    setup_sla
    @user = @agent.reload
  end

  before(:each) do
    @user.make_current
    allow_any_instance_of(Account).to(receive(:global_workspace_from_cache).and_return(@global_ws))
    allow_any_instance_of(Helpdesk::Ticket).to receive(:via_ws_migration_tool?).and_return(true)
  end

  def load_from_cache(ticket)
    ticket.ws_migration_cache = @ws_migration_cache
  end

  def set_to_cache(target_workspace)
    @ws_migration_cache = {}
    @ws_migration_cache[:ams_config] = ::Ams.account_config
    @ws_migration_cache[:default_sla_policy] = target_workspace.sla_policies.includes(:sla_details).ticket_default
  end

  describe '#move_entity' do
    before do
      allow_any_instance_of(User).to receive(:privileged_workspace_from_cache).and_return({manage_tickets: [@source_workspace.display_id, @target_workspace.display_id]})
    end

    it 'should move the ticket to target workspace without callbacks' do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:via_ws_migration_tool?).and_return(false)
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id})
      ticket.sla_policy_id = @sla_policy.id
      ticket.save!
      allow_any_instance_of(Helpdesk::Ticket).to receive(:via_ws_migration_tool?).and_return(true)
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      DataMigrationStatus.new({'total': 1, 'job_id': 'sxv-khjsk-hkw21s'})
      allow_any_instance_of(Account).to receive(:restrict_open_mig?).and_return(true)
      data_migration = described_class.new(migrate_params(migration_rec, ticket))
      data_migration.migrate
      ticket.reload
      expect(ticket.workspace_id).to eq(@target_workspace.display_id)
    end

    it 'should move the sr ticket to target workspace without callbacks' do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:via_ws_migration_tool?).and_return(false)
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      source_service_category = create_service_category(name: 'migration category', workspace_id: @source_workspace.display_id)
      target_service_category = create_service_category(name: 'migration category', workspace_id: @target_workspace.display_id)
      source_catalog_item = create_service_item_with_custom_fields(source_service_category.id, {
        name: 'migration item',
        workspace_id: @source_workspace.display_id, label_value: %w(sr_number_field sr_decimal_field sr_checkbox_field)
      })
      source_catalog_item.fields = [get_field({type: :custom_text, label: 'sr_txt_field', required: false, visible_in_portal: true}),
                                    get_field({type: :custom_text, label: 'sr_txt_field_new', required: false, visible_in_portal: true}),
                                    get_field({type: :nested_field, label: 'sr_nested_field', required: false, visible_in_portal: true}),
                                    get_field({type: :custom_date_time, label: 'sr_date_field1', required: false, visible_in_portal: true}),
                                    get_field({type: :custom_date_time, label: 'sr_date_field2', required: false, visible_in_portal: true}),
                                    build_dynamic_one_section_data]
      source_catalog_item.save!
      target_catalog_item = create_service_item(target_service_category.id, {
        name: 'migration item',
        workspace_id: @target_workspace.display_id
      })
      target_catalog_item.fields = [get_field({type: :custom_text, label: 'sr_txt_field', required: false, visible_in_portal: true}),
                                    get_field({type: :custom_number, label: 'sr_number_field', required: false, visible_in_portal: true}),
                                    get_field({type: :custom_date_time, label: 'sr_date_field1', required: false, visible_in_portal: true, date_only: true}),
                                    get_field({type: :custom_date_time, label: 'sr_date_field2', required: false, visible_in_portal: true}),
                                    get_field({type: :custom_decimal, label: 'sr_decimal_field', required: false, visible_in_portal: true})]
      target_catalog_item.save!
      target_catalog_item.fields[0].update_values(label: 'sr_txt_field_new')
      target_catalog_item.save(validate: false)
      ticket = create_ticket({workspace_id: @source_workspace.display_id, ticket_type: 'Service Request'})
      ticket.sla_policy_id = @sla_policy.id
      ticket.save!
      req_item = create_catalog_requested_item(ticket.id, source_catalog_item.id, false)
      req_data = {source_catalog_item.fields[0].name => 'abc', source_catalog_item.fields[1].name => 'def', source_catalog_item.fields[3].name => 123}
      req_item.requested_item_value_attributes = req_data
      req_item.save!
      DataMigrationStatus.new({'total': 1, 'job_id': 'sxv-khjsk-hkw21s'})
      allow_any_instance_of(Account).to receive(:restrict_open_mig?).and_return(true)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:via_ws_migration_tool?).and_return(true)
      data_migration = described_class.new(migrate_params(migration_rec, ticket))
      data_migration.migrate
      ticket.reload
      expect(ticket.workspace_id).to eq(@target_workspace.display_id)
    end

    it 'should move the service req ticket to target workspace with callbacks' do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:via_ws_migration_tool?).and_return(false)
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      source_service_category = create_service_category(name: 'migration category', workspace_id: @source_workspace.display_id)
      target_service_category = create_service_category(name: 'migration category', workspace_id: @target_workspace.display_id)
      source_catalog_item = create_service_item_with_custom_fields(source_service_category.id, {
        name: 'migration item',
        workspace_id: @source_workspace.display_id, label_value: %w(sr_number_field sr_decimal_field sr_checkbox_field)
      })
      source_catalog_item.fields = [get_field({type: :custom_text, label: 'sr_txt_field', required: false, visible_in_portal: true}),
                                    get_field({type: :custom_text, label: 'sr_txt_field_new', required: false, visible_in_portal: true}),
                                    get_field({type: :nested_field, label: 'sr_nested_field', required: false, visible_in_portal: true}),
                                    get_field({type: :custom_date_time, label: 'sr_date_field1', required: false, visible_in_portal: true}),
                                    get_field({type: :custom_date_time, label: 'sr_date_field2', required: false, visible_in_portal: true}),
                                    build_dynamic_one_section_data]
      source_catalog_item.save!
      target_catalog_item = create_service_item(target_service_category.id, {
        name: 'migration item',
        workspace_id: @target_workspace.display_id
      })
      target_catalog_item.fields = [get_field({type: :custom_text, label: 'sr_txt_field', required: false, visible_in_portal: true}),
                                    get_field({type: :custom_number, label: 'sr_number_field', required: false, visible_in_portal: true}),
                                    get_field({type: :custom_date_time, label: 'sr_date_field1', required: false, visible_in_portal: true, date_only: true}),
                                    get_field({type: :custom_date_time, label: 'sr_date_field2', required: false, visible_in_portal: true}),
                                    get_field({type: :custom_decimal, label: 'sr_decimal_field', required: false, visible_in_portal: true})]
      target_catalog_item.save!
      target_catalog_item.fields[0].update_values(label: 'sr_txt_field_new')
      target_catalog_item.save(validate: false)
      ticket = create_ticket({workspace_id: @source_workspace.display_id, ticket_type: 'Service Request'})
      ticket.sla_policy_id = @sla_policy.id
      ticket.save!
      req_item = create_catalog_requested_item(ticket.id, source_catalog_item.id, false)
      req_data = {source_catalog_item.fields[0].name => 'abc', source_catalog_item.fields[1].name => 'def', source_catalog_item.fields[3].name => 123}
      req_item.requested_item_value_attributes = req_data
      req_item.save!
      allow_any_instance_of(Helpdesk::Ticket).to receive(:via_ws_migration_tool?).and_return(true)
      DataMigrationStatus.new({'total': 1, 'job_id': 'sxv-khjsk-hkw21s'})
      allow_any_instance_of(Account).to receive(:restrict_open_mig?).and_return(false)
      data_migration = described_class.new(migrate_params(migration_rec, ticket))
      data_migration.migrate
      ticket.reload
      expect(ticket.workspace_id).to eq(@target_workspace.display_id)
    end
  end

  describe '#migrate MI' do
    context 'when triggered with callbacks without validation' do
      before do
        allow(CloudAdapter::Storage).to receive(:store)
        allow_any_instance_of(Workspace).to receive(:major_incident_enabled?).and_return(true)
      end

      it 'should migrate successfully and update PIR information' do
        target_workspace = create_workspaces({template_type: Workspace::TEMPLATE_TYPE[:it]})
        set_to_cache(target_workspace)
        Current::MajorIncident.mim_event!
        ticket = create_ticket({ticket_type: TicketConstants::MAJOR_INCIDENT, workspace_id: @source_workspace.display_id})
        post_incident_report = FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id)
        migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: target_workspace.display_id})
        DataMigrationStatus.new({'total': 1, 'job_id': 'sxv-khjsk-hkw21s'}).persist
        described_class.new(migrate_params(migration_rec, ticket))
        attributes = {workspace_id: target_workspace.display_id}
        load_from_cache(ticket)
        ticket.migrate(attributes, true, true)
        post_incident_report.reload
        expect(ticket.workspace_id).to eq(target_workspace.display_id)
        expect(post_incident_report.workspace_id).to eq(target_workspace.display_id)
        expect(post_incident_report.send(:s3_msg_path)).to eq("#{Digest::SHA256.hexdigest(@account.id.to_s)}/#{post_incident_report.workspace_id}/tickets/#{ticket.id}/pir/#{post_incident_report.id}/msg.json")
      end

      it 'should migrate successfully and not update PIR status post migration' do
        target_workspace = create_workspaces({template_type: Workspace::TEMPLATE_TYPE[:it]})
        set_to_cache(target_workspace)
        Current::MajorIncident.mim_event!
        ticket = create_ticket({ticket_type: TicketConstants::MAJOR_INCIDENT, workspace_id: @source_workspace.display_id})
        post_incident_report = FactoryBot.create(:post_incident_report, ticket_id: ticket.id, state: Helpdesk::PostIncidentReport.states['published'], updated_by: @agent.id, workspace_id: ticket.workspace_id)
        migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: target_workspace.display_id})
        DataMigrationStatus.new({'total': 1, 'job_id': 'sxv-khjsk-hkw21s'}).persist
        described_class.new(migrate_params(migration_rec, ticket))
        allow_any_instance_of(Helpdesk::PostIncidentReport).to receive(:via_ws_migration_tool?).and_return(true)
        load_from_cache(ticket)
        attributes = {workspace_id: target_workspace.display_id}
        ticket.migrate(attributes, true, true)
        post_incident_report.reload
        expect(ticket.workspace_id).to eq(target_workspace.display_id)
        expect(post_incident_report.workspace_id).to eq(target_workspace.display_id)
        expect(post_incident_report.state).to eq('published')
      end
    end
  end

  describe '#migrate' do
    context 'when group mapping is empty' do
      before_all do
        clean_group_mappings
      end

      it 'ticket should not move to target workspace' do
        migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
        ticket = create_ticket({workspace_id: @source_workspace.display_id}, @s_group)
        migration = described_class.new(migrate_params(migration_rec, ticket))
        migration.migrate
        ticket.reload
        expect(ticket.workspace_id).to eq(@source_workspace.display_id)
      end
    end

    context 'when group mappings is present' do
      before_all do
        setup_group_mappings
      end

      before(:each) do
        @source_workspace.make_current
        refresh_fields(@source_workspace)
      end

      it 'ticket should move ticket from source workspace to target with custom values' do
        set_to_cache(@target_workspace)
        custom_fields = {"#{@source_txt_field.name}" => 'test123', "#{@source_txt_field_name_match.name}" => 'test456', "#{@source_bool_field.name}" => true,
                         "#{@source_dec_field.name}" => 123.23, "#{@source_drop_field.name}" => 'c1', "#{@source_num_field.name}" => 123,
                         "#{@source_multi_drop_field.name}" => @source_multi_drop_field.picklist_values.pluck(:display_id)}
        ticket = create_ticket({workspace_id: @source_workspace.display_id, custom_field: custom_fields})
        migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
        DataMigrationStatus.new({'total': 1, 'job_id': 'sxv-khjsk-hkw21s'}).persist
        migration = described_class.new(migrate_params(migration_rec, ticket))
        expect(BusinessCalendar).to receive(:set_time_zone).at_least(:once)
        save_count = 0
        allow(ticket).to receive(:set_sla_policy).and_return(save_count += 1)
        load_from_cache(ticket)
        attributes = {workspace_id: @target_workspace.display_id}
        ticket.migrate(attributes, true, true)
        expect(ticket.workspace_id).to eq(@target_workspace.display_id)
        expect(DataMigrationStatus.fetch).not_to be_nil
      end

      it 'ticket should move ticket from source workspace to target with source fields archived' do
        set_to_cache(@target_workspace)
        @source_txt_field_name_match.state = Helpdesk::TicketField::FIELD_STATES[:archived]
        @source_txt_field_name_match.save!
        custom_fields = {"#{@source_txt_field_name_match.name}" => 'test123'}
        ticket = create_ticket({workspace_id: @source_workspace.display_id, custom_field: custom_fields})
        create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
        load_from_cache(ticket)
        attributes = {workspace_id: @target_workspace.display_id, custom_field: {"#{@target_field_name_match.name}" => 'test123'}}
        ticket.migrate(attributes, true, true)
        ticket.reload
        expect(ticket.workspace_id).to eq(@target_workspace.display_id)
        expect(ticket.non_filterable_data.text_blob[@target_field_name_match.prefered_ff_col]).to eq("test123")
        expect(ticket.non_filterable_data.text_blob[@source_txt_field_name_match.prefered_ff_col]).to eq(nil)
        @source_txt_field_name_match.state = Helpdesk::TicketField::FIELD_STATES[:active]
        @source_txt_field_name_match.save!
      end

      it 'due_by should not update for resolved tickets' do
        custom_fields = {@source_txt_field_name_match.name.to_s => 'test123'}
        ticket = create_ticket({workspace_id: @source_workspace.display_id, custom_field: custom_fields, status: 4})
        create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
        attributes = {workspace_id: @target_workspace.display_id, custom_field: {@target_field_name_match.name.to_s => 'test123'}}
        expect(ticket).not_to receive(:update_dueby)
        ticket.migrate(attributes, true, true)
      end

      it 'due_by should not update for closed tickets' do
        custom_fields = {@source_txt_field_name_match.name.to_s => 'test123'}
        ticket = create_ticket({workspace_id: @source_workspace.display_id, custom_field: custom_fields, status: 5})
        create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
        attributes = {workspace_id: @target_workspace.display_id, custom_field: {@target_field_name_match.name.to_s => 'test123'}}
        expect(ticket).not_to receive(:update_dueby)
        ticket.migrate(attributes, true, true)
      end

      it 'update_dueby method should be called for open ticket.' do
        set_to_cache(@target_workspace)
        custom_fields = {@source_txt_field_name_match.name.to_s => 'test123'}
        ticket = create_ticket({workspace_id: @source_workspace.display_id, custom_field: custom_fields, status: 2})
        load_from_cache(ticket)
        create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
        attributes = {workspace_id: @target_workspace.display_id, custom_field: {@target_field_name_match.name.to_s => 'test123'}}
        expect(ticket).to receive(:update_dueby).at_least(:once)
        ticket.migrate(attributes, true, true)
      end

      it 'ticket should move ticket from source workspace to target with target fields archived' do
        set_to_cache(@target_workspace)
        @target_field_name_match.state = Helpdesk::TicketField::FIELD_STATES[:archived]
        @target_field_name_match.save!
        custom_fields = {"#{@source_txt_field_name_match.name}" => 'test123'}
        ticket = create_ticket({workspace_id: @source_workspace.display_id, custom_field: custom_fields})
        load_from_cache(ticket)
        create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
        attributes = {workspace_id: @target_workspace.display_id, custom_field: {"#{@target_field_name_match.name}" => 'test123'}}
        ticket.migrate(attributes, true, true)
        ticket.reload
        expect(ticket.workspace_id).to eq(@target_workspace.display_id)
        expect(ticket.non_filterable_data.text_blob[@target_field_name_match.prefered_ff_col]).to eq("test123")
        expect(ticket.non_filterable_data.text_blob[@source_txt_field_name_match.prefered_ff_col]).to eq(nil)
        @target_field_name_match.state = Helpdesk::TicketField::FIELD_STATES[:active]
        @target_field_name_match.save!
      end

      it 'should move tickets successfully with callbacks' do
        set_to_cache(@target_workspace)
        custom_fields = {"#{@source_txt_field.name}" => 'test123', "#{@source_bool_field.name}" => true,
                         "#{@source_dec_field.name}" => 123.23, "#{@source_drop_field.name}" => 'c1', "#{@source_num_field.name}" => 'blabla',
                         "#{@source_multi_drop_field.name}" => @source_multi_drop_field.picklist_values.pluck(:display_id)}
        ticket = create_ticket({workspace_id: @source_workspace.display_id, custom_field: custom_fields})
        load_from_cache(ticket)
        migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
        attributes = {workspace_id: @target_workspace.display_id}
        # allow_any_instance_of(Helpdesk::Ticket).to receive(:via_ws_migration_tool?).and_return(true)
        allow_any_instance_of(Account).to receive(:workflow_feature_enabled?).and_return(true)
        ticket.migrate(attributes, true, true)
        ticket.reload
        expect(ticket.workspace_id).to eq(@target_workspace.display_id)
      end

      it 'should move tickets successfully with callbacks and via_ws_migration_tool is false' do
        custom_fields = {"#{@source_txt_field.name}" => 'test123', "#{@source_bool_field.name}" => true,
                         "#{@source_dec_field.name}" => 123.23, "#{@source_drop_field.name}" => 'c1', "#{@source_num_field.name}" => 'blabla',
                         "#{@source_multi_drop_field.name}" => @source_multi_drop_field.picklist_values.pluck(:display_id)}
        ticket = create_ticket({workspace_id: @source_workspace.display_id, custom_field: custom_fields})
        create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
        attributes = {workspace_id: @target_workspace.display_id}
        allow_any_instance_of(Helpdesk::Ticket).to receive(:via_ws_migration_tool?).and_return(false)
        allow_any_instance_of(Account).to receive(:workflow_feature_enabled?).and_return(true)
        ticket.migrate(attributes, true, true)
        ticket.reload
        expect(ticket.workspace_id).to eq(@target_workspace.display_id)
      end

      it 'should move tickets successfully with additional field data' do
        set_to_cache(@target_workspace)
        ticket = create_ticket({ workspace_id: @source_workspace.display_id })
        attributes = { workspace_id: @target_workspace.display_id }
        ticket.ticket_additional_data.gf_text_01 = "Custom text"
        load_from_cache(ticket)
        ticket.migrate(attributes, true, true)
        ticket.reload
        expect(ticket.workspace_id).to eq(@target_workspace.display_id)
      end

      it 'ticket should not move ticket from source workspace to target with custom values if current user is nil' do
        User.reset_current_user
        custom_fields = {"#{@source_txt_field.name}" => 'test123', "#{@source_bool_field.name}" => true,
                         "#{@source_dec_field.name}" => 123.23, "#{@source_drop_field.name}" => 'c1', "#{@source_num_field.name}" => 'blabla'}
        ticket = create_ticket({workspace_id: @source_workspace.display_id, custom_field: custom_fields})
        migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
        DataMigrationStatus.new({'total': 1, 'job_id': 'sxv-khjsk-hkw21s'}).persist
        migration = described_class.new(migrate_params(migration_rec, ticket))
        migration.migrate
        ticket.reload
        expect(ticket.workspace_id).to eq(@source_workspace.display_id)
        migration_rec.reload
        expect(migration_rec.status).to eq(4)
        @user.make_current
      end

      it 'ticket should not move from source workspace to target with custom values' do
        custom_fields = {"#{@source_txt_field.name}" => 'test123', "#{@source_bool_field.name}" => true,
                         "#{@source_dec_field.name}" => 123.23, "#{@source_drop_field.name}" => 'c1', "#{@source_num_field.name}" => 'blabla'}
        ticket = create_ticket({workspace_id: @source_workspace.display_id, custom_field: custom_fields})
        migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
        DataMigrationStatus.fetch&.purge
        allow_any_instance_of(Workspace::TicketDataMigration).to receive(:move_data).and_raise(StandardError)
        migration = described_class.new(migrate_params(migration_rec, ticket))
        migration.migrate
        ticket.reload
        expect(ticket.workspace_id).to eq(@source_workspace.display_id)
        migration_rec.reload
        expect(migration_rec.status).to eq(4)
      end

      it 'ticket should not move if any internal error happens during movement' do
        custom_fields = {"#{@source_txt_field.name}" => 'test123', "#{@source_bool_field.name}" => true,
                         "#{@source_dec_field.name}" => 123.23, "#{@source_drop_field.name}" => 'c1', "#{@source_num_field.name}" => 'blabla'}
        ticket = create_ticket({workspace_id: @source_workspace.display_id, custom_field: custom_fields})
        migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
        allow(BaseRedis).to receive(:get_key).with('disable_optimisations').and_return(true)
        allow_any_instance_of(Workspace::TicketDataMigration).to receive(:move_data).and_raise(StandardError)
        migration = described_class.new(migrate_params(migration_rec, ticket))
        migration.migrate
        ticket.reload
        expect(ticket.workspace_id).to eq(@source_workspace.display_id)
        migration_rec.reload
        expect(migration_rec.status).to eq(4)
      end

      it 'ticket should not move from source workspace to target with custom values' do
        custom_fields = {"#{@source_txt_field.name}" => 'test123', "#{@source_bool_field.name}" => true,
                         "#{@source_dec_field.name}" => 123.23, "#{@source_drop_field.name}" => 'c1', "#{@source_num_field.name}" => 'blabla'}
        ticket = create_ticket({workspace_id: @source_workspace.display_id, custom_field: custom_fields})
        migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
        DataMigrationStatus.new({'total': 1, 'job_id': 'sxv-khjsk-hkw21s'}).persist
        allow_any_instance_of(Workspace::DataMigration).to receive(:move_data).and_raise(StandardError)
        migration = described_class.new(migrate_params(migration_rec, ticket))
        migration.send(:initialize_params)
        migration.send(:process_migration_failure)
        migration_rec.reload
        expect(migration_rec.status).to eq(4)
      end

      it 'Migration should not fail even if the fi' do
        allow_any_instance_of(Helpdesk::Ticket).to receive(:via_ws_migration_tool?).and_return(false)
        custom_fields = {"#{@source_txt_field.name}" => 'test123', "#{@source_bool_field.name}" => true,
                         "#{@source_dec_field.name}" => 123.23, "#{@source_drop_field.name}" => 'c1', "#{@source_num_field.name}" => 'blabla',
                         "#{@source_multi_drop_field.name}" => @source_multi_drop_field.picklist_values.pluck(:display_id)}
        ticket = create_ticket({workspace_id: @source_workspace.display_id, custom_field: custom_fields})
        allow_any_instance_of(Helpdesk::Ticket).to receive(:via_ws_migration_tool?).and_return(true)
        migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
        DataMigrationStatus.new({'total': 1, 'job_id': 'sxv-khjsk-hkw21s'}).persist
        migration = described_class.new(migrate_params(migration_rec, ticket))
        allow_any_instance_of(Helpdesk::Ticket).to receive(:analytics_sync_child_models).and_raise(StandardError)
        attributes = {workspace_id: @target_workspace.display_id}
        ticket.migrate(attributes, true, true)
        ticket.reload
        expect(ticket.workspace_id).to eq(@target_workspace.display_id)
        expect(DataMigrationStatus.fetch).not_to be_nil
      end

      context 'service request movement' do
        before do
          allow_any_instance_of(Helpdesk::Ticket).to receive(:update_resolution_time_by_bhrs)
        end

        it 'service request should not move to target workspace if multiple items with same name but category do not match' do
          migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
          source_service_category1 = create_service_category(name: 'migration category', workspace_id: @source_workspace.display_id)
          target_service_category1 = create_service_category(name: 'migration category test 1', workspace_id: @target_workspace.display_id)
          target_service_category2 = create_service_category(name: 'migration category test 2', workspace_id: @target_workspace.display_id)
          source_catalog_item = create_service_item_with_custom_fields(source_service_category1.id, {
            name: 'migration item',
            workspace_id: @source_workspace.display_id, label_value: %w(sr_number_field sr_decimal_field sr_checkbox_field)
          })
          source_catalog_item.fields = [get_field({type: :nested_field, label: 'sr_nested_field', required: false, visible_in_portal: true}),
                                        build_dynamic_one_section_data]
          source_catalog_item.save!
          target_catalog_item = create_service_item(target_service_category1.id, {
            name: 'migration item',
            workspace_id: @target_workspace.display_id
          })
          target_catalog_item.fields = [get_field({type: :custom_number, label: 'sr_number_field', required: false, visible_in_portal: true}),
                                        get_field({type: :custom_decimal, label: 'sr_decimal_field', required: false, visible_in_portal: true})]
          target_catalog_item.save!
          target_catalog_item2 = create_service_item(target_service_category2.id, {
            name: 'migration item',
            workspace_id: @target_workspace.display_id
          })
          target_catalog_item2.fields = [get_field({type: :custom_number, label: 'sr_number_field', required: false, visible_in_portal: true}),
                                        get_field({type: :custom_decimal, label: 'sr_decimal_field', required: false, visible_in_portal: true})]
          target_catalog_item2.save!
          ticket = create_ticket({workspace_id: @source_workspace.display_id, ticket_type: 'Service Request'})
          req_item = create_catalog_requested_item(ticket.id, source_catalog_item.id, false)
          req_data = {source_catalog_item.fields.first.name => 123, source_catalog_item.fields.second.name => '123.45', source_catalog_item.fields.last.name => 'true'}
          req_item.requested_item_value_attributes = req_data
          req_item.save!
          migration = described_class.new(migrate_params(migration_rec, ticket))
          migration.send(:initialize_params)
          expect { migration.send(:move_service_requests, ticket) }.to raise_error
          req_item.reload
          ticket.reload
          expect(req_item.item_id).to eq(source_catalog_item.id)
          expect(ticket.workspace_id).to eq(@source_workspace.display_id)
        end

        it 'service request should not move to target workspace if service item is not present in target workspace' do
          migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
          source_service_category = create_service_category(name: 'migration category', workspace_id: @source_workspace.display_id)
          source_catalog_item = create_service_item_with_custom_fields(source_service_category.id, {
              name: 'migration item',
              workspace_id: @source_workspace.display_id, label_value: %w(sr_number_field sr_decimal_field sr_checkbox_field)
          })
          ticket = create_ticket({workspace_id: @source_workspace.display_id, ticket_type: 'Service Request'})
          req_item = create_catalog_requested_item(ticket.id, source_catalog_item.id, false)
          req_data = {source_catalog_item.fields.first.name => 123, source_catalog_item.fields.second.name => '123.45', source_catalog_item.fields.last.name => true}
          req_item.requested_item_value_attributes = req_data
          req_item.save!
          migration = described_class.new(migrate_params(migration_rec, ticket))
          migration.migrate
          req_item.reload
          ticket.reload
          expect(req_item.item_id).to eq(source_catalog_item.id)
          expect(ticket.workspace_id).to eq(@source_workspace.display_id)
        end

        it 'move_service_requests should raise an error if service item is not present in target workspace' do
          migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
          source_service_category = create_service_category(name: 'migration category', workspace_id: @source_workspace.display_id)
          source_catalog_item = create_service_item_with_custom_fields(source_service_category.id, {
              name: 'migration item',
              workspace_id: @source_workspace.display_id, label_value: %w(sr_number_field sr_decimal_field sr_checkbox_field)
          })
          ticket = create_ticket({workspace_id: @source_workspace.display_id, ticket_type: 'Service Request'})
          req_item = create_catalog_requested_item(ticket.id, source_catalog_item.id, false)
          req_data = {source_catalog_item.fields.first.name => 123, source_catalog_item.fields.second.name => '123.45', source_catalog_item.fields.last.name => true}
          req_item.requested_item_value_attributes = req_data
          req_item.save!
          migration = described_class.new(migrate_params(migration_rec, ticket))
          migration.send(:initialize_params)
          expect { migration.send(:move_service_requests, ticket) }.to raise_error
          req_item.reload
          ticket.reload
          expect(req_item.item_id).to eq(source_catalog_item.id)
          expect(ticket.workspace_id).to eq(@source_workspace.display_id)
        end
      end
    end

    context 'when migration got stopped' do
      it 'ticket should not move to target workspace' do
        custom_fields = {"#{@source_txt_field.name}" => 'test123', "#{@source_bool_field.name}" => true,
                         "#{@source_dec_field.name}" => 123.23, "#{@source_drop_field.name}" => 'c1', "#{@source_num_field.name}" => 'blabla',
                         "#{@source_multi_drop_field.name}" => @source_multi_drop_field.picklist_values.pluck(:display_id)}
        ticket = create_ticket({workspace_id: @source_workspace.display_id, custom_field: custom_fields})
        migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
        DataMigrationStatus.new({'total': 1, 'job_id': 'sxv-khjsk-hkw21s', 'stopped': true}).persist
        DataMigrationStatus.fetch.stop
        migration = described_class.new(migrate_params(migration_rec, ticket))
        migration.migrate
        ticket.reload
        expect(ticket.workspace_id).to eq(@source_workspace.display_id)
      end
    end
  end

  describe '#get_field_value' do
    it 'should return array of values for lookup field' do
      lookup_field = create_lookup_field(@source_workspace.display_id)
      value = described_class.new.send(:get_field_value, lookup_field, {value: 12})
      expect(value).to eq(12)
    end

    it 'should return array of values for multi lookup field' do
      multi_lookup_field = create_multi_lookup_field(@source_workspace.display_id)
      values = described_class.new.send(:get_field_value, multi_lookup_field, [{value: 12}, {value: 23}])
      expect(values).to eq([12, 23])
    end

    it 'return value for custom_multi_select_dropdown' do
      field = create_custom_text_field
      values = described_class.new.send(:get_field_value, field, 42)
      expect(values).to eq(42)
    end

    it 'return value for custom_multi_select_dropdown' do
      field = create_custom_text_field
      allow(field).to receive(:field_type).and_return('custom_multi_select_dropdown')
      values = described_class.new.send(:get_field_value, field, [{ text: 'hi' }])
      expect(values).to eq(['hi'])
    end
  end

  describe '#non_it_target_ws' do
    it 'should return non it target workspace' do
      instance = described_class.new
      allow(instance).to receive(:target_workspace).and_return(Workspace.primary_workspace)
      expect(instance.send(:non_it_target_ws?)).to eq(false)
      expect(instance.send(:non_it_target_ws?)).to eq(false) # testing caching in instance variable
    end
  end

  describe '#total_records' do
    it 'should return total ticket count after applying given filter' do
      custom_fields = {"#{@source_txt_field.name}" => 'test123', "#{@source_bool_field.name}" => true,
                       "#{@source_dec_field.name}" => 123.23, "#{@source_drop_field.name}" => 'c1', "#{@source_num_field.name}" => 'blabla'}
      ticket = create_ticket({workspace_id: @source_workspace.display_id, custom_field: custom_fields})
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      BaseRedis.set_key(Itil::RedisKeys::WS_DATA_MIGRATION % {account_id: @account.id}, {total: 1, job_id: 'sxv-khjsk-hkw21s', status: 1}.to_json)
      migration = described_class.new(migrate_params(migration_rec, ticket))
      expect(migration.total_records).not_to eq(0)
    end
  end

  describe 'base model fallback method validations' do
    it 'scoper should raise an error' do
      data_mig = Workspace::DataMigration.new({})
      expect { data_mig.send(:scoper) }.to raise_error(StandardError)
    end

    it 'query_conditions should return an empty array' do
      data_mig = Workspace::DataMigration.new({})
      expect(data_mig.send(:query_conditions)).to eq([])
    end

    it 'joins should return an empty array' do
      data_mig = Workspace::DataMigration.new({})
      expect(data_mig.send(:joins)).to eq([])
    end
  end

  describe '#prepare_for_move' do
    it 'should return group not exist error if source group is not present in target' do
      clean_group_mappings
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      t_group = create_group(@account, {workspace_id: @target_workspace.display_id})
      create_data_migration_mappings({
                                         source_workspace_id: @source_workspace.display_id,
                                         target_workspace_id: @target_workspace.display_id,
                                         group_mappings: [
                                             {source_group_id: @s_group.id, target_group_id: t_group.id}
                                         ]
                                     })
      t_group.destroy!
      ticket = create_ticket({workspace_id: @source_workspace.display_id}, @s_group)
      data_migration = described_class.new(migrate_params(migration_rec, ticket))
      data_migration.send(:initialize_params)
      _, errors = data_migration.send(:prepare_for_move, ticket)
      expect(errors).to be_present
    end

    it 'should return agent not exist error' do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id})
      data_migration = described_class.new(migrate_params(migration_rec, ticket))
      data_migration.send(:initialize_params)
      _, errors = data_migration.send(:prepare_for_move, ticket)
      expect(errors).to be_present
    end

    it 'Even when agent is not part of the target workspace, resolved state ticket should be get migrated without any errors' do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id, status: 4})
      data_migration = described_class.new(migrate_params(migration_rec, ticket))
      data_migration.send(:initialize_params)
      _, errors = data_migration.send(:prepare_for_move, ticket)
      expect(errors).not_to be_present
    end

    it 'should return agent is not member of error' do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      clean_group_mappings
      create_data_migration_mappings({
                                         source_workspace_id: @source_workspace.display_id,
                                         target_workspace_id: @target_workspace.display_id,
                                         group_mappings: [
                                             {source_group_id: @s_group.id, target_group_id: @t_group.id}
                                         ]
                                     })
      @user.agent_groups.create(group_id: @s_group.id, observer: false, workspace_id: @source_workspace.display_id)
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id}, @s_group)
      allow_any_instance_of(User).to receive(:privileged_workspace_from_cache).and_return({manage_tickets: [@source_workspace.display_id, @target_workspace.display_id]})
      data_migration = described_class.new(migrate_params(migration_rec, ticket))
      data_migration.send(:initialize_params)
      _, errors = data_migration.send(:prepare_for_move, ticket)
      expect(errors).to be_present
    end

    it 'Even when agent is not part of the target group mapping, resolved state ticket should be get migrated without any errors' do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      clean_group_mappings
      create_data_migration_mappings({
                                         source_workspace_id: @source_workspace.display_id,
                                         target_workspace_id: @target_workspace.display_id,
                                         group_mappings: [
                                             {source_group_id: @s_group.id, target_group_id: @t_group.id}
                                         ]
                                     })
      @user.agent_groups.create(group_id: @s_group.id, observer: false, workspace_id: @source_workspace.display_id)
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id, status: 4}, @s_group)
      allow_any_instance_of(User).to receive(:privileged_workspace_from_cache).and_return({manage_tickets: [@source_workspace.display_id, @target_workspace.display_id]})
      data_migration = described_class.new(migrate_params(migration_rec, ticket))
      data_migration.send(:initialize_params)
      _, errors = data_migration.send(:prepare_for_move, ticket)
      expect(errors).not_to be_present
    end

    it 'Should return has an on-call agent group error if oncall group assigned' do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      clean_group_mappings
      @account.features.oncall_scheduling.create
      os_group = create_group(@account, { ocs_schedule_id: 1, name: 'ocs group', workspace_id: @source_workspace.display_id })
      @source_workspace.clear_workspace_groups_from_cache
      create_data_migration_mappings({
                                         source_workspace_id: @source_workspace.display_id,
                                         target_workspace_id: @target_workspace.display_id,
                                         group_mappings: [
                                             {source_group_id: os_group.id, target_group_id: @t_group.id}
                                         ]
                                     })
      @user.agent_groups.create(group_id: os_group.id, observer: false, workspace_id: @source_workspace.display_id)
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id}, os_group)
      allow_any_instance_of(User).to receive(:privileged_workspace_from_cache).and_return({manage_tickets: [@source_workspace.display_id, @target_workspace.display_id]})
      data_migration = described_class.new(migrate_params(migration_rec, ticket))
      data_migration.send(:initialize_params)
      _, errors = data_migration.send(:prepare_for_move, ticket)
      @account.features.oncall_scheduling.destroy
      expect(errors).to be_present
    end

    it 'should not return agent is not member of error if mapping present' do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      clean_group_mappings
      create_data_migration_mappings({
                                         source_workspace_id: @source_workspace.display_id,
                                         target_workspace_id: @target_workspace.display_id,
                                         group_mappings: [
                                             {source_group_id: @s_group.id, target_group_id: @t_group.id}
                                         ]
                                     })
      @user.agent_groups.create(group_id: @s_group.id, observer: false, workspace_id: @source_workspace.display_id)
      @user.agent_groups.create(group_id: @t_group.id, observer: false, workspace_id: @target_workspace.display_id)
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id}, @s_group)
      allow_any_instance_of(User).to receive(:privileged_workspace_from_cache).and_return({manage_tickets: [@source_workspace.display_id, @target_workspace.display_id]})
      data_migration = described_class.new(migrate_params(migration_rec, ticket))
      data_migration.send(:initialize_params)
      _, errors = data_migration.send(:prepare_for_move, ticket)
      expect(errors).to be_empty
    end

    it 'should not return any error as deactivated agent for open/in-progress tickets (no agent group assigned)' do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id, status: 2})
      ticket.responder.update(deleted: true)
      allow(ticket.responder).to receive(:present?).and_return(false) # ticket responder will be removed for open/in-progress tickets if deactivated agent assigned.
      allow_any_instance_of(User).to receive(:privileged_workspace_from_cache).and_return({manage_tickets: [@source_workspace.display_id, @target_workspace.display_id]})
      data_migration = described_class.new(migrate_params(migration_rec, ticket))
      data_migration.send(:initialize_params)
      _, errors = data_migration.send(:prepare_for_move, ticket)
      expect(errors).to be_empty
    end

    it 'should not return any error as deactivated agent for closed/resolved tickets (no agent group assigned)' do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id, status: 2})
      ticket.responder.update(deleted: true)
      allow(ticket.responder).to receive(:present?).and_return(true) # even if deactivated user not part of target ws, we'll continue to move the closed/resolved tickets
      allow_any_instance_of(User).to receive(:privileged_workspace_from_cache).and_return({manage_tickets: [@source_workspace.display_id]})
      data_migration = described_class.new(migrate_params(migration_rec, ticket))
      data_migration.send(:initialize_params)
      _, errors = data_migration.send(:prepare_for_move, ticket)
      expect(errors).to be_empty
    end

    it 'should not return any error' do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id})
      allow_any_instance_of(User).to receive(:privileged_workspace_from_cache).and_return({manage_tickets: [@source_workspace.display_id, @target_workspace.display_id]})
      data_migration = described_class.new(migrate_params(migration_rec, ticket))
      data_migration.send(:initialize_params)
      _, errors = data_migration.send(:prepare_for_move, ticket)
      expect(errors).to be_empty
    end

    it 'should not return any error as IT to IT MI migration is possible' do
      target_workspace = create_workspaces({template_type: Workspace::TEMPLATE_TYPE[:it]})
      allow_any_instance_of(Workspace).to receive(:major_incident_enabled?).and_return(true)
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: target_workspace.display_id})
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id, ticket_type: TicketConstants::MAJOR_INCIDENT})
      allow_any_instance_of(User).to receive(:privileged_workspace_from_cache).and_return({manage_tickets: [@source_workspace.display_id, target_workspace.display_id]})
      data_migration = described_class.new(migrate_params(migration_rec, ticket))
      data_migration.send(:initialize_params)
      _, errors = data_migration.send(:prepare_for_move, ticket)
      expect(errors).to be_empty
    end

    it 'should not return any error as the flag is memoized' do
      target_workspace = create_workspaces({template_type: Workspace::TEMPLATE_TYPE[:it]})
      allow_any_instance_of(Workspace).to receive(:major_incident_enabled?).and_return(true)
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: target_workspace.display_id})
      ticket1 = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id, ticket_type: TicketConstants::MAJOR_INCIDENT})
      ticket2 = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id, ticket_type: TicketConstants::MAJOR_INCIDENT})
      allow_any_instance_of(User).to receive(:privileged_workspace_from_cache).and_return({manage_tickets: [@source_workspace.display_id, target_workspace.display_id]})
      data_migration = described_class.new(migrate_params(migration_rec, ticket1))
      data_migration.send(:initialize_params)
      data_migration.send(:prepare_for_move, ticket1)
      _, errors = data_migration.send(:prepare_for_move, ticket2)
      expect(errors).to be_empty
    end
  end

  private

  def setup_source_ws
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @source_workspace = create_ws_with_ticket_field_mapping(({primary: true}))
    @source_workspace.make_current
    @source_workspace.ticket_fields.reload.all_custom_fields.destroy_all
    @source_num_field = create_custom_field_without_check('custom_number', 'number', {workspace_id: @source_workspace.display_id})
    @source_bool_field = create_custom_field_without_check('custom_check', 'checkbox', {workspace_id: @source_workspace.display_id})
    @source_dec_field = create_custom_field_without_check('custom_decimal', 'decimal', {workspace_id: @source_workspace.display_id})
    @source_txt_field = create_custom_field_without_check('custom_txt', 'text', {workspace_id: @source_workspace.display_id})
    @source_txt_field_name_match = create_custom_field_without_check('custom_txt_name_match', 'text', {workspace_id: @source_workspace.display_id})
    @source_drop_field = create_custom_field_dropdown(Faker::Lorem.words.first, %w[c1 c2 c3], true, @source_workspace.display_id)
    @source_multi_drop_field = create_multiselect_dropdown_field(%w(India Australia England), @source_workspace.display_id)
    create_ticket_field_mapping(@account.id, {workspace_id: @source_workspace.display_id})
    refresh_fields(@source_workspace)
    Workspace.reset_current
  end

  def setup_target_ws
    @target_workspace = create_ws_with_ticket_field_mapping({primary: false})
    @target_workspace.make_current
    @target_workspace.ticket_fields.reload.all_custom_fields.destroy_all
    @target_field_name_match = create_custom_field_without_check('custom_txt', 'text', {workspace_id: @target_workspace.display_id})
    @target_field_name_match.update(label: 'custom_txt_name_match')
    create_custom_field_without_check('custom_check', 'checkbox', {workspace_id: @target_workspace.display_id})
    create_ticket_field_mapping(@account.id, {workspace_id: @target_workspace.display_id})
    refresh_fields(@target_workspace)
    Workspace.reset_current
  end

  def setup_groups
    @s_group = create_group(@account, {workspace_id: @source_workspace.display_id})
    @source_workspace.clear_workspace_groups_from_cache
    @t_group = create_group(@account, {workspace_id: @target_workspace.display_id})
    @target_workspace.clear_workspace_groups_from_cache
  end

  def setup_group_mappings
    create_data_migration_mappings({
                                       source_workspace_id: @source_workspace.display_id,
                                       target_workspace_id: @target_workspace.display_id,
                                       group_mappings: [
                                           {source_group_id: @s_group.id, target_group_id: @t_group.id}
                                       ]
                                   })
  end

  def clean_group_mappings
    @account.data_migration_mappings.where({source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id}).delete_all
  end

  def setup_sla
    @sla_policy = create_sla_policy(@agent)
    @sla_policy.workspace_id = @global_ws.display_id
    @sla_policy.parent_entity = 'ticket'
    @sla_policy.is_default = true
    @sla_policy.save!
  end

  def migrate_params(migration_rec, ticket)
    {
        'source_workspace_id': @source_workspace.display_id,
        'target_workspace_id': migration_rec.target_workspace_id,
        'module': 'ticket',
        'count': 1,
        'triggered_at': Time.zone.now.to_s,
        'filter': [
            {
                'condition': 'workspace_id',
                'operator': 'is',
                'value': @source_workspace.display_id,
                'ff_name': 'default'
            },
            {
                'condition': 'status',
                'operator': 'is',
                'value': ticket.status,
                'ff_name': 'default'
            }
        ],
        'current_user_id': @user.id,
        'data_migration_id': migration_rec.id,
        'validate_response': { ticket_fields_diff: [{old_name: 'Location', new_name: 'Region'}, {old_name: 'City', new_name: 'Town'}],
                               service_item_diff: [{category_name: 'Desktop', old_name: 'dell', new_name: 'hp', field_diff: [{old_name: 'Location2', new_name: 'Region2'}, {old_name: 'city2', new_name: 'town2' }]}] }
    }
  end

  def refresh_fields(workspace)
    workspace.ticket_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: workspace.display_id)
    workspace.clear_ticket_fields_from_cache
  end
end
