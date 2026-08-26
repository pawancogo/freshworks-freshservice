require 'spec_helper'

describe Support::Catalog::ItemsController do 
  include Catalog::ItemHelper
  include RolesHelper
  include MobileHelper
  include GroupHelper
  include Itil::RequesterGroupHelper
  include AttachmentHelper
  setup :activate_authlogic

  before(:each) do
    login_admin
  end

  before_all do
    @category = create_service_category
    @group = @account.groups.first
    @group_role = create_ticket_group_role
    group_role_arr = [{ role_id: @group_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
    @group_agent = add_test_agent(@account, {user_roles_attributes: group_role_arr, group_id: @group.id})
    @restricted_role = create_ticket_restricted_role
    restricted_role_arr = [{ role_id: @restricted_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
    @restricted_agent = add_test_agent(@account, {user_roles_attributes: restricted_role_arr})
    @admin_agent = get_admin
    @requester_group = create_requester_group(@account)
    @requester_group_user = add_new_user(@account, requester_group_ids: [@requester_group.id])
    @requester_group_item = create_service_item(@category.id, group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level], requester_group_visibilities: {group_id: @requester_group.id})
  end

  let(:item) { create_service_item(@category.id) }
  let(:service_request) { create_service_request }

  describe "#index" do
    context 'when filter is not frequently_requested' do
      it 'go to the Index page' do
        5.times { create_service_item(@category.id) }
        get :index, format: :html
        expect(response).to be_successful
        response.should render_template 'support/catalog/items/index'
        assigns[:items].each do |catalog_item|
          response.body.should =~ /#{catalog_item.name}/
        end
      end
    end

    context 'when filter is frequently_requested' do
      it 'sends the frequently reseted items' do
        current_popular_ids = Catalog::Item.popular_services.map(&:id)
        get :index, params: { filter: 'frequently_requested' }, format: :nmobile
        response_item_ids = JSON.parse(response.body)['items'].map { |item| item['id'] }
        expect(response_item_ids).to match_array(current_popular_ids)
      end
    end
  end

  describe "#show" do

    it 'should go to the Show page' do
      get :show, :format => 'html', params: { :id => item.display_id }
      expect(response).to be_successful
      response.should render_template "support/catalog/items/show"
      response.body.should =~ /#{item.name}/
    end

    context 'when freddy trace id is present' do
      it 'calls freddy feedback' do
        log_in(create_dummy_customer)
        item = create_service_item(@category.id)
        params = { id: item.display_id, trace_id: '1234' }
        expect_any_instance_of(ServiceBot::Freddy::Feedback).to receive(:call)
        get :show, params: params, format: :json
      end
    end

    context 'when freddy trace id is not present' do
      it 'does not call freddy feedback' do
        log_in(create_dummy_customer)
        item = create_service_item(@category.id)
        params = { id: item.display_id }
        expect_any_instance_of(ServiceBot::Freddy::Feedback).not_to receive(:call)
        get :show, params: params, format: :json
      end
    end
  end

  it_should_behave_like 'Requester Visibility - Mobile'

  it 'should redirect_to support portal when an agent with group access agent creates a service request for himself' do
    log_in(@group_agent)
    post :purchase_order, :format => 'html', params: { :requester_email => @group_agent.email, :requested_for_email => @group_agent.email,
         :is_parent => "", :requested_item_values => { "#{item.display_id}" => { :item_id => "#{item.id}", :requested_item_value_attributes => {  } }}, :id => "#{item.display_id}" }
    response.body.should be_eql("<html><body>You are being <a href=\"#{support_ticket_url(@account.tickets.find_by(id: @account.requested_catalog_items.find_by(item_id: item.id).service_request_id).display_id)}\">redirected</a>.</body></html>")
  end

  it 'should redirect_to helpdesk tickets with access denied message when an agent with group access agent creates a service request for someone else' do
    log_in(@group_agent)
    post :purchase_order, :format => 'html', params: { :requester_email =>Faker::Internet.email, :requested_for_email => Faker::Internet.email, :is_parent => "", 
         :requested_item_values => { "#{item.display_id}" => { :item_id => "#{item.id}", :requested_item_value_attributes => {  } }}, :id => "#{item.display_id}" }
    flash[:notice].should be_eql("You are not allowed to access this page!") 
    response.body =~ /redirected/
  end

  it_should_behave_like 'Support-Purchase Order'

  it 'should not create service request when item_id isnt valid for a single service item' do
    @user = create_dummy_customer
    log_in(@user)
    item_1 = create_service_item(@category.id)
    item_2=create_service_item(@category.id)
    requested_for_email = Faker::Internet.email
    post :purchase_order, params: { "requested_for" => requested_for_email,
      :requested_item_values => {"#{item_1.display_id}"=>{"item_id"=>item_2.id,"selected"=>"true"}}, :id => item_1.display_id }
    if @account.restricted_helpdesk?
      expect(flash[:notice]).to eql I18n.t('catalog.service_request.valid_requester_err', emails: h(requested_for_email))
    else
      expect(flash[:notice]).to eql I18n.t("catalog.service_request.item_access_denied_error")
    end
    expect(response).to have_http_status(302)

  end

  it 'should not update ticket when requester cannot edit that field' do
    log_in(create_dummy_customer)
    item = create_catalog_item_with_2_custom_fields
    item.custom_fields.first.field_options['requester_can_edit'] = 'false'
    item.save
    field_data = { item.custom_fields.first.name => 'Text' }
    post :purchase_order, format: 'html', params: { requester_email: Faker::Internet.email, requested_for_email: Faker::Internet.email, is_parent: '',
                                                       requested_item_values: { item.display_id.to_s => { item_id: item.id, requested_item_value_attributes: field_data } }, id: item.display_id }
    expect(response).to have_http_status(302)
  end

  it 'should not create service request when item_id isnt valid for a bundle item' do
    @user = create_dummy_customer
    log_in(@user)
    item = create_service_item_with_additional_items(@category.id, true)
    first_additional_item = item.item_mappings.first
    item1_display=first_additional_item.additional.display_id
    second_additional_item=item.item_mappings.second
    item2_display=second_additional_item.additional.display_id
    post :purchase_order, params: { "requested_for"=>Faker::Internet.email,
         :requested_item_values => {"#{item.display_id}"=>{"item_id"=>item.id,"selected"=>"true"},"#{item1_display}"=>{"item_id"=>second_additional_item.additional_item_id,"selected"=>"true"},"#{item2_display}"=>{"item_id"=>first_additional_item.additional_item_id,"selected"=>"true"}}, :id => item.display_id }
     expect(flash[:notice]).to eql I18n.t("catalog.service_request.bundle_item_access_denied_error")
     expect(response).to have_http_status(302)
  end

  it_should_behave_like :ItemMethods

  context 'when item has attachment mandatory' do
    it 'should raise a service request with attachment' do
      log_in(create_dummy_customer)
      service_item = create_service_item( @category.id, { attachment_visibility: 'true', attachment_mandatory: 'true' } )
      attachment = create_user_draft_attachment
      post :purchase_order, params: { requester_email: @customer.email, request_item_file: attachment.id,
        requested_item_values: { "#{service_item.display_id}": { item_id: "#{service_item.id}", selected: true, requested_item_value_attributes: {  } }},
        id: "#{service_item.display_id}" }, format: :html
      expect(response).to have_http_status(302)
      expect(response.body).to eql("<html><body>You are being <a href=\"#{support_ticket_url(@account.tickets.find_by(id: @account.requested_catalog_items.find_by(item_id: service_item.id).service_request_id).display_id)}\">redirected</a>.</body></html>")
    end

    it 'should not raise a service request without attachment' do
      log_in(create_dummy_customer)
      service_item = create_service_item( @category.id, { attachment_visibility: 'true', attachment_mandatory: 'true' } )
      post :purchase_order, params: { requester_email: @customer.email,
        requested_item_values: { "#{service_item.display_id}": { item_id: "#{service_item.id}", selected: true, requested_item_value_attributes: {  } }},
        id: "#{service_item.display_id}" }, format: :html
      expect(response).to have_http_status(302)
      expect(flash[:error]).to eql(I18n.t('project.attachment_save_failed'))
    end

    it 'should not raise a service request without attachment when business rules applied on other fields' do
      @account.features.business_rules.create
      service_item = create_service_item( @category.id, { attachment_visibility: 'true', attachment_mandatory: 'true' } )
      rule_data = {'action_data': {'action': [{'name': ['cf_test_1'], 'property': 'unmandate'}]}, 'condition_data': {'all': nil}}
      business_rule = FactoryBot.build(:business_rule, rule_data: rule_data, flags: 1, item_id: service_item.id)
      business_rule.save(validate: false)
      allow(service_item).to receive(:business_rules).and_return([business_rule])
      log_in(create_dummy_customer)
      post :purchase_order, params: { requester_email: @customer.email,
        requested_item_values: { "#{service_item.display_id}": { item_id: "#{service_item.id}", selected: true, requested_item_value_attributes: {  } }},
        id: "#{service_item.display_id}" }, format: :html
      expect(response).to have_http_status(302)
      expect(flash[:error]).to eql(I18n.t('project.attachment_save_failed'))
      @account.features.business_rules.destroy
    end

    it 'should raise a service request without attachment when business rules applied on attachment with unmandate property' do
      @account.features.business_rules.create
      service_item = create_service_item( @category.id, { attachment_visibility: 'true', attachment_mandatory: 'true' } )
      rule_data = {'action_data': {'action': [{'name': ['attachment_ids'], 'property': 'unmandate'}]}, 'condition_data': {'all': nil}}
      business_rule = FactoryBot.build(:business_rule, rule_data: rule_data, flags: 1, item_id: service_item.id)
      business_rule.save(validate: false)
      allow_any_instance_of(Catalog::Item).to receive(:business_rules).and_return([business_rule])
      log_in(create_dummy_customer)
      post :purchase_order, params: { requester_email: @customer.email,
        requested_item_values: { "#{service_item.display_id}": { item_id: "#{service_item.id}", selected: true, requested_item_value_attributes: {  } }},
        id: "#{service_item.display_id}" }, format: :html
      expect(response).to have_http_status(302)
      expect(response.body).to eql("<html><body>You are being <a href=\"#{support_ticket_url(@account.tickets.find_by(id: @account.requested_catalog_items.find_by(item_id: service_item.id).service_request_id).display_id)}\">redirected</a>.</body></html>")
      @account.features.business_rules.destroy
    end

    it 'should raise a service request with attachment in mobile app' do
      allow_any_instance_of(Support::Catalog::ItemsController).to receive(:is_native_mobile?).and_return(true)
      log_in(create_dummy_customer)
      service_item = create_service_item( @category.id, { attachment_visibility: 'true', attachment_mandatory: 'true' } )
      attachment = create_user_draft_attachment
      post :purchase_order, params: { requester_email: @customer.email, request_item_file: attachment.id,
        requested_item_values: { "#{service_item.display_id}": { item_id: "#{service_item.id}", selected: true, requested_item_value_attributes: {  } }},
        id: "#{service_item.display_id}" }, format: :html
      expect(response).to have_http_status(302)
    end
  end

  context "Mobile API" do
    before(:each) do
      @user = create_dummy_customer
      api_login
      @request.env['HTTP_AUTHORIZATION'] =  ActionController::HttpAuthentication::Basic.encode_credentials(@user.mobile_auth_token,"X")
    end

    it 'should respond with items index JSON' do
      get :index
      expect(response).to be_successful
      (JSON.parse(response.body).keys & APIHelper::CATALOG_INDEX_KEYS).should be_eql APIHelper::CATALOG_INDEX_KEYS
    end

    it 'should respond with item show JSON' do
      get :show, params: { :id => item.display_id }
      expect(response).to be_successful
      (JSON.parse(response.body).keys & APIHelper::CATALOG_SHOW_KEYS).should be_eql APIHelper::CATALOG_SHOW_KEYS
    end
  end
  
  context "with service item visibility" do
    before_all do
      login_admin
      @sd_agent_role = @account.roles.find_by(name: "IT Agent")
      @group_a = create_group(@account)
      @group_b = create_group(@account)
      @requester_group_a = create_requester_group(@account)
      @requester_group_b = create_requester_group(@account)
      ws_info_a = {
        workspace_info: [
          { workspace_id: Workspace.primary_workspace_display_id, observer_of: [], member_of: [@group_a.id], roles: [{ role_id: @sd_agent_role.id, role_type: 2 }] }
        ]
      }
      ws_info_b = {
        workspace_info: [
          { workspace_id: Workspace.primary_workspace_display_id, observer_of: [], member_of: [@group_b.id], roles: [{ role_id: @sd_agent_role.id, role_type: 2 }] }
        ]
      }
      @agent_with_group_a = add_test_esm_agent(@account, ws_info_a)
      @agent_with_group_b = add_test_esm_agent(@account, ws_info_b)
      @requester_with_group_a = add_new_user(@account, requester_group_ids: [@requester_group_a.id] )
      @requester_with_group_b = add_new_user(@account, requester_group_ids: [@requester_group_b.id] )
      @fs_category = create_service_category
      @item_with_fs_category_agent_group_a = create_service_item(@fs_category.id, name: '0 fs category and agent group a item', agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: {group_id: @group_a.id} )
      @item_with_agent_group_a = create_service_item(@category.id, name: '0 agent group a item', agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: {group_id: @group_a.id} )
      @item_with_agent_group_b = create_service_item(@category.id, name: '0 agent group b item', agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: {group_id: @group_b.id} )
      @all_agents_requester_item = create_service_item(@category.id, name: "0 no group item")
      @item_with_requester_group_a = create_service_item(@category.id, name: "0 requester group a item", group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level], requester_group_visibilities: {group_id: @requester_group_a.id} )
      @item_with_requester_group_b = create_service_item(@category.id, name: "0 requester group b item", group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level], requester_group_visibilities: {group_id: @requester_group_b.id} )
    end

    it_should_behave_like 'Support-Purchase Order'

    it 'should not raise a SR when logged in user raises a item for agent without visibility to that item' do
      log_in(@requester_with_group_a)
      post :purchase_order, format: 'html', params: { requester_email: @agent_with_group_b.email, requested_for: @agent_with_group_b.email, requested_item_values: { @item_with_agent_group_a.display_id.to_s => { "item_id": @item_with_agent_group_a.id, selected: 'true'} }, id: @item_with_agent_group_a.display_id }
      expect(flash[:notice]).to eq I18n.t("catalog.service_request.item_access_denied_error")
    end

    it 'should raise a SR when logged in user raises a item for agent with visibility to that item' do
      log_in(@requester_with_group_b)
      post :purchase_order, format: 'html', params: { requester_email: @agent_with_group_b.email, requested_for: @agent_with_group_b.email, requested_item_values: { @item_with_agent_group_b.display_id.to_s => { "item_id": @item_with_agent_group_b.id, selected: 'true'} }, id: @item_with_agent_group_b.display_id }
      expect(assigns[:service_request].requested_catalog_items.map(&:item_id)).to include(@item_with_agent_group_b.id)
    end

    it 'should raise a SR when logged in user raises a item for admin agent without visibility to that item' do
      log_in(@requester_with_group_a)
      post :purchase_order, format: 'html', params: { requester_email: @admin_agent.email, requested_for: @admin_agent.email, requested_item_values: { @item_with_agent_group_a.display_id.to_s => { "item_id": @item_with_agent_group_a.id, selected: 'true'} }, id: @item_with_agent_group_a.display_id }
      expect(assigns[:service_request].requested_catalog_items.map(&:item_id)).to include(@item_with_agent_group_a.id)
    end

    it_should_behave_like 'Support-Purchase Order'

    it 'should not raise a SR when logged in user raises a item for agent without visibility to that item' do
      log_in(@requester_with_group_a)
      post :purchase_order, format: 'html', params: { requester_email: @agent_with_group_b.email, requested_for: @agent_with_group_b.email, requested_item_values: { @item_with_agent_group_a.display_id.to_s => { "item_id": @item_with_agent_group_a.id, selected: 'true'} }, id: @item_with_agent_group_a.display_id }
      expect(flash[:notice]).to eq I18n.t("catalog.service_request.item_access_denied_error")
    end

    it 'should raise a SR when logged in user raises a item for agent with visibility to that item' do
      log_in(@requester_with_group_b)
      post :purchase_order, format: 'html', params: { requester_email: @agent_with_group_b.email, requested_for: @agent_with_group_b.email, requested_item_values: { @item_with_agent_group_b.display_id.to_s => { "item_id": @item_with_agent_group_b.id, selected: 'true'} }, id: @item_with_agent_group_b.display_id }
      expect(assigns[:service_request].requested_catalog_items.map(&:item_id)).to include(@item_with_agent_group_b.id)
    end

    it 'should raise a SR when logged in user raises a item for admin agent without visibility to that item' do
      log_in(@requester_with_group_a)
      post :purchase_order, format: 'html', params: { requester_email: @admin_agent.email, requested_for: @admin_agent.email, requested_item_values: { @item_with_agent_group_a.display_id.to_s => { "item_id": @item_with_agent_group_a.id, selected: 'true'} }, id: @item_with_agent_group_a.display_id }
      expect(assigns[:service_request].requested_catalog_items.map(&:item_id)).to include(@item_with_agent_group_a.id)
    end

    describe "index" do
      it 'should show only categories and items which agent has visibility' do
        log_in(@agent_with_group_a)
        get :index, format: 'html'
        expect(response).to be_successful
        response.should render_template "support/catalog/items/index"
        expected_items = [@item_with_agent_group_a, @all_agents_requester_item, @item_with_requester_group_a, @item_with_requester_group_b, @item_with_fs_category_agent_group_a]
        expected_categories = [@category, @fs_category]
        actual_categories = assigns[:categories].map(&:id)
        expect(actual_categories).to include(*expected_categories.map(&:id))
        expect(actual_categories.uniq.length).to eq(actual_categories.length)
        expect(assigns[:items].map(&:id)).to include(*expected_items.map(&:id))
        expect(assigns[:items].map(&:id)).to_not include(@item_with_agent_group_b.id)
        expected_items.each do |item|
          response.body.should =~ /#{item.name}/
        end
        response.body.should_not =~ /#{@item_with_agent_group_b.name}/
      end

      it 'should not show categories and items which agent has no visibility' do
        log_in(@agent_with_group_b)
        get :index, format: 'html'
        expect(response).to be_successful
        response.should render_template "support/catalog/items/index"
        expected_items = [@item_with_agent_group_b, @all_agents_requester_item, @item_with_requester_group_a, @item_with_requester_group_b]
        unexpected_items = [@item_with_fs_category_agent_group_a, @item_with_agent_group_a]
        actual_categories = assigns[:categories].map(&:id)
        expect(actual_categories).to include(@category.id)
        expect(actual_categories).to_not include(@fs_category.id)
        expect(actual_categories.uniq.length).to eq(actual_categories.length)
        expect(assigns[:items].map(&:id)).to include(*expected_items.map(&:id))
        expected_items.each do |item|
          response.body.should =~ /#{item.name}/
        end
        unexpected_items.each do |item|
          response.body.should_not =~ /#{item.name}/
        end
      end

      it 'should show only categories and items which requester has visibility' do
        log_in(@requester_with_group_a)
        get :index, format: 'html'
        expect(response).to be_successful
        response.should render_template "support/catalog/items/index"
        expected_items = [@item_with_agent_group_a, @item_with_agent_group_b, @all_agents_requester_item, @item_with_requester_group_a, @item_with_fs_category_agent_group_a]
        expected_categories = [@category, @fs_category]
        actual_categories = assigns[:categories].map(&:id)
        expect(actual_categories).to include(*expected_categories.map(&:id))
        expect(actual_categories.uniq.length).to eq(actual_categories.length)
        expect(assigns[:items].map(&:id)).to include(*expected_items.map(&:id))
        expect(assigns[:items].map(&:id)).to_not include(@item_with_requester_group_b.id)
        expected_items.each do |item|
          response.body.should =~ /#{item.name}/
        end
        response.body.should_not =~ /#{@item_with_requester_group_b.name}/
      end

      it 'should not show categories and items which requester has no visibility' do
        log_in(@requester_with_group_b)
        get :index, format: 'html'
        expect(response).to be_successful
        response.should render_template "support/catalog/items/index"
        expected_items = [@item_with_fs_category_agent_group_a, @item_with_agent_group_a, @item_with_agent_group_b, @all_agents_requester_item, @item_with_requester_group_b]
        expected_categories = [ @category, @fs_category]
        unexpected_items = [ @item_with_requester_group_a]
        actual_categories = assigns[:categories].map(&:id)
        expect(actual_categories).to include(*expected_categories.map(&:id))
        expect(actual_categories.uniq.length).to eq(actual_categories.length)
        expect(assigns[:items].map(&:id)).to include(*expected_items.map(&:id))
        expected_items.each do |item|
          response.body.should =~ /#{item.name}/
        end
        unexpected_items.each do |item|
          response.body.should_not =~ /#{item.name}/
        end
      end

      it 'should show all categories and items for admin agent' do
        log_in(@admin_agent)
        get :index, format: 'html'
        expect(response).to be_successful
        response.should render_template 'support/catalog/items/index'
        expected_categories = [@category, @fs_category]
        actual_categories = assigns[:categories].map(&:id)
        expect(actual_categories).to include(*expected_categories.map(&:id))
        expect(actual_categories.uniq.length).to eq(actual_categories.length)
      end
    end

    describe "show" do
      it "should fetch item with group visibility for agent in that item's agent visible group" do
        log_in(@agent_with_group_a)
        get :show, params: { id: @item_with_fs_category_agent_group_a.display_id }, format: 'html'
        expect(response).to be_successful
        response.body.should =~ /#{@item_with_fs_category_agent_group_a.name}/
        expect(assigns[:item].id).to eq(@item_with_fs_category_agent_group_a.id)
      end

      it 'should redirect to access denied page when accessing show without agent visibility' do
        log_in(@agent_with_group_a)
        get :show, params: { id: @item_with_agent_group_b.display_id }, format: 'html'
        expect(response).to have_http_status(302)
        response.should redirect_to "/support/login"
      end
    end

    context "Mobile API with catalog visibility" do
      it_should_behave_like 'Requester Visibility - Mobile'

      it 'should return with all items for index as a agent' do
        skip("agents cannot access this endpoint via mobile")
        api_login(@agent_with_group_b)
        get :index
        expect(response).to be_successful
        actual_categories = assigns[:categories].map(&:id)
        (JSON.parse(response.body).keys & APIHelper::CATALOG_INDEX_KEYS).should be_eql APIHelper::CATALOG_INDEX_KEYS
        expect(actual_categories).to include(*[@category.id, @fs_category.id])
        expect(actual_categories.uniq.length).to eq(actual_categories.length)
        expect(assigns[:items].map(&:id)).to include(*[@item_with_agent_group_b.id])
      end

      it 'should show an item even without agent visibility' do
        skip("agents cannot access this endpoint via mobile")
        api_login(@agent_with_group_a)
        get :show, params: { id: @item_with_agent_group_b.display_id }
        expect(response).to be_successful
        (JSON.parse(response.body).keys & APIHelper::CATALOG_SHOW_KEYS).should be_eql APIHelper::CATALOG_SHOW_KEYS
        expect(assigns[:item].id).to eq(@item_with_agent_group_b.id)
      end

      it 'should show category if it contains items not visible to agent' do
        skip("agents cannot access this endpoint via mobile")
        api_login(@agent_with_group_a)
        new_category = create_service_category
        create_service_item(new_category.id, agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: {group_id: @group_b.id})
        get :index
        actual_categories = assigns[:categories].map(&:id)
        expect(actual_categories).to include(new_category.id)
      end
    end
  end
  describe '#purchase_oder' do

    context 'when ITEM_TYPE_FIELD_VALIDATION_ENABLED is enabled' do
      context 'when valid params are passed' do
        it 'creates service request' do
          user = create_dummy_customer
          log_in(user)
          sr_item = create_service_item(@category.id)
          add_custom_fields_to_item(sr_item)
          BaseRedis.set_key(Redis::RedisKeys::ITEM_TYPE_FIELD_VALIDATION_ENABLED, true)
          allow_any_instance_of(Support::Catalog::ItemsValidator).to receive(:valid?).and_return(true)
          post :purchase_order, params: {
            requested_item_values: {
              "#{sr_item.display_id}": {
                item_id: "#{sr_item.id}",
                requested_item_value_attributes: {
                }
              }
            },
            id: "#{sr_item.display_id}"
          }, format: :json
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'creates service request with default subject even if the subject is passed' do
          user = create_dummy_customer
          log_in(user)
          sr_item = create_service_item(@category.id)
          subject = Faker::Lorem.characters(number: 10)
          expected_subject = "Request for : #{sr_item.name}"
          add_custom_fields_to_item(sr_item)
          BaseRedis.set_key(Redis::RedisKeys::ITEM_TYPE_FIELD_VALIDATION_ENABLED, true)
          allow_any_instance_of(Support::Catalog::ItemsValidator).to receive(:valid?).and_return(true)
          post :purchase_order, params: {
            requested_item_values: {
              "#{sr_item.display_id}": {
                item_id: "#{sr_item.id}",
                requested_item_value_attributes: {
                }
              }
            },
            id: "#{sr_item.display_id}",
            subject: subject
          }, format: :json
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          parsed_response = JSON.parse(response.body)['service_request']
          expect(parsed_response['subject']).to eq(expected_subject)
          expect(parsed_response['subject']).not_to eq(subject)
        end

        it 'creates service request html format' do
          user = create_dummy_customer
          log_in(user)
          sr_item = create_service_item(@category.id)
          add_custom_fields_to_item(sr_item)
          BaseRedis.set_key(Redis::RedisKeys::ITEM_TYPE_FIELD_VALIDATION_ENABLED, true)
          allow_any_instance_of(Support::Catalog::ItemsValidator).to receive(:valid?).and_return(true)
          post :purchase_order, params: {
            requested_item_values: {
              "#{sr_item.display_id}": {
                item_id: "#{sr_item.id}",
                requested_item_value_attributes: {
                }
              }
            },
            id: "#{sr_item.display_id}"
          }
          expect(response).to have_http_status(302)
        end
      end
      context 'when invalid params are passed' do
        it 'returns unprocessable entity' do
          user = create_dummy_customer
          log_in(user)
          sr_item = create_service_item(@category.id)
          add_custom_fields_to_item(sr_item)
          BaseRedis.set_key(Redis::RedisKeys::ITEM_TYPE_FIELD_VALIDATION_ENABLED, true)
          allow_any_instance_of(Support::Catalog::ItemsValidator).to receive(:valid?).and_return(false)
          post :purchase_order, params: {
            requested_item_values: {
              "#{sr_item.display_id}": {
                item_id: "#{sr_item.id}",
                requested_item_value_attributes: {
                }
              }
            },
            id: "#{sr_item.display_id}"
          }, format: :json
          expect(response).to have_http_status(:unprocessable_entity)
        end
        it 'returns unprocessable entity html format' do
          user = create_dummy_customer
          log_in(user)
          sr_item = create_service_item(@category.id)
          add_custom_fields_to_item(sr_item)
          BaseRedis.set_key(Redis::RedisKeys::ITEM_TYPE_FIELD_VALIDATION_ENABLED, true)
          allow_any_instance_of(Support::Catalog::ItemsValidator).to receive(:valid?).and_return(false)
          post :purchase_order, params: {
            requested_item_values: {
              "#{sr_item.display_id}": {
                item_id: "#{sr_item.id}",
                requested_item_value_attributes: {
                }
              }
            },
            id: "#{sr_item.display_id}"
          }
          expect(response).to have_http_status(302)
        end
      end
    end

    context 'when ITEM_TYPE_FIELD_VALIDATION_ENABLED is disable' do
      it 'creates service request' do
        user = create_dummy_customer
        log_in(user)
        sr_item = create_service_item(@category.id)
        add_custom_fields_to_item(sr_item)
        BaseRedis.remove_key(Redis::RedisKeys::ITEM_TYPE_FIELD_VALIDATION_ENABLED)
        allow_any_instance_of(Support::Catalog::ItemsValidator).to receive(:valid?).and_return(true)
        post :purchase_order, params: {
          requested_item_values: {
            "#{sr_item.display_id}": {
              item_id: "#{sr_item.id}",
              requested_item_value_attributes: {
              }
            }
          },
          id: "#{sr_item.display_id}"
        }, format: :json
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'creates service request html format' do
        user = create_dummy_customer
        log_in(user)
        sr_item = create_service_item(@category.id)
        add_custom_fields_to_item(sr_item)
        BaseRedis.remove_key(Redis::RedisKeys::ITEM_TYPE_FIELD_VALIDATION_ENABLED)
        allow_any_instance_of(Support::Catalog::ItemsValidator).to receive(:valid?).and_return(true)
        post :purchase_order, params: {
          requested_item_values: {
            "#{sr_item.display_id}": {
              item_id: "#{sr_item.id}",
              requested_item_value_attributes: {
              }
            }
          },
          id: "#{sr_item.display_id}"
        }
        expect(response).to have_http_status(302)
      end
    end
  end
end
