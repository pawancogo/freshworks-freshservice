# frozen_string_literal: false

require 'spec_helper'

describe Workflow::FunctionalDataUtil do
  include TicketHelper
  include Workflow::FunctionalDataUtil
  include WorkflowsHelper
  include Itil::ItilModuleHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Itil::ReleaseHelper
  include Itil::ApprovalHelper
  include WorkspaceHelper
  include Workflow::FunctionalNodesUtil
  include Va::Util

  let(:dummy_class) do
    Class.new do
      include Workflow::FunctionalNodesUtil
      include Workflow::FunctionalDataUtil
      include Va::Util
    end
  end

  let(:util) { dummy_class.new }
  let(:workflow_id) { Random.rand(1000) }
  let(:job_id) { SecureRandom.uuid }

  before(:each) do
    @account.reload
    @account.make_current
    @test_object = Object.new.extend(Workflow::FunctionalDataUtil)
    allow(@test_object).to receive(:map_class).and_return('ticket')
    @ticket = create_ticket
    @task = create_task({ taskable_id: @ticket.id, taskable_type: Helpdesk::Ticket.name })
    @user = add_new_user(Account.current)
    allow(Current).to receive(:wf_jid).and_return(job_id)
    Account.current.agents.first.user.make_current
    allow_any_instance_of(Account).to receive(:er_wf_execution_job_id?).and_return(true)
  end
  before_all do
    @evaluate_on = create_ticket({status: 2, display_id: 10 })
  end

  context 'Store context data' do

    it 'should return old store data with new key' do
      @evaluate_on = Account.current.tickets.first
      params = {app_name: 'okta_-_orch', config: {'storeData' => [{'organization_url' => 'url', 'api_token' => 'key', 'account_name' => 'config'}]}, account_id: Account.current.id}
      Workflow::SeedOrchWfWorker.new.perform(params)
      Account.current.workflows.reload
      workflow = Account.current.workflows.last
      older_key = Itil::RedisKeys::WF_JID % {account_id: Account.current.id, mod: @evaluate_on.class.name, mod_id: @evaluate_on.display_id}
      BaseRedis.set_key(older_key, older_key)
      load_job_id(@evaluate_on, workflow.id)
      new_key_value = BaseRedis.get_key(job_id_redis_key_new(@evaluate_on, workflow.id))
      expect(new_key_value).to eq(older_key)
      workflow.destroy
    end

    it 'should return old redis key to store data when older key has value' do
      params = {app_name: 'okta_-_orch', config: {'storeData' => [{'organization_url' => 'url', 'api_token' => 'key', 'account_name' => 'config'}]}, account_id: Account.current.id}
      Workflow::SeedOrchWfWorker.new.perform(params)
      Account.current.workflows.reload
      workflow = Account.current.workflows.last
      older_key = Itil::RedisKeys::WF_JID % {account_id: Account.current.id, mod: @evaluate_on.class.name, mod_id: @evaluate_on.display_id}
      BaseRedis.set_key(older_key, older_key)
      redis_key = load_job_id(@evaluate_on, workflow.id)
      expect(redis_key).to eq(older_key)
      workflow.destroy
    end

    it 'should do successful marshal dump when er_wf_execution_job_id flag is disabled' do
      allow_any_instance_of(Account).to receive(:er_wf_execution_job_id?).and_return(false)
      file_name = SecureRandom.uuid
      @evaluate_on.instance_variable_set(:@workflow_meta, nested_json_response)
      @evaluate_on.instance_variable_set(:@current_iteration, 0)
      @execution_job_id = file_name
      allow(@test_object).to receive(:store_job_id).and_return(true)
      allow_any_instance_of(Account).to receive(:er_subflows?).and_return(false)
      allow(CloudAdapter::Storage).to receive(:store).and_return(true)
      allow(BaseRedis).to receive(:set_key_and_expiry).with(
        "CONTEXT_VALIDATION::10:",
        true,
        20.minutes.to_i
      ).and_return(true)
      store_context_data(@evaluate_on)
      expect(CloudAdapter::Storage).to have_received(:store)
      expect(BaseRedis).to have_received(:set_key_and_expiry)
    end

    it 'should raise error when execution_job_id is nil and er_wf_execution_job_id flag is disabled' do
      allow_any_instance_of(Account).to receive(:er_wf_execution_job_id?).and_return(false)
      @execution_job_id = nil
      expect { store_context_data(@evaluate_on) }.to raise_error(Exception, 'execution_job_id is nil')
    end

    it 'should do successful marshal dump when er_wf_execution_job_id flag is enabled' do
      allow(Rails.logger).to receive(:info)
      file_name = SecureRandom.uuid
      @evaluate_on.instance_variable_set(:@workflow_meta, JSON.parse(nested_json_response))
      @evaluate_on.instance_variable_set(:@current_iteration, 0)
      allow_any_instance_of(Account).to receive(:er_wf_execution_job_id?).and_return(true)
      allow_any_instance_of(Account).to receive(:er_subflows?).and_return(false)
      allow_any_instance_of(Workflow::ExecutionJobTracker).to receive(:load_job_id).and_return(file_name)
      allow(CloudAdapter::Storage).to receive(:store).and_return(true)
      allow(BaseRedis).to receive(:set_key_and_expiry).and_return(true)
      store_context_data(@evaluate_on)
      expect(CloudAdapter::Storage).to have_received(:store)
      expect(BaseRedis).to have_received(:set_key_and_expiry)
    end

    it 'should do throw error while marshal dump when er_wf_execution_job_id flag is disabled' do
      file_name = SecureRandom.uuid
      allow_any_instance_of(Account).to receive(:er_wf_execution_job_id?).and_return(false)
      @evaluate_on.instance_variable_set(:@workflow_meta, {data: {data: Time.zone.parse('1/1/0021')}})
      @execution_job_id = file_name
      allow(@test_object).to receive(:store_job_id).and_return(true)
      result = store_context_data(@evaluate_on)
      expect(result).to eq(true)
    end

    it 'should do throw error while marshal dump when er_wf_execution_job_id flag is enabled' do
      file_name = SecureRandom.uuid
      @evaluate_on.instance_variable_set(:@workflow_meta, {data: {data: Time.zone.parse('1/1/0021')}})
      allow_any_instance_of(Account).to receive(:er_wf_execution_job_id?).and_return(true)
      allow_any_instance_of(Workflow::ExecutionJobTracker).to receive(:load_job_id).and_return(file_name)
      result = store_context_data(@evaluate_on)
      expect(result).to eq(true)
    end
  end

  context 'functional data util method resolve placeholders for custom fields' do
    let(:users) { (1..(@users_count || 2)).inject([]) { |result| result << add_new_user(@account) } }
    let(:service_request) do
      create_ticket(ticket_type: 'Service Request')
    end
    let(:service_request_approval) do
      create_service_request_approval(approvable: service_request,
                                      member_id: users.first.id, delegatee_id: users.last.id
                                      )
    end

    before(:each) do
      service_request
      service_request_approval
    end

    it 'should resolve approver id and email' do
      service_request_approval.update({ approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] })
      service_request.set_approval_status(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], service_request_approval)
      evaluate_on = @account.tickets.last
      user = users.first
      approver_name = @test_object.resolved_node_data(evaluate_on, "{{approval.last_approver_name}}")
      expect(user&.name).to eq(approver_name)
      approver_id = @test_object.resolved_node_data(evaluate_on, "{{approval.last_approver.id}}")
      expect(user&.id.to_s).to eq(approver_id)
      approver_email = @test_object.resolved_node_data(evaluate_on, "{{approval.last_approver.email}}")
      expect(user.email).to eq(approver_email)
    end
  end

  context 'resolve placeholders' do
    it 'should resolve reporting manager placeholders' do
      user = add_new_user(@account)
      reporting_manager = add_new_user(@account)
      user.reporting_manager_id = reporting_manager.id
      user.save!
      evaluate_on = create_ticket({requester_id: user.id})
      reporting_manager_email = @test_object.resolved_node_data(evaluate_on, "{{ticket.actual_requester.reporting_manager.email}}")
      expect(reporting_manager.email).to eq(reporting_manager_email)
    end

    it 'should resolve department head placeholders' do
      department = create_itil_department
      user = add_new_user(@account)
      department_head = add_new_user(@account, { active: true, department_head: true })
      department.add_members([user.id, department_head.id])
      department.head_id = department_head.id
      department.save!
      evaluate_on = create_ticket(subject: "Department ticket", requester_id: user.id, department_id: department.id )
      department_head_email = @test_object.resolved_node_data(evaluate_on, "{{ticket.department_head.email}}")
      expect(department_head.email).to eq(department_head_email)
    end

    it 'should resolve subject placeholders' do
      user = add_new_user(@account)
      evaluate_on = create_ticket({requester_id: user.id, subject: "Subject with \"quotes\""})
      ticket_subject = @test_object.resolved_node_data(evaluate_on, "{{ticket.subject}}", false, node_type: :web_request)
      expect("Subject with \\\"quotes\\\"").to eq(ticket_subject)
    end
  end

  context 'functional data util method should resolve parser placeholders' do
    before(:each) do
      @test_parser = Object.new.extend(Va::ParserNode)
      allow(@test_parser).to receive(:map_class).and_return('ticket')
    end
    it 'should resolve placeholders with newline' do
      Account.current.enable_wf_sanitize_web_request!
      p_subject = Faker::Lorem.sentence(word_count: 1)
      requester_name = "name \n"
      sample_data = { "helpdesk_ticket" => {"subject" => p_subject, "description" => Faker::Lorem.sentence(word_count: 1), "email" => Faker::Internet.email, "name" => requester_name}}
      output_data = [{"n" => "Root", "t" => 1, "p" => "$", "id" => 0, "c" => [{"n" => "helpdesk_ticket", "t" => 1, "p" => "$.helpdesk_ticket", "id" => 1, "c" => [{"n" => "subject", "t" => 0, "p" => "$.helpdesk_ticket.subject", "id" => 2, "c" => []},
                      {"n" => "description", "t" => 0, "p" => "$.helpdesk_ticket.description", "id" => 3, "c" => []}, {"n" => "email", "t" => 0, "p" => "$.helpdesk_ticket.email", "id" => 4, "c" => []}, {"n" => "name", "t" => 0, "p" => "$.helpdesk_ticket.name", "id" => 5, "c" => []}]}]}]

      evaluate_on = create_ticket

      context = {
        "50001" => JsonDrop.new({
          output_data: output_data,
          source: sample_data,
          node_label_id: "P1"}
        )
      }
      allow(@test_object).to receive(:retrieve_node_context).and_return(context)
      parser_ticket_name = @test_object.resolved_node_data(evaluate_on, "{{P1.Root.helpdesk_ticket.name}}", false, node_type: :web_request)
      expect(parser_ticket_name).to eq("name \\n")
      allow(@test_object).to receive(:retrieve_node_context).and_call_original
      Account.current.clear_wf_sanitize_web_request!
    end

    context 'sanitize flag' do

      it 'should not resolve placeholders of array or json' do
        Account.current.enable_wf_sanitize_web_request!
        p_subject = Faker::Lorem.sentence(word_count: 1)
        requester_name = "[{\"role_id\": 1}]"
        sample_data = { "helpdesk_ticket" => {"subject" => p_subject, "description" => Faker::Lorem.sentence(word_count: 1), "email" => Faker::Internet.email, "name" => requester_name}}
        output_data = [{"n" => "root", "t" => 1, "p" => "$", "id" => 0, "c" => [{"n" => "helpdesk_ticket", "t" => 1, "p" => "$.helpdesk_ticket", "id" => 1, "c" => [{"n" => "subject", "t" => 0, "p" => "$.helpdesk_ticket.subject", "id" => 2, "c" => []},
                        {"n" => "description", "t" => 0, "p" => "$.helpdesk_ticket.description", "id" => 3, "c" => []}, {"n" => "email", "t" => 0, "p" => "$.helpdesk_ticket.email", "id" => 4, "c" => []}, {"n" => "name", "t" => 0, "p" => "$.helpdesk_ticket.name", "id" => 5, "c" => []}]}]}]

        evaluate_on = create_ticket

        context = {
          "50001" => JsonDrop.new({
            output_data: output_data,
            source: sample_data,
            node_label_id: "P1"}
          )
        }
        allow(@test_object).to receive(:retrieve_node_context).and_return(context)
        parser_ticket_name = @test_object.resolved_node_data(evaluate_on, "{{P1.root.helpdesk_ticket.name}}", false, node_type: :web_request)
        expect(parser_ticket_name).to eq(requester_name)
        allow(@test_object).to receive(:retrieve_node_context).and_call_original
        Account.current.clear_wf_sanitize_web_request!
      end

      it 'should not resolve placeholders of type string with newline' do
        Account.current.enable_wf_sanitize_web_request!
        p_subject = Faker::Lorem.sentence(word_count: 1)
        requester_name = "test \n test"
        sample_data = { "helpdesk_ticket" => {"subject" => p_subject, "description" => Faker::Lorem.sentence(word_count: 1), "email" => Faker::Internet.email, "name" => requester_name}}
        output_data = [{"n" => "root", "t" => 1, "p" => "$", "id" => 0, "c" => [{"n" => "helpdesk_ticket", "t" => 1, "p" => "$.helpdesk_ticket", "id" => 1, "c" => [{"n" => "subject", "t" => 0, "p" => "$.helpdesk_ticket.subject", "id" => 2, "c" => []},
                        {"n" => "description", "t" => 0, "p" => "$.helpdesk_ticket.description", "id" => 3, "c" => []}, {"n" => "email", "t" => 0, "p" => "$.helpdesk_ticket.email", "id" => 4, "c" => []}, {"n" => "name", "t" => 0, "p" => "$.helpdesk_ticket.name", "id" => 5, "c" => []}]}]}]

        evaluate_on = create_ticket

        context = {
          "50001" => JsonDrop.new({
            output_data: output_data,
            source: sample_data,
            node_label_id: "P1"}
          )
        }
        allow(@test_object).to receive(:retrieve_node_context).and_return(context)
        parser_ticket_name = @test_object.resolved_node_data(evaluate_on, "{{P1.root.helpdesk_ticket.name}}", false, node_type: :web_request)
        expect(parser_ticket_name).not_to eq(requester_name)
        allow(@test_object).to receive(:retrieve_node_context).and_call_original
        Account.current.clear_wf_sanitize_web_request!
      end

      it 'should not resolve placeholders of type string without newline' do
        Account.current.enable_wf_sanitize_web_request!
        p_subject = Faker::Lorem.sentence(word_count: 1)
        requester_name = "test"
        sample_data = { "helpdesk_ticket" => {"subject" => p_subject, "description" => Faker::Lorem.sentence(word_count: 1), "email" => Faker::Internet.email, "name" => requester_name}}
        output_data = [{"n" => "root", "t" => 1, "p" => "$", "id" => 0, "c" => [{"n" => "helpdesk_ticket", "t" => 1, "p" => "$.helpdesk_ticket", "id" => 1, "c" => [{"n" => "subject", "t" => 0, "p" => "$.helpdesk_ticket.subject", "id" => 2, "c" => []},
                        {"n" => "description", "t" => 0, "p" => "$.helpdesk_ticket.description", "id" => 3, "c" => []}, {"n" => "email", "t" => 0, "p" => "$.helpdesk_ticket.email", "id" => 4, "c" => []}, {"n" => "name", "t" => 0, "p" => "$.helpdesk_ticket.name", "id" => 5, "c" => []}]}]}]

        evaluate_on = create_ticket

        context = {
          "50001" => JsonDrop.new({
            output_data: output_data,
            source: sample_data,
            node_label_id: "P1"}
          )
        }
        allow(@test_object).to receive(:retrieve_node_context).and_return(context)
        parser_ticket_name = @test_object.resolved_node_data(evaluate_on, "{{P1.root.helpdesk_ticket.name}}", false, node_type: :web_request)
        expect(parser_ticket_name).to eq(requester_name)
        allow(@test_object).to receive(:retrieve_node_context).and_call_original
        Account.current.clear_wf_sanitize_web_request!
      end
    end
    context 'sanitize flag logging behavior' do
      let(:field_name) { "P1.root.helpdesk_ticket.name" }
      let(:evaluate_on) { create_ticket }
      let(:filter) { [[:render_json_string_without_quotes, {}]] }

      before do
        @test_object.instance_variable_set(:@name, field_name)
        @test_object.instance_variable_set(:@filters, [filter])
      end

      it 'should skip logging and filter when flag is disabled' do
        Account.current.clear_wf_sanitize_web_request!  # Ensure flag disabled
        context = { "P1" => JsonDrop.new(output_data: [], source: { "helpdesk_ticket" => "any value" }, node_label_id: "P1") }
        allow(@test_object).to receive(:retrieve_node_context).and_return(context)

        expect(Rails.logger).not_to receive(:info).with(/WF_SANITIZE_DEBUG/)
        @test_object.resolved_node_data(evaluate_on, "{{P1.root.helpdesk_ticket.name}}", false, node_type: :web_request)
      end

      it 'should skip logging when flag is enabled but obj is invalid JSON/string' do
        Account.current.enable_wf_sanitize_web_request!
        context = { "P1" => JsonDrop.new(output_data: [], source: { "helpdesk_ticket" => "{invalid: json}" }, node_label_id: "P1") }
        allow(@test_object).to receive(:retrieve_node_context).and_return(context)

        expect(Rails.logger).not_to receive(:info).with(/WF_SANITIZE_DEBUG/)
        @test_object.resolved_node_data(evaluate_on, "{{P1.root.helpdesk_ticket.name}}", false, node_type: :web_request)
        Account.current.clear_wf_sanitize_web_request!
      end

      it 'should handle parser fields with JSON strings when sanitize flag is enabled' do
        Account.current.enable_wf_sanitize_web_request!
        # Test that parser fields work correctly with the sanitize flag
        valid_string = "String check"
        sample_data = { "helpdesk_ticket" => {"subject" => "test", "name" => valid_string}}
        output_data = [{"n" => "root", "t" => 1, "p" => "$", "id" => 0, "c" => [{"n" => "helpdesk_ticket", "t" => 1, "p" => "$.helpdesk_ticket", "id" => 1, "c" => [{"n" => "subject", "t" => 0, "p" => "$.helpdesk_ticket.subject", "id" => 2, "c" => []}, {"n" => "name", "t" => 0, "p" => "$.helpdesk_ticket.name", "id" => 5, "c" => []}]}]}]

        evaluate_on = create_ticket
        context = {
          "P1" => JsonDrop.new({
            output_data: output_data,
            source: sample_data,
            node_label_id: "P1"
          })
        }
        allow(@test_object).to receive(:retrieve_node_context).and_return(context)
        result = @test_object.resolved_node_data(evaluate_on, "{{P1.root.helpdesk_ticket.name}}", false, node_type: :web_request)
        expect(result).to eq(valid_string)
        Account.current.clear_wf_sanitize_web_request!
      end
    end
  end

  context 'functional data util method resolve placeholders for problem custom fields' do
    before(:each) do
      allow(@test_object).to receive(:map_class).and_return('problem')
    end

    it 'should resolve problem custom field with label source' do
      evaluate_on = create_problem
      custom_text_field = @account.problem_fields.create({name: "source_#{@account.id}", field_type: 'custom_text', label: 'Source', position: @account.problem_fields.last.position + 1})
      account.clear_problem_fields_from_cache
      create_pcr_field_mapping(@account.id, {workspace_id: Workspace.primary_workspace_display_id, type: Itil::ProblemField})
      Workspace.current.problem_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ProblemField', workspace_id: Workspace.primary_workspace_display_id)
      evaluate_on.reload.custom_field_attributes = { "#{custom_text_field.name}" => 'test source'}
      evaluate_on.save!
      source = @test_object.resolved_node_data(evaluate_on, "{{problem.source}}")
      expect(source).to eq('test source')
    end
  end

  context 'functional data util method resolve placeholders for change custom fields' do
    before(:each) do
      allow(@test_object).to receive(:map_class).and_return('change')
    end

    it 'should resolve change custom field with label source' do
      evaluate_on = create_change
      custom_text_field = @account.change_fields.create({name: "source_#{@account.id}", field_type: 'custom_text', label: 'Source', position: @account.change_fields.last.position + 1})
      account.clear_change_fields_from_cache
      create_pcr_field_mapping(@account.id, {workspace_id: Workspace.primary_workspace_display_id, type: Itil::ChangeField})
      Workspace.current.problem_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ChangeField', workspace_id: Workspace.primary_workspace_display_id)
      evaluate_on.reload.custom_field_attributes = { "#{custom_text_field.name}" => 'test source'}
      evaluate_on.save!
      source = @test_object.resolved_node_data(evaluate_on, "{{change.source}}")
      expect(source).to eq('test source')
    end
  end

  context 'functional data util method resolve placeholders for release custom fields' do
    before(:each) do
      allow(@test_object).to receive(:map_class).and_return('release')
    end

    it 'should resolve release custom field with label source' do
      evaluate_on = create_release
      custom_text_field = @account.release_fields.create({name: "source_#{@account.id}", field_type: 'custom_text', label: 'Source', position: @account.release_fields.last.position + 1})
      account.clear_release_fields_from_cache
      create_pcr_field_mapping(@account.id, {workspace_id: Workspace.primary_workspace_display_id, type: Itil::ReleaseField})
      Workspace.current.problem_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ReleaseField', workspace_id: Workspace.primary_workspace_display_id)
      evaluate_on.reload.custom_field_attributes = { "#{custom_text_field.name}" => 'test source'}
      evaluate_on.save!
      source = @test_object.resolved_node_data(evaluate_on, "{{release.source}}")
      expect(source).to eq('test source')
    end
  end
  context 'Resolve Task Placeholders in parent context' do
    it 'should resolve it_task for add note' do
      act_on = create_change
      task = create_task({
        taskable_type: 'Itil::Change',
        taskable_id: act_on.id,
        status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
        taskable_display_id: act_on.display_id
      })
      act_on.reload
      resolved_placeholder = @test_object.resolved_node_data(act_on, '{{ittask.status}}')
      expect(resolved_placeholder.presence).to be_nil
      act_on.instance_variable_set(:@associated_evaluate_on, task)
      resolved_placeholder = @test_object.resolved_node_data(act_on, '{{ittask.status}}')
      expect(resolved_placeholder).to include(Itil::ItTask::STATUS_NAMES_BY_KEY[1].capitalize)
    end
  end

  it 'should not save evaluate_on if action not executed' do
    workflow = create_workflow({ account_id: Account.current.id, module_id: 1,
                                 workspace_id: Workspace.current.display_id, workflow_type: 10_001 })
    workflow.save!

    event_obj = create_event(
      { wf_node: 1, data: { schedule_data: { 'timezone' => 'Chennai', 'type' => 10_001, 'hour' => 0, 'minute' => 0 } },
        flow: { 1 => 20_001, 20_001 => { 1 => 40_001 } }, label: 'event', workspace_id: Workspace.current.display_id }, workflow.id
    )
    event_obj.save!

    condition_node = create_node({ label: 'condition', wf_node: 20_001,
                                   data: { all: [{ evaluate_on: 'ticket', name: 'priority', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Priority', operator: 'is', value: '4' }] } }, event_obj.id)
    condition_node.save!

    action_node = create_node({ label: 'action', wf_node: 40_001,
                                data: { target: 'ticket', actions: [{ name: 'status', value: '5' }] } }, event_obj.id)
    action_node.save!

    # condition not matched
    ticket = create_ticket({ priority: 2 })
    res = event_obj.send(:pass_through, ticket, User.current)
    expect(res.instance_variable_get('@wf_action_executed')).to eq(false)
    expect(ticket.status).to eq(2)

    # condition matched
    ticket.priority = 4
    ticket.save!
    res = event_obj.send(:pass_through, ticket, User.current)
    expect(res.instance_variable_get('@wf_action_executed')).to eq(true)
    expect(ticket.status).to eq(5)
  ensure
    workflow.destroy!
    ticket.destroy!
  end

  it 'should save evaluate_on if entity has no errors' do
    ticket = create_ticket({ priority: 2 })
    ticket.urgency = TicketConstants::URGENCY_KEYS_BY_TOKEN[:high]
    result = @test_object.save_evaluate_on(ticket)
    expect(result).to eq(true)
  end

  describe '#clear_context_data' do
    let(:workflow_id) { 123 }
    let(:execution_job_id) { SecureRandom.hex(8) }
    let(:file_name) { CONTEXT_DATA_FILE_NAME % { job_id: execution_job_id } }

    before do
      allow_any_instance_of(Account).to receive(:er_wf_execution_job_id?).and_return(true)
      allow_any_instance_of(Workflow::ExecutionJobTracker).to receive(:load_job_id).and_return(execution_job_id)
      allow_any_instance_of(Workflow::ExecutionJobTracker).to receive(:job_id_redis_key).and_return('WF_JOB_ID:1__123')
      allow(@evaluate_on).to receive(:instance_variable_set)
      allow(@test_object).to receive(:clear_job_id)
    end

    context 'when CloudAdapter::Storage.delete raises EOFError' do
      it 'retries up to 2 times and succeeds' do
        call_count = 0

        allow(CloudAdapter::Storage).to receive(:delete) do
          call_count += 1
          raise EOFError, "Temporary S3 issue" if call_count < 3
          true
        end

        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/EOFError on delete_object/).twice

        expect do
          @test_object.clear_context_data(@evaluate_on, workflow_id)
        end.not_to raise_error

        expect(call_count).to eq(3)
      end

      it 'raises after 3 EOFError attempts' do
        allow(CloudAdapter::Storage).to receive(:delete).and_raise(EOFError, "Persistent S3 issue")

        expect(Rails.logger).to receive(:info).exactly(3).times

        expect do
          @test_object.clear_context_data(@evaluate_on, workflow_id)
        end.to raise_error(EOFError)
      end
    end
  end

  describe '#push_log_to_central' do
    let!(:workflow) { double('Workflow', id: 1, module_type: 'test', name: 'test', workspace_id: 1) }
    let!(:event) { double('Event', workflow: workflow) }
    let!(:node) { double('Node', id: 1, event: event, label: 'test', flow_root: event) }
    let!(:workflow_log) { instance_double(Workflow::Log) }
    let(:dummy_class) do
      Class.new do
        include Workflow::FunctionalNodesUtil
        include Workflow::FunctionalDataUtil
        include Va::Util
      end
    end
    let(:util) { dummy_class.new }
    let(:job_id) { SecureRandom.uuid }

    before do
      allow(Workflow::Log).to receive(:new).and_return(workflow_log)
      allow(workflow_log).to receive(:set_central_properties)
      allow(workflow_log).to receive(:safe_send)
      @ticket = create_ticket
      @user = add_new_user(Account.current)
      allow(Current).to receive(:wf_jid).and_return(job_id)
    end

    it 'pushes regular log to central with job_id when er_wf_execution_job_id is disabled' do
      meta_data = { test: 'data' }
      output_meta = { status: 'success' }
      job_id = 'test_job_id'

      util.send(:push_log_to_central, node, @ticket, meta_data, :test, output_meta, job_id)

      expect(workflow_log).to have_received(:set_central_properties) do |details, *_args|
        expect(details['workflow_id']).to eq(workflow.id)
        expect(details['node_id']).to eq(node.id)
        expect(details['node_type']).to eq('test')
        expect(details['test']).to eq('data')
      end
      expect(workflow_log).to have_received(:safe_send).with(:push_to_central_v2)
    end

    it 'pushes regular log to central with job_id is nil when er_wf_execution_job_id is enabled' do
      meta_data = { test: 'data' }
      output_meta = { status: 'success' }
      job_id = 'test_job_id'
      allow_any_instance_of(Account).to receive(:er_wf_execution_job_id?).and_return(true)
      allow_any_instance_of(Workflow::ExecutionJobTracker).to receive(:load_job_id).and_return(job_id)

      util.send(:push_log_to_central, node, @ticket, meta_data, :test, output_meta, nil)

      expect(workflow_log).to have_received(:set_central_properties) do |details, *_args|
        expect(details['workflow_id']).to eq(workflow.id)
        expect(details['node_id']).to eq(node.id)
        expect(details['node_type']).to eq('test')
        expect(details['test']).to eq('data')
      end
      expect(workflow_log).to have_received(:safe_send).with(:push_to_central_v2)
    end

    it 'pushes regular log to central with job_id is present when er_wf_execution_job_id is enabled' do
      meta_data = { test: 'data' }
      output_meta = { status: 'success' }
      job_id = 'test_job_id'
      allow_any_instance_of(Account).to receive(:er_wf_execution_job_id?).and_return(true)

      util.send(:push_log_to_central, node, @ticket, meta_data, :test, output_meta, job_id)

      expect(workflow_log).to have_received(:set_central_properties) do |details, *_args|
        expect(details['workflow_id']).to eq(workflow.id)
        expect(details['node_id']).to eq(node.id)
        expect(details['node_type']).to eq('test')
        expect(details['test']).to eq('data')
      end
      expect(workflow_log).to have_received(:safe_send).with(:push_to_central_v2)
    end
  end

  describe '#store_node_context' do
    let(:node_data) { { 'key' => 'value' } }

    it 'should store node context data with label_id for non-parser type' do
      util.store_node_context(@ticket, :action, 'label1', 'node1', node_data.dup)
      stored_data = @ticket.instance_variable_get(:@workflow_meta)
      expect(stored_data['node1']).to include('node_label_id')
    end

    it 'should not add label_id for parser type' do
      util.store_node_context(@ticket, :parser, 'label1', 'node1', node_data.dup)
      stored_data = @ticket.instance_variable_get(:@workflow_meta)
      expect(stored_data['node1']).not_to include('node_label_id')
    end
  end

  describe '#save_evaluate_on' do
    context 'with ItTask' do
      it 'should call save_task for ItTask' do
        expect(util).to receive(:save_task).with(@task)
        util.save_evaluate_on(@task)
      end
    end

    context 'with ticket' do
      it 'should invoke bulk approval group creation on successful save' do
        allow(@ticket).to receive(:save).and_return(true)
        expect(util).to receive(:invoke_bulk_approval_group_creation).with(@ticket, job_id)
        util.save_evaluate_on(@ticket)
      end

      it 'does not invoke bulk approval group creation when save fails' do
        allow(@ticket).to receive(:save).and_return(false)
        expect(util).not_to receive(:invoke_bulk_approval_group_creation)
        util.save_evaluate_on(@ticket)
      end
    end
  end

  describe '#store_node_context_associated_module' do
    let(:target_module) { create_ticket }
    let(:context_data) { { 'key' => 'value' } }

    it 'should copy context data from source to target module' do
      @ticket.instance_variable_set(:@workflow_meta, context_data)
      util.store_node_context_associated_module(target_module, @ticket)
      expect(target_module.instance_variable_get(:@workflow_meta)).to eq(context_data)
    end
  end

  describe '#retrieve_node_context' do
    it 'should return existing context data' do
      context_data = { 'key' => 'value' }
      @ticket.instance_variable_set(:@workflow_meta, context_data)
      expect(util.retrieve_node_context(@ticket)).to eq(context_data)
    end

    it 'should return empty hash if no context exists' do
      expect(util.retrieve_node_context(@ticket)).to eq({})
    end
  end

  describe '#load_context_data' do
    let(:context_data) { { 'key' => 'value' } }
    let(:file_name) { "workflow_data/#{job_id}.txt" }
    let(:memory_data) { { 'key' => 'value' } }

    before do
      allow_any_instance_of(Workflow::ExecutionJobTracker).to receive(:load_job_id).and_return(job_id)
      allow(util).to receive(:context_data).and_return({})
      @ticket.instance_variable_set(:@workflow_meta, memory_data)
    end

    it 'should merge file data with memory data' do
      allow(util).to receive(:context_data).with(file_name).and_return(context_data)
      util.load_context_data(@ticket, workflow_id)
      expect(@ticket.instance_variable_get(:@workflow_meta)).to eq(context_data)
    end

    it 'should log when job_id is nil' do
      allow_any_instance_of(Workflow::ExecutionJobTracker).to receive(:load_job_id).and_return(nil)
      allow(util).to receive(:context_data).and_return({})
      allow(Rails.logger).to receive(:info)

      util.load_context_data(@ticket, @workflow_id)

      expect(Rails.logger).to have_received(:info).with("LoadContextData::execution_job_id is nil")
    end

    it 'logs memory data keys when wf_context_read_log is enabled' do
      allow_any_instance_of(Account).to receive(:wf_context_read_log?).and_return(true)

      allow(Rails.logger).to receive(:info)

      util.load_context_data(@ticket, @workflow_id)
      expect(Rails.logger).to have_received(:info).with("memory_data: #{memory_data.keys.inspect}")
    end

    it 'does not log memory data keys when wf_context_read_log is disabled' do
      allow(Account.current).to receive(:wf_context_read_log?).and_return(false)
      allow(Rails.logger).to receive(:info)

      util.load_context_data(@ticket, @workflow_id)

      expect(Rails.logger).not_to have_received(:info).with("memory_data: #{memory_data.keys.inspect}")
    end
  end

  # generating via cursor
  describe '#store_context_data' do
    let(:context_data) { { 'key' => 'value' } }
    let(:file_name) { "workflow_data/#{job_id}.txt" }
    let(:memory_data) { { 'key' => 'value' } }

    before do
      allow_any_instance_of(Workflow::ExecutionJobTracker).to receive(:load_job_id).and_return(job_id)
      @ticket.instance_variable_set(:@workflow_meta, context_data)
    end

    it 'should store context data in S3' do
      expect(CloudAdapter::Storage).to receive(:store).with(
        file_name,
        Marshal.dump(context_data),
        S3_CONFIG[:bucket]
      )
      util.store_context_data(@ticket, workflow_id)
    end

    it 'should set Redis validation key' do
      allow(CloudAdapter::Storage).to receive(:store)
      allow(Rails.logger).to receive(:info)
      allow_any_instance_of(Account).to receive(:er_subflows?).and_return(false)
      allow_any_instance_of(Account).to receive(:er_wf_loop_node?).and_return(false)
      allow(util).to receive(:resolve_sf_workflow_id).with(workflow_id).and_return(workflow_id)

      util.instance_variable_set(:@hidden_node_encountered, false)
      @ticket.instance_variable_set(:@current_iteration, 0)
      redis_key = Itil::RedisKeys::WF_CONTEXT_VALIDATION_V3 % {
        wf_jid: job_id,
        mod_id: @ticket.display_id,
        workflow_id: workflow_id,
        current_iteration: 0
      }
      expect(BaseRedis).to receive(:set_key_and_expiry).with(redis_key, true, 20.minutes.to_i)
      util.store_context_data(@ticket, workflow_id)
    end

    it 'should raise exception when job_id is nil' do
      allow_any_instance_of(Workflow::ExecutionJobTracker).to receive(:load_job_id).and_return(nil)
      expect { util.store_context_data(@ticket, workflow_id) }.to raise_error(Exception, 'execution_job_id is nil')
    end

    it 'handles marshal dump exception and logs error' do
      error = Exception.new("Marshal dump error")
      allow(Marshal).to receive(:dump).and_raise(error)
      allow(Rails.logger).to receive(:info)
      allow(NewRelic::Agent).to receive(:notice_error)

      util.store_context_data(@ticket, @workflow_id)

      expect(Rails.logger).to have_received(:info).with(
        "Error while marshal dump for account: #{Account.current.id}, error: #{error.inspect} data: #{memory_data.inspect}"
      )
      expect(NewRelic::Agent).to have_received(:notice_error).with(error)
    end

    it 'handles storage exception and logs error' do
      error = StandardError.new("Storage error")
      allow(CloudAdapter::Storage).to receive(:store).and_raise(error)
      allow(Rails.logger).to receive(:info)
      allow(NewRelic::Agent).to receive(:notice_error)

      util.store_context_data(@ticket, @workflow_id)

      expect(Rails.logger).to have_received(:info).with(
        "Error while marshal dump for account: #{Account.current.id}, error: #{error.inspect} data: #{memory_data.inspect}"
      )
      expect(NewRelic::Agent).to have_received(:notice_error).with(error)
    end
  end

  describe '#clear_context_data' do
    let!(:job_tracker) { instance_double(Workflow::ExecutionJobTracker) }
    let(:file_name) { "workflow_data/#{job_id}.txt" }

    before do
      allow(util).to receive(:execution_job_tracker).and_return(job_tracker)
      allow(job_tracker).to receive(:load_job_id).and_return(job_id)
      allow(CloudAdapter::Storage).to receive(:delete)
      allow(job_tracker).to receive(:clear_job_id)
    end

    it 'should delete context file from S3' do
      expect(CloudAdapter::Storage).to receive(:delete).with(file_name, S3_CONFIG[:bucket])
      util.clear_context_data(@ticket, workflow_id)
    end

    it 'should clear instance variable' do
      allow(CloudAdapter::Storage).to receive(:delete)
      util.clear_context_data(@ticket, workflow_id)
      expect(@ticket.instance_variable_get(:@workflow_meta)).to eq({})
    end

    it 'returns early and notifies error when workflow_run_id is nil' do
      allow(job_tracker).to receive(:load_job_id).and_return(nil)
      allow(NewRelic::Agent).to receive(:notice_error)
      allow(::Utils::TaggedLogger).to receive(:info)

      expect { util.clear_context_data(@ticket, @workflow_id) }.not_to raise_error
      expect(NewRelic::Agent).to have_received(:notice_error) do |arg|
        arg.is_a?(Workflow::Exceptions::Common::JidException) && arg.message == 'execution_job_id is nil'
      end
      expect(::Utils::TaggedLogger).to have_received(:info).with(
        'execution_job_id is nil while clearing context data', @ticket.id
      )
      expect(CloudAdapter::Storage).not_to have_received(:delete)
    end

    it 'returns early and notifies error when workflow_id is nil' do
      allow(job_tracker).to receive(:load_job_id).and_return(nil)
      allow(NewRelic::Agent).to receive(:notice_error)
      allow(::Utils::TaggedLogger).to receive(:info)

      expect { util.clear_context_data(@ticket, nil) }.not_to raise_error
      expect(NewRelic::Agent).to have_received(:notice_error) do |arg|
        arg.is_a?(Workflow::Exceptions::Common::JidException) && arg.message == 'execution_job_id is nil'
      end
      expect(::Utils::TaggedLogger).to have_received(:info).with(
        'execution_job_id is nil while clearing context data', @ticket.id
      )
      expect(CloudAdapter::Storage).not_to have_received(:delete)
    end

    it 'clears job_id after successful deletion' do
      util.clear_context_data(@ticket, @workflow_id)

      expect(job_tracker).to have_received(:clear_job_id)
    end
  end

  describe '#resolved_node_data' do
    let(:node_params) { "Hello {{ticket.subject}}" }
    let(:users) { (1..2).inject([]) { |result| result << add_new_user(@account) } }

    it 'should resolve simple placeholders' do
      @ticket.subject = "Test Subject"
      result = util.resolved_node_data(@ticket, node_params)
      expect(result).to eq("Hello Test Subject")
    end

    it 'should handle task parent entity' do
      result = util.resolved_node_data(@task, "Task for {{ticket.subject}}")
      expect(result).to include(@ticket.subject)
    end

    it 'should include event performer details' do
      Thread.current[:observer_doer_id] = @user.id
      result = util.resolved_node_data(@ticket, "{{event_performer_name}}")
      expect(result).to eq(@user.name)
    end

    it 'should handle liquid error' do
      allow_any_instance_of(Liquid::TemplateInFormat).to receive(:render).and_raise(Liquid::FilterNotFound.new)
      result = util.resolved_node_data(@ticket, node_params)
      expect(result).to eq('')
    end

    it 'should handle approval details' do
      # Create a new ticket with approval
      ticket_with_approval = create_ticket(ticket_type: 'Service Request')
      approval = create_service_request_approval(
        approvable: ticket_with_approval,
        member_id: users.first.id,
        delegatee_id: users.last.id
      )

      # Set approval status
      approval.update(approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
      ticket_with_approval.set_approval_status(
        Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved],
        approval
      )

      # Test approval details resolution
      result = util.resolved_node_data(ticket_with_approval, "{{approval.last_approver_name}}")
      expect(result).to eq(users.first.name)

      result = util.resolved_node_data(ticket_with_approval, "{{approval.last_approver.id}}")
      expect(result).to eq(users.first.id.to_s)

      result = util.resolved_node_data(ticket_with_approval, "{{approval.last_approver.email}}")
      expect(result).to eq(users.first.email)
    ensure
      approval.destroy! if approval.present?
      ticket_with_approval.destroy! if ticket_with_approval.present?
    end

    context 'when handling associated task entities' do
      it 'updates render hash with taskable for ItTask' do
        task = create_task({ taskable_id: @ticket.id, taskable_type: Helpdesk::Ticket.name })
        allow(task).to receive(:is_a?).with(Itil::ItTask).and_return(true)
        allow(task).to receive(:taskable).and_return(@ticket)
        allow(util).to receive(:map_class).with(task.class.name).and_return('task')
        allow(util).to receive(:map_class).with(@ticket.class.name).and_return('ticket')

        result = util.resolved_node_data(task, "{{ticket.id}}")

        expect(result).to include(@ticket.human_display_id)
      end

      it 'does not update render hash with taskable for non-ItTask' do
        non_task = double('NonTask')
        allow(non_task).to receive(:is_a?).with(Itil::ItTask).and_return(false)
        allow(non_task).to receive(:class).and_return(Class.new)
        allow(non_task).to receive(:account).and_return(@account)
        allow(util).to receive(:map_class).and_return('non_task')

        result = util.resolved_node_data(non_task, "test")

        # Verify that only the base entity is in the render hash
        expect(result).not_to include('ticket')
      end

      it 'updates render hash with associated task when node_params contains ittask' do
        associated_task = create_task({ taskable_id: @ticket.id, taskable_type: Helpdesk::Ticket.name })
        @ticket.instance_variable_set(:@associated_evaluate_on, associated_task)

        result = util.resolved_node_data(@ticket, "{{ittask.id}}")

        expect(result).to include(associated_task.human_display_id)
      end

      it 'does not update render_hash when associated_entity is nil' do
        node_params = "{{ittask.id}}"
        # Set associated_entity to nil
        @ticket.instance_variable_set(:@associated_evaluate_on, nil)

        result = util.resolved_node_data(@ticket, node_params)
        expect(result).to eq("")  # Empty because ittask is not in render_hash
      end
    end

    context 'when payload_hash is true' do
      it 'returns hash with resolved placeholders for hash input' do
        node_params = { 'ticket_details' => "{{ticket.id}}" }
        result = util.resolved_node_data(@ticket, node_params, true)
        expect(result).to be_a(Hash)
        expect(result['ticket_details']).to eq(@ticket.human_display_id)
      end

      it 'returns empty hash for nil input' do
        result = util.resolved_node_data(@ticket, nil, true)
        expect(result).to eq({})
      end

      it 'preserves non-placeholder values in hash' do
        node_params = {
          'static_value' => 'test',
          'dynamic_value' => "{{ticket.id}}"
        }
        result = util.resolved_node_data(@ticket, node_params, true)
        expect(result['static_value']).to eq('test')
        expect(result['dynamic_value']).to eq(@ticket.human_display_id)
      end

      it 'handles nested hash structures' do
        node_params = {'id' => "{{ticket.id}}", 'subject' => "{{ticket.subject}}", 'static' => 'test'}

        @ticket.subject = "Test Subject"
        util.resolved_node_data(@ticket, node_params, false)
        expect(node_params).to be_a(Hash)
        expect(node_params['id']).to eq(@ticket.human_display_id)
        expect(node_params['subject']).to eq("Test Subject")
        expect(node_params['static']).to eq('test')
      end
    end

    context 'when handling event performer' do
      it 'includes event performer details when observer_doer_id is present' do
        doer = add_new_user(@account)
        Thread.current[:observer_doer_id] = doer.id

        result = util.resolved_node_data(@ticket, "{{event_performer_name}}")

        expect(result).to eq(doer.name)
      ensure
        Thread.current[:observer_doer_id] = nil
      end
    end

    context 'when handling web request sanitization' do
      it 'returns content type and filters for web request' do
        options = { node_type: :web_request }
        content_type, filters = util.send(:web_request_sanitize_params, options)

        expect(content_type).to eq(Va::Webhook::Constants::JSON)
        expect(filters).to eq({ filters: [Va::Webhook::HelperMethods] })
      end

      it 'returns nil for non-web request' do
        options = { node_type: :other }
        result = util.send(:web_request_sanitize_params, options)

        expect(result).to be_nil
      end
    end
  end

  describe '#resolve_test_params' do
    let(:render_hash) { { 'ticket' => { 'subject' => 'Test Subject' } } }

    it 'should resolve string parameters' do
      result = util.resolve_test_params(render_hash, "{{ticket.subject}}")
      expect(result).to eq("Test Subject")
    end

    it 'should resolve hash parameters' do
      params = { 'key' => "{{ticket.subject}}" }
      result = util.resolve_test_params(render_hash, params)
      expect(result['key']).to eq("Test Subject")
    end

    it 'should handle payload hash' do
      params = { 'key' => "{{ticket.subject}}" }
      result = util.resolve_test_params(render_hash, params, true)
      expect(result['key']).to eq("Test Subject")
    end

    it 'should handle liquid error' do
      params = { 'key' => "{{ticket.subject}}" }
      allow_any_instance_of(Liquid::TemplateInFormat).to receive(:render_hash).and_raise(Liquid::SyntaxError.new)
      result = util.resolve_test_params(render_hash, params, true)
      expect(result).to eq('')
    end
  end

  describe '#request_decrypt_values' do
    it 'decrypts authentication value' do
      data = { authentication: { auth_value: 'encrypted_value' } }
      expect(util).to receive(:decrypt).with('encrypted_value')
      util.request_decrypt_values(data)
    end

    it 'returns early when authentication is not present' do
      data = { other_key: 'value' }
      expect(util).not_to receive(:decrypt)
      util.request_decrypt_values(data)
    end

    it 'returns early when authentication hash is empty' do
      data = { authentication: {} }
      expect(util).not_to receive(:decrypt)
      util.request_decrypt_values(data)
    end

    it 'returns early when auth_value is nil' do
      data = { authentication: { auth_value: nil } }
      expect(util).not_to receive(:decrypt)
      util.request_decrypt_values(data)
    end
  end

  describe '#mask_auth_values' do
    it 'masks authentication value' do
      data = { authentication: { auth_value: 'secret' } }
      util.mask_auth_values(data)
      expect(data[:authentication][:auth_value]).to eq("")
    end

    it 'returns early when authentication is not present' do
      original_data = { other_key: 'value' }
      data = original_data.dup
      util.mask_auth_values(data)
      expect(data).to eq(original_data)
    end

    it 'returns early when authentication hash is empty' do
      original_data = { authentication: {} }
      data = original_data.dup
      util.mask_auth_values(data)
      expect(data).to eq(original_data)
    end

    it 'returns early when auth_value is nil' do
      original_data = { authentication: { auth_value: nil } }
      data = original_data.dup
      util.mask_auth_values(data)
      expect(data).to eq(original_data)
    end

    it 'returns early when auth_value is empty string' do
      original_data = { authentication: { auth_value: '' } }
      data = original_data.dup
      util.mask_auth_values(data)
      expect(data).to eq(original_data)
    end

    it 'preserves other authentication fields while masking auth_value' do
      data = {
        authentication: {
          auth_value: 'secret',
          username: 'test_user',
          other_field: 'value'
        }
      }
      util.mask_auth_values(data)
      expect(data[:authentication][:auth_value]).to eq("")
      expect(data[:authentication][:username]).to eq("test_user")
      expect(data[:authentication][:other_field]).to eq("value")
    end
  end
  describe '#current_date_and_time_in_iso' do
    it 'should return current time in ISO format' do
      result = util.current_date_and_time_in_iso
      expect(result).to match(/\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}/)
    end
  end

  describe '#context_data' do
    let(:file_name) { 'test_file.txt' }

    it 'handles NoSuchKey error from S3' do
      allow(CloudAdapter::Storage).to receive(:read)
      .and_raise(Aws::S3::Errors::NoSuchKey.new({}, 'No such key'))
      allow(NewRelic::Agent).to receive(:notice_error)
      allow(Rails.logger).to receive(:info)

      result = util.send(:context_data, file_name)

      expect(result).to eq({})
      expect(Rails.logger).to have_received(:info).with(/read_context_data_NoSuchKey.*No such key/)
      expect(NewRelic::Agent).to have_received(:notice_error)
    end

    it 'handles general exceptions and tries JSON parsing' do
      allow(CloudAdapter::Storage).to receive(:read)
      .and_return('{"test": "value"}')
      allow(Marshal).to receive(:load)
      .and_raise(StandardError.new("Marshal error"))
      allow(Rails.logger).to receive(:info)

      result = util.send(:context_data, file_name)

      expect(result).to eq({ "test" => "value" })
      expect(Rails.logger).to have_received(:info).with(/read_context_data_exception.*Marshal error/)
    end
  end

  describe '#push_log_to_central' do
    let!(:workflow) { double('Workflow', id: 1, module_type: 'test', name: 'test', workspace_id: 1) }
    let!(:event) { double('Event', workflow: workflow) }
    let!(:node) { double('Node', id: 1, event: event, label: 'test') }
    let!(:workflow_log) { instance_double(Workflow::Log) }

    before do
      allow(Workflow::Log).to receive(:new).and_return(workflow_log)
      allow(workflow_log).to receive(:set_central_properties)
      allow(workflow_log).to receive(:safe_send)
    end

  end

  describe '#resolved_placeholders' do
    it 'handles JsonDrop values' do
      p_subject = Faker::Lorem.sentence(word_count: 1)
      node_label_id = 'P1'
      requester_name = "test"
      sample_data = { "helpdesk_ticket" => {"subject" => p_subject, "description" => Faker::Lorem.sentence(word_count: 1), "email" => Faker::Internet.email, "name" => requester_name}}
      output_data = [{"n" => "root", "t" => 1, "p" => "$", "id" => 0, "c" => [{"n" => "helpdesk_ticket", "t" => 1, "p" => "$.helpdesk_ticket", "id" => 1, "c" => [{"n" => "subject", "t" => 0, "p" => "$.helpdesk_ticket.subject", "id" => 2, "c" => []},
                                                                                                                                                                  {"n" => "description", "t" => 0, "p" => "$.helpdesk_ticket.description", "id" => 3, "c" => []}, {"n" => "email", "t" => 0, "p" => "$.helpdesk_ticket.email", "id" => 4, "c" => []}, {"n" => "name", "t" => 0, "p" => "$.helpdesk_ticket.name", "id" => 5, "c" => []}]}]}]
      json_drop = JsonDrop.new({ output_data: output_data, source: sample_data, node_label_id: node_label_id })
      object_data = { 'key' => json_drop }
      render_hash = {}
      allow(util).to receive(:retrieve_node_context).and_return(object_data)

      util.send(:resolved_placeholders, render_hash, @ticket)

      expect(render_hash[node_label_id]).to eq(json_drop)
    end

    it 'handles hash values with node_label_id' do
      value = { 'node_label_id' => 'E1', 'result' => 'test' }
      object_data = { 'key' => value }
      render_hash = {}
      allow(util).to receive(:retrieve_node_context).and_return(object_data)

      util.send(:resolved_placeholders, render_hash, @ticket)

      expect(render_hash['E1']).to eq(value)
    end

    it 'handles nil values' do
      object_data = { 'key' => nil }
      render_hash = {}
      allow(util).to receive(:retrieve_node_context).and_return(object_data)

      util.send(:resolved_placeholders, render_hash, @ticket)

      expect(render_hash).to be_empty
    end

    it 'handles empty values' do
      object_data = { 'key' => '' }
      render_hash = {}
      allow(util).to receive(:retrieve_node_context).and_return(object_data)

      util.send(:resolved_placeholders, render_hash, @ticket)

      expect(render_hash).to be_empty
    end

    it 'handles empty hash values' do
      object_data = { 'key' => {} }
      render_hash = {}
      allow(util).to receive(:retrieve_node_context).and_return(object_data)

      util.send(:resolved_placeholders, render_hash, @ticket)

      expect(render_hash).to be_empty
    end
  end
  # generating via cursor

  describe '#clear_context_for_deleted_parent_workflow' do
    let(:evaluate_on) { create_ticket }
    let(:workflow) { create_workflow({ account_id: Account.current.id, module_id: 1, workspace_id: Workspace.current.display_id }) }
    let(:node) { create_event({ wf_node: 1, label: 'test_event', workspace_id: Workspace.current.display_id }, workflow.id) }
    let(:workflow_event) { create_event({ wf_node: 2, label: 'workflow_event', workspace_id: Workspace.current.display_id }, workflow.id) }
    let!(:context_cleanup_helper) { instance_double(Workflow::Service::ContextCleanupHelper) }

    before do
      allow(evaluate_on).to receive(:workflow_event).and_return(workflow_event)
      allow(workflow_event).to receive(:workflow).and_return(workflow)
      allow(workflow_event).to receive(:clear_job_id_for_approval)
      allow(Workflow::Service::ContextCleanupHelper).to receive(:new).and_return(context_cleanup_helper)
      allow(context_cleanup_helper).to receive(:clear_context_data_for_workflow)
      allow(context_cleanup_helper).to receive(:clear_context_data_for_subflow)
      allow(Rails.logger).to receive(:info)
    end

    context 'Happy Scenario: successful context cleanup' do
      it 'clears context data for workflow and subflow' do
        expect(Workflow::Service::ContextCleanupHelper).to receive(:new).with(evaluate_on)
        expect(context_cleanup_helper).to receive(:clear_context_data_for_workflow).with(node.workflow)
        expect(context_cleanup_helper).to receive(:clear_context_data_for_subflow).with(workflow)
        expect(workflow_event).to receive(:clear_job_id_for_approval).with(evaluate_on)

        util.send(:clear_context_for_deleted_parent_workflow, evaluate_on, node)

        expect(evaluate_on.wf_event_id).to be_nil
      end

      it 'logs the correct information with evaluate_on and node ids' do
        expect(Rails.logger).to receive(:info)
          .with("Clearing context for deleted parent workflow for evaluate_on: #{evaluate_on.id}, node: #{node.id}")

        util.send(:clear_context_for_deleted_parent_workflow, evaluate_on, node)
      end

      it 'executes operations in the correct sequence' do
        call_order = []

        allow(Rails.logger).to receive(:info) do |message|
          call_order << :log if message.include?('Clearing context for deleted parent workflow')
        end
        allow(Workflow::Service::ContextCleanupHelper).to receive(:new) do
          call_order << :create_helper
          context_cleanup_helper
        end
        allow(context_cleanup_helper).to receive(:clear_context_data_for_workflow) { call_order << :clear_workflow }
        allow(context_cleanup_helper).to receive(:clear_context_data_for_subflow) { call_order << :clear_subflow }
        allow(workflow_event).to receive(:clear_job_id_for_approval) { call_order << :clear_job_id }

        util.send(:clear_context_for_deleted_parent_workflow, evaluate_on, node)

        expect(call_order).to eq([:log, :create_helper, :clear_workflow, :clear_subflow, :clear_job_id])
      end
    end

    context 'Edge Case: when node is nil' do
      let(:node) { nil }

      it 'skips workflow context cleanup but continues with other operations' do
        expect(context_cleanup_helper).not_to receive(:clear_context_data_for_workflow)
        expect(context_cleanup_helper).to receive(:clear_context_data_for_subflow).with(workflow)
        expect(workflow_event).to receive(:clear_job_id_for_approval).with(evaluate_on)

        util.send(:clear_context_for_deleted_parent_workflow, evaluate_on, node)

        expect(evaluate_on.wf_event_id).to be_nil
      end

      it 'logs with empty node id when node is nil' do
        expect(Rails.logger).to receive(:info)
          .with("Clearing context for deleted parent workflow for evaluate_on: #{evaluate_on.id}, node: ")

        util.send(:clear_context_for_deleted_parent_workflow, evaluate_on, nil)
      end
    end

    context 'Edge Case: when workflow_event is nil' do
      before do
        allow(evaluate_on).to receive(:workflow_event).and_return(nil)
      end

      it 'raises NoMethodError when accessing workflow_event methods' do
        expect do
          util.send(:clear_context_for_deleted_parent_workflow, evaluate_on, node)
        end.to raise_error(NoMethodError)
      end
    end

    context 'Edge Case: when ContextCleanupHelper raises exception' do
      before do
        allow(context_cleanup_helper).to receive(:clear_context_data_for_workflow)
          .and_raise(StandardError, 'S3 deletion failed')
      end

      it 'allows exceptions to bubble up' do
        expect do
          util.send(:clear_context_for_deleted_parent_workflow, evaluate_on, node)
        end.to raise_error(StandardError, 'S3 deletion failed')
      end
    end

    context 'Edge Case: when clear_job_id_for_approval raises exception' do
      before do
        allow(workflow_event).to receive(:clear_job_id_for_approval)
          .and_raise(Redis::BaseError, 'Redis connection failed')
      end

      it 'allows Redis exceptions to bubble up' do
        expect do
          util.send(:clear_context_for_deleted_parent_workflow, evaluate_on, node)
        end.to raise_error(Redis::BaseError, 'Redis connection failed')
      end
    end
  end
end
