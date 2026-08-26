# frozen_string_literal: true

require 'spec_helper'

describe Admin::SupervisorWorker do
  include Ticket::TicketFieldsSpecHelper
  include TicketHelper
  include GroupHelper
  include AutomationsHelper
  include WorkspaceHelper
  include UsersHelper
  include DepartmentsTestHelper
  include ContactFieldsHelper
  include FormFieldTestHelper

  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
  end

  it { is_expected.to be_retryable 0 }

  it { is_expected.to be_processed_in :supervisor }

  shared_examples 'supervisor workflow execution' do
    before_all do
      @account = Account.fetch_by_id(@account.id).make_current
      Workspace.primary_workspace.make_current
      @account.supervisor_rules.delete_all
      @account.tags.delete_all
      @account.ticket_statuses.where(is_default: false).destroy_all
      create_ticket_custom_status
      @custom_status = @account.ticket_statuses.where(is_default: false).first
      @account.ticket_fields.all_custom_fields.destroy_all
      @ticket_single_lookup = create_ticket_lookup_field({workspace_id: Workspace.primary_workspace_display_id})
      @ticket_multi_lookup = create_multi_lookup_field
      @user_id = @account.agents.sample.user_id
    end

    before(:each) do
      Admin::SupervisorWorker.clear
      @account.tags.delete_all
      @test_supervisor_rule = nil
      @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
      @test_ticket.save
      tickets = @account.tickets.where(id: @test_ticket.id)
      allow_any_instance_of(Account).to receive(:tickets).and_return(tickets)
    end

    it 'should check fields are fetched based on workspace' do
      allow_any_instance_of(Va::SupervisorArcadeCondition).to(receive(:global_field?)).and_return(false)
      g_workspace = @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      it_workspace = @account.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      checkbox_name = Faker::Lorem.characters(number: 10)
      g_custom_checkbox_field = create_custom_field_ticket(random_ticket_field_label(10), :checkbox, { required: true, workspace_id: g_workspace.display_id, new_custom_field: true })
      g_custom_checkbox_field1 = create_custom_field_ticket(checkbox_name, :checkbox, { required: true, workspace_id: g_workspace.display_id, new_custom_field: true  })
      it_workspace.make_current
      it_custom_checkbox_field = create_custom_field_ticket(checkbox_name, :checkbox, { required: true, workspace_id: it_workspace.display_id, new_custom_field: true })
      create_ticket_field_mapping(@account.id, { workspace_id: g_workspace  .display_id })
      create_ticket_field_mapping(@account.id, { workspace_id: it_workspace.display_id })
      filter_data = [{ name: it_custom_checkbox_field.name, field_type: it_custom_checkbox_field.field_type , operator: "not_selected"}]
      test_supervisor_rule = create_custom_supervisor_rule({name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}, filter_data, workspace_id: it_workspace.display_id)
      condition = test_supervisor_rule.filter_query
      flexifield_name = condition[0].split[1].split(".")[1]
      expect(it_workspace.flexifield_def_entries.find_by(flexifield_name: flexifield_name).present?).to(be_eql(true))
      g_custom_checkbox_field&.destroy
      g_custom_checkbox_field1&.destroy
      it_custom_checkbox_field&.destroy
      test_supervisor_rule&.destroy
    end

    it 'should enqueue supervisor worker' do
      @test_supervisor_rule = create_custom_supervisor_rule({name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}, [{name: "ticket_type", operator: "is", value: "incident"}])
      Admin::SupervisorScheduler.perform_async({})
      expect(Admin::SupervisorScheduler.jobs.size).to be_eql(1)
      Admin::SupervisorScheduler.clear
      expect(Admin::SupervisorScheduler.jobs.size).to be_eql(0)
      Admin::SupervisorWorker.perform_async({})
      expect(Admin::SupervisorWorker.jobs.size).to be_eql(1)
      Admin::SupervisorWorker.clear
      expect(Admin::SupervisorWorker.jobs.size).to be_eql(0)
    end

    it 'should change priority when status is not resolved' do
      @test_supervisor_rule = create_custom_supervisor_rule({name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}, [{name: "status", operator: "is_not", value: ::Ticket::TicketField::TicketStatus::RESOLVED}])
      @test_supervisor_rule1 = create_custom_supervisor_rule({name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}, [])
      @account.supervisor_rules.reload
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
      expect(@test_ticket.reload.priority).to be_eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
      @test_supervisor_rule1&.destroy
    end

    it 'should add tag when incident is in open status' do
      @test_supervisor_rule = create_custom_supervisor_rule({name: "add_tag", value: "opentickets"}, [{name: "status", operator: "is", value: ::Ticket::TicketField::TicketStatus::OPEN}])
      @account.supervisor_rules.reload
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
      expect(@test_ticket.reload.tags.first.name).to be_eql("opentickets")
    end

    it 'should not add tag when incident is in open status' do
      @test_supervisor_rule = create_custom_supervisor_rule({name: "add_tag", value: "opentickets"}, [{name: "status", operator: "is", value: ::Ticket::TicketField::TicketStatus::CLOSED}])
      @account.supervisor_rules.reload
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
      expect(@test_ticket.reload.tags.count).to be_eql(0)
    end

    it 'should change priority and test supervisor negation condition' do
      allow_any_instance_of(Admin::SupervisorWorker).to receive(:supervisor_negation_enabled?).and_return(true)
      @test_supervisor_rule = create_custom_supervisor_rule({name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}, [{name: "status", operator: "is_not", value: ::Ticket::TicketField::TicketStatus::RESOLVED}])
      @account.supervisor_rules.reload
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
      expect(@test_ticket.reload.priority).to be_eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
    end

    it 'should change priority when text field is updated' do
      @account.clear_ticket_fields_from_cache
      text_field = create_custom_text_field(field_type: 'text', old_limit: false)
      @account.clear_all_ticket_custom_fields
      @test_ticket.update("#{text_field.name}": 'test_supervisor')
      @test_ticket.save
      @test_supervisor_rule = create_custom_supervisor_rule({ name: 'priority', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high] }, [{ name: "#{text_field.name}", operator: 'is', value: 'test_supervisor' }])
      @account.supervisor_rules.reload
      Admin::SupervisorWorker.new.perform({ account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id })
      expect(@test_ticket.reload.priority).to be_eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
    end

    it 'should set value for text field when priority is updated - supervisor negation condition enabled' do
      allow_any_instance_of(Admin::SupervisorWorker).to receive(:supervisor_negation_enabled?).and_return(true)
      @account.clear_ticket_fields_from_cache
      text_field = create_custom_text_field(field_type: 'text', old_limit: false)
      @account.clear_all_ticket_custom_fields
      @test_ticket.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]
      @test_ticket.save
      @test_supervisor_rule = create_custom_supervisor_rule({ name: "#{text_field.name}", value: 'test_supervisor' }, [{ name: 'priority', operator: 'is', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high] }])
      @account.supervisor_rules.reload
      Admin::SupervisorWorker.new.perform({ account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id })
      expect(@test_ticket.reload.get_ff_value(text_field.name)).to eql('test_supervisor')
    end

    it 'should process tag_uses_count after tag addition to tickets' do
      tag = @account.tags.new(name: 'supervisor_tag_uses_count_verification')
      tag.save!
      expect(tag.tag_uses_count).to be_nil
      test_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]})
      test_ticket.save
      create_custom_supervisor_rule({name: 'add_tag', value: 'supervisor_tag_uses_count_verification'}, [{name: 'priority', operator: 'is', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]}])
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
      end
      expect(tag.reload.tag_uses_count).to be(tag.tag_uses.count)
    end

    it 'should not add tag when incident created time not less_than 4hr in bhrs' do
      @test_supervisor_rule = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_neg"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 2)
      @account.supervisor_rules.reload
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
      if @test_ticket.created_at.to_fs(:db) > 4.business_hours.ago.to_fs(:db)
        expect(@test_ticket.reload.tags.first.name).to be_eql("supervisor_less_than_neg")
      else
        expect(@test_ticket.reload.tags).to be_empty
      end
    end

    it 'should add tag when incident created time less_than 4hr in bhrs' do
      @test_supervisor_rule = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 2)
      @test_ticket.created_at = 6.business_hours.ago.to_fs(:db)
      @test_ticket.save
      @account.supervisor_rules.reload
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
      if @test_ticket.created_at.to_fs(:db) > 4.business_hours.ago.to_fs(:db)
        expect(@test_ticket.reload.tags.first.name).to be_eql("supervisor_less_than_positive")
      else
        expect(@test_ticket.reload.tags).to be_empty
      end
    end

    it 'should add tag when incident created time is greater than 5hr in bhrs' do
      @test_supervisor_rule = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_greater_than"}, [{name: "created_at", operator: "greater_than", value: 5}], _based_on = 2)
      @test_ticket.created_at = 6.business_hours.ago.to_fs(:db)
      @test_ticket.save
      @account.supervisor_rules.reload
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
      if @test_ticket.created_at.to_fs(:db) < 5.business_hours.ago.to_fs(:db)
        expect(@test_ticket.reload.tags.first.name).to be_eql("supervisor_greater_than")
      else
        expect(@test_ticket.reload.tags).to be_empty
      end
    end

    it 'should not add tag when incident doesnt have pending since time' do
      @test_supervisor_rule = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_pending_since_error_case"}, [{name: "pending_since", operator: "greater_than", value: 5}], _based_on = 2)
      @account.supervisor_rules.reload
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
      expect(@test_ticket.reload.tags).to be_empty
    end

    it 'should go to rescue block is any exception' do
      @test_supervisor_rule = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_pending_since_error_case"}, [{name: "pending_since", operator: "is_not", value: 5}], _based_on = 2)
      @account.supervisor_rules.reload
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
      expect(@test_ticket.reload.tags).to be_empty
    end

    it 'should add tag when incident created time is 1hr in bhrs' do
      @test_supervisor_rule = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_in_bhrs"}, [{name: "created_at", operator: "is", value: 1}], _based_on = 2)
      @account.supervisor_rules.reload
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
      if @test_ticket.created_at.to_fs(:db) == 1.business_hours.ago.to_fs(:db)
        expect(@test_ticket.reload.tags.first.name).to be_eql("supervisor_in_bhrs")
      else
        expect(@test_ticket.reload.tags).to be_empty
      end
    end

    it 'should not add tag when incident created time is_not 1hr in bhrs' do
      @test_supervisor_rule = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_in_bhrs"}, [{name: "created_at", operator: "is_not", value: 1}], _based_on = 2)
      @account.supervisor_rules.reload
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
      expect(@test_ticket.reload.tags).to be_empty
    end

    it 'should add tag when supervisor rule without time filters and based on is bhrs' do
      @test_supervisor_rule = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_bhrs_non_time_filter"}, [{name: "status", operator: "is", value: ::Ticket::TicketField::TicketStatus::OPEN}], _based_on = 2)
      @account.supervisor_rules.reload
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
      expect(@test_ticket.reload.tags.first.name).to be_eql("supervisor_bhrs_non_time_filter")
    end

    it 'should add tag when supervisor rule match_type is any' do
      @test_supervisor_rule = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_non_time_filter_bhrs"}, [{name: "status", operator: "is", value: ::Ticket::TicketField::TicketStatus::OPEN}], _based_on = 1, _match_type = "any")
      @account.supervisor_rules.reload
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
      expect(@test_ticket.reload.tags.first.name).to be_eql("supervisor_non_time_filter_bhrs")
    end

    it 'should add_tag when supervisor matched with hours since custom statuses in calendar hrs' do
      @test_supervisor_rule = create_custom_supervisor_rule({ name: 'add_tag', value: 'sup_custom_status1'}, [{name: "hours_since_custom_status", operator: "greater_than", status_id: @custom_status.status_id, value: 1}], _based_on = 1, _match_type = "any")
      @test_ticket.update(status: @custom_status.status_id)
      @test_ticket.ticket_states.update(status_updated_at: Time.zone.now.utc - 3.hours)
      @account.supervisor_rules.reload
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
      expect(@test_ticket.reload.tags.first.name).to be_eql("sup_custom_status1")
    end

    it 'should not add_tag if different custom statuses is added in ALL match type in calendar hrs' do
      custom_status = @account.ticket_statuses.where(is_default: false).last
      @test_supervisor_rule = create_custom_supervisor_rule({ name: 'add_tag', value: 'sup_custom_diff_status_all'}, [{name: "hours_since_custom_status", operator: "greater_than", status_id: @custom_status.status_id, value: 1}, {name: "hours_since_custom_status", operator: "is", status_id: custom_status.status_id, value: 1}], _based_on = 1)
      @test_ticket.update(status: @custom_status.status_id)
      @test_ticket.ticket_states.update(status_updated_at: Time.zone.now.utc - 3.hours)
      @account.supervisor_rules.reload
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
      expect(@test_ticket.reload.tags).to be_empty
    end

    it 'should add_tag if different custom statuses is added in ANY match type in calendar hrs' do
      custom_status = @account.ticket_statuses.where(is_default: false).last
      @test_supervisor_rule = create_custom_supervisor_rule({ name: 'add_tag', value: 'sup_custom_diff_status_any'}, [{name: "hours_since_custom_status", operator: "greater_than", status_id: @custom_status.status_id, value: 1}, {name: "hours_since_custom_status", operator: "is", status_id: custom_status.status_id, value: 1}], _based_on = 1, _match_type = "any")
      @test_ticket.update(status: @custom_status.status_id)
      @test_ticket.ticket_states.update(status_updated_at: Time.zone.now.utc - 3.hours)
      @account.supervisor_rules.reload
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
      expect(@test_ticket.reload.tags.first.name).to be_eql("sup_custom_diff_status_any")
    end

    it 'should add_tag when supervisor matched with hours since custom statuses in business hrs' do
      @test_supervisor_rule = create_custom_supervisor_rule({ name: 'add_tag', value: 'sup_custom_status1_bhrs'}, [{name: "hours_since_custom_status", operator: "greater_than", status_id: @custom_status.status_id, value: 1}], _based_on = 2)
      @test_ticket.update(status: @custom_status.status_id)
      @test_ticket.ticket_states.update(status_updated_at: Time.zone.now.utc - 3.hours)
      @account.supervisor_rules.reload
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
      if @test_ticket.status_updated_at.to_fs(:db) < 1.business_hours.ago.to_fs(:db)
        expect(@test_ticket.reload.tags.first.name).to be_eql("sup_custom_status1_bhrs")
      else
        expect(@test_ticket.reload.tags).to be_empty
      end
    end

    it 'should not add_tag if different custom statuses is added in ALL match type in business hrs' do
      custom_status = @account.ticket_statuses.where(is_default: false).last
      @test_supervisor_rule = create_custom_supervisor_rule({ name: 'add_tag', value: 'sup_custom_diff_status_all_bhrs'}, [{name: "hours_since_custom_status", operator: "greater_than", status_id: @custom_status.status_id, value: 1}, {name: "hours_since_custom_status", operator: "is", status_id: custom_status.status_id, value: 1}])
      @test_ticket.update(status: @custom_status.status_id)
      @test_ticket.ticket_states.update(status_updated_at: Time.zone.now.utc - 3.hours)
      @account.supervisor_rules.reload
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
      expect(@test_ticket.reload.tags).to be_empty
    end

    it 'should update ticket status if custom lookup condition is matched - success' do
      create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      Workspace.current.ticket_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
      Workspace.current.clear_ticket_fields_from_cache
      status_id = @account.ticket_status_values_from_cache.sample.status_id
      @test_supervisor_rule = create_custom_supervisor_rule({name: 'status', value: status_id}, [{ name: @ticket_single_lookup.prefered_ff_col, field_type: @ticket_single_lookup.field_type, getter: 'lookup_fields', operator: 'includes_any', value: [@user_id.to_s] }])
      @account.supervisor_rules.reload
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
      expect(@test_ticket.reload.status).to be_eql(status_id)
    end

    it 'should update ticket status if custom lookup condition is matched - failure' do
      status_id = @account.ticket_status_values_from_cache.sample.status_id
      @test_supervisor_rule = create_custom_supervisor_rule({name: 'status', value: status_id}, [{ name: @ticket_single_lookup.prefered_ff_col, field_type: @ticket_single_lookup.field_type, getter: 'lookup_fields', operator: 'does_not_include', value: [@user_id.to_s]}, {name: @ticket_single_lookup.prefered_ff_col, field_type: @ticket_single_lookup.field_type, getter: 'lookup_fields', operator: 'is_empty'}, {name: @ticket_single_lookup.prefered_ff_col, field_type: @ticket_single_lookup.field_type, getter: 'lookup_fields', operator: 'is_not_empty'} ])
      @account.supervisor_rules.reload
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
    end

    it 'should execute supervisor rule if department and multi lookup configured in single rule' do
      status_id = @account.ticket_status_values_from_cache.sample.status_id
      @test_supervisor_rule = create_custom_supervisor_rule({name: 'status', value: status_id}, [{ name: @ticket_multi_lookup.prefered_ff_col, field_type: @ticket_multi_lookup.field_type, getter: 'multi_select_fields', operator: 'does_not_include', value: [@user_id.to_s]}, { name: 'department_name', operator: 'does_not_contain', value: 'HR'}  ])
      @account.supervisor_rules.reload
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
      expect(@test_ticket.reload.status).to be_eql(status_id)
    end

    describe 'ESM scenarios' do

      before_all do
        @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
        @primary_ws = Workspace.primary_workspace
      end

      it 'should get global field for filter query' do
        global_field = create_global_number_field
        allow_any_instance_of(Workspace).to receive(:memoized_all_ticket_fields_by_name).and_return({global_field.name => global_field})
        test_supervisor_rule = create_custom_supervisor_rule({name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}, [{name: global_field.name, operator: "is", value: '2', field_type: 'custom_number'}])
        filter_array = test_supervisor_rule.filter_data&.reject { |hsh| hsh[:based_on] }
        condition = Va::SupervisorArcadeCondition.new(filter_array.first.symbolize_keys, :ticket)
        column = condition.db_column
        expect(column).to eq("helpdesk_ticket_additional_data.#{global_field.prefered_ff_col}")
      end

      it 'should not get global field for filter query' do
        global_field = create_global_number_field
        allow_any_instance_of(Workspace).to receive(:memoized_all_ticket_fields_by_name).and_return({})
        test_supervisor_rule = create_custom_supervisor_rule({name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}, [{name: global_field.name, operator: "is", value: '2', field_type: 'custom_number'}])
        filter_array = test_supervisor_rule.filter_data&.reject { |hsh| hsh[:based_on] }
        condition = Va::SupervisorArcadeCondition.new(filter_array.first.symbolize_keys, :ticket)
        column = condition.ticket_global_field_column(global_field.name)
        expect(column).to be_nil
      end

      it 'should not get global field for filter query2' do
        global_field = create_global_number_field
        allow_any_instance_of(Workspace).to receive(:memoized_all_ticket_fields_by_name).and_return({})
        test_supervisor_rule = create_custom_supervisor_rule({name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}, [{name: global_field.name, operator: "is", value: '2', field_type: 'custom_number'}])
        filter_array = test_supervisor_rule.filter_data&.reject { |hsh| hsh[:based_on] }
        condition = Va::SupervisorArcadeCondition.new(filter_array.first.symbolize_keys, :ticket)
        column = condition.global_field?(global_field.name)
        expect(column).to be_nil
      end

      it 'should get global nested field for filter query' do
        filter_condition = {name: 'deeeep_1_1', field_type: 'nested_field', operator: 'is', value: 'category 1', rule_type: 'nested_rule', nested_rules: [{ name: 'deeeep_2_1', value: 'subcategory 1'}]}
        condition = Va::SupervisorArcadeCondition.new(filter_condition.symbolize_keys, :ticket)
        test_instance = Va::Handlers::NestedField.new(condition, filter_condition)
        allow(condition).to receive(:global_field?).and_return('true')
        allow(condition).to receive(:ticket_global_field_column).and_return('gf_string_01')
        result = test_instance.safe_send(:construct_query, 'is', 'deeeep_1_1', 'category 1')
        expect(result).to eq('helpdesk_ticket_additional_data.gf_string_01 is category 1')
      end
      it 'should reser workspace current' do
        @primary_ws.make_current
        Middleware::Sidekiq::Server::BeforePerform.new().safe_send(:clear_thread_local_data)
        @account.make_current

        expect(Workspace.current).to be_nil
      end
    end

    context 'Ticket created at' do
      it 'Should Log for business_hours when bhrs is not nil' do
        filter_condition = {name: 'deeeep_1_1', field_type: 'nested_field', operator: 'is', value: 'category 1', rule_type: 'nested_rule', nested_rules: [{ name: 'deeeep_2_1', value: 'subcategory 1'}]}
        condition = Va::SupervisorArcadeCondition.new(filter_condition.symbolize_keys, :ticket)
        test_instance = Va::Handlers::DateTime.new(condition, filter_condition)
        business_hours = FactoryBot.build(:business_calendars, name: "Grp business_calendar", description: Faker::Lorem.sentence(word_count: 2), account_id: @account.id)
        business_hours.save(validate: false)
        allow(test_instance).to receive(:fetch_business_hours).and_return(business_hours)
        allow(Rails.logger).to receive(:info).at_least(:once)
        test_instance.safe_send(:business_hours, Time.zone.now)
      ensure
        business_hours&.destroy
      end

      it 'Should Log for business_hours when bhrs is nil' do
        filter_condition = {name: 'deeeep_1_1', field_type: 'nested_field', operator: 'is', value: 'category 1', rule_type: 'nested_rule', nested_rules: [{ name: 'deeeep_2_1', value: 'subcategory 1'}]}
        condition = Va::SupervisorArcadeCondition.new(filter_condition.symbolize_keys, :ticket)
        test_instance = Va::Handlers::DateTime.new(condition, filter_condition)
        allow(test_instance).to receive(:fetch_business_hours).and_return(nil)
        allow(Rails.logger).to receive(:info).at_least(:once)
        test_instance.safe_send(:business_hours, Time.zone.now)
      end

      it 'Should Log for non business_hours when bhrs is not nil' do
        filter_condition = {name: 'deeeep_1_1', field_type: 'nested_field', operator: 'is', value: 'category 1', rule_type: 'nested_rule', nested_rules: [{ name: 'deeeep_2_1', value: 'subcategory 1'}]}
        condition = Va::SupervisorArcadeCondition.new(filter_condition.symbolize_keys, :ticket)
        test_instance = Va::Handlers::DateTime.new(condition, filter_condition)
        business_hours = FactoryBot.build(:business_calendars, name: "Grp business_calendar", description: Faker::Lorem.sentence(word_count: 2), account_id: @account.id)
        business_hours.save(validate: false)
        allow(test_instance).to receive(:fetch_business_hours).and_return(business_hours)
        allow(Rails.logger).to receive(:info).at_least(:once)
        test_instance.safe_send(:non_business_hours, Time.zone.now)
        business_hours&.destroy
      end

      it 'Should Log for non business_hours when bhrs is nil' do
        filter_condition = {name: 'deeeep_1_1', field_type: 'nested_field', operator: 'is', value: 'category 1', rule_type: 'nested_rule', nested_rules: [{ name: 'deeeep_2_1', value: 'subcategory 1'}]}
        condition = Va::SupervisorArcadeCondition.new(filter_condition.symbolize_keys, :ticket)
        test_instance = Va::Handlers::DateTime.new(condition, filter_condition)
        allow(test_instance).to receive(:fetch_business_hours).and_return(nil)
        allow(Rails.logger).to receive(:info).at_least(:once)
        test_instance.safe_send(:non_business_hours, Time.zone.now)
      end

      it 'Should Log for holiday when bhrs is not nil' do
        filter_condition = {name: 'deeeep_1_1', field_type: 'nested_field', operator: 'is', value: 'category 1', rule_type: 'nested_rule', nested_rules: [{ name: 'deeeep_2_1', value: 'subcategory 1'}]}
        condition = Va::SupervisorArcadeCondition.new(filter_condition.symbolize_keys, :ticket)
        test_instance = Va::Handlers::DateTime.new(condition, filter_condition)
        business_hours = FactoryBot.build(:business_calendars, name: "Grp business_calendar", description: Faker::Lorem.sentence(word_count: 2), account_id: @account.id)
        business_hours.save(validate: false)
        allow(test_instance).to receive(:fetch_business_hours).and_return(business_hours)
        allow(Rails.logger).to receive(:info).at_least(:once)
        test_instance.safe_send(:holidays, Time.zone.now)
      ensure
        business_hours&.destroy
      end

      it 'Should Log for holiday when bhrs is nil' do
        filter_condition = {name: 'deeeep_1_1', field_type: 'nested_field', operator: 'is', value: 'category 1', rule_type: 'nested_rule', nested_rules: [{ name: 'deeeep_2_1', value: 'subcategory 1'}]}
        condition = Va::SupervisorArcadeCondition.new(filter_condition.symbolize_keys, :ticket)
        test_instance = Va::Handlers::DateTime.new(condition, filter_condition)
        allow(test_instance).to receive(:fetch_business_hours).and_return(nil)
        allow(Rails.logger).to receive(:info).at_least(:once)
        test_instance.safe_send(:holidays, Time.zone.now)
      end
    end

    it 'Should return default business_hours if rule hash business_hours_id is nil' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      filter_condition = {name: 'deeeep_1_1', field_type: 'nested_field', operator: 'is', value: 'category 1', rule_type: 'nested_rule', nested_rules: [{ name: 'deeeep_2_1', value: 'subcategory 1'}]}
      condition = Va::SupervisorArcadeCondition.new(filter_condition.symbolize_keys, :ticket)
      test_instance = Va::Handlers::DateTime.new(condition, filter_condition)
      bhrs = test_instance.safe_send(:fetch_business_hours)
      expect(bhrs.is_default?).to be_eql(true)
    end

    it 'Should return applied business_hours' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      business_hours = FactoryBot.build(:business_calendars, name: "Grp business_calendar", description: Faker::Lorem.sentence(word_count: 2), account_id: @account.id)
      business_hours.save(validate: false)
      filter_condition = {name: 'deeeep_1_1', field_type: 'nested_field', operator: 'is', value: 'category 1', rule_type: 'nested_rule', nested_rules: [{ name: 'deeeep_2_1', value: 'subcategory 1'}], business_hours_id: business_hours.id}
      condition = Va::SupervisorArcadeCondition.new(filter_condition.symbolize_keys, :ticket)
      test_instance = Va::Handlers::DateTime.new(condition, filter_condition)
      bhrs = test_instance.safe_send(:fetch_business_hours)
      expect(bhrs.is_default?).to be_eql(false)
    ensure
      business_hours&.destroy
    end

    it 'Should return available Bh for associated_business_hour' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:business_hour).and_return(nil)
      Admin::SupervisorWorker.new.safe_send(:associated_business_hour, @test_ticket, nil)
    end

    it 'should change priority when status is not resolved when supervisor_negation_enabled? is true' do
      @test_supervisor_rule = create_custom_supervisor_rule({name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}, [{name: "status", operator: "is_not", value: ::Ticket::TicketField::TicketStatus::RESOLVED}])
      @test_supervisor_rule1 = create_custom_supervisor_rule({name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}, [])
      @account.supervisor_rules.reload
      allow_any_instance_of(Admin::SupervisorWorker).to receive(:supervisor_negation_enabled?).and_return(true)
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
      expect(@test_ticket.reload.priority).to be_eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
      @test_supervisor_rule1&.destroy
    end

    it 'should skip processing if conditions are empty' do
      @account.supervisor_rules.delete_all
      @test_supervisor_rule = create_custom_supervisor_rule({name: "priority"}, [])
      @account.supervisor_rules.reload
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
      expect(@test_ticket.reload.priority).to be_eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low])
      @test_supervisor_rule&.destroy
    end

    context 'should send proper metric data' do
      it 'should send proper metric data when account and workspace are set' do
        test_rule = create_custom_supervisor_rule({name: "priority"}, [])
        job_id = 'test_jid'
        ticket_count = 10
        expect(FsLogger.instance(:supervisor)).to receive(:info).with("jid=#{job_id}, aid=#{Account.current.id}, wid=#{Workspace.current.id}, srid=#{test_rule.id}, tc=#{ticket_count}")
        Admin::SupervisorWorker.new.send(:send_metrics, test_rule.id, ticket_count, job_id)
        test_rule&.destroy
      end

      it 'should send proper metric data when account and and workspace are not set' do
        test_rule = create_custom_supervisor_rule({name: "priority"}, [])
        job_id = 'test_jid'
        ticket_count = 10
        allow(Account).to receive(:current).and_return(nil)
        allow(Workspace).to receive(:current).and_return(nil)
        expect(FsLogger.instance(:supervisor)).to receive(:info).with("jid=#{job_id}, aid=, wid=, srid=#{test_rule.id}, tc=#{ticket_count}")
        Admin::SupervisorWorker.new.send(:send_metrics, test_rule.id, ticket_count, job_id)
        allow(Account).to receive(:current).and_call_original
        allow(Workspace).to receive(:current).and_call_original
        test_rule&.destroy
      end
    end

    it 'perform action edge case coverage' do
      worker = Admin::SupervisorWorker.new
      rule = create_custom_supervisor_rule({name: "priority"}, [])
      allow(Sharding).to receive(:run_on_primary).and_yield
      allow(worker).to receive(:newrelic_begin_rescue).and_yield
      allow(rule).to receive(:trigger_actions)
      allow(worker).to receive(:ticket_changed?).and_return(false)
      allow(worker).to receive(:action_changes_present?).and_return(false)
      expect(@test_ticket).not_to receive(:save_ticket!)
      expect(@test_ticket).not_to receive(:just_push_to_central)
      expect(@test_ticket).not_to receive(:update_es_index)
      worker.send(:perform_action, rule, @test_ticket)
    end

    context 'ticket_changed? edge case coverage' do
      it 'ticket.multi_select_values is nil' do
        dummy_tkt = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
        worker = Admin::SupervisorWorker.new
        schema_less_ticket = double('SchemaLessTicket')
        flexifield = double('Flexifield')
        additional_data = double('AdditionalData')
        non_filterable_data = double('NonFilterableData')
        allow(dummy_tkt).to receive(:changed?).and_return(false)
        allow(dummy_tkt).to receive(:changed?).and_return(false)
        allow(dummy_tkt).to receive(:multi_select_values).and_return(nil)
        allow(dummy_tkt).to receive(:schema_less_ticket).and_return(schema_less_ticket)
        allow(schema_less_ticket).to receive(:changed?).and_return(false)
        allow(dummy_tkt).to receive(:flexifield).and_return(flexifield)
        allow(flexifield).to receive(:changed?).and_return(false)
        allow(dummy_tkt).to receive(:additional_data).and_return(additional_data)
        allow(additional_data).to receive(:changed?).and_return(false)
        allow(dummy_tkt).to receive(:non_filterable_data).and_return(non_filterable_data)
        allow(non_filterable_data).to receive(:changed?).and_return(false)
        ticket_changed = worker.send(:ticket_changed?, dummy_tkt)
        expect(ticket_changed).not_to eq true
      end

      it 'ticket.additional_data is nil' do
        dummy_tkt = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
        worker = Admin::SupervisorWorker.new
        schema_less_ticket = double('SchemaLessTicket')
        flexifield = double('Flexifield')
        multi_select_values = double('MultiSelectValues')
        non_filterable_data = double('NonFilterableData')
        allow(dummy_tkt).to receive(:changed?).and_return(false)
        allow(dummy_tkt).to receive(:changed?).and_return(false)
        allow(dummy_tkt).to receive(:multi_select_values).and_return(multi_select_values)
        allow(multi_select_values).to receive(:changed?).and_return(false)
        allow(dummy_tkt).to receive(:schema_less_ticket).and_return(schema_less_ticket)
        allow(schema_less_ticket).to receive(:changed?).and_return(false)
        allow(dummy_tkt).to receive(:flexifield).and_return(flexifield)
        allow(flexifield).to receive(:changed?).and_return(false)
        allow(dummy_tkt).to receive(:additional_data).and_return(nil)
        allow(dummy_tkt).to receive(:non_filterable_data).and_return(non_filterable_data)
        allow(non_filterable_data).to receive(:changed?).and_return(false)
        ticket_changed = worker.send(:ticket_changed?, dummy_tkt)
        expect(ticket_changed).not_to eq true
      end

      it 'ticket.non_filterable_data is nil' do
        dummy_tkt = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
        worker = Admin::SupervisorWorker.new
        schema_less_ticket = double('SchemaLessTicket')
        flexifield = double('Flexifield')
        multi_select_values = double('MultiSelectValues')
        additional_data = double('AdditionalData')
        allow(dummy_tkt).to receive(:changed?).and_return(false)
        allow(dummy_tkt).to receive(:changed?).and_return(false)
        allow(dummy_tkt).to receive(:multi_select_values).and_return(multi_select_values)
        allow(multi_select_values).to receive(:changed?).and_return(false)
        allow(dummy_tkt).to receive(:schema_less_ticket).and_return(schema_less_ticket)
        allow(schema_less_ticket).to receive(:changed?).and_return(false)
        allow(dummy_tkt).to receive(:flexifield).and_return(flexifield)
        allow(flexifield).to receive(:changed?).and_return(false)
        allow(dummy_tkt).to receive(:additional_data).and_return(additional_data)
        allow(additional_data).to receive(:changed?).and_return(false)
        allow(dummy_tkt).to receive(:non_filterable_data).and_return(nil)
        ticket_changed = worker.send(:ticket_changed?, dummy_tkt)
        expect(ticket_changed).not_to eq true
      end
    end

    it 'validate tags are not added to ticket' do
      @account.supervisor_rules.reload
      ws_id = Workspace.primary_workspace_display_id
      tags_redis_key = "SUPERVISOR_TAGS:#{@account.id}:#{ws_id}"
      BaseRedis.sadd(tags_redis_key, [1, 2])
      create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 3)
      test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
      test_ticket.save
      jid = 'test_jid'
      allow(FsLogger).to receive(:supervisor).and_raise(StandardError)
      allow_any_instance_of(RuleEngine::NestedCondition).to receive(:process_block).and_return(false)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:changed?).and_return(true)
      allow_any_instance_of(Helpdesk::SchemaLessTicket).to receive(:changed?).and_return(false)
      allow_any_instance_of(Flexifield).to receive(:changed?).and_return(false)
      allow_any_instance_of(Helpdesk::TicketMsValue).to receive(:changed?).and_return(false)
      allow_any_instance_of(Helpdesk::TicketAdditionalData).to receive(:changed?).and_return(false)
      allow_any_instance_of(Helpdesk::TicketTextFieldData).to receive(:changed?).and_return(false)
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
    rescue Sidekiq::Shutdown
      expect(test_ticket.reload.tags).to be_empty
    ensure
      test_ticket&.destroy
      BaseRedis.del(tags_redis_key)
    end

    it 'should go to rescue block is any exception' do
      @test_supervisor_rule = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_pending_since_error_case"}, [{name: "pending_since", operator: "is_not", value: 5}], _based_on = 2)
      @account.supervisor_rules.reload
      allow_any_instance_of(RuleEngine::NestedCondition).to receive(:process_block).and_raise(Exception)
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
      expect(@test_ticket.reload.tags).to be_empty
    ensure
      @test_supervisor_rule&.destroy
    end

    it 'validate ticket tags for SchemaLessTicket changes' do
      @account.supervisor_rules.reload
      ws_id = Workspace.primary_workspace_display_id
      tags_redis_key = "SUPERVISOR_TAGS:#{@account.id}:#{ws_id}"
      BaseRedis.sadd(tags_redis_key, [1, 2])
      test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 3)
      test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
      test_ticket.save
      jid = 'test_jid'
      allow_any_instance_of(RuleEngine::NestedCondition).to receive(:process_block).and_return(false)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:changed?).and_return(false)
      allow_any_instance_of(Helpdesk::SchemaLessTicket).to receive(:changed?).and_return(true)
      allow_any_instance_of(Flexifield).to receive(:changed?).and_return(false)
      allow_any_instance_of(Helpdesk::TicketMsValue).to receive(:changed?).and_return(false)
      allow_any_instance_of(Helpdesk::TicketAdditionalData).to receive(:changed?).and_return(false)
      allow_any_instance_of(Helpdesk::TicketTextFieldData).to receive(:changed?).and_return(false)
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
    rescue Sidekiq::Shutdown
      expect(test_ticket.reload.tags).to be_empty
    ensure
      test_ticket&.destroy
      test_sr&.destroy
      BaseRedis.del(tags_redis_key)
    end

    it 'validate tags when Flexifield has changes' do
      @account.supervisor_rules.reload
      ws_id = Workspace.primary_workspace_display_id
      tags_redis_key = "SUPERVISOR_TAGS:#{@account.id}:#{ws_id}"
      BaseRedis.sadd(tags_redis_key, [1, 2])
      test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 3)
      test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
      test_ticket.save
      jid = 'test_jid'
      allow_any_instance_of(RuleEngine::NestedCondition).to receive(:process_block).and_return(false)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:changed?).and_return(false)
      allow_any_instance_of(Helpdesk::SchemaLessTicket).to receive(:changed?).and_return(false)
      allow_any_instance_of(Flexifield).to receive(:changed?).and_return(true)
      allow_any_instance_of(Helpdesk::TicketMsValue).to receive(:changed?).and_return(false)
      allow_any_instance_of(Helpdesk::TicketAdditionalData).to receive(:changed?).and_return(false)
      allow_any_instance_of(Helpdesk::TicketTextFieldData).to receive(:changed?).and_return(false)
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
    rescue Sidekiq::Shutdown
      expect(test_ticket.reload.tags).to be_empty
    ensure
      test_ticket&.destroy
      test_sr&.destroy
      BaseRedis.del(tags_redis_key)
    end

    it 'validate tags when TicketMsValue has changes' do
      @account.supervisor_rules.reload
      ws_id = Workspace.primary_workspace_display_id
      tags_redis_key = "SUPERVISOR_TAGS:#{@account.id}:#{ws_id}"
      BaseRedis.sadd(tags_redis_key, [1, 2])
      test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 3)
      test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
      test_ticket.save
      jid = 'test_jid'
      allow_any_instance_of(RuleEngine::NestedCondition).to receive(:process_block).and_return(false)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:changed?).and_return(false)
      allow_any_instance_of(Helpdesk::SchemaLessTicket).to receive(:changed?).and_return(false)
      allow_any_instance_of(Flexifield).to receive(:changed?).and_return(false)
      allow_any_instance_of(Helpdesk::TicketMsValue).to receive(:changed?).and_return(true)
      allow_any_instance_of(Helpdesk::TicketAdditionalData).to receive(:changed?).and_return(false)
      allow_any_instance_of(Helpdesk::TicketTextFieldData).to receive(:changed?).and_return(false)
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
    rescue Sidekiq::Shutdown
      expect(test_ticket.reload.tags).to be_empty
    ensure
      test_ticket&.destroy
      test_sr&.destroy
      BaseRedis.del(tags_redis_key)
    end

    it 'validate tags when TicketAdditionalData has changes' do
      @account.supervisor_rules.reload
      ws_id = Workspace.primary_workspace_display_id
      tags_redis_key = "SUPERVISOR_TAGS:#{@account.id}:#{ws_id}"
      BaseRedis.sadd(tags_redis_key, [1, 2])
      test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 3)
      test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
      test_ticket.save
      jid = 'test_jid'
      allow_any_instance_of(RuleEngine::NestedCondition).to receive(:process_block).and_return(false)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:changed?).and_return(false)
      allow_any_instance_of(Helpdesk::SchemaLessTicket).to receive(:changed?).and_return(false)
      allow_any_instance_of(Flexifield).to receive(:changed?).and_return(false)
      allow_any_instance_of(Helpdesk::TicketMsValue).to receive(:changed?).and_return(false)
      allow_any_instance_of(Helpdesk::TicketAdditionalData).to receive(:changed?).and_return(true)
      allow_any_instance_of(Helpdesk::TicketTextFieldData).to receive(:changed?).and_return(false)
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
    rescue Sidekiq::Shutdown
      expect(test_ticket.reload.tags).to be_empty
    ensure
      test_ticket&.destroy
      test_sr&.destroy
      BaseRedis.del(tags_redis_key)
    end

    it 'validate tags when TicketTextFieldData has changes' do
      @account.supervisor_rules.reload
      ws_id = Workspace.primary_workspace_display_id
      tags_redis_key = "SUPERVISOR_TAGS:#{@account.id}:#{ws_id}"
      BaseRedis.sadd(tags_redis_key, [1, 2])
      test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 3)
      test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
      test_ticket.save
      jid = 'test_jid'
      allow_any_instance_of(RuleEngine::NestedCondition).to receive(:process_block).and_return(false)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:changed?).and_return(false)
      allow_any_instance_of(Helpdesk::SchemaLessTicket).to receive(:changed?).and_return(false)
      allow_any_instance_of(Flexifield).to receive(:changed?).and_return(false)
      allow_any_instance_of(Helpdesk::TicketMsValue).to receive(:changed?).and_return(false)
      allow_any_instance_of(Helpdesk::TicketAdditionalData).to receive(:changed?).and_return(false)
      allow_any_instance_of(Helpdesk::TicketTextFieldData).to receive(:changed?).and_return(true)
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
    rescue Sidekiq::Shutdown
      expect(test_ticket.reload.tags).to be_empty
    ensure
      test_ticket&.destroy
      test_sr&.destroy
      BaseRedis.del(tags_redis_key)
    end

    context 'nested field conditions' do
      before(:each) do
        @nested_field = create_nested_field_ticket({labels: %w(custom_parent custom_child custom_grandchild)})
        clear_ws_ticket_field_cache(Workspace.primary_workspace)
        create_ticket_field_mapping(@account.id, { workspace_id: Workspace.primary_workspace_display_id })
        @test_ticket = create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts])
        @test_ticket = Ams::TicketService::CustomFieldsService.new(ticket: @test_ticket, custom_fields: {
          'custom_parent_1' => 'Australia',
          'custom_child_1' => 'Queensland',
          'custom_grandchild_1' => 'Brisbane'
        }, workspace_id: Workspace.primary_workspace_display_id).call
        @test_ticket.save
        tickets = @account.tickets.where(id: @test_ticket.id)
        allow_any_instance_of(Account).to receive(:tickets).and_return(tickets)
      end

      it 'executes when Any Value is used in first level of nested field' do
        filter_data = [{
          name: 'custom_parent_1',
          field_type: 'nested_field',
          operator: "is",
          value: '--',
          rule_type: 'nested_rule',
          nested_rules: [{
            name: 'custom_child_1',
            value: '--',
          },
          {
            name: 'custom_grandchild_1',
            value: '--',
          }]
        }]
        action_data = { name: 'add_tag', value: 'nested_field_any_value' }
        @test_supervisor_rule = create_custom_supervisor_rule(action_data, filter_data, 1, 'all', Workspace.primary_workspace_display_id)
        @account.supervisor_rules.reload
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        expect(@test_ticket.reload.tags.first.name).to eq('nested_field_any_value')
      end

      it 'does not execute when None is used in first level of nested field' do
        @test_supervisor_rule = create_custom_supervisor_rule(
          { name: 'add_tag', value: 'nested_field_none' },
          [{
            name: 'custom_parent_1',
            field_type: 'nested_field',
            operator: "is",
            value: '',
            rule_type: 'nested_rule',
            nested_rules: [{
              name: 'custom_child_1',
              value: '',
            },
            {
              name: 'custom_grandchild_1',
              value: '',
            }]
          }]
        )
        @account.supervisor_rules.reload
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        expect(@test_ticket.reload.tags).to be_empty
      end

      it 'executes when Any Value is used in second level of nested field' do
        @test_supervisor_rule = create_custom_supervisor_rule(
          { name: 'add_tag', value: 'nested_field_second_level_any' },
          [{
            name: 'custom_parent_1',
            field_type: 'nested_field',
            operator: "is",
            value: 'Australia',
            rule_type: 'nested_rule',
            nested_rules: [{
              name: 'custom_child_1',
              value: '--',
            },
            {
              name: 'custom_grandchild_1',
              value: '--',
            }]
          }]
        )
        @account.supervisor_rules.reload
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        expect(@test_ticket.reload.tags.first.name).to eq('nested_field_second_level_any')
      end

      it 'does not execute when None is used in second level of nested field' do
        @test_supervisor_rule = create_custom_supervisor_rule(
          { name: 'add_tag', value: 'nested_field_second_level_none' },
          [{
            name: 'custom_parent_1',
            field_type: 'nested_field',
            operator: "is",
            value: 'Australia',
            rule_type: 'nested_rule',
            nested_rules: [{
              name: 'custom_child_1',
              value: '',
            },
            {
              name: 'custom_grandchild_1',
              value: '',
            }]
          }]
        )
        @account.supervisor_rules.reload
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })

        expect(@test_ticket.reload.tags).to be_empty
      end
    end

    context 'agent conditions' do
      before(:each) do
        @test_agent = add_test_agent(@account, { test_name: 'Test Agent', test_email: 'agent@freshservice.com' })
        @department = create_department(name: "Support_#{Time.now.to_i}")
        @test_ticket = create_ticket(
          {
            status: ::Ticket::TicketField::TicketStatus::OPEN,
            responder_id: @test_agent.id,
            department_id: @department.id
          },
          create_group(@account, { name: Faker::Name.name })
        )
        @test_ticket.save
        tickets = @account.tickets.where(id: @test_ticket.id)
        allow_any_instance_of(Account).to receive(:tickets).and_return(tickets)
      end

      it 'sets agent to null when agent is support condition is matched' do
        # Set field_type explicitly before creating custom field
        parent_custom_field = @account.ticket_fields.new
        parent_custom_field.field_type = 'custom_text' # Ensure field_type is set
        parent_custom_field.name = "test_field_#{Time.now.to_i}"
        expect(parent_custom_field.save).to be true
        @test_supervisor_rule = create_custom_supervisor_rule(
          { name: 'responder_id', value: '' },
          [{
            name: 'responder_id',
            operator: 'is',
            value: @test_agent.id
          }]
        )
        @account.supervisor_rules.reload

        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        expect(@test_ticket.reload.responder_id).to be_nil
      end

      it 'when agent is deleted ticket is not executed' do
        @test_supervisor_rule = create_custom_supervisor_rule(
          { name: 'add_tag', value: 'agent_deleted' },
          [{
            name: 'responder_id',
            operator: 'is',
            value: @test_agent.id
          }]
        )
        @account.supervisor_rules.reload
        @test_agent.destroy
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        expect(@test_ticket.reload.tags).to be_empty
      end
    end

    context 'multiple conditions' do
      before(:each) do
        @dept_name = "CustomerSupport_#{Time.now.to_i}"
        @support_dept = create_department(name: @dept_name)
        @test_ticket = create_ticket(
          {
            status: ::Ticket::TicketField::TicketStatus::OPEN,
            created_at: 2.hours.ago,
            responder_id: nil,
            department_id: @support_dept.id
          },
          create_group(@account, { name: Faker::Name.name })
        )
        @test_ticket.save
        tickets = @account.tickets.where(id: @test_ticket.id)
        allow_any_instance_of(Account).to receive(:tickets).and_return(tickets)
      end

      it 'executes rule with multiple conditions including hours since created, agent and department' do
        @test_supervisor_rule = create_custom_supervisor_rule(
          { name: 'add_tag', value: 'Supervisor_Executed' },
          [
            {
              name: 'created_at',
              operator: 'greater_than',
              value: '1'
            },
            {
              name: 'responder_id',
              operator: 'is',
              value: ''
            },
            {
              name: 'department_name',
              operator: 'is',
              value: @dept_name
            }
          ]
        )
        @account.supervisor_rules.reload

        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })

        expect(@test_ticket.reload.tags.first.name).to eq('Supervisor_Executed')
      end

      it 'does not execute rule when one condition fails' do
        @test_supervisor_rule = create_custom_supervisor_rule(
          { name: 'add_tag', value: 'Supervisor_Executed' },
          [
            {
              name: 'created_at',
              operator: 'greater_than',
              value: '1'
            },
            {
              name: 'responder_id',
              operator: 'is',
              value: ''
            },
            {
              name: 'department_name',
              operator: 'is',
              value: 'Customer Support'
            }
          ]
        )
        @account.supervisor_rules.reload

        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })

        expect(@test_ticket.reload.tags).to be_empty
      end
    end

    context 'department and time conditions' do
      before(:each) do
        @finance_dept_name = "Finance_#{Time.now.to_i}"
        @finance_dept = create_department(name: @finance_dept_name)
        @test_ticket = create_ticket(
          {
            status: ::Ticket::TicketField::TicketStatus::OPEN,
            created_at: 30.minutes.ago, # Less than 1 hour ago
            responder_id: nil,
            department_id: @finance_dept.id
          },
          create_group(@account, { name: Faker::Name.name })
        )
        @test_ticket.save
        tickets = @account.tickets.where(id: @test_ticket.id)
        allow_any_instance_of(Account).to receive(:tickets).and_return(tickets)
      end

      it 'executes rule when less than 1 hour condition matches with finance department' do
        @test_supervisor_rule = create_custom_supervisor_rule(
          { name: 'add_tag', value: 'Supervisor_Executed' },
          [
            {
              name: 'created_at',
              operator: 'less_than',
              value: '1'
            },
            {
              name: 'responder_id',
              operator: 'is',
              value: ''
            },
            {
              name: 'department_name',
              field_type: 'department',
              operator: 'is',
              value: @finance_dept_name
            }
          ]
        )
        @account.supervisor_rules.reload
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        expect(@test_ticket.reload.tags.first.name).to eq('Supervisor_Executed')
      end

      it 'does not execute rule when department condition does not match' do
        @test_supervisor_rule = create_custom_supervisor_rule(
          { name: 'add_tag', value: 'Supervisor_Executed' },
          [
            {
              name: 'created_at',
              field_type: 'datetime',
              operator: 'less_than',
              value: '1'
            },
            {
              name: 'responder_id',
              operator: 'is',
              value: ''
            },
            {
              name: 'department_name',
              operator: 'is',
              value: 'Finance'
            }
          ]
        )
        @account.supervisor_rules.reload
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        expect(@test_ticket.reload.tags).to be_empty
      end

      it 'does not execute rule when time condition does not match' do
        @test_ticket.update(created_at: 2.hours.ago)
        @test_supervisor_rule = create_custom_supervisor_rule(
          { name: 'add_tag', value: 'Supervisor_Executed' },
          [
            {
              name: 'created_at',
              operator: 'less_than',
              value: '1'
            },
            {
              name: 'responder_id',
              operator: 'is',
              value: ''
            },
            {
              name: 'department_name',
              operator: 'is',
              value: @finance_dept_name
            }
          ]
        )
        @account.supervisor_rules.reload
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        expect(@test_ticket.reload.tags).to be_empty
      end
    end

    context 'complex conditions and multiple actions' do
      before(:each) do
        @finance_dept_name = "Finance_#{Time.now.to_i}"
        @finance_dept = create_department(name: @finance_dept_name)
        @test_ticket = create_ticket(
          {
            status: ::Ticket::TicketField::TicketStatus::OPEN,
            created_at: 3.hours.ago,
            responder_id: nil,
            department_id: @finance_dept.id,
            priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]
          },
          create_group(@account, { name: Faker::Name.name })
        )
        @test_ticket.save
        tickets = @account.tickets.where(id: @test_ticket.id)
        allow_any_instance_of(Account).to receive(:tickets).and_return(tickets)
      end

      it 'executes multiple actions when all conditions match' do
        @test_supervisor_rule = create_custom_supervisor_rule(
          [
            { name: 'add_tag', value: 'finance_aged' },
            { name: 'priority', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high] },
            { name: 'status', value: ::Ticket::TicketField::TicketStatus::PENDING }
          ],
          [
            {
              name: 'created_at',
              operator: 'greater_than',
              value: '2'
            },
            {
              name: 'responder_id',
              operator: 'is',
              value: ''
            },
            {
              name: 'department_name',
              operator: 'is',
              value: @finance_dept_name
            },
            {
              name: 'priority',
              operator: 'is',
              value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]
            }
          ]
        )
        @account.supervisor_rules.reload
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        updated_ticket = @test_ticket.reload
        expect(updated_ticket.tags.first.name).to eq('finance_aged')
        expect(updated_ticket.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
        expect(updated_ticket.status).to eq(::Ticket::TicketField::TicketStatus::PENDING)
      end

      it 'does not execute actions when one condition fails' do
        @test_ticket.update(priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]) # Make priority condition fail
        @test_supervisor_rule = create_custom_supervisor_rule(
          [
            { name: 'add_tag', value: 'finance_aged' },
            { name: 'priority', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high] },
            { name: 'status', value: ::Ticket::TicketField::TicketStatus::PENDING }
          ],
          [
            {
              name: 'created_at',
              operator: 'greater_than',
              value: '2'
            },
            {
              name: 'responder',
              operator: 'is',
              value: ''
            },
            {
              name: 'department_name',
              operator: 'is',
              value: @finance_dept_name
            },
            {
              name: 'priority',
              operator: 'is',
              value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]
            }
          ]
        )
        @account.supervisor_rules.reload
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        updated_ticket = @test_ticket.reload
        expect(updated_ticket.tags).to be_empty
        expect(updated_ticket.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
        expect(updated_ticket.status).to eq(::Ticket::TicketField::TicketStatus::OPEN)
      end

      it 'executes actions with appropriate business hours' do
        @test_supervisor_rule = create_custom_supervisor_rule(
          [
            { name: 'add_tag', value: 'finance_aged' },
            { name: 'priority', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high] }
          ],
          [
            {
              name: 'created_at',
              operator: 'greater_than',
              value: '2'
            },
            {
              name: 'department_name',
              operator: 'is',
              value: @finance_dept_name
            }
          ],
          _based_on = 2 # Use business hours
        )
        @account.supervisor_rules.reload
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        if @test_ticket.created_at.to_fs(:db) < 2.business_hours.ago.to_fs(:db)
          expect(@test_ticket.reload.tags.first.name).to eq('finance_aged')
          expect(@test_ticket.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
        else
          expect(@test_ticket.reload.tags).to be_empty
          expect(@test_ticket.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low])
        end
      end
    end

    context 'match any conditions with multiple actions' do
      before(:each) do
        @finance_dept_name = "Finance_#{Time.now.to_i}"
        @finance_dept = create_department(name: @finance_dept_name)
        @test_ticket = create_ticket(
          {
            status: ::Ticket::TicketField::TicketStatus::OPEN,
            created_at: 3.hours.ago,
            responder_id: nil,
            department_id: @finance_dept.id,
            priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]
          },
          create_group(@account, { name: Faker::Name.name })
        )
        @test_ticket.save
        tickets = @account.tickets.where(id: @test_ticket.id)
        allow_any_instance_of(Account).to receive(:tickets).and_return(tickets)
      end

      it 'executes actions when any condition matches - hours since created' do
        @test_supervisor_rule = create_custom_supervisor_rule(
          [
            { name: 'ticket_type', value: 'Service Request' },
            { name: 'status', value: ::Ticket::TicketField::TicketStatus::PENDING }
          ], [
            {
              name: 'created_at',
              operator: 'greater_than',
              value: '2'
            },
            {
              name: 'department_name',
              operator: 'is',
              value: 'HR' # This won't match
            },
            {
              name: 'priority',
              operator: 'is',
              value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] # This won't match
            }
          ], 1, 'any', Workspace.primary_workspace_display_id
        )
        @account.supervisor_rules.reload
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        # Actions should execute because hours since created condition matched
        updated_ticket = @test_ticket.reload
        expect(updated_ticket.ticket_type.downcase).to eq('service request')
        expect(updated_ticket.status).to eq(::Ticket::TicketField::TicketStatus::PENDING)
      end

      it 'executes actions when any condition matches - department' do
        @test_supervisor_rule = create_custom_supervisor_rule(
          [
            { name: 'ticket_type', value: 'Service Request' },
            { name: 'status', value: ::Ticket::TicketField::TicketStatus::PENDING }
          ], [
            {
              name: 'created_at',
              operator: 'less_than',
              value: '1' # This won't match
            },
            {
              name: 'department_name',
              operator: 'is',
              value: @finance_dept_name # This will match
            },
            {
              name: 'priority',
              field_type: 'ticket',
              operator: 'is',
              value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] # This won't match
            }
          ], 1, 'any', Workspace.primary_workspace_display_id
        )
        @account.supervisor_rules.reload
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        updated_ticket = @test_ticket.reload
        expect(updated_ticket.ticket_type.downcase).to eq('service request')
        expect(updated_ticket.status).to eq(::Ticket::TicketField::TicketStatus::PENDING)
      end

      it 'does not execute actions when no conditions match' do
        @test_ticket.update(created_at: 30.minutes.ago, department_id: nil)
        @test_supervisor_rule = create_custom_supervisor_rule(
          [
            { name: 'ticket_type', value: 'Service Request' },
            { name: 'status', value: ::Ticket::TicketField::TicketStatus::PENDING }
          ], [
            {
              name: 'created_at',
              operator: 'greater_than',
              value: '2'
            },
            {
              name: 'department_name',
              operator: 'is',
              value: @finance_dept_name
            },
            {
              name: 'priority',
              operator: 'is',
              value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
            }
          ], 1, 'any', Workspace.primary_workspace_display_id
        )
        @account.supervisor_rules.reload

        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })

        # No actions should execute since no conditions matched
        updated_ticket = @test_ticket.reload
        expect(updated_ticket.ticket_type.downcase).to eq('incident')
        expect(updated_ticket.status).to eq(::Ticket::TicketField::TicketStatus::OPEN)
      end
    end

    context 'match all agent interactions and department conditions' do
      before(:each) do
        @sales_dept_name = "Sales_#{Time.now.to_i}"
        @sales_dept = create_department(name: @sales_dept_name)
        @test_ticket = create_ticket(
          {
            status: ::Ticket::TicketField::TicketStatus::OPEN,
            department_id: @sales_dept.id,
            priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]
          },
          create_group(@account, { name: Faker::Name.name })
        )
        @test_ticket.save
        tickets = @account.tickets.where(id: @test_ticket.id)
        allow_any_instance_of(Account).to receive(:tickets).and_return(tickets)
      end

      it 'sets priority when both agent interactions and department conditions match' do
        @test_ticket.ticket_states.update(outbound_count: 1)
        @test_supervisor_rule = create_custom_supervisor_rule(
          { name: 'priority', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high] },
          [
            {
              name: 'outbound_count',
              operator: 'is',
              value: '1'
            },
            {
              name: 'department_name',
              operator: 'ends_with',
              value: @sales_dept_name[-3..-1]
            }
          ], 1, 'all', Workspace.primary_workspace_display_id
        )
        @account.supervisor_rules.reload
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        expect(@test_ticket.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
      end

      it 'does not set priority when agent interactions condition fails' do
        @test_ticket.ticket_states.update(outbound_count: 0)
        @test_supervisor_rule = create_custom_supervisor_rule(
          { name: 'priority', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high] },
          [
            {
              name: 'outbound_count',
              operator: 'is',
              value: '1'
            },
            {
              name: 'department_name',
              operator: 'ends_with',
              value: @sales_dept_name[-3..-1]
            }
          ], 1, 'all', Workspace.primary_workspace_display_id
        )
        @account.supervisor_rules.reload
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        expect(@test_ticket.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low])
      end

      it 'does not set priority when department condition fails' do
        @test_ticket.ticket_states.update(outbound_count: 1)
        @support_dept = create_department(name: 'Support')
        @test_ticket.update(department_id: @support_dept.id)
        @test_supervisor_rule = create_custom_supervisor_rule(
          { name: 'priority', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high] },
          [
            {
              name: 'outbound_count',
              operator: 'is',
              value: '1'
            },
            {
              name: 'department_name',
              operator: 'ends_with',
              value: @sales_dept_name[-3..-1]
            }
          ], 1, 'all', Workspace.primary_workspace_display_id
        )
        @account.supervisor_rules.reload
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        expect(@test_ticket.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low])
      ensure
        @support_dept&.destroy
      end
    end

    context 'match any to email conditions with multiple actions' do
      before(:each) do
        @test_ticket = create_ticket(
          {
            status: ::Ticket::TicketField::TicketStatus::OPEN,
            priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]
          },
          create_group(@account, { name: Faker::Name.name })
        )
        @test_ticket.save!
        tickets = @account.tickets.where(id: @test_ticket.id)
        allow_any_instance_of(Account).to receive(:tickets).and_return(tickets)
      end

      it 'executes actions when to_email does not match any specified emails' do
        @test_ticket.update(to_email: Freshservice::Support.email)
        @test_supervisor_rule = create_custom_supervisor_rule(
          [
            { name: 'ticket_type', value: 'Service Request' },
            { name: 'status', value: ::Ticket::TicketField::TicketStatus::PENDING }
          ],
          [
            {
              name: 'to_email',
              operator: 'is_not',
              value: 'rachel@freshservice.com'
            }
          ], 1, 'any', Workspace.primary_workspace_display_id
        )
        @account.supervisor_rules.reload

        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })

        # Actions should execute because to_email doesn't match any specified emails
        updated_ticket = @test_ticket.reload
        expect(updated_ticket.ticket_type.downcase).to eq('service request')
        expect(updated_ticket.status).to eq(::Ticket::TicketField::TicketStatus::PENDING)
      end

      it 'does not execute actions when to_email matches one of specified emails' do
        @test_ticket.update(to_email: 'rachel@freshservice.com')
        @test_supervisor_rule = create_custom_supervisor_rule(
          [
            { name: 'ticket_type', value: 'Service Request' },
            { name: 'status', value: ::Ticket::TicketField::TicketStatus::PENDING }
          ],
          [
            {
              name: 'to_email',
              operator: 'is_not',
              value: 'rachel@freshservice.com'
            }
          ], 1, 'any', Workspace.primary_workspace_display_id
        )
        @account.supervisor_rules.reload
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        updated_ticket = @test_ticket.reload
        expect(updated_ticket.ticket_type.downcase).to eq('incident')
        expect(updated_ticket.status).to eq(::Ticket::TicketField::TicketStatus::OPEN)
      end

      it 'executes actions when any additional conditions match' do
        @test_ticket.update(to_email: Freshservice::Support.email)
        @test_supervisor_rule = create_custom_supervisor_rule(
          [
            { name: 'ticket_type', value: 'Service Request' },
            { name: 'status', value: ::Ticket::TicketField::TicketStatus::PENDING }
          ],
          [
            {
              name: 'to_email',
              operator: 'is_not',
              value: 'rachel@freshservice.com'
            },
            {
              name: 'priority',
              operator: 'is',
              value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]  # This condition matches
            }
          ], 1, 'any', Workspace.primary_workspace_display_id
        )
        @account.supervisor_rules.reload

        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })

        # Actions should execute because priority condition matches, even if to_email condition fails
        updated_ticket = @test_ticket.reload
        expect(updated_ticket.ticket_type.downcase).to eq('service request')
        expect(updated_ticket.status).to eq(::Ticket::TicketField::TicketStatus::PENDING)
      end
    end

    context 'subject contains condition with email actions' do
      before(:each) do
        allow(Helpdesk::TicketNotifier).to receive(:internal_email)
        @test_agent = add_test_agent(@account, { test_name: 'Test Agent', test_email: 'agent@freshservice.com', user_roles_attributes: ([{ role_id: Role.find_by(name: 'IT Agent').id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }]) })
        allow_any_instance_of(Helpdesk::Ticket).to receive(:responder).and_return(@test_agent)
        @test_ticket = create_ticket(
          {
            status: ::Ticket::TicketField::TicketStatus::OPEN,
            subject: 'Urgent Server Issue',
            priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
          },
          create_group(@account, { name: Faker::Name.name })
        )
        @test_ticket.save
        tickets = @account.tickets.where(id: @test_ticket.id)
        allow_any_instance_of(Account).to receive(:tickets).and_return(tickets)
      end

      it 'executes all actions when subject contains specified text' do
        @test_supervisor_rule = create_custom_supervisor_rule(
          [
            { name: 'add_tag', value: 'urgent_server' },
            {
              name: 'send_email_to_agent',
              email_to: '0',
              email_subject: 'New Urgent Server Ticket: {{ticket.subject}}',
              email_body: 'Hi {{agent.name}},\n\nTicket #{{ticket.id}} requires your attention.\n\nRegards,\nIT Support'
            }
          ],
          [
            {
              name: 'subject',
              operator: 'contains',
              value: 'Server'
            }
          ]
        )
        @account.supervisor_rules.reload

        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })

        updated_ticket = @test_ticket.reload
        expect(updated_ticket.tags.first.name).to eq('urgent_server')
        # Verify email was queued with proper placeholders replaced
        expect(Helpdesk::TicketNotifier).to have_received(:internal_email).with(
          anything, # ticket
          anything, # receips
          anything, # content
          anything, # to_emails
          "New Urgent Server Ticket: Urgent Server Issue",
          anything, # email_type
          anything, # from
          anything, # bcc_emails
          anything, # cc_emails
          anything  # params
        )
      end

      it 'does not execute actions when subject does not contain specified text' do
        @test_ticket.update(subject: 'General Support Request')
        @test_supervisor_rule = create_custom_supervisor_rule(
          [
            { name: 'add_tag', value: 'urgent_server' },
            { name: 'responder_id', value: @test_agent.id },
            {
              name: 'send_email_to_agent',
              email_to: '0',
              email_subject: 'New Urgent Server Ticket: {{ticket.subject}}',
              email_body: 'Hi {{agent.name}},\n\nTicket #{{ticket.id}} requires your attention.\n\nRegards,\nIT Support'
            }
          ],
          [
            {
              name: 'subject',
              operator: 'contains',
              value: 'Server'
            }
          ]
        )
        @account.supervisor_rules.reload

        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })

        updated_ticket = @test_ticket.reload
        expect(updated_ticket.tags).to be_empty
        expect(updated_ticket.responder_id).to be_nil
        expect(Helpdesk::TicketNotifier).not_to have_received(:internal_email).with(any_args)
      end

      it 'replaces all placeholders in email template correctly' do
        @test_supervisor_rule = create_custom_supervisor_rule(
          [
            { name: 'add_tag', value: 'urgent_server' },
            {
              name: 'send_email_to_agent',
              email_to: '0',
              email_subject: 'Ticket #{{ticket.id}} - {{ticket.subject}}',
              email_body: 'Hi {{agent.name}},\n\nTicket #{{ticket.id}} requires your attention.\n\nRegards,\nIT Support'
            }
          ],
          [
            {
              name: 'subject',
              operator: 'contains',
              value: 'Server'
            }
          ]
        )
        @account.supervisor_rules.reload

        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })

        expect(Helpdesk::TicketNotifier).to have_received(:internal_email).with(
          anything, # ticket
          anything, # receips
          anything, # content
          anything, # to_emails
          "Ticket #INC-5 - Urgent Server Issue", # Subject
          anything, # email_type
          anything, # from
          anything, # bcc_emails
          anything, # cc_emails
          anything  # params
        )
      end
    end

    context 'subject contains with nested field placeholders in email' do
      before(:each) do
        allow(Helpdesk::TicketNotifier).to receive(:internal_email)
        @test_agent = add_test_agent(@account, { test_name: 'Test Agent', test_email: 'agent@freshservice.com', user_roles_attributes: ([{ role_id: Role.find_by(name: 'IT Agent').id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }]) })
        allow_any_instance_of(Helpdesk::Ticket).to receive(:responder).and_return(@test_agent)
        @nested_field = create_nested_field_ticket({labels: %w(custom_parent custom_child custom_grandchild)})
        clear_ws_ticket_field_cache(Workspace.primary_workspace)
        create_ticket_field_mapping(@account.id, { workspace_id: Workspace.primary_workspace_display_id })
        @test_ticket = create_ticket(
          {
            status: ::Ticket::TicketField::TicketStatus::OPEN,
            subject: 'Urgent Server Issue',
            priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
          },
          create_group(@account, { name: Faker::Name.name })
        )
        @test_supervisor_rule = create_custom_supervisor_rule(
          [
            {
              name: 'send_email_to_agent',
              email_to: '0',
              email_subject: 'Issue Report: {{ticket.subject}}',
              email_body: '<div>Custom Parent : {{ticket.custom_parent}}</div><p>Custom Child :&nbsp;{{ticket.custom_child}}</p><p>Custom Grandchild :&nbsp;{{ticket.custom_grandchild}}</p>\r\n'
            }
          ],
          [
            {
              name: 'subject',
              operator: 'contains',
              value: 'Server'
            }
          ]
        )
        @account.supervisor_rules.reload
        @test_ticket.save
        tickets = @account.tickets.where(id: @test_ticket.id)
        allow_any_instance_of(Account).to receive(:tickets).and_return(tickets)
      end

      it 'executes all actions when subject contains specified text' do
        @test_ticket = Ams::TicketService::CustomFieldsService.new(ticket: @test_ticket, custom_fields: {
          'custom_parent_1' => 'Australia',
          'custom_child_1' => 'Queensland',
          'custom_grandchild_1' => 'Brisbane'
        }, workspace_id: Workspace.primary_workspace_display_id).call
        @test_ticket.save
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        expect(Helpdesk::TicketNotifier).to have_received(:internal_email).with(
          anything, # ticket
          anything, # receips
          "<html><body>\n<div>Custom Parent : Australia</div>\n<p>Custom Child : Queensland</p>\n<p>Custom Grandchild : Brisbane</p>\\r\\n</body></html>", # content
          anything, # to_emails
          "Issue Report: Urgent Server Issue",
          anything, # email_type
          anything, # from
          anything, # bcc_emails
          anything, # cc_emails
          anything  # params
        )
      end

      it 'handles missing or partial nested field values in email template' do
        @test_ticket = Ams::TicketService::CustomFieldsService.new(ticket: @test_ticket, custom_fields: {
          'custom_parent_1' => 'Australia',
          'custom_child_1' => 'Queensland',
        }, workspace_id: Workspace.primary_workspace_display_id).call
        @test_ticket.save
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        expect(Helpdesk::TicketNotifier).to have_received(:internal_email).with(
          anything, # ticket
          anything, # receips
          "<html><body>\n<div>Custom Parent : Australia</div>\n<p>Custom Child : Queensland</p>\n<p>Custom Grandchild : </p>\\r\\n</body></html>", # content
          anything, # to_emails
          "Issue Report: Urgent Server Issue",
          anything, # email_type
          anything, # from
          anything, # bcc_emails
          anything, # cc_emails
          anything  # params
        )
      end

      it 'does not send email when subject condition does not match' do
        @test_ticket.update(subject: 'General Support Request')
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        expect(Helpdesk::TicketNotifier).not_to have_received(:internal_email).with(any_args)
      end
    end

    context 'department contains condition' do
      before(:each) do
        @test_ticket = create_ticket(
          {
            status: ::Ticket::TicketField::TicketStatus::OPEN,
            department_id: nil,
            priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]
          },
          create_group(@account, { name: Faker::Name.name })
        )
        @test_ticket.save
        tickets = @account.tickets.where(id: @test_ticket.id)
        allow_any_instance_of(Account).to receive(:tickets).and_return(tickets)
      end

      it 'does not apply rule when department is null' do
        @test_supervisor_rule = create_custom_supervisor_rule(
          { name: 'priority', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high] },
          [
            {
              name: 'department_name',
              operator: 'contains',
              value: 'Support'
            }
          ]
        )
        @account.supervisor_rules.reload
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        expect(@test_ticket.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low])
      end

      it 'applies rule when department matches contains condition' do
        department = create_department(name: "ITSupport_#{Time.now.to_i}")
        @test_ticket.update(department_id: department.id)
        @test_supervisor_rule = create_custom_supervisor_rule(
          { name: 'priority', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high] },
          [
            {
              name: 'department_name',
              operator: 'contains',
              value: 'Support'
            }
          ]
        )
        @account.supervisor_rules.reload
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        expect(@test_ticket.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
      ensure
        department.destroy
      end
    end

    context 'department does not contain condition' do
      before(:each) do
        @test_ticket = create_ticket(
          {
            status: ::Ticket::TicketField::TicketStatus::OPEN,
            department_id: nil, # Explicitly set department to nil
            priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]
          },
          create_group(@account, { name: Faker::Name.name })
        )
        @test_ticket.save
        tickets = @account.tickets.where(id: @test_ticket.id)
        allow_any_instance_of(Account).to receive(:tickets).and_return(tickets)
      end

      it 'applies rule when department is null' do
        @test_supervisor_rule = create_custom_supervisor_rule(
          { name: 'priority', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high] },
          [
            {
              name: 'department_name',
              operator: 'does_not_contain',
              value: 'Support'
            }
          ]
        )
        @account.supervisor_rules.reload
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        expect(@test_ticket.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
      end

      it 'does not apply rule when department contains specified text' do
        department = create_department(name: 'IT Support')
        @test_ticket.update(department_id: department.id)
        @test_supervisor_rule = create_custom_supervisor_rule(
          { name: 'priority', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high] },
          [
            {
              name: 'department_name',
              operator: 'does_not_contain',
              value: 'Support'
            }
          ]
        )
        @account.supervisor_rules.reload
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        expect(@test_ticket.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low])
      ensure
        department.destroy
      end
    end

    context 'email actions' do
      before(:each) do
        @log_output = StringIO.new
        @original_logger = ActionMailer::Base.logger
        ActionMailer::Base.logger = Logger.new(@log_output)
        ActiveSupport::LogSubscriber.logger = ActiveSupport::Logger.new(@log_output)
        @test_agent = add_test_agent(@account, { test_name: 'Test Agent', test_email: 'agent@freshservice.com' })
        @test_ticket = create_ticket(
          {
            status: ::Ticket::TicketField::TicketStatus::OPEN,
            subject: 'Test Email Actions',
            priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]
          }
        )
        @test_ticket.save
        tickets = @account.tickets.where(id: @test_ticket.id)
        allow_any_instance_of(Account).to receive(:tickets).and_return(tickets)
      end

      after(:each) do
        ActionMailer::Base.logger = @original_logger
      end

      it 'handles email action correctly' do
        @test_supervisor_rule = create_custom_supervisor_rule(
          [{
            name: 'send_email_to_agent',
            email_to: @test_agent.id.to_s,
            email_subject: 'Test Subject',
            email_body: 'Test Body'
          }],
          [{
            name: 'subject',
            operator: 'contains',
            value: 'Test'
          }]
        )
        @account.supervisor_rules.reload
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        expect(@test_supervisor_rule.errors).to be_empty
        expect(@log_output.string.scan(/processed outbound mail/).size).to eq(1)
      end

      it 'handles multiple email actions correctly' do
        @test_supervisor_rule = create_custom_supervisor_rule(
          [
            {
              name: 'send_email_to_agent',
              email_to: @test_agent.id.to_s,
              email_subject: 'Test Subject',
              email_body: 'Test Body'
            },
            {
              name: 'send_email_to_requester',
              email_subject: 'Test Subject 2',
              email_body: 'Test Body 2'
            }
          ],
          [{
            name: 'subject',
            operator: 'contains',
            value: 'Test'
          }]
        )
        @account.supervisor_rules.reload
        Admin::SupervisorWorker.new.perform({
          account_id: @account.id,
          workspace_id: Workspace.primary_workspace_display_id
        })
        expect(@test_supervisor_rule.errors).to be_empty
        expect(@log_output.string.scan(/processed outbound mail/).size).to eq(2)
      end
    end

    context 'custom business hours' do
      let(:business_calendar) do
        FactoryBot.create(:business_calendars,
          name: "Custom Calendar #{Time.now.to_i}",
          description: "Test Business Hours",
          business_time_data: {
            working_hours: {
              1 => { beginning_of_workday: "09:00", end_of_workday: "17:00" },
              2 => { beginning_of_workday: "09:00", end_of_workday: "17:00" },
              3 => { beginning_of_workday: "09:00", end_of_workday: "17:00" },
              4 => { beginning_of_workday: "09:00", end_of_workday: "17:00" },
              5 => { beginning_of_workday: "09:00", end_of_workday: "17:00" }
            },
            weekdays: [1, 2, 3, 4, 5],
            fullweek: false
          },
          holiday_data: [["2024-01-01", "New Year"], ["2024-12-25", "Christmas"]],
          time_zone: 'UTC',
          account_id: @account.id
        )
      end

      let(:business_calendar_policy) do
        FactoryBot.create(:business_calendar_policy,
          name: "Test Policy #{Time.now.to_i}",
          description: 'Business Calendar Policy Test',
          position: Account.current.business_calendar_policies.maximum(:position).to_i + 1,
          data: {
            conditions: {
              all: [{ name: 'custom_parent_1', value: 'Australia', operator: 'is', evaluate_on: 'ticket' }]
            }
          },
          module_type: 'ticket',
          business_calendar_id: business_calendar.id,
          account_id: @account.id
        )
      end

      let(:test_group) do
        create_group(@account, { name: "Test Group #{Time.now.to_i}", business_calendar_id: business_calendar.id })
      end

      let(:test_agent) do
        add_test_agent(@account, {
          test_name: 'Test Agent',
          test_email: 'agent@freshservice.com',
          user_roles_attributes: ([{
            role_id: Role.find_by(name: 'IT Agent').id,
            scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items']
          }])
        })
      end

      before(:each) do
        business_calendar
        business_calendar_policy
        @test_agent = test_agent
        @nested_field = create_nested_field_ticket({labels: %w(custom_parent custom_child custom_grandchild)})
        clear_ws_ticket_field_cache(Workspace.primary_workspace)
        create_ticket_field_mapping(@account.id, { workspace_id: Workspace.primary_workspace_display_id })
        @test_ticket = create_ticket(
          {
            status: ::Ticket::TicketField::TicketStatus::OPEN,
            group_id: test_group.id,
            created_at: Time.current.utc,
            responder_id: @test_agent.id
          }
        )
        @test_ticket = Ams::TicketService::CustomFieldsService.new(
          ticket: @test_ticket,
          custom_fields: {
            'custom_parent_1' => 'Australia',
            'custom_child_1' => 'Queensland',
            'custom_grandchild_1' => 'Brisbane'
          },
          workspace_id: Workspace.primary_workspace_display_id
        ).call
        @test_ticket.save!
      end

      after(:each) do
        Timecop.return
      end

      context 'regular business hours operations' do
        it 'accumulates time only during business hours' do
          evening_time = Time.current.utc.beginning_of_week.change(hour: 19) # 7 PM
          morning_time = Time.current.utc.beginning_of_week.change(hour: 9) + 1.day # 9 AM next day
          @test_ticket.created_at = evening_time
          @test_ticket.save(validate: false)
          Timecop.freeze(morning_time) do
            @test_supervisor_rule = create_custom_supervisor_rule(
              { name: 'add_tag', value: 'business_hours_only' },
              [{ name: 'created_at', operator: 'less_than', value: 1 }],
              2
            )
            Admin::SupervisorWorker.new.perform({
              account_id: @account.id,
              workspace_id: Workspace.primary_workspace_display_id
            })
            expect(@test_ticket.reload.tags.first&.name).to eq('business_hours_only')
          end
        end

        it 'counts partial business hours correctly' do
          start_time = Time.current.utc.beginning_of_week.change(hour: 14) # 2 PM
          end_time = Time.current.utc.beginning_of_week.change(hour: 16) # 4 PM
          @test_ticket.created_at = start_time
          @test_ticket.save(validate: false)
          Timecop.freeze(end_time) do
            @test_supervisor_rule = create_custom_supervisor_rule(
              { name: 'add_tag', value: 'partial_hours' },
              [{ name: 'created_at', operator: 'less_than', value: 3 }],
              2
            )
            Admin::SupervisorWorker.new.perform({
              account_id: @account.id,
              workspace_id: Workspace.primary_workspace_display_id
            })
            expect(@test_ticket.reload.tags.first&.name).to eq('partial_hours')
          end
        end
      end

      context 'after hours operations' do
        it 'executes outside business hour - late evening tkts next morning' do
          @test_supervisor_rule = create_custom_supervisor_rule(
            { name: 'add_tag', value: 'late_evening' },
            [{ name: 'created_at', operator: 'less_than', value: 1 }],
            2
          )
          @test_ticket.created_at = Time.current.utc.beginning_of_week.change(hour: 20) # 8 PM
          @test_ticket.save(validate: false)
          Timecop.freeze(Time.current.utc.beginning_of_week.change(hour: 9) + 1.day) do # 9 AM
            Admin::SupervisorWorker.new.perform({
              account_id: @account.id,
              workspace_id: Workspace.primary_workspace_display_id
            })
            expect(@test_ticket.reload.tags.first&.name).to eq('late_evening')
          end
        end

        it 'does not execute outside business hour - late evening tkts next morning subsequent runs' do
          @test_supervisor_rule = create_custom_supervisor_rule(
            { name: 'add_tag', value: 'late_evening' },
            [{ name: 'created_at', operator: 'less_than', value: 1 }],
            2
          )
          @test_ticket.created_at = Time.current.utc.beginning_of_week.change(hour: 20) # 8 PM
          @test_ticket.save(validate: false)
          Timecop.freeze(Time.current.utc.beginning_of_week.change(hour: 10) + 1.day) do # 10 AM
            Admin::SupervisorWorker.new.perform({
              account_id: @account.id,
              workspace_id: Workspace.primary_workspace_display_id
            })
            expect(@test_ticket.reload.tags).to be_empty
          end
        end

        it 'executes early morning created tickets in the next run' do
          @test_supervisor_rule = create_custom_supervisor_rule(
            { name: 'add_tag', value: 'early_morning' },
            [{ name: 'created_at', operator: 'less_than', value: 1 }],
            2
          )
          @test_ticket.created_at = Time.current.utc.beginning_of_week.change(hour: 6) # 6 AM
          @test_ticket.save(validate: false)
          Timecop.freeze(Time.current.utc.beginning_of_week.change(hour: 9)) do # 9 AM
            Admin::SupervisorWorker.new.perform({
              account_id: @account.id,
              workspace_id: Workspace.primary_workspace_display_id
            })
            expect(@test_ticket.reload.tags.first&.name).to eq('early_morning')
          end
        end

        it 'does not execute early morning created tickets in the subsequent runs' do
          @test_supervisor_rule = create_custom_supervisor_rule(
            { name: 'add_tag', value: 'early_morning' },
            [{ name: 'created_at', operator: 'less_than', value: 1 }],
            2
          )
          @test_ticket.created_at = Time.current.utc.beginning_of_week.change(hour: 6) # 6 AM
          @test_ticket.save(validate: false)
          Timecop.freeze(Time.current.utc.beginning_of_week.change(hour: 10)) do # 10 AM
            Admin::SupervisorWorker.new.perform({
              account_id: @account.id,
              workspace_id: Workspace.primary_workspace_display_id
            })
            expect(@test_ticket.reload.tags).to be_empty
          end
        end
      end

      context 'holiday handling' do
        it 'includes holiday duration in elapsed time' do
          @test_ticket.created_at = Time.parse('2024-12-24 14:01:00 UTC').utc # Dec 24, 2024, 2:01 PM in UTC
          @test_ticket.save(validate: false)
          @test_supervisor_rule = create_custom_supervisor_rule(
            { name: 'add_tag', value: 'holiday_elapsed' },
            [{ name: 'created_at', operator: 'less_than', value: 4 }],
            2
          )
          Timecop.freeze(Time.parse('2024-12-26 10:00:00 UTC').utc) do # Dec 26, 10 AM in UTC
            Admin::SupervisorWorker.new.perform({
              account_id: @account.id,
              workspace_id: Workspace.primary_workspace_display_id
            })
            expect(@test_ticket.reload.tags.first&.name).to eq('holiday_elapsed')
          end
        end

        it 'skips processing when timestamp differs' do
          @test_ticket.created_at = Time.parse('2024-12-24 14:00:00 UTC').utc # Dec 24, 2024, 2:00 PM in UTC
          @test_ticket.save(validate: false)
          @test_supervisor_rule = create_custom_supervisor_rule(
            { name: 'add_tag', value: 'holiday_elapsed' },
            [{ name: 'created_at', operator: 'less_than', value: 4 }],
            2
          )
          Timecop.freeze(Time.parse('2024-12-26 10:00:00 UTC').utc) do # Dec 26, 10 AM in UTC
            Admin::SupervisorWorker.new.perform({
              account_id: @account.id,
              workspace_id: Workspace.primary_workspace_display_id
            })
          end
          expect(@test_ticket.reload.tags).to be_empty
        end
      end

      context 'weekend handling' do
        it 'process friday late night tickets on monday' do
          friday = (Time.current.utc.beginning_of_week + 4.days).utc.change(hour: 20) # Friday 8 PM
          monday = (Time.current.utc.beginning_of_week + 7.days).utc.change(hour: 9) # Monday 9 AM
          @test_supervisor_rule = create_custom_supervisor_rule(
            { name: 'add_tag', value: 'weekend_tag' },
            [{ name: 'created_at', operator: 'less_than', value: 1 }],
            2
          )
          @test_ticket.created_at = friday
          @test_ticket.save(validate: false)
          Timecop.freeze(monday) do
            Admin::SupervisorWorker.new.perform({
              account_id: @account.id,
              workspace_id: Workspace.primary_workspace_display_id
            })
          end
          expect(@test_ticket.reload.tags.first&.name).to eq('weekend_tag')
        end

        it 'process saturday tickets on monday' do
          saturday = (Time.current.utc.beginning_of_week + 5.days).utc.change(hour: 15) # Saturday 3 PM
          monday = (Time.current.utc.beginning_of_week + 7.days).utc.change(hour: 9) # Monday 9 AM
          @test_supervisor_rule = create_custom_supervisor_rule(
            { name: 'add_tag', value: 'weekend_tag' },
            [{ name: 'created_at', operator: 'less_than', value: 1 }],
            2
          )
          @test_ticket.created_at = saturday
          @test_ticket.save(validate: false)
          Timecop.freeze(monday) do
            Admin::SupervisorWorker.new.perform({
              account_id: @account.id,
              workspace_id: Workspace.primary_workspace_display_id
            })
          end
          expect(@test_ticket.reload.tags.first&.name).to eq('weekend_tag')
        end

        it 'process sunday tickets on monday' do
          sunday = (Time.current.utc.beginning_of_week + 6.days).utc.change(hour: 15) # Sunday 3 PM
          monday = (Time.current.utc.beginning_of_week + 7.days).utc.change(hour: 9) # Monday 9 AM
          @test_supervisor_rule = create_custom_supervisor_rule(
            { name: 'add_tag', value: 'weekend_tag' },
            [{ name: 'created_at', operator: 'less_than', value: 1 }],
            2
          )
          @test_ticket.created_at = sunday
          @test_ticket.save(validate: false)
          Timecop.freeze(monday) do
            Admin::SupervisorWorker.new.perform({
              account_id: @account.id,
              workspace_id: Workspace.primary_workspace_display_id
            })
          end
          expect(@test_ticket.reload.tags.first&.name).to eq('weekend_tag')
        end

        it 'does not process sunday tickets on monday afternoon runs' do
          sunday = (Time.current.utc.beginning_of_week + 6.days).utc.change(hour: 15) # Sunday 3 PM
          monday = (Time.current.utc.beginning_of_week + 7.days).utc.change(hour: 15) # Monday 9 AM
          @test_supervisor_rule = create_custom_supervisor_rule(
            { name: 'add_tag', value: 'weekend_tag' },
            [{ name: 'created_at', operator: 'less_than', value: 1 }],
            2
          )
          @test_ticket.created_at = sunday
          @test_ticket.save(validate: false)
          Timecop.freeze(monday) do
            Admin::SupervisorWorker.new.perform({
              account_id: @account.id,
              workspace_id: Workspace.primary_workspace_display_id
            })
          end
          expect(@test_ticket.reload.tags).to be_empty
        end
      end

      context 'timezone support' do
        it 'handles business hours across timezone boundaries' do
          # UTC + 9hrs = JST
          @test_supervisor_rule = create_custom_supervisor_rule(
            { name: 'add_tag', value: 'timezone_boundary' },
            [{ name: 'created_at', operator: 'less_than', value: 1 }],
            2
          )
          business_calendar.update!(time_zone: 'Tokyo')
          morning_utc = Time.current.utc.beginning_of_week.change(hour: 8) # JST 5 PM
          evening_utc = (Time.current.utc.beginning_of_week + 1.day).change(hour: 0) # JST 9 AM
          @test_ticket.created_at = morning_utc
          @test_ticket.save(validate: false)
          Timecop.freeze(evening_utc) do
            Admin::SupervisorWorker.new.perform({
              account_id: @account.id,
              workspace_id: Workspace.primary_workspace_display_id
            })
          end
          # Should match since less than 1 business hours in Tokyo time
          expect(@test_ticket.reload.tags.first&.name).to eq('timezone_boundary')
        end

        it 'does not handle out of boundary' do
          # UTC + 9hrs = JST
          @test_supervisor_rule = create_custom_supervisor_rule(
            { name: 'add_tag', value: 'timezone_boundary' },
            [{ name: 'created_at', operator: 'less_than', value: 1 }],
            2
          )
          business_calendar.update!(time_zone: 'Tokyo')
          morning_utc = Time.current.utc.beginning_of_week.change(hour: 6) # JST 3 PM
          evening_utc = (Time.current.utc.beginning_of_week + 1.day).change(hour: 0) # JST 9 AM
          @test_ticket.created_at = morning_utc
          @test_ticket.save(validate: false)
          Timecop.freeze(evening_utc) do
            Admin::SupervisorWorker.new.perform({
              account_id: @account.id,
              workspace_id: Workspace.primary_workspace_display_id
            })
          end
          # Should match since less than 1 business hours in Tokyo time
          expect(@test_ticket.reload.tags).to be_empty
        end
      end

      context 'custom status with business hours' do
        it 'handles custom status duration in business hours' do
          @test_ticket.update!(status: @custom_status.status_id)
          evening_utc = Time.current.utc.beginning_of_week.change(hour: 17)
          morning_utc = (Time.current.utc.beginning_of_week + 1.day).change(hour: 11).change(min: 1)
          @test_ticket.ticket_states.update!(status_updated_at: evening_utc)
          @test_supervisor_rule = create_custom_supervisor_rule(
            { name: 'add_tag', value: 'custom_status_duration' },
            [{
              name: 'hours_since_custom_status',
              operator: 'greater_than',
              status_id: @custom_status.status_id,
              value: 2
            }],
            2
          )
          Timecop.freeze(morning_utc) do
            Admin::SupervisorWorker.new.perform({
              account_id: @account.id,
              workspace_id: Workspace.primary_workspace_display_id
            })
          end
          expect(@test_ticket.reload.tags.first&.name).to eq('custom_status_duration')
        end

        it 'handles custom status duration in business hours with multiple conditions' do
          @test_ticket.update!(status: @custom_status.status_id)
          evening_utc = Time.current.utc.beginning_of_week.change(hour: 17)
          morning_utc = (Time.current.utc.beginning_of_week + 1.day).change(hour: 11).change(min: 1)
          @test_ticket.ticket_states.update!(status_updated_at: evening_utc)
          @test_supervisor_rule = create_custom_supervisor_rule(
            { name: 'add_tag', value: 'custom_status_duration' },
            [{
               name: 'hours_since_custom_status',
               operator: 'greater_than',
               status_id: @custom_status.status_id,
               value: 2
             },
             {
               name: 'hours_since_custom_status',
               operator: 'less_than',
               status_id: @custom_status.status_id,
               value: 6
             }],
            2
          )
          Timecop.freeze(morning_utc) do
            Admin::SupervisorWorker.new.perform({
                                                  account_id: @account.id,
                                                  workspace_id: Workspace.primary_workspace_display_id
                                                })
          end
          expect(@test_ticket.reload.tags.first&.name).to eq('custom_status_duration')
        end

        it 'does not add tag for custom status duration outside business hours' do
          @test_ticket.update!(status: @custom_status.status_id)
          evening_utc = Time.current.utc.beginning_of_week.change(hour: 17)
          morning_utc = (Time.current.utc.beginning_of_week + 1.day).change(hour: 10).change(min: 59)
          @test_ticket.ticket_states.update!(status_updated_at: evening_utc)
          @test_supervisor_rule = create_custom_supervisor_rule(
            { name: 'add_tag', value: 'custom_status_duration' },
            [{
              name: 'hours_since_custom_status',
              operator: 'greater_than',
              status_id: @custom_status.status_id,
              value: 2
            }],
            2
          )
          Timecop.freeze(morning_utc) do
            Admin::SupervisorWorker.new.perform({
              account_id: @account.id,
              workspace_id: Workspace.primary_workspace_display_id
            })
          end
          expect(@test_ticket.reload.tags).to be_empty
        end
      end

      context 'multiple time based conditions' do
        it 'handles multiple business hour conditions with AND logic' do
          @test_ticket.update!(status: @custom_status.status_id)
          ts_evening_utc = Time.current.utc.beginning_of_week.change(hour: 17)
          tkt_morning_utc = (Time.current.utc.beginning_of_week + 1.day).change(hour: 10).change(min: 2)
          morning_utc = (Time.current.utc.beginning_of_week + 1.day).change(hour: 11).change(min: 1)
          @test_ticket.ticket_states.update!(status_updated_at: ts_evening_utc)
          @test_ticket.update_columns(created_at: tkt_morning_utc)
          @test_supervisor_rule = create_custom_supervisor_rule(
            { name: 'add_tag', value: 'multi_time_based' },
            [{
              name: 'hours_since_custom_status',
              operator: 'greater_than',
              status_id: @custom_status.status_id,
              value: 2
            },
            {
               name: 'hours_since_custom_status',
               operator: 'less_than',
               status_id: @custom_status.status_id,
               value: 6
            },
            {
              name: 'created_at',
              operator: 'less_than',
              value: 1
            }],
            2
          )
          Timecop.freeze(morning_utc) do
            Admin::SupervisorWorker.new.perform({
              account_id: @account.id,
              workspace_id: Workspace.primary_workspace_display_id
            })
          end
          expect(@test_ticket.reload.tags.first&.name).to eq('multi_time_based')
        end

        it 'handles multiple business hour conditions with OR logic' do
          @test_ticket.update!(status: @custom_status.status_id)
          ts_evening_utc = Time.current.utc.beginning_of_week.change(hour: 17)
          tkt_morning_utc = (Time.current.utc.beginning_of_week + 1.day).change(hour: 9) # This is the only breaking condition
          morning_utc = (Time.current.utc.beginning_of_week + 1.day).change(hour: 11).change(min: 1)
          @test_ticket.ticket_states.update!(status_updated_at: ts_evening_utc)
          @test_ticket.update_columns(created_at: tkt_morning_utc)
          @test_supervisor_rule = create_custom_supervisor_rule(
            { name: 'add_tag', value: 'multi_time_based' },
            [{
              name: 'hours_since_custom_status',
              operator: 'greater_than',
              status_id: @custom_status.status_id,
              value: 2
            },
            {
              name: 'created_at',
              operator: 'less_than',
              value: 1
            }],
            2,
            'any'
          )
          Timecop.freeze(morning_utc) do
            Admin::SupervisorWorker.new.perform({
              account_id: @account.id,
              workspace_id: Workspace.primary_workspace_display_id
            })
          end
          expect(@test_ticket.reload.tags.first&.name).to eq('multi_time_based')
        end

        it 'does not add tag and handles multiple business hour conditions with OR logic' do
          @test_ticket.update!(status: @custom_status.status_id)
          ts_evening_utc = Time.current.utc.beginning_of_week.change(hour: 17)
          tkt_morning_utc = (Time.current.utc.beginning_of_week + 1.day).change(hour: 9) # This is the only breaking condition
          morning_utc = (Time.current.utc.beginning_of_week + 1.day).change(hour: 11).change(min: 1)
          @test_ticket.ticket_states.update!(status_updated_at: ts_evening_utc)
          @test_ticket.update_columns(created_at: tkt_morning_utc)
          @test_supervisor_rule = create_custom_supervisor_rule(
            { name: 'add_tag', value: 'multi_time_based' },
            [{
              name: 'hours_since_custom_status',
              operator: 'greater_than',
              status_id: @custom_status.status_id,
              value: 2
            },
            {
              name: 'created_at',
              operator: 'less_than',
              value: 1
            }],
            2,
            'any'
          )
          Timecop.freeze(morning_utc) do
            Admin::SupervisorWorker.new.perform({
              account_id: @account.id,
              workspace_id: Workspace.primary_workspace_display_id
            })
          end
          expect(@test_ticket.reload.tags.first&.name).to eq('multi_time_based')
        end
      end

      context 'conditions with both time based and non time based condition' do
        it 'evaluates mixed conditions correctly' do
          @test_ticket.update!(priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low], status: @custom_status.status_id)
          ts_evening_utc = Time.current.utc.beginning_of_week.change(hour: 17)
          tkt_morning_utc = (Time.current.utc.beginning_of_week + 1.day).change(hour: 10).change(min: 2)
          morning_utc = (Time.current.utc.beginning_of_week + 1.day).change(hour: 11).change(min: 1)
          @test_ticket.ticket_states.update!(status_updated_at: ts_evening_utc)
          @test_ticket.update_columns(created_at: tkt_morning_utc)
          @test_supervisor_rule = create_custom_supervisor_rule(
            { name: 'add_tag', value: 'mixed_conditions' },
            [{
              name: 'hours_since_custom_status',
              operator: 'greater_than',
              status_id: @custom_status.status_id,
              value: 2
            },
            {
              name: 'created_at',
              operator: 'less_than',
              value: 1
            },
            {
              name: 'priority',
              operator: 'is',
              value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]
            }],
            2
          )
          Timecop.freeze(morning_utc) do
            Admin::SupervisorWorker.new.perform({
              account_id: @account.id,
              workspace_id: Workspace.primary_workspace_display_id
            })
          end
          expect(@test_ticket.reload.tags.first&.name).to eq('mixed_conditions')
        end
      end

      context 'boundary condition cases' do
        it 'handles business hours at day boundaries' do
          morning_utc = Time.current.utc.beginning_of_week.change(hour: 9) # 9 AM
          @test_ticket.created_at = morning_utc
          @test_ticket.save(validate: false)
          @test_supervisor_rule = create_custom_supervisor_rule(
            { name: 'add_tag', value: 'day_boundary' },
            [{ name: 'created_at', operator: 'less_than', value: 1 }],
            2
          )
          Timecop.freeze(morning_utc) do
            Admin::SupervisorWorker.new.perform({
              account_id: @account.id,
              workspace_id: Workspace.primary_workspace_display_id
            })
          end
          expect(@test_ticket.reload.tags.first&.name).to eq('day_boundary')
        end

        it 'handles business hours at week boundaries' do
          @test_supervisor_rule = create_custom_supervisor_rule(
            { name: 'add_tag', value: 'weekend_boundary' },
            [{ name: 'created_at', operator: 'less_than', value: 1 }],
            2
          )
          evening_utc = (Time.current.utc.beginning_of_week + 4.days).change(hour: 16) # 4 PM on friday
          Timecop.freeze(evening_utc) do
            @test_ticket.created_at = evening_utc
            @test_ticket.save(validate: false)
            Admin::SupervisorWorker.new.perform({
              account_id: @account.id,
              workspace_id: Workspace.primary_workspace_display_id
            })
            expect(@test_ticket.reload.tags.first&.name).to eq('weekend_boundary')
          end
        end
      end
    end
  end

  it 'should perform Add Note action' do
    act_on = @account.tickets.reorder('id').first
    conds = [
      {name: 'subject', operator: 'is', value: Faker::Lorem.characters(number: 10)},
      {based_on: '1'}]
    acts = [{name: 'add_comment', comment: "<p>#{Faker::Lorem.sentence(word_count: 10)}</p><br>\r\n"}]
    rule = FactoryBot.build(
      :va_rule,
      name: Faker::Lorem.characters(number: 10),
      description: Faker::Lorem.sentence(word_count: 10),
      action_data: acts,
      filter_data: conds,
      account_id: @account.id,
      match_type: 'all',
      rule_type: Va::Config::SUPERVISOR_RULE
    )
    re = RuleEngine::Action.new(rule.action_data.first)
    rule.instance_variable_set('@action_changes', {})
    re.instance_variable_set('@external_attr', {rule: rule})

    allow_any_instance_of(Account).to receive(:er_sv_add_note?).and_return(true)
    allow_any_instance_of(Helpdesk::Note).to receive(:save_note!).and_return(true)

    begin
      RequestStore.store[:supervisor_execution] = true
      re.add_comment(act_on)
    ensure
      RequestStore.delete(:supervisor_execution)
    end

    expect(rule.instance_variable_get('@action_changes').key?(:add_comment)).to be_truthy
  end

  describe "supervisor workflow execution" do
    before_all do
      BaseRedis.del("SUPERVISOR_LAST_PROCESSED_TICKET_ID:#{@account.id}:#{Workspace.primary_workspace_display_id}")
    end

    include_examples 'supervisor workflow execution'

    describe Filter::SupervisorFilterHelpers do
      include Filter::SupervisorFilterHelpers

      let(:time_filters) { [{ name: 'created_at', operator: 'less_than', value: 4, status_id: 1 }] }
      let(:bcal) { BusinessCalendar.config }

      context '#prepare_condition_filters' do
        it 'prepares condition filters with fetched values' do
          allow(self).to receive(:fetch_filter_value).and_return(Time.zone.now)
          prepare_condition_filters(time_filters, bcal)
          expect(time_filters.first[:evaluate_on]).to eq(:ticket)
        end
      end

      context '#fetch_filter_value' do
        it 'fetches filter value when bhr_cal_present and bhr_cal_value_present' do
          allow(self).to receive(:bhr_cal_present?).and_return(true)
          allow(self).to receive(:bhr_cal_value_present?).and_return(true)
          allow(self).to receive(:filter_key).and_return('created_at_less_than_4')
          @bhrs_cal = { 1 => { 'created_at_less_than_4' => Time.zone.now } }
          expect(fetch_filter_value(time_filters.first, bcal)).to eq(@bhrs_cal[1]['created_at_less_than_4'])
        end

        it 'fetches filter value when bhr_cal_present and custom_status_filter' do
          allow(self).to receive(:bhr_cal_present?).and_return(true)
          allow(self).to receive(:custom_status_filter?).and_return(true)
          allow(self).to receive(:custom_status_filter_key).and_return('created_at_less_than_4_1')
          @bhrs_cal = { 1 => { 'created_at_less_than_4_1' => Time.zone.now } }
          expect(fetch_filter_value(time_filters.first, bcal)).to eq(@bhrs_cal[1]['created_at_less_than_4_1'])
        end

        it 'fetches filter value when bhrs_timestamp is called' do
          allow(self).to receive(:bhr_cal_present?).and_return(false)
          allow(self).to receive(:bhrs_timestamp).and_return(Time.zone.now)
          expect(fetch_filter_value(time_filters.first, bcal)).to be_a(Time)
        end
      end

      context '#bhr_cal_present?' do
        it 'returns true if bhr_cal is present' do
          @bhrs_cal = { 1 => { 'created_at_less_than_4' => Time.zone.now } }
          expect(bhr_cal_present?(1)).to be true
        end

        it 'returns false if bhr_cal is not present' do
          @bhrs_cal = {}
          expect(bhr_cal_present?(1)).to be false
        end
      end

      context '#bhr_cal_value_present?' do
        it 'returns true if bhr_cal value is present' do
          @bhrs_cal = { 1 => { 'created_at_less_than_4' => Time.zone.now } }
          expect(bhr_cal_value_present?(1, time_filters.first)).to be true
        end

        it 'returns false if bhr_cal value is not present' do
          @bhrs_cal = { 1 => {} }
          expect(bhr_cal_value_present?(1, time_filters.first)).to be false
        end
      end

      context '#filter_key' do
        it 'returns the correct filter key' do
          expect(filter_key(time_filters.first)).to eq('created_at_less_than_4')
        end
      end

      context '#custom_status_filter?' do
        it 'returns true if filter name is hours_since_custom_status' do
          filter = { name: 'hours_since_custom_status' }
          expect(custom_status_filter?(filter)).to be true
        end

        it 'returns false if filter name is not hours_since_custom_status' do
          filter = { name: 'created_at' }
          expect(custom_status_filter?(filter)).to be false
        end
      end

      context '#custom_status_filter_key' do
        it 'returns the correct custom status filter key' do
          filter = { name: 'hours_since_custom_status', operator: 'less_than', value: 4, status_id: 1 }
          expect(custom_status_filter_key(filter)).to eq('hours_since_custom_status_less_than_4_1')
        end
      end
    end

    context 'idempotency coverage' do
      it 'check if double processing does not happen for bhrs' do
        create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 2)
        @tickets_arr = []
        10.times do
          test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
          test_ticket.save
          @tickets_arr << test_ticket
        end
        @account.supervisor_rules.reload
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id, job_id: 'test_jid'})
        @tickets_arr.each do |ticket|
          expect(ticket.reload.tags&.first&.name).to be_eql("supervisor_less_than_positive")
          expect(ticket.reload.tags.count).to be_eql(1)
        end
      ensure
        @tickets_arr.each { |ticket| ticket&.destroy }
      end

      it 'check if double processing does not happen for chrs' do
        create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 3)
        @tickets_arr = []
        10.times do
          test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
          test_ticket.save
          @tickets_arr << test_ticket
        end
        @account.supervisor_rules.reload
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id, job_id: 'test_jid'})
        @tickets_arr.each do |ticket|
          expect(ticket.reload.tags&.first&.name).to be_eql("supervisor_less_than_positive")
          expect(ticket.reload.tags.count).to be_eql(1)
        end
      ensure
        @tickets_arr.each { |ticket| ticket&.destroy }
      end

      it 'validate redis content on sidekiq shutdown event' do
        allow(RecurringJobsStatus).to receive(:update_running).and_return(nil)
        allow_any_instance_of(Admin::SupervisorWorker).to receive(:send_metrics).and_raise(Sidekiq::Shutdown, "Shutting down the worker gracefully")
        test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 3)
        test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
        test_ticket.save
        @account.supervisor_rules.reload
        ws_id = Workspace.primary_workspace_display_id
        jid = 'test_jid'
        BaseRedis.set_key("SUPERVISOR_LAST_PROCESSED_TICKET_ID:#{@account.id}:#{ws_id}", {})
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
      rescue Sidekiq::Shutdown
        redis_data = BaseRedis.get_key("SUPERVISOR_LAST_PROCESSED_TICKET_ID:#{@account.id}:#{ws_id}")
        expect(redis_data).to be_eql("{\"#{jid}\":{\"#{test_sr.id}\":#{test_ticket.id}}}")
      ensure
        test_ticket&.destroy
        test_sr&.destroy
      end

      it 'validate redis content on sidekiq shutdown event should remove idempotency' do
        allow_any_instance_of(Admin::SupervisorWorker).to receive(:send_metrics).and_return(true)
        test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 3)
        test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
        test_ticket.save
        @account.supervisor_rules.reload
        ws_id = Workspace.primary_workspace_display_id
        jid = 'test_jid'
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
      rescue Sidekiq::Shutdown
        redis_data = BaseRedis.get_key("SUPERVISOR_LAST_PROCESSED_TICKET_ID:#{@account.id}:#{ws_id}")
        expect(redis_data).to be_eql(nil)
      ensure
        test_ticket&.destroy
        test_sr&.destroy
      end

      it 'validate redis content on sidekiq shutdown event should have empty hash' do
        allow_any_instance_of(Admin::SupervisorWorker).to receive(:send_metrics).and_return(true)
        test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 3)
        test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
        test_ticket.save
        @account.supervisor_rules.reload
        ws_id = Workspace.primary_workspace_display_id
        idempotency_key = "SUPERVISOR_LAST_PROCESSED_TICKET_ID:#{@account.id}:#{ws_id}"
        jid = 'test_jid'
        idempotency_hash = {}
        BaseRedis.set_key(idempotency_key, idempotency_hash.to_json)
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
      rescue Sidekiq::Shutdown
        redis_data = BaseRedis.get_key("SUPERVISOR_LAST_PROCESSED_TICKET_ID:#{@account.id}:#{ws_id}")
        expect(redis_data).to be_eql({})
      ensure
        test_ticket&.destroy
        test_sr&.destroy
        BaseRedis.del(idempotency_key)
      end

      it 'validate redis content on sidekiq shutdown event should have last processed ticket id' do
        @account.supervisor_rules.reload
        ws_id = Workspace.primary_workspace_display_id
        tags_redis_key = "SUPERVISOR_TAGS:#{@account.id}:#{ws_id}"
        BaseRedis.sadd(tags_redis_key, [1, 2])
        test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 3)
        test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
        test_ticket.save
        jid = 'test_jid'
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
      rescue Sidekiq::Shutdown
        redis_data = BaseRedis.get_key("SUPERVISOR_LAST_PROCESSED_TICKET_ID:#{@account.id}:#{ws_id}")
        expect(redis_data).to be_eql("{\"#{jid}\":{\"#{test_sr.id}\":#{test_ticket.id}}}")
      ensure
        test_ticket&.destroy
        test_sr&.destroy
        BaseRedis.del(tags_redis_key)
      end

      it 'validate redis content on sidekiq shutdown event for rule based on calendar hours' do
        @account.supervisor_rules.reload
        ws_id = Workspace.primary_workspace_display_id
        tags_redis_key = "SUPERVISOR_TAGS:#{@account.id}:#{ws_id}"
        BaseRedis.sadd(tags_redis_key, [1, 2])
        test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 1)
        test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
        test_ticket.save
        jid = 'test_jid'
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
      rescue Sidekiq::Shutdown
        redis_data = BaseRedis.get_key("SUPERVISOR_LAST_PROCESSED_TICKET_ID:#{@account.id}:#{ws_id}")
        expect(redis_data).to be_eql("{\"#{jid}\":{\"#{test_sr.id}\":#{test_ticket.id}}}")
      ensure
        test_ticket&.destroy
        test_sr&.destroy
        BaseRedis.del(tags_redis_key)
      end

      it 'validate redis content on sidekiq shutdown event for rule based on business hours' do
        @account.supervisor_rules.reload
        ws_id = Workspace.primary_workspace_display_id
        tags_redis_key = "SUPERVISOR_TAGS:#{@account.id}:#{ws_id}"
        BaseRedis.sadd(tags_redis_key, [1, 2])
        test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 2)
        test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
        test_ticket.save
        jid = 'test_jid'
        allow_any_instance_of(Helpdesk::Ticket).to receive(:business_hour).and_return(nil)
        allow_any_instance_of(BusinessCalendar).to receive(:nil?).and_return(true)
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
      rescue Sidekiq::Shutdown
        redis_data = BaseRedis.get_key("SUPERVISOR_LAST_PROCESSED_TICKET_ID:#{@account.id}:#{ws_id}")
        expect(redis_data).to be_eql("{\"#{jid}\":{\"#{test_sr.id}\":#{test_ticket.id}}}")
      ensure
        test_ticket&.destroy
        test_sr&.destroy
        BaseRedis.del(tags_redis_key)
      end

      it 'validate redis content on sidekiq shutdown event for tickets with group default business calendar' do
        @account.supervisor_rules.reload
        ws_id = Workspace.primary_workspace_display_id
        tags_redis_key = "SUPERVISOR_TAGS:#{@account.id}:#{ws_id}"
        BaseRedis.sadd(tags_redis_key, [1, 2])
        business_hours = FactoryBot.build(:business_calendars, name: "Grp business_calendar", description: Faker::Lorem.sentence(word_count: 2), account_id: @account.id)
        business_hours.save(validate: false)
        test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 2)
        test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name, business_calendar_id: business_hours.id }))
        test_ticket.save
        jid = 'test_jid'
        allow_any_instance_of(Helpdesk::Ticket).to receive(:business_hour).and_return(nil)
        allow_any_instance_of(Group).to receive(:business_calendar).and_return(business_hours)
        allow_any_instance_of(Admin::SupervisorWorker).to receive(:bhr_cal_present?).and_return(true)
        allow_any_instance_of(Admin::SupervisorWorker).to receive(:bhr_cal_value_present?).and_return(true)
        allow_any_instance_of(Admin::SupervisorWorker).to receive(:custom_status_filter?).and_return(true)
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
      rescue Sidekiq::Shutdown
        redis_data = BaseRedis.get_key("SUPERVISOR_LAST_PROCESSED_TICKET_ID:#{@account.id}:#{ws_id}")
        expect(redis_data).to be_eql("{\"#{jid}\":{\"#{test_sr.id}\":#{test_ticket.id}}}")
      ensure
        test_ticket&.destroy
        test_sr&.destroy
        business_hours&.destroy
        BaseRedis.del(tags_redis_key)
      end

      it 'validate redis content on sidekiq shutdown event for tickets without group' do
        @account.supervisor_rules.reload
        ws_id = Workspace.primary_workspace_display_id
        tags_redis_key = "SUPERVISOR_TAGS:#{@account.id}:#{ws_id}"
        BaseRedis.sadd(tags_redis_key, [1, 2])
        business_hours = FactoryBot.build(:business_calendars, name: "Grp business_calendar", description: Faker::Lorem.sentence(word_count: 2), account_id: @account.id)
        business_hours.save(validate: false)
        test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 2)
        test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name, business_calendar_id: business_hours.id }))
        test_ticket.save
        jid = 'test_jid'
        allow_any_instance_of(Helpdesk::Ticket).to receive(:business_hour).and_return(nil)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:group).and_return(nil)
        allow_any_instance_of(Group).to receive(:business_calendar).and_return(business_hours)
        allow_any_instance_of(Admin::SupervisorWorker).to receive(:bhr_cal_present?).and_return(true)
        allow_any_instance_of(Admin::SupervisorWorker).to receive(:bhr_cal_value_present?).and_return(false)
        allow_any_instance_of(Admin::SupervisorWorker).to receive(:custom_status_filter?).and_return(true)
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
      rescue Sidekiq::Shutdown
        redis_data = BaseRedis.get_key("SUPERVISOR_LAST_PROCESSED_TICKET_ID:#{@account.id}:#{ws_id}")
        expect(redis_data).to be_eql("{\"#{jid}\":{\"#{test_sr.id}\":#{test_ticket.id}}}")
      ensure
        test_ticket&.destroy
        test_sr&.destroy
        business_hours&.destroy
        BaseRedis.del(tags_redis_key)
      end

      it 'validate rule is not processed if error is thrown' do
        @account.supervisor_rules.reload
        ws_id = Workspace.primary_workspace_display_id
        tags_redis_key = "SUPERVISOR_TAGS:#{@account.id}:#{ws_id}"
        BaseRedis.sadd(tags_redis_key, [1, 2])
        test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 2)
        test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
        test_ticket.save
        jid = 'test_jid'
        allow_any_instance_of(RuleEngine::NestedCondition).to receive(:process_block).and_raise(StandardError)
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
      rescue Sidekiq::Shutdown
        expect(test_ticket.reload.tags).to be_empty
      ensure
        test_ticket&.destroy
        test_sr&.destroy
        BaseRedis.del(tags_redis_key)
      end
      it 'validate tags are not added if error is thrown' do
        @account.supervisor_rules.reload
        ws_id = Workspace.primary_workspace_display_id
        tags_redis_key = "SUPERVISOR_TAGS:#{@account.id}:#{ws_id}"
        BaseRedis.sadd(tags_redis_key, [1, 2])
        test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 2)
        test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
        test_ticket.save
        jid = 'test_jid'
        allow_any_instance_of(RuleEngine::NestedCondition).to receive(:process_block).and_return(false)
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
      rescue Sidekiq::Shutdown
        expect(test_ticket.reload.tags).to be_empty
      ensure
        test_ticket&.destroy
        test_sr&.destroy
        BaseRedis.del(tags_redis_key)
      end

      it 'validate tags if tickets has changes' do
        @account.supervisor_rules.reload
        ws_id = Workspace.primary_workspace_display_id
        tags_redis_key = "SUPERVISOR_TAGS:#{@account.id}:#{ws_id}"
        BaseRedis.sadd(tags_redis_key, [1, 2])
        test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 3)
        test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
        test_ticket.save
        jid = 'test_jid'
        allow_any_instance_of(RuleEngine::NestedCondition).to receive(:process_block).and_return(false)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:changed?).and_return(true)
        allow_any_instance_of(Helpdesk::SchemaLessTicket).to receive(:changed?).and_return(false)
        allow_any_instance_of(Flexifield).to receive(:changed?).and_return(false)
        allow_any_instance_of(Helpdesk::TicketMsValue).to receive(:changed?).and_return(false)
        allow_any_instance_of(Helpdesk::TicketAdditionalData).to receive(:changed?).and_return(false)
        allow_any_instance_of(Helpdesk::TicketTextFieldData).to receive(:changed?).and_return(false)
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
      rescue Sidekiq::Shutdown
        expect(test_ticket.reload.tags).to be_empty
      ensure
        test_ticket&.destroy
        test_sr&.destroy
        BaseRedis.del(tags_redis_key)
      end

      it 'validate tags if schemaless ticket has changes' do
        @account.supervisor_rules.reload
        ws_id = Workspace.primary_workspace_display_id
        tags_redis_key = "SUPERVISOR_TAGS:#{@account.id}:#{ws_id}"
        BaseRedis.sadd(tags_redis_key, [1, 2])
        test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 3)
        test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
        test_ticket.save
        jid = 'test_jid'
        allow_any_instance_of(RuleEngine::NestedCondition).to receive(:process_block).and_return(false)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:changed?).and_return(false)
        allow_any_instance_of(Helpdesk::SchemaLessTicket).to receive(:changed?).and_return(true)
        allow_any_instance_of(Flexifield).to receive(:changed?).and_return(false)
        allow_any_instance_of(Helpdesk::TicketMsValue).to receive(:changed?).and_return(false)
        allow_any_instance_of(Helpdesk::TicketAdditionalData).to receive(:changed?).and_return(false)
        allow_any_instance_of(Helpdesk::TicketTextFieldData).to receive(:changed?).and_return(false)
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
      rescue Sidekiq::Shutdown
        expect(test_ticket.reload.tags).to be_empty
      ensure
        test_ticket&.destroy
        test_sr&.destroy
        BaseRedis.del(tags_redis_key)
      end

      it 'validate tags if flexifield has changes' do
        @account.supervisor_rules.reload
        ws_id = Workspace.primary_workspace_display_id
        tags_redis_key = "SUPERVISOR_TAGS:#{@account.id}:#{ws_id}"
        BaseRedis.sadd(tags_redis_key, [1, 2])
        test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 3)
        test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
        test_ticket.save
        jid = 'test_jid'
        allow_any_instance_of(RuleEngine::NestedCondition).to receive(:process_block).and_return(false)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:changed?).and_return(false)
        allow_any_instance_of(Helpdesk::SchemaLessTicket).to receive(:changed?).and_return(false)
        allow_any_instance_of(Flexifield).to receive(:changed?).and_return(true)
        allow_any_instance_of(Helpdesk::TicketMsValue).to receive(:changed?).and_return(false)
        allow_any_instance_of(Helpdesk::TicketAdditionalData).to receive(:changed?).and_return(false)
        allow_any_instance_of(Helpdesk::TicketTextFieldData).to receive(:changed?).and_return(false)
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
      rescue Sidekiq::Shutdown
        expect(test_ticket.reload.tags).to be_empty
      ensure
        test_ticket&.destroy
        test_sr&.destroy
        BaseRedis.del(tags_redis_key)
      end

      it 'validate tags if TicketMsValue has changes' do
        @account.supervisor_rules.reload
        ws_id = Workspace.primary_workspace_display_id
        tags_redis_key = "SUPERVISOR_TAGS:#{@account.id}:#{ws_id}"
        BaseRedis.sadd(tags_redis_key, [1, 2])
        test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 3)
        test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
        test_ticket.save
        jid = 'test_jid'
        allow_any_instance_of(RuleEngine::NestedCondition).to receive(:process_block).and_return(false)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:changed?).and_return(false)
        allow_any_instance_of(Helpdesk::SchemaLessTicket).to receive(:changed?).and_return(false)
        allow_any_instance_of(Flexifield).to receive(:changed?).and_return(false)
        allow_any_instance_of(Helpdesk::TicketMsValue).to receive(:changed?).and_return(true)
        allow_any_instance_of(Helpdesk::TicketAdditionalData).to receive(:changed?).and_return(false)
        allow_any_instance_of(Helpdesk::TicketTextFieldData).to receive(:changed?).and_return(false)
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
      rescue Sidekiq::Shutdown
        expect(test_ticket.reload.tags).to be_empty
      ensure
        test_ticket&.destroy
        test_sr&.destroy
        BaseRedis.del(tags_redis_key)
      end

      it 'validate tags if TicketAdditionalData has changes' do
        @account.supervisor_rules.reload
        ws_id = Workspace.primary_workspace_display_id
        tags_redis_key = "SUPERVISOR_TAGS:#{@account.id}:#{ws_id}"
        BaseRedis.sadd(tags_redis_key, [1, 2])
        test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 3)
        test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
        test_ticket.save
        jid = 'test_jid'
        allow_any_instance_of(RuleEngine::NestedCondition).to receive(:process_block).and_return(false)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:changed?).and_return(false)
        allow_any_instance_of(Helpdesk::SchemaLessTicket).to receive(:changed?).and_return(false)
        allow_any_instance_of(Flexifield).to receive(:changed?).and_return(false)
        allow_any_instance_of(Helpdesk::TicketMsValue).to receive(:changed?).and_return(false)
        allow_any_instance_of(Helpdesk::TicketAdditionalData).to receive(:changed?).and_return(true)
        allow_any_instance_of(Helpdesk::TicketTextFieldData).to receive(:changed?).and_return(false)
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
      rescue Sidekiq::Shutdown
        expect(test_ticket.reload.tags).to be_empty
      ensure
        test_ticket&.destroy
        test_sr&.destroy
        BaseRedis.del(tags_redis_key)
      end

      it 'validate tags if TicketTextFieldData has changes' do
        @account.supervisor_rules.reload
        ws_id = Workspace.primary_workspace_display_id
        tags_redis_key = "SUPERVISOR_TAGS:#{@account.id}:#{ws_id}"
        BaseRedis.sadd(tags_redis_key, [1, 2])
        test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 3)
        test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
        test_ticket.save
        jid = 'test_jid'
        allow_any_instance_of(RuleEngine::NestedCondition).to receive(:process_block).and_return(false)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:changed?).and_return(false)
        allow_any_instance_of(Helpdesk::SchemaLessTicket).to receive(:changed?).and_return(false)
        allow_any_instance_of(Flexifield).to receive(:changed?).and_return(false)
        allow_any_instance_of(Helpdesk::TicketMsValue).to receive(:changed?).and_return(false)
        allow_any_instance_of(Helpdesk::TicketAdditionalData).to receive(:changed?).and_return(false)
        allow_any_instance_of(Helpdesk::TicketTextFieldData).to receive(:changed?).and_return(true)
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
      rescue Sidekiq::Shutdown
        expect(test_ticket.reload.tags).to be_empty
      ensure
        test_ticket&.destroy
        test_sr&.destroy
        BaseRedis.del(tags_redis_key)
      end

      it 'validate redis content on sidekiq shutdown for calendar hours rule' do
        @account.supervisor_rules.reload
        ws_id = Workspace.primary_workspace_display_id
        tags_redis_key = "SUPERVISOR_TAGS:#{@account.id}:#{ws_id}"
        BaseRedis.sadd(tags_redis_key, [1, 2])
        $redis_others.set(:supervisor_negation, true)
        test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 1)
        test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
        test_ticket.save
        jid = 'test_jid'
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
      rescue Sidekiq::Shutdown
        redis_data = BaseRedis.get_key("SUPERVISOR_LAST_PROCESSED_TICKET_ID:#{@account.id}:#{ws_id}")
        expect(redis_data).to be_eql("{\"#{jid}\":{\"#{test_sr.id}\":#{test_ticket.id}}}")
      ensure
        test_ticket&.destroy
        test_sr&.destroy
        BaseRedis.del(tags_redis_key)
        $redis_others.del(:supervisor_negation, false)
      end

      it 'validate redis content on sidekiq shutdown event without supervisor negation' do
        @account.supervisor_rules.reload
        ws_id = Workspace.primary_workspace_display_id
        tags_redis_key = "SUPERVISOR_TAGS:#{@account.id}:#{ws_id}"
        BaseRedis.sadd(tags_redis_key, [1, 2])
        $redis_others.set(:supervisor_negation, false)
        test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 1)
        test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
        test_ticket.save
        test_ticket.created_at = 3.business_hours.ago.to_fs(:db)
        jid = 'test_jid'
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
      rescue Sidekiq::Shutdown
        redis_data = BaseRedis.get_key("SUPERVISOR_LAST_PROCESSED_TICKET_ID:#{@account.id}:#{ws_id}")
        expect(redis_data).to be_eql("{\"#{jid}\":{\"#{test_sr.id}\":#{test_ticket.id}}}")
      ensure
        test_ticket&.destroy
        test_sr&.destroy
        BaseRedis.del(tags_redis_key)
        $redis_others.del(:supervisor_negation)
      end

      it 'double processing should happen when different jid is enqueued' do
        test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 2)
        test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
        test_ticket.save
        @account.supervisor_rules.reload
        ws_id = Workspace.primary_workspace_display_id
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: 'test_jid'})
      rescue Sidekiq::Shutdown
        begin
          expect(test_ticket.reload.tags.count).to be_eql(1)
          Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: 'test_jid_2'})
        rescue Sidekiq::Shutdown
          expect(test_ticket.reload.tags.count).to be_eql(2)
        end
      ensure
        test_ticket&.destroy
        test_sr&.destroy
      end

      it 'validate last process ticket id should be in cache' do
        @account.supervisor_rules.reload
        ws_id = Workspace.primary_workspace_display_id
        idempotency_key = "SUPERVISOR_LAST_PROCESSED_TICKET_ID:#{@account.id}:#{ws_id}"
        test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 3)
        test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
        test_ticket.save
        jid = 'test_jid'
        idempotency_hash = {}
        idempotency_hash[jid] = {}
        idempotency_hash[jid][test_sr.id] = test_ticket.id
        BaseRedis.set_key(idempotency_key, idempotency_hash.to_json)
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
      rescue Sidekiq::Shutdown
        redis_data = BaseRedis.get_key("SUPERVISOR_LAST_PROCESSED_TICKET_ID:#{@account.id}:#{ws_id}")
        expect(redis_data).to be_eql("{\"#{jid}\":{\"#{test_sr.id}\":#{test_ticket.id}}}")
      ensure
        test_ticket&.destroy
        test_sr&.destroy
        BaseRedis.del(idempotency_key)
      end

      it 'validate last process ticket id exist for current jid' do
        @account.supervisor_rules.reload
        ws_id = Workspace.primary_workspace_display_id
        idempotency_key = "SUPERVISOR_LAST_PROCESSED_TICKET_ID:#{@account.id}:#{ws_id}"
        test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 3)
        test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
        test_ticket.save
        jid = 'test_jid'
        jid2 = 'test_jid_2'
        idempotency_hash = {}
        idempotency_hash[jid2] = {}
        idempotency_hash[jid2][test_sr.id] = test_ticket.id
        BaseRedis.set_key(idempotency_key, idempotency_hash.to_json)
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
      rescue Sidekiq::Shutdown
        redis_data = BaseRedis.get_key("SUPERVISOR_LAST_PROCESSED_TICKET_ID:#{@account.id}:#{ws_id}")
        expect(redis_data).to be_eql("{\"#{jid}\":{\"#{test_sr.id}\":#{test_ticket.id}}}")
      ensure
        test_ticket&.destroy
        test_sr&.destroy
        BaseRedis.del(idempotency_key)
      end

      it 'double processing does not happen when same jid is enqueued twice' do
        allow_any_instance_of(Admin::SupervisorWorker).to receive(:send_metrics).and_raise(Sidekiq::Shutdown, "Shutting down the worker gracefully")
        test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 3)
        test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
        test_ticket.save
        @account.supervisor_rules.reload
        ws_id = Workspace.primary_workspace_display_id
        jid = 'test_jid'
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
      rescue Sidekiq::Shutdown
        begin
          Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: jid})
        rescue Sidekiq::Shutdown
          expect(test_ticket.reload.tags.count).to be_eql(1)
        end
      ensure
        test_ticket&.destroy
        test_sr&.destroy
      end

      it 'double processing should happen when different jid is enqueued' do
        test_sr = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 2)
        test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{@ticket_single_lookup.name}" => @user_id }}, create_group(@account, { name: Faker::Name.name }))
        test_ticket.save
        @account.supervisor_rules.reload
        ws_id = Workspace.primary_workspace_display_id
        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: 'test_jid'})
      rescue Sidekiq::Shutdown
        begin
          expect(test_ticket.reload.tags.count).to be_eql(1)
          Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id, job_id: 'test_jid_2'})
        rescue Sidekiq::Shutdown
          expect(test_ticket.reload.tags.count).to be_eql(2)
        end
      ensure
        test_ticket&.destroy
        test_sr&.destroy
      end
    end

    context 'edge case coverage' do
      it 'logs the error for fetch_last_processed_ticket_id' do
        rule = create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 2)
        redis_key = Redis::RedisKeys.multi_key(:supervisor_last_processed_ticket_id, Account.current.id, Workspace.current.id)
        BaseRedis.set_key(redis_key, {})
        allow(BaseRedis).to receive(:get_key).and_raise("Simulated error")
        expect(Rails.logger).to receive(:error).with("[SUPERVISOR] Unable to fetch the last processed ticket id from redis : #{Account.current&.id}")
        Admin::SupervisorWorker.new.send(:fetch_last_processed_ticket_id, rule.id, 'test_jid')
      end

      it 'logs the error for preserve_context' do
        create_custom_supervisor_rule({name: "add_tag", value: "supervisor_less_than_positive"}, [{name: "created_at", operator: "less_than", value: 4}], _based_on = 2)
        allow(BaseRedis).to receive(:get_key).and_raise("Simulated error")
        expect(Rails.logger).to receive(:error).with("[SUPERVISOR] Unable to save context on sidekiq shutdown for account : #{Account.current&.id}")
        Admin::SupervisorWorker.new.send(:preserve_context, Sidekiq::Shutdown.new)
      end
    end
  end

  describe ' :MSP scenarios: ', account_mode: :msp do

    before(:each) do
      @account.make_current
      Workspace.primary_workspace.make_current if Workspace.primary_workspace
      Admin::SupervisorWorker.clear
      @test_supervisor_rule = nil
      @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN})
      tickets = @account.tickets.where(id: @test_ticket.id)
      allow_any_instance_of(Account).to receive(:tickets).and_return(tickets)
    end

    it 'Should update ticket if ticket workspace matches the condition' do
      new_ws = create_workspaces
      ws_display_id = new_ws.display_id
      @account.clear_workspaces_from_cache # ensure new workspace is in cache so set_ticket_type sees a Workspace, not Account
      memo_key = :"@current_workspace_#{ws_display_id}"
      @account.remove_instance_variable(memo_key) if @account.instance_variable_defined?(memo_key)
      new_ws.make_current
      @test_ticket.workspace_id = ws_display_id
      @test_ticket.save

      @account.clear_ticket_fields_from_cache
      text_field = create_custom_text_field
      @account.clear_all_ticket_custom_fields
      @test_ticket.update("#{text_field.name}" => 'test_custom_txt_field')

      filter_data = [{name: "workspace_id", operator: "includes_any", value: [ws_display_id], evaluate_on: 'ticket'}, {name: text_field.name, field_type: text_field.field_type, operator: "is", value: 'test_custom_txt_field', evaluate_on: 'ticket'}]
      action_data = {name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]}
      @test_supervisor_rule = create_custom_supervisor_rule(action_data, filter_data, 1, "all", ws_display_id)
      @account.supervisor_rules.reload

      conditions = @test_supervisor_rule.filter_query
      joins = @test_supervisor_rule.get_joins(["#{conditions[0]}"])
      expect(joins).to be_eql([VaRule::JOINS_HASH[:helpdesk_ticket_text_field_data]])
      expect(conditions).to be_eql(["helpdesk_tickets.workspace_id IN (?) and JSON_EXTRACT(helpdesk_ticket_text_field_data.text_blob,'$.#{text_field.prefered_ff_col}') = ?", [ws_display_id], 'test_custom_txt_field'])
      Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_display_id})
      expect(@test_ticket.reload.priority).to be_eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
    end

    context ' :contact fields: ' do

      before(:each) do
        @requester = add_new_user(@account)
        @test_ticket.requester_id = @requester.id
        @test_ticket.save!
        @account.clear_ticket_fields_from_cache
        @text_field = create_custom_text_field
        @account.clear_all_ticket_custom_fields
        @test_ticket.update("#{@text_field.name}" => 'test_custom_txt_field')
      end

      it 'should update ticket when a contact vip_user field matches the condition' do
        @requester.vip_user = true
        @requester.save!

        filter_data = [{name: "vip_user", operator: "selected", evaluate_on: "requester"}, {name: @text_field.name, field_type: @text_field.field_type, operator: "is", value: 'test_custom_txt_field', evaluate_on: 'ticket'}]
        action_data = {name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]}
        @test_supervisor_rule = create_custom_supervisor_rule(action_data, filter_data)
        @account.supervisor_rules.reload

        conditions = @test_supervisor_rule.filter_query
        joins = @test_supervisor_rule.get_joins(["#{conditions[0]}"])

        expect(joins).to be_eql([VaRule::JOINS_HASH[:users] + VaRule::JOINS_HASH[:helpdesk_ticket_text_field_data]])
        expect(conditions).to be_eql([ "users.vip_user = 1 and JSON_EXTRACT(helpdesk_ticket_text_field_data.text_blob,'$.#{@text_field.prefered_ff_col}') = ?", 'test_custom_txt_field'])

        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
        expect(@test_ticket.reload.priority).to be_eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
      end

      it 'should update ticket when a contact time_zone field matches the condition' do
        @requester.time_zone = 'Chennai'
        @requester.save!

        filter_data = [{name: "time_zone", operator: "includes_any", value: ['Chennai'], evaluate_on: "requester"}, {name: @text_field.name, field_type: @text_field.field_type, operator: "is", value: 'test_custom_txt_field', evaluate_on: 'ticket'}]
        action_data = {name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]}
        @test_supervisor_rule = create_custom_supervisor_rule(action_data, filter_data)
        @account.supervisor_rules.reload

        conditions = @test_supervisor_rule.filter_query
        joins = @test_supervisor_rule.get_joins(["#{conditions[0]}"])
        expect(joins).to be_eql([VaRule::JOINS_HASH[:users] + VaRule::JOINS_HASH[:helpdesk_ticket_text_field_data]])
        expect(conditions).to be_eql([ "users.time_zone IN (?) and JSON_EXTRACT(helpdesk_ticket_text_field_data.text_blob,'$.#{@text_field.prefered_ff_col}') = ?", ['Chennai'], 'test_custom_txt_field' ])

        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
        expect(@test_ticket.reload.priority).to be_eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
      end

      it 'should update ticket when a contact language field matches the condition' do
        @requester.language = 'en'
        @requester.save!

        filter_data = [{name: "language", operator: "includes_any", value: ['en'], evaluate_on: "requester"}, {name: @text_field.name, field_type: @text_field.field_type, operator: "is", value: 'test_custom_txt_field', evaluate_on: 'ticket'}]
        action_data = {name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]}
        @test_supervisor_rule = create_custom_supervisor_rule(action_data, filter_data)
        @account.supervisor_rules.reload

        conditions = @test_supervisor_rule.filter_query
        joins = @test_supervisor_rule.get_joins(["#{conditions[0]}"])
        expect(joins).to be_eql([VaRule::JOINS_HASH[:users] + VaRule::JOINS_HASH[:helpdesk_ticket_text_field_data]])
        expect(conditions).to be_eql(["users.language IN (?) and JSON_EXTRACT(helpdesk_ticket_text_field_data.text_blob,'$.#{@text_field.prefered_ff_col}') = ?", ['en'], 'test_custom_txt_field'])

        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
        expect(@test_ticket.reload.priority).to be_eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
      end

      it 'should update ticket when a contact location matches the condition' do
        ws_id = Workspace.primary_workspace_display_id
        loc_id = @account.cmdb_locations.find_by(workspace_id: ws_id).id
        @requester.location_id = loc_id
        @requester.save!

        filter_data = [{name: "location", operator: "includes_any", value: [loc_id], evaluate_on: "requester"}, {name: @text_field.name, field_type: @text_field.field_type, operator: "is", value: 'test_custom_txt_field', evaluate_on: 'ticket'}]
        action_data = {name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]}
        @test_supervisor_rule = create_custom_supervisor_rule(action_data, filter_data)
        @account.supervisor_rules.reload

        conditions = @test_supervisor_rule.filter_query
        joins = @test_supervisor_rule.get_joins(["#{conditions[0]}"])
        expect(joins).to be_eql([VaRule::JOINS_HASH[:users] + VaRule::JOINS_HASH[:helpdesk_ticket_text_field_data]])
        expect(conditions).to be_eql(["users.location_id IN (?) and JSON_EXTRACT(helpdesk_ticket_text_field_data.text_blob,'$.#{@text_field.prefered_ff_col}') = ?", [loc_id], 'test_custom_txt_field'])

        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: ws_id})
        expect(@test_ticket.reload.priority).to be_eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
      end

      it 'should update ticket when contact custom field matches the condition' do
        custom_field = create_contact_field(cf_params(type: "boolean", field_type: "custom_checkbox", label: 'Test checkbox'))
        field_name = custom_field.name
        @requester.custom_field = {"#{field_name}": true}
        @requester.save!

        filter_data = [{name: field_name, operator: "selected", evaluate_on: "requester", field_type: custom_field.field_type}, {name: @text_field.name, field_type: @text_field.field_type, operator: "is", value: 'test_custom_txt_field', evaluate_on: 'ticket'}]
        action_data = {name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]}
        @test_supervisor_rule = create_custom_supervisor_rule(action_data, filter_data)
        @account.supervisor_rules.reload

        conditions = @test_supervisor_rule.filter_query
        joins = @test_supervisor_rule.get_joins(["#{conditions[0]}"])
        expect(joins).to be_eql([VaRule::JOINS_HASH[:helpdesk_ticket_text_field_data] + VaRule::JOINS_HASH[:contact_field_data]])
        expect(conditions).to be_eql(["contact_field_data.#{custom_field.column_name} = 1 and JSON_EXTRACT(helpdesk_ticket_text_field_data.text_blob,'$.#{@text_field.prefered_ff_col}') = ?", 'test_custom_txt_field'])

        Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
        expect(@test_ticket.reload.priority).to be_eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
      end
    end

    context ' :client fields: ' do

      before(:each) do
        workspace_form_setup
        create_custom_field(:boolean)
        workspace = create_workspaces
        @client = build_client(workspace)
        allow(Client).to receive(:find_by).and_return(@client)
      end

      after(:each) do
        @account.clear_workspace_form_from_cache
      end

      def workspace_form_setup
        @account.workspace_form.destroy if @account.workspace_form
        workspace_form = @account.build_workspace_form(name: 'Workspace Form'.freeze, fields: FormService::ClientFields.get_default_fields)
        workspace_form.save!
      end

      def form
        @account.workspace_form_from_cache
      end

      def field_class
        WorkspaceFormField
      end
    end
  end

  describe 'Admin::SupervisorWorker private methods coverage' do
    let(:worker) { Admin::SupervisorWorker.new }
    let(:rule) { double('SupervisorRule', id: 123) }

    describe '#process_rule_if_conditions_met' do
      it 'calls process_rule when workspace_conditions_met? returns true' do
        allow(worker).to receive(:workspace_conditions_met?).with(rule).and_return(true)
        expect(worker).to receive(:process_rule).with(rule, anything)
        worker.send(:process_rule_if_conditions_met, rule)
      end

      it 'calls log_skipped_workspace when workspace_conditions_met? returns false' do
        allow(worker).to receive(:workspace_conditions_met?).with(rule).and_return(false)
        expect(worker).to receive(:log_skipped_workspace).with(rule)
        worker.send(:process_rule_if_conditions_met, rule)
      end

      it 'rescues and logs error if process_rule raises' do
        allow(worker).to receive(:workspace_conditions_met?).with(rule).and_return(true)
        allow(worker).to receive(:process_rule).and_raise(StandardError, "test error")
        expect { worker.send(:process_rule_if_conditions_met, rule) }.not_to raise_error
      end
    end

    describe '#workspace_conditions_met?' do
      it 'returns true if evaluate_ws_conditions? is false' do
        allow(WorkspaceStrategies::Helpers::SupervisorRules).to receive(:fetch).and_return(false)
        expect(worker.send(:workspace_conditions_met?, rule)).to eq(true)
      end

      it 'calls evaluate_workspace_conditions! if evaluate_ws_conditions? is true' do
        allow(WorkspaceStrategies::Helpers::SupervisorRules).to receive(:fetch).and_return(true)
        expect(worker).to receive(:evaluate_workspace_conditions!).with(rule)
        worker.send(:workspace_conditions_met?, rule) rescue nil
      end
    end

    describe '#log_skipped_workspace' do
      it 'logs skipped workspace with FsLogger.supervisor' do
        allow(Account).to receive(:current).and_return(double(id: 1))
        allow(Workspace).to receive(:current).and_return(double(id: 2))
        expect(FsLogger).to receive(:supervisor).with(/jid=.*aid=1, wid=2, srid=123/)
        worker.send(:log_skipped_workspace, rule)
      end

      it 'logs skipped workspace with FsLogger.supervisor when current account is nil' do
        allow(Account).to receive(:current).and_return(nil)
        allow(Workspace).to receive(:current).and_return(double(id: 2))
        expect(FsLogger).to receive(:supervisor).with(/jid=.*aid=, wid=2, srid=123/)
        worker.send(:log_skipped_workspace, rule)
      end

      it 'logs skipped workspace with FsLogger.supervisor when current workspace is nil' do
        allow(Account).to receive(:current).and_return(double(id: 1))
        allow(Workspace).to receive(:current).and_return(nil)
        expect(FsLogger).to receive(:supervisor).with(/jid=.*aid=1, wid=, srid=123/)
        worker.send(:log_skipped_workspace, rule)
      end
    end
  end

  it 'should return only active workspaces when account is msp', account_mode: :msp do
    inactive_ws = create_workspaces({state: Workspace::WORKSPACE_STATE[:inactive]})
    scoper = Admin::SupervisorScheduler.new.send(:ws_scoper, @account)
    expect(scoper.map(&:id)).not_to include(inactive_ws.id)
  end

  it 'should return active and inactive workspaces when account is not msp' do
    inactive_ws = create_workspaces({state: Workspace::WORKSPACE_STATE[:inactive]})
    scoper = Admin::SupervisorScheduler.new.send(:ws_scoper, @account)
    expect(scoper.map(&:id)).to include(inactive_ws.id)
  end

  it 'should return active and inactive workspaces for other schedulers', account_mode: :msp do
    inactive_ws = create_workspaces({state: Workspace::WORKSPACE_STATE[:inactive]})
    scoper = Admin::SlaScheduler.new.send(:ws_scoper, @account)
    expect(scoper.map(&:id)).to include(inactive_ws.id)
  end

  it 'should skip job enqueue when can_skip_job_enqueue? returns true' do
    allow(RecurringJobsStatus).to receive(:can_skip_job_enqueue?).and_return(true)
    allow(Admin::JobScheduler).to receive(:ws_specific_enqueue?).and_return(true)
    obj = Admin::SupervisorScheduler.new
    obj.perform({ subscription_type: :trial })
    expect(Admin::TrialSupervisorWorker.jobs.size).to eq(0)
  end

  it 'should enqueue supervisorworker job when can_skip_job_enqueue? returns false' do
    Admin::TrialSupervisorWorker.clear
    allow(RecurringJobsStatus).to receive(:can_skip_job_enqueue?).and_return(false)
    allow(Admin::JobScheduler).to receive(:ws_specific_enqueue?).and_return(true)
    obj = Admin::SupervisorScheduler.new
    obj.perform({ subscription_type: :trial })
    expect(Admin::TrialSupervisorWorker.jobs.size).not_to eq(0)
  end

  it 'should enqueue supervisorworker job when can_skip_job_enqueue? returns false due to error' do
    Admin::TrialSupervisorWorker.clear
    allow(RecurringJobsStatus).to receive(:run_on_primary_with_transaction).and_raise(StandardError, 'error')
    allow(Admin::JobScheduler).to receive(:ws_specific_enqueue?).and_return(true)
    obj = Admin::SupervisorScheduler.new
    obj.perform({ subscription_type: :trial })
    expect(Admin::TrialSupervisorWorker.jobs.size).not_to eq(0)
  end
end
