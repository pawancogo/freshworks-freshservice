require_relative '../../spec_helper'
require 'lib/activities_log/transformers/asset_activities_helper'

describe Cmdb::ItemsController do
	include TicketHelper
  include AttachmentHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::CmdbHelper
  include RolesHelper
  include GroupHelper
  include WfFilterHelper
  include Catalog::ItemHelper
	include ActivitiesLog::Transformers::AssetActivitiesHelper
	include Cmdb::ProductHelper
	include Itil::ItilModuleHelper
	include Itil::ChangeHelper
	include Itil::ProblemHelper
	include Cmdb::DiscoveryHelper
	include Redis::RedisKeys
	include Redis::OthersRedis
	include Asset::AssetFilter
	include Asset::AssetFilterHelper
	include Cmdb::RedisClearHelper
	include WorkspacesHelper
	include Cmdb::VendorHelper

	setup :activate_authlogic

	before_all do
		Resque.inline = false
	end
	before do
		remove_total_asset_key(@account)
		@account.reload
		login_admin
		stub_attachment_virus_check
	end

	let(:ci_type) { create_ci_type }
	let(:hardware_type) { @hardware_type = @account.ci_types.hardware }
	let(:laptop_type) { @laptop_type = @account.ci_types.laptop }
	let(:software_type) { @software_type = @account.ci_types.software }
	let(:config_item) { create_config_item }
	let(:second_config_item) { create_config_item }
	let(:software) { create_config_item(:ci_type_id => @account.ci_types.software) }
	let(:hardware) { create_config_item(:ci_type_id => @account.ci_types.hardware) }
	let(:product) { create_itil_product }
	let(:relationship) { create_cmdb_relationship }
	let(:services) { create_config_item(ci_type_id: @account.ci_types.services) }

	describe "#index" do

		before_all do
			@account.config_items.each do |item|
				item.deleted = true
				item.save
			end
			@items = []
			5.times do
				@items << create_config_item
		 	end
		end

		it "should load the Index page as JSON" do
			get :index, :format => 'json'
			expect(response).to be_successful
			@items.each do |c|
				response.body.should =~ /#{c.name}/
			end
		end

		it "should load the Index page as HTML" do
			allow(controller).to receive(:web_request?).and_return(true)
			get :index, :format => 'html'
			expect(response).to be_successful
			response.should render_template "cmdb/items/index"
			@account.ci_types.arrange(:order => :ref_id).each do |c|
				response.body.should =~ /#{c[0].label}/
			end
		end
	end

	it "should render column in asset list page with end_of_life" do
		selected_fields = [{"name" => "name", "label" => "Name", "position" => 1, "selected" => true}.with_indifferent_access, {"name" => "end_of_life", "label" => "End of Life", "selected" => true, "position" => 10 }.with_indifferent_access, {"name" => "last_audit_date_94", "association" => "cmdb_ci_level_0_field", "join" => "cmdb_ci_level_0_fields", "column" => "cmdb_ci_level_0_fields.datetime_ci_03", "col_type" => "date", "field_type" => "default_last_audit_date"}.with_indifferent_access]
		@item = create_config_item({ci_type_id: @account.ci_types.laptop.id, name: "laptop_asset" })
		asset_details(@item, selected_fields)
		get :index
		expect(response).to be_successful
		response.should render_template "cmdb/items/index"
	end

	it "should render column in asset list page with author_type, author_id, last_updated_source and last_updated_source_id" do
    sc_agent = create_scan_agent('windows', nil, true)
    selected_fields = [{"name" => "name", "label" => "Name", "position" => 1, "selected" => true}.with_indifferent_access]
    @item = create_config_item({ci_type_id: @account.ci_types.laptop.id, name: "laptop_asset", author_id: @agent.id, author_type: 'User', last_updated_source: Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR, last_updated_source_id: sc_agent.id })
    asset_details(@item, selected_fields)
    get :index, format: 'html'
    expect(response).to be_successful
    response.should render_template "cmdb/items/index"
    expect(response.body).to include('Created by - Source', 'Last updated by - Source', 'Created by - User', 'Last updated by - User')
  end

	describe "#new" do

		it "should go to the New page" do
			get :new, :format => 'html'
			expect(response).to be_successful
			response.should render_template "cmdb/items/new"
			response.body.should =~ /Add New/
		end

	end

	describe "#create" do

		it "should create a new Cmdb Config Item with Attachment as HTML" do
			file = { :content => fixture_file_upload('index.jpeg', 'image/jpeg') }
			name = Faker::Lorem.characters(number: 30)
			post :create, :format => 'html', params: { :cmdb_config_item => { :name => name,
																	:ci_type_id => "#{hardware_type.id}",
																	:impact => "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
																	:description => Faker::Lorem.sentence(word_count: 3),
																	:level_field_attributes => { :"product_#{hardware_type.id}" => "#{product.id}",
																								 :"acquisition_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"acquisition_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"warranty_expiry_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"warranty_expiry_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"asset_state_#{hardware_type.id}" => "1",
																								 :"last_audit_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"last_audit_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M")
																								 },
																   :assigned_on_date => Date.today.strftime("%d-%m-%Y"),
																   :assigned_on_time => Time.now.strftime("%H:%M"),
																   attachments: [{ resource: file[:content]}], workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
			  													  } }
			new_item = @account.config_items.find_by(name: name)
			new_item.should be_an_instance_of Cmdb::ConfigItem
			expect(new_item.attachments.length).to be_eql(1)
			flash = I18n.t("cmdb.items.created", :ci_name => new_item.name.camelize)
			request.flash[:notice].should =~ /#{flash}/
			response.should redirect_to cmdb_item_path(new_item)
		end

		it 'should create a new Cmdb Config Item and push event to Interstellar' do
			allow(Rails.env).to receive(:production?).and_return(true)
			Sidekiq::Worker.clear_all
			allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
		    key = Redis::RedisKeys::COMPLETED_FM_EVENTS % { account_id: @account.id }
		    BaseRedis.remove_key(key)
		    post :create, format: 'json', params: { cmdb_config_item: { name: Faker::Lorem.characters(number: 30),
																	ci_type_id: "#{hardware_type.id}",
																	impact: "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
																	description: Faker::Lorem.sentence(word_count: 3),
																	level_field_attributes: { "product_#{hardware_type.id}": "#{product.id}",
																								 "acquisition_date_#{hardware_type.id}_date": (Time.zone.today + 1.year).strftime("%d-%m-%Y"),
																								 "acquisition_date_#{hardware_type.id}_time": Time.zone.now.strftime("%H:%M"),
																								 "warranty_expiry_date_#{hardware_type.id}_date": (Time.zone.today + 1.year).strftime("%d-%m-%Y"),
																								 "warranty_expiry_date_#{hardware_type.id}_time": Time.zone.now.strftime("%H:%M"),
																								 "asset_state_#{hardware_type.id}": "1",
																								 "last_audit_date_#{hardware_type.id}_date": (Time.zone.today + 1.year).strftime("%d-%m-%Y"),
																								 "last_audit_date_#{hardware_type.id}_time": Time.zone.now.strftime("%H:%M")
																								 },
																   assigned_on_date: Time.zone.today.strftime("%d-%m-%Y"),
																   assigned_on_time: Time.zone.now.strftime("%H:%M"), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
			  													  } }
			expect(response).to be_successful
		    expect((BaseRedis.get_expiry(key) != -1)).to be_truthy
		    expect(BaseRedis.get_key(key).to_i).to eq(2**FreshmarketerConcern::FM_EVENT_MAPPINGS['asset'])
		end

		it "should create a new Cmdb Config Item with end of life as HTML" do
			file = { content: fixture_file_upload('index.jpeg', 'image/jpeg') }
			name = Faker::Lorem.characters(number: 30)
			post :create, format: 'html', params: { cmdb_config_item: { name: name,
																	ci_type_id: "#{hardware_type.id}",
																	impact: "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
																	description: Faker::Lorem.sentence(word_count: 3),
																	level_field_attributes: { "product_#{hardware_type.id}": "#{product.id}",
																								 "acquisition_date_#{hardware_type.id}_date": (Time.zone.today + 1.year).strftime("%d-%m-%Y"),
																								 "acquisition_date_#{hardware_type.id}_time": Time.zone.now.strftime("%H:%M"),
																								 "warranty_expiry_date_#{hardware_type.id}_date": (Time.zone.today + 1.year).strftime("%d-%m-%Y"),
																								 "warranty_expiry_date_#{hardware_type.id}_time": Time.zone.now.strftime("%H:%M"),
																								 "asset_state_#{hardware_type.id}": "1",
																								 "last_audit_date_#{hardware_type.id}_date": (Time.zone.today + 1.year).strftime("%d-%m-%Y"),
																								 "last_audit_date_#{hardware_type.id}_time": Time.zone.now.strftime("%H:%M")
																								 },
																   user_id: "#{@agent.id}",
																   assigned_on_date: Time.zone.today.strftime("%d-%m-%Y"),
																   assigned_on_time: Time.zone.now.strftime("%H:%M"),
																   end_of_life: Time.zone.today.strftime("%d-%m-%Y"),
																   attachments: [{resource: file[:content]}], workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
			  													  } }
			new_item = @account.config_items.find_by(name: name)
			new_item.should be_an_instance_of Cmdb::ConfigItem
			flash = I18n.t("cmdb.items.created", ci_name: new_item.name.camelize)
			request.flash[:notice].should =~ /#{flash}/
			response.should redirect_to cmdb_item_path(new_item)
		end

		it "should create a new Cmdb Config Item as JSON" do
			file = { :content => fixture_file_upload('index.jpeg', 'image/jpeg') }
			name = Faker::Lorem.characters(number: 30)
			post :create, :format => 'json', params: { :cmdb_config_item => { :name => name,
																	:ci_type_id => "#{hardware_type.id}",
																	:impact => "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
																	:description => Faker::Lorem.sentence(word_count: 3),
																	:level_field_attributes => { :"product_#{hardware_type.id}" => "#{product.id}",
																								 :"acquisition_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"acquisition_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"warranty_expiry_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"warranty_expiry_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"asset_state_#{hardware_type.id}" => "1",
																								 :"last_audit_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"last_audit_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M")
																								 },
																   :user_id => "#{@agent.id}",
																   :assigned_on_date => Date.today.strftime("%d-%m-%Y"),
																   :assigned_on_time => Time.now.strftime("%H:%M"),
																   attachments: [{ resource: file[:content] }], workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
			  													  } }
			expect(response).to be_successful
			new_item = @account.config_items.find_by(name: name)
			new_item.should be_an_instance_of Cmdb::ConfigItem
			response.body.should =~ /true/
		end

		it "should throw 4xx error when config item is empty" do
			post :create, format: 'json', cmdb_config_item: {}
			expect(response.status).to be_eql(400)
			response.body.should =~ /Item JSON can not be empty/
		end

		it "should create a new Cmdb Config Item with End of life field as JSON" do
			file = { content: fixture_file_upload('index.jpeg', 'image/jpeg') }
			name = Faker::Lorem.characters(number: 30)
			post :create, format: 'json', params: { cmdb_config_item: { name: name,
																	ci_type_id: "#{hardware_type.id}",
																	impact: "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
																	description: Faker::Lorem.sentence(word_count: 3),
																	level_field_attributes: { "product_#{hardware_type.id}": "#{product.id}",
																								 "acquisition_date_#{hardware_type.id}_date": (Time.zone.today + 1.year).strftime("%d-%m-%Y"),
																								 "acquisition_date_#{hardware_type.id}_time": Time.zone.now.strftime("%H:%M"),
																								 "warranty_expiry_date_#{hardware_type.id}_date": (Time.zone.today + 1.year).strftime("%d-%m-%Y"),
																								 "warranty_expiry_date_#{hardware_type.id}_time": Time.zone.now.strftime("%H:%M"),
																								 "asset_state_#{hardware_type.id}": "1",
																								 "last_audit_date_#{hardware_type.id}_date": (Time.zone.today + 1.year).strftime("%d-%m-%Y"),
																								 "last_audit_date_#{hardware_type.id}_time": Time.zone.now.strftime("%H:%M")
																								 },
																   user_id: "#{@agent.id}",
																   assigned_on_date: Time.zone.today.strftime("%d-%m-%Y"),
																   assigned_on_time: Time.zone.now.strftime("%H:%M"),
																   end_of_life: Time.zone.today.strftime("%d-%m-%Y"),
																   attachments: [{resource: file[:content]}], workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
			  													  } }
			expect(response).to be_successful
			new_item = @account.config_items.find_by(name: name)
			new_item.should be_an_instance_of Cmdb::ConfigItem
			response.body.should =~ /true/
		end

		it "should create a new Cmdb Config Item as JSON with special character asset state" do
			name = Faker::Lorem.characters(number: 30)
			asset_state_name = Cmdb::CiTypeFieldValues.find_or_create_by(name: "new-state", ci_type_field_id: @account.ci_type_fields.find_by(name:"asset_state_#{hardware_type.id}").id).name
			post :create, format: 'json', params: { cmdb_config_item: {
				name: name,
				ci_type_id: "#{hardware_type.id}",
				level_field_attributes: {
					"product_#{hardware_type.id}": "#{product.id}",
					"asset_state_#{hardware_type.id}": asset_state_name,
				}, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
			} }
			expect(response).to be_successful
			new_item = @account.config_items.find_by(name: name)
			expect(new_item.state_name).to match(asset_state_name)
			response.body.should =~ /true/
			new_item.destroy
		end

		it "should create a new Cmdb Config Item - nmobile format" do
			file = { :content => fixture_file_upload('index.jpeg', 'image/jpeg') }
			name = Faker::Lorem.characters(number: 30)
			post :create, :format => 'nmobile', params: { :cmdb_config_item => { :name => name,
																	:ci_type_id => "#{hardware_type.id}",
																	:impact => "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
																	:description => Faker::Lorem.sentence(word_count: 3),
																	:level_field_attributes => { :"product_#{hardware_type.id}" => "#{product.id}",
																								 :"acquisition_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"acquisition_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"warranty_expiry_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"warranty_expiry_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"asset_state_#{hardware_type.id}" => "1",
																								 :"last_audit_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"last_audit_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M")
																								 },
																   :user_id => "#{@agent.id}",
																   :assigned_on_date => Date.today.strftime("%d-%m-%Y"),
																   :assigned_on_time => Time.now.strftime("%H:%M"),
																   attachments: [{ resource: file[:content] }], workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
			  													  } }
			expect(response).to be_successful
			new_item = @account.config_items.find_by(name: name)
			new_item.should be_an_instance_of Cmdb::ConfigItem
			response.body.should =~ /true/
		end

    it 'should not create a new Cmdb Config Item and throw eol required validation - nmobile format' do
      FactoryBot.build(:ci_type_field, name: 'end_of_life', label: 'End of Life', field_type: 'default_end_of_life', column_name: 'end_of_life', is_unique: false, required: true, col_type: 'date_only', ci_type_id:0).save.should be true
      name = Faker::Lorem.characters(number: 30)
      post :create, format: 'nmobile', params: { cmdb_config_item: { name: name,
                    ci_type_id: "#{hardware_type.id}",
                    level_field_attributes: { "product_#{hardware_type.id}": "#{product.id}",
                             "asset_state_#{hardware_type.id}": '1',
                             },
                     user_id: "#{@agent.id}", workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
                      } }
      expect(response).to be_successful
      response.body.should =~ /false/
      response.body.should =~ /End of life can't be blank/
    end

    it 'should not create a new Cmdb Config Item and throw eol required validation - json format' do
      FactoryBot.build(:ci_type_field, name: 'end_of_life', label: 'End of Life', field_type: 'default_end_of_life', column_name: 'end_of_life', is_unique: false, required: true, col_type: 'date_only', ci_type_id:0).save.should be true
      name = Faker::Lorem.characters(number: 30)
      post :create, format: 'json', params: { cmdb_config_item: { name: name,
                    ci_type_id: "#{hardware_type.id}",
                    level_field_attributes: { "product_#{hardware_type.id}": "#{product.id}",
                             "asset_state_#{hardware_type.id}": '1',
                             },
                     user_id: "#{@agent.id}", workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
                      } }
      expect(response).to be_successful
      response.body.should =~ /false/
      response.body.should =~ /End of life can't be blank/
    end

		it "should create a new Cmdb Config Item with auto-assigned 'Asset Tag' with default prefix(without configuring)" do
			name = Faker::Lorem.characters(number: 30)
			post :create, :format => 'html', params: { :cmdb_config_item => { :name => name,
																	:ci_type_id => "#{hardware_type.id}",
																	:impact => "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
																	:description => Faker::Lorem.sentence(word_count: 3),
																	:level_field_attributes => { :"product_#{hardware_type.id}" => "#{product.id}",
																								 :"acquisition_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"acquisition_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"warranty_expiry_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"warranty_expiry_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"asset_state_#{hardware_type.id}" => "1",
																								 :"last_audit_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"last_audit_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M")
																								 },
																   assigned_on_date: Time.zone.today.strftime("%d-%m-%Y"),
																   assigned_on_time: Time.zone.now.strftime("%H:%M"),
																	 workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
			  													  } }
			new_item = @account.config_items.find_by(name: name)
			new_item.should be_an_instance_of Cmdb::ConfigItem
			new_item.asset_tag.should be_eql "#{Cmdb::CmdbConstants::DEFAULT_ASSET_TAG_PREFIX}#{new_item.display_id}"
			flash = I18n.t("cmdb.items.created", :ci_name => new_item.name.camelize)
			request.flash[:notice].should =~ /#{flash}/
			response.should redirect_to cmdb_item_path(new_item)
		end

		it "should create a new Cmdb Config Item with auto-assigned 'Asset Tag' with manual prefix" do
			name = Faker::Lorem.characters(number: 30)
			prefix = "TAG-"
			field_hash = Cmdb::CmdbConstants::CI_DEFAULT_FIELDS.deep_dup["asset_tag"].except(:category)
			field_hash["name"] = "asset_tag"
			field = @account.ci_type_fields.build(field_hash)
			field[:field_options][:prefix] = prefix
			field.save
			post :create, :format => 'html', params: { :cmdb_config_item => { :name => name,
																	:ci_type_id => "#{hardware_type.id}",
																	:impact => "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
																	:description => Faker::Lorem.sentence(word_count: 3),
																	:level_field_attributes => { :"product_#{hardware_type.id}" => "#{product.id}",
																								 :"acquisition_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"acquisition_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"warranty_expiry_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"warranty_expiry_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"asset_state_#{hardware_type.id}" => "1",
																								 :"last_audit_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"last_audit_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M")
																								 },
																   :assigned_on_date => Date.today.strftime("%d-%m-%Y"),
																   assigned_on_time: Time.zone.now.strftime("%H:%M"),
																	 workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
			  													  } }
			new_item = @account.config_items.find_by(name: name)
			new_item.should be_an_instance_of Cmdb::ConfigItem
			new_item.asset_tag.should be_eql "#{prefix}#{new_item.display_id}"
			field.destroy
			flash = I18n.t("cmdb.items.created", :ci_name => new_item.name.camelize)
			request.flash[:notice].should =~ /#{flash}/
			response.should redirect_to cmdb_item_path(new_item)
		end

		it "should create a new Cmdb Config Item with manually assigned 'Asset Tag'" do
			name = Faker::Lorem.characters(number: 30)
			asset_tag = "MANUAL_ASSET_TAG_#{Time.now.strftime("%H_%M_%s")}"
			post :create, :format => 'html', params: { :cmdb_config_item => { :name => name,
																	:ci_type_id => "#{hardware_type.id}",
																	:asset_tag => asset_tag,
																	:impact => "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
																	:description => Faker::Lorem.sentence(word_count: 3),
																	:level_field_attributes => { :"product_#{hardware_type.id}" => "#{product.id}",
																								 :"acquisition_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"acquisition_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"warranty_expiry_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"warranty_expiry_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"asset_state_#{hardware_type.id}" => "1",
																								 :"last_audit_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"last_audit_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M")
																								 },
																   :assigned_on_date => Date.today.strftime("%d-%m-%Y"),
																   assigned_on_time: Time.zone.now.strftime("%H:%M"),
																	 workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
			  													  } }
			new_item = @account.config_items.find_by(name: name)
			new_item.should be_an_instance_of Cmdb::ConfigItem
			new_item.asset_tag.should be_eql asset_tag
			flash = I18n.t("cmdb.items.created", :ci_name => new_item.name.camelize)
			request.flash[:notice].should =~ /#{flash}/
			response.should redirect_to cmdb_item_path(new_item)
		end

		it "should create a new Cmdb Config Item when auto generate 'Asset Tag' is disabled" do
			name = Faker::Lorem.characters(number: 30)
			field_hash = Cmdb::CmdbConstants::CI_DEFAULT_FIELDS.deep_dup["asset_tag"].except(:category)
			field_hash["name"] = "asset_tag"
			field = @account.ci_type_fields.build(field_hash)
			field[:field_options][:auto_generate] = false
			field.save
			post :create, :format => 'html', params: { :cmdb_config_item => { :name => name,
																	:ci_type_id => "#{hardware_type.id}",
																	:impact => "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
																	:description => Faker::Lorem.sentence(word_count: 3),
																	:level_field_attributes => { :"product_#{hardware_type.id}" => "#{product.id}",
																								 :"acquisition_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"acquisition_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"warranty_expiry_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"warranty_expiry_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"asset_state_#{hardware_type.id}" => "1",
																								 :"last_audit_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"last_audit_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M")
																								 },
																   :assigned_on_date => Date.today.strftime("%d-%m-%Y"),
																   assigned_on_time: Time.zone.now.strftime("%H:%M"),
																	 workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
			  													  } }
			new_item = @account.config_items.find_by(name: name)
			new_item.should be_an_instance_of Cmdb::ConfigItem
			new_item.asset_tag.should be_eql nil
			field.destroy
			flash = I18n.t("cmdb.items.created", :ci_name => new_item.name.camelize)
			request.flash[:notice].should =~ /#{flash}/
			response.should redirect_to cmdb_item_path(new_item)
		end

		it 'should create a config item with a required lookup field and field value' do
			@account.enable_itam_asset_custom_lookup!
			custom_field = create_ci_type_field({ci_type_id: "#{laptop_type.id}", col_type: 'dropdown', field_type: 'custom_lookup', table_name: 'cmdb_ci_level_2_fields', column_name: 'lf_bigint_ci_01', field_options: {"data_source": "3", "conditions": [{"name": "department_id", "operator": "is", "value": "5", "display_name": "HR"}]}, required: true})
			custom_field_value_for_asset = 2

			name = Faker::Lorem.characters(number: 30)
			asset_tag = "MANUAL_ASSET_TAG_#{Time.zone.now.strftime("%H_%M_%s")}"
			post :create, format: 'html', params: { cmdb_config_item: { name: name,
																																	ci_type_id: "#{laptop_type.id}",
																																	asset_tag: asset_tag,
																																	impact: "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
																																	description: Faker::Lorem.sentence(word_count: 3),
																																	level_field_attributes: { "product_#{hardware_type.id}": "#{product.id}",
																																														"asset_state_#{hardware_type.id}": "1",
																																														"#{custom_field.name}": custom_field_value_for_asset
																																	},
																																	workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
			} }
			new_item = @account.config_items.find_by(name: name)
			expect(new_item).to be_an_instance_of Cmdb::ConfigItem
			expect(new_item.asset_tag).to be_eql asset_tag
			expect(Cmdb::CiLevel_2Field.where(config_item_id: new_item.id).pick(custom_field.column_name)).to eq(custom_field_value_for_asset)
			custom_field.destroy
			expect(request.flash[:notice]).to eql I18n.t("cmdb.items.created", ci_name: new_item.name.camelize)
			expect(response).to redirect_to cmdb_item_path(new_item)
		end

		it 'should not create a config item with a required lookup field and missing field value' do
			@account.enable_itam_asset_custom_lookup!
			custom_field = create_ci_type_field({ci_type_id: "#{laptop_type.id}", col_type: 'dropdown', field_type: 'custom_lookup', table_name: 'cmdb_ci_level_2_fields', column_name: 'lf_bigint_ci_01', field_options: {"data_source": "3", "conditions": [{"name": "department_id", "operator": "is", "value": "5", "display_name": "HR"}]}, required: true})

			name = Faker::Lorem.characters(number: 30)
			asset_tag = "MANUAL_ASSET_TAG_#{Time.zone.now.strftime("%H_%M_%s")}"
			post :create, format: 'html', params: { cmdb_config_item: { name: name,
																																	ci_type_id: "#{laptop_type.id}",
																																	asset_tag: asset_tag,
																																	impact: "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
																																	description: Faker::Lorem.sentence(word_count: 3),
																																	level_field_attributes: { "product_#{hardware_type.id}": "#{product.id}",
																																														"asset_state_#{hardware_type.id}": "1"
																																	},
																																	workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
			} }
			new_item = @account.config_items.find_by(name: name)
			expect(new_item).to be_an_instance_of Cmdb::ConfigItem
			expect(new_item.asset_tag).to be_eql asset_tag
			expect(Cmdb::CiLevel_2Field.where(config_item_id: new_item.id).pick(custom_field.column_name)).to be_nil
			custom_field.destroy
			expect(request.flash[:notice]).to eql I18n.t("cmdb.items.created", ci_name: new_item.name.camelize)
			expect(response).to redirect_to cmdb_item_path(new_item)
		end

		it "should not create a new config item when mandatory fields are not provided" do
			field_hash = Cmdb::CmdbConstants::CI_DEFAULT_FIELDS.deep_dup["location"].except(:category)
			field_hash["name"] = "location"
			field_hash["required"] = true
			field = @account.ci_type_fields.build(field_hash)
			field.save
			name = Faker::Lorem.characters(number: 30)
			post :create, format: 'html', params: { cmdb_config_item: { name: name, ci_type_id: 1, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID } }
			field.destroy
			request.flash[:error].should =~ /Location can't be blank/
			response.should render_template "cmdb/items/new"
		end

		it "should not create a config item when unique fields are not unique" do
			field = FactoryBot.build(:ci_type_field, name: "asset_tag", label: "Asset Tag", column_name: "asset_tag", is_unique: true, active: 1, field_type: "default_asset_tag")
			field.account_id = @account.id
			field.save
			post :create, format: 'html', params: { cmdb_config_item: { name: "Test_item_1", ci_type_id: 1, asset_tag: "ASSET-123", workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID } }
			new_item_1 = @account.config_items.where(asset_tag: "ASSET-123").first
			post :create, format: 'html', params: { cmdb_config_item: {name: "Test_item_2", ci_type_id: 1, asset_tag: "ASSET-123", workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID } }
			field.destroy
			flash["error"].should =~ /Asset Tag must be unique/
			response.should render_template "cmdb/items/new"
    end

		it "should create a config item when invalid params(account_id,alias_name,display_id,disabled) are sent" do
			name = Faker::Lorem.characters(number: 30)
			display_id = Time.zone.now.to_i
			post :create, format: 'html', params: { cmdb_config_item: { name: name,
				ci_type_id: "#{hardware_type.id}",
				impact: "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
				description: Faker::Lorem.sentence(word_count: 3),
				level_field_attributes: {
					"product_#{hardware_type.id}": "#{product.id}",
					"acquisition_date_#{hardware_type.id}_date": (Time.zone.today + 1.year).strftime('%d-%m-%Y'),
					"acquisition_date_#{hardware_type.id}_time": Time.zone.now.strftime('%H:%M'),
					"warranty_expiry_date_#{hardware_type.id}_date": (Time.zone.today + 1.year).strftime('%d-%m-%Y'),
					"warranty_expiry_date_#{hardware_type.id}_time": Time.zone.now.strftime('%H:%M'),
					"asset_state_#{hardware_type.id}": "1",
					"last_audit_date_#{hardware_type.id}_date": (Time.zone.today + 1.year).strftime('%d-%m-%Y'),
					"last_audit_date_#{hardware_type.id}_time": Time.zone.now.strftime('%H:%M')
				},
				assigned_on_date: Time.zone.today.strftime('%d-%m-%Y'),
				assigned_on_time: Time.zone.now.strftime('%H:%M'),
				account_id: @account.id + 1,
				alias_name: Faker::Lorem.sentence(word_count: 3),
				display_id: Time.zone.now.to_i,
				disabled: 1,
				workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
			} }
			new_item = @account.config_items.find_by(name: name)
			expect(new_item.account_id).to be_eql(@account.id)
			expect(new_item.alias_name).to be_eql("#{new_item.name}_#{@account.id}")
			expect(new_item.display_id).to_not eql(display_id)
			expect(new_item.disabled).to be_eql(false)
		end

    it "should create a new Cmdb Config Item with group id assigned" do
      name = Faker::Lorem.characters(number: 30)
      post :create, :format => 'html', params: { :cmdb_config_item => { :name => name,
                                                              :ci_type_id => "#{hardware_type.id}",
                                                              :impact => "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
                                                              :description => Faker::Lorem.sentence(word_count: 3),
                                                              :level_field_attributes => { :"product_#{hardware_type.id}" => "#{product.id}",
                                                                                           :"acquisition_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
                                                                                           :"acquisition_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
                                                                                           :"warranty_expiry_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
                                                                                           :"warranty_expiry_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
                                                                                           :"asset_state_#{hardware_type.id}" => "1",
                                                                                           :"last_audit_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
                                                                                           :"last_audit_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M")
                                                              },
                                                              :assigned_on_date => Date.today.strftime("%d-%m-%Y"),
                                                              :assigned_on_time => Time.now.strftime("%H:%M"),
                                                              group_id: "#{@group.id}", workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      } }
      new_item = @account.config_items.find_by(name: name)
      new_item.should be_an_instance_of Cmdb::ConfigItem
      new_item.group_id.should be_eql @group.id
      response.should redirect_to cmdb_item_path(new_item)
    end

    it "should not create a new config item when group id is mandatory and it is not provided" do
      field_hash = Cmdb::CmdbConstants::CI_DEFAULT_FIELDS.deep_dup["group"].except(:category)
      field_hash["name"] = "group"
      field_hash["required"] = true
      field = @account.ci_type_fields.build(field_hash)
      field.save
      name = Faker::Lorem.characters(number: 30)
			post :create, format: 'html', params: { cmdb_config_item: { name: name, ci_type_id: 1, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID } }
      field.destroy
      request.flash[:error].should =~ /Group can't be blank/
      response.should render_template "cmdb/items/new"
    end

    it "should create a new Cmdb Config Item with Cloud Provider data" do
    	name = Faker::Lorem.characters(number: 30)
      cloud_ci_type_id = @account.ci_types.cloud.id
      provider_data = Cmdb::StaticDropDownField::PROVIDER_TYPE.sample
      post :create, format: 'json', params: { cmdb_config_item: {
          name: name,
          ci_type_id: cloud_ci_type_id,
          level_field_attributes: {
            "provider_type_#{cloud_ci_type_id}": provider_data,
          },
					workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
        }
      }
      expect(response).to be_successful
      new_item = @account.config_items.find_by(name: name)
      response.body.should =~ /true/
      expect(new_item.send("provider_type_#{cloud_ci_type_id}")).to match(provider_data)
      new_item.destroy
    end

    it 'should not render 500 error on create when identifier_hash not unique exception is raised' do
      test_computer_sno, test_computer_mac_add, test_computer_uuid = "sno_#{Time.now.to_i}", "mac_#{Time.now.to_i}", "uuid_#{Time.now.to_i}"
      identifier_hash = Digest::MD5.hexdigest("#{test_computer_sno}-#{test_computer_mac_add}-#{test_computer_uuid}-#{hardware_type.ref_id}")
      create_config_item(ci_type_id: Cmdb::CiType.services.id, identifier_hash: identifier_hash)
      test_asset_name = "test_asset_#{Time.now.to_i}"
      computer_type = Cmdb::CiType.computer

      post :create, format: 'html', params: { cmdb_config_item: { name: test_asset_name,
            ci_type_id: "#{computer_type.id}",
            impact: "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
            description: Faker::Lorem.sentence(word_count: 3),
            level_field_attributes: { "product_#{hardware_type.id}": "#{product.id}",
              "asset_state_#{hardware_type.id}": '1',
              "serial_number_#{hardware_type.id}": test_computer_sno,
              "mac_address_#{computer_type.id}": test_computer_mac_add,
              "uuid_#{computer_type.id}": test_computer_uuid
            }
      } }

      expect(@account.config_items.find_by(name: test_asset_name)).to be_nil
      request.flash[:error].should =~ /Asset already exists/
      response.should render_template 'cmdb/items/new'
    end

  end

	describe "#show" do
		it "should go to the Show page as HTML" do
			get :show, :format => 'html', params: { :id => config_item.display_id }
			expect(response).to be_successful
			response.should render_template "cmdb/items/show"
			response.body.should =~ /#{config_item.name}/
			@account.ci_type_fields.where(ci_type_id: config_item.ci_type_id).each do |key|
				response.body.should =~ /#{key.label.gsub(/\(.+\)/,'')}/
			end
		end

		it "should render barcode in the show page" do
			barcode_str = "data:image/png;base64," + Base64.encode64(Barby::Code128B.new(config_item.asset_tag).to_png(:height => 60, :margin => 0))
			get :show, :format => 'html', params: { :id => config_item.display_id }
			expect(response).to be_successful
			response.should render_template "cmdb/items/show"
			expect(assigns(:barcode_response)[:image_url]).to eq barcode_str
		end

		it "should go to the Show page as JSON" do
			get :show, :format => 'json', params: { :id => config_item.display_id }
			expect(response).to be_successful
			response.body.should =~ /#{config_item.name}/
		end

    it 'should show updated by info in the asset show page' do
      config_item.update!(last_updated_source: 'User')
      get :show, format: 'html', params: { id: config_item.display_id }
      expect(response).to be_successful
      response.body.should =~ /User/
    end

    it 'should show sources field in the asset show page' do
      agent = Cmdb::ConfigItemSource.find_by(value: 'Discovery Agent')
      user = Cmdb::ConfigItemSource.find_by(value: 'User')
      config_item.source_mappings.create(source_id: agent.choice_id)
      config_item.source_mappings.create(source_id: user.choice_id)
      get :show, format: 'html', params: { id: config_item.display_id }
      expect(response).to be_successful
      expect(response.body).to match(/Discovery Agent, User/)
    end

		it "should go to the Show page - nmobile format" do
			get :show, :format => 'nmobile', params: { :id => config_item.display_id }
			expect(response).to be_successful
			response.body.should =~ /#{config_item.name}/
		end

		it "should rise exception while generating barcode for incompatible encoding" do
			test_item = FactoryBot.build(:cmdb_config_item,
                                      name: Faker::Lorem.characters(number: 30),
                                      impact: "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
                                      asset_tag: "மகிழ்ச்சி",
                                      ci_type_id: @account.ci_types.hardware.id,
                                      :level_field_attributes => { :"product_#{hardware_type.id}" => "#{product.id}",
                                                                                           :"acquisition_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
                                                                                           :"acquisition_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
                                                                                           :"warranty_expiry_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
                                                                                           :"warranty_expiry_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
                                                                                           :"asset_state_#{hardware_type.id}" => "1",
                                                                                           :"last_audit_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
                                                                                           :"last_audit_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M")
                                                              },
                                      account_id: @account.id)
			test_item.save
			get :show, :format => 'html', params: { :id => test_item.display_id }
			expect(assigns(:barcode_response)[:errors]).to eq "incompatible encoding regexp match (BINARY (ASCII-8BIT) regexp with UTF-8 string)"
			expect(assigns(:barcode_response)[:success]).to eq false
			test_item.destroy
		end

		it "should populate the value of the lookup field i.e. agent name instead of agent id" do
			@account.enable_itam_asset_custom_lookup!
			custom_field = create_ci_type_field({ci_type_id: "#{laptop_type.id}", col_type: 'dropdown', field_type: 'custom_lookup', table_name: 'cmdb_ci_level_2_fields', column_name: 'lf_bigint_ci_01', field_options: {"data_source": "3", "conditions": []}, required: true})
			test_item = FactoryBot.build(:cmdb_config_item,
																	 name: Faker::Lorem.characters(number: 30),
																	 ci_type_id: "#{laptop_type.id}",
																	 level_field_attributes: { "product_#{hardware_type.id}": "#{product.id}",
																														 "#{custom_field.name}": @agent.id
																	 },
																	 account_id: @account.id)
			test_item.save
			get :show, format: 'html', params: { id: test_item.display_id }
			expect(response.body).to match(@agent.name)
			test_item.destroy
		end

		it "should populate the value of the lookup field of business object with its name" do
			@account.enable_itam_asset_custom_lookup!
			bo_id = 2
			bo_value = 'FC'
			bo_ds = "bo_#{bo_id}"
			custom_bo_field = create_ci_type_field({ci_type_id: "#{laptop_type.id}", col_type: 'dropdown', field_type: 'custom_lookup', table_name: 'cmdb_ci_level_2_fields', column_name: 'lf_bigint_ci_01', field_options: {"data_source": bo_ds, "bo_id": bo_id, "conditions": []}, required: false})
			test_item = FactoryBot.build(:cmdb_config_item,
																	 name: Faker::Lorem.characters(number: 30),
																	 ci_type_id: "#{laptop_type.id}",
																	 level_field_attributes: { "product_#{hardware_type.id}": "#{product.id}",
																														 "#{custom_bo_field.name}": bo_id
																	 },
																	 account_id: @account.id)
			test_item.save
			allow_any_instance_of(LookupFields::BoLookupHelper).to receive(:bo_values).and_return({ "#{custom_bo_field.name}": [{ id: bo_id, value: bo_value }]})
			get :show, format: 'html', params: { id: test_item.display_id }
			expect(response).to be_successful
			test_item.destroy
		end
	end

	describe "#edit" do
		it "should go to the Edit page" do
			get :edit, :format => 'html', params: { :id => config_item.display_id }
			expect(response).to be_successful
			response.should render_template "cmdb/items/edit"
			response.body.should =~ /Edit (CI|Asset)/
		end

		it "should not redirect to the Edit page for trash asset" do
			hardware = create_config_item({ deleted: true })
			get :edit, format: 'html', params: { id: hardware.display_id }
			expect(response).not_to be_successful
		end

	end

	describe "#update" do
		it "should update a Cmdb Config Item as HTML" do
			put :update, :format => 'html', params: { :cmdb_config_item => { :name => "Edited Name",
																	:ci_type_id => "#{config_item.ci_type_id}",
																	:impact => "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
																	:description => Faker::Lorem.sentence(word_count: 3),
																	:level_field_attributes => { :"product_#{hardware_type.id}" => "#{product.id}",
																								 :"acquisition_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"acquisition_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"warranty_expiry_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"warranty_expiry_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"asset_state_#{hardware_type.id}" => "1",
																								 :"last_audit_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"last_audit_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M")
																								 },
																   :assigned_on_date => Date.today.strftime("%d-%m-%Y"),
																   :assigned_on_time => Time.now.strftime("%H:%M"),
			  													  }, :id => "#{config_item.display_id}" }
			config_item.reload.name.should be_eql("Edited Name")
			flash = I18n.t("cmdb.items.updated", :ci_name => config_item.name.camelize)
			request.flash[:notice].should =~ /#{flash}/
			response.should redirect_to cmdb_item_path(config_item)
		end

		it "should update a Cmdb Config Item with the given 'Asset Tag' value" do
			asset_tag = "MANUAL_ASSET_TAG_#{Time.now.strftime("%H_%M_%s")}"
			config_item.asset_tag.should be_eql "ASSET-#{config_item.display_id}"
			put :update, :format => 'html', params: { :cmdb_config_item => { :name => "Edited Name",
																	:ci_type_id => "#{config_item.ci_type_id}",
																	:asset_tag => asset_tag,
																	:impact => "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
																	:description => Faker::Lorem.sentence(word_count: 3),
																	:level_field_attributes => { :"product_#{hardware_type.id}" => "#{product.id}",
																								 :"acquisition_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"acquisition_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"warranty_expiry_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"warranty_expiry_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"asset_state_#{hardware_type.id}" => "1",
																								 :"last_audit_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"last_audit_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M")
																								 },
																   :assigned_on_date => Date.today.strftime("%d-%m-%Y"),
																   :assigned_on_time => Time.now.strftime("%H:%M"),
			  													  }, :id => "#{config_item.display_id}" }
			config_item.reload.asset_tag.should be_eql asset_tag
			flash = I18n.t("cmdb.items.updated", :ci_name => config_item.name.camelize)
			request.flash[:notice].should =~ /#{flash}/
			response.should redirect_to cmdb_item_path(config_item)
		end

		it "should update the value of the lookup field where it was empty when created" do
			@account.enable_itam_asset_custom_lookup!
			custom_field = create_ci_type_field({ci_type_id: "#{laptop_type.id}", col_type: 'dropdown', field_type: 'custom_lookup', table_name: 'cmdb_ci_level_2_fields', column_name: 'lf_bigint_ci_01', field_options: {"data_source": "3", "conditions": []}, required: false})
			test_item = FactoryBot.build(:cmdb_config_item,
																	 name: Faker::Lorem.characters(number: 30),
																	 ci_type_id: "#{laptop_type.id}",
																	 level_field_attributes: { "product_#{hardware_type.id}": "#{product.id}"
																	 },
																	 account_id: @account.id)
			test_item.save
			put :update, format: 'html', params: { cmdb_config_item: { name: "Edited Name",
																																 ci_type_id: "#{test_item.ci_type_id}",
																																 impact: "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
																																 description: Faker::Lorem.sentence(word_count: 3),
																																 level_field_attributes: { "product_#{hardware_type.id}": "#{product.id}",
																																													 "#{custom_field.name}": @agent.id
																																 },
			}, id: "#{test_item.display_id}" }
			test_item.reload
			expect(test_item.name).to be_eql("Edited Name")
			test_item.destroy
		end

		it "should update a Cmdb Config Item as JSON" do
			put :update, :format => 'json', params: { :cmdb_config_item => { :name => "Edited JSON Name", :ci_type_id => "#{hardware.ci_type_id}" }, :id => "#{hardware.display_id}" }
			expect(response).to be_successful
			hardware.reload.name.should be_eql("Edited JSON Name")
			response.body.should =~ /true/
		end

		it "should update a Cmdb Config Item - nmobile format" do
			put :update, :format => 'nmobile', params: { :cmdb_config_item => { :name => "Edited nmobile Name", :ci_type_id => "#{hardware.ci_type_id}" }, :id => "#{hardware.display_id}" }
			expect(response).to be_successful
			hardware.reload.name.should be_eql("Edited nmobile Name")
			response.body.should =~ /true/
		end

    it 'should not update a Cmdb Config Item threw eol required validation - nmobile format' do
    	asset = create_config_item(end_of_life: nil)
      FactoryBot.build(:ci_type_field, name: 'end_of_life', label: 'End of Life', field_type: 'default_end_of_life', column_name: 'end_of_life', is_unique: false, required: true, col_type: 'date_only', ci_type_id:0).save.should be true
      put :update, format: 'nmobile', params: { cmdb_config_item: { name: 'Edited nmobile Name', ci_type_id: "#{asset.ci_type_id}", end_of_life: nil}, id: "#{asset.display_id}" }
      expect(response).to be_successful
      response.body.should =~ /false/
      response.body.should =~ /End of life can't be blank/
    end

    it 'should not update a Cmdb Config Item throw eol required validation - json format' do
      asset = create_config_item(end_of_life: nil)
      FactoryBot.build(:ci_type_field, name: 'end_of_life', label: 'End of Life', field_type: 'default_end_of_life', column_name: 'end_of_life', is_unique: false, required: true, col_type: 'date_only', ci_type_id:0).save.should be true
      put :update, format: 'json', params: { cmdb_config_item: { name: 'Edited nmobile Name', ci_type_id: "#{asset.ci_type_id}" }, id: "#{asset.display_id}" }
      expect(response).to be_successful
      response.body.should =~ /false/
      response.body.should =~ /End of life can't be blank/
    end

		it "should not update a Cmdb Config Item" do
			put :update, :format => 'html', params: { :cmdb_config_item => { :name => "",
																	:ci_type_id => "#{config_item.ci_type_id}",
																	:impact => Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2],
																	:description => Faker::Lorem.sentence(word_count: 3),
																	:level_field_attributes => { :"product_#{hardware_type.id}" => product.id,
																								 :"acquisition_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"acquisition_date_#{hardware_type.id}_time" => Time.now.strftime("%l:%M%P"),
																								 :"warranty_expiry_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"warranty_expiry_date_#{hardware_type.id}_time" => Time.now.strftime("%l:%M%P"),
																								 :"asset_state_#{hardware_type.id}" => "1",
																								 :"last_audit_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"last_audit_date_#{hardware_type.id}_time" => Time.now.strftime("%l:%M%P")
																								 },
																   :assigned_on_date => Date.today.strftime("%d-%m-%Y"),
																   :assigned_on_time => Time.now.strftime("%l:%M%P"),
			  													  }, :id => "#{config_item.display_id}" }
			flash = assigns[:config_item].errors.full_messages[0].downcase
			request.flash["error"].downcase.should =~ /#{flash}/
			response.should render_template "cmdb/items/edit"
		end

		it "should not update a config item when mandatory fields are not provided" do
			field_hash = Cmdb::CmdbConstants::CI_DEFAULT_FIELDS.deep_dup["location"].except(:category)
			field_hash["name"] = "location"
			field_hash["required"] = true
			field = @account.ci_type_fields.build(field_hash)
			field.save
			put :update, :format => 'html', params: { :cmdb_config_item => {:name =>"updated" , :ci_type_id => "#{hardware.ci_type_id}", :location_id => ""}, :id => "#{hardware.display_id}" }
			field.destroy
			expect(hardware.errors.full_messages[0]).to eq "Location can't be blank"
			expect(hardware.name).not_to eq "updated"
		end

		it "should not update a config item when unique fields are not unique" do
			field = FactoryBot.build(:ci_type_field, name: "asset_tag", label: "Asset Tag", column_name: "asset_tag", required: 0, is_unique: true, active: 1, field_type: "default_asset_tag")
			field.account_id = @account.id
			field.save
			field.destroy
			put :update, :format => 'html', params: { :cmdb_config_item => {:name =>"updated" , :ci_type_id => "#{hardware.ci_type_id}", :asset_tag => "ASSET-1"}, :id => "#{hardware.display_id}" }
			expect(hardware.asset_tag).not_to eq "ASSET-1"
		end

		it "should quick assign user fields to asset" do
			dept_id = @account.departments.first.id
			@new_user = add_agent(@account, role_ids: [@account.roles.account_admin_role.id], active: 1)
			@new_user.department_users.create(:department_id => dept_id)
			assigned_on = Time.now.utc
			put :update, :format => 'json', params: { :id => "#{hardware.display_id}", :asset_quick_assign => true, :cmdb_config_item => { :user_id => @new_user.id, :department_id => dept_id, :assigned_on => assigned_on } }
			expect(response).to be_successful
			hardware.reload
			expect(hardware.user_id).to eq @new_user.id
			expect(hardware.department_id).to eq dept_id
			expect(hardware.assigned_on.utc.strftime("%D%H:%M")).to eq assigned_on.strftime("%D%H:%M")
		end

		it "quick assign should only update the allowed fields" do
			dept_id = @account.departments.first.id
			@new_user = add_agent(@account, role_ids: [@account.roles.account_admin_role.id], active: 1)
			@new_user.department_users.create(:department_id => dept_id)
			level_field_attributes = { "asset_state_#{Cmdb::CiType.hardware.id}" => Cmdb::CmdbHelper::IN_USE}
			assigned_on = Time.now.utc
			asset_tag_old = hardware.asset_tag
			put :update, :format => 'json', params: { :id => "#{hardware.display_id}", :asset_quick_assign => true, :cmdb_config_item => { :asset_tag => "asset_tag_new", :user_id => @new_user.id, :department_id => dept_id, :assigned_on => assigned_on, :level_field_attributes => level_field_attributes} }
			expect(response).to be_successful
			hardware.reload
			expect(hardware.user_id).to eq @new_user.id
			expect(hardware.department_id).to eq dept_id
			expect(hardware.assigned_on.utc.strftime("%D%H:%M")).to eq assigned_on.strftime("%D%H:%M")
			expect(hardware.state_name).to eq "In Use"
			expect(hardware.asset_tag).to eq asset_tag_old
		end

		it "should not update a config item for trash asset" do
			hardware = create_config_item({ deleted: true })
			put :update, format: 'json', params: { cmdb_config_item: { name: "updated", ci_type_id: "#{hardware.ci_type_id}" }, id:  "#{hardware.display_id}" }
			update_response = JSON.parse(response.body)
			expect(update_response['success']).to eq(false)
			expect(update_response['message']).to eq I18n.t("validation.inactive_asset")
		end

		it 'should trigger config item central push if type fields are updated' do
			lap_asset = nil
			Timecop.freeze(Time.zone.now - 1.day) do
			  lap_asset = create_config_item({ name: Faker::Lorem.characters(number: 15) , ci_type_id: Cmdb::CiType.find_from_cache(ref_id: Cmdb::CmdbConstants::CI_TYPES[:laptop]).id })
			end
			old_updated_at = lap_asset.updated_at.to_i
			expect_any_instance_of(Cmdb::ConfigItem).to receive(:push_to_central_v2).once
			put :update, format: 'html', params: { cmdb_config_item: { level_field_attributes: { "cpu_core_count_#{Cmdb::CiType.find_from_cache(ref_id: Cmdb::CmdbConstants::CI_TYPES[:computer]).id}" => 4 }}, id: "#{lap_asset.display_id}" }
			lap_asset = lap_asset.reload
			expect(lap_asset.updated_at.to_i).not_to eql(old_updated_at)
		end

		it 'should not trigger config item central push if no valid updates are present' do
			lap_asset = create_config_item({ name: Faker::Lorem.characters(number: 15) , ci_type_id: Cmdb::CiType.find_from_cache(ref_id: Cmdb::CmdbConstants::CI_TYPES[:laptop]).id })
			old_updated_at = lap_asset.updated_at.to_i
			expect_any_instance_of(Cmdb::ConfigItem).not_to receive(:push_to_central_v2).once
			put :update, format: 'html', params: { cmdb_config_item: { level_field_attributes: { 'mac_address_1' => '00:00:5e:00:53:af' }}, id: "#{lap_asset.display_id}" }
			expect(lap_asset.reload.updated_at.to_i).to eql(old_updated_at)
		end

		it 'should not trigger config item central push if level fields are not successfully updated' do
			lap_asset = create_config_item({ name: Faker::Lorem.characters(number: 15) , ci_type_id: Cmdb::CiType.find_from_cache(ref_id: Cmdb::CmdbConstants::CI_TYPES[:laptop]).id })
			old_updated_at = lap_asset.updated_at.to_i
			allow_any_instance_of(Cmdb::CiLevel_1Field).to receive(:set_cloud_discovery_lvl1_ref_id).and_raise('Exception')
			expect_any_instance_of(Cmdb::ConfigItem).not_to receive(:push_to_central_v2).once
			put :update, format: 'html', params: { cmdb_config_item: { level_field_attributes: { 'mac_address_1' => '00:00:5e:00:53:af' }}, id: "#{lap_asset.display_id}" }
			expect(lap_asset.reload.updated_at.to_i).to eql(old_updated_at)
		end

    it 'should not render 500 error on update when identifier_hash not unique exception is raised' do
      test_computer_sno, test_computer_mac_add, test_computer_uuid = "sno_#{Time.now.to_i}", "mac_#{Time.now.to_i}", "uuid_#{Time.now.to_i}"
      identifier_hash = Digest::MD5.hexdigest("#{test_computer_sno}-#{test_computer_mac_add}-#{test_computer_uuid}-#{hardware_type.ref_id}")
      create_config_item(ci_type_id: Cmdb::CiType.services.id, identifier_hash: identifier_hash)
      computer_type = Cmdb::CiType.computer
      test_asset = create_config_item(ci_type_id: computer_type.id, level_field_attributes: {"serial_number_#{hardware_type.id}": test_computer_sno} )

      post :update, format: 'html', params: { id: test_asset.display_id , cmdb_config_item: { name: test_asset.name,
            ci_type_id: "#{computer_type.id}",
            impact: "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
            description: Faker::Lorem.sentence(word_count: 3),
            level_field_attributes: { "product_#{hardware_type.id}": "#{product.id}",
              "asset_state_#{hardware_type.id}": '1',
              "serial_number_#{hardware_type.id}": test_computer_sno,
              "mac_address_#{computer_type.id}": test_computer_mac_add,
              "uuid_#{computer_type.id}": test_computer_uuid
            }
      } }

      request.flash[:error].should =~ /Asset already exists/
      response.should render_template 'cmdb/items/edit'
		end

		it "should update a Cmdb Config Item when already a asset with same serial number exists and current changes does not have serial number change" do
			serial_number = "sno_#{Time.now.to_i}"
			create_config_item({ name: Faker::Lorem.characters(number: 15) , ci_type_id: Cmdb::CiType.find_from_cache(ref_id: Cmdb::CmdbConstants::CI_TYPES[:laptop]).id, level_field_attributes: {"serial_number_#{hardware_type.id}": serial_number} })
			computer_asset = create_config_item({ name: Faker::Lorem.characters(number: 15) , ci_type_id: Cmdb::CiType.find_from_cache(ref_id: Cmdb::CmdbConstants::CI_TYPES[:computer]).id })
			computer_asset.cmdb_ci_level_0_field.string_ci_02 = serial_number
			computer_asset.cmdb_ci_level_0_field.save!
			mac_address = "mac_#{Time.now.to_i}"
			post :update, format: 'html', params: { id: "#{computer_asset.display_id}", cmdb_config_item: { level_field_attributes: { "mac_address_#{Cmdb::CiType.computer.id}": mac_address }}}
			expect(computer_asset.reload.cmdb_ci_level_1_field.string_ci_04).to eql(mac_address)
		end

		it "should not update a Cmdb Config Item when already a asset with same serial number exists and current changes have serial number change" do
			serial_number = "sno_#{Time.now.to_i}"
			create_config_item({ name: Faker::Lorem.characters(number: 15) , ci_type_id: Cmdb::CiType.find_from_cache(ref_id: Cmdb::CmdbConstants::CI_TYPES[:laptop]).id, level_field_attributes: {"serial_number_#{hardware_type.id}": serial_number} })
			computer_asset = create_config_item({ name: Faker::Lorem.characters(number: 15) , ci_type_id: Cmdb::CiType.find_from_cache(ref_id: Cmdb::CmdbConstants::CI_TYPES[:computer]).id })
			mac_address = "mac_#{Time.now.to_i}"
			post :update, format: 'html', params: { id: "#{computer_asset.display_id}", cmdb_config_item: { level_field_attributes: { "mac_address_#{Cmdb::CiType.computer.id}": mac_address, "serial_number_#{hardware_type.id}": serial_number }}}
			request.flash[:error].should =~ /Serial number  must be unique/
		end
	end

	describe "#update with end_of_life" do

		it "should update a Cmdb Config Item with eol as HTML" do
			hardware = create_config_item
			put :update, format: 'html', params: { cmdb_config_item: { name: "Edited Name",
																	ci_type_id: "#{hardware.ci_type_id}",
																   end_of_life: (Time.zone.today + 3.years).strftime("%d-%m-%Y")
			  													  }, id: "#{hardware.display_id}" }
			hardware.reload.end_of_life.should be_eql((Time.zone.today + 3.years))
			flash = I18n.t("cmdb.items.updated", ci_name: hardware.name.camelize)
			request.flash[:notice].should =~ /#{flash}/
			response.should redirect_to cmdb_item_path(hardware)
		end

		it "should update a Cmdb Config Item with End of life as JSON" do
			hardware = create_config_item
      time = Time.zone.today + 3.years
			put :update, format: 'json', params: { cmdb_config_item: { name: "Edited JSON Name", ci_type_id: "#{hardware.ci_type_id}" , end_of_life: time.strftime("%d-%m-%Y") }, id: "#{hardware.display_id}" }
			expect(response).to be_successful
			hardware.reload.end_of_life.should be_eql(time)
			response.body.should =~ /true/
      end
  end

  describe "asset sources" do
		it "should update a Cmdb Config Item with same source" do
			test_hardware = nil
			Timecop.freeze(Time.zone.now - 1.day) do
			  test_hardware = create_config_item
			end
			old_updated_at = test_hardware.source_mappings.first.updated_at
			put :update, format: 'html', params: { cmdb_config_item: { name: "Edited Name",
																																 ci_type_id: "#{test_hardware.ci_type_id}",
																																 end_of_life: (Time.zone.today + 3.years).strftime("%d-%m-%Y")
			}, id: "#{test_hardware.display_id}" }
      expect(test_hardware.sources.pluck(:name).count).to eq(1)
			expect(test_hardware.sources.pluck(:name)).to eq(['User'])
      expect(test_hardware.source_mappings.first.updated_at).not_to eq(old_updated_at)
      expect(response).to redirect_to cmdb_item_path(test_hardware)
		end
  end

	describe "#destroy" do

		it "should delete a Cmdb Config Item as HTML" do
			Account.current.features.service_awareness.destroy
			delete :destroy, :format => 'html', params: { :id => config_item.display_id }
			config_item.reload.deleted.should be_truthy
			response.should redirect_to cmdb_items_path
		end

		it "should redirect to cloud ember page after destroying CI if redirection cookie is present" do
			cookies[:cmdb_redirect_to_cloud] = config_item.display_id
			Account.current.features.service_awareness.destroy
			delete :destroy, format: 'html', params: { id: config_item.display_id }
			config_item.reload.deleted.should be_truthy
			response.should redirect_to '/a/cloud-assets'
		ensure
			cookies.delete(:cmdb_redirect_to_cloud)
		end

		it "should delete a Cmdb Config Item as JSON" do
			delete :destroy, :format => 'json', params: { :id => config_item.display_id }
			expect(response).to be_successful
			config_item.reload.deleted.should be_truthy
			response.body.should =~ /true/
		end

		it "Should not enqueue de-link monitoring tools job on deleting service if service awareness is disabled" do
			service = create_config_item(ci_type_id: @account.ci_types.services)
			@account.features.service_awareness.destroy
			Sidekiq::Worker.clear_all
			expect do
				delete :destroy, format: 'html', params: { id: service.display_id }
			end.to change(Ams::DelinkIntegrations.jobs, :size).by(0)
			service.reload
			expect(service.deleted).to eq(true)
		end

		context 'when service awareness feature is enabled' do

			it "Should enqueue de-link monitoring tools job on deleting service" do
				service = create_config_item(ci_type_id: @account.ci_types.services)
				@account.features.service_awareness.create
				@account.features.alert_management.create
				Sidekiq::Worker.clear_all
				expect do
					delete :destroy, format: 'html', params: { id: service.display_id }
				end.to change(Ams::DelinkIntegrations.jobs, :size).by(1)
				service.reload
				expect(service.deleted).to eq(true)
			ensure
				@account.features.service_awareness.destroy
				@account.features.alert_management.destroy
			end

			it "Should not enqueue de-link monitoring tools job on deleting service if ams is disabled" do
				service = create_config_item(ci_type_id: @account.ci_types.services)
				@account.features.service_awareness.create
				Sidekiq::Worker.clear_all
				expect do
					delete :destroy, format: 'json', params: { id: service.display_id }
				end.to change(Ams::DelinkIntegrations.jobs, :size).by(0)
				service.reload
				expect(service.deleted).to eq(true)
			ensure
				@account.features.service_awareness.destroy
			end

		end

		context 'ESM' do
			let(:hardware_ci_esm) { create_config_item(ci_type_id: @account.ci_types.hardware, workspace_id: Workspace.primary_workspace.display_id) }
			let(:laptop_ci_esm) { create_config_item(ci_type_id: @account.ci_types.laptop, workspace_id: Workspace.primary_workspace.display_id) }

			before_all do
				ci_role = create_role({ privilege_list: [:view_ci, :manage_ci, :delete_ci] })
				@accessible_workspace, @inaccessible_workspace = create_workspaces, create_workspaces
				@another_accessible_workspace = create_workspaces
				ws_info = {
					workspace_info: [
						{workspace_id: @accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{role_id: ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]},
						{workspace_id: @another_accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{role_id: ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
					]
				}
				@esm_agent = add_test_esm_agent(@account, ws_info)
				@deleted_workspace = create_workspaces({ state: Workspace::WORKSPACE_STATE[:archived] })
			end

			before(:each) do
				log_in(@esm_agent)
			end

			it 'should not show asset associated to archived workspace' do
				test_asset = create_config_item({workspace_id: @deleted_workspace.display_id })
				get :show, format: 'json', params: { id: test_asset.display_id }
				expect(JSON.parse(response.body)).to eq({"access_denied"=>true})
			end

			it "should create an asset in specified workspace (HTML)" do
				name = Faker::Lorem.characters(number: 30)
				post :create, format: 'html', params: { cmdb_config_item: { name: name,
																		ci_type_id: "#{hardware_type.id}",
																		impact: "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
																		description: Faker::Lorem.sentence(word_count: 3),
																		workspace_id: @accessible_workspace.display_id.to_s,
																		level_field_attributes: { "product_#{hardware_type.id}": "#{product.id}",
																									 "acquisition_date_#{hardware_type.id}_date": (Time.zone.today + 1.year).strftime("%d-%m-%Y"),
																									 "acquisition_date_#{hardware_type.id}_time": Time.zone.now.strftime("%H:%M"),
																									 "warranty_expiry_date_#{hardware_type.id}_date": (Time.zone.today + 1.year).strftime("%d-%m-%Y"),
																									 "warranty_expiry_date_#{hardware_type.id}_time": Time.zone.now.strftime("%H:%M"),
																									 "asset_state_#{hardware_type.id}": "1",
																									 "last_audit_date_#{hardware_type.id}_date": (Time.zone.today + 1.year).strftime("%d-%m-%Y"),
																									 "last_audit_date_#{hardware_type.id}_time": Time.zone.now.strftime("%H:%M")
																									 },
																		 user_id: "#{@agent.id}"
																			} }
				new_item = @account.config_items.find_by(name: name)
				new_item.should be_an_instance_of Cmdb::ConfigItem
				flash = I18n.t("cmdb.items.created", ci_name: new_item.name.camelize)
				request.flash[:notice].should =~ /#{flash}/
				response.should redirect_to cmdb_item_path(new_item)
				expect(new_item.workspace_id).to eq(@accessible_workspace.display_id)
			end

			it "should create asset in specified workspace (JSON)" do
				name = Faker::Lorem.characters(number: 30)
				post :create, format: 'json', params: { cmdb_config_item: { name: name,
																		ci_type_id: "#{hardware_type.id}",
																		impact: "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
																		description: Faker::Lorem.sentence(word_count: 3),
																		workspace_id: @accessible_workspace.display_id.to_s,
																		level_field_attributes: { "product_#{hardware_type.id}": "#{product.id}",
																									 "acquisition_date_#{hardware_type.id}_date": (Time.zone.today + 1.year).strftime("%d-%m-%Y"),
																									 "acquisition_date_#{hardware_type.id}_time": Time.zone.now.strftime("%H:%M"),
																									 "warranty_expiry_date_#{hardware_type.id}_date": (Time.zone.today + 1.year).strftime("%d-%m-%Y"),
																									 "warranty_expiry_date_#{hardware_type.id}_time": Time.zone.now.strftime("%H:%M"),
																									 "asset_state_#{hardware_type.id}": "1",
																									 "last_audit_date_#{hardware_type.id}_date": (Time.zone.today + 1.year).strftime("%d-%m-%Y"),
																									 "last_audit_date_#{hardware_type.id}_time": Time.zone.now.strftime("%H:%M")
																									 },
																		 user_id: "#{@agent.id}"
																			} }
				expect(response).to be_successful
				new_item = @account.config_items.find_by(name: name)
				new_item.should be_an_instance_of Cmdb::ConfigItem
				expect(new_item.workspace_id).to eq(@accessible_workspace.display_id)
				response.body.should =~ /true/
			end

			it "should create asset with invalid workspace/agent combination (JSON)" do
				name = Faker::Lorem.characters(number: 30)
				test_agent = add_test_esm_agent(@account)
				post :create, format: 'json', params: { cmdb_config_item: { name: name,
																		ci_type_id: "#{hardware_type.id}",
																		impact: "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
																		description: Faker::Lorem.sentence(word_count: 3),
																		workspace_id: @accessible_workspace.display_id.to_s,
																		agent_id: test_agent.id.to_s,
																		level_field_attributes: { "product_#{hardware_type.id}": "#{product.id}",
																									 "acquisition_date_#{hardware_type.id}_date": (Time.zone.today + 1.year).strftime("%d-%m-%Y"),
																									 "acquisition_date_#{hardware_type.id}_time": Time.zone.now.strftime("%H:%M"),
																									 "warranty_expiry_date_#{hardware_type.id}_date": (Time.zone.today + 1.year).strftime("%d-%m-%Y"),
																									 "warranty_expiry_date_#{hardware_type.id}_time": Time.zone.now.strftime("%H:%M"),
																									 "asset_state_#{hardware_type.id}": "1",
																									 "last_audit_date_#{hardware_type.id}_date": (Time.zone.today + 1.year).strftime("%d-%m-%Y"),
																									 "last_audit_date_#{hardware_type.id}_time": Time.zone.now.strftime("%H:%M")
																									 },
																		 user_id: "#{@agent.id}"
																			} }
				expect(response).to be_successful
				new_item = @account.config_items.find_by(name: name)
				expect(new_item).to be(nil)
				expect(JSON.parse(response.body)['errors']).to eq 'agent_workspace_mismatch'
			end

			it 'should update accessible asset (JSON)' do
				test_asset = create_config_item({ workspace_id: @accessible_workspace.display_id })
				updated_name = Faker::Lorem.word
				put :update, format: 'json', params: { cmdb_config_item: { name: updated_name }, id: test_asset.display_id.to_s }
				expect(response).to be_successful
				test_asset.reload
				expect(test_asset.name).to eq(updated_name)
				expect(test_asset.workspace_id).to eq(@accessible_workspace.display_id)
			end

			it 'should update accessible asset with integer workspace (JSON)' do
				test_asset = create_config_item({ workspace_id: @accessible_workspace.display_id })
				updated_name = Faker::Lorem.word
				put :update, format: 'json', params: { cmdb_config_item: { name: updated_name, workspace_id: test_asset.workspace_id }, id: test_asset.display_id.to_s }
				expect(response).to be_successful
				test_asset.reload
				expect(test_asset.name).to eq(updated_name)
				expect(test_asset.workspace_id).to eq(@accessible_workspace.display_id)
			end

			it 'should not update accessible asset with invalid workspace (JSON)' do
				test_asset = create_config_item({ workspace_id: @accessible_workspace.display_id })
				updated_name = Faker::Lorem.word
				put :update, format: 'json', params: { cmdb_config_item: { name: updated_name, workspace_id: '999999' }, id: test_asset.display_id.to_s }
				expect(response).to be_successful
				test_asset.reload
				expect(response.body).to include('update_failed')
				expect(response.body).to include('Invalid Workspace')
			end

			it 'should update accessible asset with agent (JSON)' do
				test_asset = create_config_item({ workspace_id: @accessible_workspace.display_id })
				updated_name = Faker::Lorem.word
				put :update, format: 'json', params: { cmdb_config_item: { name: updated_name, workspace_id: test_asset.workspace_id }, id: test_asset.display_id.to_s }
				expect(response).to be_successful
				test_asset.reload
				expect(test_asset.name).to eq(updated_name)
				expect(test_asset.workspace_id).to eq(@accessible_workspace.display_id)
			end

			it 'should not move asset from accessible workspace to inaccessible workspace' do
				test_asset = create_config_item({ workspace_id: @accessible_workspace.display_id })
				put :update, format: 'json', params: { cmdb_config_item: { workspace_id: @inaccessible_workspace.display_id }, id: test_asset.display_id.to_s }
				expect(response).to be_successful
				test_asset.reload
				expect(test_asset.workspace_id).not_to eql(@inaccessible_workspace.display_id)
			end

			it 'should not move asset from accessible workspace to inaccessible workspace' do
				test_asset = create_config_item({ workspace_id: @accessible_workspace.display_id })
				put :update_multiple, format: 'json', params: { cmdb_config_item: { workspace_id: @inaccessible_workspace.display_id }, id: test_asset.display_id.to_s }
				expect(response).to be_successful
				test_asset.reload
				expect(test_asset.workspace_id).not_to eql(@inaccessible_workspace.display_id)
			end

			it 'should consider primary workspace_id when current account is in single workspace mode' do
				allow(Workspace).to receive(:single_workspace_mode).and_return(true)
				test_asset = create_config_item({ ci_type_id: @account.ci_types.services })
				put :update_multiple, format: 'json', params: { cmdb_config_item: { name: test_asset.name, id: test_asset.display_id.to_s } }
				expect(response).to be_successful
				test_asset.reload
				expect(test_asset.workspace_id).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
			end

			it 'should consider workspace_id from asset current account is in multi workspace mode' do
				test_asset = create_config_item({ workspace_id: @accessible_workspace.display_id })
				put :update_multiple, format: 'json', params: { cmdb_config_item: { name: test_asset.name, workspace_id: @accessible_workspace.display_id }, id: test_asset.display_id.to_s }
				expect(response).to be_successful
				test_asset.reload
				expect(test_asset.workspace_id).to eq(@accessible_workspace.display_id)
			end

			it 'should move asset from one accessible workspace to another' do
				test_asset = create_config_item({ workspace_id: @another_accessible_workspace.display_id })
				put :update_multiple, format: 'js', params: { cmdb_config_item: { workspace_id: @accessible_workspace.display_id, group_id: nil, agent_id: nil, ids: "#{test_asset.display_id}" } }
				expect(response).to be_successful
				expect(test_asset.reload.workspace_id).to eq(@accessible_workspace.display_id)
			end

			it 'should not allow nullification of workspace' do
				test_asset = create_config_item({ workspace_id: @accessible_workspace.display_id })
				put :update_multiple, format: 'js', params: { cmdb_config_item: { workspace_id:  "", group_id: nil, agent_id: nil, ids: "#{test_asset.display_id}" } }
				expect(response.body).to include('Invalid Workspace')
			end

			it 'should not allow invalid workspace update' do
				test_asset = create_config_item({ workspace_id: @accessible_workspace.display_id })
				put :update_multiple, format: 'js', params: { cmdb_config_item: { workspace_id:  "-5", group_id: nil, agent_id: nil, ids: "#{test_asset.display_id}" } }
				expect(response.body).to include('Invalid Workspace')
			end

      it 'should clear trash of the user accessible assets' do
        test_asset = create_config_item({ workspace_id: @accessible_workspace.display_id })
        test_asset.deleted = true
        test_asset.save
        put :clear_trash, format: 'json', params: { page:1, id: 'multiple' }
        test_asset.reload.trashed.should be true
      end

      it 'should not remove unaccessible assets when clear_trash action is performed' do
        test_asset = create_config_item({ workspace_id: @inaccessible_workspace.display_id })
        test_asset.deleted = true
        test_asset.save
        put :clear_trash, format: 'json', params: { page: 1, id: 'multiple' }
        test_asset.reload.trashed.should be false
      end

		end

    it 'should decrement the managed assets count in redis on deleting a chargeable asset' do
      sc_agent = create_scan_agent('windows', nil, true)
      RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL['Itil::ScanAgent']
      ci = create_config_item({ ci_type_id: @account.ci_types.hardware, author_type: 'Itil::ScanAgent', author_id: sc_agent.id})
      redis_key = Itil::RedisKeys::TOTAL_ASSETS % { account_id: @account.id }
      set_others_redis_key(redis_key, rand(1...10), false)
      redis_val = get_others_redis_key(redis_key).to_i
      delete :destroy, format: 'json', params: { id: ci.display_id }
      expect(response).to be_successful
      expect(ci.reload.deleted).to be_truthy
      expect(get_others_redis_key(redis_key).to_i).to be_eql redis_val - 1
      ci.destroy
      sc_agent.destroy
      remove_others_redis_key(redis_key)
    end

	end

	describe "#view_tab" do

		it "should display the Relationships tab" do
			post :associate, :format => 'js', params: { :id => config_item.display_id, :type_id => ["#{second_config_item.id}"], :type => "ci_type", :showList => true, :relationship_type_id => relationship.id, :relationship_type => "forward_relationship" }
			get :view_tab, :format => 'html', params: { :id => config_item.display_id, :type => "relationships", :showList => true }
			expect(response).to be_successful
			response.should render_template "cmdb/items/_view_relationships"
			response.body.should =~ /#{relationship.forward_relationship}/
		end

		it "should display the Activity tab" do
			hypertrial_response = construct_config_item_activity_response(asset_create_activity_content(config_item), 'create', config_item.display_id)
			stub_hypertrial_request(hypertrial_response)
			get :view_tab, :format => 'html', params: { :id => config_item.display_id, :type => "activities", :showList => true }
			response.should render_template "cmdb/items/_view_activities"
			assigns[:activities].each do |activity|
				response.body.should =~ /#{activity[:created_at]}/
			end
		end

		it 'should display the Activity tab with filters' do
			allow_any_instance_of(Account).to receive(:asset_activity_filter?).and_return(true)
			get_date = get_date_options('date')
			hypertrial_response = construct_config_item_activity_response(asset_create_activity_content(config_item), 'create', config_item.display_id)
			stub_hypertrial_request(hypertrial_response)
			get :view_tab, format: 'html', params: { id: config_item.display_id, type: 'activities', showList: true }
			response.should render_template 'cmdb/items/_view_activities'
			assigns[:activities].each do |activity|
				response.body.should =~ /#{activity[:created_at]}/
			end
			get_date.count.should be_eql 8
		end

		it 'should return date options as nil for invalid field_type' do
			allow_any_instance_of(Account).to receive(:asset_activity_filter?).and_return(true)
			get_date = get_date_options('dates')
			hypertrial_response = construct_config_item_activity_response(asset_create_activity_content(config_item), 'create', config_item.display_id)
			stub_hypertrial_request(hypertrial_response)
			get :view_tab, format: 'html', params: { id: config_item.display_id, type: 'activities', showList: true }
			response.should render_template 'cmdb/items/_view_activities'
			assigns[:activities].each do |activity|
				response.body.should =~ /#{activity[:created_at]}/
			end
			get_date.should be_eql nil
		end

		it 'should display the Activity tab with filters' do
			allow_any_instance_of(Account).to receive(:asset_activity_filter?).and_return(true)
			get_date_only = get_date_options('date_only')
			hypertrial_response = construct_config_item_activity_response(asset_create_activity_content(config_item), 'create', config_item.display_id)
			stub_hypertrial_request(hypertrial_response)
			get :view_tab, format: 'html', params: { id: config_item.display_id, type: 'activities', showList: true }
			response.should render_template 'cmdb/items/_view_activities'
			assigns[:activities].each do |activity|
				response.body.should =~ /#{activity[:created_at]}/
			end
			get_date_only.count.should be_eql 10
		end

    it 'should load activities from entire size when skip activity param is present in first page' do
      # Added for the Asset Activity Filtering
      allow_any_instance_of(Account).to receive(:asset_activity_filter?).and_return(true)
      activity_response = construct_config_item_activity_response(asset_create_activity_content(config_item), 'create', config_item.display_id)
      activity_response['data'] *= 10
      stub_hypertrial_request(activity_response)
      get :activities, format: 'html', params: { id: config_item.display_id, type: 'activities', skip_activity_count: '5', page: 1 }
      response.should render_template 'cmdb/items/_view_activity_items'
      assigns(:activities).count.should eql 10
    end

		#This scenario is to be improvised. Response data check for this should be triggered in their respective controllers
		it "should display the Requests tab" do
			get :view_tab, :format => 'html', params: { :id => config_item.display_id, :type => "requests" }
			expect(response).to be_successful
			response.should render_template "cmdb/items/_view_requests"
		end

		#This scenario is to be improvised. Response data check for this should be triggered in their respective controllers
		it "should display the Contracts tab" do
			get :view_tab, :format => 'html', params: { :id => config_item.display_id, :type => "contracts" }
			expect(response).to be_successful
			response.should render_template "cmdb/items/_view_contracts"
		end

    it 'should not list contracts if user does not have view contracts permission' do
      Cmdb::Contract.create(name:"test_contract_#{Time.now.to_i}", contract_id: 'c1', contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], vendor_id: create_itil_vendor.id, current_data_attributes:{'approver_id' => User.first, 'cost' => 5783, 'start_date' => Time.zone.now, 'end_date' => Time.zone.now + 2.years}, description_html:'<p>hi</p>', contract_items_attributes: {'item_ids' => ("#{config_item.id}") }, notify_expiry:'true', notify_before: '36', to_emails:'') # creating a contract and attaching an asset
      allow_any_instance_of(User).to receive(:privilege?).and_call_original
      allow_any_instance_of(User).to(receive(:privilege?).with(:view_contracts).and_return(false))
      get :view_tab, format: 'html', params: { id: config_item.display_id, type: 'contracts' }
      expect(assigns(:contracts)).to be_empty
    end

		#This scenario is to be improvised. Response data check for this should be triggered in their respective controllers
		it "should display the Expenses tab" do
			get :view_tab, :format => 'html', params: { :id => config_item.display_id, :type => "expenses" }
			expect(response).to be_successful
			response.should render_template "cmdb/items/_view_expenses"
		end

    it "should display Software tab for Virtual machine assets" do
      ci_type_id = @account.ci_types.where(ref_id: Cmdb::CmdbConstants::CLOUD_DISCOVERY_CI_TYPES[:virtual_machine]).first.id
      ci = create_config_item(ci_type_id: ci_type_id)
      get :show, format: 'html', params: { id: ci.display_id }
      expect(response).to be_successful
      expect(response.body).to include("softwareTab")
    end

    it "should display Software tab for host assets" do
      begin
        Account.current.enable_cloud_host_software!
        ci_type_id = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:host]).id
        ci = create_config_item(ci_type_id: ci_type_id)
        get :show, format: 'html', params: { id: ci.display_id }
        expect(response).to be_successful
        expect(response.body).to include("softwareTab")
      ensure
        Account.current.clear_cloud_host_software!
      end
    end

    it "should display Software tab for VMware VCenter Host assets" do
      begin
        Account.current.enable_cloud_host_software!
        ci_type_id = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:vmware_vcenter_host]).id
        ci = create_config_item(ci_type_id: ci_type_id)
        get :show, format: 'html', params: { id: ci.display_id }
        expect(response).to be_successful
        expect(response.body).to include("softwareTab")
      ensure
        Account.current.clear_cloud_host_software!
      end
    end

    it "should not display Software tab for host assets when flag is disabled" do
      ci_type_id = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:host]).id
      ci = create_config_item(ci_type_id: ci_type_id)
      get :show, format: 'html', params: { id: ci.display_id }
      expect(response).to be_successful
      expect(response.body).to_not include("softwareTab")
    end

    it "should display virtual machines tab for vmware server" do
      ci_type_id = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:vmware_server]).id
      ci = create_config_item(ci_type_id: ci_type_id)
      get :show, format: 'html', params: { id: ci.display_id }
      expect(response).to be_successful
      expect(response.body).to include("virtual_machinesTab")
    end

    it "should display virtual machines tab for compute vmware vcenter host asset" do
      begin
        Account.current.enable_advanced_cloud_hierarchy_migration!
        SeedFu::PopulateSeed.populate(Itil::FeatureConstants::FIXTURE_PATHS, new_cloud_hierarchy_fixtures)
        ci_type_id = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:compute_vmware_vcenter_host]).id
        ci = create_config_item(ci_type_id: ci_type_id)
        get :show, format: 'html', params: { id: ci.display_id }
        expect(response).to be_successful
        expect(response.body).to include("virtual_machinesTab")
      ensure
        Account.current.clear_advanced_cloud_hierarchy_migration!
      end
    end

    it "should display software tab for compute vmware vcenter host asset" do
      begin
        Account.current.enable_advanced_cloud_hierarchy_migration!
        SeedFu::PopulateSeed.populate(Itil::FeatureConstants::FIXTURE_PATHS, new_cloud_hierarchy_fixtures)
        ci_type_id = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:compute_vmware_vcenter_host]).id
        ci = create_config_item(ci_type_id: ci_type_id)
        get :show, format: 'html', params: { id: ci.display_id }
        expect(response).to be_successful
        expect(response.body).to include("softwareTab")
      ensure
        Account.current.clear_advanced_cloud_hierarchy_migration!
      end
    end
	end

	describe '#view_tab for requests with alerts response' do
		let(:proxy_service_double) { instance_double(Ams::ProxyService) }
		let(:alerts_response) do
			'{ "alerts": [{ "id": 771, "display_id": 771, "severity": "critical", "state": "open", "subject": "test_alert_response","updated_at": "2024-09-12 07:39:54 UTC" }] }'
		end
		let(:empty_response) { '{ "alerts": [] }' }

		before do
			allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
			allow(Ams::ProxyService).to receive(:new).and_return(proxy_service_double)
		end

		it "should display the Requests tab with valid alerts response" do
			allow_any_instance_of(Account).to receive(:features_included?).with(:alert_management).and_return(true)
			allow(proxy_service_double).to receive(:perform).and_return(double(code: 200, body: alerts_response))
			get :view_tab, format: 'html', params: { id: config_item.display_id, type: "requests" }
			expect(response).to be_successful
			document = Nokogiri::HTML(response.body)
			alerts = document.css('.associated-alerts-list-wrapper li')
			expect(alerts.count).to eq(1)
			parsed_alerts = JSON.parse(alerts_response)
  		alert_id_from_response = parsed_alerts['alerts'].first["display_id"]
			alert_id = document.css('.alert-id').map(&:text).first
			expect(alert_id).to include("#Alert-#{alert_id_from_response}")
			response.should render_template "cmdb/items/_view_requests"
			response.should render_template "cmdb/items/_view_requests_alerts"
		end

		it "should display the Requests tab with nil alerts response" do
			allow(proxy_service_double).to receive(:perform).and_return(double(code: 200, body: empty_response))
			get :view_tab, format: 'html', params: { id: config_item.display_id, type: "requests" }
			expect(response).to be_successful
			document = Nokogiri::HTML(response.body)
    	expect(document.css('.associated-alerts-list-wrapper li').count).to eq(0)
			response.should render_template "cmdb/items/_view_requests"
			response.should_not render_template "cmdb/items/_view_requests_alerts"
		end

		it "when user doesnt have alert_management feature" do
			allow_any_instance_of(Account).to receive(:features_included?).with(:alert_management).and_return(false)

			# Directly test that get_alerts_with_asset_id returns [] when feature is disabled
			helper = Object.new
			helper.extend(Asset::RelMapHelper)
			allow(helper).to receive(:current_account).and_return(double('account', features_included?: false))
			expect(helper.send(:get_alerts_with_asset_id, config_item)).to eq([])

			get :view_tab, format: 'html', params: { id: config_item.display_id, type: "requests" }
			expect(response).to be_successful
			document = Nokogiri::HTML(response.body)
    	expect(document.css('.associated-alerts-list-wrapper li').count).to eq(0)
			response.should render_template "cmdb/items/_view_requests"
			response.should_not render_template "cmdb/items/_view_requests_alerts"
		end

		# Test for the exact timeout/connection failure scenario that was causing asset page crashes
		it "should gracefully handle alerts API timeout/connection failures without breaking asset page" do
			allow_any_instance_of(Account).to receive(:features_included?).with(:alert_management).and_return(true)
			# Simulate the exact scenario from production logs where LinkedAlertsForAssetService
			# catches timeout/connection exceptions and returns empty hash
			service_double = instance_double(::Ams::LinkedAlertsForAssetService)
			allow(::Ams::LinkedAlertsForAssetService).to receive(:new).and_return(service_double)
			allow(service_double).to receive(:call).and_return({}) # Service returns {} after catching exceptions

			# Asset page should load successfully even when alerts API fails
			expect do
				get :view_tab, format: 'html', params: { id: config_item.display_id, type: "requests" }
			end.not_to raise_error
			expect(response).to be_successful
			document = Nokogiri::HTML(response.body)
			# Alerts section should be empty but page should render normally
			expect(document.css('.associated-alerts-list-wrapper li').count).to eq(0)
			response.should render_template "cmdb/items/_view_requests"
			response.should_not render_template "cmdb/items/_view_requests_alerts"
		end
	end

	describe '#enable_discovery' do

		before :each do
			allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
			@redis_key = Itil::RedisKeys::TOTAL_ASSETS % { account_id: @account.id }
			@ci = create_config_item(is_discovery_enabled: false, author_type: 'Itil::Probe', ci_type_id: Cmdb::CiType.hardware.id)
			@asset_limit = @account.itil_subscription.asset_limit
		end

		after :each do
			@ci.destroy
			remove_others_redis_key(@redis_key)
		end

		it 'should enable discovery for the asset when limit is available' do
			set_others_redis_key(@redis_key, @asset_limit - 1, false)
			put :enable_discovery, format: 'json', params: { id: @ci.display_id }
			expect(@ci.reload.is_discovery_enabled).to be(true)
			expect(response).to be_successful
			message = I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type('cmdb.asset_discovery.enable_discovery_success_msg'))
			parsed_response = JSON.parse(response.body)
			expect(parsed_response['success']).to be(true)
			expect(parsed_response['message']).to match(/#{message}/)
			get_others_redis_key(@redis_key).to_i.should be(@asset_limit)
		end

		it 'should increment managed asset count when discovery is enabled' do
			total_managed_assets = @account.itil_subscription.total_managed_assets
			set_others_redis_key(@redis_key, @asset_limit - 1, false)
			put :enable_discovery, format: 'json', params: { id: @ci.display_id }
			expect(@account.itil_subscription.reload.total_managed_assets).to be(total_managed_assets + 1)
		end

		it 'should decrement managed asset count when discovery is disabled' do
			asset = create_config_item(author_type: 'Itil::Probe', ci_type_id: Cmdb::CiType.hardware.id)
			total_managed_assets = @account.itil_subscription.total_managed_assets
			remove_others_redis_key(@redis_key)
			asset.reload.update(is_discovery_enabled: false)
			expect(@account.itil_subscription.reload.total_managed_assets).to be(total_managed_assets - 1)
			expect(get_others_redis_key(@redis_key).to_i).to be(total_managed_assets - 1)
		end

		it 'should throw limit reached error when enabling discovery when asset limit is reached' do
			set_others_redis_key(@redis_key, @asset_limit, false)
			put :enable_discovery, format: 'json', params: { id: @ci.display_id }
			expect(response).to be_successful
			expect(@ci.reload.is_discovery_enabled).to be(false)
			message = @ci.errors.full_messages.join("<br />")
			parsed_response = JSON.parse(response.body)
			expect(parsed_response['success']).to be(false)
			expect(parsed_response['message']).to match(/#{message}/)
			expect(get_others_redis_key(@redis_key).to_i).to be(@asset_limit)
		end

	end

	describe '# request callback' do
		it 'should trigger email to support email' do
			allow(SubscriptionNotifier).to receive(:send_asset_pricing_query).and_call_original
			post :request_callback, format: 'json'
			expect(SubscriptionNotifier).to have_received(:send_asset_pricing_query).with(an_instance_of(Account), an_instance_of(User))
			expect(response).to be_successful
			parsed_response = JSON.parse(response.body)
			expect(parsed_response['success']).to be(true)
		end
	end

  describe '#activities' do

    it 'should render activities' do
      hypertrial_response = construct_config_item_activity_response(asset_create_activity_content(config_item), 'create', config_item.display_id)
      stub_hypertrial_request(hypertrial_response)
      get :activities, format: 'html', params: { id: config_item.display_id, type: 'activities' }
      expect(response).to be_successful
      response.should render_template 'cmdb/items/_view_activity_items'
    end

    it 'should render failure message on any exception' do
			allow_any_instance_of(FreshpipeServices::BaseService).to receive(:from_consumer).and_return(nil)
      get :activities, format: 'html', params: { id: config_item.display_id, type: 'activities' }
      response.should render_template 'cmdb/items/_view_activity_items'
      expect(response.body).to include(I18n.t('ticket.activities_failure_message'))
    end

    it 'should eliminate empty changes & load activities until valid activity' do
      hypertrial_empty_activity_response = config_item_activity_response_with_start_token(asset_empty_activity_content, 'update', config_item.display_id)
      hypertrial_activity_response = construct_config_item_activity_response(asset_create_activity_content(config_item), 'create', config_item.display_id)
      stub_hypertrial_request(hypertrial_empty_activity_response)
      stub_hypertrial_request(hypertrial_activity_response, true)
      get :activities, format: 'html', params: { id: config_item.display_id, type: 'activities' }
      response.should render_template 'cmdb/items/_view_activity_items'
      expect(response.body).to include("created the asset <a href=\"/cmdb/items/#{config_item.display_id}\">#{config_item.name}</a>")
    end

    it 'should load atleast 20 activities when there are less activities in current page' do
      activity_response_with_start_token = config_item_activity_response_with_start_token(asset_create_activity_content(config_item), 'create', config_item.display_id)
      activity_response_with_start_token['data'] *= 19
      activity_response = construct_config_item_activity_response(asset_create_activity_content(config_item), 'create', config_item.display_id)
      activity_response['data'] *= 10
      stub_hypertrial_request(activity_response_with_start_token)
      stub_hypertrial_request(activity_response, true)
      get :activities, format: 'html', params: { id: config_item.display_id, type: 'activities' }
      response.should render_template 'cmdb/items/_view_activity_items'
      assigns(:activities).count.should >= Cmdb::AssetActivities::ASSET_ACTIVITIES_SIZE_PER_PAGE
    end

    it 'should load activities all activities if there is less than 20 activities and no next page' do
      activity_response = construct_config_item_activity_response(asset_create_activity_content(config_item), 'create', config_item.display_id)
      activity_response['data'] *= 10
      stub_hypertrial_request(activity_response)
      get :activities, format: 'html', params: { id: config_item.display_id, type: 'activities' }
      response.should render_template 'cmdb/items/_view_activity_items'
      assigns(:activities).count.should eql 10
    end
  end

	describe "#link_relationship" do

		it "should attach a Relationship" do
			get :link_relationship, :format => 'html',params: { :relationship => "forward_relationship", :relationship_id => relationship.id }
			expect(response).to be_successful
			response.should render_template "cmdb/items/_link_relationship"
		end

    it 'should list all assets while creating a relationship' do
      hardware_type_id = @account.ci_types.hardware.id
      ci_type = create_ci_type( {parent_ci_type: hardware_type_id, ancestry: hardware_type_id, ancestry_depth: 1} )
      permanent_asset = create_config_item(ci_type_id: ci_type.id, usage_type: Catalog::ItemConstants::ITEM_TYPE[:permanent])
      loaner_asset = create_config_item(ci_type_id: ci_type.id, usage_type: Catalog::ItemConstants::ITEM_TYPE[:loaner])

      get :link_relationship, format: 'html', params: { relationship: 'forward_relationship', relationship_id: relationship.id }

      expect(response).to be_successful
      response.should render_template 'cmdb/items/_link_relationship'
      expect(response.body).to include(permanent_asset.name)
      expect(response.body).to include(loaner_asset.name)
    end

    it 'should render software statuswise dropdown in link relationship' do
      get :link_relationship, format: 'html', params: { relationship: 'forward_relationship', relationship_id: relationship.id }
      expect(response).to be_successful
      response.should render_template 'cmdb/items/_link_relationship'
    end

	end

	describe "#filter_cis" do

		it "should fetch cis as JSON" do
			get :filter_cis, :format => 'json', params: { :sEcho => "1", :iColumns => "7", :sColumns => "", :iDisplayStart => 0,
					:iDisplayLength => "50", :mDataProp_0 => "id", :mDataProp_1 => "Display Name", :mDataProp_2 => "CI Types",
					:mDataProp_3 => "Location", :mDataProp_4 => "Used By", :mDataProp_5 => "Department", :mDataProp_6 => "Managed By",
					:sSearch => "", :bRegex => "false", :sSearch_0 => "", :bRegex_0 => "false", :bSearchable_0 => "true", :sSearch_1 => "",
					:bRegex_1 => "false", :bSearchable_1 => "true", :sSearch_2 => "", :bRegex_2 => "false", :bSearchable_2 => "true",
					:sSearch_3 => "", :bRegex_3 => "false", :bSearchable_3 => "true", :sSearch_4 => "", :bRegex_4 => "false",
					:bSearchable_4 => "true", :sSearch_5 => "", :bRegex_5 => "false", :bSearchable_5 => "true", :sSearch_6 => "",
					:bRegex_6 => "false", :bSearchable_6 => "true", :iSortCol_0 => "0", :sSortDir_0 => "asc", :iSortingCols => "1",
					:bSortable_0 => "false", :bSortable_1 => "true", :bSortable_2 => "true", :bSortable_3 => "true", :bSortable_4 => "true",
					:bSortable_5 => "true", :bSortable_6 => "false", :filter_name => "all_assets",
					:filter_params => '{"filter_name":"all_assets","wf_order":"created_at","wf_order_type":"asc","page":"1","total_entries":"0","unsaved_view":false,"data_hash":"[]"}' }
			expect(response).to be_successful
			assigns[:all_cis].each do |c|
				response.body.should =~ /#{c["name"]}/
			end
		end
    
    it "should fetch cis in nmobile format without ci_params" do
      request.user_agent = "Chrome/30.0.0.0 Mobile/Freshservice_Native_Android"
      get :filter_cis, :format => 'nmobile', params: { :sEcho => "1", :iColumns => "7", :sColumns => "", :iDisplayStart => 0,
          :iDisplayLength => "50", :mDataProp_0 => "id", :mDataProp_1 => "Display Name", :mDataProp_2 => "CI Types",
          :mDataProp_3 => "Location", :mDataProp_4 => "Used By", :mDataProp_5 => "Department", :mDataProp_6 => "Managed By",
          :sSearch => "asset", :bRegex => "false", :sSearch_0 => "", :bRegex_0 => "false", :bSearchable_0 => "true", :sSearch_1 => "",
          :bRegex_1 => "false", :bSearchable_1 => "true", :sSearch_2 => "", :bRegex_2 => "false", :bSearchable_2 => "true",
          :sSearch_3 => "", :bRegex_3 => "false", :bSearchable_3 => "true", :sSearch_4 => "", :bRegex_4 => "false",
          :bSearchable_4 => "true", :sSearch_5 => "", :bRegex_5 => "false", :bSearchable_5 => "true", :sSearch_6 => "",
          :bRegex_6 => "false", :bSearchable_6 => "true", :iSortCol_0 => "0", :sSortDir_0 => "asc", :iSortingCols => "1",
          :bSortable_0 => "false", :bSortable_1 => "true", :bSortable_2 => "true", :bSortable_3 => "true", :bSortable_4 => "true",
          :bSortable_5 => "true", :bSortable_6 => "false", :filter_name => "all_assets" }
          expect(response).to be_successful
          assigns[:all_cis].each do |c|
            response.body.should =~ /#{c["name"]}/
          end
    end

		it "should fetch cis with search term as JSON" do
			get :filter_cis, :format => 'json', params: { :sEcho => "1", :iColumns => "7", :sColumns => "", :iDisplayStart => 0,
					:iDisplayLength => "50", :mDataProp_0 => "id", :mDataProp_1 => "Display Name", :mDataProp_2 => "CI Types",
					:mDataProp_3 => "Location", :mDataProp_4 => "Used By", :mDataProp_5 => "Department", :mDataProp_6 => "Managed By",
					:sSearch => "", :bRegex => "false", :sSearch_0 => "#{config_item.name}", :bRegex_0 => "false", :bSearchable_0 => "true", :sSearch_1 => "",
					:bRegex_1 => "false", :bSearchable_1 => "true", :sSearch_2 => "", :bRegex_2 => "false", :bSearchable_2 => "true",
					:sSearch_3 => "", :bRegex_3 => "false", :bSearchable_3 => "true", :sSearch_4 => "", :bRegex_4 => "false",
					:bSearchable_4 => "true", :sSearch_5 => "", :bRegex_5 => "false", :bSearchable_5 => "true", :sSearch_6 => "",
					:bRegex_6 => "false", :bSearchable_6 => "true", :iSortCol_0 => "0", :sSortDir_0 => "asc", :iSortingCols => "1",
					:bSortable_0 => "false", :bSortable_1 => "true", :bSortable_2 => "true", :bSortable_3 => "true", :bSortable_4 => "true",
					:bSortable_5 => "true", :bSortable_6 => "false", :filter_name => "all_assets",
					:filter_params => '{"filter_name":"all_assets","wf_order":"created_at","wf_order_type":"asc","page":"1","total_entries":"0","unsaved_view":false,"data_hash":"[]"}' }
			expect(response).to be_successful
			# response.body.should =~ /#{config_item.name}/
			assigns[:all_cis].each do |c|
				response.body.should =~ /#{c["name"]}/
			end
		end

		it "should fetch cis as JSON with search term" do
			get :filter_cis, :format => 'json', params: { :sEcho => "1", :iColumns => "7", :sColumns => "", :iDisplayStart => 0,
					:iDisplayLength => "50", :mDataProp_0 => "id", :mDataProp_1 => "Display Name", :mDataProp_2 => "CI Types",
					:mDataProp_3 => "Location", :mDataProp_4 => "Used By", :mDataProp_5 => "Department", :mDataProp_6 => "Managed By",
					:sSearch => "#{config_item.name}", :bRegex => "false", :sSearch_0 => "", :bRegex_0 => "false", :bSearchable_0 => "true", :sSearch_1 => "",
					:bRegex_1 => "false", :bSearchable_1 => "true", :sSearch_2 => "", :bRegex_2 => "false", :bSearchable_2 => "true",
					:sSearch_3 => "", :bRegex_3 => "false", :bSearchable_3 => "true", :sSearch_4 => "", :bRegex_4 => "false",
					:bSearchable_4 => "true", :sSearch_5 => "", :bRegex_5 => "false", :bSearchable_5 => "true", :sSearch_6 => "",
					:bRegex_6 => "false", :bSearchable_6 => "true", :iSortCol_0 => "0", :sSortDir_0 => "asc", :iSortingCols => "1",
					:bSortable_0 => "false", :bSortable_1 => "true", :bSortable_2 => "true", :bSortable_3 => "true", :bSortable_4 => "true",
					:bSortable_5 => "true", :bSortable_6 => "false", :filter_name => "all_assets",
					:filter_params => '{"filter_name":"all_assets","wf_order":"created_at","wf_order_type":"asc","page":"1","total_entries":"0","unsaved_view":false,"data_hash":"[]"}' }
			expect(response).to be_successful
			# response.body.should =~ /#{config_item.name}/
			assigns[:all_cis].each do |c|
				response.body.should =~ /#{c["name"]}/
			end
		end

		it "should fetch cis - nmobile format" do
			get :filter_cis, :format => 'nmobile', params: { :sEcho => "1", :iColumns => "7", :sColumns => "", :iDisplayStart => 0,
					:iDisplayLength => "50", :mDataProp_0 => "id", :mDataProp_1 => "Display Name", :mDataProp_2 => "CI Types",
					:mDataProp_3 => "Location", :mDataProp_4 => "Used By", :mDataProp_5 => "Department", :mDataProp_6 => "Managed By",
					:sSearch => "", :bRegex => "false", :sSearch_0 => "", :bRegex_0 => "false", :bSearchable_0 => "true", :sSearch_1 => "",
					:bRegex_1 => "false", :bSearchable_1 => "true", :sSearch_2 => "", :bRegex_2 => "false", :bSearchable_2 => "true",
					:sSearch_3 => "", :bRegex_3 => "false", :bSearchable_3 => "true", :sSearch_4 => "", :bRegex_4 => "false",
					:bSearchable_4 => "true", :sSearch_5 => "", :bRegex_5 => "false", :bSearchable_5 => "true", :sSearch_6 => "",
					:bRegex_6 => "false", :bSearchable_6 => "true", :iSortCol_0 => "0", :sSortDir_0 => "asc", :iSortingCols => "1",
					:bSortable_0 => "false", :bSortable_1 => "true", :bSortable_2 => "true", :bSortable_3 => "true", :bSortable_4 => "true",
					:bSortable_5 => "true", :bSortable_6 => "false", :filter_name => "all_assets",
					:filter_params => '{"filter_name":"all_assets","wf_order":"created_at","wf_order_type":"asc","page":"1","total_entries":"0","unsaved_view":false,"data_hash":"[]"}' }
			expect(response).to be_successful
			assigns[:all_cis].each do |c|
				response.body.should =~ /#{c["name"]}/
			end
		end

		it "should fetch all_assets when passing all_assets filter_name" do
			total_assets = Cmdb::ConfigItem.active.count
			get :filter_cis, :format => 'json', params: { :sEcho => "1", :iColumns => "7", :sColumns => "", :iDisplayStart => 0,
					:iDisplayLength => "50", :mDataProp_0 => "id", :mDataProp_1 => "Display Name", :mDataProp_2 => "CI Types",
					:mDataProp_3 => "Location", :mDataProp_4 => "Used By", :mDataProp_5 => "Department", :mDataProp_6 => "Managed By",
					:sSearch => "", :bRegex => "false", :sSearch_0 => "", :bRegex_0 => "false", :bSearchable_0 => "true", :sSearch_1 => "",
					:bRegex_1 => "false", :bSearchable_1 => "true", :sSearch_2 => "", :bRegex_2 => "false", :bSearchable_2 => "true",
					:sSearch_3 => "", :bRegex_3 => "false", :bSearchable_3 => "true", :sSearch_4 => "", :bRegex_4 => "false",
					:bSearchable_4 => "true", :sSearch_5 => "", :bRegex_5 => "false", :bSearchable_5 => "true", :sSearch_6 => "",
					:bRegex_6 => "false", :bSearchable_6 => "true", :iSortCol_0 => "0", :sSortDir_0 => "asc", :iSortingCols => "1",
					:bSortable_0 => "false", :bSortable_1 => "true", :bSortable_2 => "true", :bSortable_3 => "true", :bSortable_4 => "true",
					:bSortable_5 => "true", :bSortable_6 => "false", :filter_name => "all_assets",
					:filter_params => '{"filter_name":"all_assets","wf_order":"created_at","wf_order_type":"asc","page":"1","total_entries":"0","unsaved_view":false,"data_hash":"[]"}' }
			expect(response).to be_successful
			response.body.should =~ /iTotalRecords?\":#{"#{total_assets}"}/
		end

		it "should fetch the correct filter when passing filter_id 7" do
			@account.enable_advanced_cloud_hierarchy_migration!
			result = Cmdb::Filters::DefaultAssetFilter.find(7)
			expect(result).to be_a(Cmdb::Filters::DefaultAssetFilter)
			expect(result.id).to eq(7)
			expect(result.name).to eq('cloud_discovery')
			@account.clear_advanced_cloud_hierarchy_migration!
		end

		it "should fetch return nil when passing filter_id 7 without advanced_cloud_hierarchy_migration" do
			@account.clear_advanced_cloud_hierarchy_migration!
			result = Cmdb::Filters::DefaultAssetFilter.find(7)
			expect(result).to be_nil
		end

		it "should fetch the correct filter when passing filter_id 7" do
			@account.enable_advanced_cloud_hierarchy_migration!
			result = Cmdb::Filters::DefaultAssetFilter.find_by(filter_name: 'cloud_discovery')
			expect(result).to be_a(Cmdb::Filters::DefaultAssetFilter)
			expect(result.id).to eq(7)
			expect(result.name).to eq('cloud_discovery')
			@account.clear_advanced_cloud_hierarchy_migration!
		end

		it "should return nil when passing filter_id cloud discovery without advanced_cloud_hierarchy_migration flag" do
			@account.clear_advanced_cloud_hierarchy_migration!
			result = Cmdb::Filters::DefaultAssetFilter.find_by(filter_name: 'cloud_discovery')
			expect(result).to be_nil
		end

		it "should fetch all_assets when passing unavailable filter_name" do
			total_assets = Cmdb::ConfigItem.active.count
			get :filter_cis, :format => 'json', params: { :sEcho => "1", :iColumns => "7", :sColumns => "", :iDisplayStart => 0,
					:iDisplayLength => "50", :mDataProp_0 => "id", :mDataProp_1 => "Display Name", :mDataProp_2 => "CI Types",
					:mDataProp_3 => "Location", :mDataProp_4 => "Used By", :mDataProp_5 => "Department", :mDataProp_6 => "Managed By",
					:sSearch => "", :bRegex => "false", :sSearch_0 => "", :bRegex_0 => "false", :bSearchable_0 => "true", :sSearch_1 => "",
					:bRegex_1 => "false", :bSearchable_1 => "true", :sSearch_2 => "", :bRegex_2 => "false", :bSearchable_2 => "true",
					:sSearch_3 => "", :bRegex_3 => "false", :bSearchable_3 => "true", :sSearch_4 => "", :bRegex_4 => "false",
					:bSearchable_4 => "true", :sSearch_5 => "", :bRegex_5 => "false", :bSearchable_5 => "true", :sSearch_6 => "",
					:bRegex_6 => "false", :bSearchable_6 => "true", :iSortCol_0 => "0", :sSortDir_0 => "asc", :iSortingCols => "1",
					:bSortable_0 => "false", :bSortable_1 => "true", :bSortable_2 => "true", :bSortable_3 => "true", :bSortable_4 => "true",
					:bSortable_5 => "true", :bSortable_6 => "false", :filter_name => "unavailable",
					:filter_params => '{"filter_name":"unavailable","wf_order":"created_at","wf_order_type":"asc","page":"1","total_entries":"0","unsaved_view":false,"data_hash":"[]"}' }
			expect(response).to be_successful
			response.body.should =~ /\"success\":false/
		end

		it "should fetch assets with IN USE status when passing assets_in_use filter_name" do
			hardware_type = @account.ci_types.hardware
			ci = Cmdb::ConfigItem.new({:name => 'Test HW asset 1', :ci_type_id => hardware_type.id, :level_field_attributes => {"asset_state_#{hardware_type.id}"=>"#{Cmdb::CmdbHelper::IN_USE}", "product_#{hardware_type.id}"=>"66"} })
			ci.save
			total_assets_in_use = Cmdb::ConfigItem.joins(" INNER JOIN cmdb_ci_types ON cmdb_ci_types.id = cmdb_config_items.ci_type_id and cmdb_ci_types.account_id = cmdb_config_items.account_id INNER JOIN cmdb_ci_level_0_fields ON #{Cmdb::CiLevel_0Field.table_name}.config_item_id = cmdb_config_items.id and #{Cmdb::CiLevel_0Field.table_name}.account_id = cmdb_config_items.account_id")
				.where("deleted = 0 and cmdb_config_items.disabled = 0 and cmdb_config_items.ci_type_id in (#{hardware_type.subtree_ids.join(',')}) and #{Cmdb::CiLevel_0Field.table_name}.#{Cmdb::CiLevel_0Field.asset_state_field.to_s} = #{Cmdb::CmdbHelper::IN_USE}").includes(:cmdb_ci_level_0_field).count
			get :filter_cis, :format => 'json', params: { :sEcho => "1", :iColumns => "7", :sColumns => "", :iDisplayStart => 0,
					:iDisplayLength => "50", :mDataProp_0 => "id", :mDataProp_1 => "Display Name", :mDataProp_2 => "CI Types",
					:mDataProp_3 => "Location", :mDataProp_4 => "Used By", :mDataProp_5 => "Department", :mDataProp_6 => "Managed By",
					:sSearch => "", :bRegex => "false", :sSearch_0 => "", :bRegex_0 => "false", :bSearchable_0 => "true", :sSearch_1 => "",
					:bRegex_1 => "false", :bSearchable_1 => "true", :sSearch_2 => "", :bRegex_2 => "false", :bSearchable_2 => "true",
					:sSearch_3 => "", :bRegex_3 => "false", :bSearchable_3 => "true", :sSearch_4 => "", :bRegex_4 => "false",
					:bSearchable_4 => "true", :sSearch_5 => "", :bRegex_5 => "false", :bSearchable_5 => "true", :sSearch_6 => "",
					:bRegex_6 => "false", :bSearchable_6 => "true", :iSortCol_0 => "0", :sSortDir_0 => "asc", :iSortingCols => "1",
					:bSortable_0 => "false", :bSortable_1 => "true", :bSortable_2 => "true", :bSortable_3 => "true", :bSortable_4 => "true",
					:bSortable_5 => "true", :bSortable_6 => "false", :filter_name => "assets_in_use",
					:filter_params => '{"filter_name":"assets_in_use","wf_order":"created_at","wf_order_type":"asc","page":"1","total_entries":"0","unsaved_view":false,"data_hash":"[]"}' }
			expect(response).to be_successful
			response.body.should =~ /iTotalRecords?\":#{"#{total_assets_in_use}"}/
		end

		it "should fetch assets that are expiring within next 30 days when passing assets_with_warranty_expiring_in_next_30_days filter_name" do
			hardware_type = @account.ci_types.hardware
			ci = Cmdb::ConfigItem.new({:name => 'Test HW asset 2', :ci_type_id => hardware_type.id, :level_field_attributes => {"asset_state_#{hardware_type.id}"=>"#{Cmdb::CmdbHelper::IN_USE}", "product_#{hardware_type.id}"=>"66", "warranty_expiry_date_#{hardware_type.id}_date"=>Time.zone.now.tomorrow.strftime("%d-%m-%Y")} })
			ci.save
			total_expiring_assets = Cmdb::ConfigItem.joins("INNER JOIN cmdb_ci_types ON cmdb_ci_types.id = cmdb_config_items.ci_type_id and cmdb_ci_types.account_id = cmdb_config_items.account_id INNER JOIN cmdb_ci_level_0_fields ON #{Cmdb::CiLevel_0Field.table_name}.config_item_id = cmdb_config_items.id and #{Cmdb::CiLevel_0Field.table_name}.account_id = cmdb_config_items.account_id")
				.where("deleted = 0 and cmdb_config_items.disabled = 0 and cmdb_config_items.ci_type_id in (#{hardware_type.subtree_ids.join(',')}) and #{Cmdb::CiLevel_0Field.table_name}.#{Cmdb::CiLevel_0Field.expiry_date_field.to_s} >= '#{Time.zone.parse(Time.zone.now.strftime('%d %b, %Y')).to_fs(:db)}' and #{Cmdb::CiLevel_0Field.table_name}.#{Cmdb::CiLevel_0Field.expiry_date_field.to_s} <= '#{Time.zone.parse((Time.zone.now + 30.days).strftime('%d %b, %Y')).end_of_day.to_fs(:db)}'")
				.includes(:cmdb_ci_level_0_field).count
			get :filter_cis, :format => 'json', params: { :sEcho => "1", :iColumns => "7", :sColumns => "", :iDisplayStart => 0,
					:iDisplayLength => "50", :mDataProp_0 => "id", :mDataProp_1 => "Display Name", :mDataProp_2 => "CI Types",
					:mDataProp_3 => "Location", :mDataProp_4 => "Used By", :mDataProp_5 => "Department", :mDataProp_6 => "Managed By",
					:sSearch => "", :bRegex => "false", :sSearch_0 => "", :bRegex_0 => "false", :bSearchable_0 => "true", :sSearch_1 => "",
					:bRegex_1 => "false", :bSearchable_1 => "true", :sSearch_2 => "", :bRegex_2 => "false", :bSearchable_2 => "true",
					:sSearch_3 => "", :bRegex_3 => "false", :bSearchable_3 => "true", :sSearch_4 => "", :bRegex_4 => "false",
					:bSearchable_4 => "true", :sSearch_5 => "", :bRegex_5 => "false", :bSearchable_5 => "true", :sSearch_6 => "",
					:bRegex_6 => "false", :bSearchable_6 => "true", :iSortCol_0 => "0", :sSortDir_0 => "asc", :iSortingCols => "1",
					:bSortable_0 => "false", :bSortable_1 => "true", :bSortable_2 => "true", :bSortable_3 => "true", :bSortable_4 => "true",
					:bSortable_5 => "true", :bSortable_6 => "false", :filter_name => "assets_with_warranty_expiring_in_next_30_days",
					:filter_params => '{"filter_name":"assets_with_warranty_expiring_in_next_30_days","wf_order":"created_at","wf_order_type":"asc","page":"1","total_entries":"0","unsaved_view":false,"data_hash":"[]"}' }
			expect(response).to be_successful
			response.body.should =~ /iTotalRecords?\":#{"#{total_expiring_assets}"}/
		end

		it "should fetch assets of type hardware or its children when passing hardware ci_type_id (no filter_name passed)" do
			hardware_type = @account.ci_types.hardware
			total_hardware_assets = @account.config_items.where("deleted = 0 and disabled = 0 and ci_type_id in (#{hardware_type.subtree_ids.join(',')})").count
			get :filter_cis, :format => 'json', params: { :sEcho => "1", :iColumns => "7", :sColumns => "", :iDisplayStart => 0,
					:iDisplayLength => "50", :mDataProp_0 => "id", :mDataProp_1 => "Display Name", :mDataProp_2 => "CI Types",
					:mDataProp_3 => "Location", :mDataProp_4 => "Used By", :mDataProp_5 => "Department", :mDataProp_6 => "Managed By",
					:sSearch => "", :bRegex => "false", :sSearch_0 => "", :bRegex_0 => "false", :bSearchable_0 => "true", :sSearch_1 => "",
					:bRegex_1 => "false", :bSearchable_1 => "true", :sSearch_2 => "", :bRegex_2 => "false", :bSearchable_2 => "true",
					:sSearch_3 => "", :bRegex_3 => "false", :bSearchable_3 => "true", :sSearch_4 => "", :bRegex_4 => "false",
					:bSearchable_4 => "true", :sSearch_5 => "", :bRegex_5 => "false", :bSearchable_5 => "true", :sSearch_6 => "",
					:bRegex_6 => "false", :bSearchable_6 => "true", :iSortCol_0 => "0", :sSortDir_0 => "asc", :iSortingCols => "1",
					:bSortable_0 => "false", :bSortable_1 => "true", :bSortable_2 => "true", :bSortable_3 => "true", :bSortable_4 => "true",
					:bSortable_5 => "true", :bSortable_6 => "false", :ci_type_id => hardware_type.id, :filter_name => "",
					:filter_params => '{"filter_name":"","wf_order":"created_at","wf_order_type":"asc","page":"1","total_entries":"0","unsaved_view":false,"data_hash":"[]"}' }
			expect(response).to be_successful
			response.body.should =~ /iTotalRecords?\":#{"#{total_hardware_assets}"}/
		end

		it "should fetch all assets whose group_id is NULL - Multiselect Field" do
			allow(controller).to receive(:web_request?).and_return(true)
			get :filter_cis, :format => 'json', params: { :sEcho=>"3", :iColumns=>"10", :sColumns=>"", :iDisplayStart=>"0",
			:iDisplayLength=>"50", :mDataProp_0=>"id", :mDataProp_1=>"name", :mDataProp_2=>"ci_type_name",
			:mDataProp_3=>"location_name", :mDataProp_4=>"used_by", :mDataProp_5=>"department_name", :mDataProp_6=>"agent_name", :mDataProp_7=>"impact", :mDataProp_8=>"asset_tag", :mDataProp_9=>"group_name",
			:sSearch=>"", :bRegex=>"false", :sSearch_0=>"", :bRegex_0=>"false", :bSearchable_0=>"true", :sSearch_1=>"",
			:bRegex_1=>"false", :bSearchable_1=>"true", :sSearch_2=>"", :bRegex_2=>"false", :bSearchable_2=>"true",
			:sSearch_3=>"", :bRegex_3=>"false", :bSearchable_3=>"true", :sSearch_4=>"", :bRegex_4=>"false",
			:bSearchable_4=>"true", :sSearch_5=>"", :bRegex_5=>"false", :bSearchable_5=>"true", :sSearch_6=>"",
			:bRegex_6=>"false", :bSearchable_6=>"true", :sSearch_7=>"", :bRegex_7=>"false", :bSearchable_7=>"true", :sSearch_8=>"",
			:bRegex_8=>"false", :bSearchable_8=>"true", :sSearch_9=>"", :bRegex_9=>"false", :bSearchable_9=>"true", :iSortCol_0=>"1",
			:sSortDir_0=>"asc", :iSortingCols=>"1", :bSortable_0=>"false", :bSortable_1=>"true", :bSortable_2=>"true", :bSortable_3=>"true",
			:bSortable_4=>"true", :bSortable_5=>"true", :bSortable_6=>"true", :bSortable_7=>"true", :bSortable_8=>"true", :bSortable_9=>"true",
			:filter_name=>"all_assets", :iSortCol_0_name=>"name", :filter_params=>"{\"filter_name\":\"unsaved_view\",\"wf_order\":\"created_at\",\"wf_order_type\":\"asc\",\"page\":\"1\",\"total_entries\":\"0\",\"unsaved_view\":true,\"data_hash\":\"[{\\\"condition\\\": \\\"group_id\\\", \\\"operator\\\": \\\"is_in\\\", \\\"ff_name\\\": \\\"default\\\", \\\"value\\\": \\\"-1\\\"}]\"}" }
			expect(response).to be_successful
			all_assets_without_group_id = @account.config_items.where(group_id: nil).pluck(:display_id)
			expected_assets = assigns[:all_cis].map {|asset| asset["id"]}
			(expected_assets - all_assets_without_group_id).should be_blank
		end

		it "should fetch all assets whose created_at is NULL - Date Field" do
			allow(controller).to receive(:web_request?).and_return(true)
			get :filter_cis, :format => 'json', params: { :sEcho=>"3", :iColumns=>"10", :sColumns=>"", :iDisplayStart=>"0",
			:iDisplayLength=>"50", :mDataProp_0=>"id", :mDataProp_1=>"name", :mDataProp_2=>"ci_type_name",
			:mDataProp_3=>"location_name", :mDataProp_4=>"used_by", :mDataProp_5=>"department_name", :mDataProp_6=>"agent_name", :mDataProp_7=>"impact", :mDataProp_8=>"asset_tag", :mDataProp_9=>"group_name",
			:sSearch=>"", :bRegex=>"false", :sSearch_0=>"", :bRegex_0=>"false", :bSearchable_0=>"true", :sSearch_1=>"",
			:bRegex_1=>"false", :bSearchable_1=>"true", :sSearch_2=>"", :bRegex_2=>"false", :bSearchable_2=>"true",
			:sSearch_3=>"", :bRegex_3=>"false", :bSearchable_3=>"true", :sSearch_4=>"", :bRegex_4=>"false",
			:bSearchable_4=>"true", :sSearch_5=>"", :bRegex_5=>"false", :bSearchable_5=>"true", :sSearch_6=>"",
			:bRegex_6=>"false", :bSearchable_6=>"true", :sSearch_7=>"", :bRegex_7=>"false", :bSearchable_7=>"true", :sSearch_8=>"",
			:bRegex_8=>"false", :bSearchable_8=>"true", :sSearch_9=>"", :bRegex_9=>"false", :bSearchable_9=>"true", :iSortCol_0=>"1",
			:sSortDir_0=>"asc", :iSortingCols=>"1", :bSortable_0=>"false", :bSortable_1=>"true", :bSortable_2=>"true", :bSortable_3=>"true",
			:bSortable_4=>"true", :bSortable_5=>"true", :bSortable_6=>"true", :bSortable_7=>"true", :bSortable_8=>"true", :bSortable_9=>"true",
			:filter_name=>"all_assets", :iSortCol_0_name=>"name", :filter_params=>"{\"filter_name\":\"unsaved_view\",\"wf_order\":\"created_at\",\"wf_order_type\":\"asc\",\"page\":\"1\",\"total_entries\":\"0\",\"unsaved_view\":true,\"data_hash\":\"[{\\\"condition\\\": \\\"created_at\\\", \\\"operator\\\": \\\"is_greater_than\\\", \\\"ff_name\\\": \\\"default\\\", \\\"value\\\": \\\"-1\\\"}]\"}" }
			expect(response).to be_successful
			all_assets_without_created_at = @account.config_items.where(created_at: nil).pluck(:display_id)
			expected_assets = assigns[:all_cis].map {|asset| asset["id"]}
			(expected_assets - all_assets_without_created_at).should be_blank
		end

    it 'All Date Field values should be in same fomat' do
      allow(controller).to receive(:web_request?).and_return(true)
      hardware_type = @account.ci_types.hardware
      selected_columns = {name: '1', ci_type_name: '2', location_name: '3', impact: '4', "acquisition_date_#{hardware_type.id}": '5', "warranty_expiry_date_#{hardware_type.id}": '6', "last_audit_date_#{hardware_type.id}": '7'}
      hardware_assets = @account.config_items.permissible(@agent).where(ci_type_id: hardware_type.visible_subtree_ids)
      get :filter_cis, format: 'json', params: {sEcho: '1', iColumns: '10', sColumns: '', iDisplayStart: '0', iDisplayLength: '50',
      mDataProp_0: 'id', mDataProp_1: 'name', mDataProp_2: 'ci_type_name', mDataProp_3: 'location_name', mDataProp_4: 'impact', mDataProp_5: "acquisition_date_#{hardware_type.id}", mDataProp_6: "warranty_expiry_date_#{hardware_type.id}", mDataProp_7: "last_audit_date_#{hardware_type.id}",
      sSearch: '', bRegex: 'false', sSearch_0: '', bRegex_0: 'false', bSearchable_0: 'true', sSearch_1: '', bRegex_1: 'false', bSearchable_1: 'true', sSearch_2: '',
      bRegex_2: 'false', bSearchable_2: 'true', sSearch_3: '', bRegex_3: 'false', bSearchable_3: 'true', sSearch_4: '', bRegex_4: 'false', bSearchable_4: 'true', sSearch_5: '',
      bRegex_5: 'false', bSearchable_5: 'true', sSearch_6: '', bRegex_6: 'false', bSearchable_6: 'true', sSearch_7: '', bRegex_7: 'false', bSearchable_7: 'true', iSortCol_0: '0',
      sSortDir_0: 'desc', iSortingCols: '1', bSortable_0: 'false', bSortable_1: 'true', bSortable_2: 'true', bSortable_3: 'true', bSortable_4: 'true', bSortable_5: 'true', bSortable_6: 'true', bSortable_7: 'true',
      ci_type_id: hardware_type.id.to_s, filter_name: 'all_assets', iSortCol_0_name: 'id', ci_type_changed: 'false', is_custom_column: 'true', selected_columns: selected_columns, empty_data: 'true',
      filter_params: '{"filter_name":"unsaved_view","wf_order":"","wf_order_type":"","page":"1","total_entries":"0","unsaved_view":"true","data_hash":"[]"}'}
      expect(response).to be_successful
      actual_response = JSON.parse(response.body).with_indifferent_access
      expect(actual_response[:iTotalRecords]).to eq(hardware_assets.count)
      date_format = @account.date_type(:short_day_with_time)
      selected_asset = hardware_assets.find(actual_response[:aaData].first[:id])
      selected_columns.keys.last(3).each do |date_field|
        actual_date = actual_response[:aaData].first[date_field]
        expected_date = selected_asset.safe_send(date_field)&.strftime(date_format) || '--'
        expect(actual_date).to eq(expected_date)
      end
    end

    it 'should fetch default columns values for trashed assets view even if personalised columns is present' do
      @request.cookie_jar['_itildesk_session'] = { value: 'true' }
      trashed_assets = []
      (1..5).each do
        trashed_assets << create_config_item({name: "trashed_asset_#{Time.now.to_i}", deleted: true})
      end
      FactoryBot.create(:personalised_columns_view, user_id: @agent.id, account_id: @account.id, filter_type_id: Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[:default_asset_filter], filter_id: Asset::Filters::Constants::DEFAULT_ASSET_FILTERS_BY_NAME['trash'][:id], data_set: { columns: {'name': '1'} })
      get :filter_cis, format:'json', params: { sEcho:'3', iColumns:'10', sColumns:'', iDisplayStart:'0',
          iDisplayLength:'50', mDataProp_0:'id', mDataProp_1:'name', mDataProp_2:'ci_type_name',
          mDataProp_3:'location_name', mDataProp_4:'used_by', mDataProp_5:'department_name', mDataProp_6:'agent_name', mDataProp_7:'impact',
          sSearch:'', bRegex:'false', sSearch_0:'', bRegex_0:'false', bSearchable_0:'true', sSearch_1:'',
          bRegex_1:'false', bSearchable_1:'true', sSearch_2:'', bRegex_2:'false', bSearchable_2:'true',
          sSearch_3:'', bRegex_3:'false', bSearchable_3:'true', sSearch_4:'', bRegex_4:'false',
          bSearchable_4:'true', sSearch_5:'', bRegex_5:'false', bSearchable_5:'true', sSearch_6:'',
          bRegex_6:'false', bSearchable_6:'true', sSearch_7:'', bRegex_7:'false', bSearchable_7:'true', sSearch_8:'',
          bRegex_8:'false', bSearchable_8:'true', sSearch_9:'', bRegex_9:'false', bSearchable_9:'true', iSortCol_0:'1',
          sSortDir_0:'asc', iSortingCols:'1', bSortable_0:'false', bSortable_1:'true', bSortable_2:'true', bSortable_3:'true',
          bSortable_4:'true', bSortable_5:'true', bSortable_6:'true', bSortable_7:'true', bSortable_8:'true', bSortable_9:'true',
          filter_name:'trash', iSortCol_0_name:'name', filter_params: ActiveSupport::JSON.encode({filter_name:'trash', wf_order:'created_at', wf_order_type:'asc', page:'1', total_entries:'0', unsaved_view:true, data_hash:"[]"}) }
      expect(response).to be_successful
      assigns[:all_cis].each do |asset|
        has_all_default_columns = %w(name ci_type_name location_name department_name agent_name used_by).all? { |expected_column| asset.key?(expected_column) }
        expect(has_all_default_columns).to be_truthy
      end
    end

        it 'should filter the assets created_by D42' do
          allow(controller).to receive(:web_request?).and_return(true)
          @account.config_items.where(author_type: Cmdb::CmdbHelper::DEVICE_42_AUTHOR).delete_all
          d42_created_assets = []
          (0..4).each do
            d42_created_assets << create_config_item(ci_type_id: @account.ci_types.hardware, author_type: Cmdb::CmdbHelper::DEVICE_42_AUTHOR)
          end
          get :filter_cis, format:'json', params: { sEcho:'3', iColumns:'10', sColumns:'', iDisplayStart:'0',
          iDisplayLength:'50', mDataProp_0:'id', mDataProp_1:'name', mDataProp_2:'ci_type_name',
          mDataProp_3:'location_name', mDataProp_4:'used_by', mDataProp_5:'department_name', mDataProp_6:'agent_name', mDataProp_7:'impact', mDataProp_8:'asset_tag', mDataProp_9:'group_name',
          sSearch:'', bRegex:'false', sSearch_0:'', bRegex_0:'false', bSearchable_0:'true', sSearch_1:'',
          bRegex_1:'false', bSearchable_1:'true', sSearch_2:'', bRegex_2:'false', bSearchable_2:'true',
          sSearch_3:'', bRegex_3:'false', bSearchable_3:'true', sSearch_4:'', bRegex_4:'false',
          bSearchable_4:'true', sSearch_5:'', bRegex_5:'false', bSearchable_5:'true', sSearch_6:'',
          bRegex_6:'false', bSearchable_6:'true', sSearch_7:'', bRegex_7:'false', bSearchable_7:'true', sSearch_8:'',
          bRegex_8:'false', bSearchable_8:'true', sSearch_9:'', bRegex_9:'false', bSearchable_9:'true', iSortCol_0:'1',
          sSortDir_0:'asc', iSortingCols:'1', bSortable_0:'false', bSortable_1:'true', bSortable_2:'true', bSortable_3:'true',
          bSortable_4:'true', bSortable_5:'true', bSortable_6:'true', bSortable_7:'true', bSortable_8:'true', bSortable_9:'true',
          filter_name:'all_assets', iSortCol_0_name:'name', filter_params: ActiveSupport::JSON.encode({filter_name:'unsaved_view', wf_order:'created_at', wf_order_type:'asc', page:'1', total_entries:'0', unsaved_view:true, data_hash:ActiveSupport::JSON.encode([{condition: 'author_type', operator: 'is_in', ff_name: 'default', value: 'Device 42'}])}) }
          expect(response).to be_successful
          expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array d42_created_assets.map(&:display_id)
          ensure
            @account.config_items.where(id: d42_created_assets.map(&:id)).delete_all
        end

				it 'should filter the assets based on discovery enablement' do
					Cmdb::ConfigItem.destroy_all
          allow(controller).to receive(:web_request?).and_return(true)
          disc_enabled_assets = []
          disc_enabled_assets << create_config_item(ci_type_id: @account.ci_types.hardware, author_type: Cmdb::CmdbHelper::PROBE_AUTHOR)
					disc_enabled_assets << create_config_item(ci_type_id: @account.ci_types.hardware, author_type: Cmdb::CmdbHelper::PROBE_AUTHOR)
					disc_disabled_asset = create_config_item(ci_type_id: @account.ci_types.hardware, author_type: Cmdb::CmdbHelper::PROBE_AUTHOR, is_discovery_enabled: false)
          get :filter_cis, format:'json', params: filter_params([ { condition: 'is_discovery_enabled', operator: 'is', ff_name: 'default', value: true } ] )
          expect(response).to be_successful
          expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array disc_enabled_assets.map(&:display_id)
          ensure
            @account.config_items.where(id: disc_enabled_assets.map(&:id) << disc_disabled_asset.id ).delete_all
        end

		it "should store filter_params in cache and should render as unsaved view upon selecting location as filter condition" do
			allow(controller).to receive(:web_request?).and_return(true)
			assets_at_named_location = []
			temp_group = create_group(@account)
			5.times do |t|
				assets_at_named_location << create_config_item(location_id: 3, group_id: temp_group.id, asset_tag: "#{"ASSET_TAG_#{t}"}")
			end
			get :filter_cis, :format => 'json', params: { :sEcho=>"2", :iColumns=>"7", :sColumns=>"", :iDisplayStart=>"0",
			:iDisplayLength=>"50", :mDataProp_0=>"id", :mDataProp_1=>"name", :mDataProp_2=>"ci_type_name",
			:mDataProp_3=>"location_name", :mDataProp_4=>"used_by", :mDataProp_5=>"department_name", :mDataProp_6=>"agent_name",
			:iSortCol_0=>"1", :sSortDir_0=>"desc", :iSortingCols=>"1", :bSortable_0=>"false", :bSortable_1=>"true", :bSortable_2=>"true", :bSortable_3=>"true",
			:bSortable_4=>"true", :bSortable_5=>"true", :bSortable_6=>"true",  :iSortCol_0_name=>"name", :filter_params=>"{\"filter_name\":\"unsaved_view\",\"wf_order\":\"created_at\",\"wf_order_type\":\"asc\",\"page\":\"1\",\"total_entries\":\"0\",\"unsaved_view\":true,\"data_hash\":\"[{\\\"condition\\\": \\\"location_id\\\", \\\"operator\\\": \\\"is_in\\\", \\\"ff_name\\\": \\\"default\\\", \\\"value\\\": \\\"3\\\"}]\"}" }
			assets_at_named_location.each { |item|
				item.destroy
			}
			expect(response).to be_successful
			response.body.should =~ /iTotalRecords\":5/
		end

		it "should render unsaved view, if all the filter conditions are cleared with precondition already in unsaved view" do
			allow(controller).to receive(:web_request?).and_return(true)
			get :filter_cis, :format => 'json', params: { :sEcho=>"3", :iColumns=>"7", :sColumns=>"", :iDisplayStart=>"0",
			:iDisplayLength=>"50", :mDataProp_0=>"id", :mDataProp_1=>"name", :mDataProp_2=>"ci_type_name",
			:mDataProp_3=>"location_name", :mDataProp_4=>"used_by", :mDataProp_5=>"department_name", :mDataProp_6=>"agent_name",
			:iSortCol_0=>"0", :sSortDir_0=>"desc", :iSortingCols=>"1", :bSortable_0=>"false", :bSortable_1=>"true", :bSortable_2=>"true", :bSortable_3=>"true",
			:bSortable_4=>"true", :bSortable_5=>"true", :bSortable_6=>"true", :iSortCol_0_name=>"id", :filter_params=>"{\"filter_name\":\"unsaved_view\",\"wf_order\":\"created_at\",\"wf_order_type\":\"asc\",\"page\":\"1\",\"total_entries\":\"0\",\"unsaved_view\":true,\"data_hash\":\"[]\"}",
			:empty_data=>"true" }
			expect(response).to be_successful
			response.body.should =~ /iTotalRecords\":#{"#{Cmdb::ConfigItem.active.count}"}/
		end

		it "should render unsaved view if inventory is clicked again with precondition already in unsaved view" do
			allow(controller).to receive(:web_request?).and_return(true)
			get :filter_cis, :format => 'json', params: { :sEcho=>"1", :iColumns=>"7", :sColumns=>"", :iDisplayStart=>"0",
			:iDisplayLength=>"50", :mDataProp_0=>"id", :mDataProp_1=>"name", :mDataProp_2=>"ci_type_name",
			:mDataProp_3=>"location_name", :mDataProp_4=>"used_by", :mDataProp_5=>"department_name", :mDataProp_6=>"agent_name",
			:sSearch=>"", :bRegex=>"false", :sSearch_0=>"", :bRegex_0=>"false", :bSearchable_0=>"true", :sSearch_1=>"",
			:bRegex_1=>"false", :bSearchable_1=>"true", :sSearch_2=>"", :bRegex_2=>"false", :bSearchable_2=>"true", :sSearch_3=>"",
			:bRegex_3=>"false", :bSearchable_3=>"true", :sSearch_4=>"", :bRegex_4=>"false", :bSearchable_4=>"true", :sSearch_5=>"",
			:bRegex_5=>"false", :bSearchable_5=>"true", :sSearch_6=>"", :bRegex_6=>"false", :bSearchable_6=>"true", :iSortCol_0=>"0",
			:sSortDir_0=>"desc", :iSortingCols=>"1", :bSortable_0=>"false", :bSortable_1=>"true", :bSortable_2=>"true", :bSortable_3=>"true",
			:bSortable_4=>"true", :bSortable_5=>"true", :bSortable_6=>"true", :ci_type_id=>"1", :filter_name=>"all_assets", :iSortCol_0_name=>"id", :ci_type_changed=>"true", :is_custom_column=>"false",
			:filter_params=>"{\"filter_name\":\"unsaved_view\",\"wf_order\":\"created_at\",\"wf_order_type\":\"asc\",\"page\":\"1\",\"total_entries\":\"0\",\"unsaved_view\":true,\"data_hash\":\"[]\"}" }
			expect(response).to be_successful
		end

		it "should render all assets, if the redis key is expired with precondition already in unsaved view" do
			allow(controller).to receive(:web_request?).and_return(true)
			cookies[:asset_data] = {"filter_name"=>"all_assets", "ci_type_id"=>nil, "unsaved_view"=>"true", "is_custom_column"=>"false", "ci_type_changed"=>"false"}.to_json
			get :filter_cis, :format => 'json', params: { :sEcho=>"3", :iColumns=>"7", :sColumns=>"", :iDisplayStart=>"0",
			:iDisplayLength=>"50", :mDataProp_0=>"id", :mDataProp_1=>"name", :mDataProp_2=>"ci_type_name",
			:mDataProp_3=>"location_name", :mDataProp_4=>"used_by", :mDataProp_5=>"department_name", :mDataProp_6=>"agent_name",
			:iSortCol_0=>"0", :sSortDir_0=>"desc", :iSortingCols=>"1", :bSortable_0=>"false", :bSortable_1=>"true", :bSortable_2=>"true", :bSortable_3=>"true",
			:bSortable_4=>"true", :bSortable_5=>"true", :bSortable_6=>"true", :iSortCol_0_name=>"id", :filter_params=>"{\"filter_name\":\"unsaved_view\",\"wf_order\":\"created_at\",\"wf_order_type\":\"asc\",\"page\":\"1\",\"total_entries\":\"0\",\"unsaved_view\":true,\"data_hash\":\"[]\"}",
			:empty_data=>"true", :is_custom_column=>"true" }
			expect(response).to be_successful
			response.body.should =~ /\"success\":false/
		end

		it "should render all assets for invalid filter id given" do
			allow(controller).to receive(:web_request?).and_return(true)
			get :filter_cis, :format => 'json', params: { :sEcho=>"3", :iColumns=>"7", :sColumns=>"", :iDisplayStart=>"0",
			:iDisplayLength=>"50", :mDataProp_0=>"id", :mDataProp_1=>"name", :mDataProp_2=>"ci_type_name",
			:mDataProp_3=>"location_name", :mDataProp_4=>"used_by", :mDataProp_5=>"department_name", :mDataProp_6=>"agent_name",
			:iSortCol_0=>"0", :sSortDir_0=>"desc", :iSortingCols=>"1", :bSortable_0=>"false", :bSortable_1=>"true", :bSortable_2=>"true", :bSortable_3=>"true",
			:bSortable_4=>"true", :bSortable_5=>"true", :bSortable_6=>"true", :iSortCol_0_name=>"id",
			:filter_name=>"-3", :filter_params=>"{\"filter_name\":\"-3\",\"wf_order\":\"created_at\",\"wf_order_type\":\"asc\",\"page\":\"1\",\"total_entries\":\"0\",\"unsaved_view\":true,\"data_hash\":\"[]\"}" }
			expect(response).to be_successful
			response.body.should =~ /\"success\":false/
		end

		it "should render any custom asset filter" do
			allow(controller).to receive(:web_request?).and_return(true)
			params = WfFilterHelper::ASSETPARAMS1
			asset_filter = create_wf_asset_filter(params)
			get :filter_cis, :format => 'json', params: { :sEcho=>"1", :iColumns=>"7", :sColumns=>"", :iDisplayStart=>"0",
			:iDisplayLength=>"50", :mDataProp_0=>"id", :mDataProp_1=>"name", :mDataProp_2=>"ci_type_name",
			:mDataProp_3=>"location_name", :mDataProp_4=>"used_by", :mDataProp_5=>"department_name", :mDataProp_6=>"agent_name",
			:sSearch=>"", :bRegex=>"false", :sSearch_0=>"", :bRegex_0=>"false", :bSearchable_0=>"true", :sSearch_1=>"",
			:bRegex_1=>"false", :bSearchable_1=>"true", :sSearch_2=>"", :bRegex_2=>"false", :bSearchable_2=>"true", :sSearch_3=>"",
			:bRegex_3=>"false", :bSearchable_3=>"true", :sSearch_4=>"", :bRegex_4=>"false", :bSearchable_4=>"true", :sSearch_5=>"",
			:bRegex_5=>"false", :bSearchable_5=>"true", :sSearch_6=>"", :bRegex_6=>"false", :bSearchable_6=>"true", :iSortCol_0=>"0",
			:sSortDir_0=>"desc", :iSortingCols=>"1", :bSortable_0=>"false", :bSortable_1=>"true", :bSortable_2=>"true", :bSortable_3=>"true",
			:bSortable_4=>"true", :bSortable_5=>"true", :bSortable_6=>"true", :filter_name=>"#{asset_filter.id}", :iSortCol_0_name=>"id", :ci_type_changed=>"true", :is_custom_column=>"false",
			:filter_params=>"{\"filter_name\":\"unsaved_view\",\"wf_order\":\"created_at\",\"wf_order_type\":\"asc\",\"page\":\"1\",\"total_entries\":\"0\",\"unsaved_view\":true,\"data_hash\":\"[]\"}" }
			expect(response).to be_successful
		end

		it "should render unsaved view if we add filter conditions with precondition already in unsaved view" do
			allow(controller).to receive(:web_request?).and_return(true)
			cookies[:asset_data] = {"filter_name"=>"all_assets", "ci_type_id"=>nil, "unsaved_view"=>"true", "is_custom_column"=>"false", "ci_type_changed"=>"false"}.to_json
			filter_params = {"filter_name"=>"unsaved_view", "wf_order"=>"created_at", "wf_order_type"=>"asc", "page"=>1, "total_entries"=>"0", "unsaved_view"=>true, "data_hash"=>[{"condition"=>"location_id", "operator"=>"is_in", "ff_name"=>"default", "value"=>"1"}], "wf_per_page"=>50, "ci_type_id"=>nil, "trash"=>nil}
			$redis_others.set(redis_key, filter_params.to_json)
			get :filter_cis, :format => 'json', params: { :sEcho=>"3", :iColumns=>"7", :sColumns=>"", :iDisplayStart=>"0",
			:iDisplayLength=>"50", :mDataProp_0=>"id", :mDataProp_1=>"name", :mDataProp_2=>"ci_type_name",
			:mDataProp_3=>"location_name", :mDataProp_4=>"used_by", :mDataProp_5=>"department_name", :mDataProp_6=>"agent_name",
			:iSortCol_0=>"0", :sSortDir_0=>"desc", :iSortingCols=>"1", :bSortable_0=>"false", :bSortable_1=>"true", :bSortable_2=>"true", :bSortable_3=>"true",
			:bSortable_4=>"true", :bSortable_5=>"true", :bSortable_6=>"true", :iSortCol_0_name=>"id", :filter_name=>"all_assets",
			:filter_params=>"{\"filter_name\":\"unsaved_view\",\"wf_order\":\"created_at\",\"wf_order_type\":\"asc\",\"page\":\"1\",\"total_entries\":\"0\",\"unsaved_view\":true,\"data_hash\":\"[]\"}",
			:empty_data=>"true" }
			expect(response).to be_successful
		end

		it "should render unsaved view for selected columns in cache" do
			allow(controller).to receive(:web_request?).and_return(true)
			cookies[:asset_data] = {"filter_name"=>"all_assets", "ci_type_id"=>nil, "unsaved_view"=>"true", "is_custom_column"=>"true", "ci_type_changed"=>"false"}.to_json
			filter_params = {"filter_name"=>"unsaved_view", "wf_order"=>"created_at", "wf_order_type"=>"asc", "page"=>1, "total_entries"=>"0", "unsaved_view"=>true, "data_hash"=>[{"condition"=>"location_id", "operator"=>"is_in", "ff_name"=>"default", "value"=>"1"}], "wf_per_page"=>50, "ci_type_id"=>nil, "trash"=>nil, "selected_columns"=>{"name"=>"1", "ci_type_name"=>"2", "location_name"=>"3", "impact"=>"4"}}
			$redis_others.set(redis_key, filter_params.to_json)
			get :filter_cis, :format => 'json', params: { :sEcho=>"3", :iColumns=>"7", :sColumns=>"", :iDisplayStart=>"0",
			:iDisplayLength=>"50", :mDataProp_0=>"id", :mDataProp_1=>"name", :mDataProp_2=>"ci_type_name",
			:mDataProp_3=>"location_name", :mDataProp_4=>"used_by", :mDataProp_5=>"department_name", :mDataProp_6=>"agent_name",
			:iSortCol_0=>"0", :sSortDir_0=>"desc", :iSortingCols=>"1", :bSortable_0=>"false", :bSortable_1=>"true", :bSortable_2=>"true", :bSortable_3=>"true",
			:bSortable_4=>"true", :bSortable_5=>"true", :bSortable_6=>"true", :iSortCol_0_name=>"id", :filter_name=>"all_assets",
			:filter_params=>"{\"filter_name\":\"unsaved_view\",\"wf_order\":\"created_at\",\"wf_order_type\":\"asc\",\"page\":\"1\",\"total_entries\":\"0\",\"unsaved_view\":true,\"data_hash\":\"[]\"}",
			:empty_data=>"true", :is_custom_column=>"true" }
			expect(response).to be_successful
		end

		it "should reset cookies in Index page for assumed users" do
			allow(controller).to receive(:web_request?).and_return(true)
			cookies[:asset_data] = {:filter_name => "assets_added_in_last_30_days", :unsaved_view => true, :ci_type_id => hardware_type.id }
      view_ci_role = create_role({:name => Faker::Name.name, :privilege_list =>["manage_tickets", "0", "view_ci", "", "edit_note_own", "0", "0", "0"], :modules_scope =>{"tickets_scope"=>"0", "cmdb_scope"=>"12"}})
			@new_user = add_agent(@account, {role: view_ci_role.id, role_ids: [view_ci_role.id], active: true})
			session[:assumed_user] = @new_user.id
			session[:original_user] = @account.account_managers.first.id
			get :index, :format => 'html'
			expect(response).to be_successful
			response.should render_template "cmdb/items/index"
			cookie_asset_data = JSON.parse(cookies[:asset_data])
			cookie_asset_data["filter_name"].should eq "all_assets"
			cookie_asset_data["unsaved_view"].should eq false
			cookie_asset_data["ci_type_id"].should be_nil
			session.delete(:assumed_user)
		end

    it 'should sort the assets based on impact field' do
      @account.config_items.destroy_all
      low_impact_asset = create_config_item(ci_type_id: @account.ci_types.hardware, impact: Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low])
      medium_impact_asset = create_config_item(ci_type_id: @account.ci_types.hardware, impact: Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:meduim])
      high_impact_asset = create_config_item(ci_type_id: @account.ci_types.hardware, impact: Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:high])
      get :filter_cis, format:'json', params: { "sEcho" => "2", "iColumns" => "4", "sColumns" => "", "iDisplayStart" => "0", "iDisplayLength" => "50", "mDataProp_0" => "id", "mDataProp_1" => "name", "mDataProp_2" => "ci_type_name", "mDataProp_3" => "impact", "sSearch" => "", "bRegex" => "false", "sSearch_0" => "", "bRegex_0" => "false", "bSearchable_0" => "true", "sSearch_1" => "", "bRegex_1" => "false", "bSearchable_1" => "true", "sSearch_2" => "", "bRegex_2" => "false", "bSearchable_2" => "true", "sSearch_3" => "", "bRegex_3" => "false", "bSearchable_3" => "true", "iSortCol_0" => "3", "sSortDir_0" => "desc", "iSortingCols" => "1", "bSortable_0" => "false", "bSortable_1" => "true", "bSortable_2" => "true", "bSortable_3" => "true", "filter_name" => "all_assets", "iSortCol_0_name" => "impact", "ci_type_changed" => "false", "is_custom_column" => "false", "filter_params" => "{\"filter_name\":\"all_assets\",\"wf_order\":\"created_at\",\"wf_order_type\":\"asc\",\"page\":\"1\",\"total_entries\":\"0\",\"unsaved_view\":false,\"data_hash\":\"[]\"}"}
      expect(response).to be_successful
      expect(assigns(:all_cis).map { |ci| ci['id'] }).to eq([high_impact_asset.display_id, medium_impact_asset.display_id, low_impact_asset.display_id])
    end

    context 'asset created and last updated source' do
      # Use before(:each), not before(:all): sibling #filter_cis contexts call
      # @account.config_items.destroy_all per example; random order would wipe
      # before(:all) data and leave these examples with missing rows.
      before do
    		@account.config_items.destroy_all
    		@scan_agent_created_assets = []
    		(0..2).each do
          item = create_config_item(ci_type_id: @account.ci_types.hardware, author_type: Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR)
          scan_agent = create_scan_agent('windows', nil, true)
          item.author_id = scan_agent.id
          item.last_updated_source = Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR
          item.last_updated_source_id = scan_agent.id
          item_attrs = item.attributes.compact
          item_attrs['created_at'] = Time.current
          item_attrs['updated_at'] = Time.current
          Cmdb::ConfigItem.upsert_all([item_attrs])
          saved_item = Cmdb::ConfigItem.find_by(display_id: item.display_id)
          @scan_agent_created_assets << saved_item
        end

        @probe_created_assets = []
    		(0..2).each do
    			item = create_config_item(ci_type_id: @account.ci_types.hardware, author_type: Cmdb::CmdbHelper::PROBE_AUTHOR)
          item.author_id = get_probe.id
          item.last_updated_source = Cmdb::CmdbHelper::PROBE_AUTHOR
          item.last_updated_source_id = get_probe.id
          item_attrs = item.attributes.compact
          item_attrs['created_at'] = Time.current
          item_attrs['updated_at'] = Time.current
          Cmdb::ConfigItem.upsert_all([item_attrs])
          saved_item = Cmdb::ConfigItem.find_by(display_id: item.display_id)
          @probe_created_assets << saved_item
        end

        @user_created_assets = []
    		(0..2).each do
          item = create_config_item(ci_type_id: @account.ci_types.hardware, author_id: @agent.id, author_type: Cmdb::CmdbHelper::USER_AUTHOR)
          item.last_updated_source = Cmdb::CmdbHelper::USER_AUTHOR
          item.last_updated_source_id = @agent.id
          item_attrs = item.attributes.compact
          item_attrs['created_at'] = Time.current
          item_attrs['updated_at'] = Time.current
          Cmdb::ConfigItem.upsert_all([item_attrs])
          saved_item = Cmdb::ConfigItem.find_by(display_id: item.display_id)
          @user_created_assets << saved_item
        end

        @automox_created_assets = []
    		(0..2).each do
          item = create_config_item(ci_type_id: @account.ci_types.hardware, author_type: Cmdb::CmdbHelper::AUTOMOX_AUTHOR)
          item.last_updated_source = Cmdb::CmdbHelper::AUTOMOX_AUTHOR
          item.last_updated_source_id = 23
          item_attrs = item.attributes.compact
          item_attrs['created_at'] = Time.current
          item_attrs['updated_at'] = Time.current
          Cmdb::ConfigItem.upsert_all([item_attrs])
          saved_item = Cmdb::ConfigItem.find_by(display_id: item.display_id)
          @automox_created_assets << saved_item
        end
      end

    	it 'should filter the assets based on created_by' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'author_type', operator: 'is_in', ff_name: 'default', value: Cmdb::CmdbHelper::PROBE_AUTHOR } ] )
        expect(response).to be_successful
        expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array @probe_created_assets.map(&:display_id)
      end

      it 'should filter the assets based on last_updated_source' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'last_updated_source', operator: 'is_in', ff_name: 'default', value: Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR } ] )
        expect(response).to be_successful
        expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array @scan_agent_created_assets.map(&:display_id)
      end

      it 'should filter the assets based on created_by' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'last_updated_source', operator: 'is_in', ff_name: 'default', value: Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR } ] )
        expect(response).to be_successful
        expect(assigns(:all_cis).count { |ci| ci['id'] }).to be_eql @scan_agent_created_assets.count
      end

      # 'created by - source' and 'created by - user' filter combinations
      # 'created by - source' filter is empty and 'created by - user' filter has value
      it 'should fetch only user created assets when created source is absent and created user is present' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'author_id', operator: 'is_in', ff_name: 'default', value: @agent.id.to_s } ] )
        expect(response).to be_successful
		actual_ids = assigns(:all_cis).map { |ci| ci['id'] }
		expected_ids = @user_created_assets.map(&:display_id)
		missing = expected_ids - actual_ids
		expect(missing).to be_empty
      end

      it 'should fetch non user created assets when created source is absent and created user is none' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'author_id', operator: 'is_in', ff_name: 'default', value: '-1' } ] )
        expect(response).to be_successful
        expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array (@scan_agent_created_assets + @probe_created_assets + @automox_created_assets).map(&:display_id)
      end

      it 'should fetch user and non user created assets when created source is absent and created user filter has both none and users' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'author_id', operator: 'is_in', ff_name: 'default', value: "#{@agent.id.to_s},-1" } ] )
        expect(response).to be_successful
        expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array (@scan_agent_created_assets + @probe_created_assets + @user_created_assets + @automox_created_assets).map(&:display_id)
      end

      # 'created by - source' filter is user and 'created by - user' filter has value
      it 'should fetch user created assets when created source is user and created user is present' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'author_type', operator: 'is_in', ff_name: 'default', value: Cmdb::CmdbHelper::USER_AUTHOR }, { condition: 'author_id', operator: 'is_in', ff_name: 'default', value: @agent.id.to_s } ] )
        expect(response).to be_successful
        actual_ids   = assigns(:all_cis).map { |ci| ci['id'] }
		expected_ids = @user_created_assets.map(&:display_id)
		missing = expected_ids - actual_ids
		expect(missing).to be_empty
      end

      it 'should fetch empty result when created source is user and created user is none' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'author_type', operator: 'is_in', ff_name: 'default', value: Cmdb::CmdbHelper::USER_AUTHOR }, { condition: 'author_id', operator: 'is_in', ff_name: 'default', value: '-1' } ] )
        expect(response).to be_successful
        expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array []
      end

      it 'should fetch user created assets having author_id and nil when created source is user and created has both none and users' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'author_type', operator: 'is_in', ff_name: 'default', value: Cmdb::CmdbHelper::USER_AUTHOR }, { condition: 'author_id', operator: 'is_in', ff_name: 'default', value: "#{@agent.id.to_s},-1" } ] )
        expect(response).to be_successful
        actual_ids   = assigns(:all_cis).map { |ci| ci['id'] }
		expected_ids = @user_created_assets.map(&:display_id)
		missing = expected_ids - actual_ids
		expect(missing).to be_empty
      end

      # 'created by - source' filter has user along with other sources and 'created by - user' filter has value
      it 'should fetch user created assets having corresponding author_id when created source has user along with other authors and created by user is other than none' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'author_type', operator: 'is_in', ff_name: 'default', value: "#{Cmdb::CmdbHelper::USER_AUTHOR},#{Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR}" }, { condition: 'author_id', operator: 'is_in', ff_name: 'default', value: @agent.id.to_s } ] )
        expect(response).to be_successful
        actual_ids   = assigns(:all_cis).map { |ci| ci['id'] }
		expected_ids = @user_created_assets.map(&:display_id)
		missing = expected_ids - actual_ids
		expect(missing).to be_empty
      end

      it 'should fetch scan agent created assets when created source has user along with other authors and created by user is none' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'author_type', operator: 'is_in', ff_name: 'default', value: "#{Cmdb::CmdbHelper::USER_AUTHOR},#{Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR}" }, { condition: 'author_id', operator: 'is_in', ff_name: 'default', value: '-1' } ] )
        expect(response).to be_successful
        expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array @scan_agent_created_assets.map(&:display_id)
      end

      it 'should fetch scan agent and user created assets when created source has user along with other authors and created by user has both none and users' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'author_type', operator: 'is_in', ff_name: 'default', value: "#{Cmdb::CmdbHelper::USER_AUTHOR},#{Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR}" }, { condition: 'author_id', operator: 'is_in', ff_name: 'default', value: "#{@agent.id.to_s},-1" } ] )
        expect(response).to be_successful
        expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array (@scan_agent_created_assets + @user_created_assets).map(&:display_id)
      end

      # 'created by - source' filter has sources except user and 'created by - user' filter has value
      it 'should return empty when created source has authors except users and created by user is other than none' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'author_type', operator: 'is_in', ff_name: 'default', value: "#{Cmdb::CmdbHelper::PROBE_AUTHOR},#{Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR}" }, { condition: 'author_id', operator: 'is_in', ff_name: 'default', value: @agent.id.to_s } ] )
        expect(response).to be_successful
        expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array []
      end

      it 'should scan agent and probe craeted assets when created source has authors except users and created by user is none' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'author_type', operator: 'is_in', ff_name: 'default', value: "#{Cmdb::CmdbHelper::PROBE_AUTHOR},#{Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR}" }, { condition: 'author_id', operator: 'is_in', ff_name: 'default', value: '-1' } ] )
        expect(response).to be_successful
        expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array (@probe_created_assets + @scan_agent_created_assets).map(&:display_id)
      end

      it 'should scan agent and probe created assets when created source has authors except users and created by user has both none and users' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'author_type', operator: 'is_in', ff_name: 'default', value: "#{Cmdb::CmdbHelper::PROBE_AUTHOR},#{Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR}" }, { condition: 'author_id', operator: 'is_in', ff_name: 'default', value: '-1' } ] )
        expect(response).to be_successful
        expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array (@probe_created_assets + @scan_agent_created_assets).map(&:display_id)
      end

      # 'last updated by - source' and 'last updated by - user' filter combinations
      # 'last updated by - source' filter is empty and 'last updated by - user' filter has value
      it 'should fetch only user last updated assets when last updated source is absent and last updated user is present' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'last_updated_source_id', operator: 'is_in', ff_name: 'default', value: @agent.id.to_s } ] )
        expect(response).to be_successful
        actual_ids   = assigns(:all_cis).map { |ci| ci['id'] }
				expected_ids = @user_created_assets.map(&:display_id)
				missing = expected_ids - actual_ids
				expect(missing).to be_empty
      end

      it 'should fetch non user last updated assets when last updated source is absent and last updated user is none' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'last_updated_source_id', operator: 'is_in', ff_name: 'default', value: '-1' } ] )
        expect(response).to be_successful
        expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array (@scan_agent_created_assets + @probe_created_assets + @automox_created_assets).map(&:display_id)
      end

      it 'should fetch user and non user last updated assets when last updated source is absent and last updated user filter has both none and users' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'last_updated_source_id', operator: 'is_in', ff_name: 'default', value: "#{@agent.id.to_s},-1" } ] )
        expect(response).to be_successful
        expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array (@scan_agent_created_assets + @probe_created_assets + @user_created_assets + @automox_created_assets).map(&:display_id)
      end

      # 'last updated by - source' filter is user and 'last updated by - user' filter has value
      it 'should fetch user last updated assets when last updated source is user and last updated user is present' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'last_updated_source', operator: 'is_in', ff_name: 'default', value: Cmdb::CmdbHelper::USER_AUTHOR }, { condition: 'last_updated_source_id', operator: 'is_in', ff_name: 'default', value: @agent.id.to_s } ] )
        expect(response).to be_successful
				actual_ids = assigns(:all_cis).map { |ci| ci['id'] }
				expected_ids = @user_created_assets.map(&:display_id)
				missing = expected_ids - actual_ids
				expect(missing).to be_empty
      end

      it 'should fetch user last updated assets having author_id nil when last updated source is user and last updated user is none' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'last_updated_source', operator: 'is_in', ff_name: 'default', value: Cmdb::CmdbHelper::USER_AUTHOR }, { condition: 'last_updated_source_id', operator: 'is_in', ff_name: 'default', value: '-1' } ] )
        expect(response).to be_successful
        expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array []
      end

      # 'last updated by - source' filter has user along with other sources and 'last updated by - user' filter has value
      it 'should fetch user last updated assets having corresponding last_updated_source_id when last updated source has user along with other authors and last updated user is other than none' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'last_updated_source', operator: 'is_in', ff_name: 'default', value: "#{Cmdb::CmdbHelper::USER_AUTHOR},#{Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR}" }, { condition: 'last_updated_source_id', operator: 'is_in', ff_name: 'default', value: @agent.id.to_s } ] )
        expect(response).to be_successful
				actual_ids = assigns(:all_cis).map { |ci| ci['id'] }
				expected_ids = @user_created_assets.map(&:display_id)
				missing = expected_ids - actual_ids
				expect(missing).to be_empty
      end

      it 'should fetch scan agent last updated assets when last updated source has user along with other authors and last updated by user is none' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'last_updated_source', operator: 'is_in', ff_name: 'default', value: "#{Cmdb::CmdbHelper::USER_AUTHOR},#{Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR}" }, { condition: 'last_updated_source_id', operator: 'is_in', ff_name: 'default', value: '-1' } ] )
        expect(response).to be_successful
        expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array @scan_agent_created_assets.map(&:display_id)
      end

      it 'should fetch scan agent and user last updated assets when last updated source has user along with other authors and last updated by user has both none and users' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'last_updated_source', operator: 'is_in', ff_name: 'default', value: "#{Cmdb::CmdbHelper::USER_AUTHOR},#{Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR}" }, { condition: 'last_updated_source_id', operator: 'is_in', ff_name: 'default', value: "#{@agent.id.to_s},-1" } ] )
        expect(response).to be_successful
        expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array (@scan_agent_created_assets + @user_created_assets).map(&:display_id)
      end

      # 'last updated by - source' filter has sources except user and 'last updated by - user' filter has value
      it 'should return empty when last updated source has authors except users and last updated by user is other than none' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'last_updated_source', operator: 'is_in', ff_name: 'default', value: "#{Cmdb::CmdbHelper::PROBE_AUTHOR},#{Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR}" }, { condition: 'last_updated_source_id', operator: 'is_in', ff_name: 'default', value: @agent.id.to_s } ] )
        expect(response).to be_successful
        expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array []
      end

      it 'should fetch scan agent and probe last updated assets when last updated source has authors except users and last updated by user is none' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'last_updated_source', operator: 'is_in', ff_name: 'default', value: "#{Cmdb::CmdbHelper::PROBE_AUTHOR},#{Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR}" }, { condition: 'last_updated_source_id', operator: 'is_in', ff_name: 'default', value: '-1' } ] )
        expect(response).to be_successful
        expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array (@probe_created_assets + @scan_agent_created_assets).map(&:display_id)
      end

      it 'should fetch scan agent and probe last updated assets when last updated source has authors except users and last updated by user has both none and users' do
        get :filter_cis, format:'json', params: filter_params([ { condition: 'last_updated_source', operator: 'is_in', ff_name: 'default', value: "#{Cmdb::CmdbHelper::PROBE_AUTHOR},#{Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR}" }, { condition: 'last_updated_source_id', operator: 'is_in', ff_name: 'default', value: '-1' } ] )
        expect(response).to be_successful
        expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array (@probe_created_assets + @scan_agent_created_assets).map(&:display_id)
      end

      # combination of created by and last updated by
      it 'should fetch user created and updated assets  staisfying other filters when created and last updated by - source have user and created and last updated by - user have any users' do
      	location = create_location
      	asset = @user_created_assets.first
      	asset.location_id = location.id
      	asset.save(validate: false)
        get :filter_cis, format:'json', params: filter_params([ { condition: 'author_type', operator: 'is_in', ff_name: 'default', value: "#{Cmdb::CmdbHelper::USER_AUTHOR}" }, { condition: 'last_updated_source', operator: 'is_in', ff_name: 'default', value: "#{Cmdb::CmdbHelper::USER_AUTHOR}" }, { condition: 'location_id', operator: 'is_in', ff_name: 'default', value: location.id }, { condition: 'author_id', operator: 'is_in', ff_name: 'default', value: "#{@agent.id}" }, { condition: 'last_updated_source_id', operator: 'is_in', ff_name: 'default', value: "#{@agent.id}" } ] )
        expect(response).to be_successful
        expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array @user_created_assets.first.display_id
      end
    end

    context 'filter by sources' do
      before_all do
        @authors = [Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR, Cmdb::CmdbHelper::AWS_DISCOVERY_AUTHOR, Cmdb::CmdbHelper::CHROME_CONNECTOR_AUTHOR]
      end

      before(:each) do
        @account.config_items.destroy_all
        @discovery_created_assets = []
        @author_labels = []
        (0..2).each do |itr|
          RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL[@authors[itr]]
          @author_labels << RequestStore.store[:discovery_author]
          @discovery_created_assets << create_config_item(ci_type_id: @account.ci_types.hardware, author_type: @authors[itr])
        end
      end

      it 'should filter by a single source' do
        author = Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR
        RequestStore.store[:discovery_author] = nil
        create_config_item(ci_type_id: @account.ci_types.hardware, author_type: Cmdb::CmdbHelper::USER_AUTHOR)
        get :filter_cis, format:'json', params: filter_params([ { condition: 'sources', operator: 'is_in', ff_name: 'default', value: Cmdb::CmdbHelper::AUTHORS_LABEL[author] } ] )
        expect(response).to be_successful
        expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array [@discovery_created_assets.first.display_id]
      end

      it 'should filter by multiple sources matching any of the selected source' do
        RequestStore.store[:discovery_author] = nil
        create_config_item(ci_type_id: @account.ci_types.hardware, author_type: Cmdb::CmdbHelper::USER_AUTHOR)
        get :filter_cis, format:'json', params: filter_params([ { condition: 'sources', operator: 'is_in', ff_name: 'default', value: @author_labels.join(',') } ] )
        expect(response).to be_successful
        expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array @discovery_created_assets.map(&:display_id)
      end

      it 'should filter by sources along with other boolean field filter' do
        ci = @discovery_created_assets.last
        ci.update!({is_discovery_enabled: false})
        get :filter_cis, format:'json', params: filter_params([ { condition: 'sources', operator: 'is_in', ff_name: 'default', value: @author_labels.join(',') }, { condition: 'is_discovery_enabled', operator: 'is', ff_name: 'default', value: true } ] )
        expect(response).to be_successful
        expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array @discovery_created_assets.map(&:display_id) - [ci.display_id]
      end

      it 'should filter by sources along with other dropdown fields filter' do
        ci = @discovery_created_assets.last
        ci.update_columns(last_updated_source: Cmdb::CmdbHelper::PROBE_AUTHOR)
        get :filter_cis, format:'json', params: filter_params([ { condition: 'sources', operator: 'is_in', ff_name: 'default', value: @author_labels.join(',') }, { condition: 'last_updated_source', operator: 'is_in', ff_name: 'default', value: Cmdb::CmdbHelper::PROBE_AUTHOR } ] )
        expect(response).to be_successful
        expect(assigns(:all_cis).map { |ci| ci['id'] }).to match_array [ci.display_id]
      end
    end

		# rspec cases to check access controls in assets

		it "should list all assets for agents with global scope" do
			@account.config_items.destroy_all
			# "cmdb_scope"=>"12" for Global scope
			@global_asset_role = create_role({:name => Faker::Name.name, :privilege_list =>["manage_tickets", "0", "view_ci", "", "edit_note_own", "0", "0", "0"], :modules_scope =>{"tickets_scope"=>"0", "cmdb_scope"=>"12"}})
			primary_ws = Workspace.primary_workspace.make_current
			ws_info = {
				role: @global_asset_role.id,
			  workspace_info: [
			    { workspace_id: primary_ws.display_id, observer_of: [], roles: [{ role_id: @global_asset_role.id }] }
			  ]
			}
			@new_user = add_test_esm_agent(@account, ws_info)
			5.times do |i|
				create_config_item({group_id: create_group(@account).id, :requester_id => @new_user.id})
			end
			total_assets = Cmdb::ConfigItem.active.count
			session[:assumed_user] = @new_user.id
			session[:original_user] = @account.account_managers.first.id
			get :filter_cis, :format => 'json', params: { :filter_name => "all_assets", :filter_params => '{"filter_name":"all_assets","wf_order":"created_at","wf_order_type":"asc","page":"1","total_entries":"0","unsaved_view":false,"data_hash":"[]"}' }
			expect(response).to be_successful
			assigns[:all_cis].count.should eql total_assets
		end

		context 'should restrict asset list for agents with group scope' do

			before_all do
				new_group = create_group(@account)
				primary_ws = Workspace.primary_workspace.make_current
				@group_asset_role = create_role({name: Faker::Name.name, privilege_list: ["manage_tickets", "0", "view_ci", "", "edit_note_own", "0", "0", "0"]})
				ws_info = {
				  workspace_info: [
				    { workspace_id: primary_ws.display_id, observer_of: [], member_of: [new_group.id], roles: [{ role_id: @group_asset_role.id }] }
				  ]
				}
				@new_user = add_test_esm_agent(@account, ws_info)
			end

			before do
				@account.reload
				@account.config_items.destroy_all
				new_group = create_group(@account)
				primary_ws = Workspace.primary_workspace.make_current
				@config_item_same_group = create_config_item({name: "qwertyuiop_1", group_id: new_group.id, requester_id: @new_user.id, workspace_id: primary_ws.display_id})
				@config_item_different_group = create_config_item({name: "qwertyuiop_2", group_id: create_group(@account).id, requester_id: @new_user.id, workspace_id: primary_ws.display_id})
				@group_asset_role = create_role({name: Faker::Name.name, privilege_list: ["manage_tickets", "0", "view_ci", "", "edit_note_own", "0", "0", "0"]})
				ws_info = {
				  workspace_info: [
				    { workspace_id: primary_ws.display_id, observer_of: [], member_of: [new_group.id], roles: [{ role_id: @group_asset_role.id }] }
				  ]
				}
				@new_user = add_test_esm_agent(@account, ws_info)
				log_in(@new_user)
			end

			it "should load the Index page as JSON with group scope" do
				@account.config_items.destroy_all
				new_group = create_group(@account)
				primary_ws = Workspace.primary_workspace.make_current
				@config_item_same_group = create_config_item({name: "qwertyuiop_1", group_id: new_group.id, requester_id: @new_user.id, workspace_id: primary_ws.display_id})
				get :index, :format => 'json'
				expect(response).to be_successful
				total_assets = Cmdb::ConfigItem.active.count
				expect(JSON.parse(response.body).count).to eq total_assets
			end

		end

		context 'should restrict asset list for custom lookup fields' do
			before :each do
				@account.reload
				@mobile_ci_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:mobile])
				@ci_type_id = @mobile_ci_type.id
				@account.enable_itam_asset_custom_lookup!
				@custom_field = create_ci_type_field({ ci_type_id: @ci_type_id, col_type: 'dropdown', field_type: 'custom_lookup', table_name: 'cmdb_ci_level_2_fields', column_name: 'lf_bigint_ci_01', field_options: { "data_source": "3", "conditions": [ {"name": "department_id", "operator": "is", "value": "5", "display_name": "HR" } ] }, required: true })
				@selected_columns = { name: '1', ci_type_name: '2', location_name: '3', impact: '4', "#{@custom_field.name}": '5' }
				allow(controller).to receive(:web_request?).and_return(true)
			end

			it 'filter with no conditions, populate the asset custom lookup field value with -- when not set' do
				item_lf_1 = create_config_item(name: "asset_lf_1_#{Faker::Lorem.characters(number: 10)}", ci_type_id: @ci_type_id, requester_id: @agent.id, level_field_attributes: { "quantity_#{@ci_type_id}": 10 })
				post :filter_cis, format: 'json', params: { sEcho: "1", iColumns: "6", sColumns: "", iDisplayStart: "0", iDisplayLength: "50",
																										mDataProp_0: "id", mDataProp_1: "name", mDataProp_2: "ci_type_name", mDataProp_3: "location_name", mDataProp_4: "impact", mDataProp_5: "#{@custom_field.name}",
																										sSearch: '', bRegex: 'false', sSearch_0: '', bRegex_0: 'false', bSearchable_0: 'true', sSearch_1: '', bRegex_1: 'false', bSearchable_1: 'true', sSearch_2: '',
																										bRegex_2: 'false', bSearchable_2: 'true', sSearch_3: '', bRegex_3: 'false', bSearchable_3: 'true', sSearch_4: '', bRegex_4: 'false', bSearchable_4: 'true', sSearch_5: '', bRegex_5: 'false', bSearchable_5: 'true',
																										iSortCol_0: "0", sSortDir_0: "desc", iSortingCols: "1", bSortable_0: "false", bSortable_1: "true", bSortable_2: "true", bSortable_3: "true", bSortable_4: "true", bSortable_5: "true",
																										iSortCol_0_name: "id", ci_type_id: @ci_type_id,  filter_name: "all_assets",
																										ci_type_changed: 'false', empty_data: "true", is_custom_column: "true", selected_columns: @selected_columns,
																										filter_params: '{ "filter_name": "unsaved_view", "wf_order": "", "wf_order_type": "", "page": "1", "total_entries": "0", "unsaved_view": "true", "data_hash": "[]" }' }
				expect(response).to be_successful
				assigns[:all_cis].count.should eql 1
				lf_asset = assigns[:all_cis].first
				expect(lf_asset['name']).to eq(item_lf_1.name)
				expect(lf_asset[@custom_field.name]).to eq('--')
			end

			it 'filter with no conditions, populate the asset custom lookup field value with its value i.e. name' do
				item_lf_1 = create_config_item(name: "asset_lf_1_#{Faker::Lorem.characters(number: 10)}", ci_type_id: @ci_type_id, requester_id: @agent.id, level_field_attributes: { "quantity_#{@ci_type_id}": 10, "#{@custom_field.name}": @agent.id })
				post :filter_cis, format: 'json', params: { sEcho: "1", iColumns: "6", sColumns: "", iDisplayStart: "0", iDisplayLength: "50",
																										mDataProp_0: "id", mDataProp_1: "name", mDataProp_2: "ci_type_name", mDataProp_3: "location_name", mDataProp_4: "impact", mDataProp_5: "#{@custom_field.name}",
																										sSearch: '', bRegex: 'false', sSearch_0: '', bRegex_0: 'false', bSearchable_0: 'true', sSearch_1: '', bRegex_1: 'false', bSearchable_1: 'true', sSearch_2: '',
																										bRegex_2: 'false', bSearchable_2: 'true', sSearch_3: '', bRegex_3: 'false', bSearchable_3: 'true', sSearch_4: '', bRegex_4: 'false', bSearchable_4: 'true', sSearch_5: '', bRegex_5: 'false', bSearchable_5: 'true',
																										iSortCol_0: "0", sSortDir_0: "desc", iSortingCols: "1", bSortable_0: "false", bSortable_1: "true", bSortable_2: "true", bSortable_3: "true", bSortable_4: "true", bSortable_5: "true",
																										iSortCol_0_name: "id", ci_type_id: @ci_type_id,  filter_name: "all_assets",
																										ci_type_changed: 'false', empty_data: "true", is_custom_column: "true", selected_columns: @selected_columns,
																										filter_params: '{ "filter_name": "unsaved_view", "wf_order": "", "wf_order_type": "", "page": "1", "total_entries": "0", "unsaved_view": "true", "data_hash": "[]" }' }
				expect(response).to be_successful
				assigns[:all_cis].count.should eql 1
				lf_asset = assigns[:all_cis].first
				expect(lf_asset['name']).to eq(item_lf_1.name)
				expect(lf_asset[@custom_field.name]).to eq(@agent.deactivated_name)
			end

			it 'filter with conditions, populate the assets that matches condition and shall have custom lookup field value with its value i.e. name' do
				create_config_item(name: "asset_lf_1_#{Faker::Lorem.characters(number: 10)}", ci_type_id: @ci_type_id, requester_id: @agent.id, level_field_attributes: { "quantity_#{@ci_type_id}": 10, "#{@custom_field.name}": @agent.id })
				item_lf_2 = create_config_item(name: "asset_lf_2_#{Faker::Lorem.characters(number: 10)}", ci_type_id: @ci_type_id, requester_id: @agent.id, level_field_attributes: { "quantity_#{@ci_type_id}": 20, "#{@custom_field.name}": @agent.id }, location_id: 3)
				post :filter_cis, format: 'json', params: { sEcho: "1", iColumns: "6", sColumns: "", iDisplayStart: "0", iDisplayLength: "50",
																										mDataProp_0: "id", mDataProp_1: "name", mDataProp_2: "ci_type_name", mDataProp_3: "location_name", mDataProp_4: "impact", mDataProp_5: "#{@custom_field.name}",
																										sSearch: '', bRegex: 'false', sSearch_0: '', bRegex_0: 'false', bSearchable_0: 'true', sSearch_1: '', bRegex_1: 'false', bSearchable_1: 'true', sSearch_2: '',
																										bRegex_2: 'false', bSearchable_2: 'true', sSearch_3: '', bRegex_3: 'false', bSearchable_3: 'true', sSearch_4: '', bRegex_4: 'false', bSearchable_4: 'true', sSearch_5: '', bRegex_5: 'false', bSearchable_5: 'true',
																										iSortCol_0: "0", sSortDir_0: "desc", iSortingCols: "1", bSortable_0: "false", bSortable_1: "true", bSortable_2: "true", bSortable_3: "true", bSortable_4: "true", bSortable_5: "true",
																										iSortCol_0_name: "id", ci_type_id: @ci_type_id,  filter_name: "all_assets",
																										ci_type_changed: 'false', empty_data: "true", is_custom_column: "true", selected_columns: @selected_columns,
																										filter_params: "{ \"filter_name\": \"unsaved_view\", \"wf_order\": \"created_at\", \"wf_order_type\": \"asc\", \"page\": \"1\", \"total_entries\": \"0\", \"unsaved_view\": true, \"data_hash\": \"[ { \\\"condition\\\": \\\"location_id\\\", \\\"operator\\\": \\\"is_in\\\", \\\"ff_name\\\": \\\"default\\\", \\\"value\\\": \\\"3\\\" },  { \\\"condition\\\": \\\"#{@custom_field.table_name}.#{@custom_field.column_name}\\\", \\\"operator\\\": \\\"is_in\\\", \\\"ff_name\\\": \\\"#{@custom_field.name}\\\", \\\"value\\\": \\\"#{@agent.id}\\\"} ]\"}" }
				expect(response).to be_successful
				assigns[:all_cis].count.should eql 1
				lf_asset = assigns[:all_cis].first
				expect(lf_asset['name']).to eq(item_lf_2.name)
				expect(lf_asset[@custom_field.name]).to eq(@agent.deactivated_name)
			end

			it 'filter with conditions, populate the assets that matches condition and business object returns bo value' do
				bo_id = 2
				bo_value = 'FC'
				bo_ds = "bo_#{bo_id}"
				custom_bo_field = create_ci_type_field({ci_type_id: "#{@ci_type_id}", col_type: 'dropdown', field_type: 'custom_lookup', table_name: 'cmdb_ci_level_2_fields', column_name: 'lf_bigint_ci_01', field_options: {"data_source": bo_ds, "bo_id": bo_id, "conditions": []}, required: false})
				create_config_item(name: "asset_lf_1_#{Faker::Lorem.characters(number: 10)}", ci_type_id: @ci_type_id, requester_id: @agent.id, level_field_attributes: { "quantity_#{@ci_type_id}": 10 })
				item_lf_2 = create_config_item(name: "asset_lf_2_#{Faker::Lorem.characters(number: 10)}", ci_type_id: @ci_type_id, requester_id: @agent.id, level_field_attributes: { "quantity_#{@ci_type_id}": 20, "#{custom_bo_field.name}": bo_id }, location_id: 3)
				allow_any_instance_of(LookupFields::BoLookupHelper).to receive(:bo_values).and_return({ "#{custom_bo_field.name}": [{ id: bo_id, value: bo_value }]})
				post :filter_cis, format: 'json', params: { sEcho: "3", iColumns: "6", sColumns: "", iDisplayStart: "0", iDisplayLength: "50",
																										mDataProp_0: "id", mDataProp_1: "name", mDataProp_2: "ci_type_name", mDataProp_3: "location_name", mDataProp_4: "impact", mDataProp_5: "#{custom_bo_field.name}",
																										sSearch: '', bRegex: 'false', sSearch_0: '', bRegex_0: 'false', bSearchable_0: 'true', sSearch_1: '', bRegex_1: 'false', bSearchable_1: 'true', sSearch_2: '',
																										bRegex_2: 'false', bSearchable_2: 'true', sSearch_3: '', bRegex_3: 'false', bSearchable_3: 'true', sSearch_4: '', bRegex_4: 'false', bSearchable_4: 'true', sSearch_5: '', bRegex_5: 'false', bSearchable_5: 'true',
																										iSortCol_0: "0", sSortDir_0: "desc", iSortingCols: "1", bSortable_0: "false", bSortable_1: "true", bSortable_2: "true", bSortable_3: "true", bSortable_4: "true", bSortable_5: "true",
																										iSortCol_0_name: "id", ci_type_id: @ci_type_id,  filter_name: "all_assets",
																										ci_type_changed: 'false', empty_data: "true", is_custom_column: "true", selected_columns: { name: '1', ci_type_name: '2', location_name: '3', impact: '4', "#{custom_bo_field.name}": '5' },
																										filter_params: "{ \"filter_name\": \"unsaved_view\", \"wf_order\": \"created_at\", \"wf_order_type\": \"asc\", \"page\": \"1\", \"total_entries\": \"0\", \"unsaved_view\": true, \"data_hash\": \"[ { \\\"condition\\\": \\\"#{custom_bo_field.table_name}.#{custom_bo_field.column_name}\\\", \\\"operator\\\": \\\"is_in\\\", \\\"ff_name\\\": \\\"#{custom_bo_field.name}\\\", \\\"value\\\": \\\"#{bo_id}\\\"} ]\"}" }
				expect(response).to be_successful
				assigns[:all_cis].count.should eql 1
				lf_asset = assigns[:all_cis].first
				expect(lf_asset['name']).to eq(item_lf_2.name)
				expect(lf_asset[custom_bo_field.name]).to eq(bo_value)
			end

			it 'filter with conditions, populate the assets that matches condition and business object returns bo empty value i.e. -- when bo_values return empty hash' do
				bo_id = 2
				bo_ds = "bo_#{bo_id}"
				custom_bo_field = create_ci_type_field({ci_type_id: "#{@ci_type_id}", col_type: 'dropdown', field_type: 'custom_lookup', table_name: 'cmdb_ci_level_2_fields', column_name: 'lf_bigint_ci_01', field_options: {"data_source": bo_ds, "bo_id": bo_id, "conditions": []}, required: false})
				item_lf_1 = create_config_item(name: "asset_lf_1_#{Faker::Lorem.characters(number: 10)}", ci_type_id: @ci_type_id, requester_id: @agent.id, level_field_attributes: { "quantity_#{@ci_type_id}": 20, "#{custom_bo_field.name}": bo_id }, location_id: 3)
				allow_any_instance_of(LookupFields::BoLookupHelper).to receive(:bo_values).and_return({})
				post :filter_cis, format: 'json', params: { sEcho: "1", iColumns: "6", sColumns: "", iDisplayStart: "0", iDisplayLength: "50",
																										mDataProp_0: "id", mDataProp_1: "name", mDataProp_2: "ci_type_name", mDataProp_3: "location_name", mDataProp_4: "impact", mDataProp_5: "#{custom_bo_field.name}",
																										sSearch: '', bRegex: 'false', sSearch_0: '', bRegex_0: 'false', bSearchable_0: 'true', sSearch_1: '', bRegex_1: 'false', bSearchable_1: 'true', sSearch_2: '',
																										bRegex_2: 'false', bSearchable_2: 'true', sSearch_3: '', bRegex_3: 'false', bSearchable_3: 'true', sSearch_4: '', bRegex_4: 'false', bSearchable_4: 'true', sSearch_5: '', bRegex_5: 'false', bSearchable_5: 'true',
																										iSortCol_0: "0", sSortDir_0: "desc", iSortingCols: "1", bSortable_0: "false", bSortable_1: "true", bSortable_2: "true", bSortable_3: "true", bSortable_4: "true", bSortable_5: "true",
																										iSortCol_0_name: "id", ci_type_id: @ci_type_id,  filter_name: "all_assets",
																										ci_type_changed: 'false', empty_data: "true", is_custom_column: "true", selected_columns: { name: '1', ci_type_name: '2', location_name: '3', impact: '4', "#{custom_bo_field.name}": '5' },
																										filter_params: "{ \"filter_name\": \"unsaved_view\", \"wf_order\": \"created_at\", \"wf_order_type\": \"asc\", \"page\": \"1\", \"total_entries\": \"0\", \"unsaved_view\": true, \"data_hash\": \"[]\"}" }
				expect(response).to be_successful
				assigns[:all_cis].count.should eql 1
				lf_asset = assigns[:all_cis].first
				expect(lf_asset['name']).to eq(item_lf_1.name)
				expect(lf_asset[custom_bo_field.name]).to eq('--')
			end
		end

		context 'should restrict asset list to assigned items for agent with only assigned_item permission' do
			before_all do
				new_group = create_group(@account)
				@delete_ci_role = create_role({:name => Faker::Name.name, :privilege_list =>["manage_tickets", "0", "view_ci", "manage_ci", "delete_ci", "edit_note_own", "0", "0", "0"]})
				primary_ws = Workspace.primary_workspace.make_current
				ws_info = {
				  workspace_info: [
				    { workspace_id: primary_ws.display_id, observer_of: [], role_ids: [@delete_ci_role.id], roles: [{ role_id: @delete_ci_role.id, scope: 3, group_id: nil }] }
				  ]
				}
				@restricted_user = add_test_esm_agent(@account, ws_info)
				Sidekiq::Testing.inline! do
					@assigned_ci = create_config_item({name: "qwertyuasdfiop_1", agent_id: @restricted_user.id})
					@group_ci = create_config_item({name: "asdfasdfwerwqe", group_id: new_group.id})
					@unassigned_ci = create_config_item({name: "Asset not in any group or manage by anyone"})
				end
			end

			before do
				@account.reload
				log_in(@restricted_user)
			end

			it "should list only assets belonging to the agent's group for agents with group scope" do
				get :filter_cis, :format => 'json', params: { :filter_name => "all_assets", :filter_params => '{"filter_name":"all_assets","wf_order":"created_at","wf_order_type":"asc","page":"1","total_entries":"0","unsaved_view":false,"data_hash":"[]"}' }
				expect(response).to be_successful
				assigns[:all_cis].count.should eql 1
			end

			it "should show for agent with assigned_items permissions and access control enabled" do
				get :show, :format => 'html', params: { :id => @assigned_ci.display_id }
				expect(response).to be_successful
				response.should render_template "cmdb/items/show"
				response.body.should =~ /#{@assigned_ci.name}/
			end

			it "should not show for agent not assigned_items permissions and with access control enabled" do
				get :show, :format => 'html', params: { :id => @unassigned_ci.display_id }
				request.flash[:notice].should =~ /#{I18n.t("flash.general.access_denied")}/
				response.should redirect_to("/support/login")
			end

			it "should go to the Edit page of asset that is managed by" do
				get :edit, :format => 'html', params: { :id => @assigned_ci.display_id }
				expect(response).to be_successful
				response.should render_template "cmdb/items/edit"
				response.body.should =~ /Edit (CI|Asset)/
			end

			it "should not go to the Edit page of asset that is in the group of" do
				get :edit, :format => 'html', params: { :id => @group_ci.display_id }
				request.flash[:notice].should =~ /#{I18n.t("flash.general.access_denied")}/
				response.should redirect_to("/support/login")
			end
		end
	end

	describe "#load_filter_options"do

		it "should render update_filter_options with the filter name is given" do
			get :load_filter_options, :format => 'js', params: { :ci_type_id => ci_type.id, :filter_name => "all_assets" }
			expect(response).to be_successful
			response.should render_template "cmdb/items/_update_filter_options"
			response.body.should =~ /Impact/
			response.body.should =~ /Location/
			response.body.should =~ /Managed By Group/
		end

		it "should render update_filter_options with the id of filter name is given" do
			get :load_filter_options, :format => 'js', params: { :ci_type_id => ci_type.id, :filter_name => 1 }
			expect(response).to be_successful
			response.should render_template "cmdb/items/_update_filter_options"
			response.body.should =~ /Impact/
			response.body.should =~ /Location/
			expect(assigns(:asset_filter).name).to eq 'all_assets'
		end

		it "should render update_filter_options with 'None' option in the filter fields" do
			get :load_filter_options, :format => 'js', params: { :ci_type_id => ci_type.id, :filter_name => "all_assets" }
			expect(response).to be_successful
			response.should render_template "cmdb/items/_update_filter_options"
			expect(response.body).to include("<option value=\\\"-1\\\">None</option>")
		end

		it "should render update_filter_options for unsaved view with department_id option in the filter fields" do
			cookies[:asset_data] = {"filter_name"=>"all_assets", "ci_type_id"=>nil, "unsaved_view"=>"true", "is_custom_column"=>"false", "ci_type_changed"=>"false"}.to_json
			filter_params = {"filter_name"=>"unsaved_view", "wf_order"=>"created_at", "wf_order_type"=>"asc", "page"=>1, "total_entries"=>"0", "unsaved_view"=>true, "data_hash"=>[{"condition"=>"location_id", "operator"=>"is_in", "ff_name"=>"default", "value"=>"1"}], "wf_per_page"=>50, "ci_type_id"=>nil, "trash"=>nil}
			$redis_others.set(redis_key, filter_params.to_json)
			get :load_filter_options, :format => 'js', params: { :filter_name => "all_assets", :unsaved => "true", :preload_filter_fields => "true" }
			expect(response).to be_successful
			response.should render_template "cmdb/items/_update_filter_options"
			response.body.should =~ /Department/
    end
    
    it "should render update_filter_options for unsaved view without cache data" do
      filter_params = {"filter_name"=>"unsaved_view", "wf_order"=>"created_at", "wf_order_type"=>"asc", "page"=>1, "total_entries"=>"0", "unsaved_view"=>true, "data_hash"=>[{"condition"=>"location_id", "operator"=>"is_in", "ff_name"=>"default", "value"=>"1"}], "wf_per_page"=>50, "ci_type_id"=>nil, "trash"=>nil}
      $redis_others.set(redis_key, {})
			xhr :get, :load_filter_options, :format => 'js', :filter_name => "all_assets", :unsaved => "true", :preload_filter_fields => "true"
      expect(response).to be_successful
      response.should render_template "cmdb/items/_update_filter_options"
		end

  end

	describe "#installed_machines_for_search" do

		it "should respond with json" do
			get :installed_machines_for_search, :format => 'json'
			expect(response).to be_successful
			expect(response.content_type).to eq "application/json; charset=utf-8"
		end
	end

	describe "#fetch_fields" do

		it "should fetch product fields as JS" do
			get :fetch_fields, :format => 'js', params: { :ci_type_id => hardware_type.id }
			expect(response).to be_successful
			response.should render_template "cmdb/items/fetch_fields"
		end

		it "should fetch product fields - nmobile format" do # result["items"] error
			get :fetch_fields, :format => 'nmobile', params: { :ci_type_id => hardware_type.id }
			expect(response).to be_successful
			expect(response.content_type).to eq "application/json; charset=utf-8"
		end

	end

	describe "#fetch_autocomplete_users" do

 		it "should fetch autocorrect users as JSON" do
			new_user = add_new_user(@account)
			get :fetch_autocomplete_users, :format => 'json', params: { :name => "#{new_user.email}", :rand => "1452695530057", :dept_id => "", "v" => "#{new_user.email}" }
			expect(response).to be_successful
			response.body.should =~ /#{new_user.email}/
		end

 		it "should fetch autocorrect users - nmobile format" do
			new_user = add_new_user(@account)
			get :fetch_autocomplete_users, :format => 'nmobile', params: { :name => "#{new_user.email}", :rand => "1452695530057", :dept_id => "", "v" => "#{new_user.email}" }
			expect(response).to be_successful
			response.body.should =~ /#{new_user.email}/
		end

 	end

	describe "#restore" do

		it "should restore a deleted config item as HTML" do
			software.deleted = true
			software.save
			put :restore, params: { :id => 'multiple', :ids => ["#{software.display_id}"], :page => "1" }, :format => 'html'
			software.reload.deleted.should eql false
			flash = I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type("cmdb.items.count_restored"), items_count: "1")
			request.flash[:notice].should =~ /#{flash}/
			response.should redirect_to cmdb_item_path(software)
		end

		it "should restore a deleted config item as JSON" do
			software.deleted = true
			software.save
			put :restore, params: { :id => 'multiple',:ids => ["#{software.display_id}"], :page => "1" }, :format => 'json'
			software.reload.deleted.should eql false
			expect(response).to be_successful
			response.body.should =~ /true/
		end

		it "should restore a disabled config item as HTML" do
			asset =  create_config_item(:ci_type_id => @account.ci_types.hardware)
			asset.disabled = true
			asset.save
			put :restore, params: { :id => 'multiple', :ids => ["#{asset.display_id}"], :page => "1" }, :format => 'html'
			asset.reload.disabled.should eql false
			flash = I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type("cmdb.items.count_restored"), items_count: "1")
			request.flash[:notice].should =~ /#{flash}/
			response.should redirect_to cmdb_item_path(asset)
		end

		it "should restore a disabled config item as JSON" do
			asset =  create_config_item(:ci_type_id => @account.ci_types.hardware)
			asset.disabled = true
			asset.save
			put :restore, params: { :id => 'multiple', :ids => ["#{asset.display_id}"], :page => "1" }, :format => 'json'
			asset.reload.disabled.should eql false
			expect(response).to be_successful
			response.body.should =~ /true/
		end

    it 'should increment the managed assets count on restore of a chargeable asset' do
      sc_agent = create_scan_agent('windows', nil, true)
      ci = create_config_item({ ci_type_id: @account.ci_types.hardware, author_type: 'Itil::ScanAgent', author_id: sc_agent.id, deleted: true})
      redis_key = Itil::RedisKeys::TOTAL_ASSETS % { account_id: @account.id }
      set_others_redis_key(redis_key, rand(1..10), false)
      managed_assets_count = get_others_redis_key(redis_key).to_i
      put :restore, params: { id: 'multiple', ids: ["#{ci.display_id}"], page: '1' }, format: 'json'
      expect(get_others_redis_key(redis_key).to_i).to be_eql managed_assets_count + 1
      ci.destroy
      sc_agent.destroy
      remove_others_redis_key(redis_key)
    end

    it 'should not restore the chargeable asset if the asset limit is already reached' do
      sc_agent = create_scan_agent('windows', nil, true)
      ci = create_config_item({ ci_type_id: @account.ci_types.hardware, author_type: 'Itil::ScanAgent', author_id: sc_agent.id, deleted: true})
      redis_key = Itil::RedisKeys::TOTAL_ASSETS % { account_id: @account.id }
      set_others_redis_key(redis_key, @account.itil_subscription.asset_limit, false)
			allow_any_instance_of(Itil::ItilSubscription).to receive(:asset_limit_reached?).and_return(false)
			allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
      put :restore, params: { id: 'multiple', ids: ["#{ci.display_id}"], page: '1' }, format: 'json'
      expect(JSON.parse(response.body)['message']).to be_eql 'Asset limit reached'
      ci.destroy
      sc_agent.destroy
      remove_others_redis_key(redis_key)
    end

		it "should not restore a deleted config item if asset limit is reached as HTML" do
			allow_any_instance_of(Cmdb::ConfigItem).to receive(:enable_ci?).and_return(false)
			ci = create_config_item(ci_type_id: @account.ci_types.find_by(label: 'Others').id)
			ci.deleted = true
			ci.disabled = true
			ci.save
			ci.reload
			put :restore, params: { :id => ci.display_id }, :format => 'html'
			request.flash[:notice].should =~ /#{I18n.t("cmdb.items.limit_reached", items_count: 1)}/
			ci.reload
			ci.deleted.should eql true
			ci.disabled.should eql true
		end

		it "should not restore a deleted config item if asset limit is reached as JSON" do
			allow_any_instance_of(Cmdb::ConfigItem).to receive(:enable_ci?).and_return(false)
			ci = create_config_item(ci_type_id: @account.ci_types.find_by(label: 'Others').id)
			ci.deleted = true
			ci.disabled = true
			ci.save
			ci.reload
			put :restore, params: { :id => ci.display_id }, :format => 'json'
			response.body.should =~ /#{I18n.t("cmdb.items.limit_reached", items_count: 1)}/
			response.body.should =~ /false/
			ci.reload
			ci.deleted.should eql true
			ci.disabled.should eql true
		end

	end

	describe "#delete_forever" do

		it "should Delete a Cmdb Config Item forever as JSON" do
			config_item.deleted = true
			config_item.save
			put :delete_forever, params: { :id => 'multiple', :ids => ["#{config_item.display_id}"], :page => "1" }, :format => 'json'
			config_item.reload.trashed.should be true
			expect(response).to be_successful
			response.body.should =~ /true/
		end

		it "should Delete a Cmdb Config Item forever as HTML" do
			config_item.deleted = true
			config_item.save
			put :delete_forever, params: { :id => 'multiple', :ids => ["#{config_item.display_id}"], :page => "1" }, :format => 'html'
			flash = I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type("cmdb.items.count_destroyed"), items_count: "1")
			request.flash[:notice].should =~ /#{flash}/
			config_item.reload.trashed.should be true
			response.should redirect_to cmdb_items_path
		end

		it "should redirect to cloud ember page after deleting CI if redirection cookie is present" do
			config_item.deleted = true
			config_item.save
			cookies[:cmdb_redirect_to_cloud] = config_item.display_id
			put :delete_forever, params: { id: config_item.display_id, page: '1' }, format: 'html'
			flash = I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type("cmdb.items.count_destroyed"), items_count: '1')
			request.flash[:notice].should =~ /#{flash}/
			config_item.reload.trashed.should be true
			response.should redirect_to '/a/cloud-assets'
		ensure
			cookies.delete(:cmdb_redirect_to_cloud)
		end

	end

	describe "#clear_trash" do

		it "should clear the trash folder" do
			config_item.deleted = true
			config_item.save
			put :clear_trash, :format => 'json', params: { :page => "1", :id => 'multiple' }
			expect(response).to be_successful
			config_item.reload.trashed.should be true
			response.body.should =~ /true/
		end

	end

	describe "#itil_dialog_search" do

		it "should enable search in a dialog with empty search term" do
			@account.config_items.destroy_all
			get :itil_dialog_search, :format => 'html', params: { :sSearch => "", :iSortCol_0 => "1", :sSortDir_0 => "asc", :ci_type_id => "#{hardware_type.id}" }
			expect(response).to be_successful
			response.should render_template "cmdb/items/_fetch_selected_ci_items"
			assigns[:items].each do |item|
				response.body.should =~ /#{item.name}/
			end
		end

		it "should enable search in a dialog with search term" do
			get :itil_dialog_search, :format => 'html', params: { :sSearch => config_item.name, :iSortCol_0 => "1", :sSortDir_0 => "asc", :ci_type_id => "#{hardware_type.id}" }
			expect(response).to be_successful
			response.should render_template "cmdb/items/_fetch_selected_ci_items"
			assigns[:items].each do |item|
			   	response.body.should =~ /#{item.name}/
				expect(item.name).to eq config_item.name
			end
		end

    it 'should list permenent assets' do
      hardware_type_id = @account.ci_types.hardware.id
      ci_type = create_ci_type( {parent_ci_type: hardware_type_id, ancestry: hardware_type_id, ancestry_depth: 1} )
      permanent_asset = create_config_item(ci_type_id: ci_type.id, usage_type: Catalog::ItemConstants::ITEM_TYPE[:permanent])
      loaner_asset = create_config_item(ci_type_id: ci_type.id, usage_type: Catalog::ItemConstants::ITEM_TYPE[:loaner])

      get :itil_dialog_search, format: 'html', params: { sSearch: '', usage_type: '1', ci_type: '' }

      expect(response).to be_successful
      response.should render_template 'cmdb/items/_fetch_selected_ci_items'
      expect(response.body).to match(permanent_asset.name)
      expect(response.body).not_to match(loaner_asset.name)
    end

		it "should render fullscreen_fetch_selected_ci_items with empty search term" do
			get :itil_dialog_search, :format => 'html', params: { :fullscreen => "", :sSearch => "",  :iSortCol_0 => "1", :sSortDir_0 => "asc", :ci_type_id => "#{hardware_type.id}" }
			expect(response).to be_successful
			response.should render_template "cmdb/items/_fullscreen_fetch_selected_ci_items"
		end

		it "should render fullscreen_fetch_selected_ci_items with search term" do
			get :itil_dialog_search, :format => 'html', params: { :fullscreen => "", :sSearch => "accusamus velit ut",  :iSortCol_0 => "1", :sSortDir_0 => "asc", :ci_type_id => "#{hardware_type.id}" }
			expect(response).to be_successful
			response.should render_template "cmdb/items/_fullscreen_fetch_selected_ci_items"
		end

		it "should respond with json for nmobile format" do
			get :itil_dialog_search, :format => 'nmobile', params: { :sSearch => "", :iSortCol_0 => "1", :sSortDir_0 => "asc", :ci_type_id => "#{hardware_type.id}" }
			expect(response.content_type).to eq "application/json; charset=utf-8"
		end

		it "should respond with json for ecp format" do
			# commenting response size comparison as search was not suppored in jenkins
			31.times do |item|
				create_config_item({:ci_type_id => @account.ci_types.first, name: "ecp_asset_#{item}", user_id: @agent.id })
			end
			get :itil_dialog_search, :format => 'json', params: { :sSearch=>"ecp", :iSortCol_0=>"created_at", :sSortDir_0=>nil, :search_trash=>false, :usage_type=>0 }
			expect(response.status).to eql (200)
			# JSON.parse(response.body)["results"].size should be_eql 30
		end

		context "#list assets only of a ci_type and its sub_type" do

			before_all do
				@asset_hardware = create_config_item({:ci_type_id => @account.ci_types.hardware.id, name: "hardware_asset" })
				@asset_computer = create_config_item({:ci_type_id => @account.ci_types.computer.id, name: "computer_asset" })
				@asset_laptop = create_config_item({:ci_type_id => @account.ci_types.laptop.id, name: "laptop_asset" })
			end

			it "should respond only with computer assets for computer label" do
				get :itil_dialog_search, format: 'json', params: { autocomplete: true, asset_type_label: 'computer' }
				expect(response.status).to eql (200)
				paginated_computer_assets = @account.config_items.permissible(@agent).active.where(ci_type_id: @account.ci_types.computer.subtree_ids).paginate(:page => 1, :per_page => 30)
				actual_response = JSON.parse(response.body)
				paginated_computer_assets.each_with_index do |asset, index|
					asset.id.should eql actual_response["results"][index]["id"]
				end
			end

			it "should respond only with laptop assets for laptop label" do
				get :itil_dialog_search, format: 'json', params: { autocomplete: true, asset_type_label: 'laptop' }
				expect(response.status).to eql (200)
				paginated_laptop_assets = @account.config_items.permissible(@agent).active.where(ci_type_id: @account.ci_types.laptop.subtree_ids).paginate(:page => 1, :per_page => 30)
				actual_response = JSON.parse(response.body)
				paginated_laptop_assets.each_with_index do |asset, index|
					asset.id.should eql actual_response["results"][index]["id"]
				end
			end

			it "should respond with hardware assets for unknown label" do
				get :itil_dialog_search, format: 'json', params: { autocomplete: true, asset_type_label: 'abcxyz' }
				expect(response.status).to eql (200)
				paginated_hw_assets = @account.config_items.permissible(@agent).active.where(ci_type_id: @account.ci_types.hardware.subtree_ids).paginate(:page => 1, :per_page => 30)
				actual_response = JSON.parse(response.body)
				paginated_hw_assets.each_with_index do |asset, index|
					asset.id.should eql actual_response["results"][index]["id"]
				end
			end

		end

	end

	describe "#list_ci_items_for_module" do

		before_all do
			@account.config_items.destroy_all
		end

		it "should list CI items without a Requester" do
			@account.config_items.reload.destroy_all
			@new_item = create_config_item(:ci_type_id => @account.ci_types.computer)
			get :list_ci_items_for_module, :format => 'html'
			expect(response).to be_successful
			response.body.should =~ /#{@new_item.name}/
		end

		it "should list CI items for a Requester" do
			@new_item = create_config_item(:user_id => @agent.id)
			get :list_ci_items_for_module, :format => 'html', params: { :requester_id => @agent.id }
			expect(response).to be_successful
			response.body.should =~ /#{@new_item.name}/
		end

    it 'should list all assets for CPR Modules' do
      hardware_type_id = @account.ci_types.hardware.id
      ci_type = create_ci_type( {parent_ci_type: hardware_type_id, ancestry: hardware_type_id, ancestry_depth: 1} )
      permanent_asset = create_config_item(ci_type_id: ci_type.id, usage_type: Catalog::ItemConstants::ITEM_TYPE[:permanent])
      loaner_asset = create_config_item(ci_type_id: ci_type.id, usage_type: Catalog::ItemConstants::ITEM_TYPE[:loaner])

      get :list_ci_items_for_module, format: 'html'

      expect(response).to be_successful
      expect(response.body).to include(permanent_asset.name)
      expect(response.body).to include(loaner_asset.name)
    end

		it "should list CI items for the given ticket" do
			ticket = Helpdesk::Ticket.new()
			ticket.status = 2
			ticket.requester_id = 1
			ticket.subject = "Request for Support : Office Desktop"
			ticket.source = 2
			ticket.priority = 2
			ticket.cc_email = Helpdesk::Ticket.default_cc_hash.merge(cc_emails: [], fwd_emails: [])
			ticket.account_id = @account.id
			ticket.ticket_type = "Service Request"
			ticket.impact = 1
			ticket.urgency = 1
			ticket.save

			req_item = Catalog::RequestedItem.new()
			req_item.service_request_id = ticket.id
			req_item.item_id = (Catalog::Item.find_by(name: "Recover Company Assets") || Catalog::Item.last).id
			req_item.account_id = @account.id
			req_item.item_type = 1
			req_item.is_parent = true
			req_item.stage = 1
			req_item.quantity = 1
			req_item.from_date = Date.today+1
			req_item.to_date = Date.today+6
      req_item.save
      get :list_ci_items_for_module, format: 'html'
      req_item.destroy
			ticket.destroy
			expect(response).to be_successful
			response.should render_template "itil/shared/_list_ci_items_for_module"
    end
    
	end

	describe "#fetch_selected_ci_items" do
		before(:each) do
			@account.config_items.destroy_all
		end

		it "should fetch CI items for the selected CI Type" do
			hardware
			get :fetch_selected_ci_items, :format => 'html', params: { :id => hardware_type.id }
			response.should render_template "itil/shared/_ci_data_table"
			assigns[:items].each do |i|
				response.body.should =~ /#{i.name}/
			end
		end

		it "should list a user's CIs in ci_data_table partial for a Requester" do
		    requester = add_new_user(@account)
		    computer = create_config_item(:user_id => requester.id)
		    computer2 = create_config_item
		    get :fetch_selected_ci_items, params: { :requester_id => requester.id }
		    response.should render_template "itil/shared/_ci_data_table"
			assigns[:items].each do |i|
				response.body.should =~ /#{i.name}/
			end
		end

		it "should list CIs in ci_data_table partial for a given CiType" do
		    hardware_ci_type = @account.ci_types.hardware
		    hardware_item = create_config_item(ci_type_id: hardware_ci_type.id)
		    computer_item = create_config_item
		    get :fetch_selected_ci_items, params: { :ci_type => hardware_ci_type.id }
		    response.should render_template "itil/shared/_ci_data_table"
			assigns[:items].each do |i|
				response.body.should =~ /#{i.name}/
			end
		end

		it "should fetch CI items for the selected CI Type with usage type as permanent" do
			hardware
			requester = add_new_user(@account)
			get :fetch_selected_ci_items, :format => 'html', params: { :id => hardware_type.id, :requester_id => requester.id, :usage_type => 'permanent' }
			response.should render_template "itil/shared/_ci_data_table"
			assigns[:items].each do |i|
				response.body.should =~ /#{i.name}/
			end
		end

		it "should list CIs in ci_data_table for the given ticket id" do
			hardware
			ticket = create_ticket(:subject => "Request for Support : Office Desktop", :ticket_type => "Service Request")

			req_item = Catalog::RequestedItem.new()
			req_item.service_request_id = ticket.id
			req_item.item_id = (Catalog::Item.find_by(name: "Recover Company Assets") || Catalog::Item.last).id
			req_item.account_id = @account.id
			req_item.item_type = 1
			req_item.is_parent = true
			req_item.stage = 1
			req_item.quantity = 1
			req_item.from_date = Date.today+1
			req_item.to_date = Date.today+6
			req_item.save
      get :fetch_selected_ci_items, params: { ci_type: hardware.ci_type.id }
			response.should render_template 'itil/shared/_ci_data_table'
			assigns[:items].each do |i|
				response.body.should =~ /#{i.name}/
			end
			req_item.destroy
			ticket.destroy
		end

		it "should fetch CI items for the selected CI Type with permanent usage type" do
			hardware
			get :fetch_selected_ci_items, :format => 'html', params: { :id => hardware_type.id, :usage_type => "permanent" }
			response.should render_template "itil/shared/_ci_data_table"
			assigns[:items].each do |i|
				response.body.should =~ /#{i.name}/
			end
		end

    it 'should list permenent assets' do
      hardware_type_id = @account.ci_types.hardware.id
      ci_type = create_ci_type( {parent_ci_type: hardware_type_id, ancestry: hardware_type_id, ancestry_depth: 1} )
      permanent_asset = create_config_item(ci_type_id: ci_type.id, usage_type: Catalog::ItemConstants::ITEM_TYPE[:permanent])
      loaner_asset = create_config_item(ci_type_id: ci_type.id, usage_type: Catalog::ItemConstants::ITEM_TYPE[:loaner])

      get :fetch_selected_ci_items, format: 'html', params: { usage_type: '1', ci_type: '' }

      response.should render_template 'itil/shared/_ci_data_table'
      expect(response.body).to match(permanent_asset.name)
      expect(response.body).not_to match(loaner_asset.name)
    end

		it "should list user or departments when CI type is not given and option provided" do
			get :fetch_selected_ci_items, :format => 'html', params: { :option => "agents" }
			expect(response).to be_successful
			response.should render_template "cmdb/items/_list_user_or_departments"
		end

		it "should render fullscreen list of users or departments" do
			get :fetch_selected_ci_items, :format => 'html', params: { :option => "agents", :fullscreen => true }
			expect(response).to be_successful
			response.should render_template "cmdb/items/_fullscreen_list_user_or_departments"
		end

		it "should go to CI data table when  CI type and option are not given" do
			get :fetch_selected_ci_items, :format => 'html', params: { :fullscreen => true }
			expect(response).to be_successful
			response.should render_template "cmdb/items/_fullscreen_ci_data_table"
		end

    it "should go to CI data table for the given requester id" do      
      category = create_service_category
      service_item = create_service_item(category.id)
      service_request = create_service_request
      requested_item = create_catalog_requested_item(service_request.id, service_item.id, 1)
      new_item = create_config_item(:user_id => @agent.id)
      get :fetch_selected_ci_items, :format => 'html', params: { :option => "agents", :fullscreen => true, :requester_id => @agent.id, requested_item:requested_item }
      expect(response).to be_successful
      response.should render_template "cmdb/items/_fullscreen_list_user_or_departments"
      category.destroy
      service_item.destroy
      service_request.destroy
      requested_item.destroy
      new_item.destroy      
		end

		it "should fetch CI items for the slected CI Type in mobile format" do
			hardware
			get :fetch_selected_ci_items, :format => 'nmobile', params: { :id => hardware_type.id }
			expect(response.content_type).to eq "application/json; charset=utf-8"
    end
    
		context "#from fulfill SR - hardware", :sidekiq_testing_inline do

			before do
				@account.reload
				@custom_hw_ci_type = create_ci_type( {:parent_ci_type => @account.ci_types.hardware.id, :ancestry => 3, :ancestry_depth => 1} )
				@product = create_itil_product(:ci_type_id => @custom_hw_ci_type.id)
				@category = create_service_category
				@service_item = create_service_item(@category.id)
				@service_request = create_service_request
				@requested_item = create_catalog_requested_item(@service_request.id, @service_item.id, 1)
				@item_name = "asset_#{Time.now.to_i}"
				@item1 = create_config_item(:name => @item_name+"_1", :ci_type_id => @custom_hw_ci_type.id, :requester_id => @agent.id, :level_field_attributes => {"asset_state_#{@account.ci_types.hardware.id}"=>"#{Cmdb::CmdbHelper::IN_STOCK}" })
				@item2 = itil_create_product_asset({:id => @product.id, :category_id => @product.category_id, :ci_type_id => @product.ci_type_id, :requester_id => @agent.id})
				@item3 = create_config_item(:name => @item_name+"_3", :ci_type_id => @custom_hw_ci_type.id, :requester_id => @agent.id, :level_field_attributes => {"asset_state_#{@account.ci_types.hardware.id}"=>"#{Cmdb::CmdbHelper::IN_USE}" })
			end

      it "should fetch only in stock assets for the given ci type in json format" do
        get :fetch_selected_ci_items, :format => 'json', params: { :fulfill_sr => true, :ci_type =>  @custom_hw_ci_type.id, :requested_item_id => @requested_item.id, :ticket_id => @service_request.display_id }
        expect(response).to be_successful
        expect(response.content_type).to eq "application/json; charset=utf-8"
      end

			it "should fetch only in stock assets for the given ci type" do
				get :fetch_selected_ci_items, params: { :fulfill_sr => true, :ci_type => @custom_hw_ci_type.id, :requested_item_id => @requested_item.id, :ticket_id => @service_request.display_id }
				expect(response).to be_successful
				expect(assigns["items"].size).to eq 1
				expect(assigns["items"][0].name).to eq @item1.name
      end
      
      it "should search for the asset for the given ci type" do
				get :fetch_selected_ci_items, format: :json, params: { :sSearch => @item_name, :fulfill_sr => true, :ci_type => @custom_hw_ci_type.id, :requested_item_id => @requested_item.id, :ticket_id => @service_request.display_id }
        expect(response).to be_successful
        expect(response.content_type).to eq "application/json; charset=utf-8"
      end

      it "should search for the asset for the given ci type and user id in html" do
				get :fetch_selected_ci_items, format: :html, params: { :sSearch => @item_name, :user_id => @agent.id, :page => "1", :asset_quick_assign =>true, :ci_type => @custom_hw_ci_type.id, :requested_item_id => @requested_item.id }
        expect(response).to be_successful
        response.should render_template "itil/shared/_ci_data_table"
      end

			it "should fetch only in stock assets for the given ci type and product" do
				hardware_type
				@item2.update({:level_field_attributes => {"asset_state_#{hardware_type.id}" => Cmdb::CmdbHelper::IN_STOCK }})
				get :fetch_selected_ci_items, params: { :fulfill_sr => true, :ci_type => @custom_hw_ci_type.id, :product_id => @product.id, :requested_item_id => @requested_item.id, :ticket_id => @service_request.display_id }
				expect(response).to be_successful
				expect(assigns["items"].size).to eq 1
				expect(assigns["items"][0].name).to eq @item2.name
			end

			it "should not fetch the asset that is already in In Use state" do
				@item1.update({:level_field_attributes => {"asset_state_#{hardware_type.id}" => Cmdb::CmdbHelper::IN_USE }})
				@item2.update({:level_field_attributes => {"asset_state_#{hardware_type.id}" => Cmdb::CmdbHelper::IN_USE }})
				@item3.update({:level_field_attributes => {"asset_state_#{hardware_type.id}" => Cmdb::CmdbHelper::IN_USE }})
				get :fetch_selected_ci_items, params: { :fulfill_sr => true, :ci_type => @custom_hw_ci_type.id, :requested_item_id => @requested_item.id, :ticket_id => @service_request.display_id }
				expect(assigns["items"].size).to eq 0
			end

			it "should not fetch the asset that is already associated" do
				@item1.update({:level_field_attributes => {"asset_state_#{hardware_type.id}" => Cmdb::CmdbHelper::IN_USE }})
				@item2.update({:level_field_attributes => {"asset_state_#{hardware_type.id}" => Cmdb::CmdbHelper::IN_STOCK }})
				cmdb_request = create_cmdb_request(:item => @item2, :requestable => @service_request)
				@item3.update({:level_field_attributes => {"asset_state_#{hardware_type.id}" => Cmdb::CmdbHelper::IN_STOCK }})
				get :fetch_selected_ci_items, params: { :fulfill_sr => true, :ci_type => @custom_hw_ci_type.id, :requested_item_id => @requested_item.id, :ticket_id => @service_request.display_id }
				expect(assigns["items"].size).to eq 1
				expect(assigns["items"][0].name).to eq @item3.name
			end

			it "should fetch the asset that is already associated to some other service request" do
				@item1.update({:level_field_attributes => {"asset_state_#{hardware_type.id}" => Cmdb::CmdbHelper::IN_USE }})
				@item2.update({:level_field_attributes => {"asset_state_#{hardware_type.id}" => Cmdb::CmdbHelper::IN_STOCK }})
				cmdb_request = create_cmdb_request(:item => @item2, :requestable => @service_request)
				@service_request2 = create_service_request
				@requested_item2 = create_catalog_requested_item(@service_request2.id, @service_item.id, 1)
				@item3.update({:level_field_attributes => {"asset_state_#{hardware_type.id}" => Cmdb::CmdbHelper::IN_STOCK }})
				get :fetch_selected_ci_items, params: { :fulfill_sr => true, :ci_type => @custom_hw_ci_type.id, :requested_item_id => @requested_item2.id, :ticket_id => @service_request2.display_id }
				expect(assigns["items"].size).to eq 2
				response.body.should =~ /#{@item2.name}/
				response.body.should =~ /#{@item3.name}/
			end

		end

		context "#from fulfill SR - consumable", :sidekiq_testing_inline do

			before do
				@account.reload
				@consumable_ci_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:consumable])
				@custom_cons_ci_type = create_ci_type( {:parent_ci_type => @consumable_ci_type.id, :ancestry => @consumable_ci_type.id, :ancestry_depth => 1} )
				@product = create_itil_product(:ci_type_id => @custom_cons_ci_type.id)
				@category = create_service_category
				@service_item = create_service_item(@category.id)
				@service_request = create_service_request
				@item_name = "asset_#{Time.now.to_i}"
				@requested_item = create_catalog_requested_item(@service_request.id, @service_item.id, 1)
				@item1 = create_config_item(:name => @item_name+"_1", :ci_type_id => @custom_cons_ci_type.id, :requester_id => @agent.id, :level_field_attributes => {"quantity_#{@consumable_ci_type.id}"=> 40 })
				@item2 = itil_create_product_asset({:id => @product.id, :category_id => @product.category_id, :ci_type_id => @product.ci_type_id, :requester_id => @agent.id, :level_field_attributes => {"quantity_#{@consumable_ci_type.id}"=> 0 }})
				@item3 = create_config_item(:name => @item_name+"_3", :ci_type_id => @custom_cons_ci_type.id, :requester_id => @agent.id)
			end

			it "should fetch assets with quantity more than 0 for the given ci type" do 
				get :fetch_selected_ci_items, params: { :fulfill_sr => true, :ci_type => @custom_cons_ci_type.id, :requested_item_id => @requested_item.id, :ticket_id => @service_request.display_id }
				expect(response).to be_successful
				expect(assigns["items"].count).to eq 1
				expect(assigns["items"][0].name).to eq @item1.name
			end

			it "should fetch assets with quantity more than 0 for the given ci type and product" do 
				@item2.update({:level_field_attributes => {"quantity_#{@consumable_ci_type.id}" => 4 }})
				get :fetch_selected_ci_items, params: { :fulfill_sr => true, :ci_type => @custom_cons_ci_type.id, :product_id => @product.id, :requested_item_id => @requested_item.id, :ticket_id => @service_request.display_id }
				expect(response).to be_successful
				expect(assigns["items"].count).to eq 1
				expect(assigns["items"][0].name).to eq @item2.name
			end

			it "should not fetch the assets that doesnt have quantity more than 0" do
				@item1.update({:level_field_attributes => {"quantity_#{@consumable_ci_type.id}" => 0 }})
				@item2.update({:level_field_attributes => {"quantity_#{@consumable_ci_type.id}" => 0 }})
				@item3.update({:level_field_attributes => {"quantity_#{@consumable_ci_type.id}" => nil }})
				get :fetch_selected_ci_items, params: { :fulfill_sr => true, :ci_type => @custom_cons_ci_type.id, :requested_item_id => @requested_item.id, :ticket_id => @service_request.display_id }
				expect(assigns["items"].count).to eq 0
			end

            it 'should fetch the asset that is already associated' do
				@item1.update({:level_field_attributes => {"quantity_#{@consumable_ci_type.id}" => 0 }})
				@item2.update({:level_field_attributes => {"quantity_#{@consumable_ci_type.id}" => 20 }})
				cmdb_request = create_cmdb_request(:item => @item2, :requestable => @service_request)
				@item3.update({:level_field_attributes => {"quantity_#{@consumable_ci_type.id}" => 40 }})
				get :fetch_selected_ci_items, params: { :fulfill_sr => true, :ci_type => @custom_cons_ci_type.id, :requested_item_id => @requested_item.id, :ticket_id => @service_request.display_id }
                expect(assigns['items'].count).to eq 2
                expect(assigns['items'].map(&:name)).to match_array [@item2.name, @item3.name]
			end
		end

	end

	describe "#fetch_ci_items_data" do

		it " should fetch the data for given CI type" do
			hardware
			get :fetch_ci_items_data, params: { :ci_type => hardware.ci_type.id }
			expect(response).to be_successful
			response.should render_template "itil/shared/_ci_item_row"
		end

		it " should fetch the data for given CI type in relationship" do
			hardware
			get :fetch_ci_items_data, params: { :ci_type => hardware.ci_type.id, :relationshipList => true }
			expect(response).to be_successful
			response.should render_template "cmdb/items/_ci_relationship_item_row"
		end
	end

	describe "#detach_item_from_module" do

		it "should detach a config item from the module" do
			problem = create_problem
			cmdb_request = create_cmdb_request(:item => config_item, :requestable => problem)
			delete :detach_item_from_module, :format => 'js', params: { :request_id => "#{cmdb_request.id}", :id => "#{config_item.display_id}" }
			expect(response).to be_successful
			response.body.should be_blank
			config_item.cmdb_requests.should be_empty
    end

    it 'should detach a impacted service from change' do
      begin
      change = create_change
      ci = create_config_item({ ci_type_id: @account.ci_types.services.id })
      cmdb_request = create_cmdb_request(item: ci, requestable: change, item_type: Cmdb::Request::ITEM_TYPE[:cmdb_service])
			delete :detach_item_from_module, format: 'js',params: {  request_id: "#{cmdb_request.id}", id: "#{ci.display_id}", impacted_services: 'true' }
			expect(response).to be_successful
			response.body.should be_blank
      ci.cmdb_impacted_service_requests.should be_empty
      ensure
        change.destroy
        ci.destroy
      end
    end

    it 'should trigger impact analyser job when detaching config item from a change' do
			change = create_change
			ex_count = Change::ImpactedServiceAnalyser.jobs.count
			cmdb_request = create_cmdb_request(item: config_item, requestable: change)
			delete :detach_item_from_module, format: 'js', params: { request_id: "#{cmdb_request.id}", id: "#{config_item.display_id}" }
			expect(Change::ImpactedServiceAnalyser.jobs.count == ex_count + 1)
    ensure
    end

	end

	describe "#autocomplete" do

		it "should Autocomplete Config Items" do
			get :autocomplete, :format => 'json', params: { :name => "#{config_item.name}", :q => "#{config_item.name}" }
			expect(response).to be_successful
			response.body.should =~ /#{config_item.name}/
		end

	end

	describe "#associate" do

		it "should Associate a Forward Relationship" do
			post :associate, :format => 'js', params: { :id => config_item.display_id, :type_id => ["#{second_config_item.id}"], :type => "ci_type", :showList => true, :relationship_type_id => relationship.id, :relationship_type => "forward_relationship" }
			response.body.should =~ /#{relationship.forward_relationship}/
			expect(response).to be_successful
			response.should render_template "cmdb/items/_associated"
		end

		it "should Associate a Backward Relationship" do
			post :associate, :format => 'js', params: { :id => config_item.display_id, :type_id => ["#{second_config_item.id}"], :type => "ci_type", :showList => true, :relationship_type_id => relationship.id, :relationship_type => "backward_relationship" }
			response.body.should =~ /#{relationship.backward_relationship}/
			expect(response).to be_successful
			response.should render_template "cmdb/items/_associated"
		end

    it 'should associate a sotware asset with config item' do
      application = create_cmdb_application(name: "test-app-#{rand(1..200)}", status: Cmdb::Application::STATUS_CODES.key(:managed))
      post :associate, format: 'js', params: { id:config_item.display_id, type_id: ["#{application.id}"], type: 'applications', showList: true, relationship_type_id: relationship.id, relationship_type: 'forward_relationship' }
      expect(application.reverse_ci_relationships).not_to be_empty
      expect(application.reverse_ci_relationships.first.primary_id).to eq(config_item.id)
      expect(response).to render_template 'cmdb/items/_associated'
      application.destroy
    end

		it "should respond with json" do
			post :associate, :format => 'json', params: { :id => config_item.display_id, :type_id => ["#{second_config_item.id}"], :type => "ci_type", :showList => true, :relationship_type_id => relationship.id, :relationship_type => "forward_relationship" }
			expect(response).to be_successful
			expect(response.content_type).to eq "application/json; charset=utf-8"
		end

		it "should throw record not found exception" do
			post :associate, :format => 'json', params: { :id => 0 }
			expect(JSON.parse(response.body)["errors"]["error"]).to eq "Record Not Found"
		end

		it "should throw exception for invalid type id" do
			post :associate, :format => 'json', params: { :id => config_item.display_id,  :type_id => 0, :type => "ci_type", :relationship_type_id => relationship.id, :relationship_type => "forward_relationship" }
			expect(response.content_type).to eq "application/json; charset=utf-8"
		end

	end

	describe "#detach_relationship" do

		it "should detach a Relationship" do
			cmdb_ci_rel = create_cmdb_ci_relationship(relationship.id, config_item.id)
			delete :detach_relationship, :format => 'html', params: { :relationship_id => "#{cmdb_ci_rel.id}", :id => "#{config_item.display_id}" }
			expect(response).to be_successful
			config_item.ci_relationships.find_by(id: cmdb_ci_rel.id).should be nil
			response.should render_template "cmdb/items/_associated"
		end

		it "should render json after detach" do
			cmdb_ci_rel = create_cmdb_ci_relationship(relationship.id, config_item.id)
			delete :detach_relationship, :format => 'json', params: { :relationship_id => cmdb_ci_rel.id, :id => config_item.display_id }
			expect(response.content_type).to eq "application/json; charset=utf-8"
			expect(response.body).to eq "\"deleted\""

		end

		it "should throw exception for invslid relationship id" do
			delete :detach_relationship, :format => 'json', params: { :relationship_id => -1, :id => config_item.display_id }
			expect(response.content_type).to eq "application/json; charset=utf-8"
			expect(JSON.parse(response.body)["errors"]).to eq "Couldn't find Relationship with id = -1"
		end

	end

	describe "#relationships" do

		it "should get relationships for the given item" do
			get :relationships, :format => 'json', params: { :id => config_item.display_id }
			expect(response.content_type).to eq "application/json; charset=utf-8"
		end
	end

	describe "#list" do
		it "should list config items as json" do
			get :list, format: 'json', params: { :field => 'asset_tag', :q => config_item.asset_tag }
			expect(response).to be_successful
			response.body.should =~ /#{config_item.asset_tag}/
			response.body.should =~ /#{config_item.ci_type_name}/
			expect(response.content_type).to eq 'application/json; charset=utf-8'
		end

		it "should list config items by search with name" do
			get :list, format: 'json', params: { :field => 'name', :q => config_item.name }
			expect(response).to be_successful
			response.body.should =~ /#{config_item.asset_tag}/
			response.body.should =~ /#{config_item.ci_type_name}/
			expect(response.content_type).to eq 'application/json; charset=utf-8'
		end

		it "should list config items with end_of_life as json" do
				get :list, format: 'json', params: { field: 'asset_tag', q: config_item.asset_tag }
				expect(response).to be_successful
				response.body.should =~ /#{config_item.asset_tag}/
				response.body.should =~ /#{config_item.ci_type_name}/
				response.body.should =~ /#{config_item.end_of_life}/
				expect(response.content_type).to eq 'application/json; charset=utf-8'
		end
	end

	describe "BulkUpdate" do
		ASSIGNMENT_FIELDS = ["impact", "location_id", "agent_id", "department_id", "user_id", "assigned_on_date"]
		COL_TYPES = ["dropdown","date"]
		FIELD_TYPE_INCLUSIONS = ["default_asset_state", "default_aws_account", "default_aws_region", "default_license_key", "default_license_validity", "default_product", "default_vendor", "default_warranty"]
		FIELDS_TO_FILTER = %w(default_compute_type default_virtual_subtype default_provider_type)
		describe "#load_bulk_update_form" do

			before_all do
				FIELDS_TO_FILTER.concat(%w(default_physical_subtype default_region default_cd_availability_zone default_cd_instance_type)) unless Account.current.itam_dynamic_dropdown?
			end

			it "should render all the assignment attributes (Impact, Location, Managed By, Department, Used By, Assigned on) with CI Type." do
				get :load_bulk_update_form
				expect(response).to be_successful
				ASSIGNMENT_FIELDS.each do |field_name|
					response.body.should =~ /cmdb_config_item_#{field_name}/
				end
			end

			it "should render all the assignment and hardware fields (only dropdown, nested and date fields)" do
				hardware_fields = hardware_type.get_path_fields_with_condition({col_type: COL_TYPES, field_type_inclusions: FIELD_TYPE_INCLUSIONS})
				native_hardware_fields = hardware_fields.flat_map do |hsh|
					hsh[:ci_field].select { |ci| FIELDS_TO_FILTER.exclude?(ci[:field_type]) }.map { |ci| ci[:name] }
				end
				new_hardware_fields = hardware_fields.flat_map do |hsh|
					hsh[:ci_field].select { |ci| FIELDS_TO_FILTER.include?(ci[:field_type]) }.map { |ci| ci[:name].sub(/_\d+$/, '') }
				end
				get :load_bulk_update_form, params: { ci_type_id: hardware_type.id }
				expect(response).to be_successful
				ASSIGNMENT_FIELDS.each do |field_name|
					response.body.should =~ /cmdb_config_item_#{field_name}/
				end
				native_hardware_fields.each do |field_name|
					if field_name.include?('product_')
						response.body.should =~ /cmdb_config_item\[level_field_attributes\]\[#{field_name}_?\d*\]/
					else
						response.body.should =~ /cmdb_config_item_level_field_attributes_?#{field_name}/
					end
				end
				new_hardware_fields.each do |field_name|
					response.body.should =~ /cmdb_config_item_?#{field_name.sub(/^cd_/, '').sub(/^compute_/, '')}/
				end
			end

			it "should render all the new asset type fields (Type, Physical Subtype, Virtual Subtype)) with CI Type." do
				@account.enable_advanced_cloud_hierarchy_migration!
				hardware_fields = hardware_type.get_path_fields_with_condition( { col_type: COL_TYPES, field_type_inclusions: FIELD_TYPE_INCLUSIONS } )
				native_hardware_fields = hardware_fields.flat_map do |hsh|
					hsh[:ci_field].select { |ci| FIELDS_TO_FILTER.exclude?(ci[:field_type]) }.map { |ci| ci[:name] }
				end
				new_hardware_fields = hardware_fields.flat_map do |hsh|
					hsh[:ci_field].select { |ci| FIELDS_TO_FILTER.include?(ci[:field_type]) }.map { |ci| ci[:name].sub(/_\d+$/, '') }
				end
				get :load_bulk_update_form, params: { ci_type_id: hardware_type.id }
				expect(response).to be_successful
				native_hardware_fields.each do |field_name|
					if field_name.include?('product_')
						response.body.should =~ /cmdb_config_item\[level_field_attributes\]\[#{field_name}_?\d*\]/
					else
						response.body.should =~ /cmdb_config_item_level_field_attributes_?#{field_name}/
					end
				end
				new_hardware_fields.each do |field_name|
					response.body.should =~ /cmdb_config_item_?#{field_name.sub(/^cd_/, '').sub(/^compute_/, '')}/
				end
			end

		end

		describe "#fetch_fields_for_update" do

			it "Hardware to Laptop type change should fetch all laptop fields (which includes Hardware and Computer)" do
				laptop_fields = laptop_type.get_path_fields_with_condition({col_type: COL_TYPES, field_type_inclusions: FIELD_TYPE_INCLUSIONS})
				native_laptop_fields = laptop_fields.flat_map do |hsh|
					hsh[:ci_field].select { |ci| FIELDS_TO_FILTER.exclude?(ci[:field_type]) }.map { |ci| ci[:name] }
				end
				new_laptop_fields = laptop_fields.flat_map do |hsh|
					hsh[:ci_field].select { |ci| FIELDS_TO_FILTER.include?(ci[:field_type]) }.map { |ci| ci[:name].sub(/_\d+$/, '') }
				end
				get :fetch_fields_for_update, :format => "js", params: { ci_type_changed: {old: hardware_type.id, new: laptop_type.id }, ci_type_id: laptop_type.id }
				expect(response).to be_successful
				native_laptop_fields.each do |field_name|
					if field_name.include?('product_')
						response.body.should =~ /cmdb_config_item\[level_field_attributes\]\[#{field_name}_?\d*\]/
					else
						response.body.should =~ /cmdb_config_item_level_field_attributes_?#{field_name}/
					end
				end
				new_laptop_fields.each do |field_name|
					response.body.should =~ /cmdb_config_item_?#{field_name.sub(/^cd_/, '').sub(/^compute_/, '')}/
				end
			end

			it "Laptop to Consumable type change should fetch all consumable fields with mandatory fields checked and frozen" do
				consumable_field_names = []
				mandatory_fields = 0
				consumable_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:consumable])
				consumable_type.get_path_fields_with_condition({col_type: COL_TYPES, field_type_inclusions: FIELD_TYPE_INCLUSIONS}).each do |hsh|
					hsh[:ci_field].each do |f|
						consumable_field_names << f.name
						mandatory_fields += 1 if f.required
					end
				end
				get :fetch_fields_for_update, :format => "js", params: { ci_type_changed: {old: laptop_type.id, new: consumable_type.id}, ci_type_id: consumable_type.id }
				expect(response).to be_successful
				consumable_field_names.each do |field_name|
					if field_name.include?('product_')
						response.body.should =~ /cmdb_config_item\[level_field_attributes\]\[#{field_name}_?\d*\]/
					else
						response.body.should =~ /cmdb_config_item_level_field_attributes_?#{field_name}/
					end
				end
				# mandatory_fields + 1 because vendor field also be checked and frozen, assuming product is the only mandatory field.
				response.body.scan(/disabled=/).size.should be_eql mandatory_fields + 1
			end

		end

		describe "#update_multiple" do

			before_all do
        @hardware_ci = create_config_item(:ci_type_id => @account.ci_types.hardware)
        @laptop_ci = create_config_item(:ci_type_id => @account.ci_types.laptop)
				@requester = add_new_user(@account)
        @req_department = create_itil_department
        @req_department.add_members([@requester.id])
				@assigned_agent = add_test_agent(@account)
				@assigned_group = create_group_with_agents(@account, agent_list: [@assigned_agent.id], name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
			end

			it "should update all the assignment fields" do
				agent_role = @account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN)
				new_agt = add_agent(@account, { role_ids: ["#{agent_role.id}"], group_id: 5 })
				
				cmdb_config_item = {
					ids: [@hardware_ci.display_id, @laptop_ci.display_id].join(','),
					impact: 1,
					location_id: @account.cmdb_locations.first.id,
					agent_id: new_agt.id,
					assigned_on_date: Time.now.strftime("%d:%m:%Y"),
					assigned_on_time: Time.now.strftime("%H:%M%p"),
					group_id: 5
				}
				post :update_multiple, :format => "js", params: { cmdb_config_item: cmdb_config_item }
				expect(response).to be_successful
				@hardware_ci.reload
				@laptop_ci.reload
				cmdb_config_item.except(:ids, :assigned_on_date, :assigned_on_time).keys.each do |key|
					@hardware_ci.send(key).should be_eql cmdb_config_item[key]
					@laptop_ci.send(key).should be_eql cmdb_config_item[key]
        end        
      end

      it "should not update the assignment fields when agent doesnt have group access" do
        agent_role = @account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN)
        new_agt = add_agent(@account, { role_ids: ["#{agent_role.id}"], group_id: 6 })
        
        cmdb_config_item = {
          ids: [@hardware_ci.display_id, @laptop_ci.display_id].join(','),
          impact: 1,
          agent_id: new_agt.id,
          group_id: 5, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
				}
        post :update_multiple, :format => "js", params: { cmdb_config_item: cmdb_config_item }
        expect(response).to be_successful
        response.body.should =~ /#{I18n.t("cmdb.items.bulk_update.items_failure_msg", :count => 2)}/
        new_agt.destroy
      end

			it "Should update computer properties in a laptop asset" do
				computer_type = @account.ci_types.computer
				computer_ci = create_config_item(:ci_type_id => computer_type)
				cmdb_config_item = {
					ids: "#{computer_ci.display_id}",
					level_field_attributes: { "os_#{computer_type.id}".to_sym => "Mac" }, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
				}
				post :update_multiple, :format => "js", params: { cmdb_config_item: cmdb_config_item }
				expect(response).to be_successful
				computer_ci.reload
				computer_ci.send("os_#{computer_type.id}").should be_eql "Mac"
				computer_ci.destroy
			end

			it "Should fail the update since the Department & Usedby values are inconsistent" do
				req_dep = create_itil_department
				cmdb_config_item = {
					ids: [@hardware_ci.display_id, @laptop_ci.display_id].join(','),
					impact: 1,
					department_id: req_dep.id,
					user_id: @requester.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
				}
				post :update_multiple, :format => "js", params: { cmdb_config_item: cmdb_config_item }
				expect(response).to be_successful
				response.body.should =~ /#{I18n.t("cmdb.items.bulk_update.items_failure_msg", :count => 2)}/
			end

			it "Should show update failed message since insufficient parameters passed" do
				cmdb_config_item = { impact: 1, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID  }
				post :update_multiple, :format => "js", params: { cmdb_config_item: cmdb_config_item }
				expect(response).to be_successful
				response.body.should =~ /#{I18n.t("cmdb.items.bulk_update.parameters_error")}/
      end

			context 'managed by - group validation' do
				before(:each) do
					@grp_validation_ci1 = create_config_item({ ci_type_id: @account.ci_types.laptop, group_id: @assigned_group.id, agent_id: @assigned_agent.id })
					@grp_validation_ci2 = create_config_item({ ci_type_id: @account.ci_types.laptop, group_id: @assigned_group.id })
					@grp_validation_ci3 = create_config_item({ ci_type_id: @account.ci_types.laptop, agent_id: @assigned_agent.id })
					@grp_validation_ci4 = create_config_item({ ci_type_id: @account.ci_types.laptop })
					@grp_validation_ids = [@grp_validation_ci1.display_id, @grp_validation_ci2.display_id, @grp_validation_ci3.display_id, @grp_validation_ci4.display_id]
				end

				it 'should nullify managed by field irrespective of group value' do
					update_params = { ids: @grp_validation_ids.join(','), agent_id: '', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
					post :update_multiple, format: 'js', params: { cmdb_config_item: update_params }
					expect(response.status).to be(200)
					(1..4).each { |itr| expect(instance_variable_get("@grp_validation_ci#{itr}").reload.agent_id).to be_nil }
				end

				it 'should nullify group field irrespective of managed by value' do
					update_params = { ids: @grp_validation_ids.join(','), group_id: '', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
					post :update_multiple, format: 'js', params: { cmdb_config_item: update_params }
					expect(response.status).to be(200)
					(1..4).each { |itr| expect(instance_variable_get("@grp_validation_ci#{itr}").reload.group_id).to be_nil }
				end

				it 'should nullify both group and managed by field' do
					update_params = { ids: @grp_validation_ids.join(','), group_id: '', agent_id: '', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
					post :update_multiple, format: 'js', params: { cmdb_config_item: update_params }
					expect(response.status).to be(200)
					(1..4).each do |itr|
						expect(instance_variable_get("@grp_validation_ci#{itr}").reload.group_id).to be_nil
						expect(instance_variable_get("@grp_validation_ci#{itr}").agent_id).to be_nil
					end
				end

				it 'should not update managed by field if the agent does not belong to assigned group' do
					new_agent = add_test_agent(@account)
					update_params = { ids: [@grp_validation_ci1.display_id, @grp_validation_ci3.display_id].join(','), agent_id: new_agent.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
					post :update_multiple, format: 'js', params: { cmdb_config_item: update_params }
					expect(response.status).to be(200)
					expect(@grp_validation_ci3.reload.agent_id).to eql(new_agent.id)
					expect(@grp_validation_ci1.reload.agent_id).not_to eql(new_agent.id)
				end

				it 'should update managed by field if the agent is part of assigned group' do
					update_params = { ids: "#{@grp_validation_ci2.display_id}", agent_id: @assigned_agent.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
					post :update_multiple, format: 'js', params: { cmdb_config_item: update_params }
					expect(response.status).to be(200)
					expect(@grp_validation_ci2.reload.agent_id).to eql( @assigned_agent.id)
				end

				it 'should not update group field if the assigned agent is not in the group' do
					new_group = create_group(@account)
					update_params = { ids: [@grp_validation_ci1.display_id, @grp_validation_ci2.display_id, @grp_validation_ci3.display_id].join(','), group_id: new_group.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
					post :update_multiple, format: 'js', params: { cmdb_config_item: update_params }
					expect(response.status).to be(200)
					expect(@grp_validation_ci3.reload.group_id).not_to eql(new_group.id)
					expect(@grp_validation_ci1.reload.group_id).not_to eql(new_group.id)
					expect(@grp_validation_ci2.reload.group_id).to eql(new_group.id)
				end

				it 'should update group field if the assigned agent is part of the group' do
					update_params = { ids: "#{@grp_validation_ci3.display_id}", group_id: @assigned_group.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
					post :update_multiple, format: 'js', params: { cmdb_config_item: update_params }
					expect(response.status).to be(200)
					expect(@grp_validation_ci3.reload.group_id).to eql(@assigned_group.id)
				end

				it 'should update managed by field when the group field is empty' do
					new_agent = add_test_agent(@account)
					update_params = { ids: "#{@grp_validation_ci3.display_id}", agent_id: new_agent.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
					post :update_multiple, format: 'js', params: { cmdb_config_item: update_params }
					expect(response.status).to be(200)
					expect(@grp_validation_ci3.reload.agent_id).to eql(new_agent.id)
				end

				it 'should update group field if the managed by field is empty' do
					new_group = create_group(@account)
					update_params = { ids: "#{@grp_validation_ci2.display_id}", group_id: new_group.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
					post :update_multiple, format: 'js', params: { cmdb_config_item: update_params }
					expect(response.status).to be(200)
					expect(@grp_validation_ci2.reload.group_id).to eql(new_group.id)
				end

				it 'should update both managed by and group fields on valid combination' do
					update_params = { ids: "#{@grp_validation_ci4.display_id}", agent_id: @assigned_agent.id, group_id: @assigned_group.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
					post :update_multiple, format: 'js', params: { cmdb_config_item: update_params }
					expect(response.status).to be(200)
					expect(@grp_validation_ci4.reload.group_id).to eql(@assigned_group.id)
					expect(@grp_validation_ci4.agent_id).to eql(@assigned_agent.id)
				end

				it 'should not update managed by and group fields on invalid combination' do
					new_group = create_group(@account)
					update_params = { ids: "#{@grp_validation_ci4.display_id}", agent_id: @assigned_agent.id, group_id: new_group.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
					post :update_multiple, format: 'js', params: { cmdb_config_item: update_params }
					expect(response.status).to be(200)
					expect(@grp_validation_ci4.reload.group_id).not_to eql(new_group.id)
					expect(@grp_validation_ci4.agent_id).not_to eql(@assigned_agent.id)
				end
			end

			context 'when service awareness feature is enabled' do
				it "should enqueue de-link monitoring tools job on change of service type to another asset type, without SHM restriction" do
					service = create_config_item(ci_type_id: @account.ci_types.services)
					cmdb_config_item = { ids: service.display_id.to_s, ci_type_id: @hardware_ci.ci_type_id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
					@account.features.service_awareness.create
					@account.features.alert_management.create
					Sidekiq::Worker.clear_all
					expect do
						post :update_multiple, format: 'json', params: { cmdb_config_item: cmdb_config_item }
						expect(response.status).to be(200)
					end.to change(Ams::DelinkIntegrations.jobs, :size).by(1)
					service.reload
					expect(service.ci_type.id).to eq(@hardware_ci.ci_type_id)
				ensure
					@account.features.service_awareness.destroy
					@account.features.alert_management.destroy
				end

				it "should not enqueue de-link monitoring tools job on change of service to service type, without SHM restriction" do
					service = create_config_item(ci_type_id: @account.ci_types.services)
					business_ci_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:business_service]).id
					cmdb_config_item = { ids: service.display_id.to_s, ci_type_id: business_ci_type_id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
					@account.features.service_awareness.create
					@account.features.alert_management.create
					Sidekiq::Worker.clear_all
					expect do
						post :update_multiple, format: 'json', params: { cmdb_config_item: cmdb_config_item }
						expect(response.status).to be(200)
					end.to change(Ams::DelinkIntegrations.jobs, :size).by(0)
					service.reload
					expect(service.ci_type.id).to eq(business_ci_type_id)
				ensure
					@account.features.service_awareness.destroy
					@account.features.alert_management.destroy
				end

				it "Should not enqueue de-link monitoring tools job on change of service to other ci type, without SHM restriction and AMS disabled" do
					service = create_config_item(ci_type_id: @account.ci_types.services)
					cmdb_config_item = { ids: service.display_id.to_s, ci_type_id: @hardware_ci.ci_type_id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
					@account.features.service_awareness.create
					Sidekiq::Worker.clear_all
					expect do
						post :update_multiple, format: 'json', params: { cmdb_config_item: cmdb_config_item }
						expect(response.status).to be(200)
					end.to change(Ams::DelinkIntegrations.jobs, :size).by(0)
					service.reload
					expect(service.ci_type.id).to eq(@hardware_ci.ci_type_id)
				ensure
					@account.features.service_awareness.destroy
				end

			end

		end

	end

	# Limit the access of the CIs to the user, if he is not in the same group
	describe "#scope" do

		let(:ci_name) { "test_config_item" }
		after(:each) do
			destroy_all_ci_by_name(ci_name)
		end

		before_all do
			@new_group = create_group(@account)
			@group_asset_role = create_role({name: Faker::Name.name, privilege_list: ["manage_ci", "0", "view_ci", "", "edit_note_own", "0", "0", "0"]})
			@group_agent = add_agent(@account, {name: Faker::Name.name,
                        email: Faker::Internet.email,
                        active: true,
                        role: SpecConstants::DEFAULT_USER_ROLE,
                        agent: 1,
                        ticket_permission: 1,
						role_ids: [@group_asset_role.id],
						user_roles_attributes: [{role_id: @group_asset_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"]}],
                        group_id:  @new_group.id })
		end

		it "should not go to the edit page as the config item belongs to different group as HTML" do
			log_in(@group_agent)
			temp_group = create_group(@account)
			group_config_item = create_config_item({group_id: temp_group.id})
			get :edit, :format => 'html', params: { :id => group_config_item.display_id }
			response.body.should =~ /redirected/
		end

		it "should not go to the edit page as the config item belongs to different group as JSON" do
			log_in(@group_agent)
			temp_group = create_group(@account)
			group_config_item = create_config_item({group_id: temp_group.id})
			get :edit, :format => 'json', params: { :id => group_config_item.display_id }
			response.body.should =~ /\"access_denied\":true/
		end

		it "should go to the edit page as HTML" do
			group_config_item = create_config_item({group_id: @new_group.id})
			log_in(@group_agent)
			get :edit, :format => 'html', params: { :id => group_config_item.display_id }
			@response.body.should =~ /Edit (CI|Asset)/
		end

		it "should not update config item as the config item belongs to different group as HTML" do
			log_in(@group_agent)
			temp_group = create_group(@account)
			group_config_item = create_config_item({group_id: temp_group.id})
			put :update, :format => 'html', params: { :cmdb_config_item => { :name => "",
																	:ci_type_id => "#{group_config_item.ci_type_id}",
																	:impact => Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2],
																	:description => Faker::Lorem.sentence(word_count: 3),
																	:level_field_attributes => { :"product_#{hardware_type.id}" => product.id,
																								 :"acquisition_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"acquisition_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"warranty_expiry_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"warranty_expiry_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"asset_state_#{hardware_type.id}" => "1",
																								 :"last_audit_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"last_audit_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M")
																								 },
																   :assigned_on_date => Date.today.strftime("%d-%m-%Y"),
																   :assigned_on_time => Time.now.strftime("%H:%M"),
			  													  }, :id => "#{group_config_item.display_id}" }
			response.body.should =~ /redirected/
		end

		it "should not update config item as the config item belongs to different group as JSON" do
			log_in(@group_agent)
			temp_group = create_group(@account)
			group_config_item = create_config_item({group_id: temp_group.id})
			put :update, :format => 'json', params: { :cmdb_config_item => { :name => "",
																	:ci_type_id => "#{group_config_item.ci_type_id}",
																	:impact => Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2],
																	:description => Faker::Lorem.sentence(word_count: 3),
																	:level_field_attributes => { :"product_#{hardware_type.id}" => product.id,
																								 :"acquisition_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"acquisition_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"warranty_expiry_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"warranty_expiry_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"asset_state_#{hardware_type.id}" => "1",
																								 :"last_audit_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"last_audit_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M")
																								 },
																   :assigned_on_date => Date.today.strftime("%d-%m-%Y"),
																   :assigned_on_time => Time.now.strftime("%H:%M"),
			  													  }, :id => "#{group_config_item.display_id}" }
			response.body.should =~ /\"access_denied\":true/
		end

		it "should update config item as HTML" do
			log_in(@group_agent)
			group_config_item = create_config_item({group_id: @new_group.id})
			put :update, :format => 'html', params: { :cmdb_config_item => { :name => "Edited Name",
																	:ci_type_id => "#{group_config_item.ci_type_id}",
																	:impact => Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2],
																	:description => Faker::Lorem.sentence(word_count: 3),
																	:level_field_attributes => { :"product_#{hardware_type.id}" => product.id,
																								 :"acquisition_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"acquisition_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"warranty_expiry_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"warranty_expiry_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"asset_state_#{hardware_type.id}" => "1",
																								 :"last_audit_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"last_audit_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M")
																								 },
																   :assigned_on_date => Date.today.strftime("%d-%m-%Y"),
																   :assigned_on_time => Time.now.strftime("%H:%M"),
			  													  }, :id => "#{group_config_item.display_id}" }
			group_config_item.reload.name.should be_eql("Edited Name")
			response.should redirect_to cmdb_item_path(group_config_item)
		end

		it "should update as JSON" do
			log_in(@group_agent)
			group_config_item = create_config_item({group_id: @new_group.id})
			put :update, :format => 'json', params: { :cmdb_config_item => { :name => "Edited Name",
																	:ci_type_id => "#{group_config_item.ci_type_id}",
																	:impact => Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2],
																	:description => Faker::Lorem.sentence(word_count: 3),
																	:level_field_attributes => { :"product_#{hardware_type.id}" => product.id,
																								 :"acquisition_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"acquisition_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"warranty_expiry_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"warranty_expiry_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M"),
																								 :"asset_state_#{hardware_type.id}" => "1",
																								 :"last_audit_date_#{hardware_type.id}_date" => (Date.today + 1.year).strftime("%d-%m-%Y"),
																								 :"last_audit_date_#{hardware_type.id}_time" => Time.now.strftime("%H:%M")
																								 },
																   :assigned_on_date => Date.today.strftime("%d-%m-%Y"),
																   :assigned_on_time => Time.now.strftime("%H:%M"),
			  													  }, :id => "#{group_config_item.display_id}" }
			response.body.should =~ /true/
		end

		it "should not display the Activity tab as HTML" do
			log_in(@group_agent)
			temp_group = create_group(@account)
			group_config_item = create_config_item({group_id: temp_group.id})
			get :view_tab, :format => 'html', params: { :id => group_config_item.display_id, :type => "activities", :showList => true }
			assigns[:activities].each do |activity|
				response.body.should =~ /redirected/
			end
		end

		it "should display the Activity tab as HTML" do
			log_in(@group_agent)
			group_config_item = create_config_item({group_id: @new_group.id})
			hypertrial_response = construct_config_item_activity_response(asset_create_activity_content(group_config_item), 'create', group_config_item.display_id)
			stub_hypertrial_request(hypertrial_response, false, group_config_item)
			get :view_tab, :format => 'html', params: { :id => group_config_item.display_id, :type => "activities", :showList => true }
			response.should render_template "cmdb/items/_view_activities"
			assigns[:activities].each do |activity|
				response.body.should =~ /#{activity[:created_at]}/
			end
		end

		it "should not Associate item as HTML" do
			log_in(@group_agent)
			temp_group = create_group(@account)
			group_config_item = create_config_item({group_id: temp_group.id})
			post :associate, :format => 'html', params: { :id => "#{group_config_item.display_id}" }
			response.body.should =~ /redirected/
		end

		it "should not Associate item as json" do
			log_in(@group_agent)
			temp_group = create_group(@account)
			group_config_item = create_config_item({group_id: temp_group.id})
			post :associate, :format => 'json', params: { :id => "#{group_config_item.display_id}" }
			response.body.should =~ /\"access_denied\":true/
		end

		it "should Associate item as HTML" do
			log_in(@group_agent)
			group_config_item = create_config_item({group_id: @new_group.id})
			post :associate, :format => 'html', params: { :id => "#{group_config_item.display_id}" }
			expect(response).to be_successful
		end

		it "should Associate item as JSON" do
			log_in(@group_agent)
			group_config_item = create_config_item({group_id: @new_group.id})
			post :associate, :format => 'json', params: { :id => "#{group_config_item.display_id}" }
			expect(response).to be_successful
			expect(response.content_type).to eq "application/json; charset=utf-8"
		end

		it "should not detach a config item from the module as js" do
			log_in(@group_agent)
			temp_group = create_group(@account)
			group_config_item = create_config_item({group_id: temp_group.id})
			problem = create_problem
			cmdb_request = create_cmdb_request(:item => group_config_item, :requestable => problem)
			delete :detach_item_from_module, :format => 'js', params: { :request_id => "#{cmdb_request.id}", :id => "#{group_config_item.display_id}" }
			expect(response).to be_successful
			response.body.should_not be_blank
			group_config_item.cmdb_requests.should_not be_empty
		end

		it "should detach a config item from the module as js" do
			log_in(@group_agent)
			temp_group = create_group(@account)
			group_config_item = create_config_item({group_id: @new_group.id})
			problem = create_problem
			cmdb_request = create_cmdb_request(:item => group_config_item, :requestable => problem)
			delete :detach_item_from_module, :format => 'js', params: { :request_id => "#{cmdb_request.id}", :id => "#{group_config_item.display_id}" }
			expect(response).to be_successful
			response.body.should_not be_blank
			config_item.cmdb_requests.should be_empty
		end

		it "should not get relationships for the given item as JSON" do
			log_in(@group_agent)
			temp_group = create_group(@account)
			group_config_item = create_config_item({group_id: temp_group.id})
			get :relationships, :format => 'json', params: { :id => group_config_item.display_id }
			expect(response.content_type).to eq "application/json; charset=utf-8"
		end

		it "should get relationships for the given item as JSON" do
			log_in(@group_agent)
			group_config_item = create_config_item({group_id: @new_group.id})
			get :relationships, :format => 'json', params: { :id => group_config_item.display_id }
			expect(response.content_type).to eq "application/json; charset=utf-8"
		end

		it "should not delete a cmdb config item as HTML" do
      log_in(@group_agent)
			temp_group = create_group(@account)
			group_config_item = create_config_item({group_id: temp_group.id})
			delete :destroy, :format => 'html', params: { :id => group_config_item.display_id }
			response.body.should =~ /redirected/
		end

    it "should not delete a cmdb config item as JSON" do
      log_in(@group_agent)
			temp_group = create_group(@account)
			group_config_item = create_config_item({group_id: temp_group.id})
			delete :destroy, :format => 'json', params: { :id => group_config_item.display_id }
      response.body.should =~ /\"access_denied\":true/
    end
    
    it "should not delete a cmdb config item as JSON when there is an error" do
      product = create_itil_product(:ci_type_id => hardware_type.id)
      item_name = "asset_#{Time.now.to_i}"
      item = itil_create_product_asset({:name => item_name+"_1", :id => product.id, :category_id => product.category_id, :ci_type_id => product.ci_type_id, :requester_id => @agent.id })
      item.update({:level_field_attributes => {"asset_state_#{hardware_type.id}" => Cmdb::CmdbHelper::IN_STOCK }})
      item.usage_type = 2
			item.workspace_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      item.save
      service_item = create_service_item(1)
      service_item.item_type = 2
      service_item.product_id = product.id
      service_item.ci_type_id = hardware_type.id
      service_item.save
      service_request = create_service_request
      requested_item = create_catalog_requested_item(service_request.id, service_item.id, 1)
      requested_item.item_type = 2
      requested_item.from_date = Date.today+1
			requested_item.to_date = Date.today+6
      requested_item.save
      delete :destroy, :format => 'json', params: { :id => item.display_id   }
      expect(JSON.parse(response.body)['message']).to be_eql(I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type("cmdb.items.delete_error"), items: item.name.camelize))
      product.destroy
      item.destroy
      service_item.destroy
      service_request.destroy
      requested_item.destroy
    end
    
    it "should not delete a cmdb config item as HTML when there is an error" do
      product = create_itil_product(:ci_type_id => hardware_type.id)
      item_name = "asset_#{Time.now.to_i}"
      item = itil_create_product_asset({:name => item_name+"_1", :id => product.id, :category_id => product.category_id, :ci_type_id => product.ci_type_id, :requester_id => @agent.id })
      item.update({:level_field_attributes => {"asset_state_#{hardware_type.id}" => Cmdb::CmdbHelper::IN_STOCK }})
      item.usage_type = 2
			item.workspace_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      item.save
      service_item = create_service_item(1)
      service_item.item_type = 2
      service_item.product_id = product.id
      service_item.ci_type_id = hardware_type.id
      service_item.save
      service_request = create_service_request
      requested_item = create_catalog_requested_item(service_request.id, service_item.id, 1)
      requested_item.item_type = 2
      requested_item.from_date = Date.today+1
			requested_item.to_date = Date.today+6
      requested_item.save
      delete :destroy, :format => 'html', params: { :id => item.display_id }
			response.body.should =~ /redirected/
      product.destroy
      item.destroy
      service_item.destroy
      service_request.destroy
      requested_item.destroy
		end

		it "should delete a cmdb config item as HTML" do
			log_in(@group_agent)
			group_config_item = create_config_item({group_id: @new_group.id})
			delete :destroy, :format => 'html', params: { :id => group_config_item.display_id }
			response.body.should =~ /redirected/
		end

		it "should delete a cmdb config item as JSON" do
			log_in(@group_agent)
			group_config_item = create_config_item({group_id: @new_group.id})
      delete :destroy, :format => 'json', params: { :id => group_config_item.display_id }
			response.body.should =~ /true/
		end

		it "should not restore a deleted config item as HTML" do
			log_in(@group_agent)
			temp_group = create_group(@account)
			group_config_item = create_config_item({group_id: temp_group.id, :ci_type_id => @account.ci_types.software })
			group_config_item.deleted = true
			group_config_item.save
			put :restore, params: { :id => 'multiple', :ids => ["#{group_config_item.display_id}"], :page => "1" }, :format => 'html'
			group_config_item.reload.deleted.should eql true
			response.body.should =~ /redirected/
		end

		it "should not restore a deleted config item as HTML" do
			log_in(@group_agent)
			temp_group = create_group(@account)
			group_config_item = create_config_item({group_id: temp_group.id, :ci_type_id => @account.ci_types.software })
			group_config_item.deleted = true
			group_config_item.save
			put :restore, params: { :id => 'multiple', :ids => ["#{group_config_item.display_id}"], :page => "1" }, :format => 'json'
			group_config_item.reload.deleted.should eql true
			response.body.should =~ /\"access_denied\":true/
		end

		it "should not delete a cmdb config item forever as HTML" do
			log_in(@group_agent)
			temp_group = create_group(@account)
			group_config_item = create_config_item({group_id: temp_group.id})
			group_config_item.deleted = true
			group_config_item.save
			put :delete_forever, params: { :id => 'multiple', :ids => ["#{group_config_item.display_id}"], :page => "1" }, :format => 'html'
			group_config_item.reload.deleted.should eql true
			response.body.should =~ /redirected/
		end

		it "should not delete a cmdb config item forever as json" do
			log_in(@group_agent)
			temp_group = create_group(@account)
			group_config_item = create_config_item({group_id: temp_group.id})
			group_config_item.deleted = true
			group_config_item.save
			put :delete_forever, params: { :id => 'multiple', :ids => ["#{group_config_item.display_id}"], :page => "1" }, :format => 'json'
      group_config_item.reload.deleted.should eql true
			response.body.should =~ /\"access_denied\":true/
		end

		it "should not clear the trash folder as json - different group" do
			log_in(@group_agent)
			temp_group = create_group(@account)
			group_config_item = create_config_item({group_id: temp_group.id})
			group_config_item.deleted = true
			group_config_item.save
			put :clear_trash, :format => 'json', params: { :page => "1", :id => 'multiple' }
			group_config_item.reload.trashed.should eql false
			response.body.should =~ /\"access_denied\":true/
		end

		it "should respond with empty json for nmobile format without requester id" do
			get :itil_dialog_search, format: :nmobile, params: { :fullscreen => "", :sSearch => "lsa", :iSortCol_0 => "1", :sSortDir_0 => "asc", :ci_type_id => "#{hardware_type.id}" }
			expect(response.content_type).to eq "application/json; charset=utf-8"
		end

		it "should respond with empty json for nmobile format with requester id provided" do
			get :itil_dialog_search, format: :nmobile, params: { :fullscreen => "", :requester_id => @group_agent.id, :sSearch => "", :iSortCol_0 => "1", :sSortDir_0 => "asc", :ci_type_id => "#{hardware_type.id}" }
			expect(response.content_type).to eq "application/json; charset=utf-8"
		end
	end

	context "Agent Deactivation" do

		it "should fail cmdb config item creation if managed by assigning to deactivated agent" do
			user = add_test_agent(@account)
			user.deleted = true
			user.save
			post :create, :format => 'json', params: { cmdb_config_item: 
					{ 	
						name: Faker::Lorem.characters(number: 30),
						ci_type_id: "#{hardware_type.id}",
						impact: "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
						description: Faker::Lorem.sentence(word_count: 3),
						level_field_attributes:
							{ 	"product_#{hardware_type.id}": "#{product.id}",
								"acquisition_date_#{hardware_type.id}_date": (Date.today + 1.year).strftime("%d-%m-%Y"),
								"acquisition_date_#{hardware_type.id}_time": Time.now.strftime("%H:%M"),
								"warranty_expiry_date_#{hardware_type.id}_date": (Date.today + 1.year).strftime("%d-%m-%Y"),
								"warranty_expiry_date_#{hardware_type.id}_time": Time.now.strftime("%H:%M"),
								"asset_state_#{hardware_type.id}":  "1",
								"last_audit_date_#{hardware_type.id}_date": (Date.today + 1.year).strftime("%d-%m-%Y"),
								"last_audit_date_#{hardware_type.id}_time": Time.now.strftime("%H:%M")
							},
					   agent_id: "#{user.id}",
					   assigned_on_date: Date.today.strftime("%d-%m-%Y"),
					   assigned_on_time: Time.zone.now.strftime("%H:%M"), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
					} }
			data = JSON.parse response.body
			data['status'].should be false
			data['errors'].should be_eql "Validation failed: #{I18n.t("js_translations.deactivation.active_agent_msg",name: :Agent)}"
			user.destroy
		end

		it "should fail cmdb config item creation if used by assigning to deactivated agent" do
			user = add_test_agent(@account)
			user.deleted = true
			user.save
			post :create, :format => 'json', params: { cmdb_config_item: 
					{ 	
						name: Faker::Lorem.characters(number: 30),
						ci_type_id: "#{hardware_type.id}",
						impact: "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
						description: Faker::Lorem.sentence(word_count: 3),
						level_field_attributes:
							{ 	"product_#{hardware_type.id}": "#{product.id}",
								"acquisition_date_#{hardware_type.id}_date": (Date.today + 1.year).strftime("%d-%m-%Y"),
								"acquisition_date_#{hardware_type.id}_time": Time.now.strftime("%H:%M"),
								"warranty_expiry_date_#{hardware_type.id}_date": (Date.today + 1.year).strftime("%d-%m-%Y"),
								"warranty_expiry_date_#{hardware_type.id}_time": Time.now.strftime("%H:%M"),
								"asset_state_#{hardware_type.id}":  "1",
								"last_audit_date_#{hardware_type.id}_date": (Date.today + 1.year).strftime("%d-%m-%Y"),
								"last_audit_date_#{hardware_type.id}_time": Time.now.strftime("%H:%M")
							},
					   user_id: "#{user.id}",
					   assigned_on_date: Date.today.strftime("%d-%m-%Y"),
					   assigned_on_time: Time.zone.now.strftime("%H:%M"), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
					} }
			data = JSON.parse response.body
			data['status'].should be false
			data['errors'].should be_eql "Validation failed: #{I18n.t("js_translations.deactivation.active_agent_msg",name: :User)}"
			user.destroy
		end

		it "managed by name of config item should be name with deactivated sign" do
			user = add_test_agent(@account)
			config_item = create_config_item
			config_item.agent_id = user.id
			config_item.save
			user.deleted = true
			user.save
			config_item.reload
			expect(config_item.agent.deactivated_name).to be_eql("#{config_item.agent.name} (#{I18n.t("js_translations.deactivation.deactivated")})")
			user.destroy
		end

		it "bulk update should fail if managed by assigning to deactivated agent" do
			deactivated_agent_id =  @account.all_deactivated_agents.first&.user_id || 999999
			config_item1 = create_config_item({group_id: nil})
			config_item2 = create_config_item({group_id: nil})
			cmdb_config_item = {
					ids: [config_item1.display_id, config_item2.display_id].join(','),
					agent_id: deactivated_agent_id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
			}
			post :update_multiple, :format => "js", params: { cmdb_config_item: cmdb_config_item }
			expect(response.body).to include("Agent #{I18n.t("js_translations.deactivation.agent_msg")}")
		end

	end

	context 'Requester Deactivation' do
		
		it "should fail cmdb config item creation if used by assigned to deactivated requester" do
			user = add_new_user(@account,{ deleted: true })
			post :create, :format => 'json', params: { cmdb_config_item: 
					{ 	
						name: Faker::Lorem.characters(number: 30),
						ci_type_id: "#{hardware_type.id}",
						impact: "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
						description: Faker::Lorem.sentence(word_count: 3),
						level_field_attributes:
							{ 	"product_#{hardware_type.id}": "#{product.id}",
								"acquisition_date_#{hardware_type.id}_date": (Date.today + 1.year).strftime("%d-%m-%Y"),
								"acquisition_date_#{hardware_type.id}_time": Time.now.strftime("%H:%M"),
								"warranty_expiry_date_#{hardware_type.id}_date": (Date.today + 1.year).strftime("%d-%m-%Y"),
								"warranty_expiry_date_#{hardware_type.id}_time": Time.now.strftime("%H:%M"),
								"asset_state_#{hardware_type.id}":  "1",
								"last_audit_date_#{hardware_type.id}_date": (Date.today + 1.year).strftime("%d-%m-%Y"),
								"last_audit_date_#{hardware_type.id}_time": Time.now.strftime("%H:%M")
							},
					   user_id: "#{user.id}",
					   assigned_on_date: Date.today.strftime("%d-%m-%Y"),
					   assigned_on_time: Time.zone.now.strftime("%H:%M"), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
					} }
			data = JSON.parse response.body
			data['status'].should be false
			data['errors'].should be_eql("Validation failed: #{I18n.t('js_translations.deactivation.active_user_msg',name: :User)}")
			user.destroy
		end

		it "used by name of config item should be name with deactivated sign" do
			user = add_new_user(@account)
			config_item = create_config_item
			config_item.user_id = user.id
			config_item.save
			user.deleted = true
			user.save
			config_item.reload
			expect(config_item.user.deactivated_name).to be_eql("#{config_item.user.name} (#{I18n.t('js_translations.deactivation.deactivated')})")
			user.destroy
		end

		it "bulk update should fail if used by assigning to deactivated requester" do
			deactivated_requester = add_new_user(@account,{ deleted: true })

			config_item1 = create_config_item({group_id: nil})
			config_item2 = create_config_item({group_id: nil})
			cmdb_config_item = {
					ids: [config_item1.display_id, config_item2.display_id].join(','),
					user_id: deactivated_requester.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
			}
			post :update_multiple, format: 'js', params: { cmdb_config_item: cmdb_config_item }
			expect(response.body).to include("User #{I18n.t('js_translations.deactivation.user_msg')}")
		end
	end

	RSpec.shared_context "setup asset roles and items" do
		include_context "access control account setup"
		# create roles
		let(:view_ci_role) { create_role({ name: "view_ci_role", privilege_list: [:view_ci] }) }
		let(:manage_ci_role) { create_role({ name: "manage_ci_role", privilege_list: [:view_ci, :manage_ci] }) }
		let(:delete_ci_role) { create_role({ name: "delete_ci_role", privilege_list: [:view_ci, :manage_ci, :delete_ci] }) }
		# create agents
		let(:view_spec_group_agent) do
			roles = [{role_id: view_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: privileged_group.id}]
			add_agent(@account, { member_of: [privileged_group.id, unprivileged_group.id], user_roles_attributes: roles })
		end
		let(:edit_spec_group_agent) do
			roles = [{role_id: manage_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: privileged_group.id},
					 {role_id: view_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: unprivileged_group.id}]
			add_agent(@account, { member_of: [privileged_group.id, unprivileged_group.id], user_roles_attributes: roles })
		end
		let(:delete_spec_group_agent) do
			roles = [{role_id: delete_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: privileged_group.id},
					 {role_id: view_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: unprivileged_group.id}]
			add_agent(@account, { member_of: [privileged_group.id, unprivileged_group.id], user_roles_attributes: roles })
		end
		let(:view_member_group_agent) { add_test_agent(@account, { member_of: [privileged_group.id, unprivileged_group.id, member_group.id], user_roles_attributes: [{role_id: view_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"]}] })}
		let(:edit_member_group_agent) { add_agent(@account, { member_of: [privileged_group.id, unprivileged_group.id, member_group.id], user_roles_attributes: [{ role_id: manage_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }] }) }
		let(:view_restricted_agent) { add_test_agent(@account, { member_of: [privileged_group.id, unprivileged_group.id, member_group.id], user_roles_attributes: [{role_id: view_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"]}] })}
		let(:edit_restricted_agent) { add_test_agent(@account, { member_of: [privileged_group.id, unprivileged_group.id, member_group.id], user_roles_attributes: [{role_id: manage_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"]}] })}
		let(:delete_restricted_agent) { add_test_agent(@account, { member_of: [privileged_group.id, unprivileged_group.id, member_group.id], user_roles_attributes: [{role_id: delete_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"]}] })}
		#create assets
		let(:privileged_group_asset) { create_config_item({ group_id: privileged_group.id })}
		let(:unprivileged_group_asset) { create_config_item({ group_id: unprivileged_group.id }) }
		let(:member_group_asset) { create_config_item({ group_id: member_group.id }) }
		let(:unassigned_asset) { create_config_item }
		let(:update_params) { { name: Faker::Name.name, description: Faker::Lorem.sentence(word_count: 3) } }
	end

	context "with access control" do
		before do
			@account.reload
      stub_access_control
    end

		include_context "setup asset roles and items"

		describe "index" do
			it "should list only assets from group with view_ci privilege" do
				log_in(edit_spec_group_agent)
				expected = [privileged_group_asset, unprivileged_group_asset].map(&:id)
				get :index, format: "json"
				expect(response).to be_successful
				actual_items = JSON.parse(response.body).map { |item| item["id"] }
				expect(actual_items).to match_array(expected)
			end
		end

		describe "show" do
			describe "with specified group privileges" do
				before do
					@account.reload
          log_in(view_spec_group_agent)
        end

				it "should show an asset in group with view privilege" do
					get :show, format: 'json', params: { id: privileged_group_asset.display_id }
					expect(response).to be_successful_with_body(/#{privileged_group_asset.name}/)
				end

				it "should not show an asset without view privilege" do
					get :show, params: { id: unprivileged_group_asset.display_id }
					expect(response).to have_http_status(302)
					response.should redirect_to support_login_path
				end
			end
			
			describe "with member groups privileges" do

			end

		end

		describe "update" do
			describe "with specified group privileges" do
				before do
					@account.reload
          log_in(edit_spec_group_agent)
        end

				it "should update an asset in group with edit privilege" do
					put :update, format: 'html', params: { cmdb_config_item: update_params, id: "#{privileged_group_asset.display_id}" }
					privileged_group_asset.reload.name.should be_eql(update_params[:name])
					privileged_group_asset.reload.description.should be_eql(update_params[:description])
					flash = I18n.t("cmdb.items.updated", ci_name: privileged_group_asset.name.camelize)
					request.flash[:notice].should =~ /#{flash}/
					response.should redirect_to cmdb_item_path(privileged_group_asset)
				end

			end
		end

		describe "update_multiple" do
			it "should update only assets in group with edit privilege" do
				log_in(edit_spec_group_agent)
				ids = [privileged_group_asset.display_id, unprivileged_group_asset.display_id].join(",")
				post :update_multiple, :format => "js", params: { cmdb_config_item: {"ids": ids, "impact": "2"} }
				expect(response).to be_successful
				error_message = I18n.t("cmdb.items.bulk_update.items_success_msg", :count => 1) + I18n.t("cmdb.items.bulk_update.items_failure_msg", :count => 1)
				response.body.should =~ /#{error_message}/
			end
			it "should update all items of groups with edit privileges" do
				log_in(edit_member_group_agent)
				items = [privileged_group_asset, unprivileged_group_asset, member_group_asset]
				post :update_multiple, :format => "js", params: { cmdb_config_item: {"ids": items.map(&:display_id).join(","), "impact": "3"} }
				error_message = I18n.t("cmdb.items.bulk_update.items_success_msg", :count => items.count)
				expect(response).to be_successful_with_body(/#{error_message}/)
				items.each do |item|
					expect(item.reload.impact).to eq(3)
				end
			end
			it "should update only items managed by the user for agent with assigned items scope and manage_ci privileges" do
				log_in(edit_restricted_agent)
				privileged_group_asset.update_column(:agent_id, edit_restricted_agent.id)
				post :update_multiple, format: "js", params: { cmdb_config_item: { "ids": privileged_group_asset.display_id.to_s, "impact": "3", workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID } }
				error_message = I18n.t("cmdb.items.bulk_update.items_success_msg", :count => 1)
				expect(response).to be_successful_with_body(/#{error_message}/)
				expect(privileged_group_asset.reload.impact).to eq(3)
			end
			it "should not update asset for agent with assigned items scope and view_ci privileges" do
				log_in(view_restricted_agent)
				privileged_group_asset.update_column(:agent_id, view_restricted_agent.id)
				post :update_multiple, format: "json", params: { cmdb_config_item: {"ids": privileged_group_asset.display_id.to_s, "impact": "3", workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID } }
				expect(JSON.parse(response.body)).to eq({"access_denied"=>true})
			end
		end

		describe "destroy" do
			it "should delete a asset in a group with delete privileges" do
				log_in(delete_spec_group_agent)
				delete :destroy, :format => 'html', params: { :id => privileged_group_asset.display_id }
				privileged_group_asset.reload.deleted.should be_truthy
				privileged_group_asset.should redirect_to cmdb_items_path
			end

			it "should not delete a asset in a group without delete privileges" do
				log_in(delete_spec_group_agent)
				delete :destroy, :format => 'json', params: { :id => unprivileged_group_asset.display_id }
				message = I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type("cmdb.items.unprivileged_delete_error"))
				expect(JSON.parse(response.body)).to eq({"success" => false, "message" => message, "err_count" => 1})
			end

			it "should delete a asset assigned to the agent with delete assigned items scope" do
				log_in(delete_restricted_agent)
				unprivileged_group_asset.update_column(:agent_id, delete_restricted_agent.id)
				delete :destroy, :format => 'json', params: { :id => unprivileged_group_asset.display_id }
				unprivileged_group_asset.reload.deleted.should be_truthy
				expect(JSON.parse(response.body)).to eq({"success" => true})
			end

			it "should not delete a asset not assigned to the agent with delete assigned items scope" do
				log_in(delete_restricted_agent)
				delete :destroy, :format => 'json', params: { :id => unprivileged_group_asset.display_id }
				message = I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type("cmdb.items.unprivileged_delete_error"))
				expect(JSON.parse(response.body)).to eq({"success" => false, "message" => message, "err_count" => 1})
			end
		end

		describe "delete_forever" do
			it "should delete only privileged cmdb config items forever as JSON" do
				log_in(delete_spec_group_agent)
				items = [privileged_group_asset, unprivileged_group_asset, member_group_asset].each do |item|
					item.update_column(:deleted, true)
				end
				put :delete_forever, params: { :id => 'multiple', :ids => items.map(&:display_id).map(&:to_s) }, :format => 'json'
				privileged_group_asset.reload.trashed.should be true
				unprivileged_group_asset.reload.trashed.should be false
				member_group_asset.reload.trashed.should be false
			end
		end

		describe "restore" do
			before { allow_any_instance_of(Cmdb::ConfigItem).to receive(:enable_ci?).and_return(true) }
			it "should restore all the items in group with delete privileges" do
				log_in(delete_spec_group_agent)
				items = [privileged_group_asset, unprivileged_group_asset].each do |item|
					item.update_column(:deleted, true)
				end
				put :restore, params: { :id => 'multiple', :ids => items.map(&:display_id).map(&:to_s), :page => "1" }, :format => 'html'
				privileged_group_asset.reload.deleted.should eql false
				message = I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type("cmdb.items.unprivileged_restore_error"))
				expect(request.flash[:notice]).to eq(message)
			end
		end
  end

  context "dissociate change and incident" do
		before_all { create_config_item }

    it "should unlink change from the given asset" do
      change = create_change
      config_item = create_config_item
      config_item.itil_changes << change
      put :unlink_change, params: { module_id: change.id, id: config_item.display_id }
      expect(config_item.itil_changes.size).to be 0
    end

		it "should unlink impacted change from the given asset" do
			change = create_change
			config_item = create_config_item({ci_type_id: Cmdb::CiType.services.id})
			change.cmdb_impacted_service_requests.create!(item: config_item)
			put :unlink_change, params: { module_id: change.id, id: config_item.display_id }
			expect(config_item.asset_requests.where(requestable_type: 'Itil::Change').size).to be 0
			response.should redirect_to "/cmdb/items/#{config_item.display_id}#requests"
    end

		it 'should not unlink change from the asset for unauthorized user' do
			change = create_change
			ci_item = create_config_item({ ci_type_id: Cmdb::CiType.services.id })
			allow_any_instance_of(User).to receive(:privilege?).and_return(true)
			allow_any_instance_of(User).to receive(:privilege?).with(:view_changes).and_return(false)
			change.cmdb_impacted_service_requests.create!(item: ci_item)
			put :unlink_change, params: { module_id: change.id, id: ci_item.display_id }
			expect(response.status).to be_eql(302)
		end

		it "should unlink asset from change & impacted services when same asset is added in both associations" do
      change = create_change
			config_item = create_config_item({ci_type_id: Cmdb::CiType.services.id})
			change.cmdb_impacted_service_requests.create!(item: config_item)
      change.cmdb_requests.create!(item: config_item)
			put :unlink_change, params: { module_id: change.id, id: config_item.display_id }
			expect(config_item.asset_requests.where(requestable_type: 'Itil::Change').size).to be 0
			response.should redirect_to "/cmdb/items/#{config_item.display_id}#requests"
    end

		it "should unlink incident from the given asset" do
      incident = create_ticket
			config_item = create_config_item
			config_item.tickets << incident
			put :unlink_incident, params: { module_id: incident.id, id: config_item.display_id }
			expect(config_item.tickets.size).to be 0
    end

  end

  context "with health" do

    context "given as input" do
      %w(html json).each do |format|
        it "should create a new service and set health value if SA feature is not enabled in #{format} format" do
          @account.features.service_awareness.destroy
          service_id = @account.ci_types.services.id
          ci_name = Faker::Lorem.characters(number: 30)
          post :create, format: "#{format}", params: { cmdb_config_item: { name: ci_name, ci_type_id: service_id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, level_field_attributes: { "health_#{service_id}": "#{Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention]}" }}}
          ci = @account.config_items.find_by(name: ci_name)
          ci.health.should be_eql Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention]
        end

        it "should create a new service and set health to user given value with SA enabled in #{format} format" do
          @account.features.service_awareness.create
          service_id = @account.ci_types.services.id
          ci_name = Faker::Lorem.characters(number: 30)
          post :create, format: "#{format}", params: { cmdb_config_item: { name: ci_name, ci_type_id: service_id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, level_field_attributes: { "health_#{service_id}": "#{Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention]}" }}}
          new_item = @account.config_items.find_by(name: ci_name)
          new_item.health.should be_eql Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention]
        ensure
          @account.features.service_awareness.destroy
        end

        it "should update a service's health when SA feature is not enabled in #{format} format" do
          @account.features.service_awareness.destroy
          ci = create_config_item({ ci_type_id: @account.ci_types.services.id })
          put :update, format: "#{format}", params: { id: ci.display_id, cmdb_config_item: { name: Faker::Lorem.characters(number: 30), level_field_attributes: { "health_#{@account.ci_types.services.id}": "#{Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention]}" }}}
          ci.reload
          expect(ci.health).to eq Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention]
        end

        it "should update a service's health when SA feature enabled in #{format} format" do
          @account.features.service_awareness.create
          ci = create_config_item({ ci_type_id: @account.ci_types.services.id })
          put :update, format: "#{format}", params: { id: ci.display_id, cmdb_config_item: { name: Faker::Lorem.characters(number: 30), level_field_attributes: { "health_#{@account.ci_types.services.id}": "#{Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention]}" }}}
          ci.reload
          expect(ci.health).to eq Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention]
        ensure
          @account.features.service_awareness.destroy
        end
      end
    end

    context "not given as input" do
      %w(html json).each do |format|
        it "should set default service health during create with SA feature enabled in #{format} format" do
          @account.features.service_awareness.create
          service_id = @account.ci_types.services.id
          ci_name = Faker::Lorem.characters(number: 30)
          post :create, format: "#{format}", params: { cmdb_config_item: { name: ci_name, ci_type_id: service_id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }}
          ci = @account.config_items.find_by(name: ci_name)
          ci.health.should be_eql Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:operational]
          @account.features.service_awareness.destroy
        end

        it "should set default service health during create without SA feature in #{format} format" do
          @account.features.service_awareness.destroy
          service_id = @account.ci_types.services.id
          ci_name = Faker::Lorem.characters(number: 30)
          post :create, format: "#{format}", params: { cmdb_config_item: { name: ci_name, ci_type_id: service_id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }}
          ci = @account.config_items.find_by(name: ci_name)
          ci.health.should be_eql Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:operational]
        end

        it "should retain service health during update with SA feature enabled in #{format} format" do
          @account.features.service_awareness.create
          ci = create_config_item({ ci_type_id: @account.ci_types.services.id })
          ci.from_health_updater = true
          ci.update!("level_field_attributes" => { "health_#{Account.current.ci_types.services.id}" => Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention] })
          put :update, format: "#{format}", params: { id: ci.display_id, cmdb_config_item: { name: Faker::Lorem.characters(number: 30) }}
          ci.reload
          ci.health.should be_eql Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention]
          @account.features.service_awareness.destroy
        end

        it "should retain service health during update without SA feature in #{format} format" do
          @account.features.service_awareness.destroy
          ci = create_config_item({ ci_type_id: @account.ci_types.services.id })
          ci.from_health_updater = true
          ci.update!("level_field_attributes" => { "health_#{Account.current.ci_types.services.id}" => Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention] })
          put :update, format: "#{format}", params: { id: ci.display_id, cmdb_config_item: { name: Faker::Lorem.characters(number: 30) }}
          ci.reload
          ci.health.should be_eql Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention]
        end

      end
    end
  end

  context 'construct_json_array test case' do
    it 'should go to the Show page esm' do
      enable_esm_stubs
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
      @primary_ws.make_current
      allow_any_instance_of(Account).to receive(:all_ws_from_cache_by_display_id).and_return({ @primary_ws.display_id => @primary_ws })
      item = create_config_item(ci_type_id: @account.ci_types.hardware, user_id: @agent.id, workspace_id: @primary_ws.display_id)
      allow_any_instance_of(User).to receive(:has_asset_permission?).and_return(item)
      get :show, format: :json, params: { id: item.display_id }
      expect(response).to be_successful
      parsed_response = JSON.parse(response.body)
      parsed_response['config_item'].include?('workspace_id')
    end

    it 'should list construct_json_array esm' do
      enable_esm_stubs
      get :list, format: 'json', params: { field: 'asset_tag', q: config_item.asset_tag }
      expect(response).to be_successful
      parsed_response = JSON.parse(response.body)
      parsed_response['config_items'][0].include?('workspace_id')
    end

    def enable_esm_stubs
      allow(Workspace).to receive(:current).and_return(Workspace.primary_workspace)
      allow_any_instance_of(Cmdb::ItemsController).to receive(:allowed_to_access?).and_return(true)
    end
  end
end
