require_relative '../../spec_helper'

describe Cmdb::CiTypesController do
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
	include Cmdb::RedisClearHelper
	include ConfigHelper

	setup :activate_authlogic

	before do
		remove_total_asset_key(@account)
		@account.reload
		login_admin 
	end

	let(:ci_type) { create_ci_type( {:parent_ci_type => 3, :ancestry => 3, :ancestry_depth => 1} ) }

	before_all do
		@account.ci_types.where({ :is_default => false}).each do |typ| typ.destroy end		
	end

	after(:each) do 
		ci_type.destroy
	end 

	describe "#index" do

		it "should go to the Index page as HTML" do
			get :index, :format => 'html'
			expect(response).to be_successful
			response.should render_template "cmdb/ci_types/index"
			@account.ci_types.each do |ci_type|
				response.body.should =~ /#{ci_type.label}/
			end
		end

		it "should go to the Index page as JSON" do
			get :index, :format => 'json'
			expect(response).to be_successful
			@account.ci_types.each do |ci_type|
				response.body.should =~ /#{ci_type.label}/
			end
		end

	end

	describe "#show" do

		it "should go to the Show page" do
			2.times { create_ci_type_field(:ci_type_id => ci_type.id) }
			get :show, :format => 'json', params: { :id => ci_type.id }
			expect(response).to be_successful
			ci_type.ci_type_fields.each do |field|
				response.body.should =~ /#{field.label}/
			end
		end

	end

	describe "#new" do

		it "should go to the New page" do
			get :new, :format => 'html'
			expect(response).to be_successful
			response.should render_template "cmdb/ci_types/_form"
		end

	end

	describe "#create" do

		it "should create a New CI Type" do
			label = "#{Faker::Lorem.characters(number: 30)}"
			post :create, :format => 'html', params: { :cmdb_ci_type => { :label => label,
																:description => "#{Faker::Lorem.sentence(word_count: 3)}",
																:parent_id => 3
															   } }
			new_ci_type = @account.ci_types.find_by(label: label)
			new_ci_type.should be_an_instance_of Cmdb::CiType
			msg = label + " was successfully created."
			flash[:notice].should =~ /#{msg}/
			response.should redirect_to edit_cmdb_ci_type_field_path(new_ci_type)
		end

		it "should not create a New CI Type" do
			post :create, :format => 'html', params: { :cmdb_ci_type => { :label => ci_type.label,
																:description => "#{Faker::Lorem.sentence(word_count: 3)}",
																:parent_id => 3
															   } }
			assigns[:citype].new_record?.should be true
			response.should redirect_to cmdb_ci_types_path
		end

		it "should create a New CI type at root level" do
			label = "#{Faker::Lorem.characters(number: 30)}"
			post :create, :format => 'html', params: { :cmdb_ci_type => { :label => label,
																:description => "#{Faker::Lorem.sentence(word_count: 3)}",
																:parent_id => nil
															   } }
			new_ci_type = @account.ci_types.find_by(label: label)
			new_ci_type.should be_an_instance_of Cmdb::CiType
			msg = label + " was successfully created."
			flash[:notice].should =~ /#{msg}/
			response.should redirect_to edit_cmdb_ci_type_field_path(new_ci_type)
		end

		it "should not create more than 5 CI type at root level" do
			custom_types = @account.ci_types.where('parent_ci_type is NULL and is_default = false')
			(5 - custom_types.count).times { create_ci_type( {:parent_ci_type => nil, :ancestry => nil, :ancestry_depth => 0} ) }
			label = "#{Faker::Lorem.characters(number: 30)}"
			post :create, :format => 'html', params: { :cmdb_ci_type => { :label => label,
																:description => "#{Faker::Lorem.sentence(word_count: 3)}",
																:parent_id => nil
															   } }
			err_msg = I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type('cmdb.ci_type.custom_limit_exceeded'))
			flash[:error].include?(err_msg).should be_truthy
			response.should redirect_to cmdb_ci_types_path
		end

		it "should create a New CI Type with valid accounts when invalid params(account_id) are sent" do
			label = "#{Faker::Lorem.characters(number: 30)}"
			post :create, format: 'html', params: { cmdb_ci_type: { label: label,
																description: "#{Faker::Lorem.sentence(word_count: 3)}",
																parent_id: nil,
																account_id: @account.id + 1 } }
			new_ci_type = @account.ci_types.find_by(label: label)
			new_ci_type.should be_an_instance_of Cmdb::CiType
			new_ci_type.account_id.should be_eql(@account.id)
		end
	end

	describe "#update" do

		it "should Update a CI Type" do
			put :update, :format => 'json', params: { :id => ci_type.id, :cmdb_ci_type => { :label => "Edited Name", :description => "Edited Description" } }
			expect(response).to be_successful
			ci_type.reload.label.should be_eql("Edited Name")
		end

		it "should not Update a CI Type with account id when invalid params(account_id) are sent" do
			label = Faker::Name.name
			put :update, format: 'json', params: { id: ci_type.id, cmdb_ci_type: { label: label, description: "Edited Description", account_id: @account.id + 1 } }
			expect(response).to be_successful
			ci_type.reload.account_id.should be_eql(@account.id)
		end

		it "should not Update a CI Type" do
			put :update, :format => 'json', params: { :id => ci_type.id, :cmdb_ci_type => { :label => "", :description => "Edited Description" } }
			expect(response).to be_successful
			response.body.should =~ /false/
		end

		it "should not Update a CI Type when it is disabled" do
			ci_type.update(disabled: true)
			put :update, format: 'json', params: { id: ci_type.id, cmdb_ci_type: { label: "Edited Name", description: "Edited Description" } }
			response.should be_not_found
			response.body.should =~ /Record Not Found/
		end

	end

	describe "#delete" do

		it "should delete a CI Type as HTML" do
			delete :destroy, :format => 'html', params: { :id => ci_type.id }
			msg = ci_type.label + " was successfully deleted"
			flash[:notice].should =~ /#{msg}/
			@account.ci_types.find_by(id: ci_type.id).should be nil
			response.should redirect_to cmdb_ci_types_path
		end

		it "should delete a CI Type as JSON" do
			delete :destroy, :format => 'json', params: { :id => ci_type.id }
			expect(response).to be_successful
			response.body.should =~ /true/
		end

		it "should not delete a CI Type as HTML" do
			create_config_item(:ci_type_id => ci_type.id)
			delete :destroy, :format => 'html', params: { :id => ci_type.id }
			msg = "Cannot delete"
			flash[:notice].to_s.should =~ /#{msg}/
			@account.ci_types.where(id: ci_type.id).count.should be 1
			response.should redirect_to edit_cmdb_ci_type_field_path(ci_type)
		end

		it "should not delete a CI Type as JSON" do
			create_config_item(:ci_type_id => ci_type.id)
			delete :destroy, :format => 'json', params: { :id => ci_type.id }
			expect(response).to be_successful
			response.body.should =~ /false/
		end

	end

	describe "#disable" do 

		before_all do
			@account.ci_types.where({ :is_default => false}).each do |typ| typ.destroy end		
		end 

		it "should not disable when associations are present" do
			create_config_item(:ci_type_id => ci_type.id)
			put :disable, :format => 'html', params: { :id => ci_type.id }
			expect(response).to be_successful
			ci_type.reload.disabled.should eql false
			response.body.should =~ /false/
		end 
		
		it "should not disable when parent CI type is disabled" do 
			ci_params = {:parent_ci_type => 3, :ancestry => 3, :ancestry_depth => 1}
			new_ci_type = create_ci_type(ci_params)
			@account.ci_types.hardware.update_attribute(:disabled, true)
			put :disable, :format => 'html', params: { :id => new_ci_type.id }
			expect(response).to be_successful
			new_ci_type.reload.disabled.should eql false
			response.body.should =~ /false/
			@account.ci_types.hardware.update_attribute(:disabled, false)
		end 

		it "should not disable the only enabled ci type" do
			label = "#{Faker::Lorem.characters(number: 30)}"
			post :create, :format => 'html', params: { :cmdb_ci_type => { :label => label,
																:parent_id => nil
															   } }
			new_ci_type = @account.ci_types.find_by(label: label)
			disable_all_other_types(new_ci_type.id)
			put :disable, :format => 'html', params: { :id => new_ci_type.id }
			expect(response).to be_successful
			new_ci_type.reload.disabled.should eql false
			response.body.should =~ /false/
			enable_ci_types 
		end 
		
		it "should disable a CI type" do
			put :disable, :format => 'html', params: { :id => ci_type.id }
			expect(response).to be_successful
			ci_type.reload.disabled.should eql true
			response.body.should =~ /disabled successfully/
		end 

	end 

	describe	"#asset association fields" do
		let(:fields) { ['name', 'department_name', create_ci_type_field(ci_type_id: ci_type.id).id] }

		it "should disable a CI type and remove the configured asset association for ticket " do
			config = create_asset_association_config('ticket', fields).config[:asset_association_fields]
			type_field_id = config.map { |f| f[:type_field_id] }.compact
			put :disable, format: 'html', params: { id: ci_type.id }
			expect(response).to be_successful
			ci_type.reload.disabled.should eql true
			@account.configs.ticket_asset_fields.config[:asset_association_fields].select { |f| type_field_id.include?f[:type_field_id] }.should eql []
		end

		it "should disable a CI type and remove the configured asset association for change " do
			fields = ['name', 'department_name', create_ci_type_field(ci_type_id: ci_type.id).id]
			config = create_asset_association_config('change', fields).config[:asset_association_fields]
			type_field_id = config.map { |f| f[:type_field_id] }.compact
			put :disable, format: 'html', params: { id: ci_type.id }
			expect(response).to be_successful
			ci_type.reload.disabled.should eql true
			@account.configs.change_asset_fields.config[:asset_association_fields].select { |f| type_field_id.include?f[:type_field_id] }.should eql []
		end

		it "should delete a CI Type and remove the configured asset association" do
			config = create_asset_association_config('change', fields).config[:asset_association_fields]
			type_field_id = config.map { |f| f[:type_field_id] }.compact
			delete :destroy, format: 'html', params: { id: ci_type.id }
			msg = ci_type.label + " was successfully deleted"
			flash[:notice].should =~ /#{msg}/
			@account.ci_types.find_by(id: ci_type.id).should be nil
			@account.configs.change_asset_fields.config[:asset_association_fields].select { |f| type_field_id.include?f[:type_field_id] }.should eql []
		end
	end

	describe "#enable" do 

		after(:each) do 
			@account.ci_types.hardware.update_attribute(:disabled, false)		
		end 

		it "should not enable the CI type if parent is disabled" do 
			ci_params = {:parent_ci_type => 3, :ancestry => 3, :ancestry_depth => 1}
			new_ci_type = create_ci_type(ci_params)
			@account.ci_types.hardware.update_attribute(:disabled, true)		
			put :enable, :format => 'html', params: { :id => new_ci_type.id }
			new_ci_type.reload.disabled.should eql false
			expect(response).to be_successful
			response.body.should =~ /false/
		end 

		it "should enable the CI type" do 
			ci_type.update_attribute(:disabled, true)
			put :enable, :format => 'html', params: { :id => ci_type.id	}
			ci_type.reload.disabled.should eql false
			expect(response).to be_successful
			response.body.should =~ /enabled successfully/
		end 

	end 

end
