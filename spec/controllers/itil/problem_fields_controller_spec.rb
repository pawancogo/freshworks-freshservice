require 'spec_helper'

describe Itil::ProblemFieldsController do
  include Itil::AdminHelper
  include WorkspaceHelper

  setup :activate_authlogic

  let(:module_name) { 'problem' }

  before(:each) do
    login_admin
  end

  it_should_behave_like :CustomFieldActions

  describe 'ESM enabled Account Scenario' do

    before_all do
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
    end

    it 'custom dropdown field should return enabled value in admin page choices' do
      prob_drop_field = create_custom_field('problem', {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})
      picklist_array = prob_drop_field.picklist_values.map { |p| p.value }
      @global_ws.make_current
      prob_drop_field.picklist_values.size.should be_eql(picklist_array.size)
      prob_drop_field.ws_picklist_values.size.should be_eql(picklist_array.size)
    end

    it 'should render the page with field count left by type  for each custom field type' do
      prob_drop_field = create_custom_field('problem', {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})
      picklist_array = prob_drop_field.picklist_values.map { |p| p.value }
      allow_any_instance_of(User).to receive(:user_workspaces).with(:view_admin).and_return(@account.workspaces)
      allow_any_instance_of(Itil::ProblemFieldsController).to receive(:allowed_to_access?).and_return(true)
      @primary_ws.make_current
      get 'index', format: 'json'
      expect(response).to be_successful
    ensure
      Workspace.reset_current
    end

    it 'should return problem cache fields' do
      @account.problem_fields.custom_fields.destroy_all
      # global workspace cache
      @global_ws.make_current
      create_pcr_field_mapping(@account.id, {workspace_id: @global_ws.display_id, type: Itil::ProblemField})
      Workspace.current.problem_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ProblemField', workspace_id: Workspace.current.display_id)
      Workspace.current.clear_problem_cache_variables
      Workspace.current.clear_problem_fields_from_cache
      Workspace.current.memoized_all_problem_fields_by_name
      Workspace.current.memoized_all_problem_fields_by_colname
      Account.current.problem_fields_from_cache
      Account.current.memoized_all_problem_fields_by_name
      Account.current.memoized_all_problem_fields_by_colname
      Account.current.clear_problem_fields_from_cache
      problem_fields = Workspace.current.problem_fields_from_cache
      expect(problem_fields.length).to eq(Workspace.current.problem_fields.length)
      Workspace.current.clear_problem_cache_variables
    end
  end
  # Covers Itil::ProblemFieldsController#reconciliation_field_ids (direct + via #enqueue_field_crud_reconciliation).
  # Run with other tagged Formserv specs:
  #   bundle exec rspec --tag problem_fields_formserv_reconciliation
  describe 'formserv reconciliation enqueue on field CRUD', :problem_fields_formserv_reconciliation do
    let(:controller_instance) { described_class.new }
    let(:form_context) { double('FormContext') }
    let(:form) { double('Form', service_form_id: 'fs-global-123') }
    let(:fields_collection) { double('FieldsCollection', form_context: form_context, payload_fields: []) }
    let(:global_workspace) { double('Workspace', global_workspace?: true, display_id: 0) }

    before do
      allow(form_context).to receive(:get_form).and_return(form)
      allow(Workspace).to receive(:current).and_return(global_workspace)
      allow(Account).to receive(:current).and_return(double('Account', id: 1))
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Reconciliation enqueued after field create
    # Impact: Ensures write consistency is verified for new fields
    it 'enqueues reconciliation with field_create use_case' do
      controller_instance.instance_variable_set(:@formserv_fields_collection, fields_collection)
      controller_instance.send(:track_field_action, :field_create, '101')

      expect(GlobalSidekiqWorker).to receive(:enqueue).with(
        Problem::FormservWriteReconciliationWorker,
        hash_including(
          current_account_id: 1,
          use_case: "field_create",
          form_scope: "global",
          service_form_id: "fs-global-123",
          field_ids: ['101']
        )
      )

      controller_instance.send(:enqueue_field_crud_reconciliation)
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Reconciliation enqueued after field update
    # Impact: Ensures write consistency is verified for updated fields
    it 'enqueues reconciliation with field_update use_case' do
      controller_instance.instance_variable_set(:@formserv_fields_collection, fields_collection)
      controller_instance.send(:track_field_action, :field_update, '202')

      expect(GlobalSidekiqWorker).to receive(:enqueue).with(
        Problem::FormservWriteReconciliationWorker,
        hash_including(
          use_case: "field_update",
          field_ids: ['202']
        )
      )

      controller_instance.send(:enqueue_field_crud_reconciliation)
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Mixed actions produce field_crud use_case
    # Impact: Combined operations are logged correctly for ELK
    it 'uses field_crud use_case when multiple action types are mixed' do
      controller_instance.instance_variable_set(:@formserv_fields_collection, fields_collection)
      controller_instance.send(:track_field_action, :field_create, '101')
      controller_instance.send(:track_field_action, :field_update, '202')

      expect(GlobalSidekiqWorker).to receive(:enqueue).with(
        Problem::FormservWriteReconciliationWorker,
        hash_including(
          use_case: 'field_crud',
          field_ids: %w[101 202]
        )
      )

      controller_instance.send(:enqueue_field_crud_reconciliation)
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Workspace scope includes workspace_id
    # Impact: Correct multi-tenant workspace reconciliation
    it 'includes workspace_id for workspace-scoped forms' do
      workspace = double('Workspace', global_workspace?: false, display_id: 5)
      allow(Workspace).to receive(:current).and_return(workspace)

      controller_instance.instance_variable_set(:@formserv_fields_collection, fields_collection)
      controller_instance.send(:track_field_action, :field_create, '101')

      expect(GlobalSidekiqWorker).to receive(:enqueue).with(
        Problem::FormservWriteReconciliationWorker,
        hash_including(
          form_scope: "workspace",
          workspace_id: 5
        )
      )

      controller_instance.send(:enqueue_field_crud_reconciliation)
    end

    # Classification: Medium Importance
    # Type: Negative Path
    # Scenario: Enqueue failure does not bubble up
    # Impact: Field CRUD must not break if reconciliation enqueue fails
    it 'does not raise when enqueue fails' do
      controller_instance.instance_variable_set(:@formserv_fields_collection, fields_collection)
      controller_instance.send(:track_field_action, :field_create, '101')

      allow(GlobalSidekiqWorker).to receive(:enqueue).and_raise(StandardError, 'redis down')

      expect { controller_instance.send(:enqueue_field_crud_reconciliation) }.not_to raise_error
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: No actions tracked means no enqueue
    # Impact: Avoids unnecessary reconciliation jobs
    it 'does not enqueue when no field actions were tracked' do
      controller_instance.instance_variable_set(:@formserv_fields_collection, fields_collection)

      expect(GlobalSidekiqWorker).not_to receive(:enqueue)
      controller_instance.send(:enqueue_field_crud_reconciliation)
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Form snapshot and reload both lack service_form_id
    # Impact: Skips enqueue without raising (covers blank service_form_id guard)
    it 'does not enqueue when service_form_id cannot be resolved' do
      workspace_ns = double('Workspace', global_workspace?: false, display_id: 2)
      allow(Workspace).to receive(:current).and_return(workspace_ns)
      allow(form_context).to receive(:is_a?).with(Itil::GlobalProblemFormContext).and_return(false)
      controller_instance.instance_variable_set(:@formserv_fields_collection, fields_collection)
      controller_instance.send(:track_field_action, :field_delete, '9')
      allow(form_context).to receive(:get_form).with(workspace_ns).and_return(nil)

      expect(GlobalSidekiqWorker).not_to receive(:enqueue)
      controller_instance.send(:enqueue_field_crud_reconciliation, service_form_id: nil)
    end

    # Classification: Low Importance
    # Type: Edge Case
    # Scenario: reconciliation_field_ids with blank @field_crud_actions
    # Impact: Branch coverage — enqueue skips this method when actions blank, so call directly
    it 'reconciliation_field_ids returns nil when field_crud_actions is blank' do
      controller_instance.instance_variable_set(:@field_crud_actions, [])

      expect(controller_instance.send(:reconciliation_field_ids)).to be_nil
    end
  end

  describe 'placeholder' do
    before(:each) do
      field = Account.current.problem_fields.find_by(field_type: 'default_subject')
      field_options = {}
      field_options[:meta] = {}
      field_options[:meta][:helptext] = '<' + Faker::Lorem.characters(number: 10)
      field.write_attribute('field_options', field_options.to_json)
      field.save
    end
    it 'should return an error when placeholder with special character is sanitized using RailsSanitizer' do
      get :index
      change_field = RailsSanitizer.full_sanitizer.sanitize(assigns(:form_field_json).to_json)
      # using JSON::Ext::Parser to validate instead of directly calling json.parse
      # because json.parse calls the parse method inside json module which uses yajl
      # yajl returns the valid part of the string instead of throwing ParserError in case of invalid format
      expect { JSON::Ext::Parser.new(change_field).parse }.to raise_error(JSON::ParserError)
    end

    it 'should render the page even if the placeholder or helptext has less than the symbol' do
      get :index
      change_field = assigns(:form_field_json).to_json
      expect { JSON::Ext::Parser.new(change_field).parse }.not_to raise_error(JSON::ParserError)
      expect(response).to be_successful
    end

    it 'should render the page even if the placeholder or helptext has less than the' do
      get :index
      expect(response.body). to include('default_description')
      expect(response).to be_successful
    end
  end
end
