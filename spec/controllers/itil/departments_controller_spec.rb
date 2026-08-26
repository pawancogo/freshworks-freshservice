require 'spec_helper'

#widget format in create error method is dead code

describe Itil::DepartmentsController do
  include Itil::ItilModuleHelper
	include DepartmentsTestHelper
  include DepartmentFieldsHelper
  include Itil::AnnouncementHelper
  include APIAuthHelper

	setup :activate_authlogic

	let(:department) { create_itil_department }
	let(:user) { add_new_user(@account) }
	let(:deactivated_user) { add_new_user(@account, { deleted: true } ) }

	before(:each) do
		log_in(@agent)
	end
	
	describe 'GET #index' do
		context 'renders index page' do	
			it 'renders in html format' do
				get :index, :format => 'html'
				expect(response).to render_template 'itil/departments/index'
				expect(response.body).to match("#{@account.departments.first.name}")
			end

			it 'renders in json format' do
				get :index, :format => 'json', params: { :page => 1 }
				result = parse_json(response)
				expected = (response.status == 200) && (compare(result.first.keys.sort, APIHelper::DEPARTMENT_ATTRIBS.sort, {}).empty?)
				expect(expected).to be(true)
			end
		end
	end

	describe 'GET #show' do

		context 'renders show page' do
			it 'renders in html format' do
				get :show, params: { id: department.id },:format => 'html'
				expect(response).to render_template 'itil/departments/show'
				expect(response.body).to match("#{department.name}")
			end	

			it 'renders in json format' do
				get :show, params: { id: department.id },:format => 'json'
				expect(response.body).to be_eql department.to_json
			end

			it 'should render names with special characters' do
				begin
					dept_names = ['<>', 'asdf*^*&']
					dept_names.each do |dept_name|
						department = create_itil_department({name: dept_name})
						get :show, params: { id: department.id }, format: 'json'
						parsed_response = JSON.parse(response.body)
						expect(parsed_response["itil_department"]["name"]).to eq(dept_name)
					end
				ensure
					@account.departments.where(name: dept_names.map { |dept_name| html_amp_sanitize(dept_name) }).delete_all
				end
			end
		end
	end

	describe 'GET #user_departments' do
		before_all do
			@dep = @account.departments.map {|d| { :id => d.id, :name => d.name }} 
		end
		
	 	context 'user does not exist' do	
			it 'renders all departments of the account in json'  do 
				get :user_departments, params: { :id => nil }, :format => 'json'
				@dep.insert(0, {:id => "", :name => "..."})
				expect(response.body).to be_eql @dep.to_json		
			end
	 	end

		context 'user exist' do
			context 'user departments does not exist' do
				it 'renders all departments of the account in json' do
					get :user_departments, params: { :id => user.id }, :format => 'json'
					expect(response.body).to be_eql @dep.to_json
				end
			end 	
		
			context 'user departments does exist' do 
				it 'renders user departments of user in json' do
					department.department_users.create!(:user_id => user.id) 
					get :user_departments, params: { :id => user.id }, :format => 'json'
					expect(response.body).to be_eql user.departments.map {|d| { :id => d.id, :name => d.name }}.to_json
				end 
			end
		end
	end

	describe 'POST #add_member' do 
		it 'redirects to show page' do 
			post :add_member, params: { id: department.id, member_id: user.id }
			expect(response).to redirect_to :action => :show
			expect(response.body).to match("redirected")
			user.departments.size.should eql 1
			user.departments.should include department
		end

		it 'should render json to format json input' do
			post :add_member, params: { id: department.id, member_id: user.id }, format: 'json'
			expect(JSON.parse(response.body)["item"].to_json).to be_eql(department.to_json)
		end

		it 'should raise rescue' do 
			post :add_member, params: { id: department.id }
			expect(department.users).to be_empty
			expect(response).to redirect_to :action => :show
		end

		it 'should give members of dept' do
			post :add_member, params: { id: department.id, member_id: user.id }
			get :department_users, params: { id: department.id }, format: 'json'
			JSON.parse(response.body)["users"][0]["user"]["name"].should eql user.name
			JSON.parse(response.body)["users"][0]["user"]["id"].should eql user.id
		end
  end

  describe 'GET #department_users' do
    before do
      department.department_users.create!(user: user)
    end

    context 'when account is in MSP mode', account_mode: :msp do
      context 'when agent has view_department privilege' do
        before do
          role = create_role({privilege_list: [:view_department]})
          ws_info = {
            workspace_info: [
              { workspace_id: Account.current.global_workspace_from_cache.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:admin]  }] }
            ]
          }
          agent = add_test_agent(@account, ws_info)
          log_in(agent)
        end

        it 'lists all department users' do
          get :department_users, params: { id: department.id }, format: 'json'
          expect(response).to have_http_status(:ok)
          expect(parsed_response['users'].size).to eq(1)
          expect(parsed_response['users'][0]['user']['id']).to eq(user.id)
        end
      end

      context 'when agent does not have view_department privilege' do
        before do
          role = create_role({privilege_list: [:manage_department]})
          ws_info = {
            role: role.id,
            workspace_info: [
              { workspace_id: Account.current.global_workspace_from_cache.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:admin]  }] }
            ]
          }
          agent = add_test_agent(@account, ws_info)
          log_in(agent)
        end

        it 'return access denied error' do
          get :department_users, params: { id: department.id }, format: 'json'
          expect(response).to have_http_status(:forbidden) # Updated after v1_api_error_code flag cleanup - now returns 403 instead of 200
          expect(parsed_response).to eq({ 'access_denied' => true })
        end
      end
    end
  end

	describe 'POST #detach_user' do 
		context 'detach user from department' do 	
			it 'renders nothing' do 
				department.department_users.create!(:user_id => user.id)
				post :detach_user, params: { id: department.id, user_id: user.id }
				expect(response.body).to  be_blank
				user.departments.size.should eql 0
			end	
		end		
	end

	describe 'GET #add_department' do 
		it 'renders add_department_form' do 
			get :add_department
			expect(response).to render_template 'itil/departments/_add_department_form'
		end	
	end

	describe 'DELETE #destroy' do 
		it 'redirects to index page with success message' do
			delete :destroy, params: { :id => department.id }
			expect(flash[:notice]).to match("#{department.name} was deleted")
			expect(response).to redirect_to :action => :index
		end

		it 'redirects to index page with error message' do
			department.portal = @account.portals.first
			delete :destroy, params: { :id => department.id }
			expect(flash[:error]).to match("#{department.name} department is associated with a portal and cannot be deleted")
			expect(response).to redirect_to :action => :index
    end

		it 'should enqueue job in sidekiq for department destroy' do
			user1 = FactoryBot.build(:user, email: Faker::Internet.email, name: Faker::Name.name, department_users_attributes: {department_id: department.id}, user_role: nil)
			user1.save
			user2 = FactoryBot.build(:user, email: Faker::Internet.email, name: Faker::Name.name, department_users_attributes: {department_id: department.id}, user_role: nil)
			user2.save
			delete :destroy, params: { id: department.id }
			Sidekiq::Worker.jobs.select do |process_id, thread_id|
				if process_id == Workers::AddRequesterToGroups
          thread_id[0]["args"][0]["user_ids"].eql?([user1.id, user2.id]) && thread_id[0]["args"][0]["action"].eql?("department_destroy")
				end
			end
    end

		it 'delete a department should unassign unresolved items in that department' do
			email_config = @account.email_configs.build({name: 'Test Account', to_email: Faker::Internet.email, reply_email: Faker::Internet.email, active: false, department_id: department.id})
			email_config.save!
			count = FreshPipe.jobs.count
			Sidekiq::Testing.inline! do
				delete :destroy, params: { id: department.id }
			end
			all_items = [email_config]
			all_items.map(&:reload)
			@account.departments.find_by(id: department.id).should be_nil
			expect(all_items.map(&:department_id).uniq).to match_array([nil])
			expect(FreshPipe.jobs.count > count)
    end
	end

	describe 'POST #create' do 
		
		it 'creates a department' do
			begin
        dept_names = [Faker::Lorem.characters(number: 30), 'create name with < >&^%*']
        dept_names.each do |dept_name|
          dept_domain = Faker::Internet.domain_name
          post :create, params: { itil_department: { name: "#{dept_name}",
          description: "#{Faker::Lorem.words(number: 10).join(" ")}",
          head_id: user.id, domain_names: dept_domain } }
          expect(flash[:notice]).to match("created")
          expect(@account.departments.find_by(name: html_amp_sanitize(dept_name))).not_to be_nil
          expect(@account.departments.find_by(name: html_amp_sanitize(dept_name)).reload.department_domains.first.name).to be_eql(dept_domain)
        end
      ensure
        @account.departments.where(name: dept_names.map { |dept_name| html_amp_sanitize(dept_name) }).delete_all
      end
		end

		it 'creates a department with multiple domain names' do
			name = Faker::Lorem.characters(number: 30)
			domain_name1 = Faker::Internet.domain_name
			domain_name2 = Faker::Internet.domain_name
			post :create, params: { itil_department: {name: "#{name}",
											  description: "#{Faker::Lorem.words(number: 10).join(" ")}",
											  head_id: user.id,
											  domain_names: "#{domain_name1},#{domain_name2}"} }
			expect(flash[:notice]).to match("created")
			expect(@account.departments.find_by(name: name)).not_to be_nil
			expect(@account.departments.find_by(name: name).reload.department_domains.find_by(name: domain_name1)).not_to be_nil
			expect(@account.departments.find_by(name: name).reload.department_domains.find_by(name: domain_name2)).not_to be_nil
		end

		it 'creates a department with domain name > 25 chars' do
			name = Faker::Lorem.characters(number: 30)
			post :create, params: { itil_department: {name: "#{name}",
											  description: "#{Faker::Lorem.words(number: 10).join(" ")}",
											  head_id: user.id,
											  domain_names: "domainnamemorethan25characters.co.in"}}
			expect(flash[:notice]).to match("created")
			expect(@account.departments.find_by(name: name)).not_to be_nil
			expect(@account.departments.find_by(name: name).reload.department_domains.first.name).to be_eql("domainnamemorethan25characters.co.in")
		end

		it 'creates a department and responds in json format' do 
			name = Faker::Lorem.characters(number: 30)
			post :create,params: { :itil_department => {:name => "#{name}",
											  :description => "#{Faker::Lorem.words(number: 10).join(" ")}",
											  :head_id => user.id}},:format => "json"
			expect(@account.departments.find_by(name: name)).to_not be nil
			expect(response.body).to match("#{name}")
		end

		it 'on error renders new template for all invalid domains' do
			post :create,params: { itil_department: {name: "#{Faker::Lorem.characters(number: 30)}", 
											  description: "#{Faker::Lorem.words(number: 10).join(" ")}",
											  domain_names: "test,freshworks.com"}}
			existing_domain = @account.reload.department_domains.where(name: "freshworks.com").first
			expect(response).to render_template 'itil/departments/new'
			expect(response.body).to match(I18n.t("department.errors.invalid_domains", invalid_domains: "test")[1..-1])
			expect(response.body).to match(I18n.t("department.errors.existing_domains", domains_list: "#{existing_domain.name}\\(#{existing_domain.department.name}\\)")[1..-1]) if existing_domain
		end

		it 'on error renders new template for some invalid domains' do
			name = Faker::Lorem.characters(number: 30)
			domain_name = Faker::Internet.domain_name
			post :create,params: { itil_department: {name: "#{name}", 
											  description: "#{Faker::Lorem.words(number: 10).join(" ")}",
											  domain_names: "invalid,#{domain_name}"}}
			existing_domain = @account.reload.department_domains.where(name: "freshworks.com").first
			expect(response).to render_template 'itil/departments/new'
			expect(response.body).to match(I18n.t("department.errors.invalid_domains", invalid_domains: "invalid")[1..-1])
			expect(@account.department_domains.find_by(name: domain_name)).to be_nil
		end

		it "should allow domains with one letter in subdomain" do
			name = Faker::Lorem.characters(number: 30)
			domain_name = "#{Faker::Lorem.characters(number: 1)}.#{Faker::Lorem.characters(number: 1)}.in"
			post :create, params: { itil_department: {name: "#{name}",
											  description: "#{Faker::Lorem.words(number: 10).join(" ")}",
											  head_id: user.id,
											  domain_names: domain_name}}
			expect(flash[:notice]).to match("created")
			expect(@account.departments.find_by(name: name)).not_to be_nil
			expect(@account.departments.find_by(name: name).reload.department_domains.first.name).to be_eql(domain_name)
		end

		it 'on error renders new template' do
			post :create,params: { :itil_department => {:name => department.name, 
											  :description => "#{Faker::Lorem.words(number: 10).join(" ")}"}}
			expect(response).to render_template 'itil/departments/new'
			expect(response.body).to match("Name has already been taken")
			expect(@account.departments.where(name: department.name).size).to eql 1	
		end

		it 'on error responds in json' do
			post :create,params: { :itil_department => {:name => department.name, 
											  :description => "#{Faker::Lorem.words(number: 10).join(" ")}"}},:format => "json"
			expect(response.body).to match("false")
			expect(@account.departments.where(name: department.name).size).to eql 1
		end

		it 'creates a department with empty description' do
			name = Faker::Lorem.characters(number: 30)
			post :create, params: { itil_department: {name: "#{name}",
											  description: ""}}
			dept = @account.departments.find_by(name: name)
			expect(dept).to_not be nil
			expect(dept.description).to be_nil
		end

		it 'creates a department without custom fields' do
			name = Faker::Lorem.characters(number: 30)
			post :create, params: { itil_department: { name: "#{name}" } }
			dept = @account.departments.find_by(name: name)
			expect(dept).to_not be nil
		end

		it 'create a department with custom dropdown field value' do
			name = Faker::Lorem.characters(number: 30)
			choices = []
			choices << { value: 'test_1', position: 1, account_id: @account.id }
			choices << { value: 'test_2', position: 2, account_id: @account.id }
			create_department_custom_field(label: 'field1', type: :custom_dropdown, custom_field_choices_attributes: choices)
			post :create, params: { itil_department: { name: "#{name}", custom_field: { 'cf_field1' => 'test_1'} } }
			dept = @account.departments.find_by(name: name)
			expect(dept).to_not be nil
		end

		it 'should throw error while creating department with custom dropdown field with invalid value' do
			name = Faker::Lorem.characters(number: 30)
			choices = []
			choices << { value: 'test_5', position: 1, account_id: @account.id }
			choices << { value: 'test_6', position: 2, account_id: @account.id }
			allow_any_instance_of(Itil::DepartmentsController).to(receive(:create_error).and_return(status: 200))
			allow_any_instance_of(HelpdeskControllerMethods).to(receive(:create).and_return(status: 200))
			create_department_custom_field(label: 'field3', type: :custom_dropdown, custom_field_choices_attributes: choices)
			post :create, params: { itil_department: { name: "#{name}", custom_field: { 'cf_field3' => 'invalid_value' } } }
			assert_response(200)
		end

		it 'create a department with custom dropdown field and custom text' do
			name = Faker::Lorem.characters(number: 30)
			choices = []
			create_department_custom_field(label: 'cust_text', type: :custom_text, required: false)
			choices << { value: 'test_3', position: 1, account_id: @account.id }
			choices << { value: 'test_4', position: 2, account_id: @account.id }
			create_department_custom_field(label: 'field2', type: :custom_dropdown, custom_field_choices_attributes: choices)
			post :create, params: { itil_department: { name: "#{name}", custom_field: { 'cf_field2' => 'test_3', 'cf_cust_text' => 'random' } } }
			dept = @account.departments.find_by(name: name)
			expect(dept).to_not be nil
		end

		it 'create a department with custom dropdown field if the error type is not included' do
			name = Faker::Lorem.characters(number: 30)
			choices = []
			choices << { value: 'test_3', position: 1, account_id: @account.id }
			choices << { value: 'test_4', position: 2, account_id: @account.id }
			create_department_custom_field(label: 'field7', type: :custom_dropdown, custom_field_choices_attributes: choices)
			allow_any_instance_of(ActiveModel::Error).to(receive(:type).and_return(:custom_error))
			post :create, params: { itil_department: { name: "#{name}", custom_field: { 'cf_field7' => 'test_invalid' } } }
			dept = @account.departments.find_by(name: name)
			expect(dept).to_not be nil
		end

		it 'create a department with custom dropdown field if the error attribute is not included in the dropdown' do
			name = Faker::Lorem.characters(number: 30)
			choices = []
			choices << { value: 'test_3', position: 1, account_id: @account.id }
			choices << { value: 'test_4', position: 2, account_id: @account.id }
			create_department_custom_field(label: 'field8', type: :custom_dropdown, custom_field_choices_attributes: choices)
			allow_any_instance_of(ActiveModel::Error).to(receive(:attribute).and_return('cf_dummy_field'))
			post :create, params: { itil_department: { name: "#{name}", custom_field: { 'cf_field8' => 'test_invalid' } } }
			dept = @account.departments.find_by(name: name)
			expect(dept).to_not be nil
		end
	end

	describe 'PUT #update' do
		
		before_all do
			@name = Faker::Lorem.characters(number: 30)
		end

		it 'updates a department' do
			put :update, params: { :id => department.id, :itil_department => {:name => "#{@name}"}}
			expect(flash[:notice]).to match("updated")
			expect(@account.departments.find_by(id: department.id).name).to eql @name.to_s
		end

		it 'updates a department with domains' do
			put :update, params: { id: department.id, itil_department: {domain_names: "freshdesk.com,freshservice.com"}}
			expect(flash[:notice]).to match("updated")
			existing_domains = @account.departments.find_by(id: department.id).reload.department_domains.map(&:name)
			expect(existing_domains).to include("freshdesk.com")
			expect(existing_domains).to include("freshservice.com")
		end

		it 'updates a department with domains with one letter subdomain' do
			dep = create_itil_department
			domain_name = "#{Faker::Lorem.characters(number: 1)}.#{Faker::Lorem.characters(number: 1)}.com"
			put :update, params: { id: dep.id, itil_department: {domain_names: domain_name}}
			existing_domains = dep.reload.department_domains.map(&:name)
			expect(existing_domains).to include(domain_name)
		end

		it 'on error renders edit template' do
      department_name = Faker::Lorem.characters(number: 30)
			create_itil_department(name: department_name)
			post :update, params: { id: department.id, itil_department: {name: "#{department_name}"}}
			expect(@account.departments.find_by(id: department.id).name).to_not eql department_name.to_s
			expect(response).to render_template 'itil/departments/edit'
			expect(response.body).to match("Name has already been taken")
		end

		it 'on error renders edit template for domains' do
			Account.current.features.msp_plugin.destroy
      new_department = create_itil_department
			domain_name = Faker::Internet.domain_name
			create_itil_department(domain_names: domain_name)
			post :update, params: { id: new_department.id, itil_department: {name: "#{Faker::Lorem.characters(number: 30)}", domain_names: domain_name}}
			expect(@account.departments.find_by(id: department.id).department_domains.map(&:name)).to_not include(domain_name)
		end

		it 'on error responds in json for deactivated_user updated as  head' do
			put :update, params: { id: department.id, itil_department: { head_id: deactivated_user.id }}, format: "json"
			expect(response.body).to match("false")
			expect(response.body).to match(I18n.t("itil.departments.head_user_not_found"))
		end

		it 'should update a department with custom dropdown' do
			name = Faker::Lorem.characters(number: 30)
			choices = []
			choices << { value: 'update_test_1', position: 1, account_id: @account.id }
			choices << { value: 'update_test_2', position: 2, account_id: @account.id }
			create_department_custom_field(label: 'update_field1', type: :custom_dropdown, custom_field_choices_attributes: choices)
			put :update, params: { id: department.id, itil_department: { name: "#{name}", custom_field: { 'cf_update_field1' => 'update_test_2' } }}
			dept = @account.departments.find_by(name: name)
			expect(dept).to_not be nil
		end

		it 'should update a department with custom dropdown field and custom text' do
			name = Faker::Lorem.characters(number: 30)
			choices = []
			create_department_custom_field(label: 'cust_text_update', type: :custom_text, required: false)
			choices << { value: 'update_test_5', position: 1, account_id: @account.id }
			choices << { value: 'update_test_6', position: 2, account_id: @account.id }
			create_department_custom_field(label: 'update_field3', type: :custom_dropdown, custom_field_choices_attributes: choices)
			post :update, params: { id: department.id, itil_department: { name: "#{name}", custom_field: { 'cf_update_field3' => 'update_test_5', 'cf_cust_text_update' => 'random' } } }
			dept = @account.departments.find_by(name: name)
			expect(dept).to_not be nil
		end

		it 'should throw error while updating a department with custom dropdown field with invalid value' do
			name = Faker::Lorem.characters(number: 30)
			choices = []
			choices << { value: 'test_5', position: 1, account_id: @account.id }
			choices << { value: 'test_6', position: 2, account_id: @account.id }
			allow_any_instance_of(Itil::DepartmentsController).to(receive(:edit_error).and_return(status: 200))
			allow_any_instance_of(HelpdeskControllerMethods).to(receive(:update).and_return(status: 204))
			create_department_custom_field(label: 'update_field3', type: :custom_dropdown, custom_field_choices_attributes: choices)
			post :update, params: { id: department.id, itil_department: { name: "#{name}", custom_field: { 'cf_field3' => 'invalid_value' } } }
			assert_response(204)
		end
	end

	describe 'GET #autocomplete' do

		it 'renders list of departments in json' do 
			get :autocomplete,params: { :v => department.name }, :format => 'json'
			result = parse_json(response)
			expected = result["results"].first["value"] == department.name
			expect(expected).to be(true)
		end
  end

  describe 'POST #export_csv' do

			it 'should perform department export Successfully', :sidekiq_testing_disable do
				job_count = Sidekiq::Queue.new('module_export').size
				post :export_csv, params: { "export_fields" => {"Department Name" => "name", "Description" => "description", "Department Head" => "head_id", "Prime User" => "prime_user_id", "Domains" => "domain_names"} }
				expect(response.code).to eql "302"
				expect(Sidekiq::Queue.new("module_export").size).to be_eql(job_count + 1)
				expect(flash[:info]).to eql I18n.t('department.export_successful', dep_title: msp_enabled? ? 'company' : 'department')
      end

			it 'should perform department export Successfully with sidekiq' do
				Sidekiq::Testing.inline! do
					post :export_csv, params: {
            export_fields: {
							department_name: 'name',
							description: 'description',
							department_head: 'head_id',
							prime_user: 'prime_user_id',
							domains: 'domain_names'
						}
          }
					expect(response.code).to eql '302'
        end
			end

			it "should fail to perform department export due to invalid export field list" do
				post :export_csv, params: { "export_fields" => {"Name11" => "department_name11"} }
				expect(response.code).to eql "302"
				expect(flash[:warning]).to eql I18n.t('department.invalid_export_params', dep_title: msp_enabled? ? 'company' : 'department')
			end
    end

end
