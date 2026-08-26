require_relative '../../spec_helper'

describe Cmdb::AdUserFieldMappingsController do
	include Cmdb::DiscoveryHelper
	include Cmdb::AdUserFieldMappingsHelper
  include Cmdb::CmdbTestHelper

	setup :activate_authlogic

	before do
		@account.reload
		login_admin
	end

  describe "feature access gating for ad user sync" do
    before do
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
    end

    context "when ERM flag is disabled" do
      before do
        allow_any_instance_of(Account).to receive(:ad_user_sync_for_advanced_itam?).and_return(false)
      end

      it "allows new when cmdb is enabled" do
        allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(true)

        get :new, format: 'html'

        expect(response).to be_successful
        expect(response).to render_template("cmdb/ad_user_field_mappings/new")
      end

      it "denies new when cmdb is disabled even if HAM is enabled" do
        allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(false)

        get :new, format: 'html'

        expect(response).to be_successful
        expect(response).to render_template("errors/non_covered_feature")
      end
    end

    context "when ERM flag is enabled" do
      before do
        allow_any_instance_of(Account).to receive(:ad_user_sync_for_advanced_itam?).and_return(true)
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
      end

      it "allows edit when HAM is enabled", testId: %w(61824547 61824545 61824546) do
        allow_any_instance_of(Account).to receive(:features_included?).with(:hardware_asset_management).and_return(true)
        mapping = create_new_user_field_mapping

        get :edit, params: { id: mapping.id }, format: 'html'

        expect(response).to be_successful
        expect(response).to render_template("cmdb/ad_user_field_mappings/edit")
      end

      it "denies edit when HAM is disabled even if cmdb is enabled" do
        allow_any_instance_of(Account).to receive(:features_included?).with(:hardware_asset_management).and_return(false)
        mapping = create_new_user_field_mapping

        get :edit, params: { id: mapping.id }, format: 'html'

        expect(response).to be_successful
        expect(response).to render_template("errors/non_covered_feature")
      end

      it "denies new for non admin user even when HAM is enabled", testId: '61824550' do
        allow_any_instance_of(Account).to receive(:features_included?).with(:hardware_asset_management).and_return(true)
        non_admin_user = add_new_user(@account)
        log_in(non_admin_user)

        get :new, format: 'html'

        expect(response).to have_http_status(:found)
        expect(response).not_to render_template("cmdb/ad_user_field_mappings/new")
        expect(flash[:notice]).to eq(I18n.t('flash.general.access_denied'))
      end

      context "integration tests scenarios" do
        before do
          allow_any_instance_of(Account).to receive(:features_included?).with(:hardware_asset_management).and_return(true)
        end

        it "updates an existing mapping and saves the updated configuration correctly", testId: '61824548' do
          mapping = create_new_user_field_mapping
          update_params = get_params(mapping.id)
          update_params["cmdb_ad_user_field_mapping"]["name"] = Faker::Lorem.characters(number: 30)
          update_params["cmdb_ad_user_field_mapping"]["fields_map"]["department"] = "department_name"

          post :update, params: update_params

          expect(response).to redirect_to(action: 'index')
          mapping.reload
          expect(mapping.name).to eq(update_params["cmdb_ad_user_field_mapping"]["name"])
          expect(mapping.fields_map["department"]).to eq("department_name")
        end

        it "allows administrator to remove an existing field mapping", testId: '61824549' do
          mapping = create_new_user_field_mapping

          delete :destroy, params: { id: mapping.id }

          expect(response).to redirect_to(action: 'index')
          expect(@account.ad_user_field_mappings.find_by(id: mapping.id)).to be_nil
        end

        it 'save field mappings when same AD field is set to more than one user fields', testId: %w(61824552 61824551 61824544) do
          create_params = get_params
          create_params["cmdb_ad_user_field_mapping"]["fields_map"]["employee_id"] = "employeeId"
          create_params["cmdb_ad_user_field_mapping"]["fields_map"]["service_code"] = "employeeId"

          post :create, params: create_params

          response.should redirect_to action: 'index'
        end
      end
    end
  end

	before_all do
		@name = Faker::Lorem.characters(number: 30)
		@department = "department"
	end

	describe "#new" do

		it "should go to the New page" do
			get :new, :format => 'html'
			expect(response).to be_successful
			assigns["ad_user_field_mapping"].name.should be nil
			response.should render_template "cmdb/ad_user_field_mappings/new"
			Cmdb::Constants::AD_USER_ATTRIBUTES.each do |att|
				expect(response.body).to include (att)
			end
		end

	end

	describe "create" do
			
		before do
			@account.reload
			@create_params = get_params
		end

		it "should render new page in case of invalid data" do
			params = @create_params
			params["cmdb_ad_user_field_mapping"]["name"] = ""
			post :create, params: params
			@account.ad_user_field_mappings.find_by(name: @name).should be nil
			response.should render_template "cmdb/ad_user_field_mappings/new"
		end

		it "should add a new user field mapping when data is valid" do
			post :create, params: @create_params
			check_ad_user_field_mapping(@name,@department)
			response.should redirect_to :action => 'index'
		end

	end

	describe "edit and update" do

		before do
			@ad_user_field_mapping = create_new_user_field_mapping
		end

		describe "during edit" do

			it "should go to the edit of the corresponding user field mapping" do
				get :edit, params: { :id => @ad_user_field_mapping.id }
				expect(response).to be_successful
				response.body.should =~ /#{@ad_user_field_mapping.name}/
				assigns["ad_user_field_mapping"].fields_map["department"].eql? @department
				response.should render_template "cmdb/ad_user_field_mappings/edit"
			end
	
		end

		describe "during update" do

			it "should update when data is valid" do
				update_params = get_params(@ad_user_field_mapping.id)
				update_params["cmdb_ad_user_field_mapping"]["name"] = Faker::Lorem.characters(number: 30)
				update_params["cmdb_ad_user_field_mapping"]["fields_map"]["department"] = "department_name"
				post :update, params: update_params
				check_ad_user_field_mapping(update_params['cmdb_ad_user_field_mapping']['name'],update_params['cmdb_ad_user_field_mapping']['fields_map']['department'])
				response.should redirect_to :action => 'index'
			end

			it "should render edit page when data is invalid" do
				update_params = get_params(@ad_user_field_mapping.id)
				update_params["cmdb_ad_user_field_mapping"]["name"] = nil
				post :update, params: update_params
				response.should render_template "cmdb/ad_user_field_mappings/edit"
			end

			it 'should capture in rescue when params are invalid' do
				post :update, params: {:id => @ad_user_field_mapping.id, :cmdb_ad_user_field_mapping => 'invalid'}
				response.should render_template "cmdb/ad_user_field_mappings/edit"
			end
	
		end 

	end

	describe "destroy" do

		before do
			@ad_user_field_mapping = create_new_user_field_mapping
		end

		it "should give error message if there is probe associated to the user field mapping" do
			probe = get_probe
			probe.update_attribute(:ad_user_field_mapping_id, @ad_user_field_mapping.id)
			delete :destroy, params: { :id => @ad_user_field_mapping.id }
			flash[:notice].should eql "This is associated with probe(s), so could not delete"
			response.should render_template "cmdb/ad_user_field_mappings/index"
			probe.destroy
		end

		it "destroy the user field mapping" do
			delete :destroy, params: { :id => @ad_user_field_mapping.id }
			@account.ad_user_field_mappings.find_by(name: @ad_user_field_mapping.name).should be nil
			response.should redirect_to :action => 'index'
		end
		
	end

end	
