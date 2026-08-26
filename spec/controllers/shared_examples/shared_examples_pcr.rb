# frozen_string_literal: true
RSpec.shared_examples 'index' do |module_name:|
  context 'PCR common tests for index' do

    describe 'with specified group permission' do
      before do
        @account.reload
        log_in(send("edit_#{module_name}_agent"))
      end

      it "should list only #{module_name}s from groups with view privilege" do
         get :index, format: 'json'
         response.should be_successful
         actual_items = JSON.parse(response.body).map { |item| item['id'] }
         expected_items = send("spec_viewable_#{module_name}s").map(&:id)
         expect(actual_items).to match_array(expected_items)
       end
    end

  end
end

RSpec.shared_examples 'show' do |module_name:|
  before do
    @account.reload
  end
  it "should render show page for #{module_name} in group where agent has view privileges" do
    log_in(send("view_#{module_name}_agent"))
    item = send("privileged_group_#{module_name}")
    get :show, params: { id: item.display_id }
    response.should be_successful_with_body(/#{item.subject}/)
  end

  it "should redirect to login if #{module_name} in a group with no view privilege" do
    log_in(send("view_#{module_name}_agent"))
    item = send("unprivileged_group_#{module_name}")
    get :show, params: { id: item.display_id }
    expect(response).to have_http_status(302)
    path = (module_name.to_s == 'change') ? itil_changes_path : support_login_path
    response.should redirect_to path
  end

  it 'should render show page for agent with view privileges and assigned_items scope' do
    log_in(send("restricted_view_#{module_name}_agent"))
    item = send("assigned_#{module_name}")
    get :show, params: { id: item.display_id }
    response.should be_successful_with_body(/#{item.subject}/)
  end

  it 'should redirect to login for unassigned_item for agent with view privilege and assigned_items scope' do
    log_in(send("view_#{module_name}_agent"))
    item = send("unprivileged_group_#{module_name}")
    get :show, params: { id: item.display_id }
    expect(response).to have_http_status(302)
    path = (module_name.to_s == 'change') ? itil_changes_path : support_login_path
    response.should redirect_to path
  end

  it 'should render show page for a agent with view privilege in member group scope' do
    log_in(send("view_#{module_name}_member_group_agent"))
    item = send("member_group_#{module_name}")
    get :show, params: { id: item.display_id }
    response.should be_successful_with_body(/#{item.subject}/)
  end
end

RSpec.shared_examples 'api for associated_cis_and_services_ids' do |module_name:, type:|
  before(:each) do
    stub_private_api
    allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
  end

  it "should render show pages for #{module_name} with associated_cis_and_services_ids attribute" do
    module_obj = send("create_#{module_name}")
    Itam::Cmdb::Request::ITEM_TYPE.values.each do |item_type|
      module_obj.cmdb_requests.create!(item_id: Faker::Number.number(digits: 5), item_type: item_type)
    end
    get :show, params: controller_params({id: module_obj.display_id, type: type, version: 'private' })[:params]
    response.should be_successful
    expect(response.body).to include('associated_cis_and_services_ids')
    parsed_response[module_name.to_s]['associated_cis_and_services_ids'].each do |item_type, item_ids|
      expect(Itam::Cmdb::Request::ITEM_TYPE).to include(item_type.to_sym)
      expect(item_ids.count).to eq(1)
    end
  end
end

RSpec.shared_examples 'update' do |module_name:, parameter:|
  describe 'specified group privileges' do
    before do
      @account.reload
    end
    before(:each) { log_in(send("edit_#{module_name}_agent")) }

    it "should update a #{module_name} in a group with edit privilege" do
      update_params = send(parameter)
      item = send("privileged_group_#{module_name}")
      put :update, params: Hash[:id, item.display_id, "itil_#{module_name}", update_params]
      updated_item = @account.safe_send(model_name).find_by(subject: update_params[:subject])
      updated_item.should be_an_instance_of("Itil::#{module_name.capitalize}".constantize)
      updated_item.id.should be_eql item.id
    end

    # it "should not update a #{module_name} in a group with no edit privilege" do
    #   update_params = send(parameter)
    #   item = send("unprivileged_group_#{module_name}")
    #   put :update, params: Hash[:id, item.display_id, model_name.to_sym, update_params]
    #   expect(response).to have_http_status(302)
    # end
  end

  describe 'member group privileges' do
    before do
      @account.reload
    end
    before(:each) { log_in(send("edit_#{module_name}_member_group_agent")) }

    it "should update a #{module_name} in a group with edit privilege" do
      update_params = send(parameter)
      item = send("member_group_#{module_name}")
      put :update, params: Hash[:id, item.display_id, "itil_#{module_name}", update_params]
      updated_item = @account.safe_send(model_name).find_by(subject: update_params[:subject])
      updated_item.should be_an_instance_of("Itil::#{module_name.capitalize}".constantize)
      updated_item.id.should be_eql item.id
    end
  end

  describe 'assigned items privileges' do
    before do
      @account.reload
    end
    it "should update a #{module_name} assigned to the agent with assigned_items scope and edit privilege" do
      agent = send("restricted_edit_#{module_name}_agent")
      send("unassigned_#{module_name}").update(owner_id: agent.id)
      log_in(agent)
      update_params = send(parameter)
      item = send("unassigned_#{module_name}")
      put :update, params: Hash[:id, item.display_id, "itil_#{module_name}", update_params]
      updated_item = @account.safe_send(model_name).find_by(subject: update_params[:subject])
      updated_item.should be_an_instance_of("Itil::#{module_name.capitalize}".constantize)
      updated_item.id.should be_eql item.id
    end

    it "should not update a #{module_name} assigned to the agent with assigned_items scope and view privilege" do
      log_in(send("restricted_view_#{module_name}_agent"))
      update_params = send(parameter)
      item = send("unassigned_#{module_name}")
      put :update, params: Hash[:id, item.display_id, "itil_#{module_name}", update_params]
      expect(response).to have_http_status(302)
    end
  end

end

RSpec.shared_examples 'destroy' do |module_name:|
  describe 'with group permission' do
    before do
      @account.reload
    end
    before(:each) { log_in(send("delete_#{module_name}_agent")) }

    it "should delete a #{module_name} assigned to a group with delete privileges" do
      item = send("privileged_group_#{module_name}")
      delete :destroy, params: { id: item.display_id }
      @account.safe_send(model_name).find_by(display_id: item.display_id).deleted.should be_truthy
      response.should redirect_to send("itil_#{module_name}s_url")
    end

    it "should not delete a #{module_name} assigned to a group without delete privileges" do
      item = send("unprivileged_group_#{module_name}")
      delete :destroy, params: { id: item.display_id }
      expect(response).to have_http_status(302)
    end
  end
end

RSpec.shared_examples 'bulk actions' do |module_name:|
  let(:edit_agent) { send("edit_#{module_name}_agent") }
  let(:edit_member_agent) { send("edit_#{module_name}_member_group_agent") }

  describe "pick #{module_name}s" do
    before do
      @account.reload
    end
    let(:pick_method) { "pick_#{module_name}s".to_sym }

    it "should pick only #{module_name}s in groups with edit privileges" do
      log_in(edit_agent)
      display_ids = send("spec_viewable_#{module_name}s").map(&:display_id)
      put pick_method, params: { ids: display_ids, id: 'multiple' }
      flash[:bulk_failed_items_hash][:unprivileged_tickets].should eql([send("unprivileged_group_#{module_name}").display_id])
      flash[:no_fade_error].should =~ /could not be assigned to you./
      send("privileged_group_#{module_name}").reload.owner_id.should eql edit_agent.id
    end

    it "should pick only #{module_name}s in groups with edit privileges and member_groups scope" do
      log_in(edit_member_agent)
      display_ids = send("member_viewable_#{module_name}s").map(&:display_id)
      put pick_method, params: { ids: display_ids, id: 'multiple' }
      send("member_viewable_#{module_name}s").each do |item|
        item.reload.owner_id.should eql edit_member_agent.id
      end
    end

    it "should assign only #{module_name}s in groups with edit privileges" do
      log_in(edit_agent)
      display_ids = send("spec_viewable_#{module_name}s").map(&:display_id)
      owner = send("view_#{module_name}_agent")
      put :assign, params: { ids: display_ids, id: 'multiple', owner_id: owner.id }
      flash[:bulk_failed_items_hash][:unprivileged_tickets].should eql([send("unprivileged_group_#{module_name}").display_id])
      flash[:no_fade_error].should =~ /could not be assigned./
      send("privileged_group_#{module_name}").reload.owner_id.should eql owner.id
    end

  end

  describe 'quick assign' do
    before do
      @account.reload
    end
    it "should quick assign a #{module_name} in a group with edit privileges" do
      log_in(edit_agent)
      item = send("privileged_group_#{module_name}")
      patch :quick_assign, params: { assign: 'priority', value: '3', id: item.display_id }
      response.body.should be_eql({success: true}.to_json)
      @account.safe_send(model_name).find_by(display_id: item.display_id).priority.should eql 3
    end

    # it "should quick assign a #{module_name} assigned to the agent with only group edit privileges" do
    #   log_in(edit_agent)
    #   item = send("unassigned_#{module_name}")
    #   item.update(owner_id: agent.id)
    #   patch :quick_assign, params: { assign: 'priority', value: '3', id: item.display_id }
    #   response.body.should be_eql({success: true}.to_json)
    #   @account.safe_send(model_name).find_by(display_id: item.display_id).priority.should eql 3
    # end

    it "should not quick assign a #{module_name} in a group without edit privileges" do
      log_in(create_dummy_customer)
      item = send("unprivileged_group_#{module_name}")
      patch :quick_assign, params: { assign: 'priority', value: '3', id: item.display_id }
      expect(response).to have_http_status(302)
      path = (module_name.to_s == 'change') ? itil_changes_path : support_login_path
      response.should redirect_to path
    end
  end
end

RSpec.shared_context 'access control account setup' do
  let(:privileged_group) { create_group(@account, {name: 'PCR Test View Group'}) }
  let(:unprivileged_group) { create_group(@account, {name: 'PCR Test Edit Group'}) }
  let(:member_group) { create_group(@account, {name: 'PCR Test Group 3'}) }
  let(:groups) { [privileged_group.id, unprivileged_group.id, member_group.id] }
end

RSpec.shared_context 'itil common roles and items' do |module_name:|
  include_context 'access control account setup'
  let(:model_name) do
    (module_name == :change) ? 'itil_changes' : "#{module_name}s"
  end

  CommonConstants::ITIL_MODULES.each do |mod|
    [:view, :edit, :create, :delete].each do |type|
      role_name = "#{type}_#{mod}_role"
      privilege_list = ["#{type}_#{mod}s".to_sym]
      privilege_list << "view_#{mod}s".to_sym unless type == :view
      let(role_name.to_sym) { create_role({ name: role_name, privilege_list: privilege_list }) }
    end
  end

  CommonConstants::ITIL_MODULES.each do |mod|
    spec_scope = User::SCOPE_MAPPING_BY_TOKEN['specified_groups']
    [:edit, :delete, :manage].each do |type|
        agent_name = "#{type}_#{mod}_agent"
        let(agent_name.to_sym) do
          Workspace.primary_workspace.make_current
          ws_info = {
            workspace_info: [
              { workspace_id: Workspace.current.display_id, observer_of: [], member_of: [privileged_group.id, unprivileged_group.id], roles: [{ role_id: send("#{type}_#{mod}_role").id, scope: spec_scope, group_id: privileged_group.id }, { role_id: send("view_#{mod}_role").id, scope: spec_scope, group_id: unprivileged_group.id }] }
            ]
          }
          add_test_esm_agent(@account, ws_info)
        end
      end

    let("view_#{mod}_member_group_agent".to_sym) do
      Workspace.primary_workspace.make_current
      ws_info = {
        workspace_info: [
          { workspace_id: Workspace.current.display_id, observer_of: [], member_of: [privileged_group.id, unprivileged_group.id, member_group.id], roles: [{ role_id: send("view_#{mod}_role").id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }] }
        ]
      }
      add_test_esm_agent(@account, ws_info)
    end

    let("edit_#{mod}_member_group_agent".to_sym) do
      Workspace.primary_workspace.make_current
      ws_info = {
        workspace_info: [
          { workspace_id: Workspace.current.display_id, observer_of: [], member_of: [privileged_group.id, unprivileged_group.id, member_group.id], roles: [{ role_id: send("view_#{mod}_role").id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }, { role_id: send("edit_#{mod}_role").id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }] }
        ]
      }
      add_test_esm_agent(@account, ws_info)
    end

    let("view_#{mod}_agent".to_sym) do
      Workspace.primary_workspace.make_current
      ws_info = {
        workspace_info: [
          { workspace_id: Workspace.current.display_id, observer_of: [], member_of: [privileged_group.id, unprivileged_group.id], roles: [{ role_id: send("view_#{mod}_role").id, scope: spec_scope, group_id: privileged_group.id }] }
        ]
      }
      add_test_esm_agent(@account, ws_info)
    end

    let("restricted_view_#{mod}_agent".to_sym) do
      Workspace.primary_workspace.make_current
      ws_info = {
        workspace_info: [
          { workspace_id: Workspace.current.display_id, observer_of: [], member_of: [unprivileged_group.id], roles: [{ role_id: send("view_#{mod}_role").id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items']}] }
        ]
      }
      add_test_esm_agent(@account, ws_info)
    end

    let("restricted_edit_#{mod}_agent".to_sym) do
      Workspace.primary_workspace.make_current
      ws_info = {
        workspace_info: [
          { workspace_id: Workspace.current.display_id, observer_of: [], member_of: [unprivileged_group.id], roles: [{ role_id: send("edit_#{mod}_role").id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items']}] }
        ]
      }
      add_test_esm_agent(@account, ws_info)
    end
  end

  create_item_method = "create_#{module_name}".to_sym
  let!("privileged_group_#{module_name}") { safe_send(create_item_method, {}, privileged_group) }
  let!("unprivileged_group_#{module_name}") { safe_send(create_item_method, {}, unprivileged_group) }
  let!("member_group_#{module_name}") { safe_send(create_item_method, {}, member_group) }
  let("assigned_#{module_name}") { safe_send(create_item_method, {owner_id: send("restricted_view_#{module_name}_agent").id }) }
  let("unassigned_#{module_name}") { safe_send(create_item_method) }
  let("spec_viewable_#{module_name}s") { [send("privileged_group_#{module_name}"), send("unprivileged_group_#{module_name}")] }
  let("member_viewable_#{module_name}s") { send("spec_viewable_#{module_name}s") + [send("member_group_#{module_name}")] }
end

RSpec.shared_examples 'itil_notifications' do |module_name:|
  before do
    @account.reload
  end
  let(:close_status) do
    return Itil::ReleaseConstants::COMPLETED if module_name == :release
    return send("Itil::#{module_name.capitalize}Constants::CLOSED")
  end

  before do
    allow_any_instance_of(Itil::EmailNotification).to receive(:agent_notification?).and_return(true)
    allow_any_instance_of(Itil::EmailNotification).to receive(:requester_notification?).and_return(true)
  end

  # it "should send module creation notification when #{module_name} is created" do
  #   params = { email: Faker::Internet.email, subject: "New #{module_name} #{Faker::Lorem.characters(number: 5)}", status: '2', priority: '1', "#{module_name}_body_attributes": {'description_html': '<p>Testing</p>'} }
  #   expect(Itil::Notifier).to receive(:send_with_sidekiq).with(:notify_module_creation, send("Itil::EmailNotificationConstants::#{module_name.upcase}_CREATED"), instance_of("Itil::#{module_name.capitalize}".constantize), {}).once
  #   post :create, params: { "itil_#{module_name}": params }
  # end

  # it "should send module update notifiations when a #{module_name} is updated" do
  #   item = safe_send("create_#{module_name}")
  #   expect(Itil::Notifier).to receive(:send_with_sidekiq).with(:notify_module_closure, item.mail_notification[:module_closed][:notify_agent], instance_of("Itil::#{module_name.capitalize}".constantize), {recipients: nil})
  #   expect(Itil::Notifier).to receive(:send_with_sidekiq).with(:notify_module_closure, item.mail_notification[:module_closed][:notify_requester], instance_of("Itil::#{module_name.capitalize}".constantize), {recipients: item.requester.email}).once
  #   put :update, params: Hash[:id, item.display_id, "itil_#{module_name}", {status: close_status}]
  # end
end

RSpec.shared_examples 'module_filter_actions' do |module_name:|
  # Test cases for show starts
  describe '#show' do
    context 'private' do
      before(:each) do
        stub_private_api
        user = add_test_agent
        user.make_current
      end

      it 'should return 404 for invalid filter id' do
        get :show, params: controller_params({id: 9999999})[:params]
        expect(response).to have_http_status(404)
      end

      it 'should return 403 for filter without visibility' do
        filter = create_itil_filter(module_name, visibility: { visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] })
        user = add_test_agent
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
        get :show, params: controller_params({id: filter.id})[:params]
        expect(response).to have_http_status(403)
      end

      it 'should show filter with visibility' do
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: Faker::Lorem.word, privilege_list: ["view_#{module_name.pluralize}", "manage_#{module_name.pluralize}", "edit_#{module_name.pluralize}"])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        filter = create_filter(query_hash: [], workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        get :show, params: controller_params({id: filter.id})[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        response_hash = JSON.parse(response.body)
        expect(response_hash).to match_json_expression(filter_pattern(filter))
      end

      it 'should show default filter' do
        id = 'all'
        get :show, params: controller_params({id: id})[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body).deep_symbolize_keys["#{module_name}_filter".to_sym]
        expect(result[:id]).to be_eql(id)
        expect(result[:name]).to be_eql("All #{module_name.capitalize.pluralize}")
        expect(result[:default]).to be_eql(true)
        expect(result[:order_by]).to be_eql('created_at')
        expect(result[:order_type]).to be_eql('desc')
      end

      it 'should show watcher filter' do
        id = 'monitored_by'
        get :show, params: controller_params({id: id})[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body).deep_symbolize_keys["#{module_name}_filter".to_sym]
        expect(result[:id]).to be_eql(id)
        expect(result[:name]).to be_eql("#{module_name.capitalize.pluralize} I'm Watching")
        expect(result[:default]).to be_eql(true)
        expect(result[:order_by]).to be_eql('created_at')
        expect(result[:order_type]).to be_eql('desc')
      end

      it 'should show default seeded filter (custom)' do
        filter = @account.send("#{module_name}_filters").find_by(name: "My #{module_name.capitalize.pluralize}")
        get :show, params: controller_params(id: filter.id)[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body).deep_symbolize_keys["#{module_name}_filter".to_sym]
        expect(result[:id]).to be_eql(filter.id)
        expect(result[:name]).to be_eql(filter.name)
      end

      it 'should show filter if filter got created via legacy with comma separated value' do
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: Faker::Lorem.word, privilege_list: ["view_#{module_name.pluralize}", "manage_#{module_name.pluralize}", "edit_#{module_name.pluralize}"])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        module_dd_field = create_custom_field_dropdown(module_name, 'test_comma_dd', ['Chennai, Tamil Nadu', 'Indore, Madhya Pradesh', 'Bangalore, Karnataka'])
        params = get_filter_params
        params[:query_hash] = [
          { condition: "itil_#{module_name}_cust_fields.#{module_dd_field.column_name}", operator: 'is_in', ff_name: field_name('test_comma_dd', @account),  value: 'Chennai$$$ Tamil Nadu,Bangalore$$$ Karnataka' }
        ]
        filter = create_filter(ActionController::Parameters.new(params))
        get :show, params: controller_params(id: filter.id)[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body).deep_symbolize_keys["#{module_name}_filter".to_sym]
        expect(result[:id]).to be_eql(filter.id)
        expected_result = [
          {'condition': 'test_comma_dd', 'operator': 'is_in', 'value': ['Chennai, Tamil Nadu', 'Bangalore, Karnataka'], 'type': 'custom_field' },
          { condition: 'workspace_id', operator: 'is', type: 'default', value: '2' }
        ]
        expect(result[:query_hash][0][:condition]).to be_eql(expected_result[0][:condition])
        expect(result[:query_hash][0][:operator]).to be_eql(expected_result[0][:operator])
        expect(result[:query_hash][0][:value]).to be_eql(expected_result[0][:value])
        expect(result[:query_hash][0][:type]).to be_eql(expected_result[0][:type])
      end

      it 'should return 400 when invalid query param is sent' do
        id = 'all'
        get :show, params: controller_params({ id: id, xyz: true })[:params]
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should send unsaved filter as null in meta when switched from legacy to ember without unsaved filters' do
        id = 'all'
        remove_unsaved_filter_on_redis
        get :show, params: controller_params({ id: id, unsaved_filter: true })[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body).deep_symbolize_keys
        expect(result["#{module_name}_filter".to_sym][:id]).to be_eql(id)
        expect(result["#{module_name}_filter".to_sym][:name]).to be_eql("All #{module_name.capitalize.pluralize}")
        expect(result[:meta][:unsaved_filter]).to be_eql(nil)
      end

      it 'should send unsaved filter in meta when switched from legacy to ember with unsaved filters' do
        allow(controller).to receive(:current_user).and_return(User.current)
        id = 'all'
        set_unsaved_filter_on_redis
        get :show, params: controller_params({ id: id, unsaved_filter: true })[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body).deep_symbolize_keys
        expect(result["#{module_name}_filter".to_sym][:id]).to be_eql(id)
        expect(result["#{module_name}_filter".to_sym][:name]).to be_eql("All #{module_name.capitalize.pluralize}")
        expect(result[:meta][:unsaved_filter][:filter_name]).to be_eql('all') # Unsaved filter on top of all modules.
      ensure
        remove_unsaved_filter_on_redis
      end

      it 'should send unsaved filter in meta when query hash cached is empty string' do
        allow(controller).to receive(:current_user).and_return(User.current)
        id = 'all'
        set_unsaved_filter_on_redis(true)
        get :show, params: controller_params({ id: id, unsaved_filter: true })[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body).deep_symbolize_keys
        expect(result["#{module_name}_filter".to_sym][:id]).to be_eql(id)
        expect(result["#{module_name}_filter".to_sym][:name]).to be_eql("All #{module_name.capitalize.pluralize}")
        expect(result[:meta][:unsaved_filter][:filter_name]).to be_eql('all') # Unsaved filter on top of all modules.
      ensure
        remove_unsaved_filter_on_redis
      end

      it('should work even if flexifield name missing in Db') do
        begin
          custom_dd_field = create_custom_field_dropdown(module_name, 'custom_dd_field', %w(choice1 choice2 choice3))
          params = {
            'query_hash': [
              { 'condition': 'custom_dd_field', 'operator': 'is_in', 'type': 'custom_field', 'value': %w(choice1 choice2) },
              { 'condition': 'status', 'operator': 'is_in', 'type': 'default', 'value': %w(1 2) }
            ],
            'name': "Sample Test Filter #{Time.zone.now}",
            'order_by': 'status', 'order_type': 'asc', 'visibility': 1
          }
          post :create, params: construct_params(params)[:params]
          assert_response(200)
          result = JSON.parse(response.body).deep_symbolize_keys["#{module_name}_filter".to_sym]
          filter = @account.send("#{module_name}_filters").find(result[:id])
          filter.data[:data_hash].first.delete(:ff_name)
          filter.save(validate: false)
          original_wrapper = controller.class._wrapper_options
          controller.class.wrap_parameters false
          get :show, params: controller_params({ id: filter.id })[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          controller.class._wrapper_options = original_wrapper
        ensure
          filter.destroy
          custom_dd_field.destroy
        end
      end
    end
  end
  # Test cases for show ends
  # Test cases for index filter starts
  describe '#index' do
    context 'private' do
      before(:each) do
        stub_private_api
      end

      it 'should list all the default filters' do
        get :index, params: controller_params[:params]
        result = JSON.parse(response.body).deep_symbolize_keys["#{module_name}_filters".to_sym].to_s
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        default_filters_by_module.each do |default_filter|
          expect(result).to include(default_filter)
        end
      end

      it "should list all the default filters along with #{module_name} I'm watching" do
        get :index, params: controller_params[:params]
        result = JSON.parse(response.body).deep_symbolize_keys["#{module_name}_filters".to_sym].to_s
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        default_filters_by_module.each do |default_filter|
          expect(result).to include(default_filter)
        end
        expect(result).to include('monitored_by')
      end

      it 'should list all the custom created filters' do
        filter = create_filter(query_hash: [])
        get :index, params: controller_params[:params]
        result = JSON.parse(response.body).deep_symbolize_keys["#{module_name}_filters".to_sym].to_s
        expect(result).to include(filter.name)
      end

      it 'should list all the custom created filters in Multi WS' do
        allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
        filter = create_filter(query_hash: [])
        get :index, params: controller_params[:params]
        result = JSON.parse(response.body).deep_symbolize_keys["#{module_name}_filters".to_sym].to_s
        expect(result).to include(filter.name)
      end

      it 'should not list filters without permissions' do
        custom_filter = create_filter(query_hash: [{condition: 'created_at', operator: 'is_greater_than', type: 'default', value: 'six_months'}])
        user = add_test_agent
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
        get :index, params: controller_params[:params]
        result = JSON.parse(response.body).deep_symbolize_keys["#{module_name}_filters".to_sym].to_s
        expect(result).not_to include(custom_filter.name)
      end
    end
  end
  # Test cases for index filter ends
  # Test cases for star/unstar filter start
  describe '#star/unstar' do
    context 'private' do
      before(:each) do
        stub_private_api
      end

      it 'should star a created filter' do
        filter = create_filter(query_hash: [])
        put :star, params: construct_params({id: filter.id})[:params]
        result = JSON.parse(response.body).deep_symbolize_keys["starred_#{module_name}_filters".to_sym]
        expect(result).to be_eql(current_user.send("starred_#{module_name}_filters"))
      end

      it 'should unstar a starred filter' do
        filter = create_filter(query_hash: [])
        put :star, params: construct_params({id: filter.id})[:params]
        result = JSON.parse(response.body).deep_symbolize_keys["starred_#{module_name}_filters".to_sym]
        expect(result).to be_eql(current_user.send("starred_#{module_name}_filters"))
        put :unstar, params: construct_params({id: filter.id})[:params]
        result = JSON.parse(response.body).deep_symbolize_keys["starred_#{module_name}_filters".to_sym]
        expect(result).not_to include(current_user.send("starred_#{module_name}_filters"))
      end
    end
  end
  # Test cases for star/unstar filter start
  # Test cases for create filter start
  describe '#create' do
    context 'private' do
      before(:each) do
        stub_private_api
      end

      it 'should create a filter' do
        module_dd_field = create_custom_field_dropdown(module_name, 'test_comma_dd', ['Chennai, Tamil Nadu', 'Indore, Madhya Pradesh', 'Bangalore, Karnataka'])
        params = {
          'query_hash': [
            {'condition': 'requester_id', 'operator': 'is_in', 'type': 'default', 'value': [{'id': User.first.id}]},
            {'condition': 'created_at', 'operator': 'is_greater_than', 'type': 'default', 'value': 'today'},
            {'condition': 'status', 'operator': 'is_in', 'type': 'default', 'value': %w(1 2)},
            {'condition': 'owner_id', 'operator': 'is', 'type': 'default', 'value': ["#{@agent.id}"]},
            {'condition': 'group_id', 'operator': 'is_in', 'type': 'default', 'value': ["#{@group.id}"]},
            {'condition': 'impact', 'operator': 'is_in', 'type': 'default', 'value': ['3']},
            {'condition': 'department_id', 'operator': 'is_in', 'type': 'default', 'value': ["#{@account.departments.first.id}"]},
            {'condition': 'category', 'operator': 'is', 'type': 'default', 'value': 'Software'},
            {'condition': module_dd_field.label, 'operator': 'is_in', 'type': 'custom_field', 'value': ['Chennai, Tamil Nadu']}
          ],
          'name': "Sample Test Filter #{Time.zone.now}",
          'order_by': 'status',
          'order_type': 'asc',
          'visibility': 1
        }
        post :create, params: construct_params(params)[:params]
        result = JSON.parse(response.body).deep_symbolize_keys["#{module_name}_filter".to_sym].to_s
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(result).to include(params[:name])
      end
    end
  end
  # Test cases for create filter ends
  # Test cases for update filter start
  describe '#update' do
    context 'private' do
      before(:each) do
        stub_private_api
      end

      it 'should update a filter' do
        filter = create_filter(query_hash: [])

        params_hash = {
          'query_hash': [
            {'condition': 'requester_id', 'operator': 'is_in', 'type': 'default', 'value': [{'id': User.first.id}]},
            ],
          'name': "Sample Test Filter #{Time.zone.now} edited",
          'order_by': 'status',
          'order_type': 'asc',
          'visibility': 1
        }
        put :update, params: construct_params({id: filter.id}, params_hash)[:params]
        result = JSON.parse(response.body).deep_symbolize_keys["#{module_name}_filter".to_sym].to_s
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(result).to include(params_hash[:name])
      end
    end
  end
  # Test cases for update filter ends
  # Test cases for delete filter starts
  describe '#delete' do
    context 'private' do
      before(:each) do
        stub_private_api
      end

      it 'should delete a filter' do
        filter = create_filter(query_hash: [])
        delete :destroy, params: controller_params({id: filter.id})[:params]
        expect(response).to have_http_status(204)
        ensure
      end

      it 'should not delete for filter without permission' do
        filter = create_filter(query_hash: [])
        user = add_test_agent
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
        delete :destroy, params: construct_params({id: filter.id})[:params]
        expect(response).to have_http_status(403)
      end
    end
  end
  # Test cases for delete filter ends
end

RSpec.shared_examples 'personalised_columns' do |module_name:, type:|
  describe '#save' do
    context 'private' do
      before(:each) do
        stub_private_api
        set_authorization_nil
      end

      it 'should save Personalised Column Views' do
        params = get_params
        post :save, params: construct_params(params.merge({ type: type }))[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(params).to be_eql(controller.send('load_personalised_columns').data_set.deep_symbolize_keys)
      end

      it 'should return 400 when field count is greater than 20' do
        params = get_params
        params[:columns].merge!((8..22).each_with_object({}) { |i, h| h["key#{i}"] = 3 + i })
        post :save, params: construct_params(params.merge({ type: type }))[:params]
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should return 400 when invalid column is sent' do
        post :save, params: construct_params({ columns: { requester: 1 , ticket_subject: 2, test_field: 3 }, type: type })[:params]
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should throw 400 when custom paragraph field is sent as a column' do
        custom_field = create_custom_field(cname, { field_type: 'custom_paragraph' })
        post :save, params: construct_params({ columns: { requester: 1 , "#{custom_field.name}":  2 }, type: type })[:params]
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        custom_field.destroy
      end

      it 'should throw 400 when column value is not integer' do
        post :save, params: construct_params({ columns: {requester: 1 , display_id:  '2' }, type: type })[:params]
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should throw 400 when column value is negative integer' do
        post :save, params: construct_params({ columns: { requester: 1 , display_id:  -2 }, type: type })[:params]
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should throw 400 when empty column hash is sent' do
        post :save, params: construct_params({ columns: {}, type: type })[:params]
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should throw 400 when mandatory columns not present' do
        post :save, params: construct_params({ columns: { requester: 1 }, type: type })[:params]
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should save for custom fields' do
        custom_field = create_custom_field(cname, { field_type: 'custom_number' })
        field_name = "cf_#{custom_field.field_display_name}"
        post :save, params: construct_params({ columns: { requester: 1 , display_id: 2, "#{field_name}": 3, ticket_subject: 4 }, type: type })[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        custom_field.destroy
      end

      it 'should save for custom nested fields' do
        custom_field = create_custom_field(cname, { field_type: 'nested_field' })
        field_name = "cf_#{custom_field.field_display_name}"
        nested_field_name = "cf_#{custom_field.nested_fields.first.field_display_name}"
        post :save, params: construct_params({ columns: { requester: 1 , display_id: 2, "#{field_name}": 3, "#{nested_field_name}": 4, ticket_subject: 5 }, type: type })[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        custom_field.destroy
      end

      it 'should save for frozen custom fields' do
        custom_field = create_custom_field(cname, { field_type: 'custom_decimal' })
        field_name = "cf_#{custom_field.field_display_name}"
        post :save, params: construct_params({ columns: { requester: 1 , display_id: 2, ticket_subject: 3 }, frozen_columns: [field_name, 'ticket_subject'], type: type })[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        custom_field.destroy
      end
    end
  end

  describe '#show' do
    context 'private' do
      before(:each) do
        stub_private_api
        set_authorization_nil
      end

      def enable_wlm_feature
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
      end

      it 'should list headers with WLM fields' do
        enable_wlm_feature
        test_ws = create_workspaces
        get :show, params: controller_params({ type: type })[:params]
        header_data = JSON.parse(response.body)['headers']
        header = header_data.find { |h| h['key'] == 'planned_effort' }
        expect(header['name']).to be_eql('planned_effort')
        header = header_data.find { |h| h['key'] == 'planned_start_date' }
        expect(header['name']).to be_eql('planned_start_date')
        header = header_data.find { |h| h['key'] == 'planned_end_date' }
        expect(header['name']).to be_eql('planned_end_date')
        header = header_data.find { |h| h['key'] == 'workspace_id' }
        expect(header['name']).to be_eql('workspace')
      ensure
        test_ws&.destroy
      end

      it 'should list headers with WLM fields - non ember' do
        enable_wlm_feature
        test_ws = create_workspaces
        get :show, params: controller_params({ type: type })[:params]
        header_data = JSON.parse(response.body)['headers']
        header = header_data.find { |h| h['name'] == 'planned_effort' }
        expect(header['name']).to be_eql('planned_effort')
        header = header_data.find { |h| h['name'] == 'planned_start_date' }
        expect(header['name']).to be_eql('planned_start_date')
        header = header_data.find { |h| h['name'] == 'planned_end_date' }
        expect(header['name']).to be_eql('planned_end_date')
        header = header_data.find { |h| h['name'] == 'workspace' }
        expect(header['name']).to be_eql('workspace')
      ensure
        test_ws&.destroy
      end

      it "should list headers with #{module_name}_filters_v2", if: module_name.to_s != 'problem' do
        test_ws = create_workspaces
        get :show, params: controller_params({ type: type })[:params]
        header_data = JSON.parse(response.body)['headers']
        additional_columns_for_filters_v2.each do |field_name|
          header = header_data.find { |h| h['name'] == field_name }
          expect(header['name']).to be_eql(field_name)
        end
      ensure
        test_ws&.destroy
      end

      it 'should list headers with custom number fields with ampersand' do
        enable_ember_and_custom_field_translations
        @account.send("clear_#{cname}_fields_from_cache")
        custom_field = create_custom_field(cname, { field_type: 'custom_number', label: 'custom_field_219030921 &' })
        field_name = "cf_#{custom_field.field_display_name}"
        post :save, params: construct_params({ columns: {requester: 1 , display_id: 2, "#{field_name}": 3, ticket_subject: 4 }, type: type })[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        get :show, params: controller_params({ type: type })[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        header_data = JSON.parse(response.body)['headers']
        header_data = header_data.find { |h| h['label'] == 'custom_field_219030921 &' }
        expect(header_data['label']).to be_eql('custom_field_219030921 &')
      ensure
        custom_field.destroy
        disable_ember_and_custom_field_translations
      end

      it 'should list headers with custom decimal fields with ampersand' do
        enable_ember_and_custom_field_translations
        @account.send("clear_#{cname}_fields_from_cache")
        custom_field = create_custom_field(cname, { field_type: 'custom_decimal', label: 'custom_field_03119303 &' })
        field_name = "cf_#{custom_field.field_display_name}"
        post :save, params: construct_params({ columns: {requester: 1 , display_id: 2, "#{field_name}": 3, ticket_subject: 4 }, type: type })[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        get :show, params: controller_params({ type: type })[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        header_data = JSON.parse(response.body)['headers']
        header_data = header_data.find { |h| h['label'] == 'custom_field_03119303 &' }
        expect(header_data['label']).to be_eql('custom_field_03119303 &')
      ensure
        custom_field.destroy
        disable_ember_and_custom_field_translations
      end

      it "should list #{module_name} headers" do
        @account.send("#{cname}_fields").where('column_name IS NOT NULL').each(&:destroy)
        @account.send("clear_#{cname}_fields_from_cache")
        get :show, params: controller_params({ type: type })[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        response_hash = JSON.parse(response.body)
        expect(response_hash).to match_json_expression({headers: headers_response}.deep_stringify_keys)
      end

      it "should list #{module_name} headers with personalised view" do
        post :save, params: construct_params(get_params.merge({ type: type }))[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        get :show, params: controller_params({ type: type })[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it "should list #{module_name} headers with custom fields in personalised view" do
        @account.send("#{cname}_fields").where('column_name IS NOT NULL').each(&:destroy)
        @account.send("clear_#{cname}_fields_from_cache")
        custom_field = create_custom_field(cname, { field_type: 'nested_field' })
        fields = get_params
        fields[:columns]['cf_' + custom_field.label] = 11
        fields[:columns]['cf_' + custom_field.nested_fields.first.label] = 12
        fields[:columns]['cf_' + custom_field.nested_fields.second.label] = 13
        post :save, params: construct_params(fields.merge({ type: type }))[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        get :show, params: controller_params({ type: type })[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        @account.send("#{cname}_fields").where('column_name IS NOT NULL').each(&:destroy)
        @account.send("clear_#{cname}_fields_from_cache")
      ensure
        custom_field.destroy
      end

      it 'should not include category fields in headers if feature not present' do
        @account.features.default_category.destroy
        @account.send("#{cname}_fields").where('column_name IS NOT NULL').each(&:destroy)
        @account.send("clear_#{cname}_fields_from_cache")
        get :show, params: controller_params({ type: type })[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(false).to be_eql(response.body.include?('category'))
        expect(false).to be_eql(response.body.include?('sub_category'))
        expect(false).to be_eql(response.body.include?('item_category'))
        response_hash = JSON.parse(response.body)
        expect(response_hash).to match_json_expression({headers: headers_response}.deep_stringify_keys)
      end

      it 'should do msp translations for headers' do
        @account.features.msp_plugin.create
        @controller.request.headers['Accept-Language'] = 'en'
        @account.send("#{cname}_fields").where('column_name IS NOT NULL').each(&:destroy)
        @account.send("clear_#{cname}_fields_from_cache")
        get :show, params: controller_params({ type: type })[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(true).to be_eql(response.body.include?('Company'))
        expect(true).to be_eql(response.body.include?('Contact'))
        response_hash = JSON.parse(response.body)
        expect(response_hash).to match_json_expression({headers: headers_response}.deep_stringify_keys)
      ensure
        @account.features.msp_plugin.destroy
      end

      it 'should translate fields if accept locale header is present' do
        @controller.request.headers['Accept-Language'] = 'nl'
        @account.send("#{cname}_fields").where('column_name IS NOT NULL').each(&:destroy)
        @account.send("clear_#{cname}_fields_from_cache")
        get :show, params: controller_params({ type: type })[:params]
        expect(:nl).to be_eql(I18n.locale)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        response_hash = JSON.parse(response.body)
        expect(response_hash).to match_json_expression({headers: headers_response}.deep_stringify_keys)
      end

      it 'should set default locale when invalid accept locale header is present' do
        @controller.request.headers['Accept-Language'] = 'czxc'
        @account.send("#{cname}_fields").where('column_name IS NOT NULL').each(&:destroy)
        @account.send("clear_#{cname}_fields_from_cache")
        get :show, params: controller_params({ type: type })[:params]
        expect(:en).to be_eql(I18n.locale)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        response_hash = JSON.parse(response.body)
        expect(response_hash).to match_json_expression({headers: headers_response}.deep_stringify_keys)
      end

      it 'should translate fields if accept locale header present for custom fields' do
        @account.send("#{cname}_fields").where('column_name IS NOT NULL').each(&:destroy)
        @account.send("clear_#{cname}_fields_from_cache")
        custom_field = create_custom_field(cname, { field_type: 'nested_field' })
        fields = get_params
        fields[:columns]['cf_' + custom_field.label] = 11
        fields[:columns]['cf_' + custom_field.nested_fields.first.label] = 12
        fields[:columns]['cf_' + custom_field.nested_fields.second.label] = 13
        post :save, params: construct_params(fields.merge({ type: type }))[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        @controller.request.headers['Accept-Language'] = 'fr'
        get :show, params: controller_params({ type: type })[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        assert_equal I18n.locale, :fr
        @account.send("#{cname}_fields").where('column_name IS NOT NULL').each(&:destroy)
        @account.send("clear_#{cname}_fields_from_cache")
      ensure
        custom_field.destroy
      end

      it "should save #{module_name} personalised column view with 21 columns" do
        params = get_params
        params[:columns].merge!(more_valid_columns)
        post :save, params: construct_params(params.merge({ type: type }))[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        @account.send("#{cname}_fields").where('column_name IS NOT NULL').each(&:destroy)
        @account.send("clear_#{cname}_fields_from_cache")
      end
    end
  end
end

RSpec.shared_examples 'personalised_columns_v2' do |module_name:, type:|
  context 'private' do
    before(:each) do
      stub_private_api
      set_authorization_nil
    end

    it 'should save new Personalised Column Views for filters_v2' do
      params = get_params_v2
      post :save, params: construct_params(params.merge({ type: type }))[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(params).to be_eql(controller.send('load_personalised_columns').data_set.deep_symbolize_keys)
    end

    it 'should save Personalised Column Views with due_by column' do
      allow_any_instance_of(Account).to receive("#{module_name}_sla_policy_enabled?").and_return(true)
      params = get_params_v2
      params[:columns][:due_date] = 7
      post :save, params: construct_params(params.merge({ type: type }))[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(params).to be_eql(controller.send('load_personalised_columns').data_set.deep_symbolize_keys)
    end

    it "should list #{module_name} headers with personalised view filters v2" do
      post :save, params: construct_params(get_params_v2.merge({ type: type }))[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      get :show, params: controller_params({ type: type })[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end
  end
end

RSpec.shared_examples 'set_view_preference' do |module_name:|
  context "#{module_name} - private" do
    before(:each) do
      set_authorization_nil
      stub_private_api
    end

    it 'should not set view preference when invalid view is passed' do
      put :set_view_preference, params: construct_params({ view_preference: 'invalid', type: "#{module_name.upcase}" })[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should not set view preference when no view is passed' do
      put :set_view_preference, params: construct_params({ type: "#{module_name.upcase}" })[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should set view preference as table view' do
      put :set_view_preference, params: construct_params({ view_preference: 'table', type: "#{module_name.upcase}" })[:params]
      expect(response).to have_http_status(204)
    end

    it 'should set view preference as compact view' do
      put :set_view_preference, params: construct_params({ view_preference: 'compact', type: "#{module_name.upcase}" })[:params]
      expect(response).to have_http_status(204)
    end
  end

  context "#{module_name} - public" do
    before(:each) do
      stub_public_api
    end

    it 'should set view preference as table view' do
      put :set_view_preference, params: construct_params({ view_preference: 'table', type: "#{module_name.upcase}" })[:params]
      expect(response).to have_http_status(204)
      expect(@agent.reload.send("#{module_name}_ui_preference").to_s).to eql('table')
    end
  end
end

RSpec.shared_examples 'itil_adjacent_items' do |module_name:|
  describe "#{module_name} adjacent items" do
    context 'private' do
      before(:each) do
        set_authorization_nil
        stub_private_api
      end

      after(:each) do
        stub_public_api
      end

      context 'invalid cases' do
        it 'should not load next and previous item for invalid item id' do
          get :adjacent_items, params: controller_params({ id: 'x', type: module_name.upcase })[:params]
          expect(response).to have_http_status(404)

          get :adjacent_items, params: controller_params({ id: 0, type: module_name.upcase })[:params]
          expect(response).to have_http_status(404)
        end

        it 'should throw access denied when item is deleted' do
          deleted_item = safe_send("create_#{module_name}")
          deleted_item.deleted = true
          deleted_item.save!
          get :adjacent_items, params: controller_params({ id: deleted_item.display_id, type: module_name.upcase })[:params]
          expect(response).to have_http_status(404)
        ensure
          deleted_item.destroy
        end
      end

      it 'should load next and previous item' do
        item1 = safe_send("create_#{module_name}")
        item2 = safe_send("create_#{module_name}")
        item3 = safe_send("create_#{module_name}")
        7.times do |_i|
          safe_send("create_#{module_name}")
        end

        get :adjacent_items, params: controller_params({ id: item2.display_id, type: module_name.upcase })[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        resp = JSON.parse(@response.body)
        assert resp['previous_item'] == item1.display_id
        assert resp['next_item'] == item3.display_id
      ensure
        item1.destroy
        item2.destroy
        item3.destroy
      end
    end
  end
end

RSpec.shared_examples 'itil_planning_fields' do |module_name:|
  describe "#{module_name} planning fields" do
    context 'invalid' do
      context 'itil feature verification' do
        before_all do
          @account.remove_feature(:itil_modules)
        end

        [:create, :update, :destroy].each do |action|
          it "should fail if feature is not present - #{action}" do
            put :"#{action}", params: construct_params(cntr_params(pf_table_name, send("#{module_name}"), "itil_#{module_name}s"), update_params)[:params]
            expect(response).to have_http_status(403)
            expect(JSON.parse(response.body)['message']).to be_eql(itil_feature_error)
          end
        end

        it 'should fail feature is not present - index' do
          get :index, params: controller_params(index_cntr_params(send("#{module_name}"), "itil_#{module_name}s"))[:params]
          expect(response).to have_http_status(403)
          expect(JSON.parse(response.body)['message']).to be_eql(itil_feature_error)
        end

        after(:all) do
          @account.add_feature(:itil_modules)
        end
      end

      context 'no module permission' do
        before(:each) do
          custom_role = create_role({ name: "Restricted #{module_name} role",
            privilege_list: user.abilities - ["view_#{module_name}s".to_sym, "create_#{module_name}s".to_sym, "edit_#{module_name}s".to_sym] })
          restricted_user = add_agent(@account, { role_ids: ["#{custom_role.id}"],
            privileges: custom_role.privileges })
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
        end

        [:create, :update, :destroy].each do |action|
          it "should verify item has permission to - #{action}" do
            put :"#{action}", params: construct_params(cntr_params(pf_table_name, send("#{module_name}"), "itil_#{module_name}s"), update_params)[:params]
            expect(response).to have_http_status(403)
          end
        end

        it 'should verify item has permission to list' do
          get :index, params: controller_params(index_cntr_params(send("#{module_name}"), "itil_#{module_name}s"))[:params]
          expect(response).to have_http_status(403)
        end
      end

      context 'view module permission' do
        before(:each) do
          custom_role = create_role({ name: "Restricted #{module_name} role",
            privilege_list: user.abilities - ["create_#{module_name}s".to_sym, "edit_#{module_name}s".to_sym] })
          restricted_user = add_agent(@account, { role_ids: ["#{custom_role.id}"],
            privileges: custom_role.privileges })
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
        end

        [:create, :update, :destroy].each do |action|
          it "should verify agent has permission to - #{action}" do
            put :"#{action}", params: construct_params(cntr_params(pf_table_name, send("#{module_name}"), "itil_#{module_name}s"), update_params)[:params]
            expect(response).to have_http_status(403)
          end
        end
      end

      context 'id for update and destroy API' do
        it 'should fail with missing :id param to - create' do
          post :create, params: construct_params(index_cntr_params(send("#{module_name}"), "itil_#{module_name}s"), update_params)[:params]
        rescue
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(response.body).to be_eql ''
        end

        it 'should fail with missing :id param to - update' do
          put :update, params: construct_params(index_cntr_params(send("#{module_name}"), "itil_#{module_name}s"), update_params)[:params]
        rescue
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(response.body).to be_eql ''
        end

        it 'should fail with missing :id param to - destroy' do
          delete :destroy, params: construct_params(index_cntr_params(send("#{module_name}"), "itil_#{module_name}s"))[:params]
        rescue
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(response.body).to be_eql ''
        end

        it 'should fail with invalid :id to - create' do
          post :create, params: construct_params(invalid_cntr_params(send("#{module_name}"), "itil_#{module_name}s"), update_params)[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(error_message)
        end

        it 'should fail with invalid :id to - update' do
          put :update, params: construct_params(invalid_cntr_params(send("#{module_name}"), "itil_#{module_name}s"), update_params)[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(error_message)
        end

        it 'should fail with invalid :id to - destroy' do
          delete :destroy, params: construct_params(invalid_cntr_params(send("#{module_name}"), "itil_#{module_name}s"))[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(error_message)
        end

        it 'should fail with invalid type of attachments in body param to - create' do
          # Invalid attachment values
          post :create, params: construct_params(cntr_params(pf_table_name, send("#{module_name}"), "itil_#{module_name}s"), update_params('<div>Test content</div>', ''))[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(error_message('attachments', 'The value provided is of type String.It should be of type Array', 'datatype_mismatch'))

          post :create, params: construct_params(cntr_params(pf_table_name, send("#{module_name}"), "itil_#{module_name}s"), update_params('<div>Test content</div>', 'dummy string'))[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(error_message('attachments', 'The value provided is of type String.It should be of type Array', 'datatype_mismatch'))
        end

        it 'should fail with invalid type of attachments in body param to - update' do
          test_obj = safe_send("create_#{module_name}")
          build_planning_field(test_obj, pf_table_name)

          # Invalid attachment values
          put :update, params: construct_params(cntr_params(pf_table_name, test_obj, "itil_#{module_name}s"), update_params('<div>Test content</div>', ''))[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(error_message('attachments', 'The value provided is of type String.It should be of type Array', 'datatype_mismatch'))

          put :update, params: construct_params(cntr_params(pf_table_name, test_obj, "itil_#{module_name}s"), update_params('<div>Test content</div>', 'dummy string'))[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(error_message('attachments', 'The value provided is of type String.It should be of type Array', 'datatype_mismatch'))
        end

        it 'should fail with invalid value of attachments in body param to - create' do
          post :create, params: construct_params(cntr_params(pf_table_name, send("#{module_name}"), "itil_#{module_name}s"), update_params('<div>Test content</div>', [0]))[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(error_message('attachments', 'invalid_attachments'))

          post :create, params: construct_params(cntr_params(pf_table_name, send("#{module_name}"), "itil_#{module_name}s"), update_params('<div>Test content</div>', [Time.now.to_i]))[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(error_message('attachments', 'invalid_attachments'))
        end

        it 'should fail with invalid value of attachments in body param to - update' do
          test_obj = safe_send("create_#{module_name}")
          build_planning_field(test_obj, pf_table_name)

          put :update, params: construct_params(cntr_params(pf_table_name, test_obj, "itil_#{module_name}s"), update_params('<div>Test content</div>', [0]))[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(error_message('attachments', 'invalid_attachments'))

          put :update, params: construct_params(cntr_params(pf_table_name, test_obj, "itil_#{module_name}s"), update_params('<div>Test content</div>', [Time.now.to_i]))[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(error_message('attachments', 'invalid_attachments'))
        end

        it 'should fail with invalid description in body to - create' do
          stub_attachment_virus_check
          attachment = create_user_draft_attachment

          # Invalid description values
          post :create, params: construct_params(cntr_params(pf_table_name, send("#{module_name}"), "itil_#{module_name}s"), update_params(nil, [attachment.id]))[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(error_message('description', 'It should not be blank as this is a mandatory field', 'invalid_value'))

          post :create, params: construct_params(cntr_params(pf_table_name, send("#{module_name}"), "itil_#{module_name}s"), update_params('', [attachment.id]))[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(error_message('description', 'It should not be blank as this is a mandatory field', 'invalid_value'))

          post :create, params: construct_params(cntr_params(pf_table_name, send("#{module_name}"), "itil_#{module_name}s"), update_params([], [attachment.id]))[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(error_message('description', 'It should not be blank as this is a mandatory field', 'invalid_value'))

          post :create, params: construct_params(cntr_params(pf_table_name, send("#{module_name}"), "itil_#{module_name}s"), update_params(Faker::Lorem.characters(number: ApiConstants::MAX_LENGTH_TEXT + 1), []))[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(error_message('description',
            "Has #{ApiConstants::MAX_LENGTH_TEXT + 1} characters, it can have maximum of #{ApiConstants::MAX_LENGTH_TEXT} characters",
            'invalid_value'))
        ensure
          attachment.destroy
        end

        it 'should fail with invalid description in body to - update' do
          stub_attachment_virus_check
          attachment = create_user_draft_attachment

          test_obj = safe_send("create_#{module_name}")
          build_planning_field(test_obj, pf_table_name)

          # Invalid description values
          put :update, params: construct_params(cntr_params(pf_table_name, test_obj, "itil_#{module_name}s"), update_params(nil, [attachment.id]))[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }

          put :update, params: construct_params(cntr_params(pf_table_name, test_obj, "itil_#{module_name}s"), update_params('', [attachment.id]))[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(error_message('description', 'It should not be blank as this is a mandatory field', 'invalid_value'))

          put :update, params: construct_params(cntr_params(pf_table_name, test_obj, "itil_#{module_name}s"), update_params([], [attachment.id]))[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }

          post :update, params: construct_params(cntr_params(pf_table_name, test_obj, "itil_#{module_name}s"), update_params(Faker::Lorem.characters(number: ApiConstants::MAX_LENGTH_TEXT + 1), []))[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(error_message('description',
            "Has #{ApiConstants::MAX_LENGTH_TEXT + 1} characters, it can have maximum of #{ApiConstants::MAX_LENGTH_TEXT} characters",
            'invalid_value'))
        ensure
          attachment.destroy
          test_obj.destroy
        end

        it 'should fail with invalid field in body to - create' do
          post :create, params: construct_params(cntr_params(pf_table_name, send("#{module_name}"), "itil_#{module_name}s"), invalid_additional_update_params)[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(error_message('test', 'Unexpected/invalid field in request', 'invalid_field'))
        end

        it 'should fail with invalid field in body to - update' do
          put :update, params: construct_params(cntr_params(pf_table_name, send("#{module_name}"), "itil_#{module_name}s"), invalid_additional_update_params)[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to be_eql(error_message('test', 'Unexpected/invalid field in request', 'invalid_field'))
        end
      end
    end

    context 'private destroy API' do
      before(:each) do
        @test_obj = safe_send("create_#{module_name}")
      end

      after(:each) do
        @test_obj.destroy
      end

      it "should fail if planning field of #{module_name} not exist" do
        delete :destroy, params: construct_params({ "#{module_name}_id": @test_obj.display_id, id: pf_table_name, type: "itil_#{module_name}s" })[:params]
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it "should destroy planning field of #{module_name}" do
        build_planning_field(@test_obj, pf_table_name)

        delete :destroy, params: construct_params({ "#{module_name}_id": @test_obj.display_id, id: pf_table_name, type: "itil_#{module_name}s" })[:params]
        expect(response).to have_http_status(204)

        delete :destroy, params: construct_params({ "#{module_name}_id": @test_obj.display_id, id: pf_table_name, type: "itil_#{module_name}s" })[:params]
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should throw error if destroy planning field fails' do
        build_planning_field(@test_obj, pf_table_name)
        table_name = module_name.eql?(:release) ? 'Itil::BuildPlan'.constantize : "Itil::#{module_name.capitalize}Impact".constantize
        allow_any_instance_of(table_name).to receive(:destroy).and_return(false)
        delete :destroy, params: construct_params({ "#{module_name}_id": @test_obj.display_id, id: pf_table_name, type: "itil_#{module_name}s" })[:params]
        expect(response).to have_http_status(500)
      end
    end
  end
end

RSpec.shared_examples 'itil_tabs' do |module_name:|
  # tabs API testcase starts.
  describe "#tabs - #{module_name}" do
    context 'private' do
      before(:each) do
        stub_private_api
      end

      before(:each) do
        allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
      end

      context 'should verify tab response data with' do
        it "invalid #{module_name}" do
          get :tabs, params: { id: Time.now.to_i, type: "#{module_name.upcase}" }, format: :json
          expect(response).to have_http_status(404)
        end

        it 'empty count response' do
          get :tabs, params: { id: send("#{module_name}").display_id, type: "#{module_name.upcase}" }, format: :json
          expect(JSON.parse(response.body)).to match_json_expression(tabs_response(send("#{module_name}")))
        end

        it 'notes' do
          create_itil_note(notable_id: send("#{module_name}").id, notable_type: send("#{module_name}").class.name)
          get :tabs, params: { id: send("#{module_name}").display_id, type: "#{module_name.upcase}" }, format: :json
          expect(JSON.parse(response.body)).to match_json_expression(tabs_response(send("#{module_name}")))
        end

        it 'tasks' do
          create_task({taskable_id: send("#{module_name}").id, taskable_type: send("#{module_name}").class.name})
          get :tabs, params: { id: send("#{module_name}").display_id, type: "#{module_name.upcase}" }, format: :json
          expect(JSON.parse(response.body)).to match_json_expression(tabs_response(send("#{module_name}")))
        end

        it 'assets' do
          create_cmdb_request(item: create_config_item, requestable: send("#{module_name}"))
          get :tabs, params: { id: send("#{module_name}").display_id, type: "#{module_name.upcase}", version: 'private' }, format: :json
          expect(JSON.parse(response.body)).to match_json_expression(tabs_response(send("#{module_name}")))
        end

        context 'inventory_and_services' do
          before_all do
            Account.current.enable_itam_powered_from_device42!
            Account.current.features.hardware_asset_management.create
          end

          after(:all) do
            Account.current.clear_itam_powered_from_device42!
            Account.current.features.hardware_asset_management.destroy
          end

          it 'should verify tab response data with inventory_and_services' do
            get :tabs, params: { id: send("#{module_name}").display_id, type: "#{module_name.upcase}", version: 'private' }, format: :json
            assert_response 200
            expect(parsed_response.to_s).to include('inventory_and_services')
            expect(parsed_response).to match_json_expression(tabs_response(send("#{module_name}")))
          end
        end
      end

      context '#feature' do
        it 'should verify tab response data if asset feature is not present' do
          @account.remove_feature(:cmdb)
          get :tabs, params: { id: send("#{module_name}").display_id, type: "#{module_name.upcase}" }, format: :json
          expect(JSON.parse(response.body)).to match_json_expression(tabs_response(send("#{module_name}")))
        ensure
          @account.add_feature(:cmdb)
        end
      end

      context '#privilege' do
        it 'should not list the tabs data if user is restricted' do
          agent = create_dummy_customer
          log_in(agent)
          allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
          custom_role = create_role({ name: 'Restricted change role', privilege_list: user.abilities - ["view_#{module_name}s".to_sym] } )
          restricted_user = add_agent(@account, { role_ids: ["#{custom_role.id}"], privileges: custom_role.privileges })
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
          get :tabs, params: { id: send("#{module_name}").display_id, type: "#{module_name.upcase}", workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
          expect(response).to have_http_status(403)
        end
      end
    end
  end
  # tabs API testcase ends.
end

RSpec.shared_examples 'itil_assets' do |module_name:|
  describe "#index, #associate, #detach - #{module_name}" do
    context 'invalid' do
      context 'cmdb / itil_modules feature verification' do
        before(:each) do
          allow_any_instance_of(Account).to receive(:has_features?).and_return(false)
        end

        it 'should fail feature is not present - associate' do
          put :associate, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" })[:params]
          expect(response).to have_http_status(403)
          expect(JSON.parse(response.body)['message']).to be_eql('The Itil Modules,Cmdb feature(s) is/are not supported in your plan. Please upgrade your account to use it.')
        end

        it 'should fail feature is not present - detach' do
          put :detach, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" })[:params]
          expect(response).to have_http_status(403)
          expect(JSON.parse(response.body)['message']).to be_eql('The Itil Modules,Cmdb feature(s) is/are not supported in your plan. Please upgrade your account to use it.')
        end

        it 'should fail feature is not present - index' do
          get :index, params: controller_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" })[:params]
          expect(response).to have_http_status(403)
          expect(JSON.parse(response.body)['message']).to be_eql('The Itil Modules,Cmdb feature(s) is/are not supported in your plan. Please upgrade your account to use it.')
        end
      end

      context 'module permission' do
        before(:each) do
          custom_role = create_role({ name: 'Restricted problem role', privilege_list: user.abilities - ["view_#{module_name}s".to_sym, "create_#{module_name}s".to_sym, "edit_#{module_name}s".to_sym] } )
          restricted_user = add_agent(@account, { role_ids: ["#{custom_role.id}"], privileges: custom_role.privileges })
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
        end
        [:associate, :detach].each do |action|
          it "should verify item has permission to - #{action}" do
            put :"#{action}", params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" })[:params]
            expect(response).to have_http_status(403)
          end
        end

        it 'should verify item has permission to list assets' do
          get :index, params: controller_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" })[:params]
          expect(response).to have_http_status(403)
        end
      end

      context 'asset permission' do
        before(:each) do
          Workspace.primary_workspace.make_current
          custom_role = create_role({ name: "Restricted #{module_name} role", privilege_list: user.abilities - [:view_ci] } )
          ws_info = {
            workspace_info: [
              { workspace_id: Workspace.current.display_id, observer_of: [], member_of: [], roles: [{ role_id: custom_role.id}] }
            ]
          }
          restricted_user = add_test_esm_agent(@account, ws_info)
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
        end
        [:associate, :detach].each do |action|
          it "should verify item has permission to - #{action}" do
            put :"#{action}", params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" })[:params]
            expect(response).to have_http_status(403)
          end
        end

        it "should list assets if user doesn't have view ci access" do
          get :index, params: controller_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" })[:params]
          expect(response).to have_http_status(403)
        end
      end

      context 'When itam powered from device42 flag is enabled' do
        before do
          allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
        end

        it 'should throw 404 for index' do
          get :index, params: controller_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" })[:params]
          expect(response).to have_http_status(404)
        end

        [:associate, :detach].each do |action|
          it "should throw 404 for #{action}" do
            put :"#{action}", params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" })[:params]
            expect(response).to have_http_status(404)
          end
        end
      end
    end
  end

  describe "#index - #{module_name}" do
    context 'private' do
      it 'should list configs items' do
        ci = create_config_item
        send("#{module_name}").update(strong_params(cmdb_requests_attributes: { item_ids: "#{ci.id}"}))
        get :index, params: controller_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" })[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to match_json_expression(cmdb_requests_index_pattern(cmdb_requests: send("#{module_name}").cmdb_requests))
      end

      it 'should list config items with more than 30' do
        cis = (0..105).inject([]) { |result| result << create_config_item }
        send("#{module_name}").update(strong_params(cmdb_requests_attributes: { item_ids: "#{cis.map(&:id).join(',')}" }))
        get :index, params: controller_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" })[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to match_json_expression(cmdb_requests_index_pattern(cmdb_requests: send("#{module_name}").cmdb_requests))
      end

      it "should list assets if user has view #{module_name} access" do
        custom_role = create_role({ name: 'Restricted problem role', privilege_list: user.abilities - ["delete_#{module_name}s".to_sym, "create_#{module_name}s".to_sym, "edit_#{module_name}s".to_sym, :view_ci] } )
        restricted_user = add_agent(@account, { role_ids: ["#{custom_role.id}"], privileges: custom_role.privileges })
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
        get :index, params: controller_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" })[:params]
        expect(response).to have_http_status(403)
      end

      it "should fail if invalid #{module_name} sent" do
        get :index, params: controller_params({ "#{module_name}_id": Time.now.to_i, type: "itil_#{module_name}s" })[:params]
        expect(response).to have_http_status(404)
      end
    end
  end

  describe "#associate - #{module_name}" do
    context 'private' do
      context 'valid' do
        it 'should assign config items' do
          ci = create_config_item
          put :associate, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" }, { item_ids: [ci.display_id] })[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(send("#{module_name}").cmdb_requests.first.item_id).to be_eql(ci.id)
          expect(JSON.parse(response.body)).to match_json_expression(cmdb_requests_index_pattern(cmdb_requests: send("#{module_name}").cmdb_requests))
        end

        it 'should assign multiple config items' do
          ci = create_config_item
          ci_two = create_config_item
          put :associate, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" }, { item_ids: [ci.display_id, ci_two.display_id] })[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(send("#{module_name}").cmdb_requests.length).to be_eql(2)
          expect(JSON.parse(response.body)).to match_json_expression(cmdb_requests_index_pattern(cmdb_requests: send("#{module_name}").cmdb_requests))
        end

        it 'should assign config items and list already assoicated cmdb items in response' do
          ci = create_config_item
          send("#{module_name}").update(strong_params(cmdb_requests_attributes: { item_ids: "#{ci.id}"}))
          put :associate, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" }, { item_ids: [create_config_item.display_id] })[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          send("#{module_name}").reload
          expect(JSON.parse(response.body)).to match_json_expression(cmdb_requests_index_pattern(cmdb_requests: send("#{module_name}").cmdb_requests))
        end
      end

      context 'invalid' do
        it 'should fail if item_ids not passed' do
          put :associate, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" })[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('item_ids', nil, append_msg: 'This field cannot be empty', code: :missing_field)])
        end

        it 'should fail if item_ids passed as string' do
          put :associate, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" }, { item_ids: 'invalid_string' } )[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('item_ids', nil, append_msg: 'The value provided is of type String.It should be of type Array', code: :datatype_mismatch)])
        end

        it 'should fail if item_ids passed as integer' do
          put :associate, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" }, { item_ids: Time.now.to_i } )[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('item_ids', nil, append_msg: 'The value provided is of type Integer.It should be of type Array', code: :datatype_mismatch)])
        end

        it 'should verify item_ids has valid and invalid assets are sent' do
          put :associate, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" }, { item_ids: [create_config_item.display_id, Time.now.to_i] })[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('item_ids', nil, append_msg: 'invalid_item_ids', code: :invalid_value)])
        end

        it 'should fails item_ids has invalid assets' do
          put :associate, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" }, { item_ids: [Time.now.to_i] })[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('item_ids', nil, append_msg: 'invalid_item_ids', code: :invalid_value)])
        end

        it 'should verify if item_ids has already associated assets are sent' do
          ci = create_config_item
          send("#{module_name}").update(strong_params(cmdb_requests_attributes: { item_ids: "#{ci.id}"}))
          put :associate, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" }, { item_ids: [ci.display_id] })[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('item_ids', nil, append_msg: 'invalid_item_ids', code: :invalid_value)])
        end

        it "should fail if invalid #{module_name} sent" do
          put :associate, params: construct_params({ "#{module_name}_id": Time.now.to_i, type: "itil_#{module_name}s" })[:params]
          expect(response).to have_http_status(404)
        end

        it 'should fail if invalid params sent' do
          put :associate, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" }, { invalid_item_ids: [Time.zone.now.to_i] })[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('invalid_item_ids', nil, append_msg: 'Unexpected/invalid field in request', code: :invalid_field)])
        end
      end
    end
  end

  describe "#detach - #{module_name}" do
    context 'private' do
      context 'valid' do
        it 'should detach config item' do
          ci = create_config_item
          send("#{module_name}").update(strong_params(cmdb_requests_attributes: { item_ids: "#{ci.id}"}))
          put :detach, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" }, { cmdb_request_id: send("#{module_name}").cmdb_requests.first.id })[:params]
          expect(response).to have_http_status(204)
          send("#{module_name}").reload
          expect(send("#{module_name}").cmdb_requests.length).to be_eql(0)
        end
      end

      context '#ESM privilege verification' do
        before(:each) do
          allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
          ci_role = create_role({ privilege_list: ["edit_#{module_name}s".to_sym, "view_#{module_name}s".to_sym, :view_ci, :manage_ci, :delete_ci] })
          @accessible_workspace, @inaccessible_workspace = create_workspaces({template_type: 1}), create_workspaces({template_type: 1})
          @another_accessible_workspace = create_workspaces({template_type: 1})
          ws_info = {
            workspace_info: [
              { workspace_id: @accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role.id }] }
            ]
          }
          @esm_agent = add_test_esm_agent(@account, ws_info)
        end

        it "should not detach asset from a #{module_name} if user is not having access to an asset assigned to workspace" do
          ci = create_config_item({ workspace_id: @inaccessible_workspace.display_id })
          mod = send("#{module_name}")
          mod.update(strong_params({ workspace_id: @accessible_workspace.display_id, cmdb_requests_attributes: { item_ids: "#{ci.id}"} }))
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@esm_agent.single_access_token, 'X')
          put :detach, params: construct_params({ "#{module_name}_id": mod.display_id, type: "itil_#{module_name}s" }, { cmdb_request_id: mod.cmdb_requests.first.id })[:params]
          expect(response).to have_http_status(403)
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('cmdb_request_id', nil, append_msg: 'You are not authorized to perform this action.', code: :access_denied)])
        end

        it 'should detach asset from a problem if user is having access to an asset assigned to workspace' do
          ci = create_config_item({ workspace_id: @accessible_workspace.display_id })
          mod = send("#{module_name}")
          mod.update(strong_params({ workspace_id: @accessible_workspace.display_id, cmdb_requests_attributes: { item_ids: "#{ci.id}"} }))
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@esm_agent.single_access_token, 'X')
          put :detach, params: construct_params({ "#{module_name}_id": mod.display_id, type: "itil_#{module_name}s" }, { cmdb_request_id: mod.cmdb_requests.first.id })[:params]
          expect(response).to have_http_status(204)
        end
      end

      context 'invalid' do
        it 'should verify cmdb request has invalid id sent' do
          put :detach, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" }, { cmdb_request_id: Time.now.to_i })[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('cmdb_request_id', nil, append_msg: 'invalid_cmdb_request_id', code: :invalid_value)])
        end

        it 'should fail if cmdb_request_id not passed' do
          put :detach, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" })[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('cmdb_request_id', nil, append_msg: 'This field cannot be empty', code: :missing_field)])
        end

        it 'should fail if cmdb_request_id passed as array' do
          put :detach, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" }, { cmdb_request_id: [Time.now.to_i] })[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('cmdb_request_id', nil, append_msg: 'The value provided is of type Array.It should be of type Integer', code: :datatype_mismatch)])
        end

        it 'should fail if cmdb_request_id passed as string' do
          put :detach, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" }, { cmdb_request_id: 'invalid_string' })[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('cmdb_request_id', nil, append_msg: 'The value provided is of type String.It should be of type Integer', code: :datatype_mismatch)])
        end

        it "should fail if invalid #{module_name} sent" do
          put :detach, params: construct_params({ "#{module_name}_id": Time.now.to_i, type: "itil_#{module_name}s" })[:params]
          expect(response).to have_http_status(404)
        end

        it 'should fail if invalid params sent' do
          put :detach, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" }, { invalid_cmdb_request_id: 'invalid_string' })[:params]
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('invalid_cmdb_request_id', nil, append_msg: 'Unexpected/invalid field in request', code: :invalid_field)])
        end
      end
    end
  end
end

RSpec.shared_examples 'itil_activities_and_export' do |module_name:|
  before(:each) do
    stub_private_api
  end

  after(:each) do
    stub_public_api
  end

  # activities API testcase starts.
  describe '#activities' do
    it "should throw error when invalid #{module_name} sent" do
      get :activities, params: construct_params({ id: Time.now.to_i, type: "#{module_name.upcase}" })[:params]
      expect(response).to have_http_status(404)
    end

    it "should not list activities if user is not having view #{module_name}s privilege" do
      agent = create_dummy_customer
      log_in(agent)
      allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
      custom_role = create_role({ name: "Restricted #{module_name} role", privilege_list: user.abilities - ["view_#{module_name}s".to_sym] } )
      restricted_user = add_agent(@account, { role_ids: ["#{custom_role.id}"], privileges: custom_role.privileges })
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
      get :activities, params: construct_params({ id: send("#{module_name}").display_id, type: "#{module_name.upcase}" })[:params]
      expect(response).to have_http_status(403)
    end

    context 'valid' do
      before(:each) do
        @actor_id = Time.now.to_i
        @name = Faker::Name.name
        @content = "#{Faker::Lorem.words(number: 1).join()}"
        @hypertrail_response = [
          {
              actor: {
                  id: @actor_id,
                  name: @name,
                  type: 0
              },
              timestamp: 1684503963655,
              object: {
                  type: "#{module_name}",
                  id: 1
              },
              account_id: 1234457957500,
              content: @content,
              action: "#{module_name}_update"
          }
        ]
      end

      it 'should show activities' do
        allow_any_instance_of(FreshpipeServices::BaseService).to receive(:from_consumer).and_return(@hypertrail_response)
        get :activities, params: construct_params({ id: send("#{module_name}").display_id, type: "#{module_name.upcase}" })[:params]
        expected_response = { activities:
          [
            {
              actor: { id: @actor_id, name: @name },
              content: @content,
              sub_contents: nil,
              created_at: nil
            }
          ]
        }
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to match_json_expression(expected_response)
      end

      it 'should show activities with start token' do
        start_token = '1710048115504742165'
        display_id = send("#{module_name}").display_id
        allow_any_instance_of(FreshpipeServices::BaseService).to receive(:from_consumer).and_return([@hypertrail_response.last.merge!(start_token: start_token)])
        get :activities, params: construct_params({ id: display_id, type: "#{module_name.upcase}" })[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['next_page_url']).to be_eql("#{request.protocol}#{request.host_with_port}/api/v2/#{module_name}s/#{display_id}/activities?start_token=#{start_token}")
      end
    end
  end
  # activities API testcase ends.

  # export activities API testcase starts.
  describe '#export activities' do
    it "should throw error when invalid #{module_name} sent" do
      get :export_activities, params: construct_params({ id: Time.now.to_i, type: "#{module_name.upcase}" })[:params]
      expect(response).to have_http_status(404)
    end

    it "should export activities when valid #{module_name}s sent" do
      Sidekiq::Testing.disable! do
        export_queue = Sidekiq::Queue.new('module_export')
        initial_size = export_queue.size
        get :export_activities, params: construct_params({ id: send("#{module_name}").display_id, type: "#{module_name.upcase}" })[:params]
        expect(response).to have_http_status(202)
        expect(initial_size + 1).to be_eql(Sidekiq::Queue.new('module_export').size)
      end
    end
  end
  # export activities API testcase ends.
end

RSpec.shared_examples 'api_bulk_actions' do |module_name:|
  describe '#bulk actions' do
    before(:each) do
      stub_private_api
    end

    let(:itil_table_name) do
      (module_name == :change) ? 'itil_changes' : "#{module_name}s"
    end

    # delete_forever API testcase starts.
    context '#delete_forever' do
      context 'private' do
        context '#valid scenario' do
          it "should delete forever with single #{module_name} id as integer" do
            Sidekiq::Worker.clear_all
            module_obj = safe_send("create_#{module_name}")
            module_obj.update(deleted: true)
            Sidekiq::Testing.fake! do
              delete :delete_forever, params: controller_params(ids: module_obj.display_id, type: module_name.upcase)[:params]
            end
            assert_response 202
            expect(Sidekiq::Queues.jobs_by_queue['clear_account_data'].size == 1)
            expect(module_obj.reload.trashed).to(be_truthy)
          end

          it "should delete forever with single #{module_name} id as string" do
            Sidekiq::Worker.clear_all
            module_obj = safe_send("create_#{module_name}")
            module_obj.update(deleted: true)
            Sidekiq::Testing.fake! do
              delete :delete_forever, params: controller_params(ids: "#{module_obj.display_id}", type: module_name.upcase)[:params]
            end
            assert_response 202
            expect(Sidekiq::Queues.jobs_by_queue['clear_account_data'].size == 1)
            expect(module_obj.reload.trashed).to(be_truthy)
          end

          it "should delete forever with multiple #{module_name} ids" do
            Sidekiq::Worker.clear_all
            module_obj1 = safe_send("create_#{module_name}")
            module_obj1.update(deleted: true)
            module_obj2 = safe_send("create_#{module_name}")
            module_obj2.update(deleted: true)
            Sidekiq::Testing.fake! do
              delete :delete_forever, params: controller_params(ids: "#{module_obj1.display_id},#{module_obj2.display_id}", type: module_name.upcase)[:params]
            end
            assert_response 202
            expect(Sidekiq::Queues.jobs_by_queue['clear_account_data'].size == 1)
            expect(module_obj1.reload.trashed).to(be_truthy)
            expect(module_obj2.reload.trashed).to(be_truthy)
          end
        end

        context '#invalid scenarios' do
          it "should not delete forever #{module_name} if ids are not passed" do
            delete :delete_forever, params: controller_params(type: module_name.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ids', :missing_field, code: :missing_field)])
          end

          it "should not delete forever #{module_name} if id is passed" do
            delete :delete_forever, params: controller_params(id: '10,11,12', type: module_name.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ids', :missing_field, code: :missing_field)])
          end

          it "should not delete forever #{module_name} if ids is nil" do
            delete :delete_forever, params: controller_params(ids: nil, type: module_name.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ids', :blank, code: :invalid_value)])
          end

          it "should not delete forever #{module_name} if invalid ids format(string) is sent" do
            delete :delete_forever, params: controller_params(ids: 'as,dd1', type: module_name.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern_with_nested_field('ids', [0], :datatype_mismatch, expected_data_type: 'Positive Integer', code: :invalid_value)])
          end

          it "should not delete forever #{module_name} if ids values with an array max count" do
            delete :delete_forever, params: controller_params(ids: [*1..31].join(','), type: module_name.upcase)[:params]
            if module_name == :problem
              assert_response 400
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ids', 'Bulk Actions cannot be applied on more than 30 items', code: :invalid_value)])
            else
              assert_response 202
            end
          end
        end

        context '#privilege' do
          it "should not delete forever #{module_name} if agent dont have access" do
            agent = create_dummy_customer
            log_in(agent)
            allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
            module_obj = safe_send("create_#{module_name}")
            Sidekiq::Worker.clear_all
            custom_role_without_permission = create_role({ name: "Restricted #{module_name} role", privilege_list: [:view_tickets] } )
            restricted_agent = add_agent(@account, { role_ids: ["#{custom_role_without_permission.id}"], privileges: custom_role_without_permission.privileges })
            @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
            Sidekiq::Testing.fake! do
              delete :delete_forever, params: controller_params(ids: module_obj.display_id, type: module_name.upcase)[:params]
            end
            assert_response 403
            expect(Sidekiq::Queues.jobs_by_queue['clear_account_data'].size == 0)
          ensure
            restricted_agent.destroy
            custom_role_without_permission.destroy
          end
        end
      end
    end
    # delete_forever API testcase ends.

    # empty_trash API testcase starts.
    context '#empty_trash' do
      context 'private' do
        context '#valid scenario' do
          it "should enqueue empty trash job for #{module_name}" do
            Sidekiq::Worker.clear_all
            Sidekiq::Testing.fake! do
              delete :empty_trash, params: controller_params(type: module_name.upcase)[:params]
            end
            assert_response 202
            expect(Sidekiq::Queues.jobs_by_queue['clear_account_data'].size == 1)
          end

          it "should empty trash if #{module_name}s are in deleted state" do
            module_obj_ids = []
            5.times do
              module_obj = safe_send("create_#{module_name}")
              module_obj.update(deleted: true)
              module_obj_ids << module_obj.display_id
            end
            Sidekiq::Worker.clear_all
            Sidekiq::Testing.inline! do
              delete :empty_trash, params: controller_params(type: module_name.upcase)[:params]
            end
            assert_response 202
            expect(Sidekiq::Queues.jobs_by_queue['clear_account_data'].size == 0)
            module_objs = @account.safe_send(itil_table_name).where(display_id: module_obj_ids)
            expect(module_objs).to be_empty
          end
        end

        context '#invalid scenario' do
          it "should not empty trash if #{module_name}s are not in deleted state" do
            module_obj_ids = []
            5.times do
              module_obj = safe_send("create_#{module_name}")
              module_obj_ids << module_obj.display_id
            end
            Sidekiq::Worker.clear_all
            Sidekiq::Testing.inline! do
              delete :empty_trash, params: controller_params(type: module_name.upcase)[:params]
            end
            assert_response 202
            expect(Sidekiq::Queues.jobs_by_queue['clear_account_data'].size == 0)
            module_objs = @account.safe_send(itil_table_name).where(display_id: module_obj_ids)
            expect(module_objs.size).to be_eql(module_obj_ids.size)
          end
        end

        context '#privilege' do
          it "should not empty trash if agent dont have #{module_name} access" do
            agent = create_dummy_customer
            log_in(agent)
            allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
            Sidekiq::Worker.clear_all
            custom_role_without_permission = create_role({ name: "Restricted #{module_name} role", privilege_list: [:view_tickets] } )
            restricted_agent = add_agent(@account, { role_ids: ["#{custom_role_without_permission.id}"], privileges: custom_role_without_permission.privileges })
            @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
            Sidekiq::Testing.fake! do
              delete :empty_trash, params: controller_params(type: module_name.upcase)[:params]
            end
            assert_response 403
            expect(Sidekiq::Queues.jobs_by_queue['clear_account_data'].size == 0)
          ensure
            restricted_agent.destroy
            custom_role_without_permission.destroy
          end
        end
      end
    end
    # empty_trash API testcase ends.

    # delete_multiple API testcase starts.
    context '#delete_multiple' do
      context 'private' do
        context '#valid scenario' do
          it "should delete single #{module_name}" do
            module_obj = safe_send("create_#{module_name}")
            delete :delete_multiple, params: controller_params(ids: module_obj.display_id, type: module_name.upcase)[:params]
            assert_response 204, response.body
          end

          it "should delete multiple #{module_name}" do
            module_obj_ids = []
            5.times do
              module_obj = safe_send("create_#{module_name}")
              module_obj_ids << module_obj.display_id
            end
            delete :delete_multiple, params: controller_params(ids: module_obj_ids.join(','), type: module_name.upcase)[:params]
            assert_response 204, response.body
          end

          it "should delete multiple #{module_name} with partial success" do
            module_obj1 = safe_send("create_#{module_name}")
            module_obj2 = safe_send("create_#{module_name}")
            module_obj3 = Time.now.to_i
            delete :delete_multiple, params: controller_params(ids: "#{module_obj1.display_id}, #{module_obj2.display_id}, #{module_obj3}", type: module_name.upcase)[:params]
            assert_response 207
          end

          it "should not delete multiple #{module_name} due to update failure" do
            module_obj1 = safe_send("create_#{module_name}")
            module_obj2 = safe_send("create_#{module_name}")
            allow_any_instance_of("Itil::#{module_name.capitalize}".constantize).to receive(:update).and_return(false)
            delete :delete_multiple, params: controller_params(ids: "#{module_obj1.display_id}, #{module_obj2.display_id}" , type: module_name.upcase)[:params]
            if module_name == :problem
              assert_response 207
            else
              assert_response 204, response.body
            end
          end
        end

        context '#invalid scenario' do
          it "should not delete #{module_name} if ids are not passed" do
            delete :delete_multiple, params: controller_params(type: module_name.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ids', :missing_field, code: :missing_field)])
          end

          it "should not delete #{module_name} if id is passed" do
            delete :delete_multiple, params: controller_params(id: '10,11,12', type: module_name.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ids', :missing_field, code: :missing_field)])
          end

          it "should not delete #{module_name} if ids is nil" do
            delete :delete_multiple, params: controller_params(ids: nil, type: module_name.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ids', :blank, code: :invalid_value)])
          end

          it "should not delete #{module_name} if invalid ids format(string) is sent" do
            delete :delete_multiple, params: controller_params(ids: 'as,dd', type: module_name.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern_with_nested_field('ids', [0], :datatype_mismatch, expected_data_type: 'Positive Integer', code: :invalid_value)])
          end

          it "should not delete #{module_name} if ids values with an array max count" do
            delete :delete_multiple, params: controller_params(ids: [*1..31].join(','), type: module_name.upcase)[:params]
            if module_name == :problem
              assert_response 400
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ids', 'Bulk Actions cannot be applied on more than 30 items', code: :invalid_value)])
            else
              assert_response 207
            end
          end
        end

        context '#privilege' do
          it "should not delete #{module_name} if agent dont have access" do
            agent = create_dummy_customer
            log_in(agent)
            allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
            module_obj = safe_send("create_#{module_name}")
            custom_role_without_permission = create_role({ name: "Restricted #{module_name} role", privilege_list: [:view_tickets] } )
            restricted_agent = add_agent(@account, { role_ids: ["#{custom_role_without_permission.id}"], privileges: custom_role_without_permission.privileges })
            @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
            delete :delete_multiple, params: controller_params(ids: module_obj.display_id, type: module_name.upcase)[:params]
            assert_response 403
          ensure
            restricted_agent.destroy
            custom_role_without_permission.destroy
          end
        end
      end
    end
    # delete_multiple API testcase ends.

    # restore_multiple API testcase starts.
    context '#restore_multiple' do
      context 'private' do
        context '#valid scenario' do
          it "should restore single #{module_name}" do
            module_obj = safe_send("create_#{module_name}")
            module_obj.update(deleted: true)
            put :restore_multiple, params: construct_params({ ids: [module_obj.display_id], type: module_name.to_s.upcase })[:params]
            assert_response 204, response.body
          end

          it "should restore multiple #{module_name}" do
            module_obj_ids = []
            5.times do
              module_obj = safe_send("create_#{module_name}")
              module_obj.update(deleted: true)
              module_obj_ids << module_obj.display_id
            end
            put :restore_multiple, params: construct_params({ ids: module_obj_ids, type: module_name.to_s.upcase })[:params]
            assert_response 204, response.body
          end

          it "should restore multiple #{module_name} with partial success" do
            module_obj1 = safe_send("create_#{module_name}")
            module_obj1.update(deleted: true)
            module_obj2 = safe_send("create_#{module_name}")
            module_obj2.update(deleted: true)
            module_obj3 = Time.now.to_i
            put :restore_multiple, params: construct_params(ids: [module_obj1.display_id, module_obj2.display_id, module_obj3], type: module_name.to_s.upcase)[:params]
            assert_response 207
          end

          it "should not restore multiple #{module_name} due to update failure" do
            module_obj1 = safe_send("create_#{module_name}")
            module_obj1.update(deleted: true)
            module_obj2 = safe_send("create_#{module_name}")
            module_obj2.update(deleted: true)
            allow_any_instance_of("Itil::#{module_name.capitalize}".constantize).to receive(:update).and_return(false)
            put :restore_multiple, params: construct_params(ids: [module_obj1.display_id, module_obj2.display_id], type: module_name.to_s.upcase)[:params]
            if module_name == :problem
              assert_response 207
            else
              assert_response 204, response.body
            end
          end
        end

        context '#invalid scenario' do
          it "should not restore #{module_name} if ids are not passed" do
            put :restore_multiple, params: construct_params(type: module_name.to_s.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ids', :missing_field, code: :missing_field)])
          end

          it "should not restore #{module_name} if id is passed" do
            put :restore_multiple, params: construct_params(id: '10,11,12', type: module_name.to_s.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('id', :invalid_field)])
          end

          it "should not restore #{module_name} if ids is nil" do
            put :restore_multiple, params: construct_params(ids: nil, type: module_name.to_s.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ids', :blank, code: :invalid_value)])
          end

          it "should not restore #{module_name} if invalid ids format(string) is sent" do
            put :restore_multiple, params: construct_params(ids: '78798a', type: module_name.to_s.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ids', :datatype_mismatch, expected_data_type: Array, prepend_msg: :input_received, given_data_type: String)])
          end

          it "should not restore #{module_name} if ids values with an array max count" do
            put :restore_multiple, params: construct_params(ids: [*1..31], type: module_name.to_s.upcase)[:params]
            if module_name == :problem
              assert_response 400
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ids', 'Bulk Actions cannot be applied on more than 30 items', code: :invalid_value)])
            else
              assert_response 207
            end
          end
        end

        context '#privilege' do
          it "should not restore #{module_name} if agent dont have access" do
            agent = create_dummy_customer
            log_in(agent)
            allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
            module_obj = safe_send("create_#{module_name}")
            module_obj.update(deleted: true)
            custom_role_without_permission = create_role({ name: "Restricted #{module_name} role", privilege_list: [:view_tickets] } )
            restricted_agent = add_agent(@account, { role_ids: ["#{custom_role_without_permission.id}"], privileges: custom_role_without_permission.privileges })
            @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
            put :restore_multiple, params: construct_params(ids: [module_obj.display_id], type: module_name.to_s.upcase)[:params]
            assert_response 403
            expect(module_obj.reload.deleted).to(be_truthy)
          end
        end
      end
    end
    # restore_multiple API testcase ends.

    # assign_multiple API testcase starts.
    context '#assign_multiple' do
      context 'private' do
        context '#valid scenario' do
          it "should assign single #{module_name}" do
            module_obj = safe_send("create_#{module_name}")
            agent = user
            group = create_group_with_agents(@account, agent_list: [agent.id])
            workspace = @account.workspaces.create({display_id: module_obj.workspace_id, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr]})
            agent.workspace_privileges.create(workspace_id: workspace.display_id)
            put :assign_multiple, params: construct_params(ids: [module_obj.display_id], group_id: group.id, owner_id: agent.id, type: module_name.to_s.upcase)[:params]
            assert_response 204, response.body
          end

          it "should assign multiple #{module_name}" do
            module_obj_ids = []
            5.times do
              module_obj = safe_send("create_#{module_name}")
              module_obj_ids << module_obj.display_id
            end
            agent = user
            group = create_group_with_agents(@account, agent_list: [agent.id])
            workspace = @account.workspaces.create({display_id: 2, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr]})
            agent.workspace_privileges.create(workspace_id: workspace.display_id)
            put :assign_multiple, params: construct_params(ids: module_obj_ids, group_id: group.id, owner_id: agent.id, type: module_name.to_s.upcase)[:params]
            assert_response 204, response.body
          end

          it "should assign multiple #{module_name} with partial success" do
            module_obj1 = safe_send("create_#{module_name}")
            module_obj2 = safe_send("create_#{module_name}")
            module_obj3 = Time.now.to_i
            agent = user
            group = create_group_with_agents(@account, agent_list: [agent.id])
            workspace = @account.workspaces.create({display_id: module_obj1.workspace_id, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr]})
            agent.workspace_privileges.create(workspace_id: workspace.display_id)
            put :assign_multiple, params: construct_params(ids: [module_obj1.display_id, module_obj2.display_id, module_obj3], group_id: group.id, owner_id: agent.id, type: module_name.to_s.upcase)[:params]
            assert_response 207
          end

          it "should assign only agent to #{module_name}" do
            module_obj = safe_send("create_#{module_name}")
            agent = user
            workspace = @account.workspaces.create({display_id: module_obj.workspace_id, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr]})
            agent.workspace_privileges.create(workspace_id: workspace.display_id)
            put :assign_multiple, params: construct_params(ids: [module_obj.display_id], owner_id: agent.id, type: module_name.to_s.upcase)[:params]
            assert_response 204, response.body
          end

          it "should not assign another workspace group and agent to #{module_name}" do
            allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)

            ci_role = create_role({ privilege_list: ["edit_#{module_name}s".to_sym, "view_#{module_name}s".to_sym] })
            @accessible_workspace = create_workspaces({template_type: 1})
            ws_info = {
              workspace_info: [
                { workspace_id: @accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role.id }] }
              ]
            }
            @esm_agent = add_test_esm_agent(@account, ws_info)

            module_obj = safe_send("create_#{module_name}", workspace_id: @accessible_workspace.display_id)
            new_workspace = create_workspace({state: Workspace::WORKSPACE_STATE[:active], primary: false})
            new_group = create_group(@account, workspace_id: new_workspace.display_id)
            user.agent_groups.create(group_id: new_group.id, observer: false, workspace_id: new_workspace.display_id)
            @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@esm_agent.single_access_token, 'X')
            allow_any_instance_of(described_class).to receive(:api_current_user).and_return(@esm_agent)
            put :assign_multiple, params: construct_params(ids: [module_obj.display_id], owner_id: user.id, group_id: new_group.id, type: module_name.to_s.upcase)[:params]
            assert_response 207
            expect(module_obj.reload.owner_id).to(be_nil)
            expect(module_obj.reload.group_id).to(be_nil)
          ensure

          end
        end

        context '#invalid scenario' do
          it "should not assign #{module_name} if ids are not passed" do
            put :assign_multiple, params: construct_params(type: module_name.to_s.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([
              bad_request_error_pattern('ids', :missing_field, code: :missing_field),
              bad_request_error_pattern('owner_id', :missing_field, code: :missing_field)
            ])
          end

          it "should not assign #{module_name} if id is passed" do
            put :assign_multiple, params: construct_params(id: '10,11,12', type: module_name.to_s.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('id', :invalid_field)])
          end

          it "should not assign #{module_name} if ids is nil" do
            put :assign_multiple, params: construct_params(ids: nil, type: module_name.to_s.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([
              bad_request_error_pattern('ids', :blank, code: :invalid_value),
              bad_request_error_pattern('owner_id', :missing_field, code: :missing_field)
            ])
          end

          it "should not assign #{module_name} if invalid ids format(string) is sent" do
            put :assign_multiple, params: construct_params(ids: '78798a', type: module_name.to_s.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([
              bad_request_error_pattern('ids', :datatype_mismatch, expected_data_type: Array, prepend_msg: :input_received, given_data_type: String),
              bad_request_error_pattern('owner_id', :missing_field, code: :missing_field)
            ])
          end

          it "should not assign #{module_name} if agent_id as nil" do
            module_obj = safe_send("create_#{module_name}")
            put :assign_multiple, params: construct_params(ids: [module_obj.display_id], owner_id: nil, type: module_name.to_s.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('owner_id', :blank, code: :invalid_value)])
          end

          it "should not assign #{module_name} if agent is invalid" do
            module_obj = safe_send("create_#{module_name}")
            put :assign_multiple, params: construct_params(ids: [module_obj.display_id], owner_id: Time.now.to_i, type: module_name.to_s.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('owner_id', I18n.t('itil.change.tasks.invalid_agent'), code: :invalid_value)])
          end

          it "should not assign #{module_name} invalid agent if group is already present" do
            group = create_group_with_agents(@account, agent_list: [user.id])
            module_obj = safe_send("create_#{module_name}", {}, group)
            put :assign_multiple, params: construct_params(ids: [module_obj.display_id], owner_id: @agent.id, type: module_name.to_s.upcase)[:params]
            assert_response 207
            response_hash = JSON.parse(response.body)
            assert_equal response_hash['errors'][0]['ids'], [module_obj.display_id]
            assert_equal response_hash['errors'][0]['code'], 'violated_agent_groups_items'
          end

          it "should not assign #{module_name} if agent-group is invalid" do
            module_obj = safe_send("create_#{module_name}")
            put :assign_multiple, params: construct_params(ids: [module_obj.display_id], owner_id: Time.now.to_i, group_id: Time.now.to_i, type: module_name.to_s.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([
              bad_request_error_pattern('owner_id', I18n.t('itil.change.tasks.invalid_agent'), code: :invalid_value),
              bad_request_error_pattern('group_id', I18n.t('cmdb.contract.invalid_group_id'), code: :invalid_value),
              bad_request_error_pattern('owner_group_id', I18n.t('cmdb.import.errors.agent_group_mismatch'), code: :invalid_value)
            ])
          end

          it "should not assign #{module_name} if ids values with an array max count" do
            put :assign_multiple, params: construct_params(ids: [*1..31], owner_id: Time.now.to_i, type: module_name.to_s.upcase)[:params]
            assert_response 400
          end

          it "should throw error when owner has no access to #{module_name} - multi ws case" do
            begin
              ci_role = create_role({ privilege_list: [:edit_problems, :view_problems, :edit_changes, :view_changes, :edit_releases, :view_releases] })
              @ws1 = create_workspaces({template_type: 1})
              @ws2 = create_workspaces({template_type: 1})
              ws_info = {
                workspace_info: [
                  { workspace_id: @ws1.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role.id }] },
                  { workspace_id: @ws2.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role.id }] }
                ]
              }
              @agent_in_both_ws = add_test_esm_agent(@account, ws_info)
              ws2_info = {
                workspace_info: [
                  { workspace_id: @ws1.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role.id }] }
                ]
              }
              @agent_in_ws2 = add_test_esm_agent(@account, ws2_info)
              allow_any_instance_of(described_class).to receive(:api_current_user).and_return(@agent_in_both_ws)
              ch = safe_send("create_#{module_name}", workspace_id: @ws2.display_id)
              put :assign_multiple, params: construct_params(ids: [ch.display_id], owner_id: @agent_in_ws2.id, type: module_name.to_s.upcase)[:params]
              assert_response 207
              result = JSON.parse(response.body)
              expect(result['errors'][0]['ids']).to be_eql([ch.display_id])
              expect(result['errors'][0]['code']).to be_eql('workspace_configurations_violated')
            end
          ensure
            @ws1.destroy
            @ws2.destroy
            @agent_in_both_ws.destroy
            @agent_in_ws2.destroy
          end
        end

        context '#privilege' do
          it "should not assign #{module_name} if agent dont have access" do
            agent = create_dummy_customer
            log_in(agent)
            allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
            module_obj = safe_send("create_#{module_name}")
            custom_role_without_premission = create_role({ name: "Restricted #{module_name} role", privilege_list: [:view_tickets] } )
            restricted_agent = add_agent(@account, { role_ids: ["#{custom_role_without_premission.id}"], privileges: custom_role_without_premission.privileges })
            @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
            put :assign_multiple, params: construct_params(ids: [module_obj.display_id], responder_id: user.id, type: module_name.to_s.upcase)[:params]
            assert_response 403
          end
        end
      end
    end
    # assign_multiple API testcase ends.

    # pick_up API testcase starts.
    context '#pick_up' do
      context 'private' do
        context '#valid scenario' do
          it "should pickup single #{module_name}" do
            module_obj = safe_send("create_#{module_name}")
            workspace = @account.workspaces.create({display_id: module_obj.workspace_id, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr]})
            @agent.workspace_privileges.create(workspace_id: workspace.display_id)
            put :pick_up, params: construct_params(ids: [module_obj.display_id], type: module_name.to_s.upcase)[:params]
            assert_response 204, response.body
          end

          it "should pickup multiple #{module_name}" do
            module_obj_ids = []
            5.times do
              module_obj = safe_send("create_#{module_name}")
              module_obj_ids << module_obj.display_id
            end
            workspace = @account.workspaces.create({display_id: 2, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr]})
            @agent.workspace_privileges.create(workspace_id: workspace.display_id)
            put :pick_up, params: construct_params(ids: module_obj_ids, type: module_name.to_s.upcase)[:params]
            assert_response 204, response.body
          end

          it "should pickup #{module_name} with partial success" do
            module_obj1 = safe_send("create_#{module_name}")
            module_obj2 = safe_send("create_#{module_name}")
            module_obj3 = Time.now.to_i
            workspace = @account.workspaces.create({display_id: module_obj1.workspace_id, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr]})
            @agent.workspace_privileges.create(workspace_id: workspace.display_id)
            put :pick_up, params: construct_params(ids: [module_obj1.display_id, module_obj2.display_id, module_obj3], type: module_name.to_s.upcase)[:params]
            assert_response 207
            response_hash = JSON.parse(response.body)
            assert_equal response_hash['errors'][0]['ids'], [module_obj3]
            assert_equal response_hash['errors'][0]['code'], 'access_denied'
          end
        end

        context '#invalid scenario' do
          it "should not pickup #{module_name} if ids are not passed" do
            put :pick_up, params: construct_params(type: module_name.to_s.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ids', :missing_field, code: :missing_field)])
          end

          it "should not pickup #{module_name} if id is passed" do
            put :pick_up, params: construct_params(id: '10,11,12', type: module_name.to_s.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('id', :invalid_field)])
          end

          it "should not pickup #{module_name} if ids is nil" do
            put :pick_up, params: construct_params(ids: nil, type: module_name.to_s.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ids', :blank, code: :invalid_value)])
          end

          it "should not pickup #{module_name} if invalid ids format(string) is sent" do
            put :pick_up, params: construct_params(ids: '78798a', type: module_name.to_s.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ids', :datatype_mismatch, expected_data_type: Array, prepend_msg: :input_received, given_data_type: String)])
          end

          it "should not pickup #{module_name} if ids values with an array max count" do
            put :pick_up, params: construct_params(ids: [*1..31], type: module_name.to_s.upcase)[:params]
            if module_name == :problem
              assert_response 400
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ids', 'Bulk Actions cannot be applied on more than 30 items', code: :invalid_value)])
            else
              assert_response 207
            end
          end
        end

        context '#privilege' do
          it "should not pickup #{module_name} if agent dont have access" do
            agent = create_dummy_customer
            log_in(agent)
            allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
            module_obj = safe_send("create_#{module_name}")
            custom_role_without_permission = create_role({ name: "Restricted #{module_name} role", privilege_list: [:view_tickets] } )
            restricted_agent = add_agent(@account, { role_ids: ["#{custom_role_without_permission.id}"], privileges: custom_role_without_permission.privileges })
            @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
            put :pick_up, params: construct_params(ids: [module_obj.display_id], responder_id: user.id, type: module_name.to_s.upcase)[:params]
            assert_response 403
          end
        end
      end
    end
    # pick_up API testcase ends.

    # move_workspace API testcase starts.
    context '#move_workspace' do
      context 'private' do
        before(:each) do
          enable_move_ws_checks
          move_ws_values
          # move_ws requires agent with @accessible_workspace; some consumers (e.g. change) use
          # a different agent for other bulk actions. Override to @agent for move_ws.
          log_in(@agent)
          allow_any_instance_of(described_class).to receive(:api_current_user).and_return(@agent)
        end

        after(:each) do
          disable_move_ws_checks
          destroy_move_ws_values
        end

        def get_move_module_obj(module_name)
          if module_name.eql?(:problem)
            @move_problem
          elsif module_name.eql?(:change)
            @move_change
          else
            @move_release
          end
        end

        context '#valid scenario' do
          it "should move single #{module_name} along with agent-group" do
            module_obj = safe_send("create_#{module_name}", { workspace_id: @accessible_workspace.display_id })
            put :move_ws, params: construct_params({ ids: [module_obj.display_id], type: module_name.to_s.upcase }.merge(@move_params))[:params]
            assert_response 204, response.body
          end

          it "should move single #{module_name} along with agent-group with move permission" do
            primary_workspace = Workspace.primary_workspace
            move_role = create_role(name: Faker::Lorem.word, privilege_list: ["create_#{module_name}s" , "move_#{module_name}s"])
            ws_info = {
              workspace_info: [
                { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: move_role.id, role_type: 2  }] }
              ]
            }
            @esm_agent = add_test_esm_agent(@account, ws_info)
            @esm_agent.reload
            @esm_agent.workspace_privileges.reset
            @esm_agent.clear_workspace_privileges_from_cache
            @esm_agent.clear_privileged_workspaces_cache
            # Reload user from DB so this example does not reuse stale User#user_workspaces* / privilege memoization from add_test_esm_agent (workspace_id validation flaked with 400).
            @esm_agent = User.find(@esm_agent.id)
            log_in(@esm_agent)
            allow_any_instance_of(described_class).to receive(:api_current_user).and_return(@esm_agent)
            module_obj = safe_send("create_#{module_name}", { workspace_id: primary_workspace.display_id })
            put :move_ws, params: construct_params({ ids: [module_obj.display_id], type: module_name.to_s.upcase }.merge(@move_params))[:params]
            assert_response 204, response.body
          end

          it "should move multiple #{module_name} along with agent-group" do
            module_obj_ids = []
            5.times do
              module_obj = safe_send("create_#{module_name}", workspace_id: @accessible_workspace.display_id)
              module_obj_ids << module_obj.display_id
            end
            put :move_ws, params: construct_params({ ids: module_obj_ids, type: module_name.to_s.upcase }.merge(@move_params))[:params]
            assert_response 204, response.body
          end

          it "should move #{module_name} with partial success" do
            module_obj1 = safe_send("create_#{module_name}", workspace_id: @accessible_workspace.display_id)
            module_obj2 = safe_send("create_#{module_name}", workspace_id: @accessible_workspace.display_id)
            module_obj3 = Time.now.to_i
            put :move_ws, params: construct_params({ ids: [module_obj1.display_id, module_obj2.display_id, module_obj3], type: module_name.to_s.upcase }.merge(@move_params))[:params]
            assert_response 207
          end

          it "should assign only agent and move #{module_name}" do
            module_obj_ids = []
            5.times do
              module_obj = safe_send("create_#{module_name}", workspace_id: @accessible_workspace.display_id)
              module_obj_ids << module_obj.display_id
            end
            @move_params[:group_id] = nil
            put :move_ws, params: construct_params({ ids: module_obj_ids, type: module_name.to_s.upcase }.merge(@move_params))[:params]
            assert_response 204, response.body
          end

          it "should assign only group and move #{module_name}" do
            module_obj_ids = []
            5.times do
              module_obj = safe_send("create_#{module_name}", workspace_id: @accessible_workspace.display_id)
              module_obj_ids << module_obj.display_id
            end
            @move_params[:owner_id] = nil
            put :move_ws, params: construct_params({ ids: module_obj_ids, type: module_name.to_s.upcase }.merge(@move_params))[:params]
            assert_response 204, response.body
          end
        end

        context '#invalid scenario' do
          it "should not move #{module_name} if ids are not passed" do
            put :move_ws, params: construct_params({ type: module_name.to_s.upcase }.merge(@move_params))[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ids', :missing_field, code: :missing_field)])
          end

          it "should not move #{module_name} if id is passed" do
            put :move_ws, params: construct_params({ id: '10,11,12', type: module_name.to_s.upcase }.merge(@move_params))[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('id', :invalid_field)])
          end

          it "should not move #{module_name} if ids is nil" do
            put :move_ws, params: construct_params({ ids: nil, type: module_name.to_s.upcase }.merge(@move_params))[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ids', :blank, code: :invalid_value)])
          end

          it "should not move #{module_name} if invalid ids format(string) is sent" do
            put :move_ws, params: construct_params({ ids: '78798a', type: module_name.to_s.upcase }.merge(@move_params))[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ids', :datatype_mismatch, expected_data_type: Array, prepend_msg: :input_received, given_data_type: String)])
          end

          it "should not move #{module_name} if agent is invalid" do
            module_obj = safe_send("create_#{module_name}")
            @move_params[:group_id] = nil
            @move_params[:owner_id] = Time.now.to_i
            put :move_ws, params: construct_params({ ids: [module_obj.display_id], type: module_name.to_s.upcase }.merge(@move_params))[:params]
            assert_response 400
          end

          it "should not move #{module_name} if group is invalid" do
            module_obj = safe_send("create_#{module_name}")
            @move_params[:group_id] = Time.now.to_i
            @move_params[:owner_id] = nil
            put :move_ws, params: construct_params({ ids: [module_obj.display_id], type: module_name.to_s.upcase }.merge(@move_params))[:params]
            assert_response 400
          end

          it "should not move #{module_name} if agent-group is invalid" do
            module_obj = safe_send("create_#{module_name}")
            @move_params[:owner_id] = Time.now.to_i
            put :move_ws, params: construct_params({ ids: [module_obj.display_id], type: module_name.to_s.upcase }.merge(@move_params))[:params]
            assert_response 400
          end

          it "should not move #{module_name} if ids values with an array max count" do
            put :move_ws, params: construct_params({ ids: [*1..31], type: module_name.to_s.upcase }.merge(@move_params))[:params]
            if module_name == :problem
              assert_response 400
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ids', I18n.t('helpdesk.flash.bulk_action_limit'), code: :invalid_value)])
            else
              assert_response 207
            end
          end
        end

        context '#privilege' do
          it "should not move #{module_name} if agent dont have access" do
            agent = create_dummy_customer
            log_in(agent)
            allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
            module_obj = safe_send("create_#{module_name}")
            custom_role_without_permission = create_role({ name: "Restricted #{module_name} role", privilege_list: [:view_tickets] } )
            restricted_agent = add_agent(@account, { role_ids: ["#{custom_role_without_permission.id}"], privileges: custom_role_without_permission.privileges })
            @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
            put :move_ws, params: construct_params({ ids: [module_obj.display_id], type: module_name.to_s.upcase }.merge(@move_params))[:params]
            assert_response 403
            expect(JSON.parse(response.body)).to match_json_expression(request_error_pattern(:access_denied))
          end
        end

        context '#business rules' do
          if module_name == :change
            it "should validate business rules and throw errors on move workspace of #{module_name}" do
              allow_any_instance_of(Account).to receive(:business_rules_enabled?).and_return(true)
              module_obj = safe_send("create_#{module_name}", { workspace_id: @accessible_workspace.display_id })
              business_rule_with_move = br_with_move_form_actions({module_type: module_name})
              business_rule_with_move[:rule_data][:action_data][:action] << {name: %w(change_agent), property: 'mandate', execute_on: {owner_id: ['move']}}
              business_rule = create_br(business_rule_with_move)
              @move_params.delete(:owner_id) # Removing this to check for BR error as rule has mandate property for agent(owner_id)
              put :move_ws, params: construct_params({ ids: [module_obj.display_id], type: module_name.to_s.upcase }.merge(@move_params))[:params]
              assert_response 207
              response_body = JSON.parse(response.body)
              error_message = response_body['errors'].first
              expect(error_message['code']).to eq('move_business_rules_violated')
              expect(error_message['message']).to eq('1 or more business rules are preventing you from moving tickets.')
              business_rule.destroy
            end

            it "should validate business rules when moving workspace of #{module_name} and return 204" do
              module_obj = safe_send("create_#{module_name}", { workspace_id: @accessible_workspace.display_id })
              business_rule_with_move = br_with_move_form_actions({module_type: module_name})
              business_rule_with_move[:rule_data][:action_data][:action] << {name: %w(change_agent), property: 'mandate', execute_on: {owner_id: ['move']}}
              populate_action = business_rule_with_move[:rule_data][:action_data][:action].find { |a| a[:name] == %w(group_id) && a[:property] == 'populate' }
              populate_action[:values] << @move_params[:group_id] if populate_action
              business_rule = create_br(business_rule_with_move)
              put :move_ws, params: construct_params({ ids: [module_obj.display_id], type: module_name.to_s.upcase }.merge(@move_params))[:params]
              assert_response 204, response.body
              business_rule.destroy
            end

            describe '#validate_business_rules_for_bulk_action' do
              let(:controller) { described_class.new }
              let(:item1) { double('Item', display_id: 1, errors: {}) }
              let(:item2) { double('Item', display_id: 2, errors: { business_rules: {message: 'Business rules violated'}}) }
              let(:cname) { 'move_ws'.to_sym }
              let(:action_name) { 'move_ws' }
              let(:params) do
                {
                  move_ws: { owner_id: 1, group_id: 2 },
                  workspace_id: 3
                }
              end

              before do
                allow(controller).to receive(:params).and_return(params)
                allow(controller).to receive(:cname).and_return(cname)
                allow(controller).to receive(:action_name).and_return(cname)
                controller.instance_variable_set(:@items, [item1, item2])
                controller.instance_variable_set(:@unprivileged_ids, [1])
              end

              it 'validates business rules and updates @failed_ids correctly' do
                allow(controller).to receive(:validate_business_rules).and_return(nil)
                allow(item1).to receive(:errors).and_return({})

                controller.send(:validate_business_rules_for_bulk_action)
                expect(controller.instance_variable_get(:@failed_ids)).to eq([2])
              end

              it 'does not overwrite @failed_ids if already defined' do
                controller.instance_variable_set(:@failed_ids, [1, 2, 3]) # Predefine @failed_ids
                eval('@failed_ids = [] unless defined?(@failed_ids)', controller.instance_eval { binding }) # Execute the code in the controller's context
                expect(controller.instance_variable_get(:@failed_ids)).to eq([1, 2, 3]) # Ensure it remains unchanged
              end
            end
          end
        rescue StandardError => e
          business_rule.destroy if business_rule.present?
          raise e
        end
      end
    end
    # move_workspace API testcase ends.
  end
end

RSpec.shared_examples 'api_quick_actions' do |module_name:|
  describe '#quick_action' do
    context 'should' do

      before(:each) do
        stub_private_api
      end

      before do
        @account.reload
      end

      context "able to update #{module_name}" do
        it 'Priority' do
          module_obj = safe_send("create_#{module_name}")
          put :quick_action, params: construct_params( {id: module_obj.display_id, type: module_name.to_s.upcase}, {assign: 'priority', value: 3})[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body).deep_symbolize_keys[module_name]
          expect(response_hash[:priority]).to be_eql 3
        end

        it 'Group' do
          module_obj = safe_send("create_#{module_name}")
          group = create_group(@account, name: "test group #{Time.zone.now}")
          put :quick_action, params: construct_params( {id: module_obj.display_id, type: module_name.to_s.upcase}, {assign: 'agent_group', value: group.id})[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body).deep_symbolize_keys[module_name]
          expect(response_hash[:group_id]).to be_eql group.id
        end

        it 'Agent' do
          module_obj = safe_send("create_#{module_name}")
          user = add_test_esm_agent
          put :quick_action, params: construct_params( {id: module_obj.display_id, type: module_name.to_s.upcase}, {assign: 'agent_group', sub_value: user.id})[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body).deep_symbolize_keys[module_name]
          expect(response_hash[:agent_id]).to be_eql user.id
        end

        it 'agent_group' do
          allow_any_instance_of(Ticket::TicketQuickUpdateDelegator).to receive(:valid?).and_return(true)
          module_obj = safe_send("create_#{module_name}")
          group = create_group(@account, name: "test group #{Time.zone.now}")
          agent_role = create_role(privilege_list: ["view_#{module_name}", "edit_#{module_name}"])
          ws_info = {
            workspace_info: [
              {workspace_id: 2, observer_of: [], member_of: [group.id],
                roles: [{role_id: agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups']}]}
            ]
          }
          user = add_test_esm_agent(@account, ws_info)
          put :quick_action, params: construct_params( {id: module_obj.display_id, type: module_name.to_s.upcase}, {assign: 'agent_group', value: group.id, sub_value: user.id})[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body).deep_symbolize_keys[module_name]
          expect(response_hash[:group_id]).to be_eql group.id
        end
      end

      context "not update if invalid params is given for #{module_name}" do

        it 'Priority' do
          module_obj = safe_send("create_#{module_name}")
          put :quick_action, params: construct_params( {id: module_obj.display_id, type: module_name.to_s.upcase}, {assign: 'priority', value: 7})[:params]
          response_hash = JSON.parse(response.body).to_s
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(response_hash).to include('Priority is not valid')
        end

        it 'Status' do
          module_obj = safe_send("create_#{module_name}")
          put :quick_action, params: construct_params( {id: module_obj.display_id, type: module_name.to_s.upcase}, {assign: 'status', value: 7})[:params]
          response_hash = JSON.parse(response.body).to_s
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(response_hash).to include('Status is not valid')
        end

        it 'group' do
          module_obj = safe_send("create_#{module_name}")
          group = create_group(@account, name: "test group #{Time.zone.now}")
          put :quick_action, params: construct_params( {id: module_obj.display_id, type: module_name.to_s.upcase}, {assign: 'agent_group', value: group.id + 1})[:params]
          response_hash = JSON.parse(response.body).to_s
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(response_hash).to include('Not a valid Group ID.')
        end

        it 'agent' do
          module_obj = safe_send("create_#{module_name}")
          user = add_test_agent
          put :quick_action, params: construct_params( {id: module_obj.display_id, type: module_name.to_s.upcase}, {assign: 'agent_group', sub_value: user.id + 1})[:params]
          response_hash = JSON.parse(response.body).to_s
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(response_hash).to include('Not a valid Agent ID')
        end

        it 'agent_group' do
          module_obj = safe_send("create_#{module_name}")
          group = create_group(@account, name: "test group #{Time.zone.now}")
          user = add_test_agent
          put :quick_action, params: construct_params( {id: module_obj.display_id, type: module_name.to_s.upcase}, {assign: 'agent_group', value: group.id, sub_value: user.id})[:params]
          response_hash = JSON.parse(response.body).to_s
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(response_hash).to include('Agent is not member of the group')
        end
      end
    end
  end
end

RSpec.shared_examples 'api_note_create' do |module_name:|
  before_all do
    primary_workspace = Workspace.primary_workspace
    test_role = create_role(name: Faker::Lorem.word, privilege_list: ["view_#{module_name}s"])
    ws_info = {
      workspace_info: [
        { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
      ]
    }
    @esm_agent = add_test_esm_agent(@account, ws_info)
  end

  before(:each) do
    if module_name.eql?(:change)
      allow_any_instance_of(Account).to(receive(:features_included?).and_return(true))
      allow_any_instance_of(Account).to(receive(:features_included?).with(:request_for_change).and_return(true))
    end
  end

  describe 'public' do
    context "#with view_#{module_name} access alone" do
      it 'should create private note' do
        log_in(@esm_agent)
        allow_any_instance_of(described_class).to receive(:api_current_user).and_return(@esm_agent)
        obj = send("create_#{module_name}")
        post :create, params: costruct_create_note_param(obj)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        obj.destroy
      end

      it 'should not create public note' do
        log_in(@esm_agent)
        allow_any_instance_of(described_class).to receive(:api_current_user).and_return(@esm_agent)
        obj = send("create_#{module_name}")
        post :create, params: costruct_private_create_note_param(obj)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        obj.destroy
      end

      it 'should not create public note without rfc', if: module_name.eql?(:change) do
        log_in(@esm_agent)
        allow_any_instance_of(described_class).to receive(:api_current_user).and_return(@esm_agent)
        obj = send("create_#{module_name}")
        allow_any_instance_of(Account).to(receive(:features_included?).with(:request_for_change).and_return(false))
        post :create, params: costruct_private_create_note_param(obj)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        obj.destroy
      end
    end
  end

  describe 'private' do
    context "#with view_#{module_name} access alone" do
      before(:each) do
        stub_private_api
        set_authorization_nil
      end

      it 'should create private note with rfc', if: module_name.eql?(:change) do
        log_in(@esm_agent)
        allow_any_instance_of(described_class).to receive(:api_current_user).and_return(@esm_agent)
        obj = send("create_#{module_name}")
        post :create, params: costruct_private_create_note_param(obj, true)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['note']['private']).to be_truthy
      ensure
        obj.destroy
      end

      it 'should create public note with rfc if user has edit/create change permission', if: module_name.eql?(:change) do
        obj = send("create_#{module_name}")
        post :create, params: costruct_private_create_note_param(obj)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['note']['private']).to be_falsey
      ensure
        obj.destroy
      end

      it 'should not create public note with rfc if user is not having edit/create change permission', if: module_name.eql?(:change) do
        log_in(@esm_agent)
        allow_any_instance_of(described_class).to receive(:api_current_user).and_return(@esm_agent)
        obj = send("create_#{module_name}")
        post :create, params: costruct_private_create_note_param(obj)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('private', nil, append_msg: 'Unexpected/invalid field in request', code: :invalid_field)])
      ensure
        obj.destroy
      end

      it 'should create private note', unless: module_name.eql?(:change) do
        log_in(@esm_agent)
        allow_any_instance_of(described_class).to receive(:api_current_user).and_return(@esm_agent)
        obj = send("create_#{module_name}")
        post :create, params: costruct_create_note_param(obj)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        obj.destroy
      end

      it 'should not create public note' do
        log_in(@esm_agent)
        obj = send("create_#{module_name}")
        allow_any_instance_of(Account).to(receive(:features_included?).with(:request_for_change).and_return(false))if module_name.eql?(:change)
        post :create, params: costruct_private_create_note_param(obj)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        obj.destroy
      end
    end
  end
end

# export API testcase starts.
RSpec.shared_examples 'export_api_action' do |module_name:|
  describe '#export' do
    before(:each) do
      set_authorization_nil
      stub_private_api
    end

    it "should export csv of #{module_name} with valid filter format and fields" do
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params_constructor.merge(format: 'csv'))[:params]
      expect(response).to have_http_status(202)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size).to be_eql(1)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['export_fields']).to be_eql(export_params_constructor[:export_fields].stringify_keys)
    end

    it "should export csv of #{module_name} with valid workspace id" do
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params_constructor.merge(workspace_id: Workspace.primary_workspace.id, format: 'csv'))[:params]
      expect(response).to have_http_status(202)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size).to be_eql(1)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['export_fields']).to be_eql(export_params_constructor[:export_fields].stringify_keys)
    end

    it "should export csv of  primary workpace #{module_name} with if nil workspace id is passed" do
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params_constructor.merge(workspace_id: nil, format: 'csv'))[:params]
      expect(response).to have_http_status(202)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size).to be_eql(1)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['export_fields']).to be_eql(export_params_constructor[:export_fields].stringify_keys)
    end

    it "should not export csv of #{module_name} with invalid workspace id" do
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params_constructor.merge(workspace_id: Faker::Number.number(digits: 3).to_i, format: 'csv'))[:params]
      if module_name == :change
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('workspace_id', I18n.t('js_translations.workspace.validation.invalid_workspace_id'))])
      else
        expect(response).to have_http_status(403)
      end
    end

    it "should export csv of #{module_name} with wlm fields" do
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
      export_params = export_params_constructor
      export_params[:export_fields].merge!(planned_start_date: 'Planned Start Date', planned_end_date: 'Planned End Date', planned_effort: 'Planned Effort')
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params.merge(format: 'csv'))[:params]
      expect(response).to have_http_status(202)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size).to be_eql(1)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['export_fields']).to be_eql(export_params[:export_fields].stringify_keys)
    end

    it "should export csv of #{module_name} with valid custom fields" do
      field_alias = 'test_custom_dropdown'
      custom_field = create_custom_field(module_name.to_s, { field_type: 'custom_dropdown', label: field_alias })
      custom_field.reload
      entity = create_entity
      entity.custom_field.update(custom_field.column_name => custom_field.picklist_values.first.value)
      export_params = export_params_constructor
      export_params[:custom_fields] = {"#{custom_field.label}": 'custom_dropdown'}
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params.merge(format: 'csv', workspace_id: entity.workspace_id))[:params]
      expect(response).to have_http_status(202)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size).to be_eql(1)
      expected_params = export_params_constructor
      expected_params[:export_fields].merge!("#{custom_field.name}": 'custom_dropdown')
      expect(Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['export_fields']).to be_eql(expected_params[:export_fields].stringify_keys)
    end

    it "should export csv of #{module_name} with custom timeline" do
      export_params = export_params_constructor
      export_params.merge!(date_filter: '4', start_date: '2020-12-11', end_date: '2021-01-11')
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params.merge(format: 'csv'))[:params]
      expect(response).to have_http_status(202)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size).to be_eql(1)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['export_fields']).to be_eql(export_params_constructor[:export_fields].stringify_keys)
    end

    it "should export csv of #{module_name} with empty data hash" do
      export_params = export_params_constructor
      export_params[:data_hash] = []
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params.merge(format: 'csv'))[:params]
      expect(response).to have_http_status(202)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size).to be_eql(1)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['export_fields']).to be_eql(export_params_constructor[:export_fields].stringify_keys)
    end

    # Add Problem module here when advanced filter feature is implmented.
    it "should export csv of #{module_name} with advn filters v2", if: %i(release change).include?(module_name) do
      export_params = export_params_constructor
      export_params[:data_hash] = []
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params.merge(format: 'csv'))[:params]
      expect(response).to have_http_status(202)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size).to be_eql(1)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['export_fields']).to be_eql(export_params_constructor[:export_fields].stringify_keys)
    end

    # Add PR modules here when advanced data hash is supported
    it "should export csv of #{module_name} with advn data hash filters v2", if: %i(change).include?(module_name) do
      export_params = export_params_constructor
      export_params[:data_hash] = []
      export_params[:advanced_data_hash] = { all: [{ condition: 'created_at', operator: 'is_greater_than', type: 'default', value: 'six_months' }]}
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params.merge(format: 'csv'))[:params]
      expect(response).to have_http_status(202)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size).to be_eql(1)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['export_fields']).to be_eql(export_params_constructor[:export_fields].stringify_keys)
    end

    it "should export csv of #{module_name} with filters v2 fields", if: %i(change).include?(module_name) do
      allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
      export_params = export_params_constructor
      export_params[:data_hash] = []
      export_params[:advanced_data_hash] = { all: [{ condition: 'created_at', operator: 'is_greater_than', type: 'default', value: 'six_months' }]}
      export_params[:export_fields].merge!(requester_location_name: 'Requester Location', requester_vip: 'Requester VIP', due_by: 'Due by Time')
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params.merge(format: 'csv'))[:params]
      expect(response).to have_http_status(202)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size).to be_eql(1)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['export_fields']).to be_eql(export_params[:export_fields].stringify_keys)
    end

    it "should export csv of #{module_name} with custom field name as start date" do
      field_alias = 'start_date'
      custom_field = create_custom_field(module_name.to_s, { field_type: 'custom_dropdown', label: field_alias })
      custom_field.reload
      entity = create_entity
      entity.custom_field.update(custom_field.column_name => custom_field.picklist_values.first.value)
      export_params = export_params_constructor
      export_params[:custom_fields] = {"#{custom_field.label}": 'custom_dropdown'}
      export_params.merge!(date_filter: '4', start_date: '2020-12-11', end_date: '2021-01-11')
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params.merge(format: 'csv'))[:params]
      expect(response).to have_http_status(202)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size).to be_eql(1)
      expected_params = export_params_constructor
      expected_params[:export_fields].merge!("#{custom_field.name}": 'custom_dropdown')
      expect(Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['export_fields']).to be_eql(expected_params[:export_fields].stringify_keys)
    end

    it "should not export csv of #{module_name} with invalid format" do
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params_constructor.merge(format: 'invalid_format'))[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('invalid_format', "It should be in the 'csv, xlsx' format")])
    end


    it "should not export csv of #{module_name} with invalid format type" do
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params_constructor.merge(format: 123))[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('format', 'The value provided is of type Integer.It should be of type String', { code: 'datatype_mismatch' })])
    end

    it "should not export csv of #{module_name} with invalid filter type" do
      export_params = export_params_constructor
      export_params[:state_filter] = 123
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params.merge(format: 'csv'))[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('state_filter', 'The value provided is of type Integer.It should be of type String', { code: 'datatype_mismatch' })])
    end

    it "should not export csv of #{module_name} with invalid export fields type" do
      export_params = export_params_constructor
      export_params[:export_fields] = 123
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params.merge(format: 'csv'))[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('export_fields', 'Unexpected/invalid field in request', { code: 'invalid_field' })])
    end

    it "should not export csv of #{module_name} with invalid date filter" do
      export_params = export_params_constructor
      export_params[:date_filter] = 123
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params.merge(format: 'csv'))[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('date_filter', "It should be one of these values: '30,7,1,4'")])
    end

    it "should not export csv of #{module_name} with custom date filter with empty dates" do
      export_params = export_params_constructor
      export_params.merge!(date_filter: '4', start_date: '', end_date: '')
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params.merge(format: 'csv'))[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('start_date', 'It should not be blank as this is a mandatory field'),
        bad_request_error_pattern('end_date', 'It should not be blank as this is a mandatory field')])
    end

    it "should not export csv of #{module_name} with invalid date format" do
      export_params = export_params_constructor
      export_params.merge!(date_filter: '4', start_date: 'invalid_format', end_date: 'invalid_format')
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params.merge(format: 'csv'))[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('start_date', "It should be a valid date in the 'combined date and time ISO8601' format"),
        bad_request_error_pattern('end_date', "It should be a valid date in the 'combined date and time ISO8601' format")])
    end

    it "should not export csv of #{module_name} with invalid filter" do
      export_params = export_params_constructor
      export_params[:state_filter] = 'invalid_filter_type'
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params.merge(format: 'csv'))[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('invalid_filter', 'Invalid filter, It should be a valid filter')])
    end

    it "should not export csv of #{module_name} with invalid fields" do
      export_params = export_params_constructor
      export_params[:export_fields].merge!(invalid_field1: 'invalid_field1', invalid_field2: 'invalid_field2')
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params.merge(format: 'csv'))[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('invalid_field', 'Unexpected/invalid field in request', { code: 'invalid_field' })])
    end

    it "should not export csv of #{module_name} with invalid data hash format" do
      export_params = export_params_constructor
      export_params[:data_hash] = 123
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params.merge(format: 'csv'))[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('data_hash', 'The value provided is of type Integer.It should be of type Array', { code: 'datatype_mismatch' })])
    end

    it "should not export csv of #{module_name} with invalid data hash format string" do
      export_params = export_params_constructor
      export_params[:data_hash] = ['test']
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params.merge(format: 'csv'))[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('data_hash', 'It should be of type key/value pair', { code: 'datatype_mismatch', 'nested_field' => 'data_hash.[0]' }).merge('nested_field' => 'data_hash.[0]')])
    end

    it "should not export csv of #{module_name} with invalid condition params in data hash" do
      export_params = export_params_constructor
      export_params[:data_hash] = [{condition: 1234, operator: 'is_greater_than', value: 'six_months'}]
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params.merge(format: 'csv'))[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('data_hash[0]', 'condition: The value provided is of type Integer.It should be of type String')])
    end

    it "should not export csv of #{module_name} with invalid operator params in data hash" do
      export_params = export_params_constructor
      export_params[:data_hash] = [{condition: 'created_at', operator: 'test', value: 'six_months'}]
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params.merge(format: 'csv'))[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('data_hash[0]', "operator: It should be one of these values: 'is,is_not,is_in,is_not_in,is_greater_than,is_greater_than_or_equal,is_less_than_or_equal,due_by_op,contains,in_the_last,in_the_next,is_in_the_range,on' & type: is invalid")])
    end

    it "should not export csv of #{module_name} with invalid value params in data hash" do
      export_params = export_params_constructor
      export_params[:data_hash] = [{condition: 'created_at', operator: 'is_greater_than'}]
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params.merge(format: 'csv'))[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('data_hash[0]', 'value: This field cannot be empty & type: is invalid')])
    end

    it "should export csv of #{module_name} without filter - ember" do
      export_params = export_params_constructor
      export_params[:data_hash] = []
      post :export, params: construct_params({ type: "#{module_name.upcase}" }, export_params.merge(format: 'csv'))[:params]
      expect(response).to have_http_status(202)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size).to be_eql(1)
      expect(Sidekiq::Queues.jobs_by_queue['module_export'][0]['args'][0]['export_fields']).to be_eql(export_params_constructor[:export_fields].stringify_keys)
    end
  end
end
# export API testcase ends.

RSpec.shared_examples 'api_watchers' do |module_name:|
  describe '#index' do
    it 'should list and verify watchers' do
      send("#{module_name}").watchers.create(user_id: user.id)
      get :index, params: controller_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" })[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['watcher_ids']).to be_eql([user.id])
    end

    it 'should not list watchers when invalid problems sent' do
      get :index, params: controller_params({ "#{module_name}_id": Time.now.to_i, type: "itil_#{module_name}s" })[:params]
      expect(response).to have_http_status(404)
    end
  end

  describe '#create' do
    it 'should create watchers' do
      Sidekiq::Testing.inline! do
        post :create, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" }, { user_id: user.id })[:params]
      end
      expect(response).to have_http_status(204)
      expect(send("#{module_name}").watchers.find_by(watchable_id: send("#{module_name}").id, user_id: user.id)).to_not be_nil
    end

    it 'should create watchers with out nil event_uuid' do
      Sidekiq::Testing.inline! do
        post :create, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" }, { user_id: user.id })[:params]
      end
      expect(response).to have_http_status(204)
      expect(send("#{module_name}").watchers.find_by(watchable_id: send("#{module_name}").id, user_id: user.id)).to_not be_nil
      expect(Search::V2::Utils).not_to receive(:log_and_generate_uuid).with("#{module_name}_update")
    end

    it 'should create watchers and verify email notifications are sent' do
      mod = send("#{module_name}")
      agent = user
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        post :create, params: construct_params({ "#{module_name}_id": mod.display_id, type: "itil_#{module_name}s" }, { user_id: agent.id })[:params]
      end
      expect(response).to have_http_status(204)
      expect(Sidekiq::Queues.jobs_by_queue['deliver_emails_trial'].size).to be_eql(1)
    end

    it 'should create watchers and verify email notifications are not sent if watcher is current user' do
      mod = send("#{module_name}")
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        post :create, params: construct_params({ "#{module_name}_id": mod.display_id, type: "itil_#{module_name}s" }, { user_id: @agent.id })[:params]
      end
      expect(response).to have_http_status(204)
      expect(Sidekiq::Queues.jobs_by_queue['deliver_emails_trial'].size).to be_eql(0)
    end

    it "should not create watchers when invalid #{module_name} sent" do
      post :create, params: construct_params({ "#{module_name}_id": Time.now.to_i, type: "itil_#{module_name}s" }, { user_id: user.id })[:params]
      expect(response).to have_http_status(404)
    end

    it 'should not create watchers when invalid user id' do
      post :create, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" }, { user_id: Time.now.to_i })[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('user_id', nil, append_msg: 'User Not Found', codd: :invalid_value)])
    end

    it 'should not create watchers when invalid user id type is sent' do
      post :create, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" }, { user_id: 'invalid_string' })[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('user_id', nil, append_msg: 'The value provided is of type String.It should be of type Positive Integer', code: :datatype_mismatch)])
    end

    it 'should not create watchers when user is already subscribed' do
      send("#{module_name}").watchers.create(user_id: user.id)
      post :create, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" }, { user_id: user.id })[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('user_id', nil, append_msg: 'User ID is invalid', code: :user_already_subscribed)])
    end
  end

  describe '#destroy' do
    it 'should destroy watcher' do
      send("#{module_name}").watchers.create(user_id: user.id)
      Sidekiq::Testing.inline! do
        delete :destroy, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s", user_id: user.id })[:params]
      end
      expect(response).to have_http_status(204)
    end

    it 'should destroy watcher with out nil event_uuid' do
      send("#{module_name}").watchers.create(user_id: user.id)
      Sidekiq::Testing.inline! do
        delete :destroy, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s", user_id: user.id })[:params]
      end
      expect(Search::V2::Utils).not_to receive(:log_and_generate_uuid).with("#{module_name}_update")
    end

    it 'should destroy watcher and verify email notifications are sent' do
      send("#{module_name}").watchers.create(user_id: user.id)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        delete :destroy, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s", user_id: user.id })[:params]
      end
      expect(response).to have_http_status(204)
      expect(Sidekiq::Queues.jobs_by_queue['deliver_emails_trial'].size).to be_eql(1)
    end

    it 'should destroy watchers and verify email notifications are not sent if watcher is current user' do
      send("#{module_name}").watchers.create(user_id: @agent.id)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        delete :destroy, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s", user_id: @agent.id })[:params]
      end
      expect(response).to have_http_status(204)
      expect(Sidekiq::Queues.jobs_by_queue['deliver_emails_trial'].size).to be_eql(0)
    end

    it 'should destroy watchers and verify email notifications are not sent if watcher is deactivated user' do
      agent = user
      send("#{module_name}").watchers.create(user_id: agent.id)
      agent.deleted = true
      agent.save
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        delete :destroy, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s", user_id: agent.id })[:params]
      end
      expect(response).to have_http_status(204)
      expect(Sidekiq::Queues.jobs_by_queue['deliver_emails_trial'].size).to be_eql(0)
    end

    it "should not destroy watchers when invalid #{module_name} sent" do
      delete :destroy, params: construct_params({ "#{module_name}_id": Time.now.to_i, type: "itil_#{module_name}s", user_id: user.id })[:params]
      expect(response).to have_http_status(404)
    end

    it 'should not destroy watchers when invalid users sent' do
      delete :destroy, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s", user_id: user.id })[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('user_id', nil, append_msg: 'User ID is invalid', code: :user_not_subscribed)])
    end

    it 'should verify destroy watchers when user_id is not sent' do
      delete :destroy, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s"})[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('user_id', 'This field cannot be empty', code: :missing_field)])
    end

    it 'should verify destroy watchers when user_id is sent as string' do
      delete :destroy, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s", user_id: 'invalid'})[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('user_id', 'It should be of type Positive Integer', code: :invalid_value)])
    end
  end

  context 'privilege' do
    before(:each) do
      custom_role = create_role({ name: "restricted #{module_name} view role", privilege_list: user.abilities - ["view_#{module_name}s".to_sym] } )
      restricted_user = add_agent(@account, { role_ids: ["#{custom_role.id}"], privileges: custom_role.privileges })
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
    end

    it 'should not list watchers when user is not having view access - index' do
      get :index, params: controller_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" })[:params]
      expect(response).to have_http_status(403)
    end

    it 'should not list watchers when user is not having view access - create' do
      post :create, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s" }, { user_id: user.id })[:params]
      expect(response).to have_http_status(403)
    end

    it 'should not list watchers when user is not having view access - destroy' do
      delete :destroy, params: construct_params({ "#{module_name}_id": send("#{module_name}").display_id, type: "itil_#{module_name}s", id: user.id })[:params]
      expect(response).to have_http_status(403)
    end

    it "should not unwatch #{module_name}" do
      put :unwatch_multiple, params: construct_params(ids: [send("#{module_name}").display_id], type: module_name.to_s.upcase)[:params]
      expect(response).to have_http_status(403)
    end
  end

  context '# itil watchers cleanup cases' do

    it "should cleanup itil watchers record when an #{module_name} is destroyed" do
      send("#{module_name}").watchers.create(user_id: @agent.id)
      expect(send("#{module_name}").watchers.length).to be_eql(1)
      send("#{module_name}").destroy
      expect(send("#{module_name}").watchers.length).to be_eql(0)
    end
  end

  describe '#bulk actions' do
    # unwatch_multiple API testcase starts.
    context '#unwatch-multiple' do
      context 'private' do
        context '#valid scenario' do
          it "should unwatch single #{module_name}" do
            mod = send("#{module_name}")
            mod.watchers.create(user_id: @agent.id)
            put :unwatch_multiple, params: construct_params(ids: [mod.display_id], type: module_name.to_s.upcase)[:params]
            assert_response 204, response.body
          end

          it "should unwatch multiple #{module_name}" do
            mod_ids = []
            5.times do
              mod = safe_send("create_#{module_name}")
              mod.watchers.create(user_id: @agent.id)
              mod_ids << mod.display_id
            end
            put :unwatch_multiple, params: construct_params(ids: mod_ids, type: module_name.to_s.upcase)[:params]
            assert_response 204, response.body
          end

          it 'should unwatch multiple problem with partial success' do
            module1 = safe_send("create_#{module_name}")
            module1.watchers.create(user_id: @agent.id)
            module2 = safe_send("create_#{module_name}")
            module2.watchers.create(user_id: @agent.id)
            module3 = Time.now.to_i
            delete :unwatch_multiple, params: construct_params(ids: [module1.display_id, module2.display_id, module3], type: module_name.to_s.upcase)[:params]
            assert_response 207
          end
        end

        context '#invalid scenario' do
          it 'should not unwatch if ids are not passed' do
            put :unwatch_multiple, params: construct_params(type: module_name.to_s.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ids', :missing_field, code: :missing_field)])
          end

          it 'should not unwatch if id is passed' do
            put :unwatch_multiple, params: construct_params(id: '10,11,12', type: module_name.to_s.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('id', :invalid_field)])
          end

          it 'should not unwatch if ids is nil' do
            put :unwatch_multiple, params: construct_params(ids: nil, type: module_name.to_s.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ids', :blank, code: :invalid_value)])
          end

          it 'should not unwatch if invalid ids format(string) is sent' do
            put :unwatch_multiple, params: construct_params(ids: '78798a', type: module_name.to_s.upcase)[:params]
            assert_response 400
            expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ids', :datatype_mismatch, expected_data_type: Array, prepend_msg: :input_received, given_data_type: String)])
          end

          it 'should not unwatch if ids values with an array max count' do
            put :unwatch_multiple, params: construct_params(ids: [*1..31], type: module_name.to_s.upcase)[:params]
            if module_name == :problem
              assert_response 400
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ids', I18n.t('helpdesk.flash.bulk_action_limit'), code: :invalid_value)])
            else
              assert_response 207
            end
          end
        end
      end
    end
    # unwatch_multiple API testcase ends.
  end
end

RSpec.shared_examples 'api_form_fields' do |module_name:|
  describe '#api_form_fields' do
    it 'should unescape special characters in status choices' do
      stub_private_api
      set_authorization_nil

      new_status = 'Special & Character >'
      status_field = Itil::Status.send("#{module_name}_statuses").last.itil_custom_field
      status_field.update_field_values({name: CGI::escapeHTML(new_status)},  Itil::Status.send("#{module_name}_statuses").maximum(:position) + 1)
      Itil::Status.clear_status_cache(module_name.to_s, @account.id)
      DataVersion::Account.set(account_id: @account.id, entity: "Itil::#{module_name.to_s.capitalize}Field")

      get :api_form_fields, params: construct_params({type: module_name.to_s, version: 'private'})[:params]
      assert_response(200)
      result = JSON.parse(response.body)["#{module_name}_fields"]
      result_status_field = result.select { |item| item['field_type'] == 'default_status' }.first
      statuses = result_status_field['choices'].collect { |choice| choice['value'] }
      expect(statuses.include?(new_status)).to be_truthy
    end
  end
end

RSpec.shared_examples 'advanced_filters_v2' do |module_name:|
  describe "#{module_name} - #index" do
    before(:each) do
      set_authorization_nil
      stub_private_api
    end

    it('when fallback is sent with default filter it should return db data without count') do
      index_params = build_private_index_params(filter: 'my_open', fallback: 'db')
      get(:index, params: controller_params(index_params, true)[:params])
      response = parse_response(@response.body)
      expect((response['meta'].to_s).include?('count')).to be_falsey
    end

    it('when fallback is sent with non created_at sort by it should throw error') do
      index_params = build_private_index_params(filter: 'my_open', fallback: 'db', order_by: 'updated_at')
      get(:index, params: controller_params(index_params, true)[:params])
      response = parse_response(@response.body)
      expect(response['errors'].first['message']).to eq('Advanced query hash is not allowed/filter should be a default filter')
    end

    it('when fallback is sent with custom filter it should throw error') do
      filter = create_filter(query_hash: [])
      index_params = build_private_index_params(filter: filter.id, fallback: 'db')
      get(:index, params: controller_params(index_params, true)[:params])
      response = parse_response(@response.body)
      expect(response['errors']).to include(bad_request_error_pattern(:fallback, 'Advanced query hash is not allowed/filter should be a default filter').stringify_keys)
    end

    it("with #{module_name}_filters_v2 feature enabled") do
      item_ids, item_display_ids = [], []
      3.times do
        item = create_entity
        (item_ids << item.id)
        item_display_ids << item.display_id
      end
      send("stub_#{module_name}_search_list", item_ids)
      get(:index, params: controller_params({ page: 1, type: module_name.to_s.upcase }, true)[:params])
      assert_response(200)
      response = parse_response(@response.body)
      expect(response['meta']['count']).to eq(item_ids.count)
      expect(response[module_name.to_s.pluralize].map { |obj| obj['id'].to_i }).to eq(item_display_ids)
    end

    it("with #{module_name}_filters_v2 with default filter") do
      item_ids, item_display_ids = [], []
      3.times do
        item = create_entity
        (item_ids << item.id)
        item_display_ids << item.display_id
      end
      send("stub_#{module_name}_search_list", item_ids)
      index_params = build_private_index_params(filter: 'my_open')
      get(:index, params: controller_params(index_params, true)[:params])
      assert_response(200)
      response = parse_response(@response.body)
      expect(response['meta']['count']).to eq(item_ids.count)
      expect(response[module_name.to_s.pluralize].map { |obj| obj['id'].to_i }).to eq(item_display_ids)
    end

    it("with #{module_name}_filters_v2 with agent personalised column view") do
      item_ids, item_display_ids = [], []
      3.times do
        item = create_entity
        (item_ids << item.id)
        item_display_ids << item.display_id
      end
      send("stub_#{module_name}_search_list", item_ids)
      create_perso_column_view
      index_params = build_private_index_params(filter: 'my_open')
      get(:index, params: controller_params(index_params, true)[:params])
      assert_response(200)
      response = parse_response(@response.body)
      expect(response['meta']['count']).to eq(item_ids.count)
      expect(response[module_name.to_s.pluralize].map { |obj| obj['id'].to_i }).to eq(item_display_ids)
    end

    it 'with watchers filter view' do
      item_ids, item_display_ids = [], []
      3.times do
        item = create_entity
        (item_ids << item.id)
        item_display_ids << item.display_id
      end
      send("stub_#{module_name}_search_list", item_ids)
      index_params = build_private_index_params(filter: 'monitored_by')
      get(:index, params: controller_params(index_params, true)[:params])
      assert_response(200)
      response = parse_response(@response.body)
      expect(response['meta']['count']).to eq(item_ids.count)
      expect(response[module_name.to_s.pluralize].map { |obj| obj['id'].to_i }).to eq(item_display_ids)
    end

    it("with #{module_name}_filters_v2 with trash default filter") do
      item_ids, item_display_ids = [], []
      3.times do
        item = create_entity
        (item_ids << item.id)
        item_display_ids << item.display_id
      end
      send("stub_#{module_name}_search_list", item_ids)
      index_params = build_private_index_params(filter: 'deleted')
      get(:index, params: controller_params(index_params, true)[:params])
      assert_response(200)
      response = parse_response(@response.body)
      expect(response['meta']['count']).to eq(item_ids.count)
      expect(response[module_name.to_s.pluralize].map { |obj| obj['id'].to_i }).to eq(item_display_ids)
    end

    it("with #{module_name}_filters_v2 with query_hash") do
      item_ids, item_display_ids = [], []
      3.times do
        item = send("create_#{module_name}", owner_id: @agent.id)
        (item_ids << item.id)
        item_display_ids << item.display_id
      end
      send("stub_#{module_name}_search_list", item_ids)
      index_params = build_private_index_params(query_hash: [{ condition: 'agent_id', operator: 'is_in', type: 'default', value: ([@agent.id.to_s]) }].to_json)
      get(:index, params: controller_params(index_params, true)[:params])
      assert_response(200)
      response = parse_response(@response.body)
      expect(response['meta']['count']).to eq(item_ids.count)
      expect(response[module_name.to_s.pluralize].map { |obj| obj['id'].to_i }).to eq(item_display_ids)
    end

    it("with #{module_name}_filters_v2 with custom filter") do
      item_ids, item_display_ids = [], []
      3.times do
        item = create_entity
        (item_ids << item.id)
        item_display_ids << item.display_id
      end
      send("stub_#{module_name}_search_list", item_ids)
      index_params = build_private_index_params(filter: my_filter.id)
      get(:index, params: controller_params(index_params, true)[:params])
      assert_response(200)
      response = parse_response(@response.body)
      expect(response['meta']['count']).to eq(item_ids.count)
      expect(response[module_name.to_s.pluralize].map { |obj| obj['id'].to_i }).to eq(item_display_ids)
    end

    it("with #{module_name}_filters_v2 with only adjacent items") do
      item_ids, item_display_ids = [], []
      3.times do
        item = create_entity
        (item_ids << item.id)
        item_display_ids << item.display_id
      end
      send("stub_#{module_name}_search_list", item_ids)
      index_params = build_private_index_params(filter: 'deleted', only: 'adjacent_items')
      get(:index, params: controller_params(index_params, true)[:params])
      assert_response(200)
      response = parse_response(@response.body)
      expect(response['meta']['count']).to eq(item_ids.count)
      expect(response[module_name.to_s.pluralize].map { |obj| obj['display_id'].to_i }).to eq(item_display_ids)
    end

    it("with #{module_name}_filters_v2 with include agent and requester") do
      item_ids, item_display_ids = [], []
      3.times do
        item = create_entity
        (item_ids << item.id)
        item_display_ids << item.display_id
      end
      send("stub_#{module_name}_search_list", item_ids)
      index_params = build_private_index_params(filter: 'deleted', include: 'agent, requester')
      get(:index, params: controller_params(index_params, true)[:params])
      assert_response(200)
      response = parse_response(@response.body)
      expect(response[module_name.to_s.pluralize].first.key?('agent')).to eq(true)
      expect(response[module_name.to_s.pluralize].first.key?('requester')).to eq(true)
    end

    it("with #{module_name}_filters_v2 with include group and department") do
      item_ids, item_display_ids = [], []
      3.times do
        item = create_entity
        (item_ids << item.id)
        item_display_ids << item.display_id
      end
      send("stub_#{module_name}_search_list", item_ids)
      index_params = build_private_index_params(filter: 'deleted', include: 'group, department')
      get(:index, params: controller_params(index_params, true)[:params])
      assert_response(200)
      response = parse_response(@response.body)
      expect(response[module_name.to_s.pluralize].first.key?('group')).to eq(true)
      expect(response[module_name.to_s.pluralize].first.key?('department')).to eq(true)
    end

    # Multiple pages scenario
    it("with #{module_name}_filters_v2 feature enabled with has_next true") do
      item_ids, item_display_ids = [], []
      3.times do
        item = create_entity
        (item_ids << item.id)
        item_display_ids << item.display_id
      end
      result_hash = { 'total' => 6, 'results' => item_ids }.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
      get(:index, params: controller_params({ page: 1, per_page: 3, type: module_name.to_s.upcase }, true)[:params])
      assert_response(200)
      response = parse_response(@response.body)
      expect(response['meta']['count']).to eq(6)
      expect(response['meta']['has_next']).to eq(true)
      expect(response[module_name.to_s.pluralize].map { |obj| obj['id'].to_i }).to eq(item_display_ids)
    end

    # With per_page 30 and page 334, we will have only 10 records returned with per_page modified to 10
    it("with #{module_name}_filters_v2 feature enabled with page 334 per_page 30") do
      item_ids, item_display_ids = [], []
      3.times do
        item = create_entity
        (item_ids << item.id)
        item_display_ids << item.display_id
      end
      send("stub_#{module_name}_search_list", item_ids)
      get(:index, params: controller_params({ page: 334, per_page: 30, type: module_name.to_s.upcase }, true)[:params])
      assert_response(200)
      response = parse_response(@response.body)
      expect(response['meta']['count']).to eq(item_ids.count)
      expect(response[module_name.to_s.pluralize].map { |obj| obj['id'].to_i }).to eq(item_display_ids)
    end

    it("with #{module_name}_filters_v2 feature enabled with no results should return offset 0") do
      result_hash = { 'total' => 0, 'results' => [] }.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
      get(:index, params: controller_params({ page: 334, per_page: 30, type: module_name.to_s.upcase }, true)[:params])
      assert_response(200)
      response = parse_response(@response.body)
      expect(response['meta']['count']).to eq(0)
      expect(response['meta']['offset']).to eq(0)
    end

    # It should only return items present on db when search gives items that are not present
    it("with #{module_name}_filters_v2 feature enabled and search sending item thats not present on db") do
      item_ids, item_display_ids = [], []
      3.times do
        item = create_entity
        (item_ids << item.id)
        item_display_ids << item.display_id
      end
      # Adding random id to simulate item not being present in database
      item_id = if module_name.eql?(:change)
        Account.current.itil_changes.last.id
      else
        Account.current.releases.last.id
      end
      result_hash = { 'total' => item_ids.count + 1, 'results' => item_ids + [item_id + rand(1..1000)] }.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
      get(:index, params: controller_params({ page: 334, per_page: 30, type: module_name.to_s.upcase }, true)[:params])
      assert_response(200)
      response = parse_response(@response.body)
      expect(response['meta']['count']).to eq(item_ids.count + 1)
      expect(response[module_name.to_s.pluralize].map { |obj| obj['id'].to_i }).to eq(item_display_ids)
    end

    it("with #{module_name}_filters_v2 feature enabled and search service down") do
      req_client = Response.new('')
      req_client.status = 500
      req_client.body = SearchService::Errors::RequestTimedOutException
      allow_any_instance_of(Itil::ItilEsFilter).to(receive(:initialize).and_raise(SearchService::Errors::RequestTimedOutException))
      get(:index, params: controller_params({ page: 1, type: module_name.to_s.upcase }, true)[:params])
      assert_response(206)
      response = parse_response(@response.body)
      expect(response[module_name.to_s.pluralize]).not_to be_nil
    end

    it("with #{module_name}_filters_v2 feature enabled and page above 10000 records") do
      req_client = Response.new('')
      req_client.status = 500
      req_client.body = SearchService::Errors::RequestTimedOutException
      allow_any_instance_of(Itil::ItilEsFilter).to(receive(:initialize).and_raise(SearchService::Errors::DefaultSearchException, "'page' and 'per_page' be lesser than or equal to 10000"))
      get(:index, params: controller_params({ page: 102, per_page: 100, type: module_name.to_s.upcase }, true)[:params])
      assert_response(206)
      response = parse_response(@response.body)
      expect(response[module_name.to_s.pluralize]).not_to be_nil
    end

    it('with all types of default sorting') do
      item_ids, item_display_ids = [], []
      3.times do
        item = create_entity
        (item_ids << item.id)
        item_display_ids << item.display_id
      end
      send("stub_#{module_name}_search_list", item_ids)
      default_order_fields.each do |default_order|
        get(:index, params: controller_params({ order_by: default_order, type: module_name.to_s.upcase }, true)[:params])
        assert_response(200)
      end
    end

    it('index with invalid type of sorting') do
      item_ids, item_display_ids = [], []
      3.times do
        item = create_entity
        (item_ids << item.id)
        item_display_ids << item.display_id
      end
      send("stub_#{module_name}_search_list", item_ids)
      get(:index, params: controller_params({ order_by: 'abcd', type: module_name.to_s.upcase }, true)[:params])
      assert_response(400)
    end

    it('index with all types of custom field sorting without workload_management') do
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
      item_ids, item_display_ids = [], []
      3.times do
        item = create_entity
        (item_ids << item.id)
        item_display_ids << item.display_id
      end
      send("stub_#{module_name}_search_list", item_ids)
      %w(custom_number custom_decimal custom_checkbox custom_dropdown custom_date nested_field).each do |cf_type|
        Workspace.primary_workspace.make_current
        custom_field = create_custom_field(module_name.to_s, { field_type: cf_type, workspace_id: 2 })
        get(:index, params: controller_params({ order_by: custom_field.column_name, workspace_id: 2, type: module_name.to_s.upcase }, true)[:params])
        assert_response(200)
      end
    end

    it('index with all types of custom field sorting with workload_management') do
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
      item_ids, item_display_ids = [], []
      3.times do
        item = create_entity
        (item_ids << item.id)
        item_display_ids << item.display_id
      end
      send("stub_#{module_name}_search_list", item_ids)
      %w(custom_number custom_decimal custom_checkbox custom_dropdown custom_date nested_field).each do |cf_type|
        Workspace.primary_workspace.make_current
        custom_field = create_custom_field(module_name.to_s, { field_type: cf_type, workspace_id: 2 })
        get(:index, params: controller_params({ order_by: custom_field.column_name, workspace_id: 2, type: module_name.to_s.upcase }, true)[:params])
        assert_response(200)
      end
    end

    it 'index with lookup field sorting', if: module_name.eql?(:change) do
      item_ids, item_display_ids = [], []
      3.times do
        item = create_entity
        (item_ids << item.id)
        item_display_ids << item.display_id
      end
      send("stub_#{module_name}_search_list", item_ids)
      Workspace.primary_workspace.make_current
      lf_field = create_change_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users] })
      get(:index, params: controller_params({ order_by: lf_field.column_name.sub('bigint', 'string'), workspace_id: 2, type: module_name.to_s.upcase }, true)[:params])
      assert_response(200)
    end

    it('with sorting on multi ws mode') do
      item_ids, item_display_ids = [], []
      3.times do
        item = create_entity
        (item_ids << item.id)
        item_display_ids << item.display_id
      end
      send("stub_#{module_name}_search_list", item_ids)
      ci_role = create_role({ privilege_list: ["edit_#{module_name}s".to_sym, "view_#{module_name}s".to_sym] })
      new_ws = create_workspaces({template_type: 1})
      new_ws.make_current
      ws_info = { workspace_info: [{ workspace_id: new_ws.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role.id }] }]}
      esm_agent = add_test_esm_agent(@account, ws_info)
      custom_field = create_custom_field(module_name.to_s, { field_type: 'custom_number', workspace_id: new_ws.display_id })
      log_in(esm_agent)
      get(:index, params: controller_params({ order_by: custom_field.column_name, workspace_id: new_ws.display_id, type: module_name.to_s.upcase }, true)[:params])
      assert_response(200)
    end
  end
end

RSpec.shared_examples 'advanced_filters_v2 bulk actions' do |module_name:|
  before(:each) do
    Sidekiq::Worker.clear_all
    stub_private_api
  end

  it "assign multiple with #{module_name} filters v2 and verify the queue size" do
    test_entity = create_entity(workspace_id: Workspace.primary_workspace_display_id)
    group = create_group_with_agents(@account, agent_list: [@agent.id], workspace_id: Workspace.primary_workspace_display_id)
    Sidekiq::Testing.fake! do
      put :assign_multiple, params: construct_params(ids: [test_entity.display_id], owner_id: @agent.id, group_id: group.id, type: module_name.upcase)[:params]
      expect(Sidekiq::Queues.jobs_by_queue['bulk_actions'].size).to be_eql(1)
    end
  end

  it "assign multiple with #{module_name} filters v2 and verify the owner_id" do
    test_entity = create_entity(workspace_id: Workspace.primary_workspace_display_id)
    Sidekiq::Testing.inline! do
      put :assign_multiple, params: construct_params(ids: [test_entity.display_id], owner_id: @agent.id, type: module_name.upcase)[:params]
      expect(Itil.const_get(module_name.capitalize).find(test_entity.id).owner_id).to be_eql(@agent.id)
    end
  end

  it "should not bulk assign more than 100 #{module_name}s" do
    put :assign_multiple, params: construct_params(ids: [*1..110], owner_id: @agent.id, type: module_name.upcase)[:params]
    assert_response 400
    response_data = JSON.parse(response.body)
    expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('ids', I18n.t('helpdesk.flash.enhanced_bulk_action_limit', count: Ticket::ApiTicketConstants::BULK_ACTION_LIMIT))])
  end

  it "should not bulk move ws more than 100 #{module_name}s" do
    enable_move_ws_checks
    move_ws_values
    params = { workspace_id: Workspace.primary_workspace_display_id, owner_id: @agent.id, ids: [*1..110], group_id: nil }
    put :move_ws, params: construct_params({ type: module_name.upcase, ids: [*1..110] }.merge(params))[:params]
    assert_response 400
    response_data = JSON.parse(response.body)
    expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('ids', I18n.t('helpdesk.flash.enhanced_bulk_action_limit', count: Ticket::ApiTicketConstants::BULK_ACTION_LIMIT))])
  end

  it "pick up with #{module_name} filters v2 and verify the queue size" do
    test_entity = create_entity(workspace_id: Workspace.primary_workspace_display_id)
    Sidekiq::Testing.fake! do
      put :pick_up, params: construct_params(ids: [test_entity.display_id], type: module_name.upcase)[:params]
      expect(Sidekiq::Queues.jobs_by_queue['bulk_actions'].size).to be_eql(1)
    end
  end

  it "pick up with #{module_name} filters v2 and verify the owner_id" do
    test_entity = create_entity(workspace_id: Workspace.primary_workspace_display_id)
    Sidekiq::Testing.inline! do
      put :pick_up, params: construct_params(ids: [test_entity.display_id], type: module_name.upcase)[:params]
      expect(Itil.const_get(module_name.capitalize).find(test_entity.id).owner_id).to be_eql(Account.current.id)
    end
  end

  it "delete multiple with #{module_name} filters v2 and verify the queue size" do
    test_entity = create_entity(workspace_id: Workspace.primary_workspace_display_id)
    Sidekiq::Testing.fake! do
      delete :delete_multiple, params: construct_params(ids: [test_entity.display_id], type: module_name.upcase)[:params]
      expect(Sidekiq::Queues.jobs_by_queue['bulk_actions'].size).to be_eql(1)
    end
  end

  it "delete multiple with #{module_name} filters v2 and verify the deleted #{module_name}" do
    test_entity = create_entity(workspace_id: Workspace.primary_workspace_display_id)
    Sidekiq::Testing.inline! do
      delete :delete_multiple, params: construct_params(ids: [test_entity.display_id], type: module_name.upcase)[:params]
      expect(Itil.const_get(module_name.capitalize).find(test_entity.id).deleted).to be_eql(true)
    end
  end

  it "should not delete more than 100 #{module_name}s" do
    delete :delete_multiple, params: construct_params(ids: [*1..110], type: module_name.upcase)[:params]
    assert_response 400
    response_data = JSON.parse(response.body)
    expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('ids', I18n.t('helpdesk.flash.enhanced_bulk_action_limit', count: Ticket::ApiTicketConstants::BULK_ACTION_LIMIT))])
  end

  it "restore multiple with #{module_name} filters v2 and verify the queue size" do
    test_entity = create_entity(workspace_id: Workspace.primary_workspace_display_id)
    Sidekiq::Testing.fake! do
      put :restore_multiple, params: construct_params(ids: [test_entity.display_id], type: module_name.upcase)[:params]
      expect(Sidekiq::Queues.jobs_by_queue['bulk_actions'].size).to be_eql(1)
    end
  end

  it "restore multiple with #{module_name} filters v2 and verify the restored #{module_name}" do
    test_entity = create_entity(workspace_id: Workspace.primary_workspace_display_id)
    Sidekiq::Testing.inline! do
      put :restore_multiple, params: construct_params(ids: [test_entity.display_id], type: module_name.upcase)[:params]
      expect(Itil.const_get(module_name.capitalize).find(test_entity.id).deleted).to be_eql(false)
    end
  end
end

RSpec.shared_examples 'advanced_filters_v2 watcher bulk actions' do |module_name:|
  it "unwatch multiple #{module_name}s with #{module_name} filters v2 and verify the queue size" do
    Sidekiq::Worker.clear_all
    test_entity = create_entity(workspace_id: Workspace.primary_workspace_display_id)
    test_entity.watchers.create(user_id: @agent.id)
    Sidekiq::Testing.fake! do
      put :unwatch_multiple, params: construct_params(ids: [test_entity.display_id], type: module_name.upcase)[:params]
      expect(Sidekiq::Queues.jobs_by_queue['bulk_actions'].size).to be_eql(1)
    end
  end

  it "unwatch multiple #{module_name}s with #{module_name} filters v2 and verify the watcher value" do
    Sidekiq::Worker.clear_all
    test_entity = create_entity(workspace_id: Workspace.primary_workspace_display_id)
    test_entity.watchers.create(user_id: @agent.id)
    Sidekiq::Testing.inline! do
      put :unwatch_multiple, params: construct_params(ids: [test_entity.display_id], type: module_name.upcase)[:params]
      expect(Itil.const_get(module_name.capitalize).find(test_entity.id).watchers.size).to be_eql(0)
    end
  end

  it "should not unwatch than 100 #{module_name}s" do
    delete :unwatch_multiple, params: construct_params(ids: [*1..110], type: module_name.upcase)[:params]
    assert_response 400
    response_data = JSON.parse(response.body)
    expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('ids', I18n.t('helpdesk.flash.enhanced_bulk_action_limit', count: Ticket::ApiTicketConstants::BULK_ACTION_LIMIT))])
  end
end

RSpec.shared_examples 'index and assign APIs negative cases' do |module_name:|

  before_all do
    @test_group1 = create_group(@account, { name: 'Spec Testing Grp Helper', agent_list: "#{@agent.id}", observer_list: "#{@agent.id}" })
  end

  it 'should not set instance variable failed_item_hash and mark it as empty' do
    allow_any_instance_of("Itil::#{module_name.capitalize}sController".constantize).to receive(:card_view?).and_return(true)
    allow_any_instance_of("Itil::#{module_name.capitalize}sController".constantize).to receive(:pjax_request?).and_return(true)
    get :index, format: 'js', params: {}, session: nil, flash: { bulk_failed_items_hash: {invalid_agent_group_items: [nil]} }
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    assigns(:curr_workspace).should be_blank
    assigns(:failed_item_hash).should be_blank
  end

  it 'should assign a problem to the current user when owner id is nil' do
    test_obj = safe_send("create_#{module_name}")
    put :assign, params: { ids: [test_obj.display_id], id: 'multiple' }
    test_obj.reload.owner_id.should eql current_user.id
    response.should redirect_to send("itil_#{module_name}_path", test_obj)
  ensure
    test_obj.destroy
  end

  it 'should not assign a problem to the current user wlm is enabled' do
    test_obj = safe_send("create_#{module_name}", {}, @test_group1)
    put :assign, params: { ids: [test_obj.display_id], owner_id: @agent.id, id: 'multiple', wlm: true }
    expect(parsed_response.include?('errors')).to be(true)
    expect(parsed_response['errors'].first['ids']).to(eql([test_obj.display_id]))
  ensure
    test_obj.destroy
  end
end

RSpec.shared_examples 'pick items from PCR' do |module_name:|
  it "should pick a #{module_name} but not assign it to a user" do
    @test_group1 = create_group(@account, { name: 'Spec Testing Grp Helper', agent_list: "#{@agent.id}", observer_list: "#{@agent.id}" })
    test_obj = safe_send("create_#{module_name}", {}, @test_group1)

    api_name = "pick_#{module_name}s".to_sym
    put api_name, params: { ids: [test_obj.display_id], id: 'multiple', wlm: true}
    expect(parsed_response.include?('errors')).to be(true)
    error_hash = parsed_response['errors'].first
    expect(error_hash['ids']).to(eql([test_obj.display_id]))
  ensure
    test_obj.destroy
  end
end
