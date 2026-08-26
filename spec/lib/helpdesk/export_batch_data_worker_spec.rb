# frozen_string_literal: true
require 'spec_helper'

describe Helpdesk::ExportBatchDataWorker do
  include WorkspaceHelper
  include GroupHelper
  include Export::Util

  setup :activate_authlogic

  before do
    @account.make_current
    @account.reload
    login_admin unless current_user
  end

  before_all do
    @account = Account.current
    @account.data_exports.destroy_all
    @account.reload
    @account.make_current
  end

  after(:all) do
    @account = Account.current || Account.first.make_current
    @account.clear_workspaces_from_cache
  end

  it 'should start data export for all the ws - ESM CASE' do

    @account.reload

    allow_any_instance_of(Helpdesk::ExportBatchDataWorker).to receive(:completed_ws_batches?).and_return(true)
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @primary_ws = Workspace.primary_workspace
    @account.clear_workspaces_from_cache
    @data_export = current_account.data_exports.new(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    @data_export.save
    Account.current.workspaces.each do |workspace|
      next if workspace.global_workspace?
      enqueue_param = {batch_no: 1, offset: 0, entity_count: workspace.tickets.length, workspace_id: workspace.display_id, no_of_batches: 1, email: current_user.email}
      enqueue_param[:entity_type] = 'tickets'
      Helpdesk::ExportBatchDataWorker.new(enqueue_param).export_data
    end
    xml_data = CloudAdapter::Storage.read("#{Export::Util::ACCOUNT_EXPORT_PREFIX}/#{@account.id}/#{@primary_ws.name}/Tickets1_0.xml", S3_CONFIG[:bucket], {region: PodConfig['GLOBAL_REGION']})
    json_ticket = Hash.from_trusted_xml(xml_data)['helpdesk_tickets']
    expect(json_ticket.length).to eq(@primary_ws.tickets.length)
  end

  it 'should start user data export for ESM account' do

    @account.reload

    allow_any_instance_of(Helpdesk::ExportBatchDataWorker).to receive(:completed_ws_batches?).and_return(true)
    workspace = @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @primary_ws = Workspace.primary_workspace
    @data_export = current_account.data_exports.new(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup], status: DataExport::EXPORT_STATUS[:started])
    @data_export.save
    enqueue_param = {batch_no: 1, offset: 0, entity_count: current_account.users.length, workspace_id: workspace.display_id, no_of_batches: 1, email: current_user.email}
    enqueue_param[:entity_type] = 'users'
    Helpdesk::ExportBatchDataWorker.new(enqueue_param).export_data
    xml_data = CloudAdapter::Storage.read("#{Export::Util::ACCOUNT_EXPORT_PREFIX}/#{@account.id}/#{@global_ws.name}/Users1_0.xml", S3_CONFIG[:bucket], {region: PodConfig['GLOBAL_REGION']})
    json_user = Hash.from_trusted_xml(xml_data)['users']
    expect(json_user.length).to eq(@account.reload.users.length)
  end

  it 'should start data export for all the ws - ESM CASE with global ws with skill value' do
    allow(@account).to receive(:agent_skills_configured?).and_return(true)
    @account.reload
    skill = @account.skills.create!(intent: 'issue', entities: 'laptop, macbook', name: 'issue | laptop, macbook')
    ticket = current_account.tickets.first
    ticket.skill_id = skill.id
    ticket.save!
    allow_any_instance_of(Helpdesk::ExportBatchDataWorker).to receive(:completed_ws_batches?).and_return(true)
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @primary_ws = Workspace.primary_workspace
    @account.clear_workspaces_from_cache
    @data_export = current_account.data_exports.new(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    @data_export.save
    Account.current.workspaces.each do |workspace|
      enqueue_param = {batch_no: 1, offset: 0, entity_count: workspace.tickets.length, workspace_id: workspace.display_id, no_of_batches: 1, email: current_user.email}
      enqueue_param[:entity_type] = 'tickets'
      Helpdesk::ExportBatchDataWorker.new(enqueue_param).export_data
    end
    xml_data = CloudAdapter::Storage.read("#{Export::Util::ACCOUNT_EXPORT_PREFIX}/#{@account.id}/#{@primary_ws.name}/Tickets1_0.xml", S3_CONFIG[:bucket], {region: PodConfig['GLOBAL_REGION']})
    json_ticket = Hash.from_trusted_xml(xml_data)['helpdesk_tickets']
    expect(json_ticket.length).to eq(@primary_ws.tickets.length)
  end

  it 'should start data export for all with skill_id wrong value' do
    allow(@account).to receive(:agent_skills_configured?).and_return(true)
    @account.reload
    @account.skills.create!(intent: 'issue', entities: 'laptop, macbook')
    ticket = current_account.tickets.first
    ticket.skill_id = 99999
    ticket.save!
    allow_any_instance_of(Helpdesk::ExportBatchDataWorker).to receive(:completed_ws_batches?).and_return(true)
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @primary_ws = Workspace.primary_workspace
    @account.clear_workspaces_from_cache
    @data_export = current_account.data_exports.new(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    @data_export.save
    Account.current.workspaces.each do |workspace|
      enqueue_param = {batch_no: 1, offset: 0, entity_count: workspace.tickets.length, workspace_id: workspace.display_id, no_of_batches: 1, email: current_user.email}
      enqueue_param[:entity_type] = 'tickets'
      Helpdesk::ExportBatchDataWorker.new(enqueue_param).export_data
    end
    xml_data = CloudAdapter::Storage.read("#{Export::Util::ACCOUNT_EXPORT_PREFIX}/#{@account.id}/#{@primary_ws.name}/Tickets1_0.xml", S3_CONFIG[:bucket], {region: PodConfig['GLOBAL_REGION']})
    json_ticket = Hash.from_trusted_xml(xml_data)['helpdesk_tickets']
    expect(json_ticket.length).to eq(@primary_ws.tickets.length)
  end

  it 'should start data export for all the ws - ESM CASE with global ws with skill' do
    allow(@account).to receive(:agent_skills_configured?).and_return(true)
    @account.reload
    allow_any_instance_of(Helpdesk::ExportBatchDataWorker).to receive(:completed_ws_batches?).and_return(true)
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @primary_ws = Workspace.primary_workspace
    @account.clear_workspaces_from_cache
    @data_export = current_account.data_exports.new(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    @data_export.save
    Account.current.workspaces.each do |workspace|
      enqueue_param = {batch_no: 1, offset: 0, entity_count: workspace.tickets.length, workspace_id: workspace.display_id, no_of_batches: 1, email: current_user.email}
      enqueue_param[:entity_type] = 'tickets'
      Helpdesk::ExportBatchDataWorker.new(enqueue_param).export_data
    end
    xml_data = CloudAdapter::Storage.read("#{Export::Util::ACCOUNT_EXPORT_PREFIX}/#{@account.id}/#{@primary_ws.name}/Tickets1_0.xml", S3_CONFIG[:bucket], {region: PodConfig['GLOBAL_REGION']})
    json_ticket = Hash.from_trusted_xml(xml_data)['helpdesk_tickets']
    expect(json_ticket.length).to eq(@primary_ws.tickets.length)
  end

  it 'should start data export for all the ws - ESM CASE with global ws' do

    @account.reload

    allow_any_instance_of(Helpdesk::ExportBatchDataWorker).to receive(:completed_ws_batches?).and_return(true)
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @primary_ws = Workspace.primary_workspace
    @account.clear_workspaces_from_cache
    @data_export = current_account.data_exports.new(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    @data_export.save
    Account.current.workspaces.each do |workspace|
      enqueue_param = {batch_no: 1, offset: 0, entity_count: workspace.tickets.length, workspace_id: workspace.display_id, no_of_batches: 1, email: current_user.email}
      enqueue_param[:entity_type] = 'tickets'
      Helpdesk::ExportBatchDataWorker.new(enqueue_param).export_data
    end
    xml_data = CloudAdapter::Storage.read("#{Export::Util::ACCOUNT_EXPORT_PREFIX}/#{@account.id}/#{@primary_ws.name}/Tickets1_0.xml", S3_CONFIG[:bucket], {region: PodConfig['GLOBAL_REGION']})
    json_ticket = Hash.from_trusted_xml(xml_data)['helpdesk_tickets']
    expect(json_ticket.length).to eq(@primary_ws.tickets.length)
  end

  it 'should send restricted workspace and restricted groups export mail' do

    @account.reload

    allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(true)
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @primary_ws = Workspace.primary_workspace
    @restricted_group = create_group(@account, {restricted: true, workspace_id: @primary_ws.display_id})
    @account.instance_variable_set(:@groups_from_cache, nil)
    @restricted_ws = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, display_id: (@account.workspaces.maximum(:display_id) + 3))
    @restricted_ws.save!
    @restricted_ws.restricted = true
    @restricted_ws.save!
    @account.clear_workspaces_from_cache
    @data_export = current_account.data_exports.new(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    @data_export.save
    enqueue_param = {batch_no: 1, offset: 0, entity_count: current_account.tickets.length, workspace_id: @restricted_ws.display_id, no_of_batches: 1, email: current_user.email}
    enqueue_param[:entity_type] = 'tickets'
    Helpdesk::ExportBatchDataWorker.new(enqueue_param).export_data
    job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
    success = false
    job.each do |value|
      next unless value["args"][0]["performable"].include?("account_export")
      success = true
      value["args"][0]["performable"].should include(I18n.t('mailer_notifier.security_notification.data_export.subject', account_name: @account.name ))
      break
    end
    expect( success == true )
    @restricted_group.destroy
    @account.instance_variable_set(:@groups_from_cache, nil)
  end

  it 'should send restricted workspace export mail' do

    @account.reload

    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @primary_ws = Workspace.primary_workspace
    @restricted_ws = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, display_id: (@account.workspaces.maximum(:display_id) + 3))
    @restricted_ws.save!
    @restricted_ws.restricted = true
    @restricted_ws.save!
    @account.clear_workspaces_from_cache
    @data_export = current_account.data_exports.new(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    @data_export.save
    enqueue_param = {batch_no: 1, offset: 0, entity_count: current_account.tickets.length, workspace_id: @restricted_ws.display_id, no_of_batches: 1, email: current_user.email}
    enqueue_param[:entity_type] = 'tickets'
    Helpdesk::ExportBatchDataWorker.new(enqueue_param).export_data
    job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
    success = false
    job.each do |value|
      next unless value["args"][0]["performable"].include?("account_export")
      success = true
      value["args"][0]["performable"].should include(I18n.t('mailer_notifier.security_notification.data_export.subject', account_name: @account.name ))
      break
    end
    expect( success == true )
  end

  it 'should send restricted workspace export mail if flag is enabled' do

    @account.reload

    allow_any_instance_of(Account).to receive(:itsm_irp_agent_skills?).and_return(true)
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @primary_ws = Workspace.primary_workspace
    @restricted_ws = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, display_id: (@account.workspaces.maximum(:display_id) + 3))
    @restricted_ws.save!
    @restricted_ws.restricted = true
    @restricted_ws.save!
    @account.clear_workspaces_from_cache
    @data_export = current_account.data_exports.new(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    @data_export.save
    enqueue_param = {batch_no: 1, offset: 0, entity_count: current_account.tickets.length, workspace_id: @restricted_ws.display_id, no_of_batches: 1, email: current_user.email}
    enqueue_param[:entity_type] = 'tickets'
    Helpdesk::ExportBatchDataWorker.new(enqueue_param).export_data
    job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
    success = false
    job.each do |value|
      next unless value["args"][0]["performable"].include?("account_export")
      success = true
      value["args"][0]["performable"].should include(I18n.t('mailer_notifier.security_notification.data_export.subject', account_name: @account.name ))
      break
    end
    expect( success == true )
  end

  it 'should send restricted group export mail' do

    @account.reload

    allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(true)
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @primary_ws = Workspace.primary_workspace
    @restricted_group = create_group(@account, {restricted: true, workspace_id: @primary_ws.display_id})
    @account.instance_variable_set(:@groups_from_cache, nil)
    @account.clear_workspaces_from_cache
    @data_export = current_account.data_exports.new(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    @data_export.save
    enqueue_param = {batch_no: 1, offset: 0, entity_count: current_account.tickets.length, workspace_id: @global_ws.display_id, no_of_batches: 1, email: current_user.email}
    enqueue_param[:entity_type] = 'tickets'
    Helpdesk::ExportBatchDataWorker.new(enqueue_param).export_data
    job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
    success = false
    job.each do |value|
      next unless value["args"][0]["performable"].include?("account_export")
      success = true
      value["args"][0]["performable"].should include(I18n.t('mailer_notifier.security_notification.data_export.subject', account_name: @account.name ))
      break
    end
    expect( success == true )
    @restricted_group.destroy
    @account.instance_variable_set(:@groups_from_cache, nil)
  end

  it 'should get the export status of ws' do
    @data_export = current_account.data_exports.new(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    @data_export.save
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @primary_ws = Workspace.primary_workspace
    @primary_ws.make_current
    update_ticket_batch_status(1, DataExport::EXPORT_BATCH_STATUS[:enqueued])
    enqueue_param = {batch_no: 1, offset: 0, entity_count: current_account.tickets.length,  workspace_id: @primary_ws.display_id, no_of_batches: 1, email: current_user.email}
    enqueue_param[:entity_type] = 'tickets'
    test_instance = Helpdesk::ExportBatchDataWorker.new(enqueue_param)
    result = test_instance.safe_send(:all_ws_batch_complete?)
    expect(result).to be_falsey
  end

  it 'should not trigger the export unless all modules completed' do
    @data_export = current_account.data_exports.new(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    @data_export.save
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @primary_ws = Workspace.primary_workspace
    @primary_ws.make_current
    enqueue_param = {batch_no: 1, offset: 0, entity_count: current_account.tickets.length,  workspace_id: @primary_ws.display_id, no_of_batches: 1, email: current_user.email}
    enqueue_param[:entity_type] = 'tickets'
    ws_batch_key = Redis::RedisKeys.multi_key(:export_batch_status, Account.current.id, @primary_ws.display_id.to_i)
    BaseRedis::SpamWatcher.add_to_hash(ws_batch_key, 'Tickets', DataExport::EXPORT_BATCH_STATUS[:started])
    test_instance = Helpdesk::ExportBatchDataWorker.new(enqueue_param)
    result = test_instance.safe_send(:all_ws_batch_complete?)
    expect(result).to be_falsey
  end

  it 'should skip batch if already completed' do
    @data_export = current_account.data_exports.new(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    @data_export.save
    @primary_ws = Workspace.primary_workspace.make_current
    enqueue_param = {batch_no: 1, offset: 0, entity_count: current_account.tickets.length, workspace_id: @primary_ws.display_id, no_of_batches: 1, email: current_user.email}
    enqueue_param[:entity_type] = 'tickets'
    send("update_#{enqueue_param[:entity_type].singularize}_batch_status", enqueue_param[:batch_no], DataExport::EXPORT_BATCH_STATUS[:completed])
    allow(Rails.logger).to receive(:info).and_call_original
    Helpdesk::ExportBatchDataWorker.new(enqueue_param).export_data
    expect(Rails.logger).to have_received(:info).with("Tickets - batch: #{enqueue_param[:batch_no]} already completed for account/ws: #{current_account.id}/#{Workspace.current.try(:display_id)}")
  end

  it 'should terminate export if any exception occurs' do
    @data_export = current_account.data_exports.create(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    @primary_ws = Workspace.primary_workspace.make_current
    enqueue_param = {batch_no: 1, offset: 0, entity_count: 100, workspace_id: @primary_ws.display_id, no_of_batches: 1, email: current_user.email}
    enqueue_param[:entity_type] = 'tickets'
    test_instance = Helpdesk::ExportBatchDataWorker.new(enqueue_param)
    exception_msg = 'Test Exception'
    allow(test_instance).to receive(:get_iterator).and_raise(StandardError, exception_msg)
    test_instance.export_data
    expect(@data_export.reload.status).to be_eql DataExport::EXPORT_STATUS[:terminated]
    expect(@data_export.reload.last_error.starts_with?(exception_msg)).to be_truthy
  end

  describe 'error handling with primary/replica fix' do
    before do
      @data_export = current_account.data_exports.create(
        user_id: current_user.try(:id),
        source: DataExport::EXPORT_TYPE[:backup],
        status: DataExport::EXPORT_STATUS[:started]
      )
      @primary_ws = Workspace.primary_workspace.make_current
      @enqueue_param = {
        batch_no: 1,
        offset: 0,
        entity_count: 100,
        workspace_id: @primary_ws.display_id,
        no_of_batches: 1,
        email: current_user.email,
        entity_type: 'tickets',
        domain: current_account.full_domain,
        export_id: @data_export.id,
        data_export_id: @data_export.id
      }
      @test_instance = Helpdesk::ExportBatchDataWorker.new(@enqueue_param)

      # Common stubs for all tests in this context
      allow(Sharding).to receive(:run_on_replica).and_yield
      allow(Sharding).to receive(:run_on_primary).and_yield
      allow(@test_instance).to receive(:remove_hash_values)
      allow(@test_instance).to receive(:empty_batch_processing_queue)
      allow(Rails.logger).to receive(:info).and_call_original
      allow(NewRelic::Agent).to receive(:notice_error)

      # Set default exception for get_iterator (can be overridden in tests via instance variables)
      @exception_class = StandardError
      @exception_message = 'Default exception'
      allow(@test_instance).to receive(:get_iterator) do
        raise @exception_class, @exception_message
      end
    end

    it 'should use primary database when handling exceptions' do
      exception_msg = 'Test Exception in get_iterator'
      @exception_class = StandardError
      @exception_message = exception_msg

      # Verify Sharding.run_on_primary is called for error handling
      expect(Sharding).to receive(:run_on_primary).and_yield

      @test_instance.export_data

      expect(Rails.logger).to have_received(:info).with("#{current_account.id} Export process has been failed with error: #{exception_msg}")
      expect(NewRelic::Agent).to have_received(:notice_error).with(instance_of(StandardError))
      expect(@data_export.reload.status).to be_eql DataExport::EXPORT_STATUS[:terminated]
      expect(@data_export.reload.last_error).to include(exception_msg)
    end

    it 'should successfully terminate data_export on primary database when exception occurs', testID: 'TC-61809755' do
      exception_msg = 'Database query timeout'
      @exception_class = StandardError
      @exception_message = exception_msg

      initial_status = @data_export.status
      expect(initial_status).to be_eql DataExport::EXPORT_STATUS[:started]

      @test_instance.export_data

      expect(Rails.logger).to have_received(:info).with("#{current_account.id} Export process has been failed with error: #{exception_msg}")
      expect(NewRelic::Agent).to have_received(:notice_error).with(instance_of(StandardError))
      @data_export.reload
      expect(@data_export.status).to be_eql DataExport::EXPORT_STATUS[:terminated]
      expect(@data_export.terminated?).to be_truthy
      expect(@data_export.last_error).to include(exception_msg)
      expect(@data_export.last_error.split("\n").length).to be > 1
    end

    it 'should handle exceptions outside replica block to prevent read-only errors' do
      exception_msg = 'Query execution was interrupted'
      @exception_class = Mysql2::Error
      @exception_message = exception_msg

      # Should not raise Mysql2::Error about read-only
      expect { @test_instance.export_data }.not_to raise_error

      expect(Rails.logger).to have_received(:info).with("#{current_account.id} Export process has been failed with error: #{exception_msg}")
      expect(NewRelic::Agent).to have_received(:notice_error).with(instance_of(Mysql2::Error))
      @data_export.reload
      expect(@data_export.status).to be_eql DataExport::EXPORT_STATUS[:terminated]
    end
  end

  it 'should resume from the recent file during restart' do
    @data_export = current_account.data_exports.create(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
    enqueue_param = { batch_no: 3, offset: 0, entity_count: DataExport::EXPORT_DATA_SPLIT_LIMIT, workspace_id: @global_ws.display_id, no_of_batches: 1, email: current_user.email, file_size: DataExport::USER_BATCH_SIZE }
    enqueue_param[:entity_type] = 'users'
    test_instance = Helpdesk::ExportBatchDataWorker.new(enqueue_param)
    allow(test_instance).to receive(:get_batch_offset).and_return(2000)
    test_instance.export_data
    expect(batch_status('users', enqueue_param[:batch_no])).to be_eql(DataExport::EXPORT_BATCH_STATUS[:completed])
  end
end
