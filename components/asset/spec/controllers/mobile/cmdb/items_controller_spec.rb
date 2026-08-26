require_relative '../../../spec_helper'
 describe Mobile::Cmdb::ItemsController do
	 include Cmdb::CmdbTestHelper
   include Cmdb::ProductHelper
	 include GroupHelper
	 include RolesHelper
	 include Cmdb::RedisClearHelper
	setup :activate_authlogic

  before do
		remove_total_asset_key(@account)
		@account.reload
		login_admin
	end

	let(:config_item) { create_config_item }
	let(:hardware) { create_config_item(:ci_type_id => @account.ci_types.hardware) }
	let(:other) { create_config_item(:ci_type_id => @account.ci_types.cloud) }

	after(:each) do
		config_item.destroy
		hardware.destroy
		other.destroy
	end

	describe '#main_properties' do 
		
		it "should get main_properties as json" do
			get :main_properties, :format => 'json', params: { id: config_item.display_id }
			expect(response).to be_successful
			expect(response.content_type).to eq "application/json; charset=utf-8"
		end
	end	

	describe '#asset_tag_search' do 

		it "should respond with config_item having the searched asset_tag" do
			get :asset_tag_search, :format => 'json', params: { assetTag: hardware.asset_tag }
			result = JSON.parse(response.body)
			expect(response.content_type).to eq "application/json; charset=utf-8"
			expect(result['ci_type_id']).to eq hardware.ci_type.id
		end

		##### check for 1 and 0 in audit ####

		it "should respond with hardware ci_type when config_item is blank" do 
			get :asset_tag_search, :format => 'json', params: { assetTag: 'ASSET' }
			expect(response.content_type).to eq "application/json; charset=utf-8"
			expect(JSON.parse(response.body)['ci_type_id']).to eq hardware.ci_type_id
		end

		it "should assign audit_date_updated to 1 for hardware ci_type" do
			get :asset_tag_search, :format => 'json', params: {assetTag: hardware.asset_tag  }
			result = JSON.parse(response.body)
			expect(response.content_type).to eq "application/json; charset=utf-8"
			expect(result['ci_type_id']).to eq hardware.ci_type.id
			expect(result['audit_date_updated']).to eq 1
		end

		it "should assign audit_date_updated to 0 for ci_types that are not hardware" do 
			#software.ci_type.ref_id =  Catalog::ItemConstants::DEFAULT_CATEGORY[:software]
			get :asset_tag_search, :format => 'json', params: { assetTag: other.asset_tag }
			expect(response.content_type).to eq "application/json; charset=utf-8"
			expect(JSON.parse(response.body)['audit_date_updated']).to eq 0

		end 

	#Negative
		it "should show error message when assetTag is blank" do 
			get :asset_tag_search, :format => 'json', params: { assetTag: nil }
			result = JSON.parse(response.body)
			expect(result['message']).to eq 'Asset Tag is Empty'
			expect(result['status']).to eq 'error'
		end
	end

	describe '#ci_types' do 
		it "should respond with json" do 
			get :ci_types, :format => 'json'
			expect(response.content_type).to eq "application/json; charset=utf-8"
		end 
	end

	describe '#item_ci_type_fields' do 
		it "should respond with json" do
			get :item_ci_type_fields, :format => 'json', params: { id: config_item.display_id  }
			expect(response.content_type).to eq "application/json; charset=utf-8"
			expect(JSON.parse(response.body)['display_id']).to eq config_item.display_id
		end
	end 

	describe '#ci_type_fields' do 

		it "should respond with json" do 
			get :ci_type_fields, :format => 'json', params: { ci_type_id: config_item.ci_type.id }
			expect(response.content_type).to eq "application/json; charset=utf-8"
		end

		it "should provide empty array in response when params is not given" do 
			get :ci_type_fields, :format => 'json'
			expect(response.body).to eq "{}"
		end

    it 'should list health field for services ci type' do
      get :ci_type_fields, format: 'json', params: { ci_type_id: @account.ci_types.services.id }
      resp = JSON.parse(response.body)
      services_fields = resp['ci_type_fields'].first['fields']
      health_field = services_fields.detect { |field| field['field_type'] == 'default_health' }
      expect(health_field['editable']).to eq(false)
      expect(health_field['field_value']).to eq(Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:operational])
      expect(health_field['choices']).to eq(Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_KEY.map { |k, v| [I18n.t("ci_type_fields.health.#{v}"), k] })
    end

    it 'should list all field as editable for non-services type' do
      get :ci_type_fields, format: 'json', params: { ci_type_id: @account.ci_types.hardware.id }
      expect(@response.body.scan(/"editable":true/).count).to eq(@account.ci_types.hardware.ci_type_fields.count)
    end

	end

	describe '#scope' do

		before do
			@account.reload
			@new_group = create_group(@account)
			@group_asset_role = create_role({name: Faker::Name.name, privilege_list: ["manage_ci", "0", "view_ci", "", "edit_note_own", "0", "0", "0"]})
			group_role_arr = [{ role_id: @group_asset_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
			@group_agent = add_agent(@account, {:name => Faker::Name.name,
                        :email => Faker::Internet.email,
                        :active => true,
                        :role => SpecConstants::DEFAULT_USER_ROLE,
                        :agent => 1,
                        :ticket_permission => 1,
                        user_roles_attributes: group_role_arr,
                        :group_id => @new_group.id })
		end

		it "should restrict from searching asset_tag" do
			log_in(@group_agent)
			temp_group = create_group(@account)
			asset_tag = "MANUAL_ASSET_TAG_#{Time.now.strftime("%H_%M_%s")}"
			group_config_item = create_config_item({group_id: temp_group.id, :asset_tag => "#{asset_tag}", location_id: @account.cmdb_locations.first.id})
			get :asset_tag_search, :format => 'json', params: { assetTag: group_config_item.asset_tag }
			result = JSON.parse(response.body)
			expect(response.content_type).to eq "application/json; charset=utf-8"
			flash = I18n.t(:'flash.general.access_denied')
			expect(response.body).to match /#{flash}/
		end

		it "should respond with group id in json" do
			log_in(@group_agent)
			asset_tag = "MANUAL_ASSET_TAG_#{Time.now.strftime("%H_%M_%s")}"
			group_config_item = create_config_item({group_id: @new_group.id, :asset_tag => "#{asset_tag}", location_id: @account.cmdb_locations.first.id})
			get :item_ci_type_fields, :format => 'json', params: { id: group_config_item.display_id }
			expect(response.content_type).to eq "application/json; charset=utf-8"
		end

		it "should restrict from getting ci type fields" do
			log_in(@group_agent)
			temp_group = create_group(@account)
			asset_tag = "MANUAL_ASSET_TAG_#{Time.now.strftime("%H_%M_%s")}"
			group_config_item = create_config_item({group_id: temp_group.id, :asset_tag => "#{asset_tag}", location_id: @account.cmdb_locations.first.id})
			get :item_ci_type_fields, :format => 'json', params: { id: group_config_item.display_id }
			result = JSON.parse(response.body)
			expect(response.content_type).to eq "application/json; charset=utf-8"
			flash = I18n.t(:'flash.general.access_denied')
			expect(response.body).to match /#{flash}/
		end

    it 'should list health field as not editable with default choices for services ci' do
      services_id = @account.ci_types.services.id
      config_item = create_config_item(ci_type_id: services_id)
      get :item_ci_type_fields, format: 'json', params: { id: config_item.display_id }
      resp = JSON.parse(response.body)
      services_fields = resp['ci_type_fields'].detect { |type|  type['id'] == services_id }['fields']
      health_field = services_fields.select { |field| field['field_type'] == 'default_health' }.first
      expect(health_field['editable']).to eq(false)
      expect(health_field['field_value']).to eq(Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:operational])
      expect(health_field['choices']).to eq(Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_KEY.map { |k, v| [I18n.t("ci_type_fields.health.#{v}"), k] })
    end

    it 'should list all field as editable for non-services type' do
      cust_field = @account.ci_types.cloud.ci_type_fields.create({ name: "Cloud_field_#{(Time.now.to_f * 100).to_i.to_s}", label: 'sample field', field_type: 'default_text'})
      config_item = create_config_item(ci_type_id: @account.ci_types.cloud.id)
      get :item_ci_type_fields, format: 'json', params: { id: config_item.display_id }
      expect(@response.body.scan(/"editable":true/).count).to eq(@account.ci_types.cloud.ci_type_fields.count)
    ensure
      cust_field&.destroy
    end
	end
	
end
