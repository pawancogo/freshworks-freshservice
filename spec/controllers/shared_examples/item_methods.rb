shared_examples_for :ItemMethods do
	
	describe "#purchase_order" do

		it "should create a service request with requested items" do
			post :purchase_order, :format => 'html', params: { :requested_for => Faker::Internet.email, :requested_for_id => "", :is_parent => "", 
				:requested_item_values => { "#{item.display_id}" => { :item_id => "#{item.id}", :requested_item_value_attributes => {  } }}, :id => "#{item.display_id}" }
			path = request[:controller].eql?("support/catalog/items") ? support_ticket_path(assigns[:service_request]) : helpdesk_ticket_path(assigns[:service_request])
			response.should redirect_to path
		end

	end	

	describe "#fetch_catalog_items" do

		it "should fetch catalog requested items as JSON" do
			@category.reload
			10.times { create_service_item(@category.id) }
			get :fetch_catalog_items, params: { :category_id => "#{@category.id}" }, :format => 'nmobile'
			expect(response).to be_successful
			assigns[:items].select {|item| item.category_id == @category.id }.each do |catalog_item|
				response.body.should =~ /#{catalog_item.name}/
			end
		end

		it "should fetch catalog requested items as HTML" do
			10.times { create_service_item(@category.id) }
			get :fetch_catalog_items, params: { :category_id => "#{@category.id}" }, :format => 'html'
			expect(response).to be_successful
			response.should render_template "catalog/shared/_category_items"
			assigns[:items].select {|item| item.category_id == @category.id }.each do |catalog_item|
				response.body.should =~ /#{catalog_item.name}/
			end
		end

	end

	describe "#fetch_paginated_items" do

		it "should fetch catalog requested paginated items" do
			20.times { create_service_item(@category.id) }
			get :fetch_paginated_items, :format => 'html', params: { :category_id => @category.id }
			expect(response).to be_successful
			template = request[:controller].eql?("support/catalog/items") ? "support/catalog/items/_item" : "catalog/request_items/_item"
			response.should render_template template
			@category.catalog_items.active.visible.visible_to_user(User.current).includes(:icon).order(:name).paginate(:page => 1, :per_page => 20).each do |catalog_item|
				response.body.should =~ /#{catalog_item.name}/
			end
		end

	end

	describe "#search_catalog_items" do

		#Pending - Involves Elastic Search
		# it "should search catalog requested items as JSON" do
		# 	get :search_catalog_items, :search_term => "a"
		# 	expect(response).to be_successful
		# end

		#Pending - Involves Elastic Search
		# it "should search catalog requested items as HTML" do
		# 	# label = Faker::Lorem.characters(number: 30)
		# 	get :search_catalog_items, :search_term => "a", :format => 'html'
		# 	expect(response).to be_successful
		# 	response.body.should =~ /paginate-items-sr/
		# 	response.should render_template "catalog/shared/_category_items"
		# end

	end

	describe "#paginate_searched_items" do

		#Pending - Involves Elastic Search
		# it "should paginate catalog requested searched items" do
		# 	get :paginate_searched_items, :format => 'html'
		# 	expect(response).to be_successful
		# 	response.should render_template "catalog/request_items/_item"
		# 	response.body.should =~ /catalog-items/
		# end

	end

end

shared_examples_for 'Requester Visibility - Mobile' do
  before_all do
    @visible_category, @non_visible_category, @all_category = create_service_category, create_service_category, create_service_category
    @visible_requester_group, @non_visible_requester_group = create_requester_group(@account), create_requester_group(@account)
	@visible_category_visible_req_item = create_service_item(@visible_category.id, group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level], requester_group_visibilities: {group_id: @visible_requester_group.id} )
	@visible_category_non_req_item = create_service_item(@visible_category.id, group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level], requester_group_visibilities: {group_id: @non_visible_requester_group.id} )
    @non_visible_requester_group_item = create_service_item(@non_visible_category.id, group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level], requester_group_visibilities: {group_id: @non_visible_requester_group.id} )
    @all_visible_item = create_service_item(@all_category.id)
    @visible_requester, @non_visible_requester = add_new_user(@account, requester_group_ids: [@visible_requester_group.id] ), add_new_user(@account, requester_group_ids: [@non_visible_requester_group.id] )
  end

  it 'should show only categories with visible items' do
    api_login(@visible_requester)
    get :index
    expect(response).to be_successful
    actual_categories = assigns[:categories].map(&:id)
    (JSON.parse(response.body).keys & APIHelper::CATALOG_INDEX_KEYS).should be_eql APIHelper::CATALOG_INDEX_KEYS
    expect(actual_categories).to include(*[@visible_category.id, @all_category.id])
	expect(actual_categories).to_not include(@non_visible_category.id)
	expect(assigns[:categories].uniq.length).to eq(actual_categories.length)
  end

  it 'should show only items visible in that category' do
	api_login(@visible_requester)
	get :fetch_catalog_items, params: { category_id: @visible_category.id }, format: 'nmobile'
	expect(response).to be_successful
	actual_items = assigns[:items].map(&:id)
    expect(actual_items).to include(@visible_category_visible_req_item.id)
    expect(actual_items).to_not include(@visible_category_non_req_item.id)
  end

  it 'should not show category if it does not contain any items' do
	api_login(@visible_requester)
	new_category = create_service_category
	get :index
	expect(response).to be_successful
	actual_categories = assigns[:categories].map(&:id)
	expect(actual_categories).to_not include(new_category.id)
  end
end

shared_examples_for 'Support-Purchase Order' do
	it 'should not create a SR when logged in requester creates a SR for requester who doesnt have group visibility to the item' do
    user = add_new_user(@account)
    log_in(@requester_group_user)
    post :purchase_order, format: 'html', params: { requester_email: user.email, requested_for: user.email, requested_item_values: { @requester_group_item.display_id.to_s => { "item_id": @requester_group_item.id, selected: "true" } }, id: @requester_group_item.display_id }
    expect(flash[:notice]).to eq I18n.t("catalog.service_request.item_access_denied_error")
  end

  it 'should create a SR when logged-in user creates a SR for a requester with group visbility to the item' do
    user = add_new_user(@account, requester_group_ids: [@requester_group.id])
    log_in(@requester_group_user)
    post :purchase_order, format: 'html', params: { requester_email: user.email, requested_for: user.email, requested_item_values: { @requester_group_item.display_id.to_s => { "item_id": @requester_group_item.id, selected: 'true'} }, id: @requester_group_item.display_id }
    expect(assigns[:service_request].requested_catalog_items.map(&:item_id)).to include(@requester_group_item.id)
  end

  it 'should create a SR when logged-in requester raises a SR for agent' do
	log_in(@requester_group_user)
	post :purchase_order, format: 'html', params: { requester_email: @group_agent.email, requested_for: @group_agent.email, requested_item_values: { @requester_group_item.display_id.to_s => { "item_id": @requester_group_item.id, selected: 'true'} }, id: @requester_group_item.display_id }
	expect(assigns[:service_request].requested_catalog_items.map(&:item_id)).to include(@requester_group_item.id)
  end
end
