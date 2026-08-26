# frozen_string_literal: true
require 'spec_helper'

describe ::BulkApiAgentsController, type: :controller do
  include BulkImportSpecHelpers

  # Resolve account first so bulk import matches Account.current + acting user from the same seed user (BulkImportConcern).
  let(:account) { @account.make_current }
  let(:user) { account.technicians.first.make_current }
  let(:account_id) { account.id }
  let(:user_id) { user.id }
  let(:processor) { ::BulkImport::Processors::AgentEntityProcessor }
  let(:record_data) do {
    first_name: Faker::Name.first_name,
    last_name: Faker::Name.last_name,
    email: Faker::Internet.email
  }.to_h.with_indifferent_access end

  before do
    @current_user = user.make_current
    @processor_obj = processor.new({
      payload_json: record_data,
      account_id: account_id,
      user_id: user_id,
      bulk_action_name: 'create'
    })
  end

  describe '#bulk api agents controller' do
    context 'when agent creation is successful' do
      it 'creates a agent and returns the success response', testID: 'TC-61809986' do
        result = @processor_obj.process_entity
        expect(result[:id]).not_to be nil
      end
    end

    context 'when agent creation fails on duplicate email' do
      it 'should skip user creation', testID: %w[TC-61809990 TC-61809997 TC-61809998] do
        # create a agent
        result = @processor_obj.process_entity
        expect(result[:id]).not_to be nil
        # create a agent with the same email
        result = @processor_obj.process_entity
        expect(result[:id]).to be nil
        expect(result[:errors]).to eq([{code: 'agent_creation_failed', errors: [{'code' => 'duplicate_value', 'field' => 'email', 'message' => 'A user with this email address already exists.'}]}])
      end
    end

    context 'when response contains message field' do
      before do
        @argument_error_message = 'Invalid request'
        @argument_error_response = { 'message' => @argument_error_message }
      end
      it 'raises ArgumentError when message is present and no errors', testID: %w[TC-61810003 TC-61810004] do
        expect do
          controller.send(:build_result, @argument_error_response, nil, :bad_request)
        end.to raise_error(::ArgumentError, @argument_error_message)
      end
    end

    context 'when response contains no errors and message field' do
      before do
        @response_body = {id: nil}
      end
      it 'returns result with id nil', testID: 'TC-61809993' do
        expect(controller.send(:build_result, @response_body, nil, :bad_request)).to eq(@response_body)
      end
    end

    context 'get_record_id' do
      before do
        @record_id = Faker::Number.number(digits: 3)
        @response_body = {'agent' => {'id' => @record_id}}
      end
      it 'fetches the record id from the response body if item is nil', testID: 'TC-61810020' do
        expect(controller.send(:get_record_id, @response_body)).to eq(@record_id)
      end
    end

    context 'when JobStatusService loads a completed bulk agent job' do
      before do
        @status_job = ::BulkImportJob.create!(
          account_id: account_id,
          entity_type: :agent,
          total_records: 1,
          status: :queued
        )
        @status_job.mark_as_success!
        @job_status_service = ::BulkImport::JobStatusService.new(account_id: account_id, job_id: @status_job.job_id)
      end

      it 'returns JSON with job_id and status for GET-style job polling', testID: 'TC-61810021' do
        result = @job_status_service.fetch_job_status
        expect(result.success?).to be true
        parsed = JSON.parse(result.json_response)
        expect(parsed['job_id']).to eq(@status_job.job_id)
        expect(parsed['status']).to eq('success')
      end
    end

    context 'when payload exceeds max record limit' do
      before do
        @over_limit_records = (1..51).map do |i|
          { 'first_name' => "Agent#{i}", 'email' => "agent#{i}@example.com" }
        end
        @over_limit_payload = { 'records' => @over_limit_records }.to_json
      end

      it 'rejects payloads with more than max allowed records', testID: 'TC-61809987' do
        result = ::BulkImport::ValidationService.call(payload: @over_limit_payload, entity_type: 'agent')
        expect(result.success?).to be false
        expect(result.errors.any? { |e| e[:code] == 'too_many_records' }).to be true
      end
    end

    context 'when agent is created and mapped with valid mandatory fields' do
      it 'creates agent with a valid record id', testID: 'TC-61809989' do
        result = @processor_obj.process_entity
        expect(result[:id]).not_to be_nil
        expect(result[:errors]).to be_nil
      end

      # Ref: app/models/user/freshid_methods.rb#create_freshid_v2_user
      context 'when FreshID org v2 is enabled and the new agent is created in FreshID' do
        # let(:record_data) do
        #   {
        #     first_name: Faker::Name.first_name,
        #     last_name: Faker::Name.last_name,
        #     email: "#{SecureRandom.hex(8)}@example.com"
        #   }.to_h.with_indifferent_access
        # end

        before do
          allow_any_instance_of(::Account).to receive(:freshid_org_v2_enabled?).and_return(true)
          # allow_any_instance_of(::Account).to receive(:organisation_domain).and_return('org.example.com')
          allow_any_instance_of(::Account).to receive(:freshid_account_id).and_return(Faker::Number.number(digits: 12).to_s)
          # allow_any_instance_of(::Account).to receive(:freshid_phase3_enabled?).and_return(false)
          # allow_any_instance_of(::Account).to receive(:er_rbac_platform_integration?).and_return(false)

          # User#freshid_v2_create_user? is false for account admins; for the bulk-created agent’s email only,
          # still allow the FreshID create path (see UserCreateService → create_user_in_fid).
          allow_any_instance_of(::User).to receive(:freshid_v2_create_user?).and_wrap_original do |original, *args|
            user = original.receiver
            ok = original.call(*args)
            next ok if user.email.to_s != record_data[:email].to_s

            ok || (!user.skip_freshid && !user.guest_user?)
          end

          allow_any_instance_of(::User).to receive(:user_already_mapped_in_org?).and_return(false)
          allow_any_instance_of(::User).to receive(:change_in_fid_attributes?).and_return(false)
          allow_any_instance_of(::Freshid::V2::Models::User).to receive(:update).and_return(true)

          @freshid_created_user = Freshid::V2::Models::User.new(
            id: SecureRandom.uuid,
            email: record_data[:email],
            first_name: record_data[:first_name],
            last_name: record_data[:last_name],
            phone: nil,
            mobile: nil,
            job_title: nil,
            locale: 'en',
            timezone: 'UTC',
            status: Freshid::V2::Models::User::STATUSES[:active]
          )
          allow(Freshid::V2::Models::User).to receive(:create).and_return(@freshid_created_user)
        end

        it 'creates the agent and persists FreshID linkage on the new user', testID: 'TC-61810028' do
          result = @processor_obj.process_entity
          expect(result[:id]).not_to be_nil
          expect(result[:errors]).to be_nil
          created = ::User.find_by(id: result[:id])
          expect(created).to be_present
          expect(created.reload.freshid_authorization).to be_present
        end
      end
    end

    context 'per-record success tracking for agent' do
      it 'returns result with non-nil id and no errors on successful creation', testID: 'TC-61809992' do
        result = @processor_obj.process_entity
        expect(result[:id]).not_to be_nil
        expect(result[:errors]).to be_nil
      end
    end

    context 'when one agent record fails and another succeeds' do
      before do
        @failing_data = { first_name: Faker::Name.first_name }.to_h.with_indifferent_access
        @failing_processor = processor.new(
          payload_json: @failing_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
        @succeeding_data = {
          first_name: Faker::Name.first_name,
          last_name: Faker::Name.last_name,
          email: Faker::Internet.unique.email
        }.to_h.with_indifferent_access
        @succeeding_processor = processor.new(
          payload_json: @succeeding_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'failure in one record does not affect subsequent records', testID: 'TC-61809994' do
        @failing_processor.process_entity rescue nil
        succeeding_result = @succeeding_processor.process_entity
        expect(succeeding_result[:id]).not_to be_nil
        expect(succeeding_result[:errors]).to be_nil
      end
    end

    context 'when agent is created without mandatory email' do
      before do
        @no_email_data = {
          first_name: Faker::Name.first_name,
          last_name: Faker::Name.last_name
        }.to_h.with_indifferent_access
        @no_email_processor = processor.new(
          payload_json: @no_email_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'returns error for missing mandatory email field', testID: 'TC-61809995' do
        result = @no_email_processor.process_entity
        expect(parsed_result_error_field(result)).to eq('email')
        expect(parsed_result_error_code(result)).to eq('missing_field')
        expect(result[:id]).to be_nil
      end
    end

    context 'when agent is created with invalid email format' do
      before do
        @invalid_email_data = {
          first_name: Faker::Name.first_name,
          last_name: Faker::Name.last_name,
          email: +'not-a-valid-email'
        }.to_h.with_indifferent_access
        @invalid_email_processor = processor.new(
          payload_json: @invalid_email_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'returns error for invalid email format', testID: 'TC-61809996' do
        result = @invalid_email_processor.process_entity
        expect(parsed_result_error_field(result)).to eq('email')
        expect(parsed_result_error_code(result)).to eq('invalid_value')
        expect(result[:id]).to be_nil
      end
    end

    context 'when agent is created with non-existent department' do
      before do
        @bad_dept_data = record_data.merge(department_ids: [999_999_999])
        @bad_dept_processor = processor.new(
          payload_json: @bad_dept_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'returns error for non-existent department', testID: 'TC-61809999' do
        result = @bad_dept_processor.process_entity
        expect(parsed_result_error_field(result)).to eq('department_ids')
        expect(parsed_result_error_code(result)).to eq('invalid_value')
        expect(result[:id]).to be_nil
      end
    end

    context 'when agent is created with non-existent location' do
      before do
        @bad_location_data = record_data.merge(location_id: 999_999_999)
        @bad_location_processor = processor.new(
          payload_json: @bad_location_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'returns error for non-existent location', testID: 'TC-61810000' do
        result = @bad_location_processor.process_entity
        expect(parsed_result_error_field(result)).to eq('location_id')
        expect(parsed_result_error_code(result)).to eq('invalid_value')
        expect(result[:id]).to be_nil
      end
    end

    context 'when agent is created with invalid language code' do
      before do
        @bad_lang_data = record_data.merge(language: +'xx_INVALID')
        @bad_lang_processor = processor.new(
          payload_json: @bad_lang_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'returns error for invalid language code', testID: 'TC-61810001' do
        result = @bad_lang_processor.process_entity
        expect(parsed_result_error_field(result)).to eq('language')
        expect(parsed_result_error_code(result)).to eq('invalid_value')
        expect(result[:id]).to be_nil
      end
    end

    context 'when agent is created with invalid time_zone' do
      before do
        @bad_tz_data = record_data.merge(time_zone: +'Invalid/Timezone')
        @bad_tz_processor = processor.new(
          payload_json: @bad_tz_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'returns error for invalid time_zone', testID: 'TC-61810002' do
        result = @bad_tz_processor.process_entity
        expect(parsed_result_error_field(result)).to eq('time_zone')
        expect(parsed_result_error_code(result)).to eq('invalid_value')
        expect(result[:id]).to be_nil
      end
    end

    context 'when VIP agent is created via bulk API' do
      before do
        @vip_data = record_data.merge(vip_user: true)
        @vip_processor = processor.new(
          payload_json: @vip_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'creates VIP agent successfully', testID: 'TC-61810006' do
        result = @vip_processor.process_entity
        expect(result[:id]).not_to be_nil
        expect(result[:errors]).to be_nil
      end
    end

    context 'when agent is created with reporting manager in same bulk request' do
      before do
        @manager_data = record_data.merge(reporting_manager_id: user.id)
        @manager_processor = processor.new(
          payload_json: @manager_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'creates agent with reporting manager successfully', testID: 'TC-61810007' do
        result = @manager_processor.process_entity
        migrated_user = find_user_from_result(result)
        expect(migrated_user).not_to be_nil
        expect(migrated_user.reporting_manager_id).to eq(user.id)
      end
    end

    context 'when multiple agents are created with same reporting manager' do
      before do
        @agent1_data = {
          first_name: Faker::Name.first_name,
          last_name: Faker::Name.last_name,
          email: Faker::Internet.unique.email,
          reporting_manager_id: user.id
        }.to_h.with_indifferent_access
        @agent1_processor = processor.new(
          payload_json: @agent1_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
        @agent2_data = {
          first_name: Faker::Name.first_name,
          last_name: Faker::Name.last_name,
          email: Faker::Internet.unique.email,
          reporting_manager_id: user.id
        }.to_h.with_indifferent_access
        @agent2_processor = processor.new(
          payload_json: @agent2_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'creates both agents with the same reporting manager', testID: 'TC-61810008' do
        result1 = @agent1_processor.process_entity
        result2 = @agent2_processor.process_entity
        migrated_user1, migrated_user2 = find_user_from_result(result1), find_user_from_result(result2)
        expect(migrated_user1).not_to be_nil
        expect(migrated_user2).not_to be_nil
        expect(migrated_user1.reporting_manager_id).to eq(user.id)
        expect(migrated_user2.reporting_manager_id).to eq(user.id)
      end
    end

    context 'when agent is added to a group as a member' do
      before do
        account = ::Account.find(account_id)
        @agent_group_id = account.groups.pick(:id)
        @member_data = record_data.merge(member_of: [@agent_group_id].compact)
        @member_processor = processor.new(
          payload_json: @member_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'creates agent as a group member', testID: 'TC-61810010' do
        skip 'no agent groups in account' if @agent_group_id.blank?
        result = @member_processor.process_entity
        migrated_agent = find_user_from_result(result).agent rescue nil
        expect(migrated_agent).not_to be_nil
        expect(migrated_agent.member_group_ids_from_cache).to include(@agent_group_id)
      end
    end

    context 'when agent is added to a group as an observer' do
      before do
        account = ::Account.find(account_id)
        @observer_group_id = account.groups.pick(:id)
        @observer_data = record_data.merge(observer_of: [@observer_group_id].compact)
        @observer_processor = processor.new(
          payload_json: @observer_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'creates agent as a group observer', testID: 'TC-61810011' do
        skip 'no agent groups in account' if @observer_group_id.blank?
        result = @observer_processor.process_entity
        migrated_agent = find_user_from_result(result).agent rescue nil
        expect(migrated_agent).not_to be_nil
        expect(migrated_agent.observer_group_ids_from_cache).to include(@observer_group_id)
      end
    end

    context 'when agents are created across multiple workspaces for ESM', account_mode: :itsm do
      # ITSM/ESM: shared ITSM @account. around runs before outer before(:each) so itsm_user is set for processor setup.
      let(:itsm_account_id) { @account.id }
      let(:itsm_account) { ::Account.fetch_by_id(itsm_account_id) }
      let(:itsm_user) { @itsm_bulk_acting_user }
      let(:account_id) { itsm_account_id }
      let(:account) { itsm_account }
      let(:user) { itsm_user }

      around do |example|
        @account.make_current
        acc = ::Account.fetch_by_id(@account.id)
        @itsm_bulk_acting_user = acc.technicians.first || acc.users.find_by(helpdesk_agent: true)
        skip 'no helpdesk agent user for bulk import' if @itsm_bulk_acting_user.nil?
        example.run
      end

      before do
        ::Workspace.primary_workspace&.make_current
        @processor_obj = processor.new(
          payload_json: record_data,
          account_id: itsm_account_id,
          user_id: itsm_user.id,
          bulk_action_name: 'create'
        )
      end

      it 'creates agent within the current workspace context', testID: 'TC-61810013' do
        result = @processor_obj.process_entity
        expect(result[:id]).not_to be_nil
        expect(result[:errors]).to be_nil
        expect(agent_admin_notification_file_name).to eq('agent_create')
      end
    end

    context 'when agent is created with multiple group_ids' do
      before do
        account = ::Account.find(account_id)
        @two_group_ids = account.groups.limit(2).ids.sort
        @multi_group_data = record_data.merge(group_ids: @two_group_ids)
        @multi_group_processor = processor.new(
          payload_json: @multi_group_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'creates agent with multiple group assignments', testID: 'TC-61810014' do
        skip 'need at least two agent groups in account' if @two_group_ids.size < 2
        result = @multi_group_processor.process_entity
        migrated_agent = find_user_from_result(result).agent rescue nil
        expect(migrated_agent).not_to be_nil
        expect(migrated_agent.member_group_ids_from_cache).to match_array(@two_group_ids)
      end
    end

    context 'when agent is created with multiple department_ids' do
      before do
        ensure_bulk_departments!(account_id, min_count: 2)
        account = ::Account.find(account_id)
        @two_dept_ids = account.departments.limit(2).ids.sort
        @multi_dept_data = record_data.merge(department_ids: @two_dept_ids)
        @multi_dept_processor = processor.new(
          payload_json: @multi_dept_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'creates agent with multiple department assignments', testID: 'TC-61810015' do
        skip 'need at least two departments in account (no workspace)' if @two_dept_ids.size < 2
        result = @multi_dept_processor.process_entity
        migrated_user = find_user_from_result(result)
        expect(migrated_user).not_to be_nil
        expect(migrated_user.department_ids).to match_array(@two_dept_ids)
      end
    end

    context 'when agent is created with custom fields' do
      before do
        account = ::Account.find(account_id)
        account.make_current
        @cf = ensure_bulk_custom_contact_field!(account, for_agent_portal: true)
        cf_key = ::CustomFieldDecorator.display_name(@cf.name)
        @cf_value = +'EMP001'
        custom_fields_data = record_data.merge(custom_fields: { cf_key => @cf_value })
        @custom_fields_processor = processor.new(
          payload_json: custom_fields_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'creates agent with custom fields successfully', testID: 'TC-61810024' do
        result = @custom_fields_processor.process_entity
        migrated_user = find_user_from_result(result)
        expect(migrated_user).not_to be_nil
        expect(migrated_user.custom_field[@cf.name]).to eq(@cf_value)
      end
    end

    context 'when agent is manually edited after bulk upload' do
      before do
        @bulk_create_result = @processor_obj.process_entity
        @agent_user = ::User.find_by(id: @bulk_create_result[:id])
      end

      it 'persists manual edits on the bulk-created agent', testID: 'TC-61810026' do
        expect(@agent_user).to be_present
        new_name = 'BulkEditedAgent'
        @agent_user.update!(first_name: new_name)
        expect(@agent_user.reload.first_name).to eq(new_name)
      end
    end

    context 'when agent is added to departments after bulk upload' do
      before do
        ensure_bulk_departments!(account_id, min_count: 1)
        account = ::Account.find(account_id)
        @department = account.departments.first
        @dept_payload = @department ? record_data.merge(department_ids: [@department.id]) : record_data
        @dept_processor = processor.new(
          payload_json: @dept_payload,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'associates the bulk-created agent with the department', testID: 'TC-61810029' do
        skip 'no departments in account' if @department.blank?
        result = @dept_processor.process_entity
        migrated_user = find_user_from_result(result)
        expect(migrated_user).not_to be_nil
        expect(migrated_user.department_ids).to match_array([@department.id])
      end
    end

    context 'when job status is tracked for completed bulk agent import' do
      before do
        @bulk_job = ::BulkImportJob.create!(
          account_id: account_id,
          entity_type: :agent,
          total_records: 2,
          status: :queued
        )
      end

      it 'marks job as completed after all records are processed', testID: 'TC-61810022' do
        @bulk_job.mark_as_success!
        expect(@bulk_job.reload.status).to eq('success')
        expect(@bulk_job.completed?).to be true
      end

      it 'tracks all records in the job response', testID: 'TC-61810023' do
        ::BulkImportJobRecord.create!(
          account_id: account_id,
          job_id: @bulk_job.job_id,
          record_index: 0,
          status: :success,
          created_entity_id: 1,
          created_entity_type: :agent
        )
        ::BulkImportJobRecord.create!(
          account_id: account_id,
          job_id: @bulk_job.job_id,
          record_index: 1,
          status: :failure,
          error_code: 1001,
          error_message: 'Validation failed'
        )
        expect(@bulk_job.bulk_import_job_records.count).to eq(2)
        expect(@bulk_job.bulk_import_job_records.successful.count).to eq(1)
        expect(@bulk_job.bulk_import_job_records.failed.count).to eq(1)
      end

      it 'returns index, error code and details for failed records', testID: 'TC-61810030' do
        failed_record = ::BulkImportJobRecord.create!(
          account_id: account_id,
          job_id: @bulk_job.job_id,
          record_index: 0,
          status: :failure,
          error_code: 1001,
          error_message: 'Validation failed'
        )
        expect(failed_record.record_index).to eq(0)
        expect(failed_record.error_code).to eq(1001)
        expect(failed_record.formatted_error).to eq({
          code: 1001,
          message: 'Validation failed'
        })
      end
    end

    context 'when API key is enabled for bulk created agent' do
      before do
        @api_key_enabled_data = record_data.merge(api_key_enabled: true)
        @api_key_enabled_processor = processor.new(
          payload_json: @api_key_enabled_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end
      it 'creates agent that supports API key enablement', testID: 'TC-61810031' do
        result = @api_key_enabled_processor.process_entity
        expect(result[:id]).not_to be_nil
        created_user = account.users.find_by(id: result[:id])
        expect(created_user.api_key_enabled).to be true
      end
    end
  end
end
