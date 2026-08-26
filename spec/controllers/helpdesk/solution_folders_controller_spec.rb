require 'spec_helper'

describe Solution::FoldersController do
  include SolutionsHelper
  include APIAuthHelper
  include GroupHelper
  include RolesHelper
  include Itil::RequesterGroupHelper
  include Itil::ItilModuleHelper

  setup :activate_authlogic

  before_all do
    @name = Faker::Lorem.characters(number: 30)
    @user = create_dummy_customer
    @now = (Time.now.to_f*1000).to_i
    @test_category = create_category       
    @test_folder = create_folder(:category_id => @test_category.id)
    @test_folder2 = create_folder(:category_id => @test_category.id)
  end

  before(:each) do
    login_admin
  end
  
  describe "#show" do

    context "when restricted access to view folder" do
      it "restricted agents are not allowed" do
        UserSession.find.destroy
        restricted_agent = add_agent(@account, {
                                                  name: @name,
                                                  email: Faker::Internet.email,
                                                  active: 1,
                                                  role: 1,
                                                  agent: 1,
                                                  role_ids: [@account.roles.find_by(name: SpecConstants::AGENT).id.to_s]
                                                }
                                              )
        restricted_agent.privileges = 1
        restricted_agent.save
        log_in(restricted_agent)
        get :show, params: { :id => @test_folder.id, :category_id => @test_category.id }, :format => 'json'
        response.status.should eql 401 # Updated after v1_api_error_code flag cleanup - now returns 401 instead of 200
        result = parse_json(response)
        result["require_login"].should eql true
        UserSession.find.destroy    
      end

      it "restricted agent without privilege cannot view solutions" do
        UserSession.find.destroy
        restricted_agent = add_agent(@account, {
                                                  name: Faker::Lorem.characters(number: 30),
                                                  email: Faker::Internet.email,
                                                  active: 1,
                                                  role: 1,
                                                  agent: 1,
                                                  role_ids: [@account.roles.find_by(name: SpecConstants::AGENT).id.to_s]
                                                }
                                              )
        restricted_agent.privileges = 1
        restricted_agent.save
        log_in(restricted_agent)
        get :show, params: { :id => @test_folder.id, :category_id => @test_category.id }, :format => 'json'
        response.status.should eql 401 # Updated after v1_api_error_code flag cleanup - now returns 401 instead of 200
        result = parse_json(response)
        result["require_login"].should eql true
        UserSession.find.destroy    
      end

      it "doesn't show folders with agent group visiblity" do
        role_params = { name: Faker::Name.name, privilege_list: ["publish_solution"], modules_scope: {"solutions_scope" => "16"} }
        role = create_role(role_params)
        group = create_group_with_agents(@account, {:agent_list => [@agent.id]})
        agent_grp_folder = create_folder(visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups], category_id: @test_category.id,
                                         group_folder_attributes: { "group_ids" => ["#{group.id}"], "access_type"=> Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:departments] })
        restricted_agent = add_agent(@account, role_ids: [role.id])
        log_in(restricted_agent)
        get :show, :format => 'json', params: { :id => agent_grp_folder.id, :category_id => @test_category.id }
        response.status.should eql 403 # Updated after v1_api_error_code flag cleanup - now returns 403 instead of 200
        result = parse_json(response)
        result["access_denied"].should eql true
      end
    end

    context "when folder doesn't exist" do
      it "returns 404" do
        get :show, params: { id: 999999, category_id: @test_category.id }, format: :json
        expect(response.status).to eq(404)
      end
    end
  end

  describe "#create" do

    context "when folder creation" do
      it "creates a new solution category folder" do
        name = Faker::Lorem.characters(number: 30)
        post :create, format: :json, params: {:solution_folder => {:name => "#{name}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :visibility => Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone]},
             :category_id => @test_category.id }, headers: { :content_type => 'application/json' }
        @account.folders.find_by(name: name).should be_an_instance_of(Solution::Folder)
      end

      it "creates a new solution category folder with departments" do
        name = Faker::Lorem.characters(number: 30)
        test_department = FactoryBot.build(:itil_department, account_id: @account.id)
        test_department.save
        post :create, format: :json, params: { solution_folder: { name: "#{name}", description: "#{Faker::Lorem.sentence(word_count: 3)}",
        visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:departments],
        department_folders_attributes: { department_id: [test_department.id] } }, category_id: @test_category.id }, headers: { content_type: 'application/json' }
        folder = @account.folders.find_by(name: name)
        expect(test_department.id).to be_eql(folder.departments.first.id)
      end
    end

    context "when folder creation fails" do
      it "redirects to new folder page" do 
        post :create, params: { :solution_folder => {:description => "#{Faker::Lorem.sentence(word_count: 3)}"}, :category_id => @test_category }, :format => 'json'
        result = parse_json(response)
        result["name"].should be_eql ["can't be blank"]
      end
    end

    context "with managing group attributes" do
      it "creates folder with managing groups" do
        name = Faker::Lorem.characters(number: 30)
        group = create_group(@account)

        post :create, format: :json, params: {
          solution_folder: {
            name: name,
            description: Faker::Lorem.sentence,
            visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone],
            managing_group_folder_attributes: {
              group_ids: [group.id.to_s],
              access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups]
            }
          },
          category_id: @test_category.id
        }

        folder = @account.folders.find_by(name: name)
        expect(folder.managing_group_accesses.map(&:group_id)).to include(group.id)
      end
    end

    context "when creating folder with workspace visibility" do
      it "validates workspace ids" do
        name = Faker::Lorem.characters(number: 30)
        post :create, format: :json, params: {
          solution_folder: {
            name: name,
            description: Faker::Lorem.sentence,
            visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:workspaces],
            group_folder_attributes: {
              workspace_ids: ["invalid_id"],
              access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:workspaces]
            }
          },
          category_id: @test_category.id
        }

        folder = @account.folders.find_by(name: name)
        expect(folder.group_folder.workspace_ids).to be_empty if folder.group_folder
      end

      it "clears other access types when workspace visibility is set" do
        name = Faker::Lorem.characters(number: 30)
        group = create_group(@account)

        post :create, format: :json, params: {
          solution_folder: {
            name: name,
            description: Faker::Lorem.sentence,
            visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:workspaces],
            group_folder_attributes: {
              workspace_ids: [],
              group_ids: [group.id],
              department_ids: ["1"],
              access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:workspaces]
            }
          },
          category_id: @test_category.id
        }

        folder = @account.folders.find_by(name: name)
        expect(folder.group_folder.group_ids).to be_empty if folder.group_folder
        expect(folder.group_folder.department_ids).to be_empty if folder.group_folder
      end
    end
  end

  describe "#update" do

    before_all do
      @group_one = create_group_with_agents(@account, {:agent_list => [@agent.id]})
      @group_two = create_group_with_agents(@account, {:agent_list => [@agent.id]})
    end

    context "when folder update fails" do
      it "renders edit" do
        put :update, params: { :id => @test_folder.id, :category_id => @test_category.id,
            :solution_folder => { :name => nil,
                                  :description => "#{Faker::Lorem.sentence(word_count: 3)}"
                              }}, :format => 'json'
        result = parse_json(response)
        result["name"].should be_eql ["can't be blank"]
      end
    end

    context "when folder update is success" do
      it "updates a solution folder" do# failing in master
        name = Faker::Name.name
        put :update, params: { :id => @test_folder.id, 
            :solution_folder => 
              { :name => "#{name}",
                :description => "#{Faker::Lorem.sentence(word_count: 3)}",
                :visibility => Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone]
              },
            :category_id => @test_category.id }, :format => 'json'
        @account.folders.find_by(name: name).should be_an_instance_of(Solution::Folder)
      end

      it "updates a solution folder with agent group folder attributes" do
        agent_grp_folder = create_folder( visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups], category_id: @test_category.id,
                                          group_folder_attributes: { "group_ids" => ["#{@group_one.id}"], "access_type"=> Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:departments] } )
        put :update, params: { :id => agent_grp_folder.id, 
            :solution_folder => 
              { :name => "Solution-#{@name}",
                :description => "#{Faker::Lorem.sentence(word_count: 3)}",
                :visibility => Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups],
                :category_id => @test_category.id,
                :group_folder_attributes => { "group_ids" => ["#{@group_two.id}"], "access_type"=> Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:departments] }
              },
            :category_id => @test_category.id }, :format => 'json'
        expect(agent_grp_folder.reload.groups.ids).to eq([@group_two.id])
      end

      it "updates a solution folder with requester group folder attributes" do
        req_group_one = add_requester_group(@account)
        requester_grp_folder = create_folder(:category_id => @test_category.id)
        expect_any_instance_of(Solution::Folder).to receive(:increment_version).at_least(:once)
        put :update, params: { :id => requester_grp_folder.id, 
            :solution_folder => 
              { :name => "edited #{@name}",
                :description => "#{Faker::Lorem.sentence(word_count: 3)}",
                :visibility => Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:requester_groups],
                :group_folder_attributes => { "requester_group_ids" => ["#{req_group_one.id}"], "access_type"=> Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:departments] }
              },
            :category_id => @test_category.id }, :format => 'json'
        requester_grp_folder.reload
        expect(requester_grp_folder.reload.requester_groups.ids).to eq([req_group_one.id])
      end

      it "updates a solution folder with department visibility" do
        department = create_itil_department
        dept_folder = create_folder(:category_id => @test_category.id)
        put :update, params: { :id => dept_folder.id, 
            :solution_folder => 
              { :name => "edited department #{@name}",
                :description => "#{Faker::Lorem.sentence(word_count: 3)}",
                :visibility => Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:departments],
                :group_folder_attributes => { "department_ids" => ["#{department.id}"], "access_type"=> Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:departments] }
              },
            :category_id => @test_category.id }, :format => 'json'
        expect(dept_folder.reload.departments.ids).to eq([department.id])
      end
    end

    context "when invalid/blank params" do
      it "cannot update folder" do
        dept_folder = create_folder(:category_id => @test_category.id)
        put :update, :format => "json", params: { :id => dept_folder.id, 
            :solution_folder => 
              { :name => "edited #{@name}",
                :description => "#{Faker::Lorem.sentence(word_count: 3)}",
                :visibility => Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:departments],
                :department_folders_attributes => {}
              },
            :category_id => @test_category.id }, :format => 'json'
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        response_json = JSON.parse response.body
        expect(response_json["error"]).to eq("department id can not be empty if visibility is 4")
      end
    end

    context "when updating folder with workspace visibility" do
      it "validates workspace ids during update" do
        folder = create_folder(category_id: @test_category.id)

        put :update, params: {
          id: folder.id,
          category_id: @test_category.id,
          solution_folder: {
            visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:workspaces],
            group_folder_attributes: {
              workspace_ids: ["invalid_id"],
              access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:workspaces]
            }
          }
        }, format: :json

        folder.reload
        expect(response).to be_successful
        expect(folder.visibility).to eq(Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:workspaces])
      end

      it "handles switching to workspace visibility" do
        group = create_group(@account)
        folder = create_folder(
          category_id: @test_category.id,
          visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups],
          group_folder_attributes: {
            group_ids: [group.id],
            access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups]
          }
        )

        new_group_folder_attributes = {
          workspace_ids: [],
          access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups]
        }

        put :update, params: {
          id: folder.id,
          category_id: @test_category.id,
          solution_folder: {
            visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:workspaces],
            group_folder_attributes: new_group_folder_attributes
          }
        }, format: :json

        folder.reload
        expect(response).to be_successful
        expect(folder.visibility).to eq(Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:workspaces])
      end
    end

    context "when managing group attributes" do
      it "removes managing groups when group_ids is -1" do
        group = create_group(@account)
        folder = create_folder(
          category_id: @test_category.id,
          managing_group_folder_attributes: {
            group_ids: [group.id],
            access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups]
          }
        )

        put :update, params: {
          id: folder.id,
          category_id: @test_category.id,
          solution_folder: {
            name: "Updated Name",
            managing_group_folder_attributes: {
              id: folder.managing_group_folder.id,
              group_ids: ["-1"],
              _destroy: true
            }
          }
        }, format: :json

        folder.reload
        expect(response).to be_successful
        expect(folder.managing_group_folder).to be_nil
      end

      it "removes managing groups when group_ids is blank" do
        group = create_group(@account)
        folder = create_folder(
          category_id: @test_category.id,
          managing_group_folder_attributes: {
            group_ids: [group.id],
            access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups]
          }
        )

        put :update, params: {
          id: folder.id,
          category_id: @test_category.id,
          solution_folder: {
            name: "Updated Name",
            managing_group_folder_attributes: {
              id: folder.managing_group_folder.id,
              group_ids: [],
              _destroy: true
            }
          }
        }, format: :json

        folder.reload
        expect(response).to be_successful
        expect(folder.managing_group_folder).to be_nil
      end
    end
  end

  describe "#destroy" do

    context "when folder delete is success" do
      it "deletes the solution categories folder" do
        delete :destroy, params: { :id => @test_folder.id, :category_id => @test_category.id }, :format => 'json'
        @account.folders.find_by(name: @test_folder.name).should be_nil
      end
    end

    context "when default folder" do
      it "cannot delete a default folder" do
          default_category = create_category(:is_default => true)
          default_folder = create_folder(:category_id => default_category.id)
          default_folder.is_default = true
          default_folder.save!
          delete :destroy, params: { :id => default_folder.id, :category_id => default_category.id }, :format => 'json'
          default_folder.reload.should_not be_nil
      end
    end

  end

  describe '#solution_folders_group_visibility' do
    before_all do
      role_params = { name: Faker::Name.name, privilege_list: ["publish_solution", "view_solutions","manage_solutions"], 
        modules_scope: {"solutions_scope" => "15"} }
      role = create_role(role_params)
      incident_group = Group.find_by(name: 'Incident Team') || create_group(@account, name: 'Incident Team')
      change_group = Group.find_by(name: 'Change Team') || create_group(@account, name: 'Change Team')
      group_role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
      @incident_agent = add_agent(@account, group_id: incident_group.id, user_roles_attributes: group_role_arr)
      @incident_folder = Solution::Folder.find_by(name: 'Incident Team Security Details') ||
                         create_folder(name: 'Incident Team Security Details',
                                       visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups],
                                       category_id: @test_category.id,
                                       group_folder_attributes: {
                                         group_ids: [incident_group.id.to_s],
                                         access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups]
                                       })
      @change_folder = Solution::Folder.find_by(name: 'Change Team Security Details') ||
                       create_folder(name: 'Change Team Security Details',
                                     visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups],
                                     category_id: @test_category.id,
                                     group_folder_attributes: {
                                       group_ids: [change_group.id.to_s],
                                       access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups]
                                     },
                                     managing_group_folder_attributes: {
                                       group_ids: [change_group.id.to_s],
                                       access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups]
                                     })
    end

    context "when folder with group visibility" do
      it 'incident group agent can visit incident folder' do
        log_in(@incident_agent)
        get :show, params: { id: @incident_folder.id, category_id: @incident_folder.category_id }, :format => 'json'
        response.status.should eql 200
        result = parse_json(response)
        result["folder"].should_not eql nil
      end

      it 'incident group agent cannot visit change folder' do
        log_in(@incident_agent)
        get :show, params: { id: @change_folder.id, category_id: @change_folder.category_id }, :format => 'json'
        response.status.should eql 403 # Updated after v1_api_error_code flag cleanup - now returns 403 instead of 200
        result = parse_json(response)
        result["access_denied"].should eql true
      end
    end
    
  end

  describe '#solution_folders_managing_groups' do
    before_all do
      @incident_group = Group.find_by(name: 'Incident Team')
      @change_group = Group.find_by(name: 'Change Team')
      @incident_group ||= create_group(@account, name: 'Incident Team')
      @change_group ||= create_group(@account, name: 'Change Team')

      @incident_folder = Solution::Folder.find_by(name: 'Incident Team Security Details')
      @change_folder = Solution::Folder.find_by(name: 'Change Team Security Details')
    end

    it 'should allow only correct managing group folder ids as attributes and reject others on create' do
      name = Faker::Name.name
      post :create, format: :json, params: { solution_folder: 
        {
          name: "#{name}",
          description: "#{Faker::Lorem.sentence(word_count: 3)}",
          visibility: 1,
          managing_group_folder_attributes: {
            group_ids: ["#{@incident_group.id}", "34567890"]
          }
        },
        category_id: @test_category.id }, headers: { :content_type => 'application/json' }
      folder = Solution::Folder.find_by(name: name)
      group_accesses = folder.managing_group_accesses.map(&:group_id)
      expect(folder.name).to eq(name)
      expect(group_accesses).to eq([@incident_group.id])
    end

    it 'should allow only correct managing group folder ids as attributes and reject others on update' do
      name = Faker::Name.name
      restricted_folder = create_folder( {name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", visibility: 1,
     category_id: @test_category.id } )
      put :update, format: :json, params: { id: restricted_folder.id,
        solution_folder: 
        {
          name: "#{name}",
          description: "#{Faker::Lorem.sentence(word_count: 3)}",
          visibility: 1,
          managing_group_folder_attributes: {
            group_ids: ["#{@incident_group.id}", "34567890"]
          }
        },
        category_id: @test_category.id }, headers: { :content_type => 'application/json' }
      group_accesses = restricted_folder.reload.managing_group_accesses.map(&:group_id)
      expect(restricted_folder.name).to eq(name)
      expect(group_accesses).to eq([@incident_group.id])
    end
  end
end
