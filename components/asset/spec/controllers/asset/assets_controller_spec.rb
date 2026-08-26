require_relative("../../spec_helper")
require(Rails.root.join('components/contract/spec/helpers/contract/contracts_test_helper.rb'))
module Asset
  RSpec.describe AssetsController, type: :controller, v2_controller: true do
    routes { Asset::Engine.routes }
    include(ResponseFormatHelper)
    include(Asset::AssetsTestHelper)
    include(Contract::ContractsTestHelper)
    include(Ticket::TicketsTestHelper)
    include(JsonPattern)
    include(ControllerTestHelper)
    include(WorkspaceTestHelper)

    before(:each) do
      setup
      login_as(@user)
      stub_public_api
      allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
      allow_any_instance_of(Account).to receive(:has_sandbox?).and_return(true)
      allow_any_instance_of(Account).to receive(:sandbox_account_id).and_return(@account.id)
    end

    before_all do
      common_setup
    end

    # rubocop:disable Cop/CopDisableFinder, Metrics/AbcSize
    def common_setup
      User.first.make_current
      Cmdb::ConfigItem.all.each { |asset| asset.destroy }
      @asset_states = Account.current.ci_asset_states.select([:state_id, :name]).each_with_object({}) do |rec, obj|
        obj[rec.state_id] = rec.name
      end
      @domain_names = Account.current.domains.select([:id, :name]).each_with_object({}) do |rec, obj|
        obj[rec.id] = rec.name
      end
      @ticket_pcr_status = load_status_hash(Account.current)
      @primary_workspace = Workspace.primary_workspace.make_current
      @ci_role = create_role(privilege_list: (%w(view_ci manage_ci delete_ci)), scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'])
      ws_info = {
        workspace_info: [ { workspace_id: @primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: @ci_role.id, role_type: 2  }] } ]
      }
      @user ||= add_test_esm_agent(@account, ws_info)
    end
    # rubocop:enable Cop/CopDisableFinder, Metrics/AbcSize
    def wrap_cname(params = {})
      { :asset => params }
    end
    it("create with valid params without type fields") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset, ["type_fields"])
      expect(actual_response).to(eq(expected_response))
      asset.destroy
    end
    it("create with valid params with eol fields") do
      begin
        (asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = Cmdb::CiType.services.id
        post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :end_of_life => Time.zone.today))
        assert_response(201)
        asset = Cmdb::ConfigItem.find_by(:name => asset_name)
        expect(asset).to_not(be_nil)
        actual_response = parse_response(response.body)
        expected_response = asset_show_pattern(asset, ["type_fields"])
        expect(actual_response).to(eq(expected_response)))
      ensure
        asset.destroy
      end
    end
    it("create with invalid params with eol fields") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      end_of_life = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :end_of_life => end_of_life))
      assert_response(400)
      match_json([bad_request_error_pattern("end_of_life", :"It should be a valid date in the yyyy-mm-dd format")])
    end
    it("show asset belonging to archived workspace") do
      begin
        (deleted_workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:archived], primary: false)
        ws_info = { :workspace_info => ([{ :workspace_id => Workspace.primary_workspace.display_id, :roles => ([{ :role_id => @ci_role.id, :scope => 0 }]) }, { :workspace_id => deleted_workspace.display_id, :roles => ([{ :role_id => @ci_role.id, :scope => 0 }]) }]) }
        test_agent = add_test_esm_agent(@account, ws_info)
        login_as(test_agent)
        deleted_workspace_asset = create_config_item(:workspace_id => deleted_workspace.display_id)
        get(:show, controller_params(:id => deleted_workspace_asset.display_id))
        assert_response(403))
      end
    end
    it("show asset beloning to active workspace") do
      begin
        (ws_info = { workspace_info: ([{ workspace_id: Workspace.primary_workspace.display_id, roles: ([{ role_id: @ci_role.id, scope: 0 }]) }]) }
        test_agent = add_test_esm_agent(@account, ws_info)
        login_as(test_agent)
        primary_workspace_asset = create_config_item(:workspace_id => Workspace.primary_workspace.display_id)
        get(:show, controller_params(:id => primary_workspace_asset.display_id))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_show_pattern(primary_workspace_asset)
        expect(actual_response).to(eq(expected_response)))
      end
    end
    it("create asset without workspace id") do
      begin
        (asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services]).id
        asset_name = Faker::Lorem.word
        post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id))
        assert_response(201)
        asset = Cmdb::ConfigItem.find_by(:name => asset_name)
        expect(Workspace.primary_workspace.display_id).to(eq(asset.workspace_id)))
      end
    end
    it('should not create asset in archived workspace id') do
      begin
        asset_name = Faker::Lorem.word
        deleted_workspace = create_workspace(:state => Workspace::WORKSPACE_STATE[:archived], :primary => false)
        asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id
        post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :workspace_id => deleted_workspace.display_id))
        assert_response(403)
      end
    end
    it("create asset with workspace id") do
      begin
        asset_name = Faker::Lorem.word
        asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id
        post(:create, construct_params(name: asset_name, asset_type_id: asset_type_id, workspace_id: @primary_workspace.display_id))
        assert_response(201)
        asset = Cmdb::ConfigItem.find_by(name: asset_name)
        expect(asset).to_not(be_nil)
        actual_response = parse_response(response.body)
        expected_response = asset_show_pattern(asset, ["type_fields"])
        expect(actual_response).to(eq(expected_response))
      ensure
        asset&.destroy
      end
    end
    it('should not create asset in invalid workspace') do
      begin
        asset_name = Faker::Lorem.word
        asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services]).id
        post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :workspace_id => 999999))
        assert_response(403)
      end
    end
    it('should not create asset with empty string workspace id') do
      begin
        asset_name = Faker::Lorem.word
        asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services]).id
        post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :workspace_id => ""))
        assert_response(403)
        asset = Cmdb::ConfigItem.find_by(:name => asset_name)
        expect(asset).to(be_nil)
      end
    end
    it('should not create asset with string workspace id') do
      begin
        asset_name = Faker::Lorem.word
        asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services]).id
        post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :workspace_id => "23"))
        assert_response(:forbidden)
      end
    end
    it("create asset in single workspace mode should create in primary workspace") do
      begin
        (asset_name = Faker::Lorem.word
        ws_info = { :workspace_info => ([{ :workspace_id => Workspace.primary_workspace.display_id, :roles => ([{ :role_id => @ci_role.id, :scope => 0 }]) }]) }
        test_agent = add_test_esm_agent(@account, ws_info)
        login_as(test_agent)
        allow(Workspace).to(receive(:single_workspace_mode).and_return(true))
        asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services]).id
        post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id))
        assert_response(:created)
        asset = Cmdb::ConfigItem.find_by(:name => asset_name)
        expect(asset).to_not(be_nil)
        expect(Workspace.primary_workspace.display_id).to(eq(asset.workspace_id)))
      ensure

      end
    end
    it("create with invalid workspace group") do
      asset_name = Faker::Lorem.word
      asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id
      test_workspace = create_workspace(primary: false)
      primary_workspace_group = create_group(@account, workspace_id: Workspace.primary_workspace.display_id)
      ws_info = { workspace_info: ([ { workspace_id: Workspace.primary_workspace.display_id, roles: ([{ role_id: @ci_role.id, scope: 0 }]) }, { workspace_id: test_workspace.display_id, roles: ([{ role_id: @ci_role.id, scope: 0 }]) } ]) }
      test_agent = add_test_esm_agent(@account, ws_info)
      login_as(test_agent)
      post(:create, construct_params(name: asset_name, asset_type_id: asset_type_id, workspace_id: test_workspace.display_id, group_id: primary_workspace_group.id))
      assert_response(:bad_request)
      match_json([bad_request_error_pattern('group_id', :group_workspace_mismatch, group: primary_workspace_group.id, workspace: test_workspace.display_id, code: :invalid_value)])
    end
    it("create with invalid workspace agent") do
      asset_name = Faker::Lorem.word
      asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id
      test_workspace = create_workspace(primary: false)
      test_agent = add_test_esm_agent(@account)
      login_as(test_agent)
      post(:create, construct_params(name: asset_name, asset_type_id: asset_type_id, workspace_id: test_workspace.display_id, agent_id: test_agent.id))
      assert_response(403)
    end
    it("create with valid workspace agent") do
      begin
        asset_name = Faker::Lorem.word
        asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services]).id
        test_workspace = create_workspace(:primary => false)
        ws_info = { :workspace_info => ([{ :workspace_id => test_workspace.display_id, :roles => ([{ :role_id => @ci_role.id, :scope => 0 }]) }]) }
        test_agent = add_test_esm_agent(@account, ws_info)
        login_as(test_agent)
        post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :workspace_id => test_workspace.display_id, :agent_id => test_agent.id))
        assert_response(201)
        asset = Cmdb::ConfigItem.find_by(:name => asset_name)
        expect(asset).to_not(be_nil)
        expect(test_workspace.display_id).to(eq(asset.workspace_id))
        expect(test_agent.id).to(eq(asset.agent_id))
      end
    end
    it("create asset without workspace id") do
      begin
        (asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services]).id
        asset_name = Faker::Lorem.word
        post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id))
        assert_response(201)
        asset = Cmdb::ConfigItem.find_by(:name => asset_name)
        expect(Workspace.primary_workspace.display_id).to(eq(asset.workspace_id)))
      end
    end
    it("create with workspace id") do
      begin
        (asset_name = Faker::Lorem.word
        asset_role = create_role(:name => Faker::Name.name, :privilege_list => (["view_ci", "manage_ci"]))
        accesible_workspace = create_workspace(:primary => false)
        esm_agent = add_test_esm_agent(@account, :workspace_info => ([{ :workspace_id => accesible_workspace.display_id, :roles => ([{ :role_id => asset_role.id, :scope => User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"] }]) }]))
        login_as(esm_agent)
        asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services]).id
        post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :workspace_id => accesible_workspace.display_id))
        assert_response(201)
        asset = Cmdb::ConfigItem.find_by(:name => asset_name)
        expect(asset).to_not(be_nil)
        actual_response = parse_response(response.body)
        expected_response = asset_show_pattern(asset, ["type_fields"])
        expect(actual_response).to(eq(expected_response))
        expect(accesible_workspace.display_id).to(eq(asset.workspace_id)))
      ensure
        asset&.destroy
      end
    end
    it("create with valid agent group combo") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      agent = add_test_agent(@account)
      @account.reload
      agent_usr_arr = @account.technicians.sample(3).map(&:id)
      member_arr, observer_arr = agent_usr_arr.partition.with_index { |_, index| (index > 0) }
      group = create_group_with_agents(@account, :agent_list => agent_usr_arr, :observer_list => observer_arr, :name => Faker::Lorem.characters(number: 7), :description => Faker::Lorem.paragraph)
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :agent_id => member_arr[0], :group_id => group.id))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset, ["type_fields"])
      expect(actual_response).to(eq(expected_response))
      asset.destroy
    end
    it("create with observer based agent group combo") do
      @account.add_feature(:agent_assignability)
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      agent = add_test_agent(@account)
      @account.reload
      agent_usr_arr = @account.technicians.sample(3).map(&:id)
      member_arr, observer_arr = agent_usr_arr.partition.with_index { |_, index| (index > 0) }
      group = create_group_with_agents(@account, :agent_list => agent_usr_arr, :observer_list => observer_arr, :name => Faker::Lorem.characters(number: 7), :description => Faker::Lorem.paragraph)
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :agent_id => observer_arr[0], :group_id => group.id))
      assert_response(400)
      match_json([bad_request_error_pattern("agent_id", "Assigned agent isn't a member of the group.")])
      @account.remove_feature(:agent_assignability)
    end

    context 'agent/group validation' do
      it 'should throw validation when creating asset with group and agent which isnt member of the group' do
        asset_name = Faker::Lorem.word
        asset_type_id = Cmdb::CiType.services.id
        outsider_agent = add_test_agent(@account)
        group = create_group_with_agents(@account, agent_list: [], observer_list: [], name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
        post(:create, construct_params(name: asset_name, asset_type_id: asset_type_id, agent_id: outsider_agent.id, group_id: group.id))
        assert_response(400)
        match_json([bad_request_error_pattern('agent_id', "Assigned agent isn't a member of the group.")])
      end

      it 'creates asset when agent is a member of group' do
        asset_name = Faker::Lorem.word
        asset_type_id = Cmdb::CiType.services.id
        agent = add_test_agent(@account)
        group = create_group_with_agents(@account, agent_list: [agent.id], observer_list: [], name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
        post(:create, construct_params(name: asset_name, asset_type_id: asset_type_id, agent_id: agent.id, group_id: group.id))
        assert_response(201)
        asset = Cmdb::ConfigItem.find_by(name: asset_name)
        expect(asset).to_not be_nil
        expect(asset.agent_id).to eq(agent.id)
        expect(asset.group_id).to eq(group.id)
        asset.destroy
      end

      it 'should throw validation when creating asset with agent_id  when group is already present and agent which isnt member of the group' do
        asset_name = Faker::Lorem.word
        asset_type_id = Cmdb::CiType.services.id
        outsider_agent = add_test_agent(@account)
        group = create_group_with_agents(@account, agent_list: [], observer_list: [], name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
        post(:create, construct_params(name: asset_name, asset_type_id: asset_type_id, agent_id: outsider_agent.id, group_id: group.id))
        assert_response(400)
        match_json([bad_request_error_pattern('agent_id', "Assigned agent isn't a member of the group.")])
      end

      it 'updates asset with agent id and if the group is already present and user is member of the group' do
        agent = add_test_agent(@account)
        group = create_group_with_agents(@account, agent_list: [agent.id], observer_list: [], name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
        asset = create_config_item(ci_type_id: Cmdb::CiType.services.id, group_id: group.id)
        put(:update, construct_params(id: asset.display_id, agent_id: agent.id))
        assert_response(200)
        asset.reload
        expect(asset.agent_id).to eq(agent.id)
        expect(asset.group_id).to eq(group.id)
      ensure
        asset&.destroy
      end

      it 'updates asset with group id only when agent is already present' do
        agent = add_test_agent(@account)

        existing_group = create_group_with_agents(@account, agent_list: [agent.id], observer_list: [], name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
        new_group = create_group_with_agents(@account, agent_list: [], observer_list: [], name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
        asset = create_config_item(ci_type_id: Cmdb::CiType.services.id, agent_id: agent.id, group_id: existing_group.id)
        put(:update, construct_params(id: asset.display_id, group_id: new_group.id))
        assert_response(200)
        asset.reload
        expect(asset.agent_id).to be_nil
        expect(asset.group_id).to eq(new_group.id)
      ensure
        asset&.destroy
      end

      it 'updates asset with group id and agent id' do
        agent = add_test_agent(@account)
        agent2 = add_test_agent(@account)
        existing_group = create_group_with_agents(@account, agent_list: [agent.id], observer_list: [], name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
        new_group = create_group_with_agents(@account, agent_list: [agent2.id], observer_list: [], name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
        asset = create_config_item(ci_type_id: Cmdb::CiType.services.id, agent_id: agent.id, group_id: existing_group.id)
        put(:update, construct_params(id: asset.display_id, group_id: new_group.id, agent_id: agent2.id))
        assert_response(200)
        asset.reload
        expect(asset.agent_id).to eq(agent2.id)
        expect(asset.group_id).to eq(new_group.id)
      ensure
        asset&.destroy
      end
    end

    it("create with valid params with type fields") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      product = create_itil_product(:ci_type_id => asset_type_id, :status => 1)
      type_fields_hash = { :"product_#{asset_type_id}" => product.id, :"asset_state_#{asset_type_id}" => "In Use" }
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset, ["type_fields"])
      expect(actual_response).to(eq(expected_response))
      asset.destroy
      product.destroy
    end
    it("create with white space") do
      asset_name = "\t#{Faker::Lorem.words(number: 1).join}\t"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      product = create_itil_product(:ci_type_id => asset_type_id, :status => 1)
      type_fields_hash = { :"product_#{asset_type_id}" => product.id, :"asset_state_#{asset_type_id}" => "\tIn Stock\t" }
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(201)
      expected_asset_name = asset_name.strip
      asset = Cmdb::ConfigItem.find_by(:name => expected_asset_name)
      expect(asset).to_not(be_nil)
      actual_asset_name = asset.name
      actual_asset_state = asset.asset_state
      expected_asset_state = Cmdb::CiTypeFieldValues.find_by(:name => "In Stock").id
      expect(actual_asset_name).to(eq(expected_asset_name))
      expect(actual_asset_state).to(eq(expected_asset_state))
      asset.destroy
      product.destroy
    end
    it("create with custom field") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      custom_field = create_ci_type_field(:ci_type_id => asset_type_id)
      type_fields_hash = { custom_field.name => ("#{Faker::Lorem.words(number: 1).join}") }
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset, ["type_fields"])
      expect(actual_response).to(eq(expected_response))
      custom_field.destroy
    end
    it("create with nested fields") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:support_service]).id
      custom_field = create_nested_custom_field(:ci_type_id => asset_type_id)
      type_fields_hash = nested_field_hash(custom_field)[:field_values]
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset, ["type_fields"])
      expect(actual_response).to(eq(expected_response))
      custom_field.destroy
    end
    it("create without mandatory nested fields") do
      begin
        (asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:support_service]).id
        custom_field = create_nested_custom_field(:ci_type_id => asset_type_id, :required => true)
        type_fields_hash = nested_field_hash(custom_field)[:field_values]
        field_names = nested_field_hash(custom_field)[:field_names]
        type_fields_hash.delete(field_names[1])
        type_fields_hash.delete(field_names[2])
        post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
        assert_response(400)
        match_json([bad_request_error_pattern(field_names[1], :missing_field), bad_request_error_pattern(field_names[2], :missing_field)]))
      ensure
        custom_field.destroy
      end
    end
    it("create with invalid type field dropdown value") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      custom_field = create_ci_type_field(:ci_type_id => asset_type_id, :field_type => "custom_dropdown", :col_type => "dropdown")
      type_fields_hash = { custom_field.name => ("#{Faker::Lorem.words(number: 1).join}") }
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      custom_field.destroy
      assert_response(400)
      match_json([bad_request_error_pattern(custom_field.name, :"Value not present in dropdown")])
    end
    it("create with valid type field dropdown value") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      custom_field = create_ci_type_field(:ci_type_id => asset_type_id, :field_type => "custom_dropdown", :col_type => "dropdown")
      type_fields_hash = { custom_field.name => custom_field.picklist_values.first.value }
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset, ["type_fields"])
      expect(actual_response).to(eq(expected_response))
      custom_field.destroy
    end
    it("create with new domain") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      product = create_itil_product(:ci_type_id => asset_type_id, :status => 1)
      previous_domain_count = @account.domains.count
      domain_name = "#{Faker::Lorem.words(number: 1).join}"
      type_fields_hash = { :"product_#{asset_type_id}" => product.id, :"asset_state_#{asset_type_id}" => "In Use", :"domain_#{asset_type_id}" => domain_name }
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      created_domain = Account.current.domains.find_by(:name => domain_name)
      @domain_names[created_domain.id] = created_domain.name
      assert_response(201)
      current_domain_count = @account.domains.reload.count
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset, ["type_fields"])
      expect(actual_response).to(eq(expected_response))
      expect(asset.domain_name).to(eq(domain_name))
      expect((previous_domain_count + 1)).to(eq(current_domain_count))
      asset.destroy
      product.destroy
      @account.domains.last.destroy
    end
    it("create with new os field entry") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      hardware_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:computer]).id
      product = create_itil_product(:ci_type_id => asset_type_id, :status => 1)
      os_field = Cmdb::CiTypeField.find_by(:name => ("os_#{asset_type_id}"))
      os_field_prev_entries = os_field.picklist_values.count
      type_fields_hash = { :"product_#{hardware_type_id}" => product.id, :"asset_state_#{hardware_type_id}" => "In Use", :"os_#{asset_type_id}" => ("#{Faker::Lorem.words(number: 1).join}") }
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(201)
      os_field_current_entries = os_field.reload.picklist_values.count
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset, ["type_fields"])
      expect(actual_response).to(eq(expected_response))
      expect((os_field_prev_entries + 1)).to(eq(os_field_current_entries))
      asset.destroy
      product.destroy
      os_field.picklist_values.last.destroy
    end
    it("create with invalid asset type id") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      rand_id = Time.now.to_i
      post(:create, construct_params(:name => asset_name, :asset_type_id => rand_id))
      assert_response(400)
      match_json([bad_request_error_pattern("asset_type_id", rand_id, :code => :invalid_value, :prepend_msg => "There is no valid asset type which corresponds to this ID: ")])
    end
    it("create with invalid field") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :invalid_param => "invalid"))
      assert_response(400)
      match_json([bad_request_error_pattern("invalid_param", :invalid_field)])
    end
    it("create without name") do
      asset_type_id = Cmdb::CiType.services.id
      post(:create, construct_params(:asset_type_id => asset_type_id))
      assert_response(400)
      match_json([bad_request_error_pattern("name", :missing_field)])
    end
    it("create with user email") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      user = @account.users.first
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :user_email => user.email))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset, ["type_fields"])
      expect(actual_response).to(eq(expected_response))
      expect(user.id).to(eq(actual_response["asset"]["user_id"]))
    end
    it("create with attachments") do
      begin
        (asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = Cmdb::CiType.services.id
        allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
        @request.env["CONTENT_TYPE"] = "multipart/form-data"
        post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :attachments => ([fixture_file_upload("attachment.txt", "plain/text", :binary)])))
        assert_response(201)
        asset = Cmdb::ConfigItem.find_by(:name => asset_name)
        expect(asset).to_not(be_nil)
        actual_response = parse_response(response.body)
        expected_response = asset_show_pattern(asset, ["type_fields"])
        normalize_signed_attachment_urls!(actual_response)
        normalize_signed_attachment_urls!(expected_response)
        expect(actual_response).to(eq(expected_response))
        expect((asset.attachments.count == 1)).to(be_truthy)
        asset.destroy)
      ensure

      end
    end
    it("create with attachments and ci type as string") do
      begin
        (asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = Cmdb::CiType.services.id
        allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
        @request.env["CONTENT_TYPE"] = "multipart/form-data"
        post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id.to_s, :attachments => ([fixture_file_upload("attachment.txt", "plain/text", :binary)])))
        assert_response(201)
        asset = Cmdb::ConfigItem.find_by(:name => asset_name)
        expect(asset).to_not(be_nil)
        actual_response = parse_response(response.body)
        expected_response = asset_show_pattern(asset, ["type_fields"])
        normalize_signed_attachment_urls!(actual_response)
        normalize_signed_attachment_urls!(expected_response)
        expect(actual_response).to(eq(expected_response))
        expect((asset.attachments.count == 1)).to(be_truthy)
        asset.destroy)
      ensure

      end
    end
    it("create with attachments with invalid data type") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :attachments => "1"))
      assert_response(400)
      match_json([bad_request_error_pattern("attachments", :datatype_mismatch, :expected_data_type => "Array", :prepend_msg => :input_received, :given_data_type => (String), :code => :datatype_mismatch)])
    end
    it("create with valid params without type fields using form data") do
      @request.env["CONTENT_TYPE"] = "multipart/form-data"
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset, ["type_fields"])
      expect(actual_response).to(eq(expected_response))
      asset.destroy
    end
    it("create with valid agent group combo using form data") do
      @request.env["CONTENT_TYPE"] = "multipart/form-data"
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      ws_info = { workspace_info: ([{ workspace_id: Workspace.primary_workspace.display_id, roles: ([{ role_id: @ci_role.id, scope: 0 }]) }]) }
      test_agent = add_test_esm_agent(@account, ws_info)
      login_as(test_agent)
      @account.reload
      agent_usr_arr = @account.technicians.sample(3).map(&:id)
      member_arr, observer_arr = agent_usr_arr.partition.with_index { |_, index| (index > 0) }
      group = create_group_with_agents(@account, :agent_list => agent_usr_arr, :observer_list => observer_arr, :name => Faker::Lorem.characters(number: 7), :description => Faker::Lorem.paragraph)
      post(:create, construct_params(name: asset_name, asset_type_id: asset_type_id, agent_id: member_arr[0], group_id: group.id))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset, ["type_fields"])
      expect(actual_response).to(eq(expected_response))
      asset.destroy
    end
    it("create with valid params with type fields using form data") do
      @request.env["CONTENT_TYPE"] = "multipart/form-data"
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      product = create_itil_product(:ci_type_id => asset_type_id, :status => 1)
      type_fields_hash = { :"product_#{asset_type_id}" => product.id, :"asset_state_#{asset_type_id}" => "In Use" }
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset, ["type_fields"])
      expect(actual_response).to(eq(expected_response))
      asset.destroy
      product.destroy
    end
    it("create with white space using form data") do
      @request.env["CONTENT_TYPE"] = "multipart/form-data"
      asset_name = "\t#{Faker::Lorem.words(number: 1).join}\t"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      product = create_itil_product(:ci_type_id => asset_type_id, :status => 1)
      type_fields_hash = { :"product_#{asset_type_id}" => product.id, :"asset_state_#{asset_type_id}" => "\tIn Stock\t" }
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(201)
      expected_asset_name = asset_name.strip
      asset = Cmdb::ConfigItem.find_by(:name => expected_asset_name)
      expect(asset).to_not(be_nil)
      actual_asset_name = asset.name
      actual_asset_state = asset.asset_state
      expected_asset_state = Cmdb::CiTypeFieldValues.find_by(:name => "In Stock").id
      expect(actual_asset_name).to(eq(expected_asset_name))
      expect(actual_asset_state).to(eq(expected_asset_state))
      asset.destroy
      product.destroy
    end
    it("create with custom field using form data") do
      @request.env["CONTENT_TYPE"] = "multipart/form-data"
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      custom_field = create_ci_type_field(:ci_type_id => asset_type_id)
      type_fields_hash = { custom_field.name => ("#{Faker::Lorem.words(number: 1).join}") }
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset, ["type_fields"])
      expect(actual_response).to(eq(expected_response))
      custom_field.destroy
    end
    it("create with nested fields using form data") do
      @request.env["CONTENT_TYPE"] = "multipart/form-data"
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:support_service]).id
      custom_field = create_nested_custom_field(:ci_type_id => asset_type_id)
      type_fields_hash = nested_field_hash(custom_field)[:field_values]
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset, ["type_fields"])
      expect(actual_response).to(eq(expected_response))
      custom_field.destroy
    end
    it("create without mandatory nested fields using form data") do
      begin
        (@request.env["CONTENT_TYPE"] = "multipart/form-data"
        asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:support_service]).id
        custom_field = create_nested_custom_field(:ci_type_id => asset_type_id, :required => true)
        type_fields_hash = nested_field_hash(custom_field)[:field_values]
        field_names = nested_field_hash(custom_field)[:field_names]
        type_fields_hash.delete(field_names[1])
        type_fields_hash.delete(field_names[2])
        post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
        assert_response(400)
        match_json([bad_request_error_pattern(field_names[1], :missing_field), bad_request_error_pattern(field_names[2], :missing_field)]))
      ensure
        custom_field.destroy
      end
    end
    it("create with valid type field dropdown value using form data") do
      @request.env["CONTENT_TYPE"] = "multipart/form-data"
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      custom_field = create_ci_type_field(:ci_type_id => asset_type_id, :field_type => "custom_dropdown", :col_type => "dropdown")
      type_fields_hash = { custom_field.name => custom_field.picklist_values.first.value }
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset, ["type_fields"])
      expect(actual_response).to(eq(expected_response))
      custom_field.destroy
    end
    it("create with new domain using form data") do
      @request.env["CONTENT_TYPE"] = "multipart/form-data"
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      product = create_itil_product(:ci_type_id => asset_type_id, :status => 1)
      previous_domain_count = @account.domains.count
      domain_name = "#{Faker::Lorem.words(number: 1).join}"
      type_fields_hash = { :"product_#{asset_type_id}" => product.id, :"asset_state_#{asset_type_id}" => "In Use", :"domain_#{asset_type_id}" => domain_name }
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      created_domain = Account.current.domains.find_by(:name => domain_name)
      @domain_names[created_domain.id] = created_domain.name
      assert_response(201)
      current_domain_count = @account.domains.reload.count
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset, ["type_fields"])
      expect(actual_response).to(eq(expected_response))
      expect(asset.domain_name).to(eq(domain_name))
      expect((previous_domain_count + 1)).to(eq(current_domain_count))
      asset.destroy
      product.destroy
      @account.domains.last.destroy
    end
    it("create with new os field entry using form data") do
      @request.env["CONTENT_TYPE"] = "multipart/form-data"
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      hardware_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:computer]).id
      product = create_itil_product(:ci_type_id => asset_type_id, :status => 1)
      os_field = Cmdb::CiTypeField.find_by(:name => ("os_#{asset_type_id}"))
      os_field_prev_entries = os_field.picklist_values.count
      type_fields_hash = { :"product_#{hardware_type_id}" => product.id, :"asset_state_#{hardware_type_id}" => "In Use", :"os_#{asset_type_id}" => ("#{Faker::Lorem.words(number: 1).join}") }
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(201)
      os_field_current_entries = os_field.reload.picklist_values.count
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset, ["type_fields"])
      expect(actual_response).to(eq(expected_response))
      expect((os_field_prev_entries + 1)).to(eq(os_field_current_entries))
      asset.destroy
      product.destroy
      os_field.picklist_values.last.destroy
    end
    it("create with user email using form data") do
      @request.env["CONTENT_TYPE"] = "multipart/form-data"
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      user = @account.users.first
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :user_email => user.email))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset, ["type_fields"])
      expect(actual_response).to(eq(expected_response))
      expect(user.id).to(eq(actual_response["asset"]["user_id"]))
    end

    %w(device_42 intune automox airwatch secpod).each do |src|
      it("create with #{src} integration") do
        begin
          set_custom_header(@agent, src)
          asset_name = "test #{src} asset - #{Time.now.to_i}"
          installed_mkp_apps = { installed_mkp_apps: [ {extension_details: {'display_name' => "#{Cmdb::CmdbHelper::MKP_APP_DISPLAY_NAMES[Cmdb::CmdbHelper::MKP_APP_AUTHORS.key(src)]}" } } ] }
          allow_any_instance_of(Asset::AssetsController).to(receive(:installed_mkp_apps).and_return(installed_mkp_apps))
          post(:create, construct_params(name: asset_name, asset_type_id: @account.ci_types.services.id))
          assert_response(201)
          asset = Cmdb::ConfigItem.find_by(name: asset_name)
          expect(asset.author_id).not_to(be_nil)
        ensure
          RequestStore.store[:decoded_mkp_payload] = nil
        end
      end
    end

    %w(device_42 intune automox airwatch secpod).each do |src|
      it("create asset along with source mapping for #{src} integration") do
        begin
          set_custom_header(@agent, src)
          asset_name = "test #{src} asset - #{Time.now.to_i}"
          installed_mkp_apps = { installed_mkp_apps: [ {extension_details: {'display_name' => "#{Cmdb::CmdbHelper::MKP_APP_DISPLAY_NAMES[Cmdb::CmdbHelper::MKP_APP_AUTHORS.key(src)]}" } } ] }
          allow_any_instance_of(Asset::AssetsController).to(receive(:installed_mkp_apps).and_return(installed_mkp_apps))
          post(:create, construct_params(name: asset_name, asset_type_id: @account.ci_types.services.id))
          assert_response(201)
        ensure
          RequestStore.store[:discovery_author] = nil
          RequestStore.store[:decoded_mkp_payload] = nil
        end
      end
    end

    it('create asset with source as user when no integration is available') do
      begin
        set_custom_header(@agent, 'secpod')
        asset_name = "test_asset - #{Time.now.to_i}"
        allow_any_instance_of(Asset::AssetsController).to(receive(:installed_mkp_apps).and_return({}))
        post(:create, construct_params(name: asset_name, asset_type_id: @account.ci_types.services.id))
        assert_response(201)
        asset = Cmdb::ConfigItem.find_by(name: asset_name)
        expect(asset.sources.map { |source| source['value'] }).not_to include(Cmdb::CmdbHelper::AUTHORS_LABEL['SecPod'])
      ensure
        RequestStore.store[:discovery_author] = nil
        RequestStore.store[:decoded_mkp_payload] = nil
      end
    end

    it("create asset with valid attachment") do
      begin
        (stub_private_api
        asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = Cmdb::CiType.services.id
        asset1 = create_config_item(:name => asset_name, :ci_type_id => asset_type_id, :workspace_id => nil)
        asset1.attachments.build(:content => fixture_file_upload("/image33kb.jpg", "image/jpg"), :description => Faker::Lorem.characters(number: 10), :account_id => @account.id)
        asset1.save!
        att1 = asset1.attachments.first
        update_attachment_size(att1.id, "UserDraft", att1.content_file_size)
        post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :attachments => ([att1.id])))
        assert_response(201)
        att1.reload
        expect(asset1).to_not(be_nil)
        actual_response = parse_response(response.body)
        response_asset = Cmdb::ConfigItem.find_by(:display_id => actual_response["asset"]["display_id"])
        expect(att1.attachable_id).to(eq(response_asset.id))
        expect("Cmdb::ConfigItem").to(eq(att1.attachable_type)))
      ensure
        stub_public_api
      end
    end
    it("create asset with cloud attachments") do
      begin
        (stub_private_api
        asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = Cmdb::CiType.services.id
        create_config_item(:name => asset_name, :ci_type_id => asset_type_id, workspace_id: nil)
        cloud_hash = { :name => "test1.jpg", :attachment_url => "https://drive.google.com/file/d/test1.jpg", :provider => "google_drive" }
        post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :cloud_attachments => ([cloud_hash])))
        assert_response(201)
        actual_response = parse_response(response.body)
        asset = Cmdb::ConfigItem.find_by(:display_id => actual_response["asset"]["display_id"])
        expect(asset).to_not(be_nil)
        expect(asset_type_id).to(eq(asset.ci_type_id))
        expect((actual_response["asset"]["cloud_files"][0]["name"] == cloud_hash[:name])).to(be_truthy)
        expect((actual_response["asset"]["cloud_files"][0]["provider"] == cloud_hash[:provider])).to(be_truthy))
      ensure
        stub_public_api
      end
    end
    it("create asset with invalid attachment") do
      begin
        stub_private_api
        asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = Cmdb::CiType.services.id
        create_config_item(:name => asset_name, :ci_type_id => asset_type_id, workspace_id: nil)
        post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :attachments => ([Time.now.to_i])))
        assert_response(400)
        match_json([bad_request_error_pattern("attachments", nil, :append_msg => "invalid_attachments", :code => :invalid_value)])
      ensure
        stub_public_api
      end
    end
    it("create asset with invalid attachable") do
      begin
        stub_private_api
        asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = Cmdb::CiType.services.id
        asset1 = create_config_item(:name => asset_name, :ci_type_id => asset_type_id, workspace_id: nil)
        asset1.attachments.build(:content => fixture_file_upload("/image33kb.jpg", "image/jpg"), :description => Faker::Lorem.characters(number: 10), :account_id => @account.id)
        asset1.save!
        post(:create, construct_params(name: asset_name, asset_type_id: asset_type_id, attachment: ([asset1.attachments.first.id])))
        assert_response(400)
        expect(JSON.parse(response.body)['errors'].first['message'].eql?('Unexpected/invalid field in request'))
      ensure
        stub_public_api
      end
    end
    it("create asset with invalid attachment size") do
      begin
        (stub_private_api
        asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = Cmdb::CiType.services.id
        asset1 = create_config_item(:name => asset_name, :ci_type_id => asset_type_id, workspace_id: nil)
        asset1.attachments.build(:content => fixture_file_upload("/image33kb.jpg", "image/jpg"), :description => Faker::Lorem.characters(number: 10), :account_id => @account.id)
        asset1.attachments.build(:content => fixture_file_upload("/attachment.txt", "text/plain", :binary), :description => Faker::Lorem.characters(number: 10), :account_id => @account.id)
        asset1.save!
        att1 = asset1.attachments.first
        att2 = asset1.attachments.second
        update_attachment_size(att1.id)
        update_attachment_size(att2.id, "UserDraft", ((30 * 1024) * 1024))
        post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :attachments => ([att1.id, att2.id])))
        assert_response(400)
        att1.reload
        att2.reload
        match_json([bad_request_error_pattern("attachments", nil, :append_msg => ("Total attachment(s) size is #{(att1.content_file_size + att2.content_file_size)}, it should not exceed #{AccountConstants.max_attachment_size_bytes}"), :code => :invalid_size)]))
      ensure
        stub_public_api
      end
    end
    it("create asset with with invalid cloud attachments") do
      begin
        (stub_private_api
        asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = Cmdb::CiType.services.id
        create_config_item(:name => asset_name, :ci_type_id => asset_type_id, workspace_id: nil)
        cloud_hash = { :attachment_url => "test", :provider => "box_test", :name => "test.txt", :test => "test" }
        post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :cloud_attachments => ([cloud_hash])))
        assert_response(400)
        match_json([bad_request_error_pattern("test", :invalid_field)]))
      ensure
        stub_public_api
      end
    end
    it("update with user email") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      user_1 = add_new_user(@account)
      asset_1 = create_config_item(:name => asset_name, :user_id => user_1.id, :ci_type_id => asset_type_id, workspace_id: nil)
      user_2 = add_new_user(@account)
      post(:update, construct_params(:id => asset_1.display_id, :user_email => user_2.email))
      assert_response(200)
      asset_1.reload
      actual_response = parse_response(response.body)
      expect(user_2.id).to(eq(actual_response["asset"]["user_id"]))
    end
    it("create without mandatory type fields") do
      begin
        (asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = Cmdb::CiType.services.id
        custom_field = create_ci_type_field(:ci_type_id => asset_type_id, :required => true)
        post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id))
        assert_response(400)
        match_json([bad_request_error_pattern(custom_field.name, :missing_field)]))
      ensure
        custom_field.destroy
      end
    end
    it("create without mandatory default fields") do
      begin
        (asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = Cmdb::CiType.services.id
        mandatory_fields = []
        (mandatory_fields << set_field_as_mandatory(:name => "group"))
        (mandatory_fields << set_field_as_mandatory(:name => "asset_tag"))
        (mandatory_fields << set_field_as_mandatory(:name => "location"))
        post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id))
        assert_response(400)
        match_json([bad_request_error_pattern("asset_tag", :missing_field), bad_request_error_pattern("group_id", :missing_field), bad_request_error_pattern("location_id", :missing_field)]))
      ensure
        mandatory_fields.each { |field| field.destroy }
      end
    end

    it('create asset with with dropdown choice having special character') do
      begin
        asset_name = Faker::Lorem.word
        asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id
        custom_dropdown_choices = ['Vasanth &amp; Co', 'second_choice', 'third_choice']
        custom_dropdown_field = create_ci_type_field({ci_type_id: asset_type_id, col_type: 'dropdown', field_type: 'custom_dropdown', count: 3, choices: custom_dropdown_choices})
        post(:create, construct_params(name: asset_name, asset_type_id: asset_type_id, type_fields: { custom_dropdown_field.name => 'Vasanth & Co' }))
        assert_response(201)
        asset = Cmdb::ConfigItem.find_by(name: asset_name)
        expect(asset).to_not(be_nil)
        actual_response = parse_response(response.body)
        expected_response = asset_show_pattern(asset, ['type_fields'])
        expect(expected_response['asset']['type_fields'][custom_dropdown_field.name]).to(eq('Vasanth & Co'))
        expect(actual_response).to(eq(expected_response))
      ensure
        asset&.destroy
      end
    end

    it('should not create asset with dropdown choice with more than 255 characters') do
      begin
        asset_name = Faker::Lorem.word
        asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id
        custom_dropdown_choices = ['Vasanth &amp; Co', 'second_choice', 'third_choice']
        custom_dropdown_field = create_ci_type_field({ci_type_id: asset_type_id, col_type: 'dropdown', field_type: 'custom_dropdown', count: 3, choices: custom_dropdown_choices})
        value = Faker::Lorem.characters(number: 260) # Value with 260 characters
        post(:create, construct_params(name: asset_name, asset_type_id: asset_type_id, type_fields: { custom_dropdown_field.name => value }))
        assert_response(400)
        match_json([bad_request_error_pattern(custom_dropdown_field.name, :too_long_too_short, current_count: value.length, element_type: 'characters', min_count: 0, max_count: ApiConstants::MAX_LENGTH_STRING), bad_request_error_pattern(custom_dropdown_field.name, 'Value not present in dropdown')])
      end
    end

    it('should not create asset with dropdown choice as number value') do
      begin
        asset_name = Faker::Lorem.word
        asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id
        custom_dropdown_choices = ['Vasanth &amp; Co', 'second_choice', 'third_choice']
        custom_dropdown_field = create_ci_type_field({ci_type_id: asset_type_id, col_type: 'dropdown', field_type: 'custom_dropdown', count: 3, choices: custom_dropdown_choices})
        post(:create, construct_params(name: asset_name, asset_type_id: asset_type_id, type_fields: { custom_dropdown_field.name => 15 }))
        assert_response(400)
        match_json([bad_request_error_pattern(custom_dropdown_field.name, :datatype_mismatch, code: :datatype_mismatch, prepend_msg: :input_received, given_data_type: 'Integer', expected_data_type: 'String'), bad_request_error_pattern(custom_dropdown_field.name, 'Value not present in dropdown')])
      end
    end

    context 'lookup fields for assets' do

      before(:each) do
        @account.enable_itam_asset_custom_lookup!
        @asset_name = Faker::Lorem.word
        @asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id
        @custom_lkp_field = create_ci_type_field({ci_type_id: "#{@asset_type_id}", col_type: 'dropdown', field_type: 'custom_lookup', table_name: 'cmdb_ci_level_0_fields', column_name: 'lf_bigint_ci_01', field_options: {'data_source' => '3', "conditions": []}.with_indifferent_access })
      end

      after(:each) do
        @account.clear_itam_asset_custom_lookup!
      end

      it('create asset with with custom_lkp_field') do
        begin
          post(:create, construct_params(name: @asset_name, asset_type_id: @asset_type_id, type_fields: { @custom_lkp_field.name => @agent.id }))
          assert_response(201)
          asset = Cmdb::ConfigItem.find_by(name: @asset_name)
          expect(asset).to_not(be_nil)
          actual_response = parse_response(response.body)
          expect(actual_response['asset']['type_fields'][@custom_lkp_field.name]).to(eq(@agent.id))
        end
      end

      it('create asset with with custom_lkp_field and render lookup obj on private API') do
        begin
          stub_private_api
          post(:create, construct_params(name: @asset_name, asset_type_id: @asset_type_id, type_fields: { @custom_lkp_field.name => @agent.id }))
          assert_response(201)
          asset = Cmdb::ConfigItem.find_by(name: @asset_name)
          expect(asset).to_not(be_nil)
          actual_response = parse_response(response.body)
          expect(actual_response['asset']['type_fields'][@custom_lkp_field.name]['id']).to(eq(@agent.id))
          expect(actual_response['asset']['type_fields'][@custom_lkp_field.name]['value']).to(eq(@agent.name))
        end
      end

      it('create asset with with custom_lkp_field and render lookup field as nil on private API') do
        begin
          stub_private_api
          post(:create, construct_params(name: @asset_name, asset_type_id: @asset_type_id))
          assert_response(201)
          asset = Cmdb::ConfigItem.find_by(name: @asset_name)
          expect(asset).to_not(be_nil)
          actual_response = parse_response(response.body)
          expect(actual_response['asset']['type_fields'][@custom_lkp_field.name]).to be_nil
        end
      end

      it 'returns error when custom_lkp_field value exceeds BIGINT max' do
        max_bigint = Cmdb::CmdbConstants::MAX_BIGINT_VAL
        post(:create, construct_params(name: @asset_name, asset_type_id: @asset_type_id, type_fields: { @custom_lkp_field.name => max_bigint + 1 }))
        assert_response(400)
      end

      it 'returns error when custom_lkp_field value is below BIGINT min' do
        min_bigint = Cmdb::CmdbConstants::MIN_BIGINT_VAL
        post(:create, construct_params(name: @asset_name, asset_type_id: @asset_type_id, type_fields: { @custom_lkp_field.name => min_bigint - 1 }))
        assert_response(400)
      end
    end

    it("create with nested field level1 empty") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      rand_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:support_service]).id
      custom_field = create_nested_custom_field(:ci_type_id => asset_type_id)
      type_fields_hash = nested_field_hash(custom_field)[:field_values]
      field_names = nested_field_hash(custom_field)[:field_names]
      type_fields_hash.delete(field_names[0])
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      custom_field.destroy
      assert_response(400)
      match_json([bad_request_error_pattern(field_names[1], :"Parent field must not be empty")])
    end
    it("create with nested field level2 wrong value") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      rand_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:support_service]).id
      custom_field = create_nested_custom_field(:ci_type_id => asset_type_id)
      type_fields_hash = nested_field_hash(custom_field)[:field_values]
      field_names = nested_field_hash(custom_field)[:field_names]
      type_fields_hash[field_names[1]] = rand_name
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      custom_field.destroy
      assert_response(400)
      match_json([bad_request_error_pattern(field_names[1], :"Value not present in dropdown")])
    end
    it("create with nested field level2 empty") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:support_service]).id
      custom_field = create_nested_custom_field(:ci_type_id => asset_type_id)
      type_fields_hash = nested_field_hash(custom_field)[:field_values]
      field_names = nested_field_hash(custom_field)[:field_names]
      type_fields_hash.delete(field_names[1])
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      custom_field.destroy
      assert_response(400)
      match_json([bad_request_error_pattern(field_names[2], :"Parent field must not be empty")])
    end
    it("create with nested field level3 wrong value") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      rand_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:support_service]).id
      custom_field = create_nested_custom_field(:ci_type_id => asset_type_id)
      field_names = nested_field_hash(custom_field)[:field_names]
      type_fields_hash = nested_field_hash(custom_field)[:field_values]
      type_fields_hash[field_names[2]] = rand_name
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      custom_field.destroy
      assert_response(400)
      match_json([bad_request_error_pattern(field_names[2], :"Value not present in dropdown")])
    end
    it("create with invalid agent id") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      rand_id = Time.now.to_i
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :agent_id => rand_id))
      assert_response(400)
      match_json([bad_request_error_pattern("agent_id", "#{rand_id}", :code => :invalid_value, :prepend_msg => "There is no agent who corresponds to this ID: ")])
    end
    it("create with invalid user id") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      rand_id = Time.now.to_i
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :user_id => rand_id))
      assert_response(400)
      match_json([bad_request_error_pattern("user_id", "#{rand_id}", :code => :invalid_value, :prepend_msg => "There is no user who corresponds to this ID: ")])
    end
    it("create with invalid group id") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      rand_id = Time.now.to_i
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :group_id => rand_id))
      assert_response(400)
      expect(JSON.parse(response.body)['errors'].first['message'].eql?('Unexpected/invalid field in request'))
    end
    it("create with invalid department") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      rand_id = Time.now.to_i
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :department_id => rand_id))
      assert_response(400)
      match_json([bad_request_error_pattern("department_id", "#{rand_id}", :code => :invalid_value, :prepend_msg => "There is no department which corresponds to this ID: ")])
    end
    it("create with invalid location") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      rand_id = Time.now.to_i
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :location_id => rand_id))
      assert_response(400)
      match_json([bad_request_error_pattern("location_id", "#{rand_id}", :code => :invalid_value, :prepend_msg => "There is no location which corresponds to this ID: ")])
    end
    it("create with invalid product") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      rand_id = Time.now.to_i
      type_fields_hash = { :"product_#{asset_type_id}" => rand_id, :"asset_state_#{asset_type_id}" => "In Use" }
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("product_#{asset_type_id}", "#{rand_id}", :code => :invalid_value, :prepend_msg => "There is no product which corresponds to this ID: ")])
    end
    it("create with product of different ci type") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      consumable_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:consumable]).id
      product = create_itil_product(:ci_type_id => consumable_type_id, :status => 1, :category_id => consumable_type_id)
      type_fields_hash = { :"product_#{asset_type_id}" => product.id, :"asset_state_#{asset_type_id}" => "In Use" }
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("product_#{asset_type_id}", "#{product.id}", :code => :invalid_value, :prepend_msg => "The product which corresponds to this ID: ", :append_msg => (" is not associated with the asset type with ID: #{asset_type_id}"))])
      product.destroy
    end
    it("create with invalid vendor") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      product = create_itil_product(:ci_type_id => asset_type_id, :status => 1)
      rand_id = Time.now.to_i
      type_fields_hash = { :"product_#{asset_type_id}" => product.id, :"vendor_#{asset_type_id}" => rand_id, :"asset_state_#{asset_type_id}" => "In Use" }
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("vendor_#{asset_type_id}", "#{rand_id}", :code => :invalid_value, :prepend_msg => "There is no vendor which corresponds to this ID: ")])
    end
    it("create with vendor not associated with product") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      product = create_itil_product(:ci_type_id => asset_type_id, :status => 1)
      vendor = create_itil_vendor
      type_fields_hash = { :"product_#{asset_type_id}" => product.id, :"vendor_#{asset_type_id}" => vendor.id, :"asset_state_#{asset_type_id}" => "In Use" }
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("vendor_#{asset_type_id}", "#{vendor.id}", :code => :invalid_value, :prepend_msg => "The vendor which corresponds to this ID: ", :append_msg => (" is not associated with the product with ID: #{product.id}"))])
    end
    it("create with warranty expiry date less than acquisition date") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      product = create_itil_product(:ci_type_id => asset_type_id, :status => 1)
      rand_time = Time.now
      type_fields_hash = { :"product_#{asset_type_id}" => product.id, :"asset_state_#{asset_type_id}" => "In Use", :"warranty_expiry_date_#{asset_type_id}" => rand_time, :"acquisition_date_#{asset_type_id}" => (rand_time + 1.day) }
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("warranty_expiry_date_#{asset_type_id}", nil, code: :invalid_value, prepend_msg: 'Warranty expiry date cannot be before or same as the Acquisition date')])
      product.destroy
    end
    it 'create with warranty expiry date same as acquisition date' do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      product = create_itil_product(ci_type_id: asset_type_id, status: 1)
      rand_time = Time.zone.now
      type_fields_hash = { "product_#{asset_type_id}": product.id, "asset_state_#{asset_type_id}": 'In Use', "warranty_expiry_date_#{asset_type_id}": rand_time, "acquisition_date_#{asset_type_id}": rand_time }
      post(:create, construct_params(name: asset_name, asset_type_id: asset_type_id, type_fields: type_fields_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("warranty_expiry_date_#{asset_type_id}", nil, code: :invalid_value, prepend_msg: 'Warranty expiry date cannot be before or same as the Acquisition date')])
      product.destroy
    end
    it("create with invalid asset state") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      product = create_itil_product(:ci_type_id => asset_type_id, :status => 1)
      type_fields_hash = { :"product_#{asset_type_id}" => product.id, :"asset_state_#{asset_type_id}" => "testtesttestt" }
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("asset_state_#{asset_type_id}", "testtesttestt", :code => :invalid_value, :prepend_msg => "There is no asset state which corresponds to this value: ")])
      product.destroy
    end
    it("create with invalid depreciation id") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      rand_id = Time.now.to_i
      product = create_itil_product(:ci_type_id => asset_type_id, :status => 1)
      type_fields_hash = { :"product_#{asset_type_id}" => product.id, :"asset_state_#{asset_type_id}" => "In Use", :depreciation_id => rand_id }
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("depreciation_id", "#{rand_id}", :code => :invalid_value, :prepend_msg => "There is no depreciation which corresponds to this ID: ")])
      product.destroy
    end
    it("create with empty fields for depreciation") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      product = create_itil_product(:ci_type_id => asset_type_id, :status => 1)
      type_fields_hash = { :"product_#{asset_type_id}" => product.id, :"asset_state_#{asset_type_id}" => "In Use", :salvage => 60.5 }
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("cost_#{asset_type_id}", :"This is a required field, if depreciation/salvage is provided."), bad_request_error_pattern("acquisition_date_#{asset_type_id}", :"This is a required field, if depreciation/salvage is provided."), bad_request_error_pattern("depreciation_id", :"This is a required field, if depreciation/salvage is provided.")])
    end
    it 'should not update asset when cost is nil and salvage value is provided' do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      product = create_itil_product(ci_type_id: asset_type_id, status: 1)
      depreciation = create_finance_depreciation
      initial_cost = 300
      initial_salvage = 250
      initial_type_fields = {
        "product_#{asset_type_id}": product.id,
        "asset_state_#{asset_type_id}": 'In Use',
        "cost_#{asset_type_id}": initial_cost,
        "acquisition_date_#{asset_type_id}": Time.current,
        salvage: initial_salvage
      }
      asset = create_config_item(
        name: asset_name,
        ci_type_id: asset_type_id,
        depreciation_id: depreciation.id,
        "acquisition_date_#{asset_type_id}": Time.current,
        type_field_values: initial_type_fields,
        workspace_id: nil
      )
      new_salvage_value = 280
      update_params = construct_params(
        id: asset.display_id,
        type_fields: {
          "acquisition_date_#{asset_type_id}": Time.current,
          "cost_#{asset_type_id}": 300,
          salvage: new_salvage_value
         }
      )
      # Mock cost_value to return nil to simulate nil cost scenario
      allow_any_instance_of(Asset::AssetDelegator).to(receive(:cost_value).and_return(nil))
      put(:update, update_params)
      assert_response(400)
      match_json([bad_request_error_pattern('salvage', :'Salvage should be lesser than cost.')])
      # Cleanup
      asset.destroy
      product.destroy
      depreciation.destroy
    end
    it("create with salvage greater than cost") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      product = create_itil_product(:ci_type_id => asset_type_id, :status => 1)
      depreciation = create_finance_depreciation
      cost = 300
      salvage = 350
      type_fields_hash = { :"product_#{asset_type_id}" => product.id, :"asset_state_#{asset_type_id}" => "In Use", :"cost_#{asset_type_id}" => cost, :salvage => salvage, :depreciation_id => depreciation.id, :"acquisition_date_#{asset_type_id}" => Time.now }
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("salvage", :"Salvage should be lesser than cost.")])
    end
    it("create with invalid user department") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      department_id = create_department.id
      user_id = User.first.id
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :department_id => department_id, :user_id => user_id))
      match_json([bad_request_error_pattern("base", "Department and Used By combination is not valid.")])
    end
    it("create with same serial number") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      product = create_itil_product(:ci_type_id => asset_type_id, :status => 1)
      serial_number = "duplicate_sno"
      type_fields_hash = { :"product_#{asset_type_id}" => product.id, :"asset_state_#{asset_type_id}" => "In Use", :"serial_number_#{asset_type_id}" => serial_number }
      asset = create_config_item(:name => asset_name, :ci_type_id => asset_type_id, :level_field_attributes => ({ :"serial_number_#{asset_type_id}" => serial_number }), workspace_id: nil)
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(400)
      match_json([bad_request_error_pattern(:serial_number, :" must be unique")])
      asset.destroy
      product.destroy
    ensure
    end
    it("create with same values for unique field") do
      begin
        (asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = Cmdb::CiType.services.id
        asset = create_config_item(:name => asset_name, :ci_type_id => asset_type_id, workspace_id: nil)
        mandatory_unique_field = set_field_as_mandatory(:name => "name", :is_unique => true)
        post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id))
        assert_response(400)
        match_json([bad_request_error_pattern("base", "Display Name must be unique")]))
      ensure
        (mandatory_unique_field.destroy
        asset.destroy)
      end
    end
    it("create with disabled ci type") do
      asset_name = Faker::Lorem.words(number: 1).join
      asset_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:business_service])
      asset_type.disabled = true
      asset_type.save
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type.id))
      assert_response(400)
      match_json([bad_request_error_pattern("asset_type_id", asset_type.id, :code => :invalid_value, :prepend_msg => "There is no valid asset type which corresponds to this ID: ")])
      asset_type.disabled = false
      asset_type.save
    end
    it("create with no asset id") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      post(:create, construct_params(:name => asset_name))
      assert_response(400)
      match_json([bad_request_error_pattern("asset_type_id", "", :code => :invalid_value, :prepend_msg => "It should not be blank as this is a mandatory field")])
    end
    it("create with non integer asset id") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      post(:create, construct_params(:name => asset_name, :asset_type_id => ("#{asset_type_id}")))
      assert_response(400)
      match_json([bad_request_error_pattern("asset_type_id", nil, :code => :datatype_mismatch, :append_msg => "The value provided is of type String.It should be of type Positive Integer")])
    end
    it("create with max exceeded decimal datatype field") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      hardware_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:computer]).id
      memory_value = 1024208140000.0
      product = create_itil_product(:ci_type_id => asset_type_id, :status => 1)
      type_fields_hash = { :"product_#{hardware_type_id}" => product.id, :"asset_state_#{hardware_type_id}" => "In Use", :"memory_#{asset_type_id}" => memory_value }
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("memory_#{asset_type_id}", "This field can only contain values between -99999999.99 and 99999999.99")])
    end
    it("create with max exceeded bigint datatype field") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      hardware_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:computer]).id
      diskspace = 9223372036854775808
      product = create_itil_product(:ci_type_id => asset_type_id, :status => 1)
      type_fields_hash = { :"product_#{hardware_type_id}" => product.id, :"asset_state_#{hardware_type_id}" => "In Use", :"disk_space_#{asset_type_id}" => diskspace }
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("disk_space_#{asset_type_id}", "This field can only contain values between -9223372036854775807 and 9223372036854775807")])
    end

    it 'should return bad request error on create when identifier_hash not unique exception is raised' do
      service_type, hardware_type, computer_type = Cmdb::CiType.services, Cmdb::CiType.hardware, Cmdb::CiType.computer
      test_computer_sno, test_computer_mac_add, test_computer_uuid = "sno_#{Time.now.to_i}", "mac_#{Time.now.to_i}", "uuid_#{Time.now.to_i}"
      identifier_hash = Digest::MD5.hexdigest("#{test_computer_sno}-#{test_computer_mac_add}-#{test_computer_uuid}-#{hardware_type.ref_id}")
      create_config_item(ci_type_id: service_type.id, identifier_hash: identifier_hash)
      product = create_itil_product(ci_type_id: computer_type.id, status: 1)
      type_fields_hash = { "product_#{hardware_type.id}": product.id, "asset_state_#{hardware_type.id}": 'In Use', "serial_number_#{hardware_type.id}": test_computer_sno, "mac_address_#{computer_type.id}": test_computer_mac_add, "uuid_#{computer_type.id}": test_computer_uuid }

      post :create, construct_params(name: "test_asset_#{Time.now.to_i}", asset_type_id: computer_type.id, type_fields: type_fields_hash)

      assert_response(400)
      match_json([bad_request_error_pattern('base', 'Asset already exists')])
    end

    it("update without type fields") do
      asset_type_id = Cmdb::CiType.services.id
      asset = create_config_item(:ci_type_id => asset_type_id)
      new_asset_name = "#{Faker::Lorem.words(number: 1).join}"
      put(:update, construct_params(:id => asset.display_id, :name => new_asset_name))
      assert_response(200)
      asset = Cmdb::ConfigItem.find_by(:id => asset)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset, ["type_fields"])
      expect(actual_response).to(eq(expected_response))
      asset.destroy
    end
    it("update with type fields") do
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      asset = create_config_item(:ci_type_id => asset_type_id)
      new_asset_name = "#{Faker::Lorem.words(number: 1).join}"
      new_serial_number = "#{Faker::Lorem.words(number: 1).join}"
      type_fields_hash = { :"serial_number_#{asset_type_id}" => new_serial_number }
      put(:update, construct_params(:id => asset.display_id, :name => new_asset_name, :type_fields => type_fields_hash))
      assert_response(200)
      asset = Cmdb::ConfigItem.find_by(:id => asset)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset, ["type_fields"])
      expect(actual_response).to(eq(expected_response))
      asset.destroy
    end

    it 'update with warranty expiry date less than acquisition date' do
      asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      asset = create_config_item(ci_type_id: asset_type_id)
      rand_time = Time.zone.now
      type_fields_hash = { "warranty_expiry_date_#{asset_type_id}": rand_time, "acquisition_date_#{asset_type_id}": rand_time + 1.day }
      put(:update, construct_params(id: asset.display_id, type_fields: type_fields_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("warranty_expiry_date_#{asset_type_id}", nil, code: :invalid_value, prepend_msg: 'Warranty expiry date cannot be before or same as the Acquisition date')])
    ensure
      asset.destroy
    end

    it 'update with warranty expiry date same as acquisition date' do
      asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      asset = create_config_item(ci_type_id: asset_type_id)
      rand_time = Time.zone.now
      type_fields_hash = { "warranty_expiry_date_#{asset_type_id}": rand_time, "acquisition_date_#{asset_type_id}": rand_time }
      put(:update, construct_params(id: asset.display_id, type_fields: type_fields_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("warranty_expiry_date_#{asset_type_id}", nil, code: :invalid_value, prepend_msg: 'Warranty expiry date cannot be before or same as the Acquisition date')])
    ensure
      asset.destroy
    end

    it("update with null in type fields for services with service awareness feature") do
      begin
        (@account.features.service_awareness.create
        service_id = @account.ci_types.services.id
        type_fields = []
        fields_type = ["text_field", "para_field", "number_field", "decimal_field", "checkbox_field", "date_field"]
        (type_fields << create_ci_type_field(:ci_type_id => service_id, :field_type => "custom_text", :col_type => "text", :column_name => "string_ci_01", :label => "text_field"))
        (type_fields << create_ci_type_field(:ci_type_id => service_id, :field_type => "custom_paragraph", :col_type => "paragraph", :column_name => "text_ci_01", :label => "para_field"))
        (type_fields << create_ci_type_field(:ci_type_id => service_id, :field_type => "custom_bigint", :col_type => "bigint", :column_name => "bigint_ci_01", :label => "number_field"))
        (type_fields << create_ci_type_field(:ci_type_id => service_id, :field_type => "custom_number", :col_type => "number", :column_name => "decimal_ci_01", :label => "decimal_field"))
        (type_fields << create_ci_type_field(:ci_type_id => service_id, :field_type => "custom_checkbox", :col_type => "checkbox", :column_name => "boolean_ci_01", :label => "checkbox_field"))
        (type_fields << create_ci_type_field(:ci_type_id => service_id, :field_type => "custom_date", :col_type => "date", :column_name => "datetime_ci_01", :label => "date_field"))
        asset = create_config_item(:name => "test", :ci_type_id => service_id, :level_field_attributes => ({ :"text_field_#{service_id}" => "text_field", :"para_field_#{service_id}" => "para_field", :"number_field_#{service_id}" => 123, :"decimal_field_#{service_id}" => 12.12, :"checkbox_field_#{service_id}" => true, :"date_field_#{service_id}" => Time.zone.now }))
        put(:update, construct_params(:id => asset.display_id, :type_fields => ({ :"text_field_#{service_id}" => nil, :"para_field_#{service_id}" => nil, :"number_field_#{service_id}" => nil, :"decimal_field_#{service_id}" => nil, :"checkbox_field_#{service_id}" => nil, :"date_field_#{service_id}" => nil })))
        assert_response(200)
        type_fields_resp = JSON.parse(response.body)["asset"]["type_fields"]
        fields_type.each do |type|
          expect(type_fields_resp.key?("#{type}_#{service_id}")).to(eq(true))
          expect(type_fields_resp["#{type}_#{service_id}"]).to(be_nil)
        end)
      ensure
        @account.features.service_awareness.destroy
      end
    end
    it("update with null in type fields for services without service awareness feature") do
      @account.reload.features.service_awareness.destroy
      service_id = @account.ci_types.services.id
      type_fields = []
      fields_type = ["text_field", "para_field", "number_field", "decimal_field", "checkbox_field", "date_field"]
      (type_fields << create_ci_type_field(:ci_type_id => service_id, :field_type => "custom_text", :col_type => "text", :column_name => "string_ci_01", :label => "text_field"))
      (type_fields << create_ci_type_field(:ci_type_id => service_id, :field_type => "custom_paragraph", :col_type => "paragraph", :column_name => "text_ci_01", :label => "para_field"))
      (type_fields << create_ci_type_field(:ci_type_id => service_id, :field_type => "custom_bigint", :col_type => "bigint", :column_name => "bigint_ci_01", :label => "number_field"))
      (type_fields << create_ci_type_field(:ci_type_id => service_id, :field_type => "custom_number", :col_type => "number", :column_name => "decimal_ci_01", :label => "decimal_field"))
      (type_fields << create_ci_type_field(:ci_type_id => service_id, :field_type => "custom_checkbox", :col_type => "checkbox", :column_name => "boolean_ci_01", :label => "checkbox_field"))
      (type_fields << create_ci_type_field(:ci_type_id => service_id, :field_type => "custom_date", :col_type => "date", :column_name => "datetime_ci_01", :label => "date_field"))
      asset = create_config_item(:name => "test", :ci_type_id => service_id, :level_field_attributes => ({ :"text_field_#{service_id}" => "text_field", :"para_field_#{service_id}" => "para_field", :"number_field_#{service_id}" => 123, :"decimal_field_#{service_id}" => 12.12, :"checkbox_field_#{service_id}" => true, :"date_field_#{service_id}" => Time.zone.now }))
      put(:update, construct_params(:id => asset.display_id, :type_fields => ({ :"text_field_#{service_id}" => nil, :"para_field_#{service_id}" => nil, :"number_field_#{service_id}" => nil, :"decimal_field_#{service_id}" => nil, :"checkbox_field_#{service_id}" => nil, :"date_field_#{service_id}" => nil })))
      assert_response(400)
      match_json([bad_request_error_pattern("text_field_#{service_id}", :datatype_mismatch, :code => :datatype_mismatch, :expected_data_type => "String", :given_data_type => "Null", :prepend_msg => :input_received), bad_request_error_pattern("para_field_#{service_id}", :datatype_mismatch, :code => :datatype_mismatch, :expected_data_type => "String", :given_data_type => "Null", :prepend_msg => :input_received), bad_request_error_pattern("number_field_#{service_id}", :min_max_exceeded, :code => :datatype_mismatch, :given_data_type => "Null", :prepend_msg => :input_received, :min_value => (Cmdb::CmdbConstants::MIN_BIGINT_VAL + 1), :max_value => (Cmdb::CmdbConstants::MAX_BIGINT_VAL - 1)), bad_request_error_pattern("decimal_field_#{service_id}", :min_max_exceeded, :code => :datatype_mismatch, :given_data_type => "Null", :prepend_msg => :input_received, :min_value => (Cmdb::CmdbConstants::MIN_DECIMAL_VAL + 0.01), :max_value => (Cmdb::CmdbConstants::MAX_DECIMAL_VAL - 0.01)), bad_request_error_pattern("checkbox_field_#{service_id}", :datatype_mismatch, :code => :datatype_mismatch, :expected_data_type => "Boolean", :given_data_type => "Null", :prepend_msg => :input_received)])
    end
    it("update with null in type fields for non services") do
      hw_id = @account.ci_types.hardware.id
      type_fields = []
      (type_fields << create_ci_type_field(:ci_type_id => hw_id, :field_type => "custom_text", :col_type => "text", :column_name => "string_ci_01", :label => "text_field"))
      (type_fields << create_ci_type_field(:ci_type_id => hw_id, :field_type => "custom_paragraph", :col_type => "paragraph", :column_name => "text_ci_01", :label => "para_field"))
      (type_fields << create_ci_type_field(:ci_type_id => hw_id, :field_type => "custom_bigint", :col_type => "bigint", :column_name => "bigint_ci_01", :label => "number_field"))
      (type_fields << create_ci_type_field(:ci_type_id => hw_id, :field_type => "custom_number", :col_type => "number", :column_name => "decimal_ci_01", :label => "decimal_field"))
      (type_fields << create_ci_type_field(:ci_type_id => hw_id, :field_type => "custom_checkbox", :col_type => "checkbox", :column_name => "boolean_ci_01", :label => "checkbox_field"))
      asset = create_config_item(:name => "test", :ci_type_id => hw_id, :level_field_attributes => ({ :"text_field_#{hw_id}" => "text_field", :"para_field_#{hw_id}" => "para_field", :"number_field_#{hw_id}" => 123, :"decimal_field_#{hw_id}" => 12.12, :"checkbox_field_#{hw_id}" => true }))
      put(:update, construct_params(:id => asset.display_id, :type_fields => ({ :"text_field_#{hw_id}" => nil, :"para_field_#{hw_id}" => nil, :"number_field_#{hw_id}" => nil, :"decimal_field_#{hw_id}" => nil, :"checkbox_field_#{hw_id}" => nil })))
      assert_response(400)
      match_json([bad_request_error_pattern("text_field_#{hw_id}", :datatype_mismatch, :code => :datatype_mismatch, :expected_data_type => "String", :given_data_type => "Null", :prepend_msg => :input_received), bad_request_error_pattern("para_field_#{hw_id}", :datatype_mismatch, :code => :datatype_mismatch, :expected_data_type => "String", :given_data_type => "Null", :prepend_msg => :input_received), bad_request_error_pattern("number_field_#{hw_id}", :min_max_exceeded, :code => :datatype_mismatch, :given_data_type => "Null", :prepend_msg => :input_received, :min_value => (Cmdb::CmdbConstants::MIN_BIGINT_VAL + 1), :max_value => (Cmdb::CmdbConstants::MAX_BIGINT_VAL - 1)), bad_request_error_pattern("decimal_field_#{hw_id}", :min_max_exceeded, :code => :datatype_mismatch, :given_data_type => "Null", :prepend_msg => :input_received, :min_value => (Cmdb::CmdbConstants::MIN_DECIMAL_VAL + 0.01), :max_value => (Cmdb::CmdbConstants::MAX_DECIMAL_VAL - 0.01)), bad_request_error_pattern("checkbox_field_#{hw_id}", :datatype_mismatch, :code => :datatype_mismatch, :expected_data_type => "Boolean", :given_data_type => "Null", :prepend_msg => :input_received)])
    end
    it("update with asset tag in type fields") do
      begin
        (asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
        asset = create_config_item(:ci_type_id => asset_type_id)
        new_asset_name = "#{Faker::Lorem.words(number: 1).join}"
        new_serial_number = "#{Faker::Lorem.words(number: 1).join}"
        type_fields_hash = { :"serial_number_#{asset_type_id}" => new_serial_number }
        asset_tag = "#{Faker::Lorem.words(number: 1).join}"
        put(:update, construct_params(:id => asset.display_id, :name => new_asset_name, :type_fields => type_fields_hash, :asset_tag => asset_tag))
        assert_response(200)
        asset = Cmdb::ConfigItem.find_by(:id => asset)
        actual_response = parse_response(response.body)
        expected_response = asset_show_pattern(asset, ["type_fields"])
        expect(actual_response).to(eq(expected_response)))
      ensure
        asset.destroy
      end
    end
    it("update with same serial number") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      serial_number = "duplicate_sno"
      asset = create_config_item(:name => asset_name, :ci_type_id => asset_type_id, :level_field_attributes => ({ :"serial_number_#{asset_type_id}" => serial_number }))
      type_fields_hash = { :"serial_number_#{asset_type_id}" => serial_number }
      new_asset = create_config_item(:name => asset_name, :ci_type_id => asset_type_id)
      put(:update, construct_params(:id => new_asset.display_id, :type_fields => type_fields_hash))
      assert_response(400)
      match_json([bad_request_error_pattern(:serial_number, :" must be unique")])
    end
    it("update with valid params with eol fields") do
      begin
        asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
        asset = create_config_item(:name => asset_name, :ci_type_id => asset_type_id, :end_of_life => Time.zone.today.strftime("%d-%m-%Y"))
        eol = (Time.zone.now + 3.years).strftime('%Y-%m-%d')
        put(:update, construct_params(id: asset.display_id, end_of_life: eol))
        assert_response(200)
        asset = Cmdb::ConfigItem.find_by(:id => asset)
        actual_response = parse_response(response.body)
        expect(actual_response['asset']['id']).to(eq(asset.id))
      ensure
        asset.destroy
      end
    end
    it("update with invalid params with eol fields") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      asset = create_config_item(:name => asset_name, :ci_type_id => asset_type_id, :end_of_life => Time.zone.today.strftime("%d-%m-%Y"))
      put(:update, construct_params(:id => asset.display_id, :end_of_life => (Time.zone.now + 3.years).strftime("%d-%m-%Y")))
      assert_response(400)
      match_json([bad_request_error_pattern(:end_of_life, :"It should be a valid date in the yyyy-mm-dd format")])
    end
    it("update for invalid asset") do
      rand_id = Time.now.to_i
      new_asset_name = "#{Faker::Lorem.words(number: 1).join}"
      put(:update, construct_params(:id => rand_id, :name => new_asset_name))
      assert_response(404)
    end
    it("update with invalid field") do
      asset = create_config_item
      put(:update, construct_params(:id => asset.display_id, :invalid_param => "invalid"))
      assert_response(400)
      match_json([bad_request_error_pattern("invalid_param", :invalid_field)])
      asset.destroy
    end
    it("update for trashed asset") do
      asset = create_config_item
      put(:update, construct_params(:id => asset.display_id, :invalid_param => "invalid"))
      assert_response(400)
      match_json([bad_request_error_pattern("invalid_param", :invalid_field)])
      asset.destroy
    end
    it("update with empty required nested fields") do
      begin
        (asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:support_service]).id
        asset = create_config_item(:ci_type_id => asset_type_id)
        custom_field = create_nested_custom_field(:ci_type_id => asset_type_id, :required => true)
        type_fields_hash = nested_field_hash(custom_field)[:field_values]
        field_names = nested_field_hash(custom_field)[:field_names]
        type_fields_hash.delete(field_names[1])
        type_fields_hash.delete(field_names[2])
        put(:update, construct_params(:id => asset.display_id, :type_fields => type_fields_hash))
        assert_response(400)
        match_json([bad_request_error_pattern(field_names[1], :missing_field), bad_request_error_pattern(field_names[2], :missing_field)]))
      ensure
        custom_field.destroy
      end
    end
    it("update with null asset id") do
      asset = create_config_item
      put(:update, construct_params(:id => asset.display_id, :asset_type_id => nil))
      assert_response(400)
      match_json([bad_request_error_pattern("asset_type_id", :datatype_mismatch, :code => :datatype_mismatch, :prepend_msg => :input_received, :given_data_type => "Null", :expected_data_type => :"Positive Integer")])
    end
    it("update user asset with d42 integration") do
      begin
        set_custom_header(@agent, 'device_42')
        user_asset = create_config_item(:ci_type_id => Cmdb::CiType.services.id, :author_type => "User", :author_id => @agent.id, :impact => Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low])
        allow_any_instance_of(Asset::AssetsController).to(receive(:mkp_app_installed?).and_return(true))
        put(:update, construct_params(:id => user_asset.display_id, :impact => "high"))
        assert_response(200)
        user_asset.reload
      ensure
        user_asset.destroy
      end
    end
    it("update discovery asset with d42 integration") do
      begin
        set_custom_header(@agent, 'device_42')
        discovery_asset = create_config_item(:ci_type_id => @account.ci_types.hardware.id, :author_type => "Itil::Probe", :author_id => 1, :impact => Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low])
        allow_any_instance_of(Asset::AssetsController).to(receive(:mkp_app_installed?).and_return(true))
        put(:update, construct_params(:id => discovery_asset.display_id, :impact => "high"))
        assert_response(200)
        discovery_asset.reload
        expect(discovery_asset.author_id).to_not(be_nil)
      ensure
        discovery_asset.destroy
      end
    end

    # it('update discovery asset with intune integration and update last_updated_by') do
    #   set_custom_header(@agent, 'intune')
    #   discovery_asset = create_config_item(ci_type_id: @account.ci_types.hardware.id, author_type:'Itil::Probe', author_id: 1, impact: Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low], last_updated_source: 'Itil::Probe', workspace_id: 2)
    #   allow_any_instance_of(Asset::AssetsController).to(receive(:mkp_source_integration?).and_return(true))
    #   put(:update, construct_params({ id: discovery_asset.display_id }, { impact: 'high' }))
    #   assert_response(200)
    #   discovery_asset.reload
    #   expect(Cmdb::CmdbHelper::INTUNE_AUTHOR).to_not(eq(discovery_asset.author_type))
    #   expect(discovery_asset.author_id).to_not(be_nil)
    #   expect(discovery_asset.last_updated_source).to be_eql('Intune')
    # end

    # it('update user created asset with intune integration and update author and last_updated_by') do
    #   set_custom_header(@agent, 'intune')
    #   @agent.make_current
    #   user_asset = create_config_item(ci_type_id: @account.ci_types.hardware.id, author_type: 'User', author_id: 1, impact: Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low], last_updated_source: 'User', workspace_id: 2)
    #   allow_any_instance_of(Asset::AssetsController).to(receive(:mkp_source_integration?).and_return(true))
    #   put(:update, construct_params({ id: user_asset.display_id }, { impact: 'high' }))
    #   assert_response(200)
    #   user_asset.reload
    #   expect(user_asset.author_type).to be_eql(Cmdb::CmdbHelper::INTUNE_AUTHOR)
    #   expect(user_asset.author_id).to be_nil
    #   expect(user_asset.last_updated_source).to be_eql(Cmdb::CmdbHelper::INTUNE_AUTHOR)
    # end

    it("update asset in archived workspace") do
      begin
        deleted_workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:archived], primary: false)
        deleted_workspace_asset = create_config_item(:workspace_id => deleted_workspace.display_id)
        put(:update, construct_params(:id => deleted_workspace_asset.display_id, :name => "asdfsa"))
        assert_response(403)
      end
    end
    it 'update asset in single workspace mode - should throw an error' do
      begin
        asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id
        updated_asset_name = Faker::Lorem.word
        ws_info = { :workspace_info => ([{ :workspace_id => Workspace.primary_workspace.display_id, :roles => ([{ :role_id => @ci_role.id, :scope => 0 }]) }]) }
        test_agent = add_test_esm_agent(@account, ws_info)
        login_as(test_agent)
        allow(Workspace).to(receive(:single_workspace_mode).and_return(true))
        test_asset = create_config_item(:name => Faker::Lorem.word, :ci_type_id => asset_type_id, :workspace_id => Workspace.primary_workspace.display_id)
        put(:update, construct_params(:id => test_asset.display_id, :name => updated_asset_name, :workspace_id => 312312))
        assert_response(400)
        expect(JSON.parse(@response.body)['errors'].first['message'].eql?('The workspace of an Asset cannot be changed through the Update action. Use the Move action instead.')).to be(true)
      end
    end

    it 'should return bad request error on update when identifier_hash not unique exception is raised' do
      service_type, hardware_type, computer_type = Cmdb::CiType.services, Cmdb::CiType.hardware, Cmdb::CiType.computer
      test_computer_sno, test_computer_mac_add, test_computer_uuid = "sno_#{Time.now.to_i}", "mac_#{Time.now.to_i}", "uuid_#{Time.now.to_i}"
      identifier_hash = Digest::MD5.hexdigest("#{test_computer_sno}-#{test_computer_mac_add}-#{test_computer_uuid}-#{hardware_type.ref_id}")
      create_config_item(ci_type_id: service_type.id, identifier_hash: identifier_hash) # existing asset with identifier_hash
      test_asset = create_config_item(ci_type_id: computer_type.id, level_field_attributes: {"serial_number_#{hardware_type.id}": test_computer_sno} ) # trying to update this asset with same identifier hash in below request
      type_fields_hash = { "asset_state_#{hardware_type.id}": 'In Use', "serial_number_#{hardware_type.id}": test_computer_sno, "mac_address_#{computer_type.id}": test_computer_mac_add, "uuid_#{computer_type.id}": test_computer_uuid }

      post :update, construct_params(id: test_asset.display_id, type_fields: type_fields_hash)

      assert_response(400)
      match_json([bad_request_error_pattern('base', 'Asset already exists')])
    end

    it("show") do
      asset = create_config_item
      get(:show, controller_params(:id => asset.display_id))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset)
      expect(actual_response).to(eq(expected_response))
    end

    it('show with special character dropdown choice') do
      asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      custom_dropdown_choices = ['Vasanth &amp; Co', 'second_choice', 'third_choice']
      custom_dropdown_field = create_ci_type_field({ci_type_id: asset_type_id, col_type: 'dropdown', field_type: 'custom_dropdown', count: 3, choices: custom_dropdown_choices})
      asset = create_config_item(ci_type_id: asset_type_id, level_field_attributes: { custom_dropdown_field.name => custom_dropdown_choices[0] })
      sideloads = ['type_fields']
      get(:show, controller_params(id: asset.display_id, include: sideloads.join(',')))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset, sideloads)
      expect(expected_response['asset']['type_fields'][custom_dropdown_field.name]).to(eq('Vasanth & Co'))
      expect(actual_response).to(eq(expected_response))
    end

    it("show with sideloads") do
      asset = create_config_item
      sideloads = ["type_fields"]
      get(:show, controller_params(:id => asset.display_id, :include => sideloads.join(",")))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset, sideloads)
      expect(actual_response).to(eq(expected_response))
    end
    it('show with source_asset_ids sideloads') do
      asset = create_config_item
      sideloads = ['source_asset_ids']
      get(:show, controller_params(id: asset.display_id, include: sideloads.join(',')))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset, sideloads)
      expect(actual_response).to(eq(expected_response))
    end
    it('show with invalid sideloads') do
      asset = create_config_item
      sideloads = ["problems"]
      get(:show, controller_params(:id => asset.display_id, :include => sideloads.join(",")))
      assert_response(400)
      match_json([bad_request_error_pattern("include", :not_included, :list => Asset::AssetConstants::SIDE_LOADING.join(", "))])
    end
    it("show with invalid fields") do
      asset = create_config_item
      get(:show, controller_params(:id => asset.display_id, :invalid_field => "dummy"))
      assert_response(400)
      match_json([bad_request_error_pattern("invalid_field", :invalid_field)])
    end
    it("show with empty include field") do
      asset = create_config_item
      sideloads = [""]
      get(:show, controller_params(:id => asset.display_id, :include => sideloads.join(",")))
      assert_response(400)
      match_json([bad_request_error_pattern("include", :not_included, :list => Asset::AssetConstants::SIDE_LOADING.join(", "))])
    end
    it("show invalid id") do
      asset = create_config_item
      get(:show, controller_params(:id => 0))
      assert_response(404)
    end
    it("show invalid id with sideloads") do
      asset = create_config_item
      sideloads = ["type_fields"]
      get(:show, controller_params(:id => 0, :include => sideloads.join(",")))
      assert_response(404)
    end
    it("show deleted") do
      asset = create_config_item
      asset.update_column(:deleted, true)
      get(:show, controller_params(:id => asset.display_id))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset)
      expect(actual_response).to(eq(expected_response))
    end
    it("show with assets without type fields") do
      asset = create_config_item(:ci_type_id => 4)
      get(:show, controller_params(:id => asset.display_id))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset)
      expect(actual_response).to(eq(expected_response))
    end
    it("show with domain name in level fields") do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      domain_name = "#{Faker::Lorem.words(number: 1).join}.com"
      previous_domain_count = @account.domains.count
      asset_domain = Itil::Domain.create(:name => domain_name)
      @domain_names[asset_domain.id] = asset_domain.name
      sideloads = ["type_fields"]
      type_fields_hash = { :"asset_state_#{asset_type_id}" => (Cmdb::CmdbHelper::IN_USE), :"domain_#{asset_type_id}" => ("#{asset_domain.id}") }
      asset = create_config_item(:name => asset_name, :ci_type_id => asset_type_id, :level_field_attributes => type_fields_hash)
      current_domain_count = @account.domains.reload.count
      get(:show, controller_params(:id => asset.display_id, :include => sideloads.join(",")))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = asset_show_pattern(asset, ["type_fields"])
      expect(actual_response).to(eq(expected_response))
      expect(asset.domain_name).to(eq(domain_name))
      expect((previous_domain_count + 1)).to(eq(current_domain_count))
      asset.destroy
      @domain_names.delete(asset_domain.id)
      @account.domains.last.destroy
    end

    it("index") do
      get(:index, controller_params)
      assert_response(200)
    end
    it("index for listing active assets") do
      assets_array = []
      3.times { (assets_array << create_config_item) }
      assets_array.first.update_attribute(:deleted, true)
      get(:index, controller_params(:order_by => "id", :order_type => "asc"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = asset_index_pattern(assets_array[(1..-1)])
      expect(actual_response).to(eq(expected_response))
    end
    it("index with no results") do
      get(:index, controller_params)
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = asset_index_pattern
      expect(actual_response).to(eq(expected_response))
    end
    it("index should not list archived workspace assets") do
      begin
        (deleted_workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:archived], primary: false)
        ws_info = { :workspace_info => ([{ :workspace_id => Workspace.primary_workspace.display_id, :roles => ([{ :role_id => @ci_role.id, :scope => 0 }]) }, { :workspace_id => deleted_workspace.display_id, :roles => ([{ :role_id => @ci_role.id, :scope => 0 }]) }]) }
        test_agent = add_test_esm_agent(@account, ws_info)
        login_as(test_agent)
        primary_workspace_asset, _deleted_workspace_asset = create_config_item(:workspace_id => Workspace.primary_workspace.display_id), create_config_item(:workspace_id => deleted_workspace.display_id)
        get(:index, controller_params)
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_index_pattern([primary_workspace_asset])
        expect(actual_response).to(eq(expected_response)))
      end
    end
    it("index should not show workspace id in single workspace mode") do
      begin
        (ws_info = { workspace_info: ([{ workspace_id: Workspace.primary_workspace.display_id, roles: ([{ role_id: @ci_role.id, scope: 0 }]) }]) }
        test_agent = add_test_esm_agent(@account, ws_info)
        login_as(test_agent)
        allow(Workspace).to(receive(:single_workspace_mode).and_return(true))
        primary_workspace_asset = create_config_item(:workspace_id => Workspace.primary_workspace.display_id)
        get(:index, controller_params)
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_index_pattern([primary_workspace_asset])
        expect(actual_response).to(eq(expected_response)))
      end
    end
    it("index with sideloads") do
      assets_array = []
      3.times { (assets_array << create_config_item) }
      sideloads = ["type_fields"]
      get(:index, controller_params(:order_by => "id", :order_type => "asc", :include => sideloads.join(",")))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = asset_index_pattern(assets_array, sideloads)
      expect(actual_response).to(eq(expected_response))
    end
    it('index with source_asset_ids sideloads') do
      assets_array = []
      3.times { (assets_array << create_config_item) }
      sideloads = ['source_asset_ids']
      get(:index, controller_params(order_by: 'id', order_type: 'asc', include: sideloads.join(',')))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = asset_index_pattern(assets_array, sideloads)
      expect(actual_response).to(eq(expected_response))
    end
    it('index with invalid sideloads') do
      get(:index, controller_params(order_by: 'id', order_type: 'asc', include: 'invalid_sideload'))
      assert_response(400)
      match_json([bad_request_error_pattern("include", :not_included, :list => Asset::AssetConstants::SIDE_LOADING.join(", "))])
    end
    it("index for listing trashed assets") do
      assets_array = []
      asset_ids = []
      3.times do
        asset = create_config_item
        (asset_ids << asset.id)
        (assets_array << asset)
      end
      Cmdb::ConfigItem.where(:id => asset_ids[(1..-1)]).update_all(:deleted => true)
      get(:index, controller_params(:order_by => "id", :order_type => "asc", :trashed => true))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = asset_index_pattern(assets_array[(1..-1)])
      expect(actual_response).to(eq(expected_response))
    end
    it("index with invalid fields") do
      get(:index, controller_params(:invalid_field => "dummy"))
      assert_response(400)
      match_json([bad_request_error_pattern("invalid_field", :invalid_field)])
    end
    Asset::AssetConstants::ORDER_BY.each do |order_by_field|
      define_method("test_index_for_sort_by_#{order_by_field}") do
        assets_array = []
        asset_ids = []
        params_hash = { :order_by => ("#{order_by_field}"), :order_type => "asc" }
        (1..3).to_a.each do |n|
          (asset_ids << create_config_item(:name => ("Test_Asset_#{n}"), :department_id => n, :location_id => n, :user_id => n, :agent_id => n))
        end
        assets_array = Cmdb::ConfigItem.where(:id => asset_ids).order("#{params_hash[:order_by]} #{params_hash[:order_type]}")
        get(:index, controller_params(params_hash))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_index_pattern(assets_array)
        expect(actual_response).to(eq(expected_response))
      end
    end
    it("index order when assets have same created timestamp") do
      begin
        (asset_ids = []
        same_time = Time.now.utc
        3.times do
          asset = create_config_item
          (asset_ids << asset.id)
        end
        Cmdb::ConfigItem.where(:id => asset_ids).update_all(:created_at => same_time)
        get(:index, controller_params(:order_by => "created_at", :order_type => "asc"))
        assert_response(200)
        expected = JSON.parse(response.body)["assets"].map { |item| item["id"] }
        expect(asset_ids).to(eq(expected)))
      ensure
        Cmdb::ConfigItem.where(:id => asset_ids).destroy_all
      end
    end
    it("index for pagination") do
      assets_array = []
      10.times { (assets_array << create_config_item) }
      get(:index, controller_params(:order_by => "id", :order_type => "asc", :per_page => 5, :page => 2))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = asset_index_pattern(assets_array[(5..-1)])
      expect(actual_response).to(eq(expected_response))
    end
    it("index for query filter") do
      skip("search service not setup.")
      assets_array = []
      2.times { (assets_array << create_config_item) }
      get(:index, controller_params(:query => ("asset_tag:'#{assets_array.first.asset_tag}'")))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = asset_index_pattern([assets_array.first], sideloads)
      expect(actual_response).to(eq(expected_response))
    end
    it("index for query filter with valid field page num") do
      skip("search service not setup.")
      assets_array = []
      hardware = @account.ci_types.hardware
      31.times { (assets_array << create_config_item(:ci_type_id => hardware.id)) }
      get(:index, controller_params(:query => ("asset_type_id:'#{hardware.id}'"), :page => 2))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = asset_index_pattern([assets_array.last], sideloads)
      expect(actual_response).to(eq(expected_response))
    end
    it("index for query filter with valid field trashed") do
      skip("search service not setup.")
      assets_array = []
      2.times { (assets_array << create_config_item) }
      assets_array.first.update_attribute(:deleted, true)
      get(:index, controller_params(:query => "asset_tag:'#{assets_array.first.asset_tag}'", :trashed => true))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = asset_index_pattern([assets_array.first], sideloads)
      expect(actual_response).to(eq(expected_response))
    end
    it("index for query filter with invalid field per page") do
      skip("search service not setup.")
      get(:index, controller_params(:query => "asset_tag: 'test_tag'", :per_page => 50))
      assert_response(400)
      match_json([bad_request_error_pattern("per_page", :invalid_field)])
    end
    it("index to list all assets for agents with global scope") do
      global_asset_role = create_role(:name => Faker::Name.name, :privilege_list => (["manage_tickets", "0", "view_ci", "", "edit_note_own", "0", "0", "0"]), :modules_scope => ({ "tickets_scope" => "0", "cmdb_scope" => "12" }))
      agent = add_agent_to_account(@account, :role_ids => ([global_asset_role.id]), :active => true)
      5.times do |i|
        create_config_item(:group_id => create_group(@account).id, :requester_id => agent.user.id)
      end
      total_assets = Cmdb::ConfigItem.active.count
      log_in(agent.user)
      get(:index, controller_params)
      assert_response(200)
      expect((JSON.parse(response.body)["assets"].count == total_assets)).to(be_truthy)
    end
    it("index search in all assets for agents with global scope") do
      skip("search service not setup.")
      global_asset_role = create_role(:name => Faker::Name.name, :privilege_list => (["manage_tickets", "0", "view_ci", "", "edit_note_own", "0", "0", "0"]), :modules_scope => ({ "tickets_scope" => "0", "cmdb_scope" => "12" }))
      agent = add_agent_to_account(@account, :role_ids => ([global_asset_role.id]), :active => true)
      5.times do |i|
        create_config_item(:group_id => create_group(@account).id, :requester_id => agent.user.id, :asset_tag => ("test_asset_tag #{i}"))
      end
      total_assets = Cmdb::ConfigItem.active.count
      log_in(agent.user)
      get(:index, controller_params(:query => "\"asset_tag: 'test_asset_tag'\"", :per_page => 50))
      assert_response(200)
      expect((JSON.parse(response.body)["assets"].count == total_assets)).to(be_truthy)
    end
    it("index to list only group assets for agents with group scope") do
      new_group = create_group(@account)
      group_asset_role = create_role(:name => Faker::Name.name, :privilege_list => (["manage_tickets", "0", "view_ci", "", "edit_note_own", "0", "0", "0"]), :modules_scope => ({ "tickets_scope" => "0", "cmdb_scope" => "13" }))
      agent = add_agent_to_account(@account, :role => group_asset_role.id, :active => true, :group_id => new_group.id)
      create_config_item(:group_id => new_group.id, :requester_id => agent.user.id)
      log_in(agent.user)
      get(:index, controller_params)
      assert_response(200)
      expect((JSON.parse(response.body)["assets"].count == 1)).to(be_truthy)
    end
    it("index to search assets in groups belonging to user") do
      skip("search service not setup.")
      new_group = create_group(@account)
      group_asset_role = create_role(:name => Faker::Name.name, :privilege_list => (["manage_tickets", "0", "view_ci", "", "edit_note_own", "0", "0", "0"]), :modules_scope => ({ "tickets_scope" => "0", "cmdb_scope" => "13" }))
      agent = add_agent_to_account(@account, :role => group_asset_role.id, :active => true, :group_id => new_group.id)
      create_config_item(:group_id => new_group.id, :asset_tag => ("test_asset_tag #{i}"))
      create_config_item(:group_id => create_group(@account).id)
      log_in(agent.user)
      get(:index, controller_params(:query => "asset_tag: 'test_asset_tag'", :per_page => 50))
      assert_response(200)
      expect((JSON.parse(response.body)["assets"].count == 1)).to(be_truthy)
    end
    it("index for agent with assigned items scope to not show other assets not assigned to the agent") do
      begin
        (skip("search service not setup.")
        auth = ActionController::HttpAuthentication::Basic.encode_credentials(agent.user.single_access_token, "X")
        @request.env["HTTP_AUTHORIZATION"] = auth
        allow_any_instance_of(Agent).to(receive(:assigned_assets_permission).and_return(true))
        view_ci_role = create_role(:name => Faker::Name.name, :privilege_list => (["manage_tickets", "0", "view_ci", "", "edit_note_own", "0", "0", "0"]))
        agent_params = { :active => true, :user_roles_attributes => ([{ :role_id => view_ci_role.id, :scope => User::SCOPE_MAPPING_BY_TOKEN["assigned_items"], :group_id => nil }]) }
        agent = add_agent_to_account(@account, agent_params)
        create_config_item(:ci_type_id => @account.ci_types.hardware.id)
        log_in(agent.user)
        get(:index, controller_params(:query => ("\"asset_type_id:#{@account.ci_types.hardware.id}\"")))
        assert_response(200)
        expect((JSON.parse(response.body)["assets"].count == 0)).to(be_truthy))
      ensure

      end
    end
    it("index for agent with assigned items scope to show assets only assigned to the agent") do
      begin
        (skip("search service not setup.")
        allow_any_instance_of(Agent).to(receive(:assigned_assets_permission).and_return(true))
        auth = ActionController::HttpAuthentication::Basic.encode_credentials(agent.user.single_access_token, "X")
        @request.env["HTTP_AUTHORIZATION"] = auth
        view_ci_role = create_role(:name => Faker::Name.name, :privilege_list => (["manage_tickets", "0", "view_ci", "", "edit_note_own", "0", "0", "0"]))
        agent_params = { :active => true, :user_roles_attributes => ([{ :role_id => view_ci_role.id, :scope => User::SCOPE_MAPPING_BY_TOKEN["assigned_items"], :group_id => nil }]) }
        agent = add_agent_to_account(@account, agent_params)
        create_config_item(:name => "Agent Hardware 1", :agent_id => agent.user.id, :ci_type_id => @account.ci_types.hardware.id)
        create_config_item(:name => "Agent Hardware 2", :agent_id => agent.user.id, :ci_type_id => @account.ci_types.hardware.id)
        log_in(agent.user)
        get(:index, controller_params(:query => ("\"asset_type_id:#{@account.ci_types.hardware.id}\"")))
        assert_response(200)
        expect((JSON.parse(response.body)["assets"].count == 2)).to(be_truthy)
        expect((JSON.parse(response.body)["assets"].map(&:name) == ["Agent Hardware 1", "Agent Hardware 2"])).to(be_truthy))
      ensure

      end
    end
    it("index with search term to return empty result for user with no group having group scope") do
      skip("search service not setup.")
      new_role = create_role(:name => Faker::Name.name, :privilege_list => (["manage_tickets", "0", "view_ci", "", "edit_note_own", "0", "0", "0"]), :modules_scope => ({ "tickets_scope" => "0", "cmdb_scope" => "13" }))
      agent = add_agent_to_account(@account, :role => new_role.id, :active => true)
      create_config_item(:group_id => create_group(@account).id, :asset_tag => "test_asset_tag")
      log_in(agent.user)
      get(:index, controller_params(:query => "asset_tag: 'test_asset_tag'", :per_page => 50))
      assert_response(200)
      expect((JSON.parse(response.body)["assets"].count == 0)).to(be_truthy)
    end
    it("index for query filter with unsupported field ci type id") do
      get(:index, controller_params(:query => ("\"ci_type_id:#{@account.ci_types.hardware.id}\"")))
      assert_response(400)
      match_json([bad_request_error_pattern("ci_type_id", :invalid_field)])
    end
    it("index for query filter with valid field asset type id") do
      begin
        (hardware_assets = []
        execute_in_utc_zone do
          5.times do
            (hardware_assets << create_config_item(:ci_type_id => @account.ci_types.hardware.id))
          end
        end
        allow_any_instance_of(SearchService::QueryHandler).to(receive(:query_results).and_return(stubbed_asset_search_response(hardware_assets, 5)))
        get(:index, controller_params(:query => ("\"asset_type_id:#{@account.ci_types.hardware.id}\"")))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_index_pattern(hardware_assets)
        expect(actual_response).to(eq(expected_response)))
      ensure

      end
    end
    it("index with invalid search and filter query formats") do
      get(:index, controller_params(:search => "\"name'mac book'\"", :filter => "("))
      match_json([bad_request_error_pattern("search", "It should be in the format, \"search_field:'search_term'\""), bad_request_error_pattern("filter", Freshquery::Constants::QUERY_FORMAT_INVALID)])
    end
    it("index with invalid fields in search and filter query") do
      get(:index, controller_params(:search => "\"description:'This mac is used by user'\"", :filter => "\"custom_text:'test this text'\""))
      match_json([bad_request_error_pattern('search', :not_included, list: 'name,asset_tag,serial_number,uuid,item_id,mac_addresses,ip_addresses,imei_number'), bad_request_error_pattern('custom_text', :invalid_field)])
    end
    it("index by searching asset in name field") do
      begin
        (service_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services])
        asset_names = ["mac book", "mac book pro", "air pods", "air pods pro", "samsung tab"]
        assets = []
        execute_in_utc_zone do
          5.times do |i|
            (assets << create_config_item(:name => asset_names[i], :ci_type_id => service_type.id))
          end
          (assets << create_config_item(:name => "mac book desktop", :ci_type_id => service_type.id, :deleted => true))
        end
        allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_asset_search_response(assets.select { |asset| asset.name =~ /mac book/ and (not asset.deleted) }.reverse, 2)))
        get(:index, controller_params(:search => "\"name:'mac book'\""))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_index_pattern(assets.select { |asset| asset.name =~ /mac book/ and (not asset.deleted) }.reverse)
        expect(actual_response).to(eq(expected_response))
        expect("2").to(eq(response.headers["X-Search-Results-Count"])))
      ensure
        (
        destroy_created_ci_in_tests(assets))
      end
    end
    it("index by searching asset in tag field") do
      begin
        (service_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services])
        asset_names = ["mac book", "mac book pro", "air pods", "air pods pro", "samsung tab"]
        assets = []
        execute_in_utc_zone do
          5.times do |i|
            (assets << create_config_item(:name => asset_names[i], :ci_type_id => service_type.id, :asset_tag => ("#{asset_names[i]}_tag_#{Time.now.to_i}")))
          end
          (assets << create_config_item(:name => "mac book desktop", :ci_type_id => service_type.id, :asset_tag => "mac book_tag", :deleted => true))
        end
        allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_asset_search_response(assets.select do |asset|
          asset.asset_tag =~ /mac book_tag/ and (not asset.deleted)
        end.reverse, 1)))
        get(:index, controller_params(:search => "\"asset_tag:'mac book_tag'\""))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_index_pattern(assets.select do |asset|
          asset.asset_tag =~ /mac book_tag/ and (not asset.deleted)
        end.reverse)
        expect(actual_response).to(eq(expected_response))
        expect("1").to(eq(response.headers["X-Search-Results-Count"])))
      ensure
        (
        destroy_created_ci_in_tests(assets))
      end
    end
    it("index with sideload by searching asset in serial no field") do
      begin
        (hardware_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware])
        asset_names = ["mac book", "mac book pro", "air pods", "air pods pro", "samsung tab"]
        assets = []
        sideloads = ["type_fields"]
        execute_in_utc_zone do
          5.times do |i|
            (assets << create_config_item(:name => asset_names[i], :ci_type_id => hardware_type.id, :level_field_attributes => ({ :"serial_number_#{hardware_type.id}" => ("HNS34435-#{i}") })))
          end
          (assets << create_config_item(:name => "mac book desktop", :ci_type_id => hardware_type.id, :deleted => true, :level_field_attributes => ({ :"serial_number_#{hardware_type.id}" => "BNS3443-7" })))
        end
        allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_asset_search_response(assets[(0..-2)].reverse, 5)))
        get(:index, controller_params(:search => "\"serial_number:'HNS34435'\"", :include => "type_fields"))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_index_pattern(assets.select { |asset| asset.serial_number =~ /HNS34435/ }.reverse, sideloads)
        expect(actual_response).to(eq(expected_response))
        expect("5").to(eq(response.headers["X-Search-Results-Count"])))
      ensure
        (
        destroy_created_ci_in_tests(assets))
      end
    end
    it("index with filter query") do
      begin
        (service_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services])
        hardware_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware])
        asset_names = ["mac book", "mac book pro", "air pods", "air pods pro", "samsung tab", "dell monitor"]
        assets = []
        execute_in_utc_zone do
          (0..2).each do |i|
            (assets << create_config_item(:name => asset_names[i], :ci_type_id => service_type.id))
          end
          (3..5).each do |i|
            (assets << create_config_item(:name => asset_names[i], :ci_type_id => hardware_type.id))
          end
        end
        allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_asset_search_response(assets[(0..2)].reverse, 3)))
        get(:index, controller_params(:filter => ("\"asset_type_id:#{service_type.id} and user_id:null and agent_id:null\"")))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_index_pattern(assets[(0..2)].reverse)
        expect(actual_response).to(eq(expected_response))
        expect("3").to(eq(response.headers["X-Search-Results-Count"])))
      ensure
        (
        destroy_created_ci_in_tests(assets))
      end
    end
    it("index with filter and max per page") do
      begin
        (@account.enable_asset_filter_page_limit!
        hardware_type_id = Cmdb::CiType.hardware.id
        service_type_id = Cmdb::CiType.services.id
        assets = []
        execute_in_utc_zone do
          (0..99).each do |i|
            (assets << create_config_item(:name => ("Test pagination asset - #{i}"), :ci_type_id => service_type_id))
          end
          (100..110).each do |i|
            (assets << create_config_item(:name => ("Test pagination asset - #{i}"), :ci_type_id => hardware_type_id))
          end
        end
        allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_asset_search_response(assets[(0..99)].reverse, 100)))
        get(:index, controller_params(:filter => ("\"asset_type_id:#{service_type_id}\""), :per_page => 100))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_index_pattern(assets[(0..99)].reverse)
        expect(actual_response).to(eq(expected_response))
        expect("100").to(eq(response.headers["X-Search-Results-Count"])))
      ensure
        (
        destroy_created_ci_in_tests(assets)
        @account.clear_asset_filter_page_limit!)
      end
    end
    it("index with filter and page greater than40") do
      begin
        (@account.enable_asset_filter_page_limit!
        hardware_type_id = Cmdb::CiType.hardware.id
        service_type_id = Cmdb::CiType.services.id
        assets = []
        execute_in_utc_zone do
          (0..99).each do |i|
            (assets << create_config_item(:name => ("Test pagination asset - #{i}"), :ci_type_id => service_type_id))
          end
          (100..110).each do |i|
            (assets << create_config_item(:name => ("Test pagination asset - #{i}"), :ci_type_id => hardware_type_id))
          end
        end
        allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_asset_search_response([assets[49]], 100)))
        get(:index, controller_params(:filter => ("\"asset_type_id:#{service_type_id}\""), :per_page => 1, :page => 50))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_index_pattern([assets[49]])
        expect(actual_response).to(eq(expected_response))
        expect("100").to(eq(response.headers["X-Search-Results-Count"])))
      ensure
        (
        destroy_created_ci_in_tests(assets)
        @account.clear_asset_filter_page_limit!)
      end
    end
    it("index with filter and page greater than100") do
      begin
        (@account.enable_asset_filter_page_limit!
        get(:index, controller_params(:filter => ("\"asset_type_id:#{Cmdb::CiType.hardware.id}\""), :page => 102))
        assert_response(400)
        match_json([bad_request_error_pattern("page", :per_page_invalid, :max_value => 100, :code => :invalid_value)]))
      ensure
        @account.clear_asset_filter_page_limit!
      end
    end
    it("index with filter and per page greater than100") do
      begin
        (@account.enable_asset_filter_page_limit!
        get(:index, controller_params(:filter => ("\"asset_type_id:#{Cmdb::CiType.hardware.id}\""), :per_page => 102))
        assert_response(400)
        match_json([bad_request_error_pattern("per_page", :per_page_invalid, :max_value => 100, :code => :invalid_value)]))
      ensure
        @account.clear_asset_filter_page_limit!
      end
    end
    it("index with filter and per page when filter page limit feature disabled") do
      if @account.asset_filter_page_limit? then
        @account.clear_asset_filter_page_limit!
      end
      get(:index, controller_params(:filter => ("\"asset_type_id:#{Cmdb::CiType.hardware.id}\""), :per_page => 40))
      assert_response(400)
      match_json([bad_request_error_pattern("per_page", :invalid_field, :code => :invalid_value)])
    end
    it("index with filter and page greater than40 when filter page limit feature disabled") do
      if @account.asset_filter_page_limit? then
        @account.clear_asset_filter_page_limit!
      end
      get(:index, controller_params(:filter => ("\"asset_type_id:#{Cmdb::CiType.hardware.id}\""), :page => 41))
      assert_response(400)
      match_json([bad_request_error_pattern("page", :per_page_invalid, :max_value => 40, :code => :invalid_value)])
    end
    it("index with valid search and filter queries") do
      begin
        (service_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services])
        hardware_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware])
        asset_names = ["mac book", "mac book pro", "air pods", "air pods pro", "mac book max", "mac book pro max"]
        assets = []
        execute_in_utc_zone do
          (0..2).each do |i|
            (assets << create_config_item(:name => asset_names[i], :ci_type_id => service_type.id))
          end
          (3..5).each do |i|
            (assets << create_config_item(:name => asset_names[i], :ci_type_id => hardware_type.id))
          end
        end
        allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_asset_search_response(assets[(0..1)].reverse, 2)))
        get(:index, controller_params(:search => "\"name:'mac book'\"", :filter => ("\"asset_type_id:#{service_type.id} and user_id:null and agent_id:null\"")))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_index_pattern(assets[(0..1)].reverse)
        expect(actual_response).to(eq(expected_response))
        expect("2").to(eq(response.headers["X-Search-Results-Count"])))
      ensure
        (
        destroy_created_ci_in_tests(assets))
      end
    end
    it("index in trash with valid search and filter queries") do
      begin
        (service_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services])
        hardware_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware])
        asset_names = ["mac book", "mac book pro", "air pods", "air pods pro", "mac book max", "mac book pro max"]
        assets = []
        execute_in_utc_zone do
          (0..2).each do |i|
            (assets << create_config_item(:name => asset_names[i], :ci_type_id => service_type.id))
          end
          (3..5).each do |i|
            (assets << create_config_item(:name => asset_names[i], :ci_type_id => hardware_type.id, :deleted => true))
          end
        end
        allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_asset_search_response(assets[(4..5)].reverse, 2)))
        get(:index, controller_params(:search => "\"name:'mac book'\"", :filter => ("\"asset_type_id:#{hardware_type.id} and user_id:null and agent_id:null\""), :trashed => true))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_index_pattern(assets[(4..5)].reverse)
        expect(actual_response).to(eq(expected_response))
        expect("2").to(eq(response.headers["X-Search-Results-Count"])))
      ensure
        (
        destroy_created_ci_in_tests(assets))
      end
    end
    it("index with search and filter queries along with pagination") do
      begin
        (service_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services])
        hardware_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware])
        assets = []
        execute_in_utc_zone do
          (0..59).each do |i|
            (assets << create_config_item(:name => ("Test pagination asset - #{i}"), :ci_type_id => service_type.id))
          end
          (60..89).each do |i|
            (assets << create_config_item(:name => ("Test pagination asset - #{i}"), :ci_type_id => hardware_type.id))
          end
        end
        allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_asset_search_response(assets[(30..59)].reverse, 60, 2, 30)))
        get(:index, controller_params(:search => "\"name:'Test pagination'\"", :filter => ("\"asset_type_id:#{service_type.id} and user_id:null and agent_id:null\""), :page => 2))
        assert_response(200)
        expect("60").to(eq(response.headers["X-Search-Results-Count"]))
        actual_response = parse_response(response.body)
        expected_response = asset_index_pattern(assets[(30..59)].reverse)
        expect(actual_response).to(eq(expected_response)))
      ensure
        (
        destroy_created_ci_in_tests(assets))
      end
    end
    it("index for group privilege with search and filter queries") do
      begin
        (ci_group_level_role = create_role(:name => "test group role", :privilege_list => (["view_ci", "", "0", "0"]), :modules_scope => ({ "cmdb_scope" => "13" }))
        privileged_group = create_group(@account, :name => "Asset View Group")
        unprivileged_group = create_group(@account, :name => "Asset Edit Group")
        ci_group_agent = add_test_agent(@account, :user_roles_attributes => ([{ :role_id => ci_group_level_role.id }]), :group_id => privileged_group.id)
        login_as(ci_group_agent)
        accessible_assets, inaccessible_assets = [], []
        service_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services])
        execute_in_utc_zone do
          2.times do |i|
            (accessible_assets << create_config_item(:name => ("Test Asset - #{(i + 1)}"), :ci_type_id => service_type.id, :group_id => privileged_group.id))
            (inaccessible_assets << create_config_item(:name => ("Test Asset - #{(i + 3)}"), :ci_type_id => service_type.id, :group_id => unprivileged_group.id))
          end
        end
        allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_asset_search_response(accessible_assets.reverse, 2)))
        get(:index, controller_params(:search => "\"name:'Test Asset'\"", :filter => ("\"asset_type_id:#{service_type.id} and user_id:null and agent_id:null\"")))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_index_pattern(accessible_assets.reverse)
        expect(actual_response).to(eq(expected_response)))
      ensure
        (
        destroy_created_ci_in_tests((accessible_assets + inaccessible_assets))
        ci_group_agent.destroy
        ([privileged_group] + [unprivileged_group]).each { |group| group.destroy }
        RoleDeleteService.new({role_obj: ci_group_level_role}).call)
      end
    end
    it("index for view ci privilege with search and filter queries") do
      begin
        (allow_any_instance_of(Agent).to(receive(:assigned_assets_permission).and_return(true))
        view_ci_role = create_role(:name => "test view ci role", :privilege_list => (["manage_tickets", "0", "view_ci", "", "edit_note_own", "0", "0", "0"]))
        view_ci_agent = add_test_agent(@account, :active => true, :user_roles_attributes => ([{ :role_id => view_ci_role.id, :scope => User::SCOPE_MAPPING_BY_TOKEN["assigned_items"], :group_id => nil }]))
        accessible_assets, inaccessible_assets = [], []
        service_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services])
        execute_in_utc_zone do
          2.times do |i|
            (accessible_assets << create_config_item(:name => ("Test Asset - #{(i + 1)}"), :ci_type_id => service_type.id, :agent_id => view_ci_agent.id))
            (inaccessible_assets << create_config_item(:name => ("Test Asset - #{(i + 3)}"), :ci_type_id => service_type.id))
          end
        end
        log_in(view_ci_agent)
        allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_asset_search_response(accessible_assets.reverse, 2)))
        get(:index, controller_params(:search => "\"name:'Test Asset'\"", :filter => ("\"asset_type_id:#{service_type.id}\"")))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_index_pattern(accessible_assets.reverse)
        expect(actual_response).to(eq(expected_response)))
      ensure

        destroy_created_ci_in_tests((accessible_assets + inaccessible_assets))
        view_ci_agent.destroy
        RoleDeleteService.new({role_obj: view_ci_role}).call
      end
    end
    it("index with filter params containing double quotes") do
      begin
        (service_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services])
        hardware_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware])
        asset_names = ["mac book", "mac book pro", "air pods", "air pods pro", "Macbook pro 16\\\"", "Macbook pro 16\\\""]
        assets = []
        execute_in_utc_zone do
          (0..2).each do |i|
            (assets << create_config_item(:name => asset_names[i], :ci_type_id => service_type.id))
          end
          (3..5).each do |i|
            (assets << create_config_item(:name => asset_names[i], :ci_type_id => hardware_type.id, :deleted => true))
          end
        end
        allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_asset_search_response(assets[(4..5)].reverse, 2)))
        get(:index, controller_params(:filter => "\"name:'Macbook pro 16\"' and user_id:null and agent_id:null\"", :trashed => true))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_index_pattern(assets[(4..5)].reverse)
        expect(actual_response).to(eq(expected_response))
        expect("2").to(eq(response.headers["X-Search-Results-Count"])))
      ensure
        (
        destroy_created_ci_in_tests(assets))
      end
    end
    it("index with filter params containing single quotes") do
      begin
        (service_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services])
        hardware_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware])
        asset_names = ["mac book", "mac book pro", "air pods", "air pods pro", "Macbook pro's", "Macbook pro's"]
        assets = []
        execute_in_utc_zone do
          (0..2).each do |i|
            (assets << create_config_item(:name => asset_names[i], :ci_type_id => service_type.id))
          end
          (3..5).each do |i|
            (assets << create_config_item(:name => asset_names[i], :ci_type_id => hardware_type.id, :deleted => true))
          end
        end
        allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_asset_search_response(assets[(4..5)].reverse, 2)))
        get(:index, controller_params(:filter => "\"name:'Macbook pro's' and user_id:null and agent_id:null\"", :trashed => true))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_index_pattern(assets[(4..5)].reverse)
        expect(actual_response).to(eq(expected_response))
        expect("2").to(eq(response.headers["X-Search-Results-Count"])))
      ensure
        (
        destroy_created_ci_in_tests(assets))
      end
    end

    it("destroy for valid item") do
      asset = create_config_item(:ci_type_id => @account.ci_types.hardware.id)
      delete(:destroy, controller_params(:id => asset.display_id))
      assert_response(204)
    end
    it("destroy for invalid item") do
      delete(:destroy, controller_params(:id => -1))
      assert_response(404)
    end
    it("destroy for items with empty mandatory fields") do
      begin
        (asset = create_config_item(:ci_type_id => @account.ci_types.hardware.id)
        mandatory_field = set_field_as_mandatory(:name => "location")
        delete(:destroy, controller_params(:id => asset.display_id))
        assert_response(204))
      ensure
        mandatory_field.destroy
      end
    end
    it("destroy for item associated to loaner service request") do
      ci_type = @account.ci_types.computer
      product = create_itil_product
      asset = create_config_item(:ci_type_id => ci_type.id, :usage_type => Catalog::ItemConstants::ITEM_TYPE[:loaner], :level_field_attributes => ({ "product_#{ci_type.root.id}" => product.id }))
      service_request = create_service_request
      category = create_service_category
      loaner_item = create_service_item(category.id, :ci_type_id => ci_type.id, :product_id => product.id, :item_type => Catalog::ItemConstants::ITEM_TYPE[:loaner])
      req_item = create_catalog_requested_item(service_request.id, loaner_item.id, 1)
      asset_request = req_item.cmdb_requests.create(:item_id => asset.id, :from_date => 1.day.ago, :to_date => 10.days.from_now)
      delete(:destroy, controller_params(:id => asset.display_id))
      assert_response(400)
      req_item.destroy
      loaner_item.destroy
      category.destroy
      service_request.destroy
    end
    it("restore successfully for deleted item") do
      asset = create_config_item(:ci_type_id => @account.ci_types.hardware.id, :deleted => true)
      put(:restore, controller_params(:id => asset.display_id))
      assert_response(204)
    end
    it("restore successfully for disabled item") do
      asset = create_config_item(:ci_type_id => @account.ci_types.hardware.id, :disabled => true)
      put(:restore, controller_params(:id => asset.display_id))
      assert_response(204)
    end
    it("restore for invalid item") do
      put(:restore, controller_params(:id => -1))
      assert_response(404)
    end
    it("restore for valid item in precondition asset limit reached") do
      asset = create_config_item(ci_type_id: @account.ci_types.hardware.id, author_type: (Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR), deleted: true)
      allow_any_instance_of(Cmdb::ConfigItem).to(receive(:enable_ci?).and_return(false))
      put(:restore, controller_params(:id => asset.display_id))

      assert_response(400)
    end
    it("restore for items with empty mandatory fields") do
      begin
        (asset = create_config_item(:ci_type_id => @account.ci_types.hardware.id, :deleted => true)
        mandatory_field = set_field_as_mandatory(:name => "location")
        put(:restore, controller_params(:id => asset.display_id))
        assert_response(204))
      ensure
        mandatory_field.destroy
      end
    end
    it("destroy valid item forever") do
      asset = create_config_item(:ci_type_id => @account.ci_types.hardware.id, :deleted => true)
      put(:delete_forever, controller_params(:id => asset.display_id))
      assert_response(204)
      asset.reload
      expect(asset.trashed).to(eq(true))
    end
    it("destroy valid item forever that is not destoyed yet") do
      asset = create_config_item(:ci_type_id => @account.ci_types.hardware.id)
      put(:delete_forever, controller_params(:id => asset.display_id))
      assert_response(204)
      asset.reload
      expect(asset.trashed).to(eq(true))
    end
    it("destroy invalid item forever") do
      asset = create_config_item(:ci_type_id => @account.ci_types.hardware.id)
      put(:delete_forever, controller_params(:id => -1))
      assert_response(404)
    end
    it("components") do
      asset = create_config_item
      get(:components, controller_params(:id => asset.display_id))
      assert_response(200)
      asset.destroy
    end
    it("components for asset with no components") do
      asset = create_config_item(:ci_type_id => @account.ci_types.hardware.id)
      get(:components, controller_params(:id => asset.display_id))
      assert_response(200)
      match_json(component_index_pattern([]))
      asset.destroy
    end
    it("components for computer with components") do
      asset = create_config_item(:ci_type_id => @account.ci_types.computer.id)
      5.times do
        create_cmdb_component(:config_item_id => asset.id, :component_type => 1)
      end
      component_array = asset.cmdb_components
      get(:components, controller_params(:id => asset.display_id))
      assert_response(200)
      match_json(component_index_pattern(component_array))
      asset.destroy
    end
    it("contracts for asset without contract feature") do
      @account.features.contract.destroy
      @account.reload
      asset = create_config_item
      get(:contracts, controller_params(:id => asset.display_id))
      @account.features.contract.create
      assert_response(403)
      match_json(request_error_pattern(:require_feature, :feature => "Contract,Cmdb"))
    end
    it("contracts for an asset") do
      asset = create_config_item
      contract = create_license(:contract_type => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], :contract_items_attributes => ({ :item_ids => ("#{asset.id}") }))
      get(:contracts, controller_params(:id => asset.display_id))
      assert_response(200)
      expect(JSON.parse(response.body)["contracts"][0]["id"]).to(eq(contract.display_id))
    end
    it("item contract response pattern") do
      asset = create_config_item
      default_type_contract = create_license(:contract_type => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], :contract_items_attributes => ({ :item_ids => ("#{asset.id}") }))
      custom_type_contract = create_license(:contract_type => create_contract_type.contract_type_id, :contract_items_attributes => ({ :item_ids => ("#{asset.id}") }))
      get(:contracts, controller_params(:id => asset.display_id))
      assert_response(200)
      match_json(asset_contract_index_pattern([default_type_contract, custom_type_contract]))
    end
    it("item contract for pagination") do
      asset = create_config_item
      contract1 = create_license(:contract_type => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], :contract_items_attributes => ({ :item_ids => ("#{asset.id}") }))
      contract2 = create_license(:contract_type => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], :contract_items_attributes => ({ :item_ids => ("#{asset.id}") }))
      get(:contracts, controller_params(:id => asset.display_id, :per_page => 1, :page => 2))
      assert_response(200)
      expect(JSON.parse(response.body)["contracts"][0]["id"]).to(eq(contract2.display_id))
    end
    it("item contract for invalid params") do
      asset = create_config_item
      get(:contracts, controller_params(:id => asset.display_id, :per_page => "invalid", :page => "invalid"))
      match_json([bad_request_error_pattern("page", :datatype_mismatch, :expected_data_type => "Positive Integer", :code => :invalid_value), bad_request_error_pattern("per_page", :per_page_invalid, :max_value => 100, :code => :invalid_value)])
      assert_response(400)
    end
    it("item contract for private api") do
      begin
        (stub_private_api
        asset = create_config_item
        contract = nil
        2.times do
          contract = create_license(:contract_type => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], :contract_items_attributes => ({ :item_ids => ("#{asset.id}") }))
        end
        meta_hash = { "total_items" => 2, "total_pages" => 2, "current_page" => 2 }
        get(:contracts, controller_params(:id => asset.display_id, :per_page => 1, :page => 2))
        assert_response(200)
        expect(JSON.parse(response.body)["contracts"][0]["id"]).to(eq(contract.display_id))
        expect(JSON.parse(response.body)["meta"]).to(eq(meta_hash)))
      ensure
        stub_public_api
      end
    end
    it("all requests for an item") do
      asset = create_config_item
      tickets = []
      2.times do
        ticket_params = { :email => Faker::Internet.email, :cc_emails => ([Faker::Internet.email, Faker::Internet.email]), :description => Faker::Lorem.paragraph, :subject => Faker::Lorem.words(number: 10).join(" "), :priority => 2, :status => 3, :type => "Incident", :responder_id => @agent.id, :source => 1, :tags => ([Faker::Name.name, Faker::Name.name]), :due_by => 14.days.since.iso8601, :fr_due_by => 1.days.since.iso8601 }
        ticket = create_ticket(ticket_params)
        ticket.cmdb_requests.create(:item_id => asset.id)
        (tickets << ticket)
      end
      get(:requests, controller_params(:id => asset.display_id))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["requests"][0]["id"]).to(eq(tickets[0].cmdb_requests[0][:id]))
      expect(actual_response["requests"][1]["id"]).to(eq(tickets[1].cmdb_requests[0][:id]))
      tickets.each { |req| req.destroy }
    end
    it("all requests for an item with no requests") do
      asset = create_config_item
      get(:requests, controller_params(:id => asset.display_id))
      assert_response(200)
      expect(JSON.parse(response.body)["requests"]).to(be_empty)
    end
    it("all requests for an item with pagination") do
      asset = create_config_item
      requestables = []
      2.times do
        ticket_params = { :email => Faker::Internet.email, :cc_emails => ([Faker::Internet.email, Faker::Internet.email]), :description => Faker::Lorem.paragraph, :subject => Faker::Lorem.words(number: 10).join(" "), :priority => 2, :status => 3, :type => "Incident", :responder_id => @agent.id, :source => 1, :tags => ([Faker::Name.name, Faker::Name.name]), :due_by => 14.days.since.iso8601, :fr_due_by => 1.days.since.iso8601 }
        ticket = create_ticket(ticket_params)
        ticket.cmdb_requests.create(:item_id => asset.id)
        (requestables << ticket)
        problem = create_problem
        problem.cmdb_requests.create(:item_id => asset.id)
        (requestables << problem)
        change = create_change
        change.cmdb_requests.create(:item_id => asset.id)
        (requestables << change)
        release = create_release
        release.cmdb_requests.create(:item_id => asset.id)
        (requestables << release)
      end
      reqs = asset.cmdb_requests.includes(:requestable).order(:id)
      get(:requests, controller_params(:id => asset.display_id, :per_page => 3, :page => 2))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["requests"][0]["id"]).to(eq(requestables[3].cmdb_requests[0][:id]))
      expect(actual_response["requests"][1]["id"]).to(eq(requestables[4].cmdb_requests[0][:id]))
      expect(actual_response["requests"][2]["id"]).to(eq(requestables[5].cmdb_requests[0][:id]))
      expected_response = request_index_pattern(reqs[(3..5)], @ticket_pcr_status)
      expect(actual_response).to(eq(expected_response))
      requestables.each { |req| req.destroy }
    end
    it("specific requests for an item with pagination mobile private") do
      stub_private_api
      asset = create_config_item
      requestables = []
      2.times do
        problem = create_problem
        problem.cmdb_requests.create(:item_id => asset.id)
        (requestables << problem)
      end
      2.times do
        ticket_params = { :email => Faker::Internet.email, :cc_emails => ([Faker::Internet.email, Faker::Internet.email]), :description => Faker::Lorem.paragraph, :subject => Faker::Lorem.words(number: 10).join(" "), :priority => 2, :status => 3, :type => "Incident", :responder_id => @agent.id, :source => 1, :tags => ([Faker::Name.name, Faker::Name.name]), :due_by => 14.days.since.iso8601, :fr_due_by => 1.days.since.iso8601 }
        ticket = create_ticket(ticket_params)
        ticket.cmdb_requests.create(:item_id => asset.id)
        (requestables << ticket)
      end
      2.times do
        change = create_change
        change.cmdb_requests.create(:item_id => asset.id)
        (requestables << change)
      end
      reqs = asset.cmdb_requests.includes(:requestable).order(:id)
      get(:requests, controller_params(:id => asset.display_id, :per_page => 3, :page => 1))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["requests"][0]["id"]).to(eq(requestables[2].cmdb_requests[0][:id]))
      expect(actual_response["requests"][1]["id"]).to(eq(requestables[3].cmdb_requests[0][:id]))
      expect(actual_response["requests"][2]["id"]).to(eq(requestables[4].cmdb_requests[0][:id]))
      expected_response = request_index_pattern(reqs[(2..4)], @ticket_pcr_status, true)
      expect(actual_response).to(eq(expected_response))
      requestables.each { |req| req.destroy }
    end
    it("all requests for an invalid item") do
      get(:requests, controller_params(:id => -1))
      assert_response(404)
    end
    it("unresolved tickets for past 30 days") do
      begin
        (stub_private_api
        asset = create_config_item
        tickets = []
        problems = []
        4.times do
          ticket = create_ticket
          ticket.cmdb_requests.create(:item_id => asset.id)
          (tickets << ticket)
        end
        2.times do
          problem = create_problem
          problem.cmdb_requests.create(:item_id => asset.id)
          (problems << problem)
        end
        tickets[1].update_column(:updated_at, Time.now)
        tickets[2].update_column(:updated_at, 40.days.ago.utc)
        tickets[3].update_column(:status, ::Ticket::TicketField::TicketStatus::CLOSED)
        ticket_requests = asset.tickets.where(:id => tickets[(0..1)]).sort_by(&:id)
        get(:requests, controller_params(:id => asset.display_id, :request_type => "tickets"))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = tpcr_requests_index_pattern(ticket_requests, "ticket", true)
        actual_response["tickets"] = actual_response["tickets"].sort_by{|h| h['id']}
        expected_response["tickets"] = expected_response["tickets"].sort_by{|h| h['id']}
        expect(actual_response).to(eq(expected_response)))
      ensure
        (asset.destroy
        tickets.each { |ticket| ticket.destroy }
        problems.each { |problem| problem.destroy })
      end
    end
    it("unresolved problems for past 30 days") do
      begin
        (stub_private_api
        asset = create_config_item
        problems = []
        tickets = []
        4.times do
          problem = create_problem
          problem.cmdb_requests.create(:item_id => asset.id)
          (problems << problem)
        end
        2.times do
          ticket = create_ticket
          ticket.cmdb_requests.create(:item_id => asset.id)
          (tickets << ticket)
        end
        problems[1].update_column(:updated_at, Time.now)
        problems[2].update_column(:updated_at, 40.days.ago.utc)
        problems[3].update_column(:status, Itil::ProblemConstants::CLOSED)
        problem_requests = asset.problems.where(:id => problems[(0..1)]).sort_by(&:id)
        get(:requests, controller_params(:id => asset.display_id, :request_type => "problems"))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = tpcr_requests_index_pattern(problem_requests, "problem", true)
        actual_response["problems"] = actual_response["problems"].sort_by{|h| h['id']}
        expected_response["problems"] = expected_response["problems"].sort_by{|h| h['id']}
        expect(actual_response).to(eq(expected_response)))
      ensure
        (asset.destroy
        tickets.each { |ticket| ticket.destroy }
        problems.each { |problem| problem.destroy })
      end
    end
    it("unresolved changes for past 30 days") do
      begin
        (stub_private_api
        asset = create_config_item
        changes = []
        tickets = []
        4.times do
          change = create_change
          change.cmdb_requests.create(:item_id => asset.id)
          (changes << change)
        end
        2.times do
          ticket = create_ticket
          ticket.cmdb_requests.create(:item_id => asset.id)
          (tickets << ticket)
        end
        changes[1].update_column(:updated_at, Time.now)
        changes[2].update_column(:updated_at, 40.days.ago.utc)
        changes[3].update_column(:status, Itil::ChangeConstants::CLOSED)
        change_requests = asset.itil_changes.where(:id => changes[(0..1)]).sort_by(&:id).reverse
        get(:requests, controller_params(:id => asset.display_id, :request_type => "changes"))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = tpcr_requests_index_pattern(change_requests, "change", true)
        actual_response["changes"] = actual_response["changes"].sort_by{|h| h['id']}
        expected_response["changes"] = expected_response["changes"].sort_by{|h| h['id']}
        expect(actual_response).to(eq(expected_response)))
      ensure
        (asset.destroy
        tickets.each { |ticket| ticket.destroy }
        changes.each { |problem| problem.destroy })
      end
    end
    it("unresolved releases for past 30 days") do
      begin
        (stub_private_api
        asset = create_config_item
        releases = []
        tickets = []
        4.times do
          release = create_release
          release.cmdb_requests.create(:item_id => asset.id)
          (releases << release)
        end
        2.times do
          ticket = create_ticket
          ticket.cmdb_requests.create(:item_id => asset.id)
          (tickets << ticket)
        end
        releases[1].update_column(:updated_at, Time.now)
        releases[2].update_column(:updated_at, 40.days.ago.utc)
        releases[3].update_column(:status, Itil::ReleaseConstants::COMPLETED)
        release_requests = asset.releases.where(:id => releases[(0..1)]).sort_by(&:id).reverse
        get(:requests, controller_params(:id => asset.display_id, :request_type => "releases"))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = tpcr_requests_index_pattern(release_requests, "release", true)
        actual_response["releases"] = actual_response["releases"].sort_by{|h| h['id']}
        expected_response["releases"] = expected_response["releases"].sort_by{|h| h['id']}
        expect(actual_response).to(eq(expected_response)))
      ensure
        (asset.destroy
        tickets.each { |ticket| ticket.destroy }
        releases.each { |problem| problem.destroy })
      end
    end
    it("unresolved tpcr with invalid request type") do
      begin
        (stub_private_api
        asset = create_config_item
        get(:requests, controller_params(:id => asset.display_id, :request_type => "invalid_tpcr"))
        assert_response(400))
      ensure
        asset.destroy
      end
    end
    it("index shows assets in groups with view ci privileges") do
      begin
        build_asset_access_control_items
        stub_access_control
        login_as(@view_spec_group_agent)
        view_asset, non_view = create_config_item(:group_id => @privileged_group.id), create_config_item(:group_id => @unprivileged_group.id)
        get(:index, controller_params)
        assert_response(200)
        expected = JSON.parse(response.body)["assets"].map { |item| item["id"] }
        expect([view_asset.id]).to(eq(expected))
      ensure
      end
    end
    it("index shows assets in member groups with view ci privileges") do
      begin
        (build_asset_access_control_items
        stub_access_control
        login_as(@view_member_group_agent)
        view_asset, non_view = create_config_item(:group_id => @member_group.id), create_config_item(:group_id => @privileged_group.id)
        get(:index, controller_params)
        assert_response(200)
        expected = JSON.parse(response.body)["assets"].map { |item| item["id"] }
        expect([non_view.id, view_asset.id]).to(eq(expected)))
      ensure
        (
        view_asset.destroy
        non_view.destroy)
      end
    end

    it('when sre_asset_list_force_index flag is enabled, forces index and lists the assets') do
      allow(Account.current).to receive(:sre_asset_list_force_index?).and_return(true)
      Account.current.enable_sre_asset_list_force_index!
      assets_array = []
      3.times { (assets_array << create_config_item) }
      assets_array.first.update(deleted: true)
      get(:index, controller_params(order_by: 'id', order_type: 'asc'))
      assert_response(200)
    ensure
      Account.current.clear_sre_asset_list_force_index!
    end
    it("components for computer with components for agent with view ci privileges for asset") do
      build_asset_access_control_items
      stub_access_control
      login_as(@view_restricted_agent)
      asset = create_config_item(:agent_id => @view_restricted_agent.id)
      5.times do
        create_cmdb_component(:config_item_id => asset.id, :component_type => 1)
      end
      component_array = asset.cmdb_components
      get(:components, controller_params(:id => asset.display_id))
      assert_response(200)
      match_json(component_index_pattern(component_array))
    end
    it("component for asset without view privieges") do
      begin
        build_asset_access_control_items
        stub_access_control
        login_as(@view_restricted_agent)
        asset = create_config_item(:user_id => @view_restricted_agent.id)
        create_cmdb_component(:config_item_id => asset.id, :component_type => 1)
        component_array = asset.cmdb_components
        get(:components, controller_params(:id => asset.display_id))
        assert_response(403)
      ensure

      end
    end
    it("show asset in group with view ci privilege") do
      begin
        build_asset_access_control_items
        stub_access_control
        login_as(@view_spec_group_agent)
        asset = create_config_item(:group_id => @privileged_group.id)
        get(:show, controller_params(:id => asset.display_id))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_show_pattern(asset)
        expect(actual_response).to(eq(expected_response))
      ensure

      end
    end
    it("show asset in member group with view ci privilege") do
      begin
        build_asset_access_control_items
        stub_access_control
        login_as(@view_member_group_agent)
        asset = create_config_item(:group_id => @member_group.id)
        get(:show, controller_params(:id => asset.display_id))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_show_pattern(asset)
        expect(actual_response).to(eq(expected_response))
      ensure

      end
    end
    it("show asset in member group with view ci privilege in specified and member group") do
      begin
        build_asset_access_control_items
        stub_access_control
        login_as(@view_spec_member_agent)
        asset = create_config_item(:group_id => @member_group.id)
        get(:show, controller_params(:id => asset.display_id))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_show_pattern(asset)
        expect(actual_response).to(eq(expected_response))
      ensure

      end
    end
    it("show asset assigned to agent with view ci privilege") do
      begin
        build_asset_access_control_items
        stub_access_control
        login_as(@view_restricted_agent)
        asset = create_config_item(:agent_id => @view_restricted_agent.id)
        get(:show, controller_params(:id => asset.display_id))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_show_pattern(asset)
        expect(actual_response).to(eq(expected_response))
      ensure

      end
    end
    it("show asset in group without view ci privilege") do
      begin
        build_asset_access_control_items
        stub_access_control
        login_as(@view_spec_group_agent)
        asset = create_config_item(:group_id => @unprivileged_group.id)
        get(:show, controller_params(:id => asset.display_id))
        assert_response(403)
      ensure

      end
    end
    it("show asset not assigned to agent with view ci privilege") do
      begin
        build_asset_access_control_items
        stub_access_control
        login_as(@view_restricted_agent)
        asset = create_config_item(:user_id => @view_restricted_agent.id)
        get(:show, controller_params(:id => asset.display_id))
        assert_response(403)
      ensure

      end
    end
    it("update asset in group with manage ci privilege") do
      begin
        build_asset_access_control_items
        stub_access_control
        login_as(@edit_spec_group_agent)
        asset = create_config_item(:ci_type_id => Cmdb::CiType.services.id, :group_id => @privileged_group.id)
        put(:update, construct_params(:id => asset.display_id, :name => Faker::Lorem.characters(number: 30)))
        asset.reload
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_show_pattern(asset, ["type_fields"])
        expect(actual_response).to(eq(expected_response))
      ensure

      end
    end
    it("update asset in member group with manage ci privilege") do
      begin
        build_asset_access_control_items
        stub_access_control
        login_as(@edit_member_group_agent)
        asset = create_config_item(:ci_type_id => Cmdb::CiType.services.id, :group_id => @member_group.id)
        put(:update, construct_params(:id => asset.display_id, :name => Faker::Lorem.characters(number: 30)))
        asset.reload
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_show_pattern(asset, ["type_fields"])
        expect(actual_response).to(eq(expected_response))
      ensure

      end
    end
    it("update asset in member group with manage ci privilege in specified and member group") do
      begin
        build_asset_access_control_items
        stub_access_control
        login_as(@edit_spec_member_agent)
        asset = create_config_item(:ci_type_id => Cmdb::CiType.services.id, :group_id => @member_group.id)
        put(:update, construct_params(:id => asset.display_id, :name => Faker::Lorem.characters(number: 30)))
        asset.reload
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_show_pattern(asset, ["type_fields"])
        expect(actual_response).to(eq(expected_response))
      ensure

      end
    end
    it("update asset assigned to agent with manage ci privilege") do
      begin
        build_asset_access_control_items
        stub_access_control
        login_as(@edit_restricted_agent)
        asset = create_config_item(:ci_type_id => Cmdb::CiType.services.id, :agent_id => @edit_restricted_agent.id)
        put(:update, construct_params(:id => asset.display_id, :name => Faker::Lorem.characters(number: 30)))
        asset.reload
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_show_pattern(asset, ["type_fields"])
        expect(actual_response).to(eq(expected_response))
      ensure

      end
    end
    it("update asset in group without manage ci privilege") do
      begin
        build_asset_access_control_items
        stub_access_control
        login_as(@edit_spec_group_agent)
        asset = create_config_item(:ci_type_id => Cmdb::CiType.services.id, :group_id => @unprivileged_group.id)
        put(:update, construct_params(:id => asset.display_id, :name => Faker::Lorem.characters(number: 30)))
        assert_response(403)
      ensure
      end
    end
    it("update asset not assigned to agent with manage ci privilege") do
      begin
        build_asset_access_control_items
        stub_access_control
        login_as(@edit_restricted_agent)
        asset = create_config_item(:ci_type_id => Cmdb::CiType.services.id, :user_id => @edit_restricted_agent.id)
        put(:update, construct_params(:id => asset.display_id, :name => Faker::Lorem.characters(number: 30)))
        assert_response(403)
      ensure
      end
    end
    it("restore destroy delete forever for agent with delete ci specified group privilege") do
      begin
        build_asset_access_control_items
        stub_access_control
        login_as(@delete_spec_group_agent)
        [["delete", :destroy], ["put", :restore], ["put", :delete_forever]].each do |http_method|
          asset = create_config_item(:group_id => @privileged_group.id)
          send(http_method[0], http_method[1], controller_params(:id => asset.display_id))
          assert_response(204)
        end
      ensure
      end
    end
    it("restore destroy delete forever for agent with delete ci specified and member group privilege") do
      begin
        build_asset_access_control_items
        stub_access_control
        login_as(@delete_spec_member_agent)
        [["delete", :destroy], ["put", :restore], ["put", :delete_forever]].each do |http_method|
          asset = create_config_item(:group_id => @member_group.id)
          send(http_method[0], http_method[1], controller_params(:id => asset.display_id))
          assert_response(204)
        end
      ensure

      end
    end
    it("restore destroy delete forever for agent with delete ci restricted privilege") do
      begin
        build_asset_access_control_items
        stub_access_control
        login_as(@delete_restricted_agent)
        [["delete", :destroy], ["put", :restore], ["put", :delete_forever]].each do |http_method|
          asset = create_config_item(:agent_id => @delete_restricted_agent.id)
          send(http_method[0], http_method[1], controller_params(:id => asset.display_id))
          assert_response(204)
        end
      ensure

      end
    end
    it("restore destroy delete forever for agent without delete ci specified group privilege") do
      begin
        (build_asset_access_control_items
        stub_access_control
        login_as(@delete_spec_group_agent)
        [["delete", :destroy], ["put", :restore], ["put", :delete_forever]].each do |http_method|
          asset = create_config_item(:group_id => @unprivileged_group.id)
          send(http_method[0], http_method[1], controller_params(:id => asset.display_id))
          assert_response(403)
        end)
      ensure

      end
    end
    it("restore destroy delete forever for agent without delete ci specified and member group privilege") do
      begin
        (build_asset_access_control_items
        stub_access_control
        login_as(@delete_spec_member_agent)
        group = create_group(@account)
        [["delete", :destroy], ["put", :restore], ["put", :delete_forever]].each do |http_method|
          asset = create_config_item(:group_id => group.id)
          send(http_method[0], http_method[1], controller_params(:id => asset.display_id))
          assert_response(403)
        end)
      ensure

      end
    end
    it("restore destroy delete forever for agent without delete ci restricted privilege") do
      begin
        (build_asset_access_control_items
        stub_access_control
        login_as(@delete_restricted_agent)
        [["delete", :destroy], ["put", :restore], ["put", :delete_forever]].each do |http_method|
          asset = create_config_item(:user_id => @delete_restricted_agent.id)
          send(http_method[0], http_method[1], controller_params(:id => asset.display_id))
          assert_response(403)
        end)
      ensure

      end
    end
    it("issues for an asset associated with unresolved tpcr") do
      begin
        (stub_private_api
        asset = create_config_item
        requests = []
        2.times do
          ticket = create_ticket
          ticket.cmdb_requests.create(:item_id => asset.id)
          (requests << ticket)
        end
        3.times do
          problem = create_problem
          problem.cmdb_requests.create(:item_id => asset.id)
          (requests << problem)
        end
        1.times do
          change = create_change
          change.cmdb_requests.create(:item_id => asset.id)
          (requests << change)
        end
        5.times do
          release = create_release
          release.cmdb_requests.create(:item_id => asset.id)
          (requests << release)
        end
        get(:issues, controller_params(:id => asset.display_id))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_issues_pattern(asset)
        expect(actual_response).to(eq(expected_response)))
      ensure
      end
    end
    it("issues for an asset which has incidents updated within 30 days") do
      begin
        (stub_private_api
        asset = create_config_item
        tickets = []
        2.times do
          ticket = create_ticket
          ticket.cmdb_requests.create(:item_id => asset.id)
          (tickets << ticket)
        end
        get(:issues, controller_params(:id => asset.display_id))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_issues_pattern(asset)
        expect(actual_response).to(eq(expected_response)))
      ensure
      end
    end
    it("issues for an asset which has few incidents updated within 30 days and in closed status") do
      begin
        (stub_private_api
        asset = create_config_item
        tickets = []
        3.times do
          ticket = create_ticket
          ticket.cmdb_requests.create(:item_id => asset.id)
          (tickets << ticket)
        end
        2.times do
          ticket = create_ticket(:status => (::Ticket::TicketField::TicketStatus::CLOSED))
          ticket.cmdb_requests.create(:item_id => asset.id)
          (tickets << ticket)
        end
        get(:issues, controller_params(:id => asset.display_id))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_issues_pattern(asset)
        expect(actual_response).to(eq(expected_response)))
      ensure
      end
    end
    it("issues for an asset associated with problems in closed state") do
      begin
        Config.where(config_type: Config::TYPES[:closure_rules_problem]).destroy_all
        stub_private_api
        asset = create_config_item
        problems = []
        3.times do
          problem = create_problem(:status => (Itil::ProblemConstants::CLOSED))
          problem.cmdb_requests.create(:item_id => asset.id)
          (problems << problem)
        end
        get(:issues, controller_params(:id => asset.display_id))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_issues_pattern(asset)
        expect(actual_response).to(eq(expected_response))
      ensure
        asset.destroy
        problems.each { |pb| pb.destroy }
      end
    end
    it("issues for an asset with incident and releases in open state") do
      begin
        (stub_private_api
        asset = create_config_item
        tickets, releases = [], []
        2.times do
          ticket = create_ticket(ticket_params_hash)
          ticket.cmdb_requests.create(:item_id => asset.id)
          (tickets << ticket)
        end
        2.times do
          release = create_release(release_params)
          release.cmdb_requests.create(:item_id => asset.id)
          (releases << release)
        end
        get(:issues, controller_params(:id => asset.display_id))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_issues_pattern(asset)
        expect(actual_response).to(eq(expected_response)))
      ensure
        (asset.destroy
        tickets.each { |inc| inc.destroy }
        releases.each { |rl| rl.destroy })
      end
    end
    it("issues for an asset with incidents and releases in open state and created before 30 days") do
      begin
        (stub_private_api
        asset = create_config_item
        requests = []
        2.times do
          ticket = create_ticket(ticket_params_hash)
          ticket.cmdb_requests.create(:item_id => asset.id)
          ticket.update_column(:updated_at, (Time.now - 31.days).utc)
          (requests << ticket)
        end
        5.times do
          release = create_release(release_params)
          release.cmdb_requests.create(:item_id => asset.id)
          release.update_column(:updated_at, (Time.now - 31.days).utc)
          (requests << release)
        end
        get(:issues, controller_params(:id => asset.display_id))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_issues_pattern(asset)
        expect(actual_response).to(eq(expected_response)))
      ensure
        (asset.destroy
        requests.each { |req| req.destroy })
      end
    end
    it("search with string in ci type id") do
      stub_private_api
      get(:search, controller_params(:ci_type_id => Faker::Lorem.characters(number: 5)))
      assert_response(400)
      match_json([bad_request_error_pattern(:ci_type_id, "It should be of type Positive Integer", :code => :datatype_mismatch)])
    end
    it("search with invalid ci type id") do
      stub_private_api
      get(:search, controller_params(:ci_type_id => (@account.ci_types.maximum(:id) + 1)))
      assert_response(404)
    end
    it("search with string in qf") do
      stub_private_api
      get(:search, controller_params(:qf => Faker::Lorem.characters(number: 5)))
      assert_response(400)
      match_json([bad_request_error_pattern(:qf, "It should be one of these values: '0,1,2,3,4,5'", :code => :datatype_mismatch)])
    end
    it("search with invalid column value in qf") do
      stub_private_api
      get(:search, controller_params(:qf => -1))
      assert_response(400)
      match_json([bad_request_error_pattern(:qf, "It should be one of these values: '0,1,2,3,4,5'", :code => :datatype_mismatch)])
    end
    it("search with string in usage type") do
      stub_private_api
      get(:search, controller_params(:usage_type => Faker::Lorem.characters(number: 5)))
      assert_response(400)
      match_json([bad_request_error_pattern(:usage_type, "It should be one of these values: '1,2'", :code => :datatype_mismatch)])
    end
    it("search with invalid usage type") do
      stub_private_api
      get(:search, controller_params(:usage_type => -1))
      assert_response(400)
      match_json([bad_request_error_pattern(:usage_type, "It should be one of these values: '1,2'", :code => :datatype_mismatch)])
    end
    it("search with invalid string in sort order") do
      stub_private_api
      get(:search, controller_params(:sort_order => Faker::Lorem.characters(number: 5)))
      assert_response(400)
      match_json([bad_request_error_pattern(:sort_order, "It should be one of these values: 'asc,desc,ASC,DESC'", code: :datatype_mismatch)])
    end
    it("search with integer in trashed") do
      stub_private_api
      get(:search, controller_params(:trashed => Faker::Lorem.characters(number: 5)))
      assert_response(400)
      match_json([bad_request_error_pattern(:trashed, "It should be of type Boolean", :code => :datatype_mismatch)])
    end
    it("search for all assets") do
      begin
        (stub_private_api
        assets = []
        user = add_new_user(@account)
        service_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services])
        3.times do
          (assets << create_config_item(:name => ("#{Faker::Lorem.words(number: 1).join}"), :user_id => user.id, :ci_type_id => service_type.id))
        end
        hardware_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware])
        2.times do
          (assets << create_config_item(:name => ("#{Faker::Lorem.words(number: 1).join}"), :user_id => user.id, :ci_type_id => hardware_type.id))
        end
        get(:search, controller_params)
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_search_pattern(assets, assets.size)
        expect(actual_response).to(eq(expected_response)))
      ensure
        assets.each { |asset| asset.destroy }
      end
    end
    it("search for all assets with pagination params") do
      begin
        (stub_private_api
        assets = []
        user = add_new_user(@account)
        service_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services])
        3.times do
          (assets << create_config_item(:name => ("#{Faker::Lorem.words(number: 1).join}"), :user_id => user.id, :ci_type_id => service_type.id))
        end
        hardware_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware])
        2.times do
          (assets << create_config_item(:name => ("#{Faker::Lorem.words(number: 1).join}"), :user_id => user.id, :ci_type_id => hardware_type.id))
        end
        get(:search, controller_params(:per_page => 3, :page => 2))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_search_pattern(assets[(3..4)], assets.size)
        expect(actual_response).to(eq(expected_response)))
      ensure
        assets.each { |asset| asset.destroy }
      end
    end
    it("search for services assets") do
      begin
        (stub_private_api
        assets = []
        user = add_new_user(@account)
        service_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services])
        5.times do
          (assets << create_config_item(:name => ("#{Faker::Lorem.words(number: 1).join}"), :user_id => user.id, :ci_type_id => service_type.id))
        end
        get(:search, controller_params(:ci_type_id => service_type.id, :per_page => 2, :page => 1))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_search_pattern(assets[(0..1)], assets.size)
        expect(actual_response).to(eq(expected_response)))
      ensure
        assets.each { |asset| asset.destroy }
      end
    end
    it("search for permanent hardware assets") do
      begin
        (stub_private_api
        assets = []
        user = add_new_user(@account)
        hardware_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware])
        3.times do
          (assets << create_config_item(:name => ("#{Faker::Lorem.words(number: 1).join}"), :user_id => user.id, :ci_type_id => hardware_type.id))
        end
        2.times do
          (assets << create_config_item(:name => ("#{Faker::Lorem.words(number: 1).join}"), :user_id => user.id, :ci_type_id => hardware_type.id, :usage_type => Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.invert["loaner"]))
        end
        get(:search, controller_params(:ci_type_id => hardware_type.id, :usage_type => Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.invert["permanent"], :per_page => 5, :page => 1))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_search_pattern(assets[(0..2)], 3)
        expect(actual_response).to(eq(expected_response)))
      ensure
        assets.each { |asset| asset.destroy }
      end
    end
    it("search for loaner hardware assets") do
      begin
        (stub_private_api
        assets = []
        user = add_new_user(@account)
        hardware_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware])
        2.times do
          (assets << create_config_item(:name => ("#{Faker::Lorem.words(number: 1).join}"), :user_id => user.id, :ci_type_id => hardware_type.id))
        end
        3.times do
          (assets << create_config_item(:name => ("#{Faker::Lorem.words(number: 1).join}"), :user_id => user.id, :ci_type_id => hardware_type.id, :usage_type => Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.invert["loaner"]))
        end
        get(:search, controller_params(:ci_type_id => hardware_type.id, :usage_type => Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.invert["loaner"], :per_page => 5, :page => 1))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_search_pattern(assets[(2..4)], 3)
        expect(actual_response).to(eq(expected_response)))
      ensure
        assets.each { |asset| asset.destroy }
      end
    end
    it("search for trashed assets") do
      begin
        (stub_private_api
        assets = []
        user = add_new_user(@account)
        hardware_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware])
        2.times do
          (assets << create_config_item(:name => ("#{Faker::Lorem.words(number: 1).join}"), :user_id => user.id, :ci_type_id => hardware_type.id, :deleted => true))
        end
        3.times do
          (assets << create_config_item(:name => ("#{Faker::Lorem.words(number: 1).join}"), :user_id => user.id, :ci_type_id => hardware_type.id))
        end
        get(:search, controller_params(:ci_type_id => hardware_type.id, :trashed => true))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_search_pattern(assets[(0..1)], 2)
        expect(actual_response).to(eq(expected_response)))
      ensure
        assets.each { |asset| asset.destroy }
      end
    end
    it("search by excluding some assets") do
      begin
        (stub_private_api
        assets = []
        user = add_new_user(@account)
        hardware_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware])
        2.times do
          (assets << create_config_item(:name => ("#{Faker::Lorem.words(number: 1).join}"), :user_id => user.id, :ci_type_id => hardware_type.id))
        end
        get(:search, controller_params(:ci_type_id => hardware_type.id, :ids_to_exclude => ([assets[0].display_id])))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_search_pattern([assets[1]], 1)
        expect(actual_response).to(eq(expected_response)))
      ensure
        assets.each { |asset| asset.destroy }
      end
    end
    it("search without view ci privilege") do
      begin
        (allow_any_instance_of(User).to receive(:privilege?).with(:view_ci, nil, :options => ({ :workspace_id => nil, :account_level_access => false })).and_return(false)
        expect_any_instance_of(User).to receive(:privilege?).with(:view_ci, nil, :options => ({ :workspace_id => nil, :account_level_access => false })).at_most(:once)
        post(:search, controller_params)
        assert_response(403)
        match_json(request_error_pattern(:access_denied)))
      ensure

      end
    end
    it("default health status for services ci") do
      begin
        (@account.features.service_awareness.create
        asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = @account.ci_types.services.id
        post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id))
        assert_response(201)
        asset = Cmdb::ConfigItem.find_by(:name => asset_name)
        expect(asset).to_not(be_nil)
        expect(Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:operational]).to(eq(asset.health)))
      ensure
        @account.features.service_awareness.destroy
      end
    end
    it("for default health during ci type update") do
      begin
        (@account.features.service_awareness.create
        asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = @account.ci_types.hardware.id
        asset = create_config_item(:name => asset_name, :ci_type_id => asset_type_id)
        post(:update, construct_params(:id => asset.display_id, :ci_type_id => @account.ci_types.services.id))
        assert_response(200)
        asset = Cmdb::ConfigItem.find_by(:name => asset_name)
        expect(Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:operational]).to(eq(asset.health)))
      ensure
        @account.features.service_awareness.destroy
      end
    end
    it("health status after properties update") do
      begin
        (@account.features.service_awareness.create
        asset_type_id = @account.ci_types.services.id
        asset = create_config_item(:ci_type_id => asset_type_id)
        put(:update, construct_params(:id => asset.display_id, :name => ("#{Faker::Lorem.words(number: 1).join}")))
        assert_response(200)
        asset = Cmdb::ConfigItem.find_by(:id => asset)
        expect(Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:operational]).to(eq(asset.health)))
      ensure
        @account.features.service_awareness.destroy
      end
    end
    it("health field with feature") do
      begin
        (@account.features.service_awareness.create
        asset = create_config_item(:ci_type_id => @account.ci_types.services.id)
        get(:show, controller_params(:id => asset.display_id))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_show_pattern(asset)
        expect(Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:operational]).to(eq(asset.health))
        expect(actual_response).to(eq(expected_response)))
      ensure
        @account.features.service_awareness.destroy
      end
    end
    it("create with health input without sa feature") do
      @account.features.service_awareness.destroy
      asset_name = Faker::Lorem.words(number: 1).join
      post(:create, construct_params(:name => asset_name, :asset_type_id => @account.ci_types.services.id, :type_fields => ({ "health_#{@account.ci_types.services.id}" => "Needs Attention" })))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention]).to(eq(asset.health))
    end
    it("create with health input with sa enabled") do
      begin
        (@account.features.service_awareness.create
        asset_name = Faker::Lorem.words(number: 1).join
        post(:create, construct_params(:name => asset_name, :asset_type_id => @account.ci_types.services.id, :type_fields => ({ "health_#{@account.ci_types.services.id}" => "Needs Attention" })))
        assert_response(201)
        asset = Cmdb::ConfigItem.find_by(:name => asset_name)
        expect(Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention]).to(eq(asset.health)))
      ensure
        @account.features.service_awareness.destroy
      end
    end
    it("health update with sa feature and shm post ga enabled") do
      begin
        (@account.features.service_awareness.create
        asset_type_id = @account.ci_types.services.id
        asset = create_config_item(:ci_type_id => asset_type_id)
        put(:update, construct_params(:id => asset.display_id, :type_fields => ({ "health_#{asset_type_id}" => "Needs Attention" })))
        assert_response(200)
        asset = Cmdb::ConfigItem.find_by(:id => asset)
        expect(Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention]).to(eq(asset.health)))
      ensure
        @account.features.service_awareness.destroy
      end
    end
    it("states") do
      begin
        (stub_private_api
        get(:states, controller_params)
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_states_pattern
        expect(actual_response).to(eq(expected_response)))
      ensure
        stub_public_api
      end
    end
    it("states without view ci privilege") do
      begin
        (stub_private_api
        allow_any_instance_of(User).to receive(:privilege?).with(:view_ci, nil, :options => ({ :workspace_id => nil, :account_level_access => false })).and_return(false)
        expect_any_instance_of(User).to receive(:privilege?).with(:view_ci, nil, :options => ({ :workspace_id => nil, :account_level_access => false })).at_most(:once)
        get(:states, controller_params)
        assert_response(403)
        match_json(request_error_pattern(:access_denied)))
      ensure

        stub_public_api
      end
    end
    it("show activities") do
      begin
        (stub_private_api
        create_asset_with_activities
        allow_any_instance_of(Cmdb::AssetActivities).to(receive(:load_activities).and_return(@hypertrail_response))
        get(:activities, controller_params(:id => @asset.display_id))
        assert_response(200)
        match_json(:activities => (@hypertrail_response)))
      ensure

      end
    end

    context('asset_activity_filter flag is enabled') do

      before(:each) do
        allow_any_instance_of(Account).to receive(:asset_activity_filter?).and_return(true)
      end

      it('show filtered activities with anytime date range') do
        stub_private_api
        create_asset_with_activities
        allow_any_instance_of(Cmdb::AssetActivities).to(receive(:load_activities).and_return(@hypertrail_response))
        filter = [{"condition":'date_range', "operator":'is_greater_than', "value":'any_time'}]
        get(:activities, controller_params(id: @asset.display_id, filter: filter.to_json))
        assert_response(200)
        match_json(activities: (@hypertrail_response))
      end

      it('show filtered activities with today date range') do
        stub_private_api
        create_asset_with_activities
        allow_any_instance_of(Cmdb::AssetActivities).to(receive(:load_activities).and_return(@hypertrail_response))
        filter = [{"condition":'date_range', "operator":'is_greater_than', "value":'today'}]
        get(:activities, controller_params(id: @asset.display_id, filter: filter.to_json))
        assert_response(200)
        match_json(activities: (@hypertrail_response))
      end

      it('should return all the activities in case of invalid filter') do
        stub_private_api
        create_asset_with_activities
        allow_any_instance_of(Cmdb::AssetActivities).to(receive(:load_activities).and_return(@hypertrail_response))
        filter = [{"condition":'date_ranges', "operator":'is_greater_than', "value":'today'}]
        get(:activities, controller_params(id: @asset.display_id, filter: filter.to_json))
        assert_response(200)
      end

      it('show filtered activities with yesterday date range') do
        stub_private_api
        create_asset_with_activities
        allow_any_instance_of(Cmdb::AssetActivities).to(receive(:load_activities).and_return(@hypertrail_response))
        filter = [{"condition":'date_range', "operator":'is_greater_than', "value":'yesterday'}]
        get(:activities, controller_params(id: @asset.display_id, filter: filter.to_json))
        assert_response(200)
        match_json(activities: (@hypertrail_response))
      end

      it('show filtered activities with week date range') do
        stub_private_api
        create_asset_with_activities
        allow_any_instance_of(Cmdb::AssetActivities).to(receive(:load_activities).and_return(@hypertrail_response))
        filter = [{"condition":'date_range', "operator":'is_greater_than', "value":'week'}]
        get(:activities, controller_params(id: @asset.display_id, filter: filter.to_json))
        assert_response(200)
        match_json(activities: (@hypertrail_response))
      end

      it('show filtered activities with one month date range') do
        stub_private_api
        create_asset_with_activities
        allow_any_instance_of(Cmdb::AssetActivities).to(receive(:load_activities).and_return(@hypertrail_response))
        filter = [{"condition":'date_range', "operator":'is_greater_than', "value":'month'}]
        get(:activities, controller_params(id: @asset.display_id, filter: filter.to_json))
        assert_response(200)
        match_json(activities: (@hypertrail_response))
      end

      it('show filtered activities with two_months date range') do
        stub_private_api
        create_asset_with_activities
        allow_any_instance_of(Cmdb::AssetActivities).to(receive(:load_activities).and_return(@hypertrail_response))
        filter = [{"condition":'date_range', "operator":'is_greater_than', "value":'two_months'}]
        get(:activities, controller_params(id: @asset.display_id, filter: filter.to_json))
        assert_response(200)
        match_json(activities: (@hypertrail_response))
      end

      it('show filtered activities with six_months date range') do
        stub_private_api
        create_asset_with_activities
        allow_any_instance_of(Cmdb::AssetActivities).to(receive(:load_activities).and_return(@hypertrail_response))
        filter = [{"condition":'date_range', "operator":'is_greater_than', "value":'six_months'}, {"condition":'discovery_sources', "operator":'exclude', "value":[{"id":'Itil::Probe', "value":'Discovery Probe'}]}]
        get(:activities, controller_params(id: @asset.display_id, filter: filter.to_json))
        assert_response(200)
        match_json(activities: (@hypertrail_response))
      end

      it('show filtered activities with custom date range') do
        stub_private_api
        create_asset_with_activities
        allow_any_instance_of(Cmdb::AssetActivities).to(receive(:load_activities).and_return(@hypertrail_response))
        filter = [{"condition":'date_range', "operator":'is_greater_than', "value":'02 Jan, 2024 - 16 Jan, 2024'}, {"condition":'event_actors', "operator":'exclude', "value":[{"id":97, "value":'Vinothini Radhakrishnan (Me)'}]}]
        get(:activities, controller_params(id: @asset.display_id, filter: filter.to_json))
        assert_response(200)
        match_json(activities: (@hypertrail_response))
      end

      it('show filtered activities with System user') do
        stub_private_api
        create_asset_with_activities
        allow_any_instance_of(Cmdb::AssetActivities).to(receive(:load_activities).and_return(@hypertrail_response))
        filter = [{"condition":'date_range', "operator":'is_greater_than', "value":'02 Jan, 2024 - 16 Jan, 2024'}, {"condition":'event_actors', "operator":'exclude', "value":[{"id":97, "value":'System'}]}]
        get(:activities, controller_params(id: @asset.display_id, filter: filter.to_json))
        assert_response(200)
        match_json(activities: (@hypertrail_response))
      end
    end

    it("show activities with start token") do
      begin
        (stub_private_api
        create_asset_with_activities
        @hypertrail_response.last.merge!(:start_token => "1710048115504742165")
        allow_any_instance_of(Cmdb::AssetActivities).to(receive(:load_activities).and_return(@hypertrail_response))
        get(:activities, controller_params(:id => @asset.display_id))
        assert_response(200)
        match_json({ :activities => (@hypertrail_response) }.merge!(:meta => ({ :start_token => "1710048115504742165" }))))
      ensure

      end
    end
    it("show activities with invalid id") do
      stub_private_api
      get(:activities, controller_params(:id => -1))
      assert_response(404)
    end
    it("show activities with no activities") do
      begin
        (stub_private_api
        asset = create_config_item(:ci_type_id => @account.ci_types.services.id)
        allow_any_instance_of(Cmdb::AssetActivities).to(receive(:load_activities).and_return(nil))
        get(:activities, controller_params(:id => asset.display_id))
        assert_response(200)
        match_json(:activities => ([])))
      ensure

      end
    end
    it(' should test move workspace - invalid workspace id') do
      allow_any_instance_of(Asset::AssetsController).to receive(:check_user_workspace?).and_return(true)
      allow_any_instance_of(Asset::AssetsController).to receive(:allowed_to_access?).and_return(true)
      asset_name = Faker::Lorem.words(number: 1).join
      asset_type_id = Cmdb::CiType.services.id
      post(:create, construct_params(name: asset_name, asset_type_id: asset_type_id))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(name: asset_name)
      params = { workspace_id: 34 }
      allow(Workspace::PermissibleQuery::Assets).to receive(:build).and_return("cmdb_config_items.workspace_id in (#{Workspace.primary_workspace_display_id})")
      put :move_workspace, construct_params({ type: 'ASSET', id: asset.display_id }.merge(params), params)
      assert_response(400)
    ensure
      asset.destroy
    end

    context 'mobile API v2' do
      before_all do
        @hardware = @account.ci_types.hardware
        @product = create_itil_product(ci_type_id: @hardware.id, status: 1)
        @vendor = create_itil_vendor(@product.id)
        @department = @account.departments.first
        @depreciation = create_finance_depreciation
        @location = @account.cmdb_locations.first
      end

      before(:each) do
        stub_private_api
      end

      context 'index' do
        it 'should allow association parameter for private api and send attributes as hash in response for default fields' do
          allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
          assets_array = []
          user = add_agent(@account, role_ids: [@account.roles.account_admin_role.id], active: 1)
          user.department_users.create(department_id: @department.id)
          agent_usr_arr = @account.technicians.sample(3).map(&:id)
          member_arr, observer_arr = agent_usr_arr.partition.with_index { |_, index| (index > 0) }
          group = create_group_with_agents(@account, agent_list: agent_usr_arr, observer_list: observer_arr, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
          3.times { (assets_array << create_config_item({ci_type_id: @hardware.id, location_id: @location.id, department_id: @department.id, user_id: user.id, group_id: group.id, agent_id: member_arr[0] })) }
          get(:index, controller_params(association: true))
          assert_response(200)
          actual_response = parse_response(response.body)
          expect(actual_response['assets'].length).to eq(assets_array.length)
          asset = actual_response['assets'].first
          actual_asset = @account.config_items.find(asset['id'])
          %w(location department asset_type agent user group).each do |key|
            expect(asset[key]).to be_a(Hash)
            if key == 'asset_type'
              id = actual_asset.ci_type.id
              name = actual_asset.ci_type.label
            else
              assoc = actual_asset.safe_send(key)
              id = assoc.id
              name = assoc.respond_to?(:name_with_suffix) ? assoc.name_with_suffix : assoc.name
            end
            expect(asset[key]['id']).to eq(id)
            expect(asset[key]['name']).to eq(name)
          end
        end

        it 'should allow association parameter for private api and send attributes as hash in response for type fields' do
          assets_array = []
          3.times { (assets_array << create_config_item(ci_type_id: @hardware.id, depreciation_id: @depreciation.id, level_field_attributes: ({ "product_#{@hardware.id}": @product.id, "vendor_#{@hardware.id}": @vendor.id}))) }
          get(:index, controller_params(association: true, include: 'type_fields'))
          assert_response(200)
          actual_response = parse_response(response.body)
          expect(actual_response['assets'].length).to eq(assets_array.length)
          asset = actual_response['assets'].first['type_fields']
          actual_asset = @account.config_items.find(actual_response['assets'].first['id'])
          %w(product vendor depreciation).each do |key|
            key_name = %w(product vendor).include?(key) ? "#{key}_#{@hardware.id}" : key
            id = (key == 'depreciation') ? actual_asset.depreciation.id : actual_asset.safe_send("#{key}_id")
            name = (key == 'depreciation') ? actual_asset.depreciation.name : actual_asset.safe_send("#{key}_name")
            expect(asset[key_name]).to be_a(Hash)
            expect(asset[key_name]['id']).to eq(id)
            expect(asset[key_name]['name']).to eq(name)
          end
        end

        it 'should allow association parameter for private api and send attributes as hash in response for default fields along with type fields' do
          allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
          assets_array = []
          3.times { (assets_array << create_config_item({ci_type_id: @hardware.id, department_id: @department.id, level_field_attributes: ({ "product_#{@hardware.id}": @product.id}) })) }
          get(:index, controller_params(association: true, include: 'type_fields'))
          assert_response(200)
          actual_response = parse_response(response.body)
          expect(actual_response['assets'].length).to eq(assets_array.length)
          asset = actual_response['assets'].first
          expect(asset['department']['id']).to eq(@department.id)
          expect(asset['type_fields']["product_#{@hardware.id}"]['id']).to eq(@product.id)
        end

        it 'should allow association parameter for private api and send attributes as hash in response for impact,usage_type,source and workspace field names' do
          allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
          assets_array = []
          3.times { (assets_array << create_config_item({ci_type_id: @hardware.id, impact: 1, usage_type: 1, source: 'User', department_id: @department.id, level_field_attributes: ({ "product_#{@hardware.id}": @product.id}) })) }
          get(:index, controller_params(association: true, include: 'type_fields'))
          assert_response(200)
          actual_response = parse_response(response.body)
          expect(actual_response['assets'].length).to eq(assets_array.length)
          asset = actual_response['assets'].first
          expect(asset['impact']).to eq('low')
          expect(asset['usage_type']).to eq('permanent')
          expect(asset['sources']).to eq(['User'])
          actual_asset = @account.config_items.find(asset['id'])
          expect(asset['workspace']).to be_a(Hash)
          display_id = actual_asset.workspace.display_id
          name = actual_asset.workspace_name
          expect(asset['workspace']['id']).to eq(display_id)
          expect(asset['workspace']['name']).to eq(name)
        end

        it 'should not allow association parameter for public api' do
          stub_public_api
          get(:index, controller_params(association: true))
          assert_response(400)
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors'].first).to eq({'field' => 'association', 'message' => 'Unexpected/invalid field in request', 'code' => 'invalid_field'})
        end

        it 'should list all assets' do
          allow_any_instance_of(Cmdb::ConfigItem).to receive(:product_name).and_raise(StandardError)
          create_config_item({ci_type_id: @hardware.id})
          create_config_item({ci_type_id: Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:compute_aws_node]).id})
          create_config_item({ci_type_id: Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:vmware_vcenter_vm]).id})
          get(:index, controller_params(association: true, include: 'type_fields'))
          assert_response(200)
          actual_response = parse_response(response.body)
          expect(actual_response['assets'].length).to eq(3)
        end
      end

      context 'show' do
        it 'should allow association parameter for private api and send attributes as hash in response for default fields' do
          allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
          user = add_agent(@account, role_ids: [@account.roles.account_admin_role.id], active: 1)
          user.department_users.create(department_id: @department.id)
          agent_usr_arr = @account.technicians.where.not(id: @user.id).sample(3).map(&:id)
          member_arr, observer_arr = agent_usr_arr.partition.with_index { |_, index| (index > 0) }
          group = create_group_with_agents(@account, agent_list: agent_usr_arr, observer_list: observer_arr, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
          asset = create_config_item({ci_type_id: @account.ci_types.hardware.id, location_id: @location.id, department_id: @department.id, user_id: user.id, group_id: group.id, agent_id: member_arr[0] })
          get(:show, controller_params(id: asset.display_id, association: true))
          assert_response(200)
          asset_response = parse_response(response.body)['asset']
          %w(location department asset_type agent user group).each do |key|
            id = (key == 'asset_type') ? asset.ci_type.id : asset.safe_send(key).id
            name = (key == 'asset_type') ? asset.ci_type.label : asset.safe_send(key).name
            expect(asset_response[key]).to be_a(Hash)
            expect(asset_response[key]['id']).to eq(id)
            expect(asset_response[key]['name']).to eq(name)
          end
        end

        it 'should allow association parameter for private api and send attributes as hash in response for type fields' do
          asset = create_config_item(ci_type_id: @hardware.id, depreciation_id: @depreciation.id, level_field_attributes: ({ "product_#{@hardware.id}": @product.id, "vendor_#{@hardware.id}": @vendor.id}))
          get(:show, controller_params(id: asset.display_id, association: true, include: 'type_fields'))
          assert_response(200)
          asset_response = parse_response(response.body)['asset']['type_fields']
          %w(product vendor depreciation).each do |key|
            key_name = %w(product vendor).include?(key) ? "#{key}_#{@hardware.id}" : key
            id = (key == 'depreciation') ? asset.depreciation.id : asset.safe_send("#{key}_id")
            name = (key == 'depreciation') ? asset.depreciation.name : asset.safe_send("#{key}_name")
            expect(asset_response[key_name]).to be_a(Hash)
            expect(asset_response[key_name]['id']).to eq(id)
            expect(asset_response[key_name]['name']).to eq(name)
          end
        end

        it 'should allow association parameter for private api and send attributes as hash in response for impact,usage_type,source and workspace field names' do
          allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
          assets_array = []
          3.times { (assets_array << create_config_item({ci_type_id: @hardware.id, impact: 1, usage_type: 1, source: 'User', department_id: @department.id, level_field_attributes: ({ "product_#{@hardware.id}": @product.id}) })) }
          get(:index, controller_params(association: true, include: 'type_fields'))
          assert_response(200)
          actual_response = parse_response(response.body)
          expect(actual_response['assets'].length).to eq(assets_array.length)
          asset = actual_response['assets'].first
          expect(asset['impact']).to eq('low')
          expect(asset['usage_type']).to eq('permanent')
          expect(asset['sources']).to eq(['User'])
          actual_asset = @account.config_items.find(asset['id'])
          expect(asset['workspace']).to be_a(Hash)
          display_id = actual_asset.workspace.display_id
          name = actual_asset.workspace_name
          expect(asset['workspace']['id']).to eq(display_id)
          expect(asset['workspace']['name']).to eq(name)
        end

        it 'should not allow association parameter for public api' do
          stub_public_api
          asset = create_config_item
          get(:show, controller_params(id: asset.display_id, association: true))
          assert_response(400)
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors'].first).to eq({'field' => 'association', 'message' => 'Unexpected/invalid field in request', 'code' => 'invalid_field'})
        end
      end

      context 'hierarchy' do
        before_all do
          @hardware_type = @account.ci_types.hardware
          @computer_type = @account.ci_types.computer
          @laptop_type = @account.ci_types.laptop
        end

        before(:each) do
          stub_private_api
        end

        it 'returns 400 with invalid asset_type_id' do
          get :hierarchy, controller_params(asset_type_id: 99999)
          assert_response(400)
          match_json([bad_request_error_pattern('asset_type_id', :invalid_ci_type, ci_type: 99999)])
        end

        it 'returns 400 with disabled asset_type_id' do
          @hardware_type.update(disabled: true)
          get :hierarchy, controller_params(asset_type_id: @hardware_type.id)
          assert_response(400)
          match_json([bad_request_error_pattern('asset_type_id', :invalid_ci_type, ci_type: @hardware_type.id)])
        ensure
          @hardware_type.update(disabled: false)
        end

        it 'returns 400 when invalid query parameters are provided' do
          get :hierarchy, controller_params(
            invalid_param: 'test_value'
          )
          assert_response(400)
          expect(parsed_response['description']).to eq('Validation failed')
        end

        it 'should accepts only permitted query parameters' do
          root_asset = create_config_item({ci_type_id: @hardware_type.id})
          get :hierarchy, controller_params(
            asset_type_id: @hardware_type.id,
            page: 1,
            per_page: 30,
            order_by: 'name',
            order_type: 'asc'
          )
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          actual_response = parse_response(response.body)
          asset_ids = actual_response['assets'].map { |a| a['id'] }
          expect(asset_ids).to include(root_asset.id)
        end

        it 'returns 400 when missing required asset_type_id parameter' do
          get :hierarchy, controller_params({})
          assert_response(400)
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors'].first['field']).to eq('asset_type_id')
        end

        it 'returns current ci type asset when CI type has no child assets' do
          root_asset = create_config_item({ci_type_id: @hardware_type.id})
          get :hierarchy, controller_params(asset_type_id: @hardware_type.id)
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          actual_response = parse_response(response.body)
          asset_ids = actual_response['assets'].map { |a| a['id'] }
          expect(asset_ids).to include(root_asset.id)
        end

        it 'index for listing active assets' do
          root_asset = create_config_item({ci_type_id: @hardware_type.id})
          child_asset = create_config_item({ci_type_id: @computer_type.id})
          child_asset2 = create_config_item({ci_type_id: @laptop_type.id})
          get :hierarchy, controller_params(asset_type_id: @hardware_type.id)
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          actual_response = parse_response(response.body)
          asset_ids = actual_response['assets'].map { |a| a['id'] }
          expect(asset_ids).to include(root_asset.id, child_asset.id, child_asset2.id)
        end

        it 'adds pagination link header when there are more pages available' do
          per_page = 3
          (per_page + 1).times do |i|
            create_config_item(ci_type_id: @computer_type.id, name: "Child Asset #{i}")
          end
          get :hierarchy, controller_params(asset_type_id: @hardware_type.id, per_page: per_page)
          expect(response.headers).to include('Link')
          expect(response.headers['Link']).to include('page=2')
          actual_response = parse_response(response.body)
          expect(actual_response['assets'].length).to eq(per_page)
        end

        it 'does not add pagination link header when all items fit on one page' do
          3.times do |i|
            create_config_item(ci_type_id: @computer_type.id, name: "Child Asset #{i}")
          end
          get :hierarchy, controller_params(asset_type_id: @hardware_type.id, per_page: 10)
          expect(response.headers).not_to include('Link')
          actual_response = parse_response(response.body)
          expect(actual_response['assets'].length).to eq(3)
        end

        it 'should show all ids and values when association is used in query param' do
          allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
          3.times do |i|
            create_config_item(ci_type_id: @hardware_type.id, name: "Child Asset #{i}", impact: 1, source: 'User', department_id: @account.departments.first.id, location_id: @account.cmdb_locations.first.id, group_id: @account.groups.first.id)
          end
          get :hierarchy, controller_params(asset_type_id: @hardware_type.id, per_page: 10, association: true)
          expect(response.headers).not_to include('Link')
          actual_response = parse_response(response.body)
          expect(actual_response['assets'].length).to eq(3)
          asset = actual_response['assets'].first
          expect(asset['impact']).to eq('low')
          expect(asset['sources']).to eq(['User'])
          actual_asset = @account.config_items.find(asset['id'])
          expect(asset['workspace']).to be_a(Hash)
          display_id = actual_asset.workspace.display_id
          name = actual_asset.workspace_name
          expect(asset['workspace']['id']).to eq(display_id)
          expect(asset['workspace']['name']).to eq(name)
          expect(asset['location']).to be_a(Hash)
          expect(asset['location']['id']).to eq(@account.cmdb_locations.first.id)
          expect(asset['location']['name']).to eq(@account.cmdb_locations.first.name)
          expect(asset['department']).to be_a(Hash)
          expect(asset['department']['id']).to eq(@account.departments.first.id)
          expect(asset['department']['name']).to eq(@account.departments.first.name)
          expect(asset['group']).to be_a(Hash)
          expect(asset['group']['id']).to eq(@account.groups.first.id)
          expect(asset['group']['name']).to eq(@account.groups.first.name)
        end
      end
    end

    context 'sort with filter and search through private route' do
      before_all do
        @hardware_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware])
        @service_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services])
      end

      before(:each) do
        stub_private_api
      end

      Asset::AssetConstants::ORDER_BY.each do |order_by_field|
        it "should order by #{order_by_field} in asc order with filter for private API" do
          assets = []
          execute_in_utc_zone do
            (0..2).each do |i|
              assets << create_config_item(name: "Test_Asset_#{i}", ci_type_id: @service_type.id)
            end
            (3..5).each do |i|
              assets << create_config_item(name: "Test_Asset_#{i}", ci_type_id: @hardware_type.id)
            end
          end
          allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_asset_search_response(assets[(3..5)], 3)))
          params_hash = { filter: ("\"asset_type_id:#{@hardware_type.id}\""), order_by: ("#{order_by_field}"), order_type: 'asc' }
          get(:index, controller_params(params_hash))
          assert_response(200)
          actual_response = parse_response(response.body)
          expected_response = asset_index_pattern(assets[(3..5)])
          expect(actual_response).to(eq(expected_response))
        end
      end

      Asset::AssetConstants::ORDER_BY.each do |order_by_field|
        it "should order by #{order_by_field} in desc order with filter for private API" do
          assets = []
          execute_in_utc_zone do
            (0..2).each do |i|
              assets << create_config_item(name: "Test_Asset_#{i}", ci_type_id: @service_type.id)
            end
            (3..5).each do |i|
              assets << create_config_item(name: "Test_Asset_#{i}", ci_type_id: @hardware_type.id)
            end
          end
          allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_asset_search_response(assets[(3..5)].reverse, 3)))
          params_hash = { filter: ("\"asset_type_id:#{@hardware_type.id}\""), order_by: ("#{order_by_field}"), order_type: 'desc' }
          get(:index, controller_params(params_hash))
          assert_response(200)
          actual_response = parse_response(response.body)
          expected_response = asset_index_pattern(assets[(3..5)].reverse)
          expect(actual_response).to(eq(expected_response))
        end
      end

      Asset::AssetConstants::ORDER_BY.each do |order_by_field|
        it "should order by #{order_by_field} with filter and search for private API" do
          assets = []
          execute_in_utc_zone do
            (0..2).each do |i|
              assets << create_config_item(name: "Test_Asset_#{i}", ci_type_id: @service_type.id)
            end
            (3..5).each do |i|
              assets << create_config_item(name: "Test_Asset_#{i}", ci_type_id: @hardware_type.id)
            end
          end
          allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_asset_search_response(assets[(3..5)].reverse, 3)))
          params_hash = { search: "\"name:'Test_Asset'\"", filter: ("\"asset_type_id:#{@hardware_type.id}\""), order_by: ("#{order_by_field}"), order_type: 'desc' }
          get(:index, controller_params(params_hash))
          assert_response(200)
          actual_response = parse_response(response.body)
          expected_response = asset_index_pattern(assets[(3..5)].reverse)
          expect(actual_response).to(eq(expected_response))
        end
      end

      Asset::AssetConstants::ORDER_BY.each do |order_by_field|
        it "should not allow order by #{order_by_field} with filter for Public API" do
          stub_public_api
          params_hash = { filter: ("\"asset_type_id:#{@hardware_type.id}\""), order_by: ("#{order_by_field}"), order_type: 'asc' }
          get(:index, controller_params(params_hash))
          assert_response(400)
          match_json([bad_request_error_pattern('order_by', :invalid_field), bad_request_error_pattern('order_type', :invalid_field)])
        end
      end

      it 'should allow per page less than than 100' do
        get(:index, controller_params(filter: ("\"asset_type_id:#{@hardware_type.id}\""), per_page: 10))
        assert_response(200)
      end

      it 'should throw validation error when per page greater than 100' do
        get(:index, controller_params(filter: ("\"asset_type_id:#{@hardware_type.id}\""), per_page: 102))
        assert_response(400)
        match_json([bad_request_error_pattern('per_page', :per_page_invalid, max_value: 100, code: :invalid_value)])
      end
    end

    context 'created_at' do
      it 'throw error when created_at passed' do
        asset_name = Faker::Lorem.words(number: 1).join
        args = construct_params(name: asset_name, asset_type_id: @account.ci_types.services.id, created_at: Time.zone.now.to_datetime)
        post(:create, **args)
        assert_response(400)
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern(:created_at, :invalid_field, {code: 'invalid_field'}).stringify_keys!])
        asset = Cmdb::ConfigItem.find_by(name: asset_name)
        expect(asset).to be_nil
      end
      it 'create config item with created_at' do
        request.headers[::ApplicationConcern::MIGRATION_HEADER] = PARTNER_MIGRATION_CONFIG[:hdm_token]
        asset_name = Faker::Lorem.words(number: 1).join
        created_at = 1.month.ago.to_datetime
        args = construct_params(name: asset_name, asset_type_id: @account.ci_types.services.id, created_at: created_at)
        post(:create, **args)
        assert_response(201)
        asset = Cmdb::ConfigItem.find_by(name: asset_name)
        expect(asset).to be_present
        expect(asset.created_at.to_datetime.to_i).to(eq(created_at.to_i))
      end
    end

    def stub_access_control(advanced = true)
      if advanced
        allow_any_instance_of(Account).to receive(:advanced_access_control_enabled?).and_return(true)
      end
    end

    def unstub_access_control
      allow_any_instance_of(Account).to receive(:advanced_access_control_enabled?).and_return(false)
    end
    after do
      Cmdb::ConfigItem.all.each { |asset| asset.destroy }
      Itil::Product.all.each { |product| product.destroy }
      Cmdb::NestedField.destroy_all
      Cmdb::Request.destroy_all
    end
  end
end
