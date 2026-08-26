require 'spec_helper'

#widget format in create error method is dead code

describe Itil::DepartmentsController do
  include Itil::ItilModuleHelper
  include AccountHelper

  	setup :activate_authlogic

  	let(:department) { create_itil_department }

   	before_all do
	@user1 = add_agent(@account, {email: Faker::Internet.email, active: 1,
    role_ids: [@account.roles.find_by(name: SpecConstants::AGENT).id]})
   end

    def add_department_privilege(privilege, user = @user1)
			privileges = user.privileges_adv
			privilege_data = user.abilities.push(privilege)
			privileges[:gl] = Role.privileges_mask(privilege_data).to_s
			user.update(privileges_adv: privileges)
			user.reload
		end

		context 'should not render index page' do	
			it 'should not render in html format' do
				
				log_in(create_dummy_customer)
				
				#login_admin
				get :index, :format => 'html'
				response.should redirect_to "/support/login"
				
			end
		end	

		# end567387666fv
		context 'should  render index page' do	
			it 'renders in html format' do
				add_department_privilege(:view_department)

				log_in(@user1)

				get :index, :format => 'html'
				response.should render_template 'itil/departments/index'

			end

		end

		context 'should not render new department  page' do	
			it 'should not render in html format' do
			
				log_in(@user1)
				get :new, :format => 'html'
				response.should redirect_to "/support/login"	
			end
		end

		context 'should  render new  page' do	
			it 'renders in html format' do
				primary_workspace = Workspace.primary_workspace
				test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_department manage_department])
				ws_info = {
				  workspace_info: [
					{ workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] },
					{ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
				  ]
				}
				agent = add_test_esm_agent(@account, ws_info)
				log_in(agent)
				get :new, :format => 'html'
				response.should render_template 'itil/departments/new'	
			end

		end
		 describe 'POST #add_member' do 
			it 'redirects to show page' do
				primary_workspace = Workspace.primary_workspace
				test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_department manage_department])
				ws_info = {
				  workspace_info: [
					{ workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] },
					{ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
				  ]
				}
				agent = add_test_esm_agent(@account, ws_info)
				log_in(agent)
				post :add_member, params: { id: department.id, member_id: @user1.id }
				response.should redirect_to :action => :show
				response.body.should =~ /redirected/
				@user1.departments.size.should eql 1
				@user1.departments.should include department
			end
		end

	 describe 'PUT #update' do
		
		before_all do
			@name = Faker::Lorem.words(number: 2).join
		end

		it 'updates a department' do
			primary_workspace = Workspace.primary_workspace
			test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_department manage_department])
			ws_info = {
			  workspace_info: [
				{ workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] },
				{ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
			  ]
			}
			agent = add_test_esm_agent(@account, ws_info)
			log_in(agent)
			put :update, params: { :id => department.id, :itil_department => {:name => "#{@name}"} }
			flash[:notice].should =~ /updated/
			@account.departments.find_by(id: department.id).name.should eql @name.to_s
		end
	 end
		
		describe 'POST #detach_user' do 
		context 'detach user from department' do 	
			it 'renders nothing' do 
				log_in(@user1)
				department.department_users.create!(:user_id => @user1.id)
				post :detach_user, params: { id: department.id, user_id: @user1.id }
				response.should redirect_to "/support/login"
			end	
		end		
	
		describe 'POST #detach_user' do 
		context 'detach user from department' do
		end
	end
	end
 end 