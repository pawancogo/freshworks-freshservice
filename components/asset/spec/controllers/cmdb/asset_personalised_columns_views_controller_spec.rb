require_relative '../../spec_helper'

describe Cmdb::AssetPersonalisedColumnsViewsController do
	include Redis::OthersRedis
	include Cmdb::CmdbTestHelper
	include Asset::AssetFilterHelper

	setup :activate_authlogic

	before_all do
		Account.current.enable_advanced_cloud_hierarchy_migration!
		SeedFu::PopulateSeed.populate(Itil::FeatureConstants::FIXTURE_PATHS, new_cloud_hierarchy_fixtures)
	end

	before do
    @account.reload
		login_admin 
	end

	describe "#save" do

		describe "#saved_view" do
			it "should persist colulms personalisation for the default filter All Assets" do
				personalisation = {:name=> "1", :ci_type_name => "2", :location_name => "3", :impact => "4"}
				post :save, :format => :json, params: { :id => "all_assets", :selected_columns => personalisation, :ci_type_changed => "false", :is_custom_column => "false", :unsaved => "false" }
				expect(response).to be_successful
				personalised_data = @account.asset_personalised_columns_views.where(:user_id=>User.current.id,:filter_id=>Cmdb::Filters::DefaultAssetFilter.find_by_name('all_assets').id).first.data_set["columns"]
				HashWithIndifferentAccess.new(personalised_data).should == HashWithIndifferentAccess.new(personalisation)
				@account.asset_personalised_columns_views.where({:filter_id => Cmdb::Filters::DefaultAssetFilter.find_by_name("all_assets").id, :filter_type_id => Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[:default_asset_filter], :user_id => User.current.id}).destroy_all
			end

			it "should persist columns personalisation for the default filter All Hardware Assets In USE" do
				personalisation = {:name=> "1", :ci_type_name => "2", :location_name => "3", "domain_#{@account.ci_types.hardware.id}" => "4"}
				post :save, :format => :json, params: { :id => "assets_in_use", :selected_columns => personalisation, ci_type_changed: "false", is_custom_column: "false", unsaved: "false" }
				expect(response).to be_successful
				personalised_data = @account.asset_personalised_columns_views.where(:user_id=>User.current.id,:filter_id=>Cmdb::Filters::DefaultAssetFilter.find_by_name('assets_in_use').id).first.data_set["columns"]
				HashWithIndifferentAccess.new(personalised_data).should == HashWithIndifferentAccess.new(personalisation)
				@account.asset_personalised_columns_views.where({:filter_id => Cmdb::Filters::DefaultAssetFilter.find_by_name("assets_in_use").id, :filter_type_id => Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[:default_asset_filter], :user_id => User.current.id}).destroy_all
			end

			it "should persist colulms personalisation for the custom filter with the asset type as Laptop" do
				personalisation = {:name=> "1", :ci_type_name => "2", :location_name => "3", "domain_#{@account.ci_types.hardware.id}" => "4"}
				asset_filter = create_filter_of_type @account.ci_types.laptop.id
				post :save, :format => :json, params: { :id => asset_filter.id, :selected_columns => personalisation, :ci_type_changed => "false", :is_custom_column => "false", :unsaved => "false" }
				expect(response).to be_successful
				personalised_data = @account.asset_personalised_columns_views.where(:user_id=>User.current.id,:filter_id=>asset_filter.id).first.data_set["columns"]
				HashWithIndifferentAccess.new(personalised_data).should == HashWithIndifferentAccess.new(personalisation)
				asset_filter.destroy
				@account.asset_personalised_columns_views.where({:filter_id => asset_filter.id, :filter_type_id => Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[:custom_asset_filter], :user_id => User.current.id}).destroy_all
			end

			it "should modify the colulms personalisation for the custom filter with the asset type as Laptop" do
				
				asset_filter = create_filter_of_type @account.ci_types.laptop.id
				personalisation_1 = {:name=> "1", :ci_type_name => "2", :location_name => "3", "domain_#{@account.ci_types.hardware.id}" => "4"}
				post :save, :format => :json, params: { :id => asset_filter.id, :selected_columns => personalisation_1, :ci_type_changed => "false", :is_custom_column => "false", :unsaved => "false" }
				expect(response).to be_successful
        personalised_data = @account.asset_personalised_columns_views.where(:user_id=>User.current.id,:filter_id=>asset_filter.id).last.data_set["columns"]
        HashWithIndifferentAccess.new(personalised_data).should == HashWithIndifferentAccess.new(personalisation_1)
				personalisation_2 = {:name=> "1", :ci_type_name => "2", "domain_#{@account.ci_types.hardware.id}" => "3", :location_name => "4"}
				post :save, :format => :json, params: { :id => asset_filter.id, :selected_columns => personalisation_2 }
				expect(response).to be_successful
				personalised_data = @account.asset_personalised_columns_views.where(:user_id=>User.current.id,:filter_id=>asset_filter.id).last.data_set["columns"]
				HashWithIndifferentAccess.new(personalised_data).should == HashWithIndifferentAccess.new(personalisation_2)
				asset_filter.destroy
				@account.asset_personalised_columns_views.where({:filter_id => asset_filter.id, :filter_type_id => Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[:custom_asset_filter], :user_id => User.current.id}).destroy_all
			end

			it "should respond the proper error when invalid filter id passed" do
				personalisation = {:name=> "1", :ci_type_name => "2", :location_name => "3", "domain_#{@account.ci_types.hardware.id}" => "4"}
				filter_id = Wf::Filter.maximum(:id)+100000
				post :save, :format => :json, params: { :id => filter_id, :selected_columns => personalisation, :ci_type_changed => "false", :is_custom_column => "false", :unsaved => "false" }
				expect(response).to be_successful
				response.body.should =~ /#{I18n.t('asset_filter.no_filter')}/
			end

		end

		describe "#unsaved view" do
			it "customized columns should get persisted in redis while saving the unsaved view" do
				@account.asset_personalised_columns_views.where({:filter_id => Cmdb::Filters::DefaultAssetFilter.find_by_name("all_assets").id, :filter_type_id => Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[:default_asset_filter], :user_id => @agent.id}).destroy_all
				filter_params = "{\"filter_name\":\"unsaved_view\",\"wf_order\":\"created_at\",\"wf_order_type\":\"asc\",\"page\":\"1\",\"total_entries\":\"0\",\"unsaved_view\":true,\"data_hash\":\"[]\"}"
				# updating filter params changes the view to unsaved
				session_id = session[:session_id]
				redis_key = Itil::RedisKeys::CMDB_ASSET_FILTERS % {account_id: @account.id, user_id: @agent.id, session_id: session_id}
				set_others_redis_key(redis_key, filter_params, 24.hours)
				personalised_columns = {"name" => "1", "ci_type_name" => "2"}
				post :save, :format => :json, params: { :id => "all_assets", is_custom_column: "true", ci_type_changed: "false", unsaved: "true", :selected_columns => personalised_columns }
				expect(response).to be_successful
				new_redis_value = get_others_redis_key(redis_key)
				new_redis_value.should_not be_empty
				JSON.parse(new_redis_value)["selected_columns"].should eql(personalised_columns.stringify_keys)
			end
		end
	end

	describe "#show" do
		before do
			# Ensure multi-workspace mode is enabled so 'workspace' column exists in defaults			
			allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
			@account.reload
      @default_fields_list = %w(name ci_type_name asset_tag impact end_of_life is_discovery_enabled author_type created_user_name created_at last_updated_source last_updated_user_name updated_at sources location_name department_name agent_name used_by group_name workspace)
			@default_selected_fields_list = %w(name ci_type_name location_name used_by department_name agent_name) # except impact & asset_tag
		end
		it "should get default personalisation for all assets" do
			get :show, :format => :json, params: { :id => "all_assets" }
			expect(response).to be_successful
			res_json = JSON.parse(response.body)
			@default_selected_fields_list.each_index do |itr|
				res_json[itr]["name"].should == @default_selected_fields_list[itr]
				res_json[itr]["selected"].should == true
			end

			remaining_fields = @default_fields_list - @default_selected_fields_list
			itr = @default_selected_fields_list.size
			remaining_fields.each do |field_name|
				res_json[itr]["name"].should == field_name
				res_json[itr]["selected"].should == false
				itr += 1
			end
		end

		it "should get default personalisation for All Hardware Assets in Use" do
			get :show, :format => :json, params: { :id => "assets_in_use", :ci_type_id => @account.ci_types.hardware.id }
			expect(response).to be_successful
			res_json = JSON.parse(response.body)
			@default_selected_fields_list.each_index do |itr|
				res_json[itr]["name"].should == @default_selected_fields_list[itr]
				res_json[itr]["selected"].should == true
			end

			remaining_fields = @default_fields_list - @default_selected_fields_list
			itr = @default_selected_fields_list.size
			remaining_fields.each do |field_name|
				res_json[itr]["name"].should == field_name
				res_json[itr]["selected"].should == false
				itr += 1
			end

			@account.ci_types.hardware.path_field_objs.each do |field|
				res_json[itr]["name"].should == field.name
				res_json[itr]["selected"].should == false
				itr = itr+1
			end
		end

		it "should get default personalisation for the custom filter with asset type as All Assets" do
			filter = create_filter_with_all_assets
			get :show, :format => :json, params: { :id => filter.id }
			expect(response).to be_successful
			res_json = JSON.parse(response.body)
			@default_selected_fields_list.each_index do |itr|
				res_json[itr]["name"].should == @default_selected_fields_list[itr]
				res_json[itr]["selected"].should == true
			end
			remaining_fields = @default_fields_list - @default_selected_fields_list
			itr = @default_selected_fields_list.size
			remaining_fields.each do |field_name|
				res_json[itr]["name"].should == field_name
				res_json[itr]["selected"].should == false
				itr += 1
			end
			filter.destroy
		end

		it "should get default personalisation for the custom filter with asset type as laptop" do
			filter = create_filter_of_type @account.ci_types.laptop.id
			get :show, :format => :json, params: { :ci_type_id => @account.ci_types.laptop.id, :id => filter.id }
			expect(response).to be_successful
			res_json = JSON.parse(response.body)
			@default_selected_fields_list.each_index do |itr|
				res_json[itr]["name"].should == @default_selected_fields_list[itr]
				res_json[itr]["selected"].should == true
			end
			
			remaining_fields = @default_fields_list - @default_selected_fields_list
			itr = @default_selected_fields_list.size
			remaining_fields.each do |field_name|
				res_json[itr]["name"].should == field_name
				res_json[itr]["selected"].should == false
				itr += 1
			end

			@account.ci_types.laptop.path_field_objs.each do |field|
				res_json[itr]["name"].should == field.name
				res_json[itr]["selected"].should == false
				itr = itr+1
			end
			filter.destroy
		end

		it "should get customsised personalisation for all assets" do
			personalisation = {"name" => "1", "ci_type_name" => "2", "location_name" => "3", "impact" => "4"}
			post :save, :format => :json, params: { :id => "all_assets", :selected_columns => personalisation }
			expect(response).to be_successful
			get :show, :format => :json, params: { :id => "all_assets", :ci_type_changed => "false", :is_custom_column => "false" }
			expect(response).to be_successful
			res_json = JSON.parse(response.body)
			personalisation.each do |field,itr|
				res_json[itr.to_i-1]["name"].should == field.to_s
				res_json[itr.to_i-1]["selected"].should == true
			end
			remaining_fields = @default_fields_list - personalisation.keys
			itr = personalisation.size
			remaining_fields.each do |field|
				res_json[itr]["name"].should == field.to_s
				res_json[itr]["selected"].should == false
				itr = itr + 1
			end
			@account.asset_personalised_columns_views.where({:filter_id => Cmdb::Filters::DefaultAssetFilter.find_by_name("all_assets").id, :filter_type_id => Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[:default_asset_filter], :user_id => User.current.id}).destroy_all
		end

		it "should get customsised personalisation for the custom filter with asset type as computer" do
			personalisation = {"name" => "1", "ci_type_name" => "2", "location_name" => "3" , "os_#{@account.ci_types.computer.id}" => "4"}
			filter = create_filter_of_type @account.ci_types.computer.id
			post :save, :format => :json, params: { :id => filter.id, :selected_columns => personalisation }
			expect(response).to be_successful
			get :show, :format => :json, params: { :ci_type_id => @account.ci_types.computer.id, :id => filter.id, :ci_type_changed => "false", :is_custom_column => "false"  }
			expect(response).to be_successful
			res_json = JSON.parse(response.body)
			personalisation.each do |field,itr|
				res_json[itr.to_i-1]["name"].should == field.to_s
				res_json[itr.to_i-1]["selected"].should == true
			end
			remaining_fields = @default_fields_list - personalisation.keys
			itr = personalisation.size
			remaining_fields.each do |field|
				res_json[itr]["name"].should == field.to_s
				res_json[itr]["selected"].should == false
				itr = itr + 1
			end
			@account.ci_types.computer.path_field_objs.each do |field|
				next if personalisation[field.name]
				res_json[itr]["name"].should == field.name.to_s
				res_json[itr]["selected"].should == false
				itr = itr+1
			end
			filter.destroy
			@account.asset_personalised_columns_views.where({:filter_id => filter.id, :filter_type_id => Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[:custom_asset_filter], :user_id => User.current.id}).destroy_all
		end

		describe "#unsaved_view" do

			before do
				@account.reload
				@filter_params = "{\"filter_name\":\"unsaved_view\",\"wf_order\":\"created_at\",\"wf_order_type\":\"asc\",\"page\":\"1\",\"total_entries\":\"0\",\"unsaved_view\":true,\"data_hash\":\"[]\",\"selected_columns\":{\"name\":\"1\",\"ci_type_name\":\"2\"}}"
				session_id = session[:session_id]
				@redis_key = Itil::RedisKeys::CMDB_ASSET_FILTERS % {:account_id => @account.id, :user_id => @agent.id, :session_id => session_id}
				set_others_redis_key(@redis_key, @filter_params, 24.hours)
				@personalised_columns = {"name" => "1", "ci_type_name" => "2"}
			end

			it "should return the customized columns from all assets default filter" do
				# updating filter params changes the view to unsaved
				get :show, :format => :json, params: { id: "all_assets", is_custom_column: "true", ci_type_changed: "false", unsaved:"true" }
				expect(response).to be_successful
				res_json = JSON.parse(response.body)
				@personalised_columns.each do |field,itr|
					res_json[itr.to_i-1]["name"].should == field
					res_json[itr.to_i-1]["selected"].should == true
				end
				remaining_fields = @default_fields_list - @personalised_columns.keys
				itr = @personalised_columns.size
				remaining_fields.each do |field|
					res_json[itr]["name"].should == field
					res_json[itr]["selected"].should == false
					itr = itr + 1
				end
			end

			it "should get list of default selected columns when ci type is changed" do
				# changing ci type from unsaved view
				get :show, :format => :json, params: { :id => "all_assets", :ci_type_id => @account.ci_types.hardware.id, is_custom_column: "false", ci_type_changed: "true", unsaved: "true" }
				expect(response).to be_successful
				res_json = JSON.parse(response.body)
				@default_selected_fields_list.each_index do |itr|
					res_json[itr]["name"].should == @default_selected_fields_list[itr]
					res_json[itr]["selected"].should == true
				end
				remaining_fields = @default_fields_list - @default_selected_fields_list
				itr = @default_selected_fields_list.size
				remaining_fields.each do |field_name|
					res_json[itr]["name"].should == field_name
					res_json[itr]["selected"].should == false
					itr += 1
				end
			end

			it "should reset cookies and return reset true if redis has expired" do
				remove_others_redis_key(@redis_key)
				get :show, :format => :json, params: { :id => "all_assets", :ci_type_id => @account.ci_types.hardware.id, is_custom_column: "true", ci_type_changed: "false", unsaved: "true" }
				expect(response).to be_successful
				json_response = JSON.parse(response.body)
				json_response["reset"].eql?(true)
			end

			after(:each) do
				@account.asset_personalised_columns_views.where({:filter_id => Cmdb::Filters::DefaultAssetFilter.find_by_name("all_assets").id, :filter_type_id => Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[:default_asset_filter], :user_id => User.current.id}).destroy_all
			end
		end

	end

	describe "#save_sort" do
		it "should persist sort details when the filter is not personalised" do
			default_personalisation = {"columns" => {:name=> "1", :ci_type_name => "2", :location_name => "3", :used_by => "4","department_name" => "5","agent_name" => "6"}, "sort" => {"column_name" => "name", "order" => "asc"}}
			post :save_sort, :format => :json, params: { :id => "all_assets", :column_name => "name", :order => "asc" }
			expect(response).to be_successful
			personalised_data = @account.asset_personalised_columns_views.where(:user_id=>User.current.id,:filter_id=>Cmdb::Filters::DefaultAssetFilter.find_by_name('all_assets').id).first.data_set
			HashWithIndifferentAccess.new(personalised_data).should == HashWithIndifferentAccess.new(default_personalisation)
			@account.asset_personalised_columns_views.where({:filter_id => Cmdb::Filters::DefaultAssetFilter.find_by_name("all_assets").id, :filter_type_id => Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[:default_asset_filter], :user_id => User.current.id}).destroy_all
		end

		it "should persist sort details when the filter is already personalised" do
	 		personalisation = {"columns" => {:name=> "1", :ci_type_name => "2", :location_name => "3", :impact => "4"}, "sort" => {"column_name" => "location_name", "order" => "desc"}}
	 		post :save, :format => :json, params: { :id => "all_assets", :selected_columns => personalisation["columns"] }
	 		expect(response).to be_successful
	 		post :save_sort, :format => :json, params: { :id => "all_assets", :column_name => "location_name", :order => "desc" }
	 		expect(response).to be_successful
	 		personalised_data = @account.asset_personalised_columns_views.where(:user_id=>User.current.id,:filter_id=>Cmdb::Filters::DefaultAssetFilter.find_by_name('all_assets').id).first.data_set
	 		HashWithIndifferentAccess.new(personalised_data).should == HashWithIndifferentAccess.new(personalisation)
	 		@account.asset_personalised_columns_views.where({:filter_id => Cmdb::Filters::DefaultAssetFilter.find_by_name("all_assets").id, :filter_type_id => Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[:default_asset_filter], :user_id => User.current.id}).destroy_all
		end

		it "should respond error for invalid filter" do
			post :save_sort, :format => :json, params: { :id => "xyz", :column_name => "location_name", :order => "desc" }
	 		expect(response).to be_successful
	 		response.body.should =~ /#{I18n.t('asset_filter.no_filter')}/
		end
	end
end
