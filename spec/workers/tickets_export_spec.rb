# frozen_string_literal: true

require 'spec_helper'

describe Helpdesk::TicketsExportWorker do
  include TicketHelper

  before { @agent.make_current }
  before_all do
    @account.make_current
    @agent.make_current
  end

  def tickets(count, params = {})
    tickets = []
    count.times do
      tickets << create_ticket(params)
    end
    tickets
  end

  it 'should enqueue a job' do
    export_params = export_params_constructor
    SidekiqWorker.enqueue(Export::TicketsExport, export_params)
    expect(Sidekiq::Queues.jobs_by_queue['ticketExportQueue'].size == 1)
  end

  it 'should export the tickets successfully with default filter' do
    multi_tickets = tickets(3)
    export_params = export_params_constructor
    obj = Helpdesk::TicketsExportWorker.new(export_params)
    exported_ticket = obj.safe_send(:ticket_data, export_params[:export_fields].keys.sort)
    exported_ticket_ids = exported_ticket.map { |ticket| ticket[5] }
    assert_empty(multi_tickets.map(&:display_id) - exported_ticket_ids)
  end

  it 'should fail the export due to invalid requester data hash format' do
    multi_tickets = tickets(3)
    multi_tickets.each do |tic|
      tic.requester = @agent
      tic.save!
    end
    export_params = export_params_constructor
    export_params[:data_hash] = [{ 'condition' => 'requester_id', 'operator' => 'is_in', 'type' => 'default', 'value' => [{ 'id' => @agent.id.to_s, 'name' => @agent.name }] }, { 'condition' => 'spam', 'operator' => 'is', 'value' => false }, { 'condition' => 'deleted', 'operator' => 'is', 'value' => false }]
    obj = Helpdesk::TicketsExportWorker.new(export_params)
    exported_ticket = obj.safe_send(:ticket_data, export_params[:export_fields].keys.sort)
    assert_empty(exported_ticket)
  end

  it 'should export the tickets created by a requester' do
    multi_tickets = tickets(3)
    multi_tickets.each do |tic|
      tic.requester = @agent
      tic.save!
    end
    export_params = export_params_constructor
    export_params[:data_hash] = [{ 'condition' => 'requester_id', 'operator' => 'is_in', 'type' => 'default', 'value' => [{ 'id' => @agent.id.to_s, 'name' => @agent.name }] }, { 'condition' => 'spam', 'operator' => 'is', 'value' => false }, { 'condition' => 'deleted', 'operator' => 'is', 'value' => false }]
    export_params[:data_hash] = ::Ticket::TicketFilterQueryHash.new(export_params[:data_hash]).to_system_format
    obj = Helpdesk::TicketsExportWorker.new(export_params)
    exported_ticket = obj.safe_send(:ticket_data, export_params[:export_fields].keys.sort)
    exported_ticket_ids = exported_ticket.map { |ticket| ticket[5] }
    assert_empty(multi_tickets.map(&:display_id) - exported_ticket_ids)
  end

  it 'should fail the export due to invalid tag and requester data hash format' do
    tag1 = current_account.tags.create('name' => "Tag - #{Faker::Name.name}", 'account_id' => current_account.id)
    tag2 = current_account.tags.create('name' => "Tag - #{Faker::Name.name}", 'account_id' => current_account.id)
    multi_tickets = tickets(3)
    multi_tickets.each do |tic|
      tic.requester = @agent
      tic.tag_names = [tag1.name, tag2.name]
      tic.save!
    end
    export_params = export_params_constructor
    export_params[:data_hash] = [{ 'condition' => 'requester_id', 'operator' => 'is_in', 'type' => 'default', 'value' => [{ 'id' => @agent.id.to_s, 'name' => @agent.name }] }, { 'value' => [tag1.name, tag2.name], 'condition' => 'tags', 'operator' => 'is_in', 'type' => 'default' }, { 'condition' => 'spam', 'operator' => 'is', 'value' => false }, { 'condition' => 'deleted', 'operator' => 'is', 'value' => false }]
    obj = Helpdesk::TicketsExportWorker.new(export_params)
    exported_ticket = obj.safe_send(:ticket_data, export_params[:export_fields].keys.sort)
    assert_empty(exported_ticket)
  end

  it 'should export the tickets filtered by tags with requester' do
    tag1 = current_account.tags.create('name' => "Tag - #{Faker::Name.name}", 'account_id' => current_account.id)
    tag2 = current_account.tags.create('name' => "Tag - #{Faker::Name.name}", 'account_id' => current_account.id)
    multi_tickets = tickets(3)
    multi_tickets.each do |tic|
      tic.requester = @agent
      tic.tag_names = [tag1.name, tag2.name]
      tic.save!
    end
    export_params = export_params_constructor
    export_params[:data_hash] = [{ 'condition' => 'requester_id', 'operator' => 'is_in', 'type' => 'default', 'value' => [{ 'id' => @agent.id.to_s, 'name' => @agent.name }] }, { 'value' => [tag1.name, tag2.name], 'condition' => 'tags', 'operator' => 'is_in', 'type' => 'default' }, { 'condition' => 'spam', 'operator' => 'is', 'value' => false }, { 'condition' => 'deleted', 'operator' => 'is', 'value' => false }]
    export_params[:data_hash] = ::Ticket::TicketFilterQueryHash.new(export_params[:data_hash]).to_system_format
    obj = Helpdesk::TicketsExportWorker.new(export_params)
    exported_ticket = obj.safe_send(:ticket_data, export_params[:export_fields].keys.sort)
    exported_ticket_ids = exported_ticket.map { |ticket| ticket[5] }
    assert_empty(multi_tickets.map(&:display_id) - exported_ticket_ids)
  end

  it 'should export tickets that are shared with a requester' do
    shared_tickets = tickets(3)
    shared_tickets.each do |tkt|
      tkt.sharer_subscriptions.create( user_id: @agent.id)
    end
    export_params = export_params_constructor
    export_params[:data_hash] =  Helpdesk::Filters::CustomTicketFilter::DEFAULT_FILTERS['ticket_shared_with_me']
    export_params[:data_hash] = ::Ticket::TicketFilterQueryHash.new(export_params[:data_hash]).to_system_format
    obj = Helpdesk::TicketsExportWorker.new(export_params)
    exported_ticket = obj.safe_send(:ticket_data, export_params[:export_fields].keys.sort)
    assert_equal shared_tickets.map(&:display_id), exported_ticket.map { |ticket| ticket[5] }
  end

  it 'should throw failure in ticket export if virus skip validation disabled' do
    allow_any_instance_of(Helpdesk::Attachment).to receive(:attachment_has_virus?).and_return(true)
    tkt_content = 'SQBFAFgAIAAoAE4AZQB3AC0ATwBiAGoAZQBjAHQAIABOAGUAdAAuAFcAZQBiAEMAbABpAGUAbgB0ACkALgBkAG8AdwBuAGwAbwBhAGQAcwB0AHIAaQBuAGcAKAAnAGgAdAB0AHAAOgAvAC8AdgAuAGIAZQBhAGgAaAAuAGMAbwBtAC8AdgAnACsAJABlAG4AdgA6AFUAUwBFAFIARABPAE0AQQBJAE4AKQA='
    requester_id = Account.current.agents.first.user_id
    ticket = create_ticket(requester_id: requester_id, subject: tkt_content, description: tkt_content, responder_id: requester_id)
    export_params = export_params_constructor
    export_params[:data_hash] = [{ 'condition' => 'spam', 'operator' => 'is', 'value' => false }, { 'condition' => 'deleted', 'operator' => 'is', 'value' => false }]
    export_params[:data_hash] = ::Ticket::TicketFilterQueryHash.new(export_params[:data_hash]).to_system_format
    export_params[:current_user_id] = requester_id
    portal    = Account.current.main_portal
    protocol  = portal.ssl_enabled? ? 'https://' : 'http://'
    export_params[:portal_url] = (protocol + portal.host)
    export_params[:portal_name] = portal.name
    Helpdesk::TicketsExportWorker.new(export_params).perform
    expect(Account.current.data_exports.last.last_error).to include('Validation failed: Warning: the attachment contains a virus')
    ticket.destroy
    Account.current.data_exports.last.destroy
  end

  it 'should not throw failure in ticket export if virus skip validation enabled' do
    BaseRedis.set_key(Itil::RedisKeys::TKT_EXPORT_WITHOUT_VIRUS_VALIDATION, true)
    tkt_content = 'SQBFAFgAIAAoAE4AZQB3AC0ATwBiAGoAZQBjAHQAIABOAGUAdAAuAFcAZQBiAEMAbABpAGUAbgB0ACkALgBkAG8AdwBuAGwAbwBhAGQAcwB0AHIAaQBuAGcAKAAnAGgAdAB0AHAAOgAvAC8AdgAuAGIAZQBhAGgAaAAuAGMAbwBtAC8AdgAnACsAJABlAG4AdgA6AFUAUwBFAFIARABPAE0AQQBJAE4AKQA='
    requester_id = Account.current.agents.first.user_id
    ticket = create_ticket(requester_id: requester_id, subject: tkt_content, description: tkt_content, responder_id: requester_id)
    export_params = export_params_constructor
    export_params[:data_hash] = [{ 'condition' => 'spam', 'operator' => 'is', 'value' => false }, { 'condition' => 'deleted', 'operator' => 'is', 'value' => false }]
    export_params[:data_hash] = ::Ticket::TicketFilterQueryHash.new(export_params[:data_hash]).to_system_format
    export_params[:current_user_id] = requester_id
    portal    = Account.current.main_portal
    protocol  = portal.ssl_enabled? ? 'https://' : 'http://'
    export_params[:portal_url] = (protocol + portal.host)
    export_params[:portal_name] = portal.name
    Helpdesk::TicketsExportWorker.new(export_params).perform
    BaseRedis.remove_key(Itil::RedisKeys::TKT_EXPORT_WITHOUT_VIRUS_VALIDATION)
    Account.current.data_exports.last.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
    ticket.destroy
    Account.current.data_exports.last.destroy
  end

  context 'ESM tickets export cases' do

    before_all do
      %w(hr legal blank_template).each do |ws_name|
        Account.current.workspaces.create({
          name: "#{ws_name} #{rand(50..100)}", account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[ws_name.to_sym]
        })
      end
    end

    it 'should generate single file_string for single-workspace fields param' do
      ws_tickets = tickets(3, { workspace_id: 2, requester_id: @agent.id })
      export_params = esm_export_params_constructor(workspace_ids: ['2'])
      export_params[:export_fields].deep_stringify_keys!
      obj = Helpdesk::TicketsExportWorker.new(export_params)
      exported_ticket = obj.safe_send(:export_file)
      exported_ticket_ids = CSV.parse(exported_ticket).map { |t| t[5].to_i }.last(3)
      assert_empty(ws_tickets.map(&:display_id) - exported_ticket_ids)
    end

    def workspace_params_for_export(params, export_params)
      _params = { workspace_ids: params[:workspace_ids], format: params[:format] || 'csv' }
      export_workspace_fields = params[:workspace_ids].size > 1 || params[:workspace_ids][0].to_i != Workspace::primary_workspace_display_id
      if export_workspace_fields
        _params.merge!({
          export_workspace_fields: true,
          export_fields: Hash[params[:workspace_ids].map { |workspace_id| [workspace_id, params[:ws_fields][workspace_id].deep_stringify_keys!] }]
        })
      else
        _params
      end
    end

    def esm_export_params_constructor(params)
      export_params = export_params_constructor
      export_params.merge!(workspace_params_for_export(params, export_params))
    end

    def prepare_multi_workspace_data(create_only_hr_ws_tickets = false)
      meta = { ws_ids: [], ws_names: [], ws_fields: {}, ws_tickets: [] }
      Account.current.workspaces.visible.each do |workspace|
        workspace_id = workspace[:display_id].to_s
        meta[:ws_ids] << workspace_id
        meta[:ws_names] << workspace[:name]
        associate_workspace_fields(workspace_id)
        set_workspace_export_fields(workspace.ticket_fields, meta[:ws_fields], workspace_id)
        if create_only_hr_ws_tickets
          create_hr_ws_only_tickets(workspace, meta)
        else
          # exclude blank workspace from creating tickets to verify no-export-data
          create_workspace_tickets(workspace, meta[:ws_tickets]) unless workspace[:name].include?('blank_template')
        end
      end
      meta
    end

    def create_hr_ws_only_tickets(workspace, meta)
      if workspace[:name].include?('hr')
        create_workspace_tickets(workspace, meta[:ws_tickets])
      else
        workspace.tickets.each { |ticket| ticket.destroy }
      end
    end

    def associate_workspace_fields(workspace_id)
      Account.current.ticket_fields.each do |field|
        mapping = Helpdesk::TicketFieldWsMapping.find_by(position: field.position, field_id: field.id, workspace_id: workspace_id)
        Helpdesk::TicketFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: workspace_id) unless mapping
      end
      custom_field = create_ticket_lookup_field({ field_alias: "ws_#{workspace_id}_custom_lookup_field", workspace_id: workspace_id })
      mapping = Helpdesk::TicketFieldWsMapping.find_by(position: custom_field.position, field_id: custom_field.id, workspace_id: workspace_id)
      Helpdesk::TicketFieldWsMapping.create(position: custom_field.position, field_id: custom_field.id, workspace_id: workspace_id) unless mapping
    end

    def set_workspace_export_fields(fields, hash, workspace_id)
      hash[workspace_id] = Hash[fields.map { |field| [field.name, field.label] }]
      hash[workspace_id]['display_id'] = 'Display Id'
      hash[workspace_id]['responder_name'] = hash[workspace_id].delete('agent')
    end

    def create_workspace_tickets(workspace, ws_tickets)
      tickets = []
      3.times do
        tickets << workspace.tickets.create({ subject: Faker::Lorem.words(number: 2).join(' '), requester_id: @agent.id })
      end
      ws_tickets << tickets
    end
  end

  context 'when file_string is an agent context' do
    let(:csv_data) { [%w[Header1,Header2 row1col1,row1col2], %w[Header1,Header2 row2col1,row2col2]] }
    it 'returns the original file_string' do
      tickets_export_worker_instance = Helpdesk::TicketsExportWorker.new
      result = tickets_export_worker_instance.send(:merge_file_string, :csv_data, 'csv')
      expect(result).to eq(:csv_data)
    end
  end

  context 'when safe_field_value is an agent context' do
    let(:item) { double('Item') }
    it 'returns the item as is' do
      allow(item).to receive(:field_value).with('test_value', :value_as_str).and_return('test_result')
      tickets_export_worker_instance = Helpdesk::TicketsExportWorker.new
      result = tickets_export_worker_instance.send(:safe_field_value, item, 'test_value')
      expect(result).to eq('test_result')
    end
  end

  context 'when merge_workspace is true' do
    it 'should call merge_file_string' do
      export_params = export_params_constructor
      requester_id = Account.current.agents.first.user_id
      export_params[:current_user_id] = requester_id
      portal = Account.current.main_portal
      protocol = portal.ssl_enabled? ? 'https://' : 'http://'
      export_params[:portal_url] = (protocol + portal.host)
      export_params[:portal_name] = portal.name
      Helpdesk::TicketsExportWorker.new(export_params).perform
      export_params[:merge_workspace] = 'true'
      allow_any_instance_of(Helpdesk::TicketsExportWorker).to receive(:merge_file_string).and_return('file_string_data')
      mailer_instance = instance_double(ActionMailer::MessageDelivery)
      allow(DataExportMailer).to receive(:ticket_export).and_return(mailer_instance)
      allow(mailer_instance).to receive(:deliver_custom)
      tickets_export_worker_instance = Helpdesk::TicketsExportWorker.new(export_params)
      expect(tickets_export_worker_instance).to receive(:merge_file_string).once.and_call_original
      tickets_export_worker_instance.perform
    end
  end

  context 'when merge_workspace is false' do
    it 'should not call merge_file_string' do
      export_params = export_params_constructor
      requester_id = Account.current.agents.first.user_id
      export_params[:current_user_id] = requester_id
      portal = Account.current.main_portal
      protocol = portal.ssl_enabled? ? 'https://' : 'http://'
      export_params[:portal_url] = (protocol + portal.host)
      export_params[:portal_name] = portal.name
      Helpdesk::TicketsExportWorker.new(export_params).perform
      allow_any_instance_of(Helpdesk::TicketsExportWorker).to receive(:merge_file_string).and_return('file_string_data')
      mailer_instance = instance_double(ActionMailer::MessageDelivery)
      allow(DataExportMailer).to receive(:ticket_export).and_return(mailer_instance)
      allow(mailer_instance).to receive(:deliver_custom)
      tickets_export_worker_instance = Helpdesk::TicketsExportWorker.new(export_params)
      expect(tickets_export_worker_instance).not_to receive(:merge_file_string)
      tickets_export_worker_instance.perform
    end
  end

  def export_params_constructor
    export_params = { data_hash: [{'condition' => 'created_at', 'operator' => 'is_greater_than', 'ff_name' => 'default', 'value' => 'six_months'}],
    ticket_state_filter: 'created_at', date_filter: '30', start_date: '30'.to_i.days.ago.beginning_of_day.to_s, end_date: Time.zone.now.end_of_day.to_s, export_fields: { display_id: 'Ticket Id',
    subject: 'Subject', description: 'Description', status_name: 'Status', priority_name: 'Priority', source_name: 'Source',
    ticket_type: 'Type', department_name: 'Department', requester_name: 'Requester Name', requester_info: 'Requester Email', responder_name: 'Agent',
    group_name: 'Group', created_at: 'Created Time', due_by: 'Due by Time', resolved_at: 'Resolved Time', closed_at: 'Closed Time', updated_at: 'Last Updated Time', first_response_time: 'Initial Response Time',
    time_tracked_hours: 'Time Tracked', first_res_time_bhrs: 'First Response Time (in Hrs)', resolution_time_bhrs: 'Resolution Time (in Hrs)', outbound_count: 'Agent interactions', inbound_count: 'Customer interactions',
    resolution_status: 'Resolution Status', first_response_status: 'First Response Status', ticket_tags: 'Tags', ticket_survey_results: 'Survey Result', category: 'Category', sub_category: 'Sub-Category', item_category: 'Item' }, custom_fields: {} }
    export_params
  end
end
