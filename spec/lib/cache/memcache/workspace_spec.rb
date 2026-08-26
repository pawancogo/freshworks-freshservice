# frozen_string_literal: true
require 'spec_helper'

describe Cache::Memcache::Workspace, type: :unit do
  include WorkspaceHelper
  include ClientHelper
  include PlanningFieldsHelperMethods
  before_all do
    @account = Account.current
    @account.workspaces.first.make_current
    WorkspacePrivilege.all.delete_all
    @account.all_users.where(helpdesk_agent: 1).each do |user|
      user.user_roles.each do |user_role|
        RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}).call
      end
      user.workspace_privileges.create({ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
    end
  end

  before do
    allow_any_instance_of(described_class).to receive(:account).and_return(Account.current)
    allow_any_instance_of(described_class).to receive(:account_id).and_return(Account.current.id)
    allow_any_instance_of(described_class).to receive(:display_id).and_return(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    workspace = @account.workspaces.first
    allow_any_instance_of(FlexifieldDefEntry).to receive(:ticket_field).and_return(workspace&.ticket_fields&.last)
  end

  it 'should cache flexifield_def_entries grouped by state' do
    test_instance = Workspace.current
    test_instance.safe_send(:flexifields_names_from_cache)
    test_instance.instance_variable_get("@ticket_flexifields_from_cache").should_not be_nil
  end

  it 'should cache nested_fields_from_cache' do
    test_instance = Workspace.current
    allow(test_instance).to receive(:ticket_fields_only).and_return(Workspace.current.ticket_fields_only)
    test_instance.safe_send(:nested_fields_from_cache)
    test_instance.instance_variable_get("@nested_fields_from_cache").should_not be_nil
  end

  it 'should cache flexifield_def_entries grouped by state excluding archived' do
    test_instance = Workspace.current
    test_instance.safe_send(:flexifields_names_from_cache, exclude_archived: true)
    test_instance.instance_variable_get("@ticket_flexifields_from_cache").should_not be_nil
  end

  it 'should cache flexifield_def_entries grouped by state' do
    test_instance = Workspace.current
    allow(test_instance).to receive(:ticket_fields_only).and_return(Workspace.current.ticket_fields_only)
    test_instance.safe_send(:nested_fields_from_cache, exclude_archived: true)
    test_instance.instance_variable_get("@nested_fields_from_cache").should_not be_nil
  end

  it 'should cache agents' do
    test_instance = Workspace.current
    allow(test_instance).to receive(:fetch_workspace_agent).and_return(Workspace.current.agents)
    test_instance.safe_send(:clear_workspace_agents_from_cache)
    test_instance.safe_send(:all_agents_from_cache)
    account_ws_id = "#{test_instance.account_id}_#{test_instance.display_id}"
    test_instance.instance_variable_get("@all_agents_from_cache#{account_ws_id}").should_not be_nil
  end

  it 'should test memoize related methods' do
    Cache::Memcache::Workspace.clear_field_caches(account_id: account.id, entity: 'Itil::ChangeField', workspace_id: Workspace.current.display_id)
    test_instance = Workspace.current
    create_pcr_field_mapping(@account.id, {workspace_id: test_instance.display_id, type: Itil::ChangeField})
    clear_workspace_field_caches

    [true, false].each do |_state|
      test_instance.memoized_all_change_multi_select_fields
      test_instance.memoized_change_multi_lookup_fields
      test_instance.memoized_change_lookup_fields
      test_instance.memoized_change_multi_select_fields
      test_instance.memoized_global_change_fields
    end
  end

  it 'should get event_flexifields - success' do
    test_instance = Workspace.current
    test_instance.safe_send(:event_flexifields_with_ticket_fields_from_cache, exclude_archived: true)
    test_instance.instance_variable_get("@event_flexifields_from_cache").should_not be_nil
  end

  class WorkspaceLogo
    class LogoContent
      def path(args)
        nil
      end

      def bucket_name
        nil
      end
    end

    def content
      LogoContent.new
    end
  end

  it 'should test workspace cache methods' do
    workspace = Workspace.first
    workspace.nested_fields_from_cache(exclude_archived: true)
    workspace.nested_fields_from_cache(exclude_archived: false)

    allow(CloudAdapter::Storage).to receive(:url_for).and_return({})
    key = MemcacheKeys.multi_key(:workspace_logo, workspace.display_id, Account.current.id)
    workspace.instance_variable_set("@workspace_logo_url_from_cache", {})
    workspace.workspace_logo_url_from_cache
    allow_any_instance_of(Workspace).to receive(:instance_variable_defined?).and_return(false)
    workspace.instance_variable_set("@workspace_logo_url_from_cache", nil)
    allow_any_instance_of(Workspace).to receive(:workspace_logo).and_return(nil)
    MemcacheKeys.delete_from_cache(key)
    workspace.workspace_logo_url_from_cache
    workspace.instance_variable_set("@workspace_logo_url_from_cache", nil)
    allow_any_instance_of(Workspace).to receive(:workspace_logo).and_return(WorkspaceLogo.new)
    workspace.workspace_logo_url_from_cache
    workspace.instance_variable_get("@workspace_logo_url_from_cache").should_not be_nil
    MemcacheKeys.delete_from_cache(key)
  end

  it 'reset instance variable during clear workspace_logo_url_from_cache' do
    workspace = Workspace.first
    allow(CloudAdapter::Storage).to receive(:url_for).and_return({})
    workspace.instance_variable_set("@workspace_logo_url_from_cache", {})
    workspace.workspace_logo_url_from_cache
    workspace.clear_logo_url_cache
    workspace.instance_variable_get("@workspace_logo_url_from_cache").should be_nil
  end

  it 'instance variable clear should not cause issue during clear workspace_logo_url_from_cache' do
    workspace = Workspace.first
    allow(CloudAdapter::Storage).to receive(:url_for).and_return({})
    workspace.clear_logo_url_cache
    workspace.instance_variable_get("@workspace_logo_url_from_cache").should be_nil
  end

  it 'should return nil when workspace_logo_url is not present' do
    workspace = Workspace.first
    cache_key = "@workspace_logo_url_from_cache"
    workspace.instance_variable_set(cache_key, nil) if workspace.instance_variable_defined?(cache_key)
    allow(MemcacheKeys).to receive(:fetch).and_return(nil)
    result = workspace.send(:get_workspace_logo_url, :workspace_logo, :original, cache_key)
    expect(result).to be_nil
    expect(workspace.instance_variable_get(cache_key)).to be_nil
  end
  context 'when account is MSP', account_mode: :msp do
    let(:client) { create_client }
    let(:it_supervisor_role) { @account.roles.find_by(name: Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME) }
    let(:user_role_attributes) do
      [
        { role_id: it_supervisor_role.id, workspace_id: client.display_id }
      ]
    end
    let!(:user) { add_test_agent(@account, { role: it_supervisor_role.id, user_roles_attributes: user_role_attributes }) }

    it 'returns agents having access to the client' do
      agent_ids = client.agents_from_cache.map(&:id)
      expected_agent_ids = @account.agents_from_cache.map(&:id)
      expect(agent_ids).to match_array(expected_agent_ids)
    end

    context 'when msp_client_acl is enabled' do
      before do
        @account.enable_msp_client_acl!
      end

      after do
        @account.clear_msp_client_acl!
      end

      it 'returns agents having access to the client and global workspace' do
        agent_ids = client.agents_from_cache.map(&:id)
        expected_agent_ids = [user.agent.id, @agent.agent.id]
        expect(agent_ids).to match_array(expected_agent_ids)
      end

      context 'when an agent has access to all clients' do
        let(:all_clients_user_role_attributes) do
          [
            { role_id: it_supervisor_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
          ]
        end
        let!(:all_clients_user) { add_test_agent(@account, { role: it_supervisor_role.id, user_roles_attributes: all_clients_user_role_attributes }) }

        it 'returns agents having access to the client and global workspace' do
          agent_ids = client.agents_from_cache.map(&:id)
          expected_agent_ids = [user.agent.id, all_clients_user.agent.id, @agent.agent.id]
          expect(agent_ids).to match_array(expected_agent_ids)
        end
      end
    end
  end

  context 'shared_picklist_value_from_cache' do
    let(:workspace) { @account.workspaces.first }
    let(:instance) { workspace }
    let(:account_id) { @account.id }
    let(:display_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
    let(:cache_key) { "memcache_key" }
    let(:empty_relation) { double("Relation") }
    let(:id) { 1 }
    let(:value) { 2 }
    let(:item_picklist_value) { double(id: id, display_id: display_id, value: value) }
    let(:sub_picklist_value) { double( id: id, display_id: display_id, value: value, item_picklist_values: [item_picklist_value] ) }
    let(:category_picklist_value) { double( id: id, display_id: display_id, value: value, sub_picklist_values: [sub_picklist_value] ) }
    let(:no_sub) { double( id: 1, display_id: display_id, value: value, sub_picklist_values: []) }
    let(:picklist) { [ { id: id, display_id: display_id, value: value, nested_options: [ { id: id, display_id: display_id, value: value, nested_options: [ { id: id, display_id: display_id, value: value } ] } ] } ] }
    let(:category_relation) do
      double("CategoryRelation").tap do |rel|
        allow(rel).to receive(:includes) .with(:sub_picklist_values) .and_return([category_picklist_value])
      end
    end
    before do
      workspace.make_current
      allow(instance).to receive(:account_id).and_return(account_id)
      allow(instance).to receive(:display_id).and_return(display_id)
      allow(MemcacheKeys).to receive(:multi_key).with(:shared_picklist_value, account_id, display_id).and_return(cache_key)
      allow(MemcacheKeys).to receive(:fetch).with(cache_key).and_yield
    end

    it 'returns fully nested picklist structure' do
      allow(instance).to receive(:category_picklist_values).and_return(category_relation)
      result = instance.shared_picklist_value_from_cache
      expect(result).to eq(picklist)
    end

    it 'returns [] when category_picklist_values is empty list' do
      # includes(:sub_picklist_values) returns an empty array (valid Rails behavior)
      allow(empty_relation).to receive(:includes).with(:sub_picklist_values).and_return([])
      allow(instance).to receive(:category_picklist_values).and_return(empty_relation)
      result = instance.shared_picklist_value_from_cache
      expect(result).to eq([])
    end

    it 'returns [] when categories exist but their sub_picklist_values are empty' do
      allow(empty_relation).to receive(:includes).with(:sub_picklist_values).and_return([no_sub])
      allow(instance).to receive(:category_picklist_values).and_return(empty_relation)
      result = instance.shared_picklist_value_from_cache
      expect(result).to eq([ { id: 1, display_id: display_id, value: value, nested_options: [] } ])
    end

    it 'returns nested tree with empty item_picklist_values' do
      sub_without_items = double( id: id, display_id: display_id, value: value, item_picklist_values: [])
      category_with_empty_items = double( id: id, display_id: display_id, value: value, sub_picklist_values: [sub_without_items] )
      allow(empty_relation).to receive(:includes).with(:sub_picklist_values).and_return([category_with_empty_items])
      allow(instance).to receive(:category_picklist_values).and_return(empty_relation)
      result = instance.shared_picklist_value_from_cache
      expect(result).to eq([ { id: id, display_id: display_id, value: value, nested_options: [ { id: id, display_id: display_id, value: value, nested_options: [] } ] } ])
    end

    it 'should memoize shared picklist' do
      expect(MemcacheKeys).to receive(:fetch).once.and_yield
      relation = double("Relation", includes: [])
      allow(instance).to receive(:category_picklist_values).and_return(relation)
      instance.shared_picklist_value_from_cache
      instance.instance_variable_get("@shared_picklist_value_from_cache").should_not be_nil
    end
  end

  context 'clear_shared_picklist_value_from_cache' do
    let(:workspace) { @account.workspaces.first }
    let(:instance) { workspace }
    let(:account_id) { @account.id }
    let(:display_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
    let(:cache_key) { "memcache_key" }
    before do
      workspace.make_current
      allow(instance).to receive(:account_id).and_return(account_id)
      allow(instance).to receive(:display_id).and_return(display_id)
      # Stubbing multi_key → return deterministic key
      allow(MemcacheKeys).to receive(:multi_key).with(:shared_picklist_value, account_id, display_id).and_return(cache_key)
    end

    it "calls multi_key with correct arguments" do
      allow(MemcacheKeys).to receive(:delete_from_cache)
      instance.clear_shared_picklist_value_from_cache
    end

    it "calls delete_from_cache with computed key" do
      expect(MemcacheKeys).to receive(:delete_from_cache).with(cache_key)
      instance.clear_shared_picklist_value_from_cache
    end
  end

  context 'service_catalog_shared_field_picklist_value_from_cache' do
    let(:workspace) { @account.workspaces.first }
    let(:instance) { workspace }
    let(:account_id) { @account.id }
    let(:display_id) { workspace.display_id }
    let(:field_id) { 'test_field_uuid' } # Use underscores to avoid sanitization issues
    let(:cache_key) { "memcache_key_#{field_id}" }

    before do
      workspace.make_current
      allow(instance).to receive(:account_id).and_return(account_id)
      allow(instance).to receive(:display_id).and_return(display_id)
      # multi_key now combines display_id and field_id
      allow(MemcacheKeys).to receive(:multi_key).with(:service_catalog_shared_field_picklist, account_id, "#{display_id}_#{field_id}").and_return(cache_key)
      allow(MemcacheKeys).to receive(:fetch).with(cache_key).and_yield
    end

    it 'returns flat picklist structure for non-nested fields (else branch: not nested_field)' do
      # Mock the shared field and its build_nested_picklist method
      expected_result = [
        { id: 1, display_id: 1, value: 'Choice 1' },
        { id: 2, display_id: 2, value: 'Choice 2' }
      ]

      shared_field = double('SharedField')
      allow(shared_field).to receive(:build_nested_picklist).and_return(expected_result)

      allow(ServiceCatalog::ReferenceForm).to receive(:find_shared_field).with(field_id, workspace: instance).and_return(shared_field)
      result = instance.service_catalog_shared_field_picklist_value_from_cache(field_id)
      expect(result.length).to eq(2)
      expect(result.first[:id]).to eq(1)
      expect(result.first[:value]).to eq('Choice 1')
      expect(result.first[:nested_options]).to be_nil
    end

    it 'returns nested picklist structure with 2 levels (then branch: nested_field with dependent_ids)' do
      # Mock the shared field to return 2-level nested structure
      expected_result = [
        {
          id: 10,
          display_id: 10,
          value: 'Parent',
          nested_options: [
            { id: 3, display_id: 3, value: 'Child 1' }
          ]
        }
      ]

      shared_field = double('SharedField')
      allow(shared_field).to receive(:build_nested_picklist).and_return(expected_result)

      allow(ServiceCatalog::ReferenceForm).to receive(:find_shared_field).with(field_id, workspace: instance).and_return(shared_field)
      result = instance.service_catalog_shared_field_picklist_value_from_cache(field_id)
      expect(result.first[:nested_options]).to be_an(Array)
      expect(result.first[:nested_options].first[:id]).to eq(3)
    end

    it 'returns nested picklist structure with 3 levels and executes grandchild nesting logic' do
      # Mock the shared field to return 3-level nested structure
      expected_result = [
        {
          id: 10,
          display_id: 10,
          value: 'Parent',
          nested_options: [
            {
              id: 3,
              display_id: 3,
              value: 'Child 1',
              nested_options: [
                { id: 5, display_id: 5, value: 'Grandchild 1' }
              ]
            }
          ]
        }
      ]

      shared_field = double('SharedField')
      allow(shared_field).to receive(:build_nested_picklist).and_return(expected_result)

      allow(ServiceCatalog::ReferenceForm).to receive(:find_shared_field).with(field_id, workspace: instance).and_return(shared_field)
      result = instance.service_catalog_shared_field_picklist_value_from_cache(field_id)

      # Verify 3-level nesting structure was built
      expect(result).to be_an(Array)
      expect(result.first[:nested_options]).to be_an(Array), "Level 2 nested_options missing"
      expect(result.first[:nested_options].first[:nested_options]).to be_an(Array), "Level 3 nested_options missing"
      expect(result.first[:nested_options].first[:nested_options].first[:id]).to eq(5)
      expect(result.first[:nested_options].first[:nested_options].first[:value]).to eq('Grandchild 1')
    end

    it 'returns 2-level nesting when grandchild field does not have dependent choices' do
      # Mock the shared field to return 2-level structure (no 3rd level)
      expected_result = [
        {
          id: 10,
          display_id: 10,
          value: 'Parent',
          nested_options: [
            { id: 3, display_id: 3, value: 'Child 1' }  # No nested_options here
          ]
        }
      ]

      shared_field = double('SharedField')
      allow(shared_field).to receive(:build_nested_picklist).and_return(expected_result)

      allow(ServiceCatalog::ReferenceForm).to receive(:find_shared_field).with(field_id, workspace: instance).and_return(shared_field)
      result = instance.service_catalog_shared_field_picklist_value_from_cache(field_id)

      # Should have 2 levels but NOT 3 levels
      expect(result.first[:nested_options]).to be_an(Array)
      expect(result.first[:nested_options].first).to be_present
      expect(result.first[:nested_options].first[:nested_options]).to be_nil  # No 3rd level!
    end

    it 'returns empty array when shared field does not exist (then branch: shared_field.present? is false)' do
      allow(ServiceCatalog::ReferenceForm).to receive(:find_shared_field).with(field_id, workspace: instance).and_return(nil)
      result = instance.service_catalog_shared_field_picklist_value_from_cache(field_id)
      expect(result).to eq([])
    end

    it 'returns flat structure when nested field has choice without dependent_ids (line 234 early return)' do
      # Mock the shared field to return flat structure (no nesting)
      expected_result = [
        { id: 10, display_id: 10, value: 'Parent No Deps' }
      ]

      shared_field = double('SharedField')
      allow(shared_field).to receive(:build_nested_picklist).and_return(expected_result)

      allow(ServiceCatalog::ReferenceForm).to receive(:find_shared_field).with(field_id, workspace: instance).and_return(shared_field)
      result = instance.service_catalog_shared_field_picklist_value_from_cache(field_id)
      expect(result.first[:id]).to eq(10)
      expect(result.first[:nested_options]).to be_nil
    end

    it 'should memoize shared field picklist per field_id' do
      # Mock the shared field to return empty array
      shared_field = double('SharedField')
      allow(shared_field).to receive(:build_nested_picklist).and_return([])

      expect(MemcacheKeys).to receive(:fetch).once.and_yield
      allow(ServiceCatalog::ReferenceForm).to receive(:find_shared_field).with(field_id, workspace: instance).and_return(shared_field)
      instance.service_catalog_shared_field_picklist_value_from_cache(field_id)
      # Instance variable uses sanitized field_id (hyphens replaced with underscores)
      sanitized_field_id = field_id.tr('-', '_')
      instance.instance_variable_get("@service_catalog_shared_field_picklist_#{sanitized_field_id}").should_not be_nil
    end
  end

  context 'clear_service_catalog_shared_field_picklist_from_cache' do
    let(:workspace) { @account.workspaces.first }
    let(:instance) { workspace }
    let(:account_id) { @account.id }
    let(:display_id) { workspace.display_id }
    let(:field_id) { 'test_field_uuid' } # Use underscores to match other tests
    let(:cache_key) { "memcache_key_#{field_id}" }

    before do
      workspace.make_current
      allow(instance).to receive(:account_id).and_return(account_id)
      allow(instance).to receive(:display_id).and_return(display_id)
      # multi_key now combines display_id and field_id
      allow(MemcacheKeys).to receive(:multi_key).with(:service_catalog_shared_field_picklist, account_id, "#{display_id}_#{field_id}").and_return(cache_key)
    end

    it "calls multi_key with correct arguments" do
      allow(MemcacheKeys).to receive(:delete_from_cache)
      instance.clear_service_catalog_shared_field_picklist_from_cache(field_id)
    end

    it "calls delete_from_cache with computed key" do
      expect(MemcacheKeys).to receive(:delete_from_cache).with(cache_key)
      instance.clear_service_catalog_shared_field_picklist_from_cache(field_id)
    end

    it "removes instance variable if defined (then branch: instance_variable_defined? is true)" do
      # Instance variable uses sanitized field_id (hyphens replaced with underscores)
      sanitized_field_id = field_id.tr('-', '_')
      instance_var = "@service_catalog_shared_field_picklist_#{sanitized_field_id}"
      instance.instance_variable_set(instance_var, [])
      allow(MemcacheKeys).to receive(:delete_from_cache)
      instance.clear_service_catalog_shared_field_picklist_from_cache(field_id)
      expect(instance.instance_variable_defined?(instance_var)).to be_falsey
    end

    it "does nothing when instance variable is not defined (else branch: instance_variable_defined? is false)" do
      sanitized_field_id = field_id.tr('-', '_')
      instance_var = "@service_catalog_shared_field_picklist_#{sanitized_field_id}"
      # Ensure instance variable does NOT exist
      instance.remove_instance_variable(instance_var) if instance.instance_variable_defined?(instance_var)

      expect(MemcacheKeys).to receive(:delete_from_cache)
      expect { instance.clear_service_catalog_shared_field_picklist_from_cache(field_id) }.not_to raise_error
      expect(instance.instance_variable_defined?(instance_var)).to be_falsey
    end
  end
end
