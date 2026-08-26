require 'spec_helper'

describe Admin::SupervisorRulesController do
  include AutomationsHelper
  include TicketHelper
  include WorkspaceHelper
  include ContactFieldsHelper
  include RolesHelper
  include FormFieldTestHelper

  setup :activate_authlogic

  before_all do
    @account.va_rules.where(rule_type: Va::Config::SUPERVISOR_RULE).destroy_all
    @account.ticket_statuses.where(is_default: false).destroy_all
    create_ticket_custom_status
    @test_supervisor_rule = create_supervisor_rule({:account_id => @account.id})
    @account.ticket_fields.custom_fields.destroy_all
    @ticket_single_lookup = create_ticket_lookup_field
  end

  before(:each) do
    login_admin
  end

  it "should go to the index page" do
    get 'index'
    response.should render_template "admin/supervisor_rules/index"
  end

  it "should go to new supervisor rule page" do
    get 'new'
    response.should render_template "admin/supervisor_rules/new"
  end

  it "should edit a supervisor rule" do
    get :edit, params: { id: @test_supervisor_rule.id }
    response.should render_template "admin/supervisor_rules/edit"
  end

  it 'should validate subject in edit without manage_restricted_field_group_placeholders priv' do
    admin_role1 = create_role({ name: 'Admin role 1', role_type: Role::ROLE_TYPES[:admin] })
    admin_role2 = create_role({ name: 'Admin role 2', role_type: Role::ROLE_TYPES[:admin] })
    field_group = create_user_field_group(UserFieldGroup::visibilities[:specific_admins], admin_role1, admin_role2)
    text_field = create_contact_field(cf_params({ field_type: 'custom_text', label: 'test field', user_field_group_id: field_group.id }))
    date_field = create_contact_field(cf_params({ field_type: 'custom_date', label: 'text date field', user_field_group_id: field_group.id }))
    user_id = @account.agents.sample.user_id
    model_hash = {
                    'name': 'send_email_to_requester',
                    'email_subject': "email to grouo {{ticket.requester.#{text_field.name}}} {{ticket.requester.#{date_field.name}}}",
                    'email_body': '<p>this is a test message</p>rn'
                  }
    supervisor_rule = create_custom_supervisor_rule(model_hash, [{ name: @ticket_single_lookup.prefered_ff_col, field_type: @ticket_single_lookup.field_type, getter: 'lookup_fields', operator: 'includes_any', value: [user_id.to_s] }])
    supervisor_rule.reload
    get :edit, params: { id: supervisor_rule.id }
    parsed_html = Nokogiri::HTML(response.body)
    warning_element = parsed_html.at_css('div.banner-content')
    expect(warning_element.text.strip).to eq(I18n.t('js_translations.user_field_groups.banner.private_fields_access_warning'))
  ensure
    field_group.destroy
  end

  it 'should validate body in edit without manage_restricted_field_group_placeholders priv' do
    admin_role1 = create_role({ name: 'Admin role 1', role_type: Role::ROLE_TYPES[:admin] })
    admin_role2 = create_role({ name: 'Admin role 2', role_type: Role::ROLE_TYPES[:admin] })
    field_group = create_user_field_group(UserFieldGroup::visibilities[:specific_admins], admin_role1, admin_role2)
    text_field = create_contact_field(cf_params({ field_type: 'custom_text', label: 'test field', user_field_group_id: field_group.id }))
    user_id = @account.agents.sample.user_id
    model_hash = {
                    'name': 'send_email_to_requester',
                    'email_subject': 'email to grouo',
                    'email_body': "<p>this is a test message {{ticket.requester.#{text_field.name}}} </p>rn"
                  }
    supervisor_rule = create_custom_supervisor_rule(model_hash, [{ name: @ticket_single_lookup.prefered_ff_col, field_type: @ticket_single_lookup.field_type, getter: 'lookup_fields', operator: 'includes_any', value: [user_id.to_s] }])
    supervisor_rule.reload
    get :edit, params: { id: supervisor_rule.id }
    parsed_html = Nokogiri::HTML(response.body)
    warning_element = parsed_html.at_css('div.banner-content')
    expect(warning_element.text.strip).to eq(I18n.t('js_translations.user_field_groups.banner.private_fields_access_warning'))
  ensure
    field_group.destroy
  end

  it 'should validate edit with manage_restricted_field_group_placeholders priv' do
    admin_role1 = create_role({ name: 'Admin role 1', role_type: Role::ROLE_TYPES[:admin], privilege_list: [:manage_restricted_field_group_placeholders] })
    admin_role2 = create_role({ name: 'Admin role 2', role_type: Role::ROLE_TYPES[:admin] })
    primary_ws = Workspace.primary_workspace.make_current
    ws_info = {
      workspace_info: [
        { workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: admin_role1.id }] }
      ]
    }
    agent = add_test_esm_agent(@account, ws_info)
    log_in(agent)
    field_group = create_user_field_group(UserFieldGroup::visibilities[:specific_admins], admin_role1, admin_role2)
    text_field = create_contact_field(cf_params({ field_type: 'custom_text', label: 'test field', user_field_group_id: field_group.id }))
    user_id = @account.agents.sample.user_id
    model_hash = {
                    'name': 'send_email_to_requester',
                    'email_subject': "email to grouo {{ticket.requester.#{text_field.name}}}",
                    'email_body': '<p>this is a test message</p>rn'
                  }
    supervisor_rule = create_custom_supervisor_rule(model_hash, [{ name: @ticket_single_lookup.prefered_ff_col, field_type: @ticket_single_lookup.field_type, getter: 'lookup_fields', operator: 'includes_any', value: [user_id.to_s] }])
    supervisor_rule.reload
    expected_message = "Some of the fields you've chosen are restricted and may not be displayed to users without the required permissions."
    get :edit, params: { id: supervisor_rule.id }
    parsed_html = Nokogiri::HTML(response.body)
    warning_element = parsed_html.at_css('div.banner-content')
    expect(warning_element.text.strip).to eq(expected_message)
  ensure
    field_group.destroy
  end

  it "should clone a supervisor rule" do
    get :clone_rule, params: { id: @test_supervisor_rule.id }
    response.should render_template "admin/supervisor_rules/clone_rule"
    (@test_supervisor_rule.id == assigns(:va_rule).id).should be true
    (@test_supervisor_rule.action_data == assigns(:va_rule).action_data).should be true
    (@test_supervisor_rule.filter_data == assigns(:va_rule).filter_data).should be true
  end

  it "should update a supervisor rule" do
    put :update, params: {:va_rule=>{"name"=>@test_supervisor_rule.name+" - temp", "description"=>Faker::Lorem.sentence(word_count: 3)},
                  :filter_data=>[{:name=>"subject", :operator=>"is", :value=>"temp"}].to_json,
                  :filter=>"end", :name=>"status", :operator=>"is", :value=>"6",
                  :action_data=>[{:name=>"status", :value=>"6"}].to_json, :id=>@test_supervisor_rule.id}
    @account.all_supervisor_rules.find_by(id: @test_supervisor_rule.id).action_data.should_not be_eql(@test_supervisor_rule.action_data)
  end

  it 'should create a supervisor rule with add_task action' do
    post :create, params: { va_rule: {name: 'Supervisor with task action', description: Faker::Lorem.sentence(word_count: 3) },
                  filter_data: [{ name: 'subject', operator: 'is', value: 'temp' }].to_json,
                  filter: 'end', name: 'status', operator: 'is', value: '6',
                  action_data: [{ name: 'add_task', add_task1: { workspace_id: '2', add_task1: 'task - title', note: 'task - note', group_belongs: '', assign_to: '0', notify_before: '0', due_in: '1800'}, identity: 'add_task1'} ].to_json }
    assert_response(302)
  end

  it "should update a supervisor rule" do
    put :update, params: {va_rule: {name: @test_supervisor_rule.name + ' - temp', description: Faker::Lorem.sentence(word_count: 3)},
                  filter_data: [{name: 'subject', operator: 'is', value: 'temp'}].to_json,
                  filter: 'end', name: 'status', operator: 'is', value: '6',
                  action_data: [{name: 'status', value: '6'}].to_json, id: @test_supervisor_rule.id}
    @account.all_supervisor_rules.find_by(id: @test_supervisor_rule.id).action_data.should_not be_eql(@test_supervisor_rule.action_data)
  end

  it "should update a supervisor rule" do
    put :update, params: {va_rule: {name: @test_supervisor_rule.name + ' - temp', description: Faker::Lorem.sentence(word_count: 3)},
                  filter_data: [{name: 'subject', operator: 'is', value: 'temp'}].to_json,
                  filter: 'end', name: 'status', operator: 'is', value: '6',
                  id: @test_supervisor_rule.id}
    @account.all_supervisor_rules.find_by(id: @test_supervisor_rule.id).should_not be_nil
  end

  it "should not update a supervisor rule when invalid data in action_data" do
    user_field_group1 = UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
    ContactField.find_by(name: 'description').update(user_field_group_id: user_field_group1.id)
    put :update, params: {va_rule: {name: @test_supervisor_rule.name + ' - temp', description: Faker::Lorem.sentence(word_count: 3)},
                  filter_data: [{name: 'subject', operator: 'is', value: 'temp'}].to_json,
                  filter: 'end', name: 'status', operator: 'is', value: '6',
                  action_data: [{name: 'send_email_to_requester', email_subject: '{{ticket.requester.name}}{{ticket.requester.description}}', email_body: '<p>{{ticket.requester.name}}{{ticket.requester.description}}<br></p> '}].to_json,
                  id: @test_supervisor_rule.id}
    @account.all_supervisor_rules.find_by(id: @test_supervisor_rule.id).should_not be_nil
  end

  it "should delete a supervisor rule" do
    delete_supervisor_id = create_supervisor_rule({:account_id => @account.id}).id
    delete :destroy, params: { id: delete_supervisor_id }
    @account.all_supervisor_rules.find_by(id: delete_supervisor_id).should be_nil
  end

  it "should active and deactivate supervisor rule" do
    supervisor_rule =create_supervisor_rule({:account_id => @account.id})
    put :activate_deactivate,  params: {:va_rule=>{:active=>"false"},:id =>supervisor_rule.id}
    @account.all_supervisor_rules.find_by(id: supervisor_rule.id).active.should be_eql(false)
    put :activate_deactivate,  params: {:va_rule=>{:active=>"true"},:id =>supervisor_rule.id}
    @account.all_supervisor_rules.find_by(id: supervisor_rule.id).active.should be_eql(true)
  end

  it 'should create a supervisor rule with lookup field' do
    user_id = @account.agents.sample.user_id
    supervisor_rule = create_custom_supervisor_rule({name: 'status', value: @account.ticket_status_values_from_cache.sample.status_id}, [{ name: @ticket_single_lookup.prefered_ff_col, field_type: @ticket_single_lookup.field_type, getter: 'lookup_fields', operator: 'includes_any', value: [user_id.to_s] }])
    supervisor_rule.reload
    get :edit, params: { id: supervisor_rule.id }
    response.should render_template 'admin/supervisor_rules/edit'
  end

  describe 'ESM scenarios' do
    before_all do
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
      @test_object = Object.new.extend(AutomationControllerMethods)
    end

    it "should go to the index page" do
      allow_any_instance_of(Admin::SupervisorRulesController).to receive(:can_add_ws_condition?).and_return(true)
      get 'new'
      response.should render_template "admin/supervisor_rules/new"
    end

    it "should test custom status in esm" do
      allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return(false)
      create_custom_status = create_ticket_custom_status(Faker::Lorem.word)
      allow_any_instance_of(Admin::SupervisorRulesController).to receive(:can_add_ws_condition?).and_return(true)
      primary_ws = Workspace.primary_workspace
      primary_ws.make_current
      @account.ticket_fields.create(name: 'default_category', label: 'default_category', label_in_portal: 'Issue related to', description: 'Default Category', position: 0, required: true, required_for_closure: true, field_type: 'default_category', editable_in_portal: true, visible_in_portal:  true )
      Helpdesk::TicketField.where(account_id: @account.id).each do |field|
        mapping = Helpdesk::TicketFieldWsMapping.find_by(position: field.position, field_id: field.id, workspace_id: @primary_ws.display_id)
        Helpdesk::TicketFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: primary_ws.display_id) unless mapping
      end
      allow_any_instance_of(Workspace).to receive(:ticket_fields_from_cache).and_return(Helpdesk::TicketField.all)
      get 'new'
      status = Helpdesk::TicketStatus.last
      expect(response.status).to eq(200)
      expect(status[:name]).to be_eql(create_custom_status[:name])
    ensure
      create_custom_status&.destroy
    end
  end

  describe "GET #new" do

    it "returns condition fields **without grouping** when the request is **not for a supervisor rules controller**" do
      allow(controller).to receive(:supervisor_rules_controller?).and_return(false)

      get :new
      filter_defs = JSON.parse(assigns(:filter_defs))

      expect(filter_defs).to be_a(Hash)
      expect(filter_defs.keys).to contain_exactly('ticket', 'requester')
      subject_field = filter_defs['ticket'].find { |field| field['name'] == 'subject' }
      expect(subject_field).not_to include('evaluate_on' => 'ticket')
    end

    it "should return condition fields **with grouping** when the request is **for supervisor rules controller**" do

      get :new
      filter_defs = JSON.parse(assigns(:filter_defs))

      expect(filter_defs).to be_a(Array)
      ticket_fields = filter_defs.find { |field| field["name"] == I18n.t('admin.workflow.ticket_fields') }

      expect(ticket_fields["fields"].map { |field| field["name"] }).to include("subject")
      expect(ticket_fields["fields"]).to all(include("evaluate_on"))
      expect(ticket_fields["fields"]).to all(include("visible" => true))
    end

    it "does not include category in condition fields with grouping when 'default_category' feature is not present" do
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:default_category).and_return(false)

      get :new
      filter_defs = JSON.parse(assigns(:filter_defs))
      ticket_fields = filter_defs.find { |field| field["name"] == I18n.t('admin.workflow.ticket_fields') }
      expect(ticket_fields["fields"].none? { |hash| hash['name'] == 'category' }).to be true
    end

    it "should change value of department name to company name when 'msp_plugin' feature is present" do
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:msp_plugin).and_return(true)

      get :new
      filter_defs = JSON.parse(assigns(:filter_defs))
      ticket_fields = filter_defs.find { |field| field["name"] == I18n.t('admin.workflow.ticket_fields') }
      dept_name_field = ticket_fields["fields"].find { |field| field["name"] == "department_name" }
      expect(dept_name_field['value']).to be_eql(I18n.t('company_name'))
    end

    it "resolve_dropdown_field_choices should not modify the field when given name is unknown" do
      field = { name: 'test', value: 'test', operatortype: 'choicelist', domtype: 'domtype', evaluate_on: 'ticket' }
      original_field = field.dup

      subject.send(:resolve_dropdown_field_choices, field)
      expect(field).to eq(original_field)
    end

    context 'agents data in supervisor rules in esm' do

      let!(:agent1) { add_test_agent(Account.current, { workspace_info: [{ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [] }] }) }
      let!(:agent2) { add_test_agent(Account.current, { workspace_info: [{ workspace_id: Workspace.primary_workspace_display_id, observer_of: [], member_of: [], roles: [] }] }) }

      it 'should return all agents for the global supervisor rule' do
        get :new, params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
        agent_ids = assigns(:agents).map { |id, _| id }
        expect(agent_ids).to include(agent1.id, agent2.id)
      end

      it 'should return only agents with workspace privileges for the local supervisor rule' do
        get :new, params: { workspace_id: Workspace.primary_workspace_display_id }
        agent_ids = assigns(:agents).map { |id, _| id }
        expect(agent_ids).to include(agent2.id)
        expect(agent_ids).not_to include(agent1.id)
      end

    end
  end

  context ' :MSP scenarios: ', account_mode: :msp do

    describe 'GET #new' do
      it 'should not contain ticket_type in filter_hash' do
        get :new
        filter_defs = JSON.parse(assigns(:filter_defs))

        expect(filter_defs.any? { |field| field["name"] == 'ticket_type' }).to be_falsey
      end

      it 'should return ticket department as autocomplete_select' do
        get :new
        filter_defs = JSON.parse(assigns(:filter_defs))

        ticket_fields = filter_defs.find { |field| field["name"] == I18n.t('admin.workflow.ticket_fields') }
        dept_name_field = ticket_fields["fields"].find { |field| field["name"] == "departments" }
        expect(dept_name_field['domtype']).to eql('autocompelete_select')
      end

      it 'should contain supported contact custom fields in filter_hash if contact has custom fields' do
        custom_text_field = create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'Test Text Field'))
        custom_checkbox_field = create_contact_field(cf_params(type: "boolean", field_type: 'custom_checkbox', label: 'Test checkbox Field'))
        custom_dropdown_field = create_contact_field(cf_params(type: 'text', field_type: 'custom_dropdown', label: 'sample_dropdown', editable_in_signup: 'true'))

        get :new
        filter_defs = JSON.parse(assigns(:filter_defs))
        contact_fields = filter_defs.find { |field| field["name"] == I18n.t('admin.supervisor_rule.contact_fields.label') }

        expect(contact_fields["fields"].any? { |field| field["name"] == custom_checkbox_field.name }).to be_truthy
        expect(contact_fields["fields"].any? { |field| field["name"] == custom_dropdown_field.name }).to be_truthy
        expect(contact_fields["fields"].any? { |field| field["name"] == custom_text_field.name }).to be_falsey
      end

      context ' :client fields: ' do

        before(:each) do
          workspace_form_setup
          @workspace = create_workspaces
        end

        def workspace_form_setup
          @account.workspace_form.destroy if @account.workspace_form
          workspace_form = @account.build_workspace_form(name: 'Workspace Form'.freeze, fields: FormService::ClientFields.get_default_fields)
          workspace_form.save!
        end

        def form
          @account.workspace_form_from_cache
        end

        def field_class
          WorkspaceFormField
        end

        it 'should contain supported client custom fields in filter_hash if client has custom fields for global supervisor rules ' do
          create_custom_field(:boolean)
          create_custom_field(:text)

          get :new, params: {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}
          filter_defs = JSON.parse(assigns(:filter_defs))

          client_fields = filter_defs.find { |field| field["name"] == I18n.t('admin.supervisor_rule.client_fields.label') }
          expect(client_fields["fields"].any? { |field| field["field_type"] == 'custom_checkbox' }).to be_truthy
          expect(client_fields["fields"].any? { |field| field["field_type"] == 'custom_text' }).to be_falsey
        end

      end

      context 'agents data in supervisor rules in msp' do
        let!(:agent1) { add_test_agent(Account.current, { workspace_info: [{ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [] }] }) }
        let!(:agent2) { add_test_agent(Account.current, { workspace_info: [{ workspace_id: Workspace.primary_workspace_display_id, observer_of: [], member_of: [], roles: [] }] }) }

        shared_examples 'returns agents for the supervisor rule' do |workspace_type, workspace_id|
          it "should return all agents for #{workspace_type} supervisor rule" do
            get :new, params: { workspace_id: workspace_id }
            agent_ids = assigns(:agents).map { |id, _| id }
            expect(agent_ids).to include(agent1.id, agent2.id)
          end
        end

        include_examples 'returns agents for the supervisor rule', :global, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        include_examples 'returns agents for the supervisor rule', :local, Workspace.primary_workspace_display_id
      end

    end

    describe 'GET #edit' do
      it 'should add_init_selection if ids present in rule for autocompelete_select fields' do
        test_dept = @account.departments.create(name: 'test_loc1', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        test_loc = @account.cmdb_locations.create(name: 'test_loc1', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

        filter_data = [
          {name: 'workspace_id', operator: 'includes_any', value: [Account.current.workspaces.first.display_id], evaluate_on: 'ticket'},
          {name: 'departments', operator: 'includes_any', value: [test_dept.id], evaluate_on: 'ticket'},
          {name: 'location', operator: 'includes_any', value: [test_loc.id], evaluate_on: 'ticket'},
        ]
        action_data = {name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]}
        supervisor_rule = create_custom_supervisor_rule(action_data, filter_data, 1, 'all', Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

        get :edit, params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, id: supervisor_rule.id }
        filter_defs = JSON.parse(assigns(:filter_defs))
        ticket_fields = filter_defs.find { |field| field["name"] == I18n.t('admin.workflow.ticket_fields') }
        contact_fields = filter_defs.find { |field| field["name"] == I18n.t('admin.supervisor_rule.contact_fields.label') }
        workspace_field = ticket_fields["fields"].find { |field| field["name"] == 'workspace_id' }
        dept_name_field = ticket_fields["fields"].find { |field| field["name"] == 'departments' }
        loc_field = contact_fields["fields"].find { |field| field["name"] == 'location' }

        [workspace_field, dept_name_field, loc_field].each do |data|
          expect(data["init_selection"]).to be_present
        end
      end
    end
  end

end
