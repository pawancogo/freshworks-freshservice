# frozen_string_literal: true
require 'spec_helper'

describe WorkspaceDataMigrationWorker do
  include WorkspaceHelper
  include Ticket::TicketsTestHelper
  include Itil::ItilModuleHelper

  before_all do
    @account.reload
    @source_workspace = create_ws_with_ticket_field_mapping(({primary: true, display_id: Workspace.primary_workspace_display_id}))
    @source_workspace.make_current
    @target_workspace = create_ws_with_ticket_field_mapping({primary: false})
    @user = add_agent(@account, role_ids: [@account.roles.account_admin_role.id], active: 1)
    @agent = @user.agent
    @user.make_current
  end

  context 'ticket migration' do
    before(:each) do
      @params = {
        config: {
            filter_hash: [
                {
                    'value': '2',
                    'condition': 'workspace_id',
                    'operator': 'is',
                    'type': 'default'
                },
                {
                    'value': '1',
                    'condition': 'source',
                    'operator': 'is',
                    'type': 'default'
                }
            ]},
        account_id: Account.current.id,
        migration_type: 'ticket',
        created_by: @user,
        status: 4,
        total_count: 100,
        triggered_at: Time.zone.now.to_s,
        source_workspace_id: @source_workspace.display_id,
        target_workspace_id: @target_workspace.display_id,
      }
      @migration_history = DataMigration.new(@params)
      @migration_history.save!
      @params[:data_migration_id] = @migration_history.id
      @params[:module] = 'ticket'
      @params[:current_user_id] = @user.id
      @params[:validate_response] = { ticket_fields_diff: [{old_name: 'Location', new_name: 'Region'}, {old_name: 'City', new_name: 'Town'}],
                                    service_item_diff: [{category_name: 'Desktop', old_name: 'dell', new_name: 'hp', field_diff: [{old_name: 'Location2', new_name: 'Region2'}, {old_name: 'city2', new_name: 'town2' }]}] }
      @data_mig_record = Account.current.data_migrations.find(@params[:data_migration_id])
      # Sidekiq client middleware (SidekiqBlacklist) calls smembers(BG_BLOCKLIST_QUEUES); mailbox
      # flows use WHITELISTED_MAILBOX_EMAILS — stub any key so enqueue paths do not hit Redis.
      allow(BaseRedis).to receive(:smembers).and_return([])
    end

    it 'triggers export worker' do
      create_ticket({workspace_id: @source_workspace.display_id})
      allow_any_instance_of(User).to receive(:privileged_workspaces_groups_by_scope).and_return({ all: { ws: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID ]}})
      RequestStore[:migration_queue] = nil
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        WorkspaceDataMigrationWorker.new.perform(@params)
        # Check that WorkspaceDataMigrationHandler is enqueued to migration_queue
        # Use the worker's .jobs method similar to FreshPipe.jobs
        handler_jobs = WorkspaceDataMigrationHandler.jobs
        expect(handler_jobs).not_to be_empty
        expect(handler_jobs.first['queue']).to eq('migration_queue')
        # Also check that migration queue is enabled
        expect(Current::MigrationQueue.migration_queue_enabled?).to be true
      end
      RequestStore[:migration_queue] = nil
      # Run inline to actually execute and verify status
      Sidekiq::Testing.inline! do
        WorkspaceDataMigrationWorker.new.perform(@params)
      end
      expect(@migration_history.reload.status).to eq(3)
    end

    it 'enables migration queue to route downstream jobs with lower concurrency' do
      RequestStore[:migration_queue] = nil
      # Enable skip flag to avoid email validation errors during test
      @account.enable_er_skip_disallow_mailbox_email! if @account.respond_to?(:enable_er_skip_disallow_mailbox_email!)
      worker = WorkspaceDataMigrationWorker.new
      # Verify migration queue is enabled by checking it's called
      expect(Current::MigrationQueue).to receive(:enable_migration_queue!).and_call_original
      # Stub methods to avoid running full migration logic
      allow(worker).to receive(:configure_params) do |args|
        worker.instance_variable_set(:@module, args[:module])
        worker.instance_variable_set(:@data_mig_record, @data_mig_record)
      end
      allow(worker).to receive(:get_max_limit).and_return(1000)
      allow(worker).to receive(:export_data).and_return(double(last_error: nil))
      allow(SidekiqWorker).to receive(:enqueue)
      Sidekiq::Testing.inline! do
        worker.perform(@params)
      end
      RequestStore[:migration_queue] = nil
      @account.clear_er_skip_disallow_mailbox_email! if @account.respond_to?(:clear_er_skip_disallow_mailbox_email!)
    end

    it 'routes downstream FreshPipe jobs to migration_queue when migration queue is enabled' do
      # No ticket/setup needed: example only asserts FreshPipe enqueue uses migration_queue.
      RequestStore[:migration_queue] = nil
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        # Simulate a tag update that would enqueue FreshPipe (but won't happen due to skip logic)
        # Instead, we'll directly test that if a job were enqueued, it would go to migration_queue
        Current::MigrationQueue.enable_migration_queue!
        tag = @account.tags.create(name: "TestTag - #{Faker::Name.name}")
        payload = { params: { class_name: 'Helpdesk::Tag', central_properties: { id: tag.id } }, version: 2 }
        LoadBalancedSidekiqWorker.enqueue(FreshPipe, payload)
        job = FreshPipe.jobs.first
        expect(job['queue']).to eq('migration_queue')
        RequestStore[:migration_queue] = nil
      end
    end

    it 'triggers export worker with custom fields including nested fields' do
      options = {}
      options[:field_choices] = [
        { 'label' => 'Australia', 'position' => '0', 'nested_options' => [
          { 'label' => 'New South Wales',
            'position' => '0',
            'nested_options' => [{ 'label' => 'Sydney', 'position' => '0' }] },
          { 'label' => 'Queensland',
            'position' => '0',
            'nested_options' => [{ 'label' => 'Brisbane', 'position' => '0' }] }
        ] }
      ]
      dependent_fields = %w(test_custom_country test_custom_state test_custom_city)
      dependent_tkt_field = create_dependent_custom_field(dependent_fields, options, @source_workspace.display_id)
      level_2_name = dependent_tkt_field.nested_fields.first.name
      level_3_name = dependent_tkt_field.nested_fields.last.name

      global_dependent_field_labels = %w(Faker::Lorem.word, Faker::Lorem.word, Faker::Lorem.word)
      global_dependent_tkt_field = create_dependent_custom_field(global_dependent_field_labels, options, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      gl_level_2_name = global_dependent_tkt_field.nested_fields.first.name
      gl_level_3_name = global_dependent_tkt_field.nested_fields.last.name

      create_ticket({workspace_id: @source_workspace.display_id})
      allow_any_instance_of(User).to receive(:privileged_workspaces_groups_by_scope).and_return({ all: { ws: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] } })
      worker = described_class.new
      worker.instance_variable_set(:@source_workspace, @source_workspace)
      params = worker.send(:add_all_fields, {})
      expect(params[:export_fields]).to include(level_2_name, level_3_name, gl_level_2_name, gl_level_3_name)
      expect(params[:export_fields]).to include('category', 'sub_category', 'item_category')
      remove_instance_variable(:@source_workspace)
    end

    it 'should build multiple attachments in single record' do
      create_ticket({workspace_id: @source_workspace.display_id})
      allow_any_instance_of(User).to receive(:privileged_workspaces_groups_by_scope).and_return({ all: { ws: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID ]}})
      Sidekiq::Testing.inline! do
        WorkspaceDataMigrationWorker.new.perform(@params)
      end
      expect(@data_mig_record.attachments[0].content_file_name).to include('mismatch_fields')
      expect(@data_mig_record.attachments[1].content_file_name).to include('tickets')
      expect(@data_mig_record.attachments[0].description).to eq('mismatch_fields')
      expect(@data_mig_record.attachments[1].description).to eq('tickets')
      expect(@data_mig_record.attachments[0].content_file_name).to include(Time.current.year.to_s)
      expect(@data_mig_record.attachments[1].content_file_name).to include(Time.current.year.to_s)
      expect(@data_mig_record.attachments[0].content_file_name).to include(Date::MONTHNAMES[Time.current.month])
      expect(@data_mig_record.attachments[1].content_file_name).to include(Date::MONTHNAMES[Time.current.month])
    end

    it 'successfully migrates data from source to target workspace' do
      create_ticket({ workspace_id: @source_workspace.display_id })
      expect_any_instance_of(WorkspaceDataMigrationWorker).to receive(:perform).with(@params) do |worker|
        allow(worker).to receive(:handle_success)
      end
      Sidekiq::Testing.inline! do
        WorkspaceDataMigrationWorker.new.perform(@params)
      end
    end
    it 'fails when data limit is exceeded' do
      allow_any_instance_of(Workspace::TicketDataMigration).to receive(:total_records).and_return(1001) # Simulate exceeding limit
      allow_any_instance_of(described_class).to receive(:get_max_limit).and_return(1000)
      Sidekiq::Testing.inline! do
        WorkspaceDataMigrationWorker.new.perform(@params)
      end
      @data_mig_record.reload
      data = @data_mig_record.data
      error_details = JSON.parse(data['error_details'])
      expect(error_details).to have_key('code')
      expect(error_details['code']).to eq('WS::Mig::LIMIT_EXCEEDED')
      expect(error_details['message']).to include('limit exceeded')
      expect(error_details['message']).to include('total: 1001')
      expect(error_details['message']).to include('max: 1000')
    end

    it 'fails when export data returns an error' do
      fake_export = double(
        last_error: StandardError.new('Export failed').tap { |e| e.set_backtrace(["file.rb:10:in `method_name'"]) },
        id: 123
      )
      allow_any_instance_of(described_class).to receive(:export_data).and_return(fake_export)
      Sidekiq::Testing.inline! do
        WorkspaceDataMigrationWorker.new.perform(@params)
      end
      @data_mig_record.reload
      data = @data_mig_record.data
      error_details = JSON.parse(data['error_details'])
      expect(error_details).to have_key('code')
      expect(error_details['code']).to eq('WS::Mig::EXPORT_ERROR')
      expect(data).to have_key('error_details')
      expect(data['error_details']).to include('Export failed')
      expect(data['error_details']).to include('123')

    end

    it 'fails migrating data when got StandardError' do
      create_ticket({ workspace_id: @source_workspace.display_id })
      expect_any_instance_of(WorkspaceDataMigrationWorker).to receive(:perform).with(@params) do |worker|
        allow(worker).to receive(:process_migration_failure)
        raise StandardError, 'Data Migration Failed!'
      end
      Sidekiq::Testing.inline! do
        expect { WorkspaceDataMigrationWorker.new.perform(@params) }.to raise_error(StandardError)
      end
    end

    it 'increments failure counter and fails migration when StandardError occurs' do
      create_ticket({ workspace_id: @source_workspace.display_id })
      failure_counter_key = "#{Itil::RedisKeys::WS_DATA_MIGRATION_FAILURE_COUNTER % { account_id: @account.id }}"
      allow_any_instance_of(Helpdesk::TicketsExportWorker).to receive(:initialize_params).and_raise('Exception to check failure counter')
      expect(@migration_history.reload.status).to eq(4)
      Sidekiq::Testing.inline! do
        3.times do |attempt|
          BaseRedis.set_key(
            Itil::RedisKeys::WS_DATA_MIGRATION % { account_id: Account.current.id },
            { total: 0, completed: 0, failed: 0, job_id: 'sxv-khjsk-hkw21s', status: 1, module: 'ticket' }.to_json
          )
          WorkspaceDataMigrationWorker.new.perform(@params)
          counter = BaseRedis.get_key(failure_counter_key)
          expect(counter).to eq((attempt + 1).to_s)
        end
      end
    end

    it 'fails the migration if count is 0' do
      allow_any_instance_of(Helpdesk::TicketsExportWorker).to receive(:initialize_params).and_raise('Exception')
      WorkspaceDataMigrationWorker.new.perform(@params)
      expect(@migration_history.reload.status).to eq(4)
      @data_mig_record.reload
      data = @data_mig_record.data
      error_details = JSON.parse(data['error_details'])
      expect(error_details).to have_key('code')
      expect(error_details['code']).to eq('WS::Mig::GENERIC_ERROR')
      expect(data).to have_key('error_details')
      expect(data['error_details']).to include('Error while performing ticket data movement')
    end

    it 'fails migration if there is an handler failure' do
      create_ticket({ workspace_id: @source_workspace.display_id })
      allow_any_instance_of(User).to receive(:privileged_workspaces_groups_by_scope).and_return({ all: { ws: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID ]}})
      allow_any_instance_of(Workspace::TicketDataMigration).to receive(:migrate).and_raise('Exception')
      Sidekiq::Testing.inline! do
        WorkspaceDataMigrationWorker.new.perform(@params)
      end
      expect(@migration_history.reload.status).to eq(4)
      @data_mig_record.reload
      data = @data_mig_record.data
      error_details = JSON.parse(data['error_details'])
      expect(error_details).to have_key('code')
      expect(error_details['code']).to eq('WS::Mig::Handler::GENERIC_ERROR')
      expect(data).to have_key('error_details')
      expect(data['error_details']).to include('WorkspaceDataMigrationHandler')
    end

    it 'fails migration if there is an export failure' do
      allow_any_instance_of(Helpdesk::TicketsExportWorker).to receive(:build_file).and_raise('Exception')
      WorkspaceDataMigrationWorker.new.perform(@params)
      expect(@migration_history.reload.status).to eq(4)
      @data_mig_record.reload
      data = @data_mig_record.data
      error_details = JSON.parse(data['error_details'])
      expect(error_details).to have_key('code')
      expect(error_details['code']).to eq('WS::Mig::GENERIC_ERROR')
      expect(data).to have_key('error_details')
      expect(data['error_details']).to include('Error while performing ticket data movement')
    end
  end

  context 'task migration' do
    before(:each) do
      @params = {
        config: {
          filter_hash: [
            {
              'value': '2',
              'condition': 'workspace_id',
              'operator': 'is',
              'type': 'default'
            },
            {
              'value': '3',
              'condition': 'status',
              'operator': 'is',
              'type': 'default'
            },
            {
              'value': 'Helpdesk::Ticket',
              'condition': 'taskable_type',
              'operator': 'is',
              'type': 'default'
            }
          ]},
        account_id: Account.current.id,
        migration_type: 'task',
        created_by: @user,
        status: 4,
        total_count: 100,
        triggered_at: Time.zone.now.to_s,
        source_workspace_id: @source_workspace.display_id,
        target_workspace_id: @target_workspace.display_id,
      }
      @migration_history = DataMigration.new(@params)
      @migration_history.save!
      @params[:data_migration_id] = @migration_history.id
      @params[:module] = 'task'
      @params[:current_user_id] = @user.id
      @params[:validate_response] = { ticket_fields_diff: [{old_name: 'Location', new_name: 'Region'}, {old_name: 'City', new_name: 'Town'}],
                                      service_item_diff: [{category_name: 'Desktop', old_name: 'dell', new_name: 'hp', field_diff: [{old_name: 'Location2', new_name: 'Region2'}, {old_name: 'city2', new_name: 'town2' }]}] }
      @data_mig_record = Account.current.data_migrations.find(@params[:data_migration_id])
    end

    it 'trigger export worker with module as task' do
      ticket = create_ticket({workspace_id: @source_workspace.display_id})
      create_task({taskable_id: ticket.id, taskable_type: 'Helpdesk::Ticket', user_id: @user.id, owner_id: @user.id, status: 3, workspace_id: @source_workspace.display_id})
      Sidekiq::Testing.inline! do
        WorkspaceDataMigrationWorker.new.perform(@params)
      end
      expect(@migration_history.reload.status).to eq(3)
    end

    it 'should build a attachment in single record with module as task' do
      ticket = create_ticket({workspace_id: @source_workspace.display_id})
      create_task({taskable_id: ticket.id, taskable_type: 'Helpdesk::Ticket', user_id: @user.id, owner_id: @user.id, status: 3, workspace_id: @source_workspace.display_id})
      Sidekiq::Testing.inline! do
        WorkspaceDataMigrationWorker.new.perform(@params)
      end
      expect(@data_mig_record.attachments[0].content_file_name).to include('tasks')
      expect(@data_mig_record.attachments[0].content_file_name).to include(Time.current.year.to_s)
      expect(@data_mig_record.attachments[0].content_file_name).to include(Date::MONTHNAMES[Time.current.month])
    end

    it 'successfully migrates data from source to target workspace with module as task' do
      ticket = create_ticket({ workspace_id: @source_workspace.display_id })
      create_task({taskable_id: ticket.id, taskable_type: 'Helpdesk::Ticket', user_id: @user.id, owner_id: @user.id, status: 3, workspace_id: @source_workspace.display_id})
      expect_any_instance_of(WorkspaceDataMigrationWorker).to receive(:perform).with(@params) do |worker|
        allow(worker).to receive(:handle_success)
      end
      Sidekiq::Testing.inline! do
        WorkspaceDataMigrationWorker.new.perform(@params)
      end
    end

    it 'fails migrating data when got StandardError with module as task' do
      ticket = create_ticket({ workspace_id: @source_workspace.display_id })
      create_task({taskable_id: ticket.id, taskable_type: 'Helpdesk::Ticket', user_id: @user.id, owner_id: @user.id, status: 3, workspace_id: @source_workspace.display_id})
      expect_any_instance_of(WorkspaceDataMigrationWorker).to receive(:perform).with(@params) do |worker|
        allow(worker).to receive(:process_migration_failure)
        raise StandardError, 'Data Migration Failed!'
      end
      Sidekiq::Testing.inline! do
        expect { WorkspaceDataMigrationWorker.new.perform(@params) }.to raise_error(StandardError)
      end
    end
  end
end
