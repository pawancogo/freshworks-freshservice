require_relative '../../spec_helper' 

describe Wf::AssetFilterController do
  include Asset::AssetFilterHelper
  include Asset::AssetPersonalisedColumnsViewsHelper
  include WfFilterHelper
  include Redis::OthersRedis

  setup :activate_authlogic

  before do
    @account.reload
    login_admin
  end

  let(:asset_filter)  { create_wf_asset_filter(WfFilterHelper::ASSETPARAMS1) }

  after(:each) do 
    asset_filter.destroy
  end

  describe '#update_filter' do 
    
    it "should update a filter when edit_form is blank" do
      params = WfFilterHelper::ASSETPARAMS2.merge('id' => asset_filter.id)
      put :update_filter, params: params
      asset_filter.reload
      params_data_hash = JSON.parse params[:data_hash]
      asset_filter.data[:data_hash].should be_eql(params_data_hash)
      expect(response).to be_successful
      response.should render_template "wf/asset_filter/_reload_asset_views"
    end

    it "should update a filter when edit_form is true" do
      params = WfFilterHelper::ASSETPARAMS1.merge('id' => asset_filter.id)
      params[:filter_name] = "updated_name"
      params[:edit_form] = true
      put :update_filter, params: params
      asset_filter.reload
      asset_filter[:name].should be_eql(params[:filter_name])
      expect(response).to be_successful
      response.should render_template "wf/asset_filter/_reload_asset_views"
    end

    it "should not update a filter"do 
      params =  params = WfFilterHelper::ASSETPARAMS2.merge('id' => -1) #invlid id
      put :update_filter, params: params
      response.should render_template "wf/asset_filter/_reload_page"
    end 

    describe "#from unsaved_view" do

      before do
        @account.reload
        @filter = create_filter_of_type @account.ci_types.computer.id
        create_view(@filter)
        @personalised_columns = {"name" => "1", "ci_type_name" => "2"}
        @filter_params = {"filter_name"=>"unsaved_view", "wf_order"=>"created_at", "wf_order_type"=>"asc", "page"=>1, "total_entries"=>"0", "unsaved_view"=>true, "data_hash"=>[], "wf_per_page"=>50, "ci_type_id"=>"#{@account.ci_types.computer.id}", "trash"=>nil, "selected_columns"=>@personalised_columns}
        session_id = session[:session_id]
        @redis_key = Itil::RedisKeys::CMDB_ASSET_FILTERS % {account_id: @account.id, user_id: @agent.id, session_id: session_id}
        set_others_redis_key(@redis_key, @filter_params.to_json, 24.hours)
      end

      it "should update the custom filter with customized columns stored in redis" do
        params = {"filter_id"=>@filter.id, "filter_name"=>"#{@filter.name}", "data_hash"=>"[]", "ci_type_id"=>"#{@account.ci_types.computer.id}", "wf_model"=>"Cmdb::ConfigItem", "wf_order"=>"created_at", "wf_order_type"=>"desc", "visibility"=>{"visibility"=>"3"}, "unsaved"=>"true", "is_custom_column"=>"true", "ci_type_changed"=>"false", "id"=>"#{@filter.id}"}
        put :update_filter, params: params
        expect(response).to be_successful
        @filter.reload.current_user_view.data_set["columns"].eql?(@personalised_columns)
      end

      it 'should update a filter when Asset Type is changed' do
        params = {"filter_id"=>@filter.id, "filter_name"=>"#{@filter.name}", "data_hash"=>"[]", "ci_type_id"=>"#{@account.ci_types.laptop.id}", "wf_model"=>"Cmdb::ConfigItem", "wf_order"=>"created_at", "wf_order_type"=>"desc", "visibility"=>{"visibility"=>"3"}, "unsaved"=>"true", "is_custom_column"=>"false", "ci_type_changed"=>"true", "id"=>"#{@filter.id}"}
        put :update_filter, params: params
        expect(response).to be_successful
        @filter.reload.data[:ci_type_id].to_i.should be_eql(@account.ci_types.laptop.id)
      end

    end

  end

  describe '#save_filter' do
    
    it "should save a new filter" do
      @account.enable_advanced_cloud_hierarchy_migration!
      user = add_new_user(@account, { email: Faker::Internet.email, active: 1})
      log_in(user)

      filter_name = Faker::Name.name
      params = WfFilterHelper::ASSETPARAMS1.merge('filter_name' => filter_name)
      params[:visibility] = params[:custom_asset_filter]['visibility'].symbolize_keys
      post :save_filter, params: params
      asset_filter = scoper.find_by(name: filter_name)
      params_data_hash = JSON.parse params[:data_hash]
      asset_filter.data[:data_hash].should be_eql(params_data_hash)
      expect(assigns(:success_msg)).to eq I18n.t(:'flash.filter.save_success')
      expect(response).to be_successful
      response.should render_template "wf/asset_filter/_reload_asset_views"
      @account.clear_advanced_cloud_hierarchy_migration!
    end

    it "should not save a new filter with errors" do
      params = WfFilterHelper::ASSETPARAMS1.merge('filter_name' => nil)
      params[:visibility] = params[:custom_asset_filter]['visibility'].symbolize_keys
      post :save_filter, params: params
      expect(assigns(:error_msg)).not_to eq nil
    end

    describe "#from unsaved_view" do

      before do
        @account.reload
        @filter = create_filter_of_type @account.ci_types.computer.id
        create_view(@filter)
        @personalised_columns = {"name" => "1", "ci_type_name" => "2"}
        @filter_params = {"filter_name"=>"unsaved_view", "wf_order"=>"created_at", "wf_order_type"=>"asc", "page"=>1, "total_entries"=>"0", "unsaved_view"=>true, "data_hash"=>[], "wf_per_page"=>50, "ci_type_id"=>"#{@account.ci_types.computer.id}", "trash"=>nil, "selected_columns"=>@personalised_columns}
        session_id = session[:session_id]
        @redis_key = Itil::RedisKeys::CMDB_ASSET_FILTERS % {account_id: @account.id, user_id: @agent.id, session_id: session_id}
        set_others_redis_key(@redis_key, @filter_params.to_json, 24.hours)
      end

      it "should create a new filter with customized columns stored in redis" do
        new_filter_name = Faker::Lorem.characters(number: 30)
        params = {"filter_id"=>@filter.id, "filter_name"=>new_filter_name, "data_hash"=>"[]", "ci_type_id"=>"#{@account.ci_types.computer.id}", "wf_model"=>"Cmdb::ConfigItem", "wf_order"=>"created_at", "wf_order_type"=>"desc", "visibility"=>{"visibility"=>"3"}, "unsaved"=>"true", "is_custom_column"=>"true", "ci_type_changed"=>"false", "id"=>"#{@filter.id}"}
        put :save_filter, params: params
        expect(response).to be_successful
        new_filter = @account.asset_filters.find_by(name: new_filter_name)
        new_filter.should_not be_nil
        new_filter.current_user_view.data_set["columns"].eql?(@personalised_columns)
      end

      it "should create a new filter taking column info from the base custom view if columns are not modified" do
        default_fields_list =  ["name", "ci_type_name","location_name", "used_by", "department_name","agent_name","impact", "asset_tag", "group_name"]
        default_selected_fields_list =  default_fields_list.slice(0..5) # except impact & asset_tag
        create_view(@filter)
        filter_params = {"filter_name"=>"unsaved_view", "wf_order"=>"created_at", "wf_order_type"=>"asc", "page"=>1, "total_entries"=>"0", "unsaved_view"=>true, "data_hash"=>[], "wf_per_page"=>50, "ci_type_id"=>"#{@account.ci_types.computer.id}", "trash"=>nil}
        session_id = session[:session_id]
        @redis_key = Itil::RedisKeys::CMDB_ASSET_FILTERS % {account_id: @account.id, user_id: @agent.id, session_id: session_id}
        set_others_redis_key(@redis_key, filter_params.to_json, 24.hours)

        new_filter_name = Faker::Lorem.characters(number: 30)
        params = {"filter_id"=>@filter.id, "filter_name"=>new_filter_name, "data_hash"=>"[]", "ci_type_id"=>"#{@account.ci_types.computer.id}", "wf_model"=>"Cmdb::ConfigItem", "wf_order"=>"created_at", "wf_order_type"=>"desc", "visibility"=>{"visibility"=>"3"}, "unsaved"=>"true", "is_custom_column"=>"true", "ci_type_changed"=>"false", "id"=>"#{@filter.id}"}
        put :save_filter, params: params
        expect(response).to be_successful
        new_filter = @account.asset_filters.find_by(name: new_filter_name)
        new_filter.should_not be_nil
        new_filter.current_user_view.data_set["columns"].keys.eql?(default_selected_fields_list)
      end

      it "should reset cookies and return reset true if redis has expired" do
        $redis_others.del(@redis_key)
        params = {"filter_id"=>@filter.id, "filter_name"=>"new_filter_name", "data_hash"=>"[]", "ci_type_id"=>"#{@account.ci_types.computer.id}", "wf_model"=>"Cmdb::ConfigItem", "wf_order"=>"created_at", "wf_order_type"=>"desc", "visibility"=>{"visibility"=>"3"}, "unsaved"=>"true", "is_custom_column"=>"true", "ci_type_changed"=>"false", "id"=>"#{@filter.id}"}
        get :save_filter, params: params
        expect(response).to be_successful
        response.body.eql?("window.location.href = \"/cmdb/items\"\;")
      end

      it "should create a new filter without changing columns for custom filter" do
        new_filter_name = Faker::Lorem.characters(number: 30)
        params = {"filter_id"=>@filter.id, "filter_name"=>new_filter_name, "data_hash"=>"[]", "ci_type_id"=>"#{@account.ci_types.computer.id}", "wf_model"=>"Cmdb::ConfigItem", "wf_order"=>"created_at", "wf_order_type"=>"desc", "visibility"=>{"visibility"=>"3"}, "unsaved"=>"true", "is_custom_column"=>"false", "ci_type_changed"=>"false", "id"=>"#{@filter.id}"}
        put :save_filter, params: params
        expect(response).to be_successful
        new_filter = @account.asset_filters.find_by(name: new_filter_name)
        new_filter.should_not be_nil
        new_filter.current_user_view.data_set["columns"].eql?(@personalised_columns)
      end

      it "should create a new filter without changing columns and with default filter as parent" do
        new_filter_name = Faker::Lorem.characters(number: 30)
        params = {"filter_id"=>'all_assets', "filter_name"=>new_filter_name, "data_hash"=>"[]", "ci_type_id"=>"#{@account.ci_types.computer.id}", "wf_model"=>"Cmdb::ConfigItem", "wf_order"=>"created_at", "wf_order_type"=>"desc", "visibility"=>{"visibility"=>"3"}, "unsaved"=>"true", "is_custom_column"=>"false", "ci_type_changed"=>"false", "id"=>"#{@filter.id}"}
        put :save_filter, params: params
        expect(response).to be_successful
        new_filter = @account.asset_filters.find_by(name: new_filter_name)
        new_filter.should_not be_nil
        new_filter.current_user_view.data_set["columns"].eql?(@personalised_columns)
      end

    end

  end

  describe '#delete_filter' do
    
    it "should delete filter" do
      delete :delete_filter, params: { :id => asset_filter.id }
      expect { asset_filter.reload }.to raise_error(ActiveRecord::RecordNotFound)
      expect(assigns(:success_msg)).to eq I18n.t(:'flash.filter.delete_success')
      expect(assigns(:selected_view)).to eq 'all_assets'
      response.should render_template "wf/asset_filter/_reload_asset_views"
    end

    it "should not delete filter"do
      id = -1 # invalid id
      delete :delete_filter, params: { :id => id  }
      response.should render_template "wf/asset_filter/_reload_page"
    end

  end

  it "should deny permission for users who doesnt have access" do
    user = add_agent(@account, { email: Faker::Internet.email, active: 1,
      role_ids: [@account.roles.find_by(name: SpecConstants::AGENT).id]})
    log_in(user)

    params = WfFilterHelper::ASSETPARAMS1
    params[:skip_current_user_visibility] = true
    asset_filter = create_wf_asset_filter(params)
    
    put :update_filter, params: WfFilterHelper::ASSETPARAMS1.merge('id' => asset_filter.id)
    flash[:notice].should be_eql(I18n.t(:'flash.general.access_denied'))

    delete :delete_filter, params: { :id => asset_filter.id }
    flash[:notice].should be_eql(I18n.t(:'flash.general.access_denied'))
  end

  private
  
    def scoper
      @account.asset_filters
    end  

end
