# frozen_string_literal: true
require 'spec_helper'
RSpec.describe AuditLogsController, type: :controller, v2_controller: true do
  include AuditLogsTestHelper
  include WorkspaceTestHelper
  include GroupHelper
  include TestCaseMethods
  before { setup }
  def common_setup
    @account = Account.current
  end

  def wrap_cname(params)
    { audit_log: params }
  end

  it "fetch" do
    @controller.stub(:make_fetch_request, get_audit_res) do
      get(:fetch, params: controller_params)
      assert_response(200)
    end
  end
  it 'requester fetch' do
    requester_id = @account.users.first.id
    @controller.stub(:make_fetch_request, get_audit_res) do
      params = controller_params(type: 'requester', name: ['requester_id', requester_id])
      get(:fetch, params: params[:params])
      assert_response(200)
    end
  end
  it 'agent fetch with requester audit log feature' do
    agent = @account.agents_from_cache.first
    @controller.stub(:make_fetch_request, get_audit_res) do
      params = controller_params(type: 'agent', name: ['agent_id', agent.id])
      get(:fetch, params: params[:params])
      assert_response(200)
    end
  end

  it 'fetch with journey_id parameter' do
    @controller.stub(:make_fetch_request, get_audit_res) do
      params = controller_params(type: 'phase', journey_id: '101')
      get(:fetch, params: params[:params])
      assert_response(200)
    end
  end

  it 'includes journey_id in query params when provided' do
    api_builder = instance_double(AuditLog::RequestBuilder)
    allow(AuditLog::RequestBuilder).to receive(:new).and_return(api_builder)
    allow(api_builder).to receive(:next).and_return(api_builder)
    allow(api_builder).to receive(:between).and_return(api_builder)
    allow(api_builder).to receive(:filter_by_type).and_return(api_builder)
    allow(api_builder).to receive(:filter_by_action).and_return(api_builder)
    allow(api_builder).to receive(:filter_by_actor).and_return(api_builder)
    allow(api_builder).to receive(:filter_by_name).and_return(api_builder)
    allow(api_builder).to receive(:filter_by_workspace).and_return(api_builder)
    allow(api_builder).to receive(:uri).and_return('123')
    allow(api_builder).to receive(:query_params).and_return('type=phase&journey_id=101')

    allow_any_instance_of(AuditLogsController).to receive(:make_fetch_request).and_return(get_audit_res)

    params = controller_params(type: 'phase', journey_id: '101')
    get(:fetch, params: params[:params])

    expect(api_builder).to have_received(:filter_by_name).with(%w[journey_id 101])
    assert_response(200)
  end

  it 'should fetch data export logs', focus: true do
    allow_any_instance_of(AuditLogsController).to receive(:make_fetch_request).and_return(get_audit_res)
    params = controller_params(type: 'data_export')
    get(:fetch, params: params[:params])
    assert_response(200)
  end

  it 'should fetch data export logs with specific source', focus: true do
    allow_any_instance_of(AuditLogsController).to receive(:make_fetch_request).and_return(get_audit_res)
    params = controller_params(type: 'data_export', source: DataExport::EXPORT_TYPE[:ci])
    get(:fetch, params: params[:params])
    assert_response(200)
  end

  it 'should rescue execute if call to Hypertail fails while fetch' do
    agent = @account.agents_from_cache.first
    params = controller_params(type: 'agent', name: ['agent_id', agent.id])
    allow_any_instance_of(FreshpipeServices::ServiceHandler).to receive(:make_request).and_raise(StandardError)
    expect(Rails.logger).to receive(:tagged).with('AUDITLOG-EXPORT').once
    get(:fetch, params: params[:params])
    assert_response(500)
  end
  it "export" do
    params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601 }
    allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
    @controller.stub(:make_export_request, get_job_id) do
      post(:export, params: construct_params(params, params)[:params])
      assert_response(200)
    end
  end
  it 'should rescue execute if call to Hypertail fails while export' do
    params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601 }
    allow_any_instance_of(FreshpipeServices::ServiceHandler).to receive(:make_request).and_raise(StandardError)
    expect(Rails.logger).to receive(:tagged).with('AUDITLOG-EXPORT').once
    post(:export, params: construct_params(params, params)[:params])
    assert_response(500)
  end
  it 'export without any mandatory params' do
    params = {}
    allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
    @controller.stub(:make_export_request, get_job_id) do
      post(:export, params: construct_params(params, params)[:params])
      assert_response(400)
      res = JSON.parse(response.body)
      expect(res['errors'][0]['field']).to eql('since')
      expect(res['errors'][0]['message']).to eql('This field cannot be empty')
      expect(res['errors'][1]['field']).to eql('before')
      expect(res['errors'][1]['message']).to eql('This field cannot be empty')
    end
  end
  it "fetch service down" do
    allow(@controller).to receive(:make_fetch_request).and_return(nil)
    post(:fetch, params: controller_params[:params])
    assert_response(500)
  end
  it "export service down" do
    allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
    allow(@controller).to receive(:make_fetch_request).and_return(nil)
    post(:export, params: construct_params({}, {})[:params])
    assert_response(400)
  end

  it "export with public api" do
    stub_public_api
    params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601 }
    allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
    @controller.stub(:make_export_request, get_job_id) do
      post(:export, params: construct_params(params, params)[:params])
      assert_response(200)
    end
  end
  it "export with public api with ivalid input date format" do
    stub_public_api
    since = Time.zone.parse((Time.zone.now - 30.days).iso8601).strftime("%m-%d-%yT%H:%M:%S")
    params = { since: since, before: Time.zone.now.iso8601 }
    allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
    @controller.stub(:make_export_request, get_job_id) do
      post(:export, params: construct_params(params, params)[:params])
      assert_response(400)
    end
  end
  it "export logs for workflow" do
    begin
      stub_public_api
      @account.features.workflow.create
      workflow1 = FactoryBot.build(:workflow, account_id: @account.id, name: ("created by #{Faker::Name.name}"), description: Faker::Lorem.sentence(word_count: 2), module_id: 1, additional_config: ({}))
      workflow2 = FactoryBot.build(:workflow, account_id: @account.id, name: ("created by #{Faker::Name.name}"), description: Faker::Lorem.sentence(word_count: 2), module_id: 1, additional_config: ({}))
      workflow1.save
      workflow2.parent_id = workflow1.id
      workflow2.save
      params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601, filters: ({ type: (['workflow']), workflow_id: workflow1.id }), format: :json }
      @controller.stub(:make_export_request, get_job_id) do
        post(:export, params: params, format: :json)
        assert_response(200)
      end
    ensure
      @account.features.workflow.destroy
      workflow1.destroy
      workflow2.destroy
    end
  end
  it "export logs for sla policy" do
    begin
      stub_public_api
      actor = @account.system_user_from_cache
      sla_policy = FactoryBot.build(:sla_policies, name: Faker::Lorem.characters(number: 30), description: Faker::Lorem.paragraph, account_id: @account.id)
      sla_policy.save(validate: false)
      params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601, filters: ({ type: (['sla_policy']), sla_policy_id: sla_policy.id, actor: actor.id }) }
      @controller.stub(:make_export_request, get_job_id) do
        post(:export, params: params, format: :json)
        assert_response(200)
      end
    ensure
      sla_policy.destroy
    end
  end
  it "export logs for agent" do
    stub_public_api
    agent = @account.agents_from_cache.first
    params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601, filters: ({ type: (['agent']), agent_id: agent.id }) }
    @controller.stub(:make_export_request, get_job_id) do
      post(:export, params: params, format: :json)
      assert_response(200)
    end
  end
  it 'export logs for unsupported type' do
    stub_public_api
    agent = @account.agents_from_cache.first
    params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601, filters: ({ type: (['users']), agent_id: agent.id }) }
    @controller.stub(:make_export_request, get_job_id) do
      post(:export, params: params, format: :json)
      assert_response(400)
      expect(JSON.parse(@response.body)['errors'].first['field'].eql?('filter_type')).to eq(true)
    end
  end
  it 'export logs for requester' do
    stub_public_api
    requester = @account.users.first
    params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601, filters: ({ type: (['requester']), requester_id: requester.id }) }
    @controller.stub(:make_export_request, get_job_id) do
      post(:export, params: params, format: :json)
      assert_response(200)
    end
  end
  it 'export logs for requester requester id without valid type' do
    stub_public_api
    requester = @account.users.first
    params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601, filters: ({ type: (['agent']), requester_id: requester.id }) }
    @controller.stub(:make_export_request, get_job_id) do
      post(:export, params: params, format: :json)
      assert_response(200)
    end
  end
  it 'export logs for requester invalid requester id' do
    stub_public_api
    requester_id = rand(10000..99999)
    params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601, filters: ({ type: (['requester']), requester_id: requester_id }) }
    @controller.stub(:make_export_request, get_job_id) do
      post(:export, params: params, format: :json)
      assert_response(400)
    end
  end
  it 'export logs for group with invalid group id' do
    stub_public_api
    invalid_group_id = rand(100_000..999_999)
    params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601, filters: ({ type: (['group']), group_id: invalid_group_id }) }
    post(:export, params: params, format: :json)
    assert_response(400)
    expect(JSON.parse(response.body)['errors'].first['field'].eql?('group')).to eq(true)
  end
  it 'export logs for requester with actor id' do
    stub_public_api
    actor_id = @account.users.first.id
    params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601, filters: ({ actor: actor_id }) }
    @controller.stub(:make_export_request, get_job_id) do
      post(:export, params: params, format: :json)
      assert_response(200)
    end
  end
  it 'export logs for requester invalid actor_id' do
    stub_public_api
    actor_id = rand(10000..99999)
    params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601, filters: ({ actor: actor_id }) }
    @controller.stub(:make_export_request, get_job_id) do
      post(:export, params: params, format: :json)
      assert_response(400)
    end
  end
  it "export logs for group" do
    stub_public_api
    group = @account.groups_from_cache.first
    params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601, filters: ({ type: (['group']), group_id: group.id }) }
    @controller.stub(:make_export_request, get_job_id) do
      post(:export, params: params, format: :json)
      assert_response(200)
    end
  end
  it 'export logs for group with valid group id does not add group error' do
    stub_public_api
    group = create_group(@account)
    Account.current.instance_variable_set(:@groups_from_cache, nil)
    params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601, filters: ({ type: (['group']), group_id: group.id }) }
    @controller.stub(:make_export_request, get_job_id) do
      post(:export, params: params, format: :json)
      assert_response(200)
      expect(JSON.parse(response.body)['errors']).to be_blank
    end
  end
  it 'export logs for group with invalid group id when groups_from_cache is nil' do
    stub_public_api
    allow(Account).to receive(:current).and_return(@account)
    allow(@account).to receive(:groups_from_cache).and_return([])
    group_id = 99
    params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601, filters: ({ type: (['group']), group_id: group_id }) }
    post(:export, params: params, format: :json)
    assert_response(400)
    expect(JSON.parse(response.body)['errors'].first['field']).to eq('group')
  end
  it "export logs for change" do
    stub_public_api
    change = @account.stateflows.where(status: ([StateMachine::StateFlow::STATES[:inactive], StateMachine::StateFlow::STATES[:active]])).first
    params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601, filters: ({ type: (%w[change_field change_lifecycle]), change_lifecycle_id: change.id }) }
    @controller.stub(:make_export_request, get_job_id) do
      post(:export, params: params, format: :json)
      assert_response(200)
    end
  end
  it "export logs for ola policy" do
    begin
      stub_public_api
      actor = @account.system_user_from_cache
      ola_policy = FactoryBot.build(:ola_policies, name: Faker::Lorem.characters(number: 5), description: Faker::Lorem.paragraph, account_id: @account.id, parent_entity: 0, policy_type: 1, active: true, is_default: false, conditions: ({ any: ([{ value: 20, operator: 'greater than', evaluate_on: 'ticket', name: 'test' }]) }))
      ola_policy.save(validate: false)
      params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601, filters: ({ type: (['ola_policy']), ola_policy_id: ola_policy.id, actor: actor.id }) }
      @controller.stub(:make_export_request, get_job_id) do
        post(:export, params: params, format: :json)
        assert_response(200)
      end
    ensure
      ola_policy.destroy
    end
  end
  it "export logs for invalid ola policy" do
    stub_public_api
    actor = @account.system_user_from_cache
    params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601, filters: ({ type: (['ola_policy']), ola_policy_id: '99', actor: actor.id }) }
    invalid_policy_id_params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601, filters: ({ type: (['ola_policy']), ola_policy_id: Faker::Number.number(digits: 8).to_i, actor: actor.id }) }
    @controller.stub(:make_export_request, get_job_id) do
      post(:export, params: params, format: :json)
      assert_response(400)
    end
    @controller.stub(:make_export_request, get_job_id) do
      post(:export, params: invalid_policy_id_params, format: :json)
      assert_response(400)
    end
    invalid_policy_id_params[:filters][:type] = ["group"]
    @controller.stub(:make_export_request, get_job_id) do
      post(:export, params: invalid_policy_id_params, format: :json)
    end
  end
  it "sub level" do
    get(:sub_level, params: controller_params(level: 'group')[:params], format: :json)
    assert_response(200)
    expected = Account.current.groups_from_cache.collect do |groups|
      [groups.id, groups.name]
    end
    expect(expected.sort_by { |el| el[0] }).to(eq(JSON.parse(response.body).sort_by { |el| el[0] }))
    get(:sub_level, params: controller_params(level: 'sla_policy')[:params], format: :json)
    assert_response(200)
    expected = Account.current.sla_policies.pluck(:id, :name)
    expect(expected.sort_by { |el| el[0] }).to(eq(JSON.parse(response.body).sort_by { |el| el[0] }))
    get(:sub_level, params: controller_params(level: 'ola_policy')[:params], format: :json)
    assert_response(200)
    expected = Account.current.ola_policies.collect { |ola| [ola.id, ola.name] }
    expect(expected).to(eq(JSON.parse(response.body)))
    get(:sub_level, params: controller_params(level: 'change_lifecycle')[:params], format: :json)
    assert_response(200)
    expected = @account.stateflows.where(status: ([StateMachine::StateFlow::STATES[:inactive], StateMachine::StateFlow::STATES[:active]])).pluck(:id, :name)
    expect(expected.sort_by { |el| el[0] }).to(eq(JSON.parse(response.body).sort_by { |el| el[0] }))
    get(:sub_level, params: controller_params(level: 'actor')[:params], format: :json)
    assert_response(200)
    expected = get_dropdown_values
    expect(expected.sort_by { |el| el[0] }).to(eq(JSON.parse(response.body).sort_by { |el| el[0] }))
    get(:sub_level, params: controller_params(level: 'agent')[:params], format: :json)
    assert_response(200)
    expected = get_dropdown_values(true)
    expect(expected.sort_by { |el| el[0] }).to(eq(JSON.parse(response.body).sort_by { |el| el[0] }))
  end
  it "sub level ola policy" do
    get(:sub_level, params: controller_params(level: 'ola_policy')[:params], format: :json)
    assert_response(200)
    expected = Account.current.ola_policies.collect { |ola| [ola.id, ola.name] }
    expect(expected).to(eq(JSON.parse(response.body)))
  end

  it 'sub level assignment policy' do
    get :sub_level, params: construct_params({ level: 'assignment_policy' })[:params]
    assert_response(200)
    expected = Account.current.assignment_policies.collect { |ap| [ap.id, ap.name] }
    expect(expected).to(eq(JSON.parse(response.body)))
  end

  describe 'sub level journey_name_channel' do
    let(:journey_configs_response) do
      {
        'response_data' => {
          'journeyConfigs' => [
            { 'id' => 1, 'journey_id' => 101, 'name' => 'Journey 1' },
            { 'id' => 2, 'journey_id' => 102, 'name' => 'Journey 2' }
          ]
        }
      }
    end

    let(:mock_response) { instance_double('Response', code: 200, body: journey_configs_response.to_json) }

    before do
      stub_const('JourneyService::Constants::JOURNEY_STATUSES', [0, 1, 2, 3, 4, 5, 6])
      allow(::Journeys::ApiHelper).to receive(:perform_api_call).and_return(mock_response)
      allow(::Journeys::ApiHelper).to receive(:render_response_as_json).and_return(journey_configs_response)
    end

    it 'fetches journey dropdown values successfully' do
      expect(::Journeys::ApiHelper).to receive(:perform_api_call).with(
        :journey_configs,
        { statuses: '0,1,2,3,4,5,6' },
        {},
        :get
      ).and_return(mock_response)
      allow(Rails.logger).to receive(:info)
      expect(::Journeys::ApiHelper).to receive(:render_response_as_json).with(mock_response).and_return(journey_configs_response)
      expect(Rails.logger).to receive(:info).with(/Journey configs API response:/)
      expect(Rails.logger).to receive(:info).with('Successfully fetched 2 journeys from channel API')

      get :sub_level, params: construct_params({ level: 'journey_name_channel' })[:params]

      assert_response(200)
      expected = [[101, 'Journey 1'], [102, 'Journey 2']]
      expect(JSON.parse(response.body)).to eq(expected)
    end

    it 'handles empty journey configs' do
      empty_response = { 'response_data' => { 'journeyConfigs' => [] } }
      allow(::Journeys::ApiHelper).to receive(:render_response_as_json).and_return(empty_response)

      allow(Rails.logger).to receive(:info)
      expect(Rails.logger).to receive(:info).with(/Journey configs API response:/)
      # When journeys array is empty, controller logs "Successfully fetched 0 journeys from channel API" as a warning
      expect(Rails.logger).to receive(:warn).with('Successfully fetched 0 journeys from channel API')

      get :sub_level, params: construct_params({ level: 'journey_name_channel' })[:params]

      assert_response(200)
      expect(JSON.parse(response.body)).to eq([])
    end

    it 'handles API errors gracefully' do
      error = StandardError.new('API connection failed')
      allow(::Journeys::ApiHelper).to receive(:perform_api_call).and_raise(error)
      expect(Rails.logger).to receive(:error).with("Error fetching journey configs from channel API: #{error.message}")

      get :sub_level, params: construct_params({ level: 'journey_name_channel' })[:params]

      assert_response(200)
      expect(JSON.parse(response.body)).to eq([])
    end

    it 'handles nil response from API' do
      allow(::Journeys::ApiHelper).to receive(:perform_api_call).and_return(nil)
      allow(Rails.logger).to receive(:info)
      expect(Rails.logger).to receive(:info).with(/Journey configs API response:/)
      allow(::Journeys::ApiHelper).to receive(:render_response_as_json).with(nil).and_return(nil)
      # When parsed_response is nil, journeys array is empty, so it logs the "Successfully fetched 0 journeys" message
      expect(Rails.logger).to receive(:warn).with('Successfully fetched 0 journeys from channel API')

      get :sub_level, params: construct_params({ level: 'journey_name_channel' })[:params]

      assert_response(200)
      expect(JSON.parse(response.body)).to eq([])
    end

    it 'handles response without journeyConfigs key' do
      response_without_configs = { 'response_data' => {} }
      allow(::Journeys::ApiHelper).to receive(:render_response_as_json).and_return(response_without_configs)
      allow(Rails.logger).to receive(:info)
      expect(Rails.logger).to receive(:info).with(/Journey configs API response:/)
      # When journeyConfigs is missing, journeys array is empty, so it logs the "Successfully fetched 0 journeys" message
      expect(Rails.logger).to receive(:warn).with('Successfully fetched 0 journeys from channel API')

      get :sub_level, params: construct_params({ level: 'journey_name_channel' })[:params]

      assert_response(200)
      expect(JSON.parse(response.body)).to eq([])
    end

    it 'handles response with level as nil' do
      stub_private_api
      response_without_configs = { 'response_data' => {} }
      allow(::Journeys::ApiHelper).to receive(:render_response_as_json).and_return(response_without_configs)
      allow(Rails.logger).to receive(:info)

      get :sub_level, params: construct_params({ level: nil })[:params]

      assert_response(200)
      expect(JSON.parse(response.body)).to eq([])
    end

    it 'handles response with level not present' do
      stub_private_api
      response_without_configs = { 'response_data' => {} }
      allow(::Journeys::ApiHelper).to receive(:render_response_as_json).and_return(response_without_configs)
      allow(Rails.logger).to receive(:info)

      get :sub_level, params: construct_params({ level1: 'value' })[:params]

      assert_response(200)
      expect(JSON.parse(response.body)).to eq([])
    end

    it 'handles response with level as symbol' do
      stub_private_api
      response_without_configs = { 'response_data' => {} }
      allow(::Journeys::ApiHelper).to receive(:render_response_as_json).and_return(response_without_configs)
      allow(Rails.logger).to receive(:info)

      get :sub_level, params: construct_params({ level: :channel_not_present })[:params]

      assert_response(200)
      expect(JSON.parse(response.body)).to eq([])
    end
  end

  it 'sub level data_export when ticket' do
    get :sub_level, params: construct_params({ level: 'data_export' })[:params]
    assert_response(200)
    expected = [DataExport::EXPORT_TYPE[:ticket], 'Ticket'], [DataExport::EXPORT_TYPE[:ci], 'Asset'], [DataExport::EXPORT_TYPE[:application], 'Software'], [DataExport::EXPORT_TYPE[:application_installation], 'Installed Machines'], [DataExport::EXPORT_TYPE[:application_user], 'Software User'], [DataExport::EXPORT_TYPE[:asset_installation], 'Software Installation']
    expect(JSON.parse(response.body)).to(eq(expected))
  end

  it 'sub level data_export when asset' do
    get :sub_level, params: construct_params({ level: 'data_export' })[:params]
    assert_response(200)
    expected = [DataExport::EXPORT_TYPE[:ticket], 'Ticket'], [DataExport::EXPORT_TYPE[:ci], 'Asset'], [DataExport::EXPORT_TYPE[:application], 'Software'], [DataExport::EXPORT_TYPE[:application_installation], 'Installed Machines'], [DataExport::EXPORT_TYPE[:application_user], 'Software User'], [DataExport::EXPORT_TYPE[:asset_installation], 'Software Installation']
    expect(JSON.parse(response.body)).to(eq(expected))
  end

  it 'sub level shows agent, requester when flag is enabled' do
    allow_any_instance_of(Account).to receive(:er_agent_export_audit_log?).and_return(true)
    allow_any_instance_of(Account).to receive(:er_req_export_audit_log?).and_return(true)
    get :sub_level, params: construct_params({ level: 'data_export' })[:params]
    assert_response(200)
    expected = [DataExport::EXPORT_TYPE[:ticket], 'Ticket'], [DataExport::EXPORT_TYPE[:agent], 'Agent'], [DataExport::EXPORT_TYPE[:contact], 'Requester'], [DataExport::EXPORT_TYPE[:ci], 'Asset'], [DataExport::EXPORT_TYPE[:application], 'Software'], [DataExport::EXPORT_TYPE[:application_installation], 'Installed Machines'], [DataExport::EXPORT_TYPE[:application_user], 'Software User'], [DataExport::EXPORT_TYPE[:asset_installation], 'Software Installation']
    expect(JSON.parse(response.body)).to(eq(expected))
  end

  it 'sub level credential' do
    get :sub_level, params: construct_params({ level: 'credential' })[:params]
    assert_response(200)
    expected = Account.current.itil_credentials.collect { |obj| [obj.id, obj.name] }
    expect(expected).to(eq(JSON.parse(response.body)))
  end

  it 'sub level catalog item' do
    get :sub_level, params: construct_params({ level: 'catalog_item' })[:params]
    assert_response(200)
    expected = Account.current.catalog_items.active.collect { |obj| [obj.id, obj.name] }
    expect(expected).to(eq(JSON.parse(response.body)))
  end

  it 'sub level catalog item with workspace id' do
    get :sub_level, params: construct_params({ level: 'catalog_item', workspace_display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})[:params]
    assert_response(200)
    expected = Account.current.catalog_items.active.collect { |obj| [obj.id, obj.name] }
    expect(expected).to(eq(JSON.parse(response.body)))
  end

  it 'sub level catalog item - doc template' do
    get :sub_level, params: construct_params({ level: 'document_template' })[:params]
    assert_response(200)
    expected = Account.current.document_templates.collect { |obj| [obj.id, obj.name] }
    expect(expected).to(eq(JSON.parse(response.body)))
  end

  it 'sub level catalog item - doc template with workspace id' do
    get :sub_level, params: construct_params({ level: 'document_template', workspace_display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})[:params]
    assert_response(200)
    expected = Account.current.document_templates.collect { |obj| [obj.id, obj.name] }
    expect(expected).to(eq(JSON.parse(response.body)))
  end

  it 'sub level catalog item' do
    get :sub_level, params: construct_params({ level: 'document_template', workspace_display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})[:params]
    assert_response(200)
    expected = Account.current.document_templates.collect { |obj| [obj.id, obj.name] }
    expect(expected).to(eq(JSON.parse(response.body)))
  end

  describe 'sub_level workflow actions' do
    let(:mock_workflow_data) do
      [
        [[1, 5], 'Parent Workflow'],
        [[2], 'Standalone Workflow'],
        [[3, 1], 'Child Workflow']
      ]
    end

    before do
      allow_any_instance_of(AuditLogsController).to receive(:get_workflow_ids).and_return(mock_workflow_data)
    end

    context 'when level is workflows' do
      it 'calls get_workflow_ids with workflows type_condition' do
        expect_any_instance_of(AuditLogsController).to receive(:get_workflow_ids).with(anything, 'workflows').and_return(mock_workflow_data)

        get :sub_level, params: construct_params({ level: 'workflows' })[:params]

        assert_response(200)
        expect(JSON.parse(response.body)).to eq(mock_workflow_data)
      end

      it 'uses current_account as context when workspace_display_id is not present' do
        account = Account.current
        expect_any_instance_of(AuditLogsController).to receive(:get_workflow_ids).with(account, 'workflows').and_return(mock_workflow_data)

        get :sub_level, params: construct_params({ level: 'workflows' })[:params]

        assert_response(200)
      end

      it 'uses Workspace.current as context when workspace_display_id is present' do
        workspace = double('workspace', restricted: false)
        allow(Workspace).to receive(:current).and_return(workspace)
        allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
        expect_any_instance_of(AuditLogsController).to receive(:get_workflow_ids).with(workspace, 'workflows').and_return(mock_workflow_data)

        get :sub_level, params: construct_params({ level: 'workflows', workspace_display_id: 1 })[:params]

        assert_response(200)
      end
    end

    context 'when level is workflow' do
      it 'calls get_workflow_ids without type_condition' do
        expect_any_instance_of(AuditLogsController).to receive(:get_workflow_ids).with(anything).and_return(mock_workflow_data)

        get :sub_level, params: construct_params({ level: 'workflow' })[:params]

        assert_response(200)
        expect(JSON.parse(response.body)).to eq(mock_workflow_data)
      end

      it 'uses current_account as context when workspace_display_id is not present' do
        account = Account.current
        expect_any_instance_of(AuditLogsController).to receive(:get_workflow_ids).with(account).and_return(mock_workflow_data)

        get :sub_level, params: construct_params({ level: 'workflow' })[:params]

        assert_response(200)
      end

      it 'uses Workspace.current as context when workspace_display_id is present' do
        workspace = double('workspace', restricted: false)
        allow(Workspace).to receive(:current).and_return(workspace)
        allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
        expect_any_instance_of(AuditLogsController).to receive(:get_workflow_ids).with(workspace).and_return(mock_workflow_data)

        get :sub_level, params: construct_params({ level: 'workflow', workspace_display_id: 1 })[:params]

        assert_response(200)
      end
    end

    context 'when level is subflows' do
      it 'calls get_workflow_ids with subflows type_condition' do
        expect_any_instance_of(AuditLogsController).to receive(:get_workflow_ids).with(anything, 'subflows').and_return(mock_workflow_data)

        get :sub_level, params: construct_params({ level: 'subflows' })[:params]

        assert_response(200)
        expect(JSON.parse(response.body)).to eq(mock_workflow_data)
      end

      it 'uses current_account as context when workspace_display_id is not present' do
        account = Account.current
        expect_any_instance_of(AuditLogsController).to receive(:get_workflow_ids).with(account, 'subflows').and_return(mock_workflow_data)

        get :sub_level, params: construct_params({ level: 'subflows' })[:params]

        assert_response(200)
      end

      it 'uses Workspace.current as context when workspace_display_id is present' do
        workspace = double('workspace', restricted: false)
        allow(Workspace).to receive(:current).and_return(workspace)
        allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
        expect_any_instance_of(AuditLogsController).to receive(:get_workflow_ids).with(workspace, 'subflows').and_return(mock_workflow_data)

        get :sub_level, params: construct_params({ level: 'subflows', workspace_display_id: 1 })[:params]

        assert_response(200)
      end
    end

    context 'when get_workflow_ids returns empty array' do
      before do
        allow_any_instance_of(AuditLogsController).to receive(:get_workflow_ids).and_return([])
      end

      it 'returns empty array for workflows level' do
        get :sub_level, params: construct_params({ level: 'workflows' })[:params]

        assert_response(200)
        expect(JSON.parse(response.body)).to eq([])
      end

      it 'returns empty array for workflow level' do
        get :sub_level, params: construct_params({ level: 'workflow' })[:params]

        assert_response(200)
        expect(JSON.parse(response.body)).to eq([])
      end

      it 'returns empty array for subflows level' do
        get :sub_level, params: construct_params({ level: 'subflows' })[:params]

        assert_response(200)
        expect(JSON.parse(response.body)).to eq([])
      end
    end

    context 'when get_workflow_ids returns nil' do
      before do
        allow_any_instance_of(AuditLogsController).to receive(:get_workflow_ids).and_return(nil)
      end

      it 'returns empty array as fallback for workflows level' do
        get :sub_level, params: construct_params({ level: 'workflows' })[:params]

        assert_response(200)
        expect(JSON.parse(response.body)).to eq([])
      end

      it 'returns empty array as fallback for workflow level' do
        get :sub_level, params: construct_params({ level: 'workflow' })[:params]

        assert_response(200)
        expect(JSON.parse(response.body)).to eq([])
      end

      it 'returns empty array as fallback for subflows level' do
        get :sub_level, params: construct_params({ level: 'subflows' })[:params]

        assert_response(200)
        expect(JSON.parse(response.body)).to eq([])
      end
    end
  end

  it "fetch without feature and workspace id" do
    @controller.stub(:make_fetch_request, get_audit_res) do
      get(:fetch, params: controller_params(workspace_display_id: (Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)))
      assert_response(200)
    end
  end

  it "export without feature and workspace id" do
    params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601 }
    params[:filters] = { workspace_display_id: (Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
    allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
    @controller.stub(:make_export_request, get_job_id) do
      post(:export, params: construct_params(params, params)[:params])
      assert_response(200)
    end
  end

  it 'export API with inaccessible workspace_display_id for private_api' do
    begin(
      stub_private_api
      ws1 = create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false, name: 'HR workspace', template_type: Workspace::TEMPLATE_TYPE[:it])

      allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(AuditLogsController).to receive(:check_user_workspace).and_return(true)
      allow_any_instance_of(User).to receive(:user_workspaces).and_return([@account.workspaces.primary_workspace])
      params = {
        since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601,
        filters: { workspace_display_id: [ws1.display_id] }
      }
      post(:export, params: params)
      assert_response(400)
      expect(JSON.parse(response.body)['errors'].first['message'].eql?('Invalid Workspace')).to eq(true)
    )
    ensure
      (
        stub_public_api
        ws1&.destroy
      )
    end
  end

  it 'export API with workspace_display_id as 0 for private_api' do
    begin(
      stub_private_api
      allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(AuditLogsController).to receive(:check_user_workspace).and_return(true)
      allow_any_instance_of(User).to receive(:user_workspaces).and_return([])
      params = {
        since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601,
        filters: { workspace_display_id: ['0'] }
      }
      post(:export, params: params)
      assert_response(400)
      expect(JSON.parse(response.body)['errors'].first['message'].eql?('Invalid Workspace')).to eq(true)
      expect(JSON.parse(response.body)['description'].eql?('Validation failed')).to eq(true)
    )
    ensure
      (stub_public_api)
    end
  end

  it 'export API with valid workspace_display_id for private_api' do
    begin(
      stub_private_api
      allow_any_instance_of(AuditLogsController).to receive(:make_export_request).and_return(get_job_id)
      allow_any_instance_of(AuditLogsController).to receive(:render).and_return(nil)
      allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(AuditLogsController).to receive(:check_user_workspace).and_return(true)
      allow_any_instance_of(User).to receive(:user_workspaces).and_return([@account.workspaces.primary_workspace])
      params = {
        since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601,
        filters: { workspace_display_id: [@account.workspaces.primary_workspace.id.to_s] }
      }
      post(:export, params: params)
      expect(response).to be_successful
    )
    ensure
      (stub_public_api)
    end
  end

  it 'Private export API with empty filter' do
    begin(
      stub_private_api
      allow_any_instance_of(AuditLogsController).to receive(:make_export_request).and_return(get_job_id)
      allow_any_instance_of(AuditLogsController).to receive(:render).and_return(nil)

      allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(AuditLogsController).to receive(:check_user_workspace).and_return(true)
      allow_any_instance_of(User).to receive(:user_workspaces).and_return([@account.workspaces.primary_workspace])
      params = {
        since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601, webhook: false
      }
      post(:export, params: params)
      expect(response).to be_successful
    )
    ensure
      (stub_public_api)
    end
  end

  it 'private export API with workspace_display_id for default worspace' do
    begin(
      stub_private_api
      allow_any_instance_of(AuditLogsController).to receive(:make_export_request).and_return(get_job_id)
      allow_any_instance_of(AuditLogsController).to receive(:render).and_return(nil)
      allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(AuditLogsController).to receive(:check_user_workspace).and_return(true)
      allow_any_instance_of(User).to receive(:user_workspaces).and_return([@account.workspaces.primary_workspace])
      params = {
        since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601,
        filters: { workspace_display_id: ['0'] }
      }
      post(:export, params: params)
      expect(response).to be_successful
    )
    ensure
      (stub_public_api)
    end
  end

  it "export with public api without feature and workspace id" do
    stub_public_api
    params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601 }
    params[:filters] = { workspace_display_id: (Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
    allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
    @controller.stub(:make_export_request, get_job_id) do
      post(:export, params: construct_params(params, params)[:params])
      assert_response(200)
    end
  end
  it "fetch esm" do
    begin
      (
      stub_public_api
      @account = @account.make_current
      workspace = @account.workspaces.primary_workspace.make_current
      @controller.stub(:make_fetch_request, get_audit_res(workspace.display_id)) do
        get(:fetch, params: controller_params(workspace_display_id: @account.workspaces.first.display_id))
        assert_response(200)
      end)
    ensure

    end
  end
  it "export esm" do
    begin
      (
      @account = @account.make_current
      workspace = @account.workspaces.primary_workspace.make_current
      params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601 }
      params[:filters] = { workspace_display_id: workspace.display_id }
      params[:audit_log] = params.dup
      stubbed_params = ActionController::Parameters.new(params)
      allow_any_instance_of(AuditLogsController).to receive(:params).and_return(stubbed_params)
      allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
      @controller.stub(:make_export_request, get_job_id) do
        post(:export, params: controller_params(params)[:params])
        assert_response(200)
      end)
    ensure

    end
  end
  it "fetch esm invalid workspace id" do
    begin
      (
      stub_public_api
      @account = @account.make_current
      workspace = @account.workspaces.primary_workspace.make_current
      @controller.stub(:make_fetch_request, get_audit_res(workspace.display_id)) do
        get(:fetch, params: controller_params(workspace_display_id: 0))
        assert_response(400)
      end)
    ensure

    end
  end
  it "export esm with public api" do
    begin
      (
      stub_public_api
      @account = @account.make_current
      workspace = @account.workspaces.primary_workspace.make_current
      params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601 }
      params[:filters] = { workspace_display_id: workspace.display_id }
      params[:audit_log] = params.dup
      stubbed_params = ActionController::Parameters.new(params)
      allow_any_instance_of(AuditLogsController).to receive(:params).and_return(stubbed_params)
      allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
      @controller.stub(:make_export_request, get_job_id) do
        post(:export, params: controller_params(params)[:params])
        assert_response(200)
      end)
    ensure

    end
  end
  it "export with public api with invalid workspace id type" do
    begin
      (
      stub_public_api
      @account = @account.make_current
      params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601, workspace_display_id: 'test', format: :json }
      allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
      @controller.stub(:make_export_request, get_job_id) do
        post(:export, params: construct_params(params, params)[:params])
        assert_response(400)
      end)
    ensure

    end
  end
  it "workspace_display_id should be inside filters key" do
    begin
      stub_public_api

      @account = @account.make_current
      params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601, workspace_display_id: 0, format: :json }
      allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
      @controller.stub(:make_export_request, get_job_id) do
        post(:export, params: construct_params(params, params)[:params])
        assert_response(400)
        expect(JSON.parse(@response.body)['errors'].first['field'].eql?('workspace_display_id')).to eq(true)
      end
    ensure

    end
  end
  it "export logs for sla policy esm" do
    begin
      (
      stub_public_api
      @account = @account.make_current
      actor = @account.system_user_from_cache
      sla_policy = FactoryBot.build(:sla_policies, name: Faker::Lorem.characters(number: 30), description: Faker::Lorem.paragraph, account_id: @account.id, workspace_id: @account.workspaces.last.display_id)
      sla_policy.save(validate: false)
      params = { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601, filters: ({ type: (['sla_policy']), sla_policy_id: sla_policy.id, actor: actor.id, workspace_display_id: @account.workspaces.first.display_id }) }
      params[:audit_log] = params.dup
      stubbed_params = ActionController::Parameters.new(params)
      allow_any_instance_of(AuditLogsController).to receive(:params).and_return(stubbed_params)
      allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
      @controller.stub(:make_export_request, get_job_id) do
        post(:export, params: controller_params[:params])
        assert_response(200)
      end
      sla_policy.destroy)
    ensure

    end
  end
  it "sub level esm" do
    begin
      (
      stub_public_api
      @account = @account.make_current
      workspace = @account.workspaces.primary_workspace.make_current
      Account.current.groups_from_cache.each do |group|
        group.workspace_id = workspace.display_id
        group.save!
      end
      get(:sub_level, params: controller_params(level: 'group', workspace_display_id: workspace.display_id)[:params], format: :json)
      assert_response(200)
      expected = Workspace.current.groups_from_cache.collect do |groups|
        [groups.id, groups.name]
      end
      expect(expected.sort_by { |el| el[0] }).to(eq(JSON.parse(response.body).sort_by { |el| el[0] }))
      Account.current.sla_policies.each do |sla|
        sla.workspace_id = workspace.display_id
        sla.save!
      end
      get(:sub_level, params: controller_params(level: 'sla_policy', workspace_display_id: workspace.display_id)[:params], format: :json)
      assert_response(200)
      expected = Workspace.current.ws_sla_policies.pluck(:id, :name)
      expect(expected.sort_by { |el| el[0] }).to(eq(JSON.parse(response.body).sort_by { |el| el[0] })))
    ensure

    end
  end
  it "sub level esm workflows" do
    begin
      @account.features.workflow.create
      workflow1 = FactoryBot.build(:workflow, account_id: @account.id, name: ("created by #{Faker::Name.name}"), description: Faker::Lorem.sentence(word_count: 2), module_id: 1, additional_config: ({}))
      workflow2 = FactoryBot.build(:workflow, account_id: @account.id, name: ("created by #{Faker::Name.name}"), description: Faker::Lorem.sentence(word_count: 2), module_id: 1, additional_config: ({}))
      workflow1.save
      workflow2.parent_id = workflow1.id
      workflow2.save

      stub_public_api
      @account = @account.make_current
      workspace = @account.workspaces.primary_workspace.make_current
      Account.current.workflows.each do |workflow|
        workflow.workspace_id = workspace.display_id
        workflow.save!
      end
      get(:sub_level, params: controller_params(level: 'workflow', workspace_display_id: workspace.display_id)[:params], format: :json)
      assert_response(200)
    ensure
      @account.features.workflow.destroy
      workflow1.destroy
      workflow2.destroy
    end
  end
  it "sub level esm ola policy" do
    begin
      (
      stub_public_api
      @account = @account.make_current
      workspace = @account.workspaces.primary_workspace.make_current
      Account.current.sla_policies.each do |ola|
        ola.workspace_id = workspace.display_id
        ola.save!
      end
      get(:sub_level, params: controller_params(level: 'ola_policy', workspace_display_id: workspace.display_id)[:params], format: :json)
      expected_response = Workspace.current.ws_ola_policies.collect { |ola| [ola.id, ola.name] }
      expect(expected_response).to(eq(JSON.parse(response.body))))
    ensure

    end
  end

  it 'sub level esm credential' do
    begin
      (
      stub_public_api
      @account = @account.make_current
      workspace = @account.workspaces.primary_workspace.make_current
      get(:sub_level, params: controller_params(level: 'credential', workspace_display_id: workspace.display_id)[:params], format: :json)
      expected_response = Workspace.current.ws_itil_credentials.collect { |obj| [obj.id, obj.name] }
      expect(expected_response).to(eq(JSON.parse(response.body))))
    ensure
    end
  end

  it 'exports audit logs for ws_id 0 ' do
    workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false)

    allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
    allow_any_instance_of(AuditLogsController).to receive(:check_user_workspace).and_return(true)
    allow_any_instance_of(User).to receive(:user_workspaces).and_return([workspace])
    params = { :since => (Time.zone.now - 30.days).iso8601, :before => Time.zone.now.iso8601,
               :filters => { workspace_display_id: 0 }, 'audit_log' => { filters: { workspace_display_id: 0 } } }
    c_params = controller_params(params)
    c_params[:params][:filters] = instance_eval(c_params[:params][:filters])
    c_params[:params]['audit_log'] = instance_eval(c_params[:params]['audit_log'])
    @controller.stub(:make_export_request, get_job_id) do
      post(:export, params: c_params[:params])
      assert_response(200)
    end
  end

  it 'should throw error if user has access to none of the workspace' do
    create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false)

    allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
    allow_any_instance_of(AuditLogsController).to receive(:check_user_workspace).and_return(true)
    allow_any_instance_of(User).to receive(:user_workspaces).and_return([])
    params = { :since => (Time.zone.now - 30.days).iso8601, :before => Time.zone.now.iso8601,
               :filters => { workspace_display_id: 0 }, 'audit_log' => { filters: { workspace_display_id: 0 } } }
    c_params = controller_params(params)
    c_params[:params][:filters] = instance_eval(c_params[:params][:filters])
    c_params[:params]['audit_log'] = instance_eval(c_params[:params]['audit_log'])
    @controller.stub(:make_export_request, get_job_id) do
      post(:export, params: c_params[:params])
      assert_response(400)
    end
  end

  it 'exports audit logs for ws_id specified ws_id ' do
    workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false)

    allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
    allow_any_instance_of(AuditLogsController).to receive(:check_user_workspace).and_return(true)
    allow_any_instance_of(User).to receive(:user_workspaces).and_return([workspace])
    params = { :since => (Time.zone.now - 30.days).iso8601, :before => Time.zone.now.iso8601,
               :filters => { workspace_display_id: workspace.display_id }, 'audit_log' => { filters: { workspace_display_id: workspace.display_id } } }
    c_params = controller_params(params)
    c_params[:params][:filters] = instance_eval(c_params[:params][:filters])
    c_params[:params]['audit_log'] = instance_eval(c_params[:params]['audit_log'])
    @controller.stub(:make_export_request, get_job_id) do
      post(:export, params: c_params[:params])
      assert_response(200)
    end
  end

  it 'exports audit logs from user accessible ws if ws id is not provided' do
    workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false)

    allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
    allow_any_instance_of(AuditLogsController).to receive(:check_user_workspace).and_return(true)
    allow_any_instance_of(User).to receive(:user_workspaces).and_return([workspace])
    params = { :since => (Time.zone.now - 30.days).iso8601, :before => Time.zone.now.iso8601,
               'audit_log' => { since: (Time.zone.now - 30.days).iso8601, before: Time.zone.now.iso8601 } }
    c_params = controller_params(params)
    c_params[:params]['audit_log'] = instance_eval(c_params[:params]['audit_log'])
    @controller.stub(:make_export_request, get_job_id) do
      post(:export, params: c_params[:params])
      assert_response(200)
    end
  end

  it 'should throw error if user has access to the specific workspace' do
    workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false)

    allow_any_instance_of(AuditLogsController).to receive(:allowed_to_access?).and_return(true)
    allow_any_instance_of(AuditLogsController).to receive(:check_user_workspace).and_return(true)
    allow_any_instance_of(User).to receive(:user_workspaces).and_return([])
    params = { :since => (Time.zone.now - 30.days).iso8601, :before => Time.zone.now.iso8601,
               :filters => { workspace_display_id: workspace.display_id }, 'audit_log' => { filters: { workspace_display_id: workspace.display_id } } }
    c_params = controller_params(params)
    c_params[:params][:filters] = instance_eval(c_params[:params][:filters])
    c_params[:params]['audit_log'] = instance_eval(c_params[:params]['audit_log'])
    @controller.stub(:make_export_request, get_job_id) do
      post(:export, params: c_params[:params])
      assert_response(400)
    end
  end

  describe '#sanitize_export_timestamps' do
    it 'returns early when since is blank' do
      allow(@controller).to receive(:params).and_return(ActionController::Parameters.new(since: '', before: '1776333599000'))
      @controller.send(:sanitize_export_timestamps)
      expect(@controller.params[:since]).to eq('')
    end

    it 'returns early when before is blank' do
      allow(@controller).to receive(:params).and_return(ActionController::Parameters.new(since: '1776247200000', before: ''))
      @controller.send(:sanitize_export_timestamps)
      expect(@controller.params[:before]).to eq('')
    end

    it 'converts string timestamps to integers and bumps before by 999 ms to capture the full final second' do
      allow(@controller).to receive(:params).and_return(ActionController::Parameters.new(since: '1776247200000', before: '1776333599000'))
      @controller.send(:sanitize_export_timestamps)
      expect(@controller.params[:since]).to eq(1776247200000)
      expect(@controller.params[:before]).to eq(1776333599999)
    end

    it 'caps before to current time when before+999 would exceed now' do
      future_ms = ((Time.zone.now + 1.day).to_f * 1000).to_i.to_s
      allow(@controller).to receive(:params).and_return(ActionController::Parameters.new(since: '1776247200000', before: future_ms))
      @controller.send(:sanitize_export_timestamps)
      expect(@controller.params[:before]).to be <= (Time.zone.now.to_f * 1000).to_i
    end
  end

  describe '#build_audit_request' do
    let(:api_builder) { instance_double(AuditLog::RequestBuilder) }

    before do
      allow(AuditLog::RequestBuilder).to receive(:new).and_return(api_builder)
      allow(api_builder).to receive(:next).and_return(api_builder)
      allow(api_builder).to receive(:between).and_return(api_builder)
      allow(api_builder).to receive(:filter_by_type).and_return(api_builder)
      allow(api_builder).to receive(:filter_by_action).and_return(api_builder)
      allow(api_builder).to receive(:filter_by_actor).and_return(api_builder)
      allow(api_builder).to receive(:filter_by_name).and_return(api_builder)
      allow(api_builder).to receive(:filter_by_workspace).and_return(api_builder)
      allow(api_builder).to receive(:filter_by_export_source).and_return(api_builder)
      allow(api_builder).to receive(:uri).and_return('123')
      allow(api_builder).to receive(:query_params).and_return('')
      allow_any_instance_of(AuditLogsController).to receive(:make_fetch_request).and_return(get_audit_res)
    end

    context 'when er_audit_export_tz_fix? is enabled' do
      before do
        allow_any_instance_of(Account).to receive(:er_audit_export_tz_fix?).and_return(true)
      end

      it 'bumps to_timestamp by 999 ms so the upstream inclusive comparison covers the full final second' do
        # FE sends 23:59:59 in seconds (1776333599) → BE converts to ms (1776333599000)
        # → adds 999 → 1776333599999 (== picked day's 23:59:59.999)
        expect(api_builder).to receive(:between).with(1776247200000, 1776333599999)
        get(:fetch, params: controller_params(from_timestamp: 1776247200, to_timestamp: 1776333599)[:params])
        assert_response(200)
      end
    end

    context 'when er_audit_export_tz_fix? is disabled' do
      before do
        allow_any_instance_of(Account).to receive(:er_audit_export_tz_fix?).and_return(false)
      end

      it 'preserves legacy behaviour without adding 999 ms' do
        expect(api_builder).to receive(:between).with(1776247200000, 1776333599000)
        get(:fetch, params: controller_params(from_timestamp: 1776247200, to_timestamp: 1776333599)[:params])
        assert_response(200)
      end
    end
  end

  describe '#get_workflow_ids' do
    let(:controller) { AuditLogsController.new }
    let(:context) { double('context') }
    let(:account) { double('account') }

    before do
      allow(controller).to receive(:account).and_return(account)
    end

    context 'when er_subflows feature is disabled' do
      before do
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:er_subflows?).and_return(false)
      end

      it 'uses all_event_workflows association regardless of type_condition' do
        all_event_workflows = double('all_event_workflows')
        workflow_relation = double('workflow_relation')
        workflow = double('workflow', id: 1, name: 'Test Workflow', parent_id: nil)

        allow(context).to receive(:all_event_workflows).and_return(all_event_workflows)
        allow(all_event_workflows).to receive(:select).with(:id, :name, :parent_id).and_return(workflow_relation)
        allow(workflow_relation).to receive(:find_each).with(batch_size: 100).and_yield(workflow)

        result = controller.send(:get_workflow_ids, context, 'subflows')

        expect(result).to eq([[[1], 'Test Workflow']])
        expect(context).to have_received(:all_event_workflows)
      end

      it 'returns workflows with no parent hierarchy' do
        all_event_workflows = double('all_event_workflows')
        workflow_relation = double('workflow_relation')
        workflow1 = double('workflow', id: 1, name: 'Workflow 1', parent_id: nil)
        workflow2 = double('workflow', id: 2, name: 'Workflow 2', parent_id: nil)

        allow(context).to receive(:all_event_workflows).and_return(all_event_workflows)
        allow(all_event_workflows).to receive(:select).with(:id, :name, :parent_id).and_return(workflow_relation)
        allow(workflow_relation).to receive(:find_each).with(batch_size: 100).and_yield(workflow1).and_yield(workflow2)

        result = controller.send(:get_workflow_ids, context)

        expect(result).to eq([[[1], 'Workflow 1'], [[2], 'Workflow 2']])
      end
    end

    context 'when er_subflows feature is enabled' do
      before do
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:er_subflows?).and_return(true)
      end

      context 'with type_condition "subflows"' do
        it 'uses all_subflows association' do
          all_workflows = double('all_workflows')
          all_subflows = double('all_subflows')
          workflow_relation = double('workflow_relation')
          subflow = double('subflow', id: 10, name: 'Test Subflow', parent_id: nil)

          allow(context).to receive(:all_workflows).and_return(all_workflows)
          allow(context).to receive(:all_subflows).and_return(all_subflows)
          allow(all_subflows).to receive(:select).with(:id, :name, :parent_id).and_return(workflow_relation)
          allow(workflow_relation).to receive(:find_each).with(batch_size: 100).and_yield(subflow)

          result = controller.send(:get_workflow_ids, context, 'subflows')

          expect(result).to eq([[[10], 'Test Subflow']])
          expect(context).to have_received(:all_subflows)
        end
      end

      context 'with type_condition "workflows"' do
        it 'uses all_event_workflows association' do
          all_workflows = double('all_workflows')
          all_event_workflows = double('all_event_workflows')
          workflow_relation = double('workflow_relation')
          event_workflow = double('event_workflow', id: 20, name: 'Event Workflow', parent_id: nil)

          allow(context).to receive(:all_workflows).and_return(all_workflows)
          allow(context).to receive(:all_event_workflows).and_return(all_event_workflows)
          allow(all_event_workflows).to receive(:select).with(:id, :name, :parent_id).and_return(workflow_relation)
          allow(workflow_relation).to receive(:find_each).with(batch_size: 100).and_yield(event_workflow)

          result = controller.send(:get_workflow_ids, context, 'workflows')

          expect(result).to eq([[[20], 'Event Workflow']])
          expect(context).to have_received(:all_event_workflows)
        end
      end

      context 'with empty type_condition' do
        it 'uses all_event_workflows association' do
          all_event_workflows = double('all_event_workflows')
          workflow_relation = double('workflow_relation')
          workflow = double('workflow', id: 30, name: 'Regular Workflow', parent_id: nil)

          allow(context).to receive(:all_event_workflows).and_return(all_event_workflows)
          allow(all_event_workflows).to receive(:select).with(:id, :name, :parent_id).and_return(workflow_relation)
          allow(workflow_relation).to receive(:find_each).with(batch_size: 100).and_yield(workflow)

          result = controller.send(:get_workflow_ids, context, '')

          expect(result).to eq([[[30], 'Regular Workflow']])
          expect(context).to have_received(:all_event_workflows)
        end
      end
    end

    context 'with workflow parent hierarchy' do
      let(:all_event_workflows) { double('all_event_workflows') }
      let(:workflow_relation) { double('workflow_relation') }
      let(:workflows_finder) { double('workflows_finder') }

      before do
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:er_subflows?).and_return(false)
        allow(context).to receive(:all_event_workflows).and_return(all_event_workflows)
        allow(all_event_workflows).to receive(:select).with(:id, :name, :parent_id).and_return(workflow_relation)
      end

      it 'traverses single level parent hierarchy' do
        parent_workflow = double('parent_workflow', parent_id: nil)
        child_workflow = double('child_workflow', id: 2, name: 'Child Workflow', parent_id: 1)

        allow(workflow_relation).to receive(:find_each).with(batch_size: 100).and_yield(child_workflow)
        allow(context).to receive(:presence).and_return(context)
        allow(context).to receive(:workflows).and_return(workflows_finder)
        allow(workflows_finder).to receive(:select).with(:parent_id).and_return(workflows_finder)
        allow(workflows_finder).to receive(:where).with(id: 1).and_return([parent_workflow])

        result = controller.send(:get_workflow_ids, context)

        expect(result).to eq([[[2, 1], 'Child Workflow']])
      end

      it 'traverses multi-level parent hierarchy' do
        grandparent_workflow = double('grandparent_workflow', parent_id: nil)
        parent_workflow = double('parent_workflow', parent_id: 1)
        child_workflow = double('child_workflow', id: 3, name: 'Child Workflow', parent_id: 2)

        allow(workflow_relation).to receive(:find_each).with(batch_size: 100).and_yield(child_workflow)
        allow(context).to receive(:presence).and_return(context)
        allow(context).to receive(:workflows).and_return(workflows_finder)
        allow(workflows_finder).to receive(:select).with(:parent_id).and_return(workflows_finder)
        allow(workflows_finder).to receive(:where).with(id: 2).and_return([parent_workflow])
        allow(workflows_finder).to receive(:where).with(id: 1).and_return([grandparent_workflow])

        result = controller.send(:get_workflow_ids, context)

        expect(result).to eq([[[3, 2, 1], 'Child Workflow']])
      end

      it 'handles context being nil by falling back to account' do
        parent_workflow = double('parent_workflow', parent_id: nil)
        child_workflow = double('child_workflow', id: 2, name: 'Child Workflow', parent_id: 1)

        allow(workflow_relation).to receive(:find_each).with(batch_size: 100).and_yield(child_workflow)
        allow(context).to receive(:presence).and_return(nil)
        allow(account).to receive(:workflows).and_return(workflows_finder)
        allow(workflows_finder).to receive(:select).with(:parent_id).and_return(workflows_finder)
        allow(workflows_finder).to receive(:where).with(id: 1).and_return([parent_workflow])

        result = controller.send(:get_workflow_ids, context)

        expect(result).to eq([[[2, 1], 'Child Workflow']])
      end

      it 'prevents infinite loops in case of circular parent references' do
        circular_workflow = double('circular_workflow', parent_id: 1)
        child_workflow = double('child_workflow', id: 1, name: 'Circular Workflow', parent_id: 1)

        allow(workflow_relation).to receive(:find_each).with(batch_size: 100).and_yield(child_workflow)
        allow(context).to receive(:presence).and_return(context)
        allow(context).to receive(:workflows).and_return(workflows_finder)
        allow(workflows_finder).to receive(:select).with(:parent_id).and_return(workflows_finder)
        allow(workflows_finder).to receive(:where).with(id: 1).and_return([circular_workflow])

        result = controller.send(:get_workflow_ids, context)

        # Should break the loop and not include duplicate parent_id
        expect(result).to eq([[[1, 1], 'Circular Workflow']])
      end

      it 'handles missing parent workflows gracefully' do
        child_workflow = double('child_workflow', id: 2, name: 'Orphaned Workflow', parent_id: 999)

        allow(workflow_relation).to receive(:find_each).with(batch_size: 100).and_yield(child_workflow)
        allow(context).to receive(:presence).and_return(context)
        allow(context).to receive(:workflows).and_return(workflows_finder)
        allow(workflows_finder).to receive(:select).with(:parent_id).and_return(workflows_finder)
        allow(workflows_finder).to receive(:where).with(id: 999).and_return([])

        result = controller.send(:get_workflow_ids, context)

        expect(result).to eq([[[2, 999], 'Orphaned Workflow']])
      end

      it 'handles parent workflow with nil parent_id returned from database' do
        parent_with_nil = double('parent_with_nil', parent_id: nil)
        child_workflow = double('child_workflow', id: 2, name: 'Child Workflow', parent_id: 1)

        allow(workflow_relation).to receive(:find_each).with(batch_size: 100).and_yield(child_workflow)
        allow(context).to receive(:presence).and_return(context)
        allow(context).to receive(:workflows).and_return(workflows_finder)
        allow(workflows_finder).to receive(:select).with(:parent_id).and_return(workflows_finder)
        allow(workflows_finder).to receive(:where).with(id: 1).and_return([parent_with_nil])

        result = controller.send(:get_workflow_ids, context)

        expect(result).to eq([[[2, 1], 'Child Workflow']])
      end
    end

    context 'with multiple workflows' do
      let(:all_event_workflows) { double('all_event_workflows') }
      let(:workflow_relation) { double('workflow_relation') }

      before do
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:er_subflows?).and_return(false)
        allow(context).to receive(:all_event_workflows).and_return(all_event_workflows)
        allow(all_event_workflows).to receive(:select).with(:id, :name, :parent_id).and_return(workflow_relation)
      end

      it 'processes multiple workflows with mixed hierarchy' do
        parent_workflow = double('parent_workflow', parent_id: nil)
        workflow1 = double('workflow1', id: 1, name: 'Parent Workflow', parent_id: nil)
        workflow2 = double('workflow2', id: 2, name: 'Child Workflow', parent_id: 1)
        workflow3 = double('workflow3', id: 3, name: 'Standalone Workflow', parent_id: nil)

        workflows_finder = double('workflows_finder')

        allow(workflow_relation).to receive(:find_each).with(batch_size: 100)
          .and_yield(workflow1)
          .and_yield(workflow2)
          .and_yield(workflow3)

        allow(context).to receive(:presence).and_return(context)
        allow(context).to receive(:workflows).and_return(workflows_finder)
        allow(workflows_finder).to receive(:select).with(:parent_id).and_return(workflows_finder)
        allow(workflows_finder).to receive(:where).with(id: 1).and_return([parent_workflow])

        result = controller.send(:get_workflow_ids, context)

        expect(result).to eq([
          [[1], 'Parent Workflow'],
          [[2, 1], 'Child Workflow'],
          [[3], 'Standalone Workflow']
        ])
      end
    end

    context 'edge cases' do
      let(:all_event_workflows) { double('all_event_workflows') }
      let(:workflow_relation) { double('workflow_relation') }

      before do
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:er_subflows?).and_return(false)
        allow(context).to receive(:all_event_workflows).and_return(all_event_workflows)
        allow(all_event_workflows).to receive(:select).with(:id, :name, :parent_id).and_return(workflow_relation)
      end

      it 'returns empty array when no workflows exist' do
        allow(workflow_relation).to receive(:find_each).with(batch_size: 100)

        result = controller.send(:get_workflow_ids, context)

        expect(result).to eq([])
      end

      it 'handles workflows with empty or nil names' do
        workflow1 = double('workflow1', id: 1, name: '', parent_id: nil)
        workflow2 = double('workflow2', id: 2, name: nil, parent_id: nil)

        allow(workflow_relation).to receive(:find_each).with(batch_size: 100)
          .and_yield(workflow1)
          .and_yield(workflow2)

        result = controller.send(:get_workflow_ids, context)

        expect(result).to eq([[[1], ''], [[2], nil]])
      end

      it 'uses batch processing with correct batch size' do
        workflow = double('workflow', id: 1, name: 'Test', parent_id: nil)

        expect(workflow_relation).to receive(:find_each).with(batch_size: 100).and_yield(workflow)

        controller.send(:get_workflow_ids, context)
      end
    end
  end
end
