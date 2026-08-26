# frozen_string_literal: true

require 'spec_helper'

describe SubscriptionAdmin::Imports::CsvController do
  include TicketHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Itil::ReleaseHelper
  include WorkspaceHelper

  setup :activate_authlogic
  before_all do
    @account.change_fields.where(field_type: 'custom_multi_select_dropdown').destroy_all
    @account.ticket_fields.all_custom_fields.destroy_all
    @account.clear_ticket_fields_from_cache
  end
  before(:each) { login_admin_user }

  describe '#csv import', :sidekiq_testing_disable do
    it 'should import change multiselect fields to imports' do
      change_mod = create_change
      multiselect = create_change_multiselect_dropdown_field
      field_choices_values = multiselect.picklist_values.pluck(:value)
      field_choices_ids =  multiselect.picklist_values.pluck(:display_id)
      change_count = @account.itil_changes.count
      change_subject = Faker::Lorem.sentence
      args = {csv_row: {'Change Id' => change_mod.display_id.to_s, 'Requester' => change_mod.requester.email, 'Subject' => change_subject,
                        'Status' => change_mod.status.to_s, 'Priority' => change_mod.priority.to_s, 'Description' => change_mod.description , 'Created Time' => change_mod.created_at.to_s,
              'msf_multiselect' => field_choices_values}, model_field: {'change_id' => 'Change Id', 'requester_email' => 'Requester',
                                                                        'subject' => 'Subject', 'status' => 'Status', 'priority' => 'Priority', 'description' => 'Description', 'created_at' => 'Created Time'},
              custom_field: {multiselect.name => 'msf_multiselect'}, type_of_import: 'change', attachment_limit: nil}
      Import::Csv::ImportHandler.new(args)
      @admin_agent.destroy
      change_field = @account.itil_changes.find_by(subject: change_subject)
      change_ms_values = change_field.multi_select_values.multi_dropdown_data
      expect(change_ms_values[multiselect.column_name]).to match_array(field_choices_ids)
      expect(@account.itil_changes.count).to be_eql(change_count + 1)
    end

    it 'should import change lookup fields to imports' do
      change_mod = create_change
      test_user = Account.current.users.last
      lf_field = create_change_lookup_field
      create_pcr_field_mapping(@account.id, {workspace_id: Workspace.current.display_id, type: Itil::ChangeField})
      Workspace.current.change_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ChangeField', workspace_id: Workspace.current.display_id)
      change_count = @account.itil_changes.count
      change_subject = Faker::Lorem.sentence
      args = {csv_row: {'Change Id' => change_mod.display_id.to_s, 'Requester' => change_mod.requester.email, 'Subject' => change_subject,
                        'Status' => change_mod.status.to_s, 'Priority' => change_mod.priority.to_s, 'Description' => change_mod.description , 'Created Time' => change_mod.created_at.to_s,
              'lf_field' => test_user.name }, model_field: {'change_id' => 'Change Id', 'requester_email' => 'Requester',
                                                                        'subject' => 'Subject', 'status' => 'Status', 'priority' => 'Priority', 'description' => 'Description', 'created_at' => 'Created Time'},
              custom_field: {lf_field.name => 'lf_field'}, type_of_import: 'change', attachment_limit: nil}
      Import::Csv::ImportHandler.new(args)
      @admin_agent.destroy
      change = @account.itil_changes.find_by(subject: change_subject)
      expect(change.additional_data.safe_send(lf_field.prefered_ff_col)).to be_eql(test_user.id)
      expect(@account.itil_changes.count).to be_eql(change_count + 1)
    end

    it 'should import change multi lookup fields to imports' do
      change_mod = create_change
      test_user1 = Account.current.users.last
      test_user2 = Account.current.users.first
      field_values = [test_user1.name, test_user2.name]
      mlf_field = create_change_multi_lookup_field
      change_count = @account.itil_changes.count
      change_subject = Faker::Lorem.sentence
      args = {csv_row: {'Change Id' => change_mod.display_id.to_s, 'Requester' => change_mod.requester.email, 'Subject' => change_subject,
                        'Status' => change_mod.status.to_s, 'Priority' => change_mod.priority.to_s, 'Description' => change_mod.description , 'Created Time' => change_mod.created_at.to_s,
              'mlf_field' => field_values }, model_field: {'change_id' => 'Change Id', 'requester_email' => 'Requester',
                                                                        'subject' => 'Subject', 'status' => 'Status', 'priority' => 'Priority', 'description' => 'Description', 'created_at' => 'Created Time'},
              custom_field: {mlf_field.name => 'mlf_field'}, type_of_import: 'change', attachment_limit: nil}
      Import::Csv::ImportHandler.new(args)
      @admin_agent.destroy
      change = @account.itil_changes.find_by(subject: change_subject)
      change_ms_values = change.multi_select_values.multi_dropdown_data
      expect(change_ms_values[mlf_field.prefered_ff_col]).to match_array([test_user1.id, test_user2.id])
      expect(@account.itil_changes.count).to be_eql(change_count + 1)
    end

    it 'should import ticket multiselect fields to imports' do
      ticket_mod = create_ticket
      multiselect = create_multiselect_dropdown_field
      field_choices_values = multiselect.picklist_values.pluck(:value)
      field_choices_ids =  multiselect.picklist_values.pluck(:display_id)
      ticket_count = @account.tickets.count
      ticket_subject = Faker::Lorem.sentence
      args = {csv_row: {'Ticket Id' => ticket_mod.id.to_s, 'Requester' => ticket_mod.requester.email, 'Subject' => ticket_subject,
                        'Status' => ticket_mod.status.to_s, 'Priority' => ticket_mod.priority.to_s, 'Description' => ticket_mod.description , 'Created Time' => ticket_mod.created_at.to_s,
              'msf_multiselect' => field_choices_values}, model_field: {'ticket_id' => 'Ticket Id', 'requester_email' => 'Requester',
                                                                        'subject' => 'Subject', 'status' => 'Status', 'priority' => 'Priority', 'description' => 'Description', 'created_at' => 'Created Time'},
              custom_field: {multiselect.name => 'msf_multiselect'}, type_of_import: 'ticket', attachment_limit: nil}
      Import::Csv::ImportHandler.new(args)
      @admin_agent.destroy
      ticket_field = @account.tickets.find_by(subject: ticket_subject)
      ticket_ms_values = ticket_field.multi_select_values.multi_dropdown_data
      expect(ticket_ms_values[multiselect.prefered_ff_col]).to match_array(field_choices_ids)
      expect(@account.tickets.count).to be_eql(ticket_count + 1)
    end

    it 'should import ticket with tags' do
      ticket_mod = create_ticket
      ticket_count = @account.tickets.count
      ticket_subject = Faker::Lorem.sentence
      args = {csv_row: {'Ticket Id' => ticket_mod.id.to_s, 'Requester' => ticket_mod.requester.email, 'Subject' => ticket_subject,
                        'Status' => ticket_mod.status.to_s, 'Priority' => ticket_mod.priority.to_s, 'Description' => ticket_mod.description , 'Created Time' => ticket_mod.created_at.to_s, 'Tags' => 'csvimport-tag1,csvimport-tag2'},
                         model_field: {'ticket_id' => 'Ticket Id', 'requester_email' => 'Requester',
                                                                        'subject' => 'Subject', 'status' => 'Status', 'priority' => 'Priority', 'description' => 'Description', 'created_at' => 'Created Time', 'tags' => 'Tags'},
                         type_of_import: 'ticket', attachment_limit: nil}
      Import::Csv::ImportHandler.new(args)
      tag_ids = @account.tags.where(name: %w(csvimport-tag1 csvimport-tag2)).map { |tag| tag.id.to_s }

      expect(BaseRedis::SpamWatcher.smembers(Redis::RedisKeys.key(:import_ticket_tags, @account.id))).to eql(tag_ids)
      expect(@account.tickets.count).to be_eql(ticket_count + 1)
    ensure
      BaseRedis.del(Redis::RedisKeys.key(:import_ticket_tags, @account.id))
    end

    it 'should import ticket lookup fields to imports' do
      ticket_mod = create_ticket
      test_user = Account.current.users.last
      lf_field = create_ticket_lookup_field
      create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      Workspace.current.ticket_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
      Workspace.current.clear_ticket_fields_from_cache
      ticket_count = @account.tickets.count
      ticket_subject = Faker::Lorem.sentence
      args = {csv_row: {'Ticket Id' => ticket_mod.id.to_s, 'Requester' => ticket_mod.requester.email, 'Subject' => ticket_subject,
                        'Status' => ticket_mod.status.to_s, 'Priority' => ticket_mod.priority.to_s, 'Description' => ticket_mod.description , 'Created Time' => ticket_mod.created_at.to_s,
              'lf_field' => test_user.name, 'attachments_url' => 'https://test8765567ah2478.freshpo.com/helpdesk/attachments/5321995,  https://test 8765567ah2478.freshpo.com/helpdesk/attachments/5321996' }, model_field: {'ticket_id' => 'Ticket Id', 'requester_email' => 'Requester',
                                                         'subject' => 'Subject', 'status' => 'Status', 'priority' => 'Priority', 'description' => 'Description', 'created_at' => 'Created Time', attachments_url: 'attachments_url'},
              custom_field: {lf_field.name => 'lf_field'}, type_of_import: 'ticket', attachment_limit: nil}
      Import::Csv::ImportHandler.new(args)
      @admin_agent.destroy
      ticket = @account.tickets.find_by(subject: ticket_subject)
      expect(ticket.ticket_additional_data.safe_send(lf_field.prefered_ff_col)).to be_eql(test_user.id)
      expect(@account.tickets.count).to be_eql(ticket_count + 1)
    end

    it 'should import ticket multi lookup fields to imports' do
      ticket_mod = create_ticket
      test_user1 = Account.current.users.last
      test_user2 = Account.current.users.first
      field_values = [test_user1.name, test_user2.name]
      mlf_field = create_multi_lookup_field
      ticket_count = @account.tickets.count
      ticket_subject = Faker::Lorem.sentence
      args = {csv_row: {'Ticket Id' => ticket_mod.id.to_s, 'Requester' => ticket_mod.requester.email, 'Subject' => ticket_subject,
                        'Status' => ticket_mod.status.to_s, 'Priority' => ticket_mod.priority.to_s, 'Description' => ticket_mod.description , 'Created Time' => ticket_mod.created_at.to_s,
              'mlf_field' => field_values}, model_field: {'ticket_id' => 'Ticket Id', 'requester_email' => 'Requester',
                                                         'subject' => 'Subject', 'status' => 'Status', 'priority' => 'Priority', 'description' => 'Description', 'created_at' => 'Created Time'},
              custom_field: {mlf_field.name => 'mlf_field'}, type_of_import: 'ticket', attachment_limit: nil}
      Import::Csv::ImportHandler.new(args)
      @admin_agent.destroy
      ticket = @account.tickets.find_by(subject: ticket_subject)
      ticket_ms_values = ticket.multi_select_values.multi_dropdown_data
      expect(ticket_ms_values[mlf_field.prefered_ff_col]).to match_array([test_user1.id, test_user2.id])
      expect(@account.tickets.count).to be_eql(ticket_count + 1)
    end
  end

  it 'should update problem from csv import', :sidekiq_testing_disable do
    problem = create_problem
    subject = Faker::Lorem.sentence
    args = {csv_row: {'Problem Id' => problem.id.to_s, 'Requester' => problem.requester.email, 'Subject' => subject,
                      'Status' => problem.status.to_s, 'Priority' => problem.priority.to_s, 'Description' => problem.description , 'Created Time' => problem.created_at.to_s, },
            model_field: {'problem_id' => 'Problem Id', 'requester_email' => 'Requester', 'subject' => 'Subject', 'status' => 'Status', 'priority' => 'Priority', 'description' => 'Description', 'created_at' => 'Created Time'},
            custom_field: {}, type_of_import: 'problem', attachment_limit: nil}
    Import::Csv::ImportHandler.new(args)
    @admin_agent.destroy
    expect(@account.problems.find_by(id: problem.id).subject).eql?(subject)
  end

  it 'should update release from csv import', :sidekiq_testing_disable do
    release = create_release
    subject = Faker::Lorem.sentence
    args = {csv_row: {'Release Id' => release.id.to_s, 'Requester' => release.requester.email, 'Subject' => subject,
                      'Status' => release.status.to_s, 'Priority' => release.priority.to_s, 'Description' => release.description , 'Created Time' => release.created_at.to_s, },
            model_field: {'release_id' => 'Release Id', 'requester_email' => 'Requester', 'subject' => 'Subject', 'status' => 'Status', 'priority' => 'Priority', 'description' => 'Description', 'created_at' => 'Created Time'},
            custom_field: {}, type_of_import: 'release', attachment_limit: nil}
    Import::Csv::ImportHandler.new(args)
    @admin_agent.destroy
    expect(@account.releases.find_by(id: release.id).subject).eql?(subject)
  end
end
