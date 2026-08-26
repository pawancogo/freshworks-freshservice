# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::RequesterGroupsController do
  include Itil::RequesterGroupHelper
  include Itil::ItilModuleHelper

  setup :activate_authlogic

  let(:workspace_id) { Workspace.current.display_id }

  shared_examples 'new' do
    it 'renders new template' do
      get :new, params: { workspace_id: workspace_id}
      expect(response).to render_template("itil/requester_groups/new")
    end

    it 'should redirect to admin path if requested from itil url for new action' do
      allow_any_instance_of(ActionController::TestRequest).to receive(:url).and_return('itil/requester_groups/new')
      get :new, params: { workspace_id: workspace_id }
      expect(response).to redirect_to(new_workspaces_requester_group_path(workspace_id))
    end
  end

  shared_examples 'index' do
    context 'when accessing the index page' do
      it 'displays the requester group name' do
        name = requester_group.name
        get :index, params: { workspace_id: workspace_id }
        expect(response.body).to match(/#{name}/)
      end

      it 'index should get list' do
        expect(get: "/ws/#{workspace_id}/admin/requester_groups").to route_to(controller: 'itil/requester_groups', action: 'index', workspace_id: workspace_id.to_s)
      end

      it 'should redirect to admin path if requested from itil url for index action' do
        allow_any_instance_of(ActionController::TestRequest).to receive(:url).and_return('itil/requester_groups')
        get :index, params: { workspace_id: workspace_id }
        expect(response).to redirect_to(workspaces_requester_groups_path(workspace_id))
      end
    end
  end

  shared_examples 'edit' do
    context 'when accessing the edit page' do
      it 'renders the edit template and includes requester group details' do
        get :edit, params: { id: requester_group.id, workspace_id: workspace_id }
        expect(response).to render_template("itil/requester_groups/edit")
        expect(response.body).to match(/#{requester_group.name}/)
        saved_meta_data = JSON.parse(assigns(:saved_meta_data))
        expected_managers = [
          { "id" => @requester1.id, "name" => @requester1.name },
          { "id" => @requester2.id, "name" => @requester2.name }
        ]
        expect(saved_meta_data['reporting_manager_id']).to eql(expected_managers)
      end
    end

    it 'should redirect to admin path if requested from itil url for edit action' do
      allow_any_instance_of(ActionController::TestRequest).to receive(:url).and_return("itil/requester_groups/#{requester_group.id}/edit")
      get :edit, params: { workspace_id: workspace_id, id: requester_group.id }
      expect(response).to redirect_to(edit_workspaces_requester_group_path(workspace_id))
    end
  end

  shared_examples 'create' do
    it "successfully creates the group with the given attributes" do
      name = Faker::Lorem.characters(number: 30)
      post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
        filter_data: "[{\"name\": \"job_title\", \"operator\": \"includes_any\", \"value\": [\"Manager\"]}]", filter: "end", name: "job_title", operator: "includes_any", value: ["Manager"] }
      expect(@account.requester_groups.find_by(name: name)).not_to be_nil
    end

    it "success with requester_group_attributes" do
      name = Faker::Lorem.characters(number: 30)
      post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false',  requester_group_mappings_attributes: [ { requester_id: 1 } ]}, match_type: "all",
        filter_data: "[{\"name\": \"job_title\", \"operator\": \"includes_any\", \"value\": [\"Manager\"]}]", filter: "end", name: "job_title", operator: "includes_any", value: ["Manager"] }
      expect(@account.requester_groups.find_by(name: name)).not_to be_nil
    end

    it "Manual requester group without requesters addition" do
      name = Faker::Lorem.characters(number: 30)
      post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: "true"} }
      expect(@account.requester_groups.find_by(name: name)).not_to be_nil
    end

    it "Create automatic member addition - with email domain filter - failure test" do
      name = Faker::Lorem.characters(number: 30)
      user_email = Faker::Internet.email
      email_domain = user_email.split('@').last
      post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
        filter_data: [{ name: 'email_domains', operator: 'is', value: email_domain }].to_json , filter: "end", name: "email_domains", operator: "is", value: email_domain }
      test_user = add_new_user(@account, email: "#{Faker::Lorem.characters(number: 10)}@#{Faker::Lorem.characters(number: 5)}.com")
      requester_group = @account.requester_groups.find_by(name: name)
      expect(requester_group.requester_ids).not_to include(test_user.id)
    end

    it "Create automatic member addition - with does_not_includes job_title condition - success test" do
      name = Faker::Lorem.characters(number: 30)
      job_title = Faker::Lorem.characters(number: 10)
      post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
        filter_data: [{ name: 'job_title', operator: 'does_not_include', value: [job_title] }].to_json , filter: "end", name: "job_title", operator: "does_not_include", value: [job_title] }
      test_user = add_new_user(@account, job_title: job_title)
      requester_group = @account.requester_groups.find_by(name: name)
      expect(requester_group.requester_ids).not_to include(test_user.id)
    end

    it "Create automatic member addition - with none of these job_title condition - success test" do
      name = Faker::Lorem.characters(number: 30)
      job_title = Faker::Lorem.characters(number: 10)
      post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
        filter_data: [{ name: 'job_title', operator: 'none_of', value: [job_title] }].to_json , filter: "end", name: "job_title", operator: "any_of", value: [job_title] }
      test_user = add_new_user(@account, job_title: job_title)
      requester_group = @account.requester_groups.find_by(name: name)
      expect(requester_group.requester_ids).not_to include(test_user.id)
    end

    it 'should redirect admin route after creation in feature enabled for ESM cases' do
      name = Faker::Lorem.characters(number: 30)
      post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
        filter_data: "[{\"name\": \"job_title\", \"operator\": \"includes_any\", \"value\": [\"Manager\"]}]", filter: "end", name: "job_title", operator: "includes_any", value: ["Manager"] }
      expect(response).to redirect_to(workspaces_admin_requester_groups_path(workspace_id))
    end

    it 'should redirect itil route after creation in feature disabled for ESM cases' do
      name = Faker::Lorem.characters(number: 30)
      post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
        filter_data: "[{\"name\": \"job_title\", \"operator\": \"includes_any\", \"value\": [\"Manager\"]}]", filter: "end", name: "job_title", operator: "includes_any", value: ["Manager"] }
     expect(response).to redirect_to(workspaces_admin_requester_groups_path(workspace_id))
    end
  end

  shared_examples 'update' do
    it "Manual requester group without requesters addition" do
      description = Faker::Lorem.paragraph
      put :update, params: { workspace_id: workspace_id, id: manual_requester_group.id, itil_requester_group: {name: manual_requester_group.name, description: description, manual_addition: "true"} }
      @account.requester_groups.find(manual_requester_group.id).description.should be_eql(description)
    end

    it 'Update requester group with description alone' do
      description = Faker::Lorem.paragraph
      put :update, params: { workspace_id: workspace_id, id: manual_requester_group.id, itil_requester_group: { name: manual_requester_group.name, description: description, manual_addition: 'true', requesters_list: ''} }
      @account.requester_groups.find(manual_requester_group.id).description.should be_eql(description)
    end

    it "Update automatic member addition - with email domain filter - failure test" do
      name = Faker::Lorem.characters(number: 30)
      user_email = Faker::Internet.email
      email_domain = user_email.split('@').last
      post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
                              filter_data: [{ name: 'email_domains', operator: 'is', value: email_domain }].to_json , filter: "end", name: "email_domains", operator: "is", value: email_domain }
      requester_group = @account.requester_groups.find_by(name: name)
      email_domain = "#{Faker::Lorem.characters(number: 7)}.#{Faker::Lorem.characters(number: 5)}"
      post :update, params: { workspace_id: workspace_id, id: requester_group.id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
                              filter_data: [{ name: 'email_domains', operator: 'is', value: email_domain }].to_json , filter: "end", name: "email_domains", operator: "is", value: email_domain }
      test_user.update!(email: Faker::Internet.email)
      requester_group = @account.requester_groups.find_by(name: name)
      expect(requester_group.requester_ids).not_to include(test_user.id)
    end
  end

  shared_examples 'destroy' do
    it "conditional requester group" do
      delete :destroy, params: { id: requester_group.id, workspace_id: workspace_id }
      response.should redirect_to workspaces_admin_requester_groups_path(workspace_id)
      @account.requester_groups.find_by(name: requester_group.name).should be_eql(nil)
    end

    it "conditional requester group, and requester group mapping" do
      Sidekiq::Testing.inline! do
        delete :destroy, params: { id: requester_group.id, workspace_id: workspace_id }
      end
      response.should redirect_to workspaces_admin_requester_groups_path(workspace_id)
      @account.requester_groups.find_by(name: requester_group.name).should be_eql(nil)
      Itil::RequesterGroupMapping.where('account_id = ? and group_id = ?', @account.id , requester_group.id).size.should be_eql(0)
    end

    it "manual requester group" do
      delete :destroy, params: { id: manual_requester_group.id, workspace_id: workspace_id }
      response.should redirect_to workspaces_admin_requester_groups_path(workspace_id)
      @account.requester_groups.find_by(name: manual_requester_group.name).should be_eql(nil)
    end

    it 'should redirect admin route after delete in feature enabled for ESM cases' do
      delete :destroy, params: { workspace_id: workspace_id, id: requester_group.id }
      expect(response).to redirect_to(workspaces_admin_requester_groups_path(workspace_id))
    end

    it 'should redirect admin route after failure delete in feature enabled for ESM cases' do
      allow_any_instance_of(Itil::RequesterGroup).to receive(:destroy).and_return(false)
      delete :destroy, params: { workspace_id: workspace_id, id: requester_group.id }
      expect(response).to redirect_to(workspaces_admin_requester_groups_path(workspace_id))
    end
  end

  shared_examples 'show_members' do
    it 'when showing members includes VIP user details in the response' do
      req_group_id = requester_group.id
      @requester1.update!(vip_user: true)
      get :show_members, params: { id: req_group_id, workspace_id: workspace_id }
      expect(response).to have_http_status(:ok)
      expect(response.body).to match(/vip_user/)
      @requester1.update!(vip_user: false)
    end

    it 'when showing members includes workspaces details in the response' do
      req_group_id = requester_group.id
      @requester1 = add_new_user(@account)
      get :show_members, params: { id: req_group_id, workspace_id: workspace_id }
      expect(response).to have_http_status(:ok)
      expect(response.body).to match(/workspaces/)
    end
  end

  shared_examples 'fetch_groups' do
    it 'renders the requester group partial and includes the group name' do
      name = requester_group.name
      get :fetch_groups, params: { workspace_id: workspace_id }
      expect(response).to render_template("itil/requester_groups/_requester_group")
      expect(response.body).to match(/#{name}/)
    end
  end

  context 'when account mode is ITSM' do
    before(:each) do
      log_in(@agent)
      Account.current.global_workspace_from_cache.make_current
      allow_any_instance_of(Workspace::Path::WebPath).to receive(:matches?).and_return(true)
    end

    let(:requester_group) { add_requester_group(@account) }
    let(:manual_requester_group) { add_manual_requester_group(@account) }

    describe '#new' do
      include_examples 'new'

      it 'renders global filter data' do
        get :new, params: { workspace_id: workspace_id }
        filter_data = JSON.parse(controller.instance_variable_get(:@filter_defs))
        filter_name = filter_data.map { |f| f['name'] }
        expect(filter_name).to include('departments', 'job_title', 'location', 'language', 'time_zone', 'reporting_manager_id', 'email_domains', 'vip_user')
      end
    end

    describe '#index' do
      include_examples 'index'
    end

    describe '#edit' do
      include_examples 'edit'
    end

    describe '#create' do
      include_examples 'create'

      context 'when account is in multi workspace mode' do
        it 'throws access_denied when primary workspace id is passed' do
          allow(Workspace).to(receive(:single_workspace_mode).and_return(false))
          name = Faker::Lorem.characters(number: 30)
          post :create, params: { workspace_id: @account.workspaces.find_by(primary: true).display_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false',  requester_group_mappings_attributes: [ { requester_id: 1 } ]}, match_type: "all",
            filter_data: "[{\"name\": \"job_title\", \"operator\": \"includes_any\", \"value\": [\"Manager\"]}]", filter: "end", name: "job_title", operator: "includes_any", value: ["Manager"] }
          expect(flash[:notice]).to match(I18n.t('flash.general.access_denied'))
        end
      end

      it 'does not create a duplicate requester group when department filter is used and renders the new template' do
        @account.features.department_search.create
        name = requester_group.name
        post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
          filter_data: "[{\"name\": \"job_title\", \"operator\": \"includes_any\", \"value\": [\"Manager\"]}, {\"name\": \"department\", \"value\": \"Department\"}]", filter: "end", name: "job_title", operator: "includes_any", value: ["Manager"] }
        expect(response).to render_template("itil/requester_groups/new")
        expect(@account.requester_groups.where(name: name).length).to eq(1)
        @account.features.department_search.destroy
      end

      it "Manual requester group with requesters addition" do
        @requester1 = add_new_user(@account)
        @requester2 = add_new_user(@account)
        name = Faker::Lorem.characters(number: 30)
        post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: "true", requesters_list: "#{@requester1.id},#{@requester2.id}"} }
        req_group = @account.requester_groups.find_by(name: name)
        expect(req_group).not_to eql(nil)
        expect(req_group.requester_ids).to include(@requester1.id)
        expect(req_group.requester_ids).to include(@requester2.id)
      end

      it "Create automatic member addition - with does_not_includes department condition - success test" do
        name = Faker::Lorem.characters(number: 30)
        dept = create_itil_department
        Sidekiq::Testing.inline! do
          post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
                filter_data: [{ name: 'departments', operator: 'does_not_include', value: [dept.id.to_s] }].to_json , filter: "end", name: "departments", operator: "does_not_include", value: [dept.id.to_s] }
          test_user = add_new_user(@account)
          test_user.reload
          requester_group = @account.requester_groups.find_by(name: name)
          expect(requester_group.requester_ids).to include(test_user.id)

          # remove from the requester group when department got added to user
          dept_assigned = {department_users_attributes: {department_id: dept.id.to_s }}
          test_user.update!(dept_assigned)
          expect(requester_group.reload.requester_ids).not_to include(test_user.id)
        end
      end

      it "Create automatic member addition - with email domain filter - success test" do
        name = Faker::Lorem.characters(number: 30)
        user_email = Faker::Internet.email
        email_domain = user_email.split('@').last
        post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
          filter_data: [{ name: 'email_domains', operator: 'is', value: email_domain }].to_json , filter: "end", name: "email_domains", operator: "is", value: email_domain }
        Sidekiq::Testing.inline! do
          test_user = add_new_user(@account, email: user_email)
          test_user.reload
          requester_group = @account.requester_groups.find_by(name: name)
          expect(requester_group.requester_ids).to include(test_user.id)
        end
      end

      it "Create automatic member addition - with does_not_includes job_title condition - failure test" do
        name = Faker::Lorem.characters(number: 30)
        job_title = Faker::Lorem.characters(number: 10)
        post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
              filter_data: [{ name: 'job_title', operator: 'does_not_include', value: [job_title] }].to_json , filter: "end", name: "job_title", operator: "does_not_include", value: [job_title], field_type: "custom_operator_list" }
        Sidekiq::Testing.inline! do
          test_user = add_new_user(@account, job_title: "#{Faker::Lorem.characters(number: 10)}")
          test_user.reload
          requester_group = @account.requester_groups.find_by(name: name)
          expect(requester_group.requester_ids).to include(test_user.id)
        end
      end

      it "Create automatic member addition - with any of these job_title condition - success test" do
        name = Faker::Lorem.characters(number: 30)
        job_title = Faker::Lorem.characters(number: 10)
        post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
              filter_data: [{ name: 'job_title', operator: 'any_of', value: [job_title] }].to_json , filter: "end", name: "job_title", operator: "any_of", value: [job_title] }
        Sidekiq::Testing.inline! do
          test_user = add_new_user(@account, job_title: job_title)
          test_user.reload
          requester_group = @account.requester_groups.find_by(name: name)
          expect(requester_group.requester_ids).to include(test_user.id)
        end
      end
    end

    describe '#update' do

      let(:test_user) { add_new_user(@account) }

      include_examples 'update'

      it 'successfully updates the group description' do
        description = Faker::Lorem.paragraph
        put :update, params: { workspace_id: workspace_id, id: requester_group.id, itil_requester_group: {name: requester_group.name, description: description, manual_addition: 'false'}, match_type: "all",
          filter_data: "[{\"name\": \"departments\", \"operator\": \"includes_any\", \"value\": \"7\"}]", filter: "end", name: "departments", operator: "includes_any", value: "7" }
        @account.requester_groups.find(requester_group.id).description.should be_eql(description)
      end

      it 'fails when the group name is already taken' do
        req_grp = add_requester_group(@account)
        req_grp.update(workspace_id: workspace_id)
        grp_name = req_grp.name
        put :update, params: { workspace_id: workspace_id, id: requester_group.id, itil_requester_group: {name: grp_name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
          filter_data: "[{\"name\": \"departments\", \"operator\": \"includes_any\", \"value\": \"7\"}]", filter: "end", name: "departments", operator: "includes_any", value: "7" }
        expect(response).to redirect_to(action: :edit)
      end

      it "Manual requester group with requesters addition" do
        @requester1 = add_new_user(@account)
        @requester2 = add_new_user(@account)
        manual_requester_group = add_manual_requester_group(@account, {requester_id: [@requester1.id, @requester2.id]})
        manual_requester_group.update(workspace_id: workspace_id)
        name = Faker::Lorem.characters(number: 30)
        put :update, params: { workspace_id: workspace_id, id: manual_requester_group.id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: "true", requesters_list: "#{@requester2.id}"} }
        req_group = @account.requester_groups.find(manual_requester_group.id)
        expect(req_group).not_to eql(nil)
        expect(req_group.requester_ids).to include(@requester1.id)
        expect(req_group.requester_ids).not_to include(@requester2.id)
      end

      it 'should redirect admin route after update in feature enabled for ESM cases' do
        description = Faker::Lorem.paragraph
        put :update, params: { workspace_id: workspace_id, id: requester_group.id, itil_requester_group: {name: requester_group.name, description: description, manual_addition: 'false'}, match_type: "all",
            filter_data: "[{\"name\": \"departments\", \"operator\": \"includes_any\", \"value\": \"7\"}]", filter: "end", name: "departments", operator: "includes_any", value: "7" }
        expect(response).to redirect_to(workspaces_admin_requester_groups_path(workspace_id))
      end

      it 'should redirect itil route after update in feature disabled for ESM cases' do
        description = Faker::Lorem.paragraph
        put :update, params: { workspace_id: workspace_id, id: requester_group.id, itil_requester_group: {name: requester_group.name, description: description, manual_addition: 'false'}, match_type: "all",
            filter_data: "[{\"name\": \"departments\", \"operator\": \"includes_any\", \"value\": \"7\"}]", filter: "end", name: "departments", operator: "includes_any", value: "7" }
        expect(response).to redirect_to(workspaces_admin_requester_groups_path(workspace_id))
      end

      it "Update automatic member addition - with email domain filter - success test" do
        test_user = add_new_user(@account)
        name = Faker::Lorem.characters(number: 30)
        user_email = Faker::Internet.email
        email_domain = user_email.split('@').last
        post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
          filter_data: [{ name: 'email_domains', operator: 'is', value: email_domain }].to_json , filter: "end", name: "email_domains", operator: "is", value: email_domain }
        requester_group = @account.requester_groups.find_by(name: name)
        user_email = Faker::Internet.email
        email_domain = user_email.split('@').last
        post :update, params: { workspace_id: workspace_id, id: requester_group.id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
          filter_data: [{ name: 'email_domains', operator: 'is', value: email_domain }].to_json , filter: "end", name: "email_domains", operator: "is", value: email_domain }
        Sidekiq::Testing.inline! do
          test_user.update!(email: user_email)
          requester_group = @account.requester_groups.find_by(name: name)
          expect(requester_group.requester_ids).to include(test_user.id)
        end
      end
    end

    describe '#destroy' do
      include_examples 'destroy'
    end

    describe '#fetch_groups' do
      include_examples 'fetch_groups'
    end

    describe '#show_members' do
      include_examples 'show_members'
    end

    context 'Resticted User Fields' do
      it 'updates the requester group fields successfully' do
        description = Faker::Lorem.paragraph
        put :update, params: { workspace_id: workspace_id, id: requester_group.id, itil_requester_group: {name: requester_group.name, description: description, manual_addition: 'false'}, match_type: 'all',
          filter_data: '[{"name": "departments", "operator": "includes_any", "value": "7"}]', filter: 'end', name: 'departments', operator: 'includes_any', value: '7' }
        assert_response(302)
        expect(flash[:error]).to be_nil
      end

      it 'updates manual requester group without adding requesters' do
        description = Faker::Lorem.paragraph
        put :update, params: { workspace_id: workspace_id, id: manual_requester_group.id, itil_requester_group: {name: manual_requester_group.name, description: description, manual_addition: 'true'} }
        @account.requester_groups.find(manual_requester_group.id).description.should be_eql(description)
        assert_response(302)
        expect(flash[:error]).to be_nil
      end

      it 'fails to update with restricted fields' do
        allow_any_instance_of(Itil::RequesterGroupsController).to receive(:restricted_fields?).and_return(true)
        description = Faker::Lorem.paragraph
        put :update, params: { workspace_id: workspace_id, id: requester_group.id, itil_requester_group: {name: requester_group.name, description: description, manual_addition: 'false'}, match_type: 'all',
          filter_data: '[{"name": "departments", "operator": "includes_any", "value": "7"}]', filter: 'end', name: 'departments', operator: 'includes_any', value: '7' }
        expect(flash[:error]).to eq(I18n.t('admin.workflow.restricted_fields_present', restricted_fields: 'departments'))
        assert_response(302)
      end

      it 'renders the edit page for manual group with privilege' do
        allow_any_instance_of(User).to receive(:privilege?)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_restricted_field_group_placeholders).and_return(true)
        get :edit, params: { workspace_id: workspace_id, id: manual_requester_group.id }
        expect(assigns(:has_restricted_fields)).to be(nil)
      end

      it 'renders the edit page with privilege' do
        allow_any_instance_of(User).to receive(:privilege?)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_restricted_field_group_placeholders).and_return(true)
        get :edit, params: { workspace_id: workspace_id, id: requester_group.id }
        expect(assigns(:has_restricted_fields)).to be(false)
      end

      it 'should filter the restricted fields in edit page without privilege' do
        allow_any_instance_of(User).to receive(:privilege?)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_restricted_field_group_placeholders).and_return(false)
        contact_field = Account.current.contact_fields.first
        requester_group.filter_data[:filters].push({'name': contact_field.name, 'operator': 'includes_any', 'value': ['test']})
        requester_group.save
        get :edit, params: { workspace_id: workspace_id, id: requester_group.id }
        expect(assigns(:filter_input).length).not_to be_nil
      end
    end
  end

  context 'when account mode is MSP', account_mode: :msp do
    before(:each) do
      log_in(@agent)
      allow_any_instance_of(Workspace::Path::WebPath).to(receive(:matches?).and_return(true))
    end
    let(:requester_group) { add_requester_group(@account) }
    let(:manual_requester_group) { add_manual_requester_group(@account) }

    context 'accessing requester_groups in the global workspace' do
      before(:each) do
        Account.current.global_workspace_from_cache.make_current
      end

      describe '#new' do
        include_examples 'new'

        it 'renders global filter data' do
          get :new, params: { workspace_id: workspace_id }
          filter_data = JSON.parse(controller.instance_variable_get(:@filter_defs))
          filter_name = filter_data.map { |f| f['name'] }
          expect(filter_name).to include('job_title', 'language', 'time_zone', 'email_domains', 'vip_user', 'belongs_to_workspace_ids')
        end

        context 'when msp_enabled is true' do
          before do
            allow_any_instance_of(Account).to(receive(:features_included?).and_return(false))
            allow_any_instance_of(Account).to(receive(:features_included?).with(:msp_plugin).and_return(true))
          end

          it 'renders global filter data' do
            get :new, params: { workspace_id: workspace_id }
            filter_data = JSON.parse(controller.instance_variable_get(:@filter_defs))
            filter_name = filter_data.map { |f| f['name'] }
            expect(filter_name).to include('job_title', 'language', 'time_zone', 'email_domains', 'vip_user', 'belongs_to_workspace_ids')
          end
        end
      end

      describe '#index' do
        include_examples 'index'
      end

      describe '#edit' do
        include_examples 'edit'

        it 'should render the edit with client details' do
          client_requester_group = create_requester_group(@account, {match_type: "all", filters: [{"name" => "belongs_to_workspace_ids", "operator" => "includes_any", "value" => [workspace_id]}]})
          get :edit, params: { workspace_id: workspace_id, id: client_requester_group.id }
          expect(response).to render_template("itil/requester_groups/edit")
          saved_meta_data = JSON.parse(controller.instance_variable_get(:@saved_meta_data))
          expected_managers = [{ "id" => Workspace.current.display_id, "name" => Workspace.current.name }]
          expect(saved_meta_data['belongs_to_workspace_ids']).to eql(expected_managers)
        end

        it 'should not render the hash when the value of filter data is incorrect' do
          # Avoid Faker::Lorem.characters: it can start with a digit, and get_saved_data uses value.to_i (e.g. "3x".to_i => 3).
          invalid_param = "not-a-workspace-#{SecureRandom.hex(16)}"
          client_requester_group = create_requester_group(@account, {match_type: "all", filters: [{"name" => "belongs_to_workspace_ids", "operator" => "includes_any", "value" => [invalid_param]}]})
          get :edit, params: { workspace_id: workspace_id, id: client_requester_group.id }
          saved_meta_data = JSON.parse(controller.instance_variable_get(:@saved_meta_data))
          expect(response).to render_template("itil/requester_groups/edit")
          expect(saved_meta_data['belongs_to_workspace_ids']).to eql([])
        end
      end

      describe '#create' do
        include_examples 'create'

        it 'successfully creates the group with the Client' do
          name = Faker::Lorem.characters(number: 30)
          post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
            filter_data: "[{\"name\": \"belongs_to_workspace_ids\", \"operator\": \"includes_any\", \"value\": [\"1\"]}]", filter: "end", name: "belongs_to_workspace_ids", operator: "includes_any", value: ["1"] }
          expect(@account.requester_groups.find_by(name: name)).not_to be_nil
          @account.requester_groups.where(name: name).length.should be_eql(1)
        end

        it "Create automatic member addition - with email domain filter - success test" do
          name = Faker::Lorem.characters(number: 30)
          user_email = Faker::Internet.email
          email_domain = user_email.split('@').last
          post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
            filter_data: [{ name: 'email_domains', operator: 'is', value: email_domain }].to_json , filter: "end", name: "email_domains", operator: "is", value: email_domain }
          Sidekiq::Testing.inline! do
            test_user = add_new_user(@account, email: user_email)
            test_user.reload
            requester_group = @account.requester_groups.find_by(name: name)
            expect(requester_group.requester_ids).to include(test_user.id)
          end
        end

        it "Create automatic member addition - with does_not_includes job_title condition - failure test" do
          name = Faker::Lorem.characters(number: 30)
          job_title = Faker::Lorem.characters(number: 10)
          post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
                filter_data: [{ name: 'job_title', operator: 'does_not_include', value: [job_title] }].to_json , filter: "end", name: "job_title", operator: "does_not_include", value: [job_title], field_type: "custom_operator_list" }
          Sidekiq::Testing.inline! do
            test_user = add_new_user(@account, job_title: "#{Faker::Lorem.characters(number: 10)}")
            test_user.reload
            requester_group = @account.requester_groups.find_by(name: name)
            expect(requester_group.requester_ids).to include(test_user.id)
          end
        end

        it "Create automatic member addition - with any of these job_title condition - success test" do
          name = Faker::Lorem.characters(number: 30)
          job_title = Faker::Lorem.characters(number: 10)
          post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
                filter_data: [{ name: 'job_title', operator: 'any_of', value: [job_title] }].to_json , filter: "end", name: "job_title", operator: "any_of", value: [job_title] }
          Sidekiq::Testing.inline! do
            test_user = add_new_user(@account, job_title: job_title)
            test_user.reload
            requester_group = @account.requester_groups.find_by(name: name)
            expect(requester_group.requester_ids).to include(test_user.id)
          end
        end
      end

      describe '#update' do

        let(:test_user) { add_new_user(@account, {workspace_id: workspace_id}) }

        include_examples 'update'

        it 'successfully updates the group description' do
          description = Faker::Lorem.paragraph
          put :update, params: { workspace_id: workspace_id, id: requester_group.id, itil_requester_group: {name: requester_group.name, description: description, manual_addition: 'false'}, match_type: "all",
            filter_data: "[{\"name\": \"belongs_to_workspace_ids\", \"operator\": \"includes_any\", \"value\": \"1\"}]", filter: "end", name: "belongs_to_workspace_ids", operator: "includes_any", value: "1" }
          @account.requester_groups.find(requester_group.id).description.should be_eql(description)
        end

        it 'should redirect admin route after update in feature enabled for ESM cases' do
          description = Faker::Lorem.paragraph
          put :update, params: { workspace_id: workspace_id, id: requester_group.id, itil_requester_group: {name: requester_group.name, description: description, manual_addition: 'false'}, match_type: "all",
              filter_data: "[{\"name\": \"belongs_to_workspace_ids\", \"operator\": \"includes_any\", \"value\": [\"1\"]}]", filter: "end", name: "belongs_to_workspace_ids", operator: "includes_any", value: ["1"] }
          expect(response).to redirect_to(workspaces_admin_requester_groups_path(workspace_id))
        end

        it "Update automatic member addition - with email domain filter - success test" do
          test_user = add_new_user(@account, { workspace_id: workspace_id })
          name = Faker::Lorem.characters(number: 30)
          user_email = Faker::Internet.email
          email_domain = user_email.split('@').last
          post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
            filter_data: [{ name: 'email_domains', operator: 'is', value: email_domain }].to_json , filter: "end", name: "email_domains", operator: "is", value: email_domain }
          requester_group = @account.requester_groups.find_by(name: name)
          user_email = Faker::Internet.email
          email_domain = user_email.split('@').last
          Sidekiq::Testing.inline! do
            post :update, params: { workspace_id: workspace_id, id: requester_group.id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
              filter_data: [{ name: 'email_domains', operator: 'is', value: email_domain }].to_json , filter: "end", name: "email_domains", operator: "is", value: email_domain }
            test_user.update!(email: user_email)
            requester_group = @account.requester_groups.find_by(name: name)
            expect(requester_group.requester_ids).to include(test_user.id)
          end
        end
      end

      describe '#destroy' do
        include_examples 'destroy'
      end

      describe '#fetch_groups' do
        include_examples 'fetch_groups'
      end

      describe '#show_members' do
        include_examples 'show_members'
      end
    end

    context 'accessing requester_groups in the msp client' do
      before(:each) do
        @primary_workspace = @account.msp_client.make_current
        requester_group.update(workspace_id: @primary_workspace.display_id)
        manual_requester_group.update(workspace_id: @primary_workspace.display_id)
      end

      describe '#new' do
        include_examples 'new'

        it 'renders local filter data' do
          get :new, params: { workspace_id: workspace_id }
          filter_data = JSON.parse(controller.instance_variable_get(:@filter_defs))
          filter_name = filter_data.map { |f| f['name'] }
          expect(filter_name).to include('departments', 'job_title', 'location', 'language', 'time_zone', 'reporting_manager_id', 'email_domains', 'vip_user')
        end

        context 'when msp_enabled is true' do
          before do
            allow_any_instance_of(Account).to(receive(:features_included?).and_return(false))
            allow_any_instance_of(Account).to(receive(:features_included?).with(:msp_plugin).and_return(true))
          end

          it 'renders global filter data' do
            get :new, params: { workspace_id: workspace_id }
            filter_data = JSON.parse(controller.instance_variable_get(:@filter_defs))
            filter_name = filter_data.map { |f| f['name'] }
            expect(filter_name).to include('departments', 'job_title', 'location', 'language', 'time_zone', 'reporting_manager_id', 'email_domains', 'vip_user')
          end
        end
      end

      describe '#index' do
        include_examples 'index'
      end

      describe '#edit' do
        include_examples 'edit'
      end

      describe '#create' do
        include_examples 'create'

        it 'fails department and renders the new template and ensures only one requester group is created' do
          @account.features.department_search.create
          name = requester_group.name
          post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
            filter_data: "[{\"name\": \"job_title\", \"operator\": \"includes_any\", \"value\": [\"Manager\"]}, {\"name\": \"department\", \"value\": \"Department\"}]", filter: "end", name: "job_title", operator: "includes_any", value: ["Manager"] }
          expect(response).to render_template("itil/requester_groups/new")
          expect(@account.requester_groups.where(name: name).length).to eq(1)
          @account.features.department_search.destroy
        end

        it "Create automatic member addition - with does_not_includes department condition - success test" do
          name = Faker::Lorem.characters(number: 30)
          dept = create_itil_department
          Sidekiq::Testing.inline! do
            post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
                  filter_data: [{ name: 'departments', operator: 'does_not_include', value: [dept.id.to_s] }].to_json , filter: "end", name: "departments", operator: "does_not_include", value: [dept.id.to_s] }
            test_user = add_new_user(@account, {workspace_id: workspace_id})
            test_user.reload
            requester_group = @account.requester_groups.find_by(name: name)
            expect(requester_group.requester_ids).to include(test_user.id)

            # remove from the requester group when department got added to user
            dept_assigned = {department_users_attributes: {department_id: dept.id.to_s }}
            test_user.update!(dept_assigned)
            expect(requester_group.reload.requester_ids).not_to include(test_user.id)
          end
        end

        it "Create automatic member addition - with email domain filter - success test" do
          name = Faker::Lorem.characters(number: 30)
          user_email = Faker::Internet.email
          email_domain = user_email.split('@').last
          Sidekiq::Testing.inline! do
            post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
              filter_data: [{ name: 'email_domains', operator: 'is', value: email_domain }].to_json , filter: "end", name: "email_domains", operator: "is", value: email_domain }
            test_user = add_new_user(@account, {email: user_email, workspace_id: workspace_id})
            requester_group = @account.requester_groups.find_by(name: name)
            expect(requester_group.requester_ids).to include(test_user.id)
          end
        end

        it "Create automatic member addition - with does_not_includes job_title condition - failure test" do
          name = Faker::Lorem.characters(number: 30)
          job_title = Faker::Lorem.characters(number: 10)
          post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
                filter_data: [{ name: 'job_title', operator: 'does_not_include', value: [job_title] }].to_json , filter: "end", name: "job_title", operator: "does_not_include", value: [job_title], field_type: "custom_operator_list" }
          Sidekiq::Testing.inline! do
            test_user = add_new_user(@account, {job_title: "#{Faker::Lorem.characters(number: 10)}", workspace_id: workspace_id})
            test_user.reload
            requester_group = @account.requester_groups.find_by(name: name)
            expect(requester_group.requester_ids).to include(test_user.id)
          end
        end

        it "Create automatic member addition - with any of these job_title condition - success test" do
          name = Faker::Lorem.characters(number: 30)
          job_title = Faker::Lorem.characters(number: 10)
          post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
                filter_data: [{ name: 'job_title', operator: 'any_of', value: [job_title] }].to_json , filter: "end", name: "job_title", operator: "any_of", value: [job_title] }
          Sidekiq::Testing.inline! do
            test_user = add_new_user(@account, {job_title: job_title, workspace_id: workspace_id})
            test_user.reload
            requester_group = @account.requester_groups.find_by(name: name)
            expect(requester_group.requester_ids).to include(test_user.id)
          end
        end
      end

      describe '#update' do

        let(:test_user) { add_new_user(@account, {workspace_id: workspace_id}) }

        include_examples 'update'

        it 'successfully updates the group description' do
          description = Faker::Lorem.paragraph
          put :update, params: { workspace_id: workspace_id, id: requester_group.id, itil_requester_group: {name: requester_group.name, description: description, manual_addition: 'false'}, match_type: "all",
            filter_data: "[{\"name\": \"departments\", \"operator\": \"includes_any\", \"value\": \"7\"}]", filter: "end", name: "departments", operator: "includes_any", value: "7" }
          @account.requester_groups.find(requester_group.id).description.should be_eql(description)
        end

        it 'fails when the group name is already taken' do
          req_grp = add_requester_group(@account)
          req_grp.update(workspace_id: workspace_id)
          grp_name = req_grp.name
          put :update, params: { workspace_id: workspace_id, id: requester_group.id, itil_requester_group: {name: grp_name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
            filter_data: "[{\"name\": \"departments\", \"operator\": \"includes_any\", \"value\": \"7\"}]", filter: "end", name: "departments", operator: "includes_any", value: "7" }
          expect(response).to redirect_to(action: :edit)
        end

        it 'should redirect admin route after update in feature enabled for ESM cases' do
          description = Faker::Lorem.paragraph
          put :update, params: { workspace_id: workspace_id, id: requester_group.id, itil_requester_group: {name: requester_group.name, description: description, manual_addition: 'false'}, match_type: "all",
              filter_data: "[{\"name\": \"departments\", \"operator\": \"includes_any\", \"value\": \"7\"}]", filter: "end", name: "departments", operator: "includes_any", value: "7" }
          expect(response).to redirect_to(workspaces_admin_requester_groups_path(workspace_id))
        end

        it 'should redirect itil route after update in feature disabled for ESM cases' do
          description = Faker::Lorem.paragraph
          put :update, params: { workspace_id: workspace_id, id: requester_group.id, itil_requester_group: {name: requester_group.name, description: description, manual_addition: 'false'}, match_type: "all",
              filter_data: "[{\"name\": \"departments\", \"operator\": \"includes_any\", \"value\": \"7\"}]", filter: "end", name: "departments", operator: "includes_any", value: "7" }
          expect(response).to redirect_to(workspaces_admin_requester_groups_path(workspace_id))
        end

        it "Update automatic member addition - with email domain filter - success test" do
          test_user = add_new_user(@account, {workspace_id: workspace_id})
          name = Faker::Lorem.characters(number: 30)
          user_email = Faker::Internet.email
          email_domain = user_email.split('@').last
          post :create, params: { workspace_id: workspace_id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
            filter_data: [{ name: 'email_domains', operator: 'is', value: email_domain }].to_json , filter: "end", name: "email_domains", operator: "is", value: email_domain }
          requester_group = @account.requester_groups.find_by(name: name)
          user_email = Faker::Internet.email
          email_domain = user_email.split('@').last
          post :update, params: { workspace_id: workspace_id, id: requester_group.id, itil_requester_group: {name: name, description: Faker::Lorem.paragraph, manual_addition: 'false'}, match_type: "all",
            filter_data: [{ name: 'email_domains', operator: 'is', value: email_domain }].to_json , filter: "end", name: "email_domains", operator: "is", value: email_domain }
          Sidekiq::Testing.inline! do
            test_user.update!(email: user_email)
            requester_group = @account.requester_groups.find_by(name: name)
            expect(requester_group.requester_ids).to include(test_user.id)
          end
        end
      end

      describe '#validate_update_placeholders' do
        context 'when requester group got valid filter data' do
          it 'call validate_placeholders' do
            req_grp = create_requester_group(@account, { workspace_id: "3", filters: [{"name" => "belongs_to_workspace_ids", "operator" => "includes_any", "value" => [workspace_id]}], workspace_id: "3" })
            allow(controller).to receive(:params).and_return({ id: req_grp.id })
            expect(controller).to receive(:validate_placeholders)
            controller.send(:validate_update_placeholders)
          end
        end
        context 'when filters not present' do
          it 'does not call validate_placeholders' do
            req_grp = create_requester_group(@account, { filters: [], workspace_id: "3" })
            allow(controller).to receive(:params).and_return({ id: req_grp.id })
            expect(controller).not_to receive(:validate_placeholders)
            controller.send(:validate_update_placeholders)
          end
        end
        context 'when requester group does not exists' do
          it 'does not call validate_placeholders' do
            allow(controller).to receive(:params).and_return({ id: 0 })
            expect(controller).not_to receive(:validate_placeholders)
            controller.send(:validate_update_placeholders)
          end
        end
        context 'when filter data not present' do
          it 'does not call validate_placeholders' do
            req_grp = add_manual_requester_group(@account, {workspace_id: "3"})
            allow(controller).to receive(:params).and_return({ id: req_grp.id })
            expect(controller).not_to receive(:validate_placeholders)
            controller.send(:validate_update_placeholders)
          end
        end
      end

      describe '#destroy' do
        include_examples 'destroy'
      end

      describe '#fetch_groups' do
        include_examples 'fetch_groups'
      end

      describe '#show_members' do
        include_examples 'show_members'
      end
    end
  end
end
