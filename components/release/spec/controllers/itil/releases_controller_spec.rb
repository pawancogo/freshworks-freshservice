require_relative '../../spec_helper'

describe Itil::ReleasesController do
  include Itil::ReleaseHelper
  include Itil::ProblemHelper
  include Itil::ChangeHelper
  include GroupHelper
  include RolesHelper
  include Cmdb::CmdbTestHelper
  include Itil::ItilModuleHelper
  include Cmdb::ProductHelper
  include EmailConfigsHelper

  setup :activate_authlogic
  let(:release) { create_release({:requester_id => @agent.id}) }
  let(:module_name) {"release"}

  let(:user) do
    Workspace.primary_workspace.make_current
    ws_info = {
      workspace_info: [
        { workspace_id: Workspace.current.display_id, observer_of: [], member_of: [], roles: [{ role_id: @account.roles.find_by(name: SpecConstants::SUPERVISOR)&.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']  }] }
      ]
    }
    add_test_esm_agent(@account, ws_info)
  end
  let(:department_1) {create_itil_department}
  let(:department_2) {create_itil_department}

  before_all do
    Workspace.primary_workspace.make_current
    ws_info = {
      workspace_info: [
        { workspace_id: Workspace.current.display_id, observer_of: [], member_of: [], roles: [{ role_id: @account.roles.find_by(name: SpecConstants::SUPERVISOR)&.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']  }] }
      ]
    }
    @agent = add_test_esm_agent(@account, ws_info)
    @agent.release_ui_preference = TicketConstants::CARD_VIEW
    @agent.save!(validate: false)
  end

  before(:each) do
    log_in(@agent)
  end

  context "CRUD Operations" do

      describe "#index" do

        it_behaves_like 'index and assign APIs negative cases', module_name: :release

        context "when format is html" do

          it "should go to the index page" do
            get :index
            response.should render_template "itil/releases/index"
            response.body.should =~ /New & My Open Releases/
          end
        end

        context "when format is js" do

          it "should go to the index page" do
            get :index, format: "js"
            response.should render_template "itil/releases/index"
            response.body.should =~ /New & My Open Releases/
          end
        end

        context "when format is json" do

          it "should go to the index page" do
            get :index, format: "json"
            expect(response).to be_successful
          end
        end
    end

      it "should not set random filters in cookies" do
        random_filter_name = "random_filter_name_random_filter_name_random_filter_name_random_filter_name_random_filter_name_random_filter_name"
        random_order_type = "random_order_type_random_order_type_random_order_type_random_order_type"
        random_order = "random_order_random_order_random_order_random_order_random_order"
        get :index, params: { filter_name: random_filter_name, wf_order_type: random_order_type, wf_order: random_order }
        cookies["releases_filter_name"].should_not eq(random_filter_name)
        cookies["releases_wf_order_type"].should_not eq(random_order_type)
        cookies["releases_wf_order"].should_not eq(random_order)
      end

      it "should set proper filters in cookies" do
        cookies.clear
        get :index
        cookies["releases_filter_name"].should eql("my_open")
        cookies["releases_wf_order_type"].should eql("desc")
        cookies["releases_wf_order"].should eql("created_at")
      end

      it "should set instance variable failed_item_hash on bulk action failure" do
        allow_any_instance_of(Itil::ReleasesController).to receive(:card_view?).and_return(true)
        release = create_release
        failed_item_hash_value = [{:error_heading => "Assign to members of the group",
                                :failed_items => [release]}]
        get :index, params: {}, session: nil, flash: { :bulk_failed_items_hash => {:invalid_agent_group_items => [release.display_id]} }
        assigns(:failed_item_hash).should be_eql(failed_item_hash_value)
        release.destroy
      end

      it "new" do
        get :new
        response.should render_template "itil/releases/new"
        response.body.should =~ /Create New Release/
      end

      it "show" do
        get :show, params: { :id => release.display_id }
        response.body.should =~ /#{release.description_html}/
      end

      it "should load releases before nullifcation of email config destroy" do
        email_config = create_email_config
        release.email_config_id = email_config.id
        release.save
        email_config.destroy
        get :show, params: { id: release.display_id }
        response.status.should eql 200
        release.reload.email_config_id.should eql email_config.id
      end

      it_behaves_like 'itil_notifications', module_name: :release
      describe "create" do
        it "create" do
          now = (Time.now.to_f*1000).to_i
          post :create, params: { :itil_release => {:email => Faker::Internet.email,
                                             :requester_id => "",
                                             :subject => "New release #{now}",
                                             :status => "2",
                                             :priority => "1",
                                             :group_id => "",
                                             release_body_attributes: {"description_html" => "<p>Testing</p>"},
                                             planned_start_date: DateTime.now,
                                             planned_end_date: DateTime.now + 3.days,
                                             planned_effort: 3
                                          } }
          @account.releases.find_by(subject: "New release #{now}").should be_an_instance_of(Itil::Release)
        end

        it "should create a new release with department as users first department when department is not set" do
              log_in(user)
              user_id = user.id
              department_1.department_users.create(:user_id => user_id)
              post :create, params: { :itil_release => release_params }
              release = @account.releases.find_by(requester_id: user_id)
              release.department_id.should eql department_1.id
          end

          it "should associate a release to a department set by a user" do
              post :create, params: { :itil_release => release_params(:department_id => department_2.id) }
              release = @account.releases.find_by(department_id: department_2.id)
              release.should_not eql nil
          end
      end

      describe "update" do

        it "update" do
          now = (Time.now.to_f*1000).to_i
          put :update, params: { :id => release.display_id,
                         :itil_release => { :email => Faker::Internet.email,
                                               :subject => "Edited release #{now}",
                                               :status => "2",
                                               :priority => "3",
                                               :group_id => "5",
                                               :release_body_attributes => {
                                                :id => "#{release.id}",
                                                :description_html => "<blockquote style=\"margin: 0 0 0 40px; border: none; padding: 0px;\">Description is also edited</blockquote>"
                                              }
                                          } }
          @account.releases.find_by(subject: "Edited release #{now}").should be_an_instance_of(Itil::Release)
        end

        it "should update the department" do
          put :update, params: { :id => release.display_id, :itil_release => release_params(:department_id => department_1.id) }
          release.reload
          release.department_id.should eql department_1.id
        end

        it "should update planned attributes" do
          start_date = DateTime.now
          end_date = DateTime.now + 3.days
          effort = "3h 30m"
          put :update, params: { id: release.display_id, itil_release: { planned_start_date: start_date,
          planned_end_date: end_date, planned_effort: effort } }
          release.reload
          release.planned_start_date.to_i.should eql start_date.to_i
          release.planned_end_date.to_i.should eql end_date.to_i
          release.planned_effort.should eql "3h 30m"
        end
      end

      it "delete" do

        delete :destroy, params: { :id => release.display_id }
        @account.releases.find_by(display_id: release.display_id).deleted.should be_truthy
      end

  end

  context "Linking the Changes" do

      it "should not list the changes for restricted user" do
        @account.roles.find_by(name: 'Restricted changes role')&.delete
        custom_role_without_change = create_role({ name: 'Restricted changes role', privilege_list: user.abilities - [:view_changes] })
        Workspace.primary_workspace.make_current
          ws_info = {
            workspace_info: [
              { workspace_id: Workspace.current.display_id, observer_of: [], member_of: [], roles: [{ role_id: custom_role_without_change.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']  }] }
            ]
          }
        new_user = add_test_esm_agent(@account, ws_info)
        log_in(new_user)
        get :list_changes, params: { id: release.id }
        response.body.should =~ /You are not allowed to access this page!/
      end

      it "link a change" do
        change = create_change(:subject => Faker::Lorem.words(number: 2).join(" "))

        put :link_change, params: {id: release.display_id, itil_item: [change.id], multiple: "true", mod: "change"}
        change.reload
        change.release_id.should eql release.id
        response.should redirect_to "/itil/releases/#{release.display_id}#associations"
      end

      it "link multiple changes" do
        changes = []
        3.times do
          changes << create_change(:subject => Faker::Lorem.words(number: 2).join(" "))
        end

        put :link_change, params: {id: release.display_id, itil_item: changes.map(&:id), multiple: "true", mod: "change"}
        changes_release_ids = changes.collect do |change|
          change.reload
          change.release_id
        end
        (changes_release_ids.uniq!).size.should eql 1
        changes_release_ids[0].should eql release.id
        response.should  redirect_to "/itil/releases/#{release.display_id}#associations"
      end

      it "listing changes linked to detach" do

        change = create_change
        change.update(release_id: release.id)
        get :load_detach, params: { id: release.display_id, type: "change", module_id: change.display_id }
        response.should render_template "itil/shared/_detach_module"
        response.body.should =~ /#{change.subject}/
      end

      it "unlink a change" do

        change = create_change
        change.update(:release_id => release.id)
        put :unlink_change, params: {id: release.display_id, module_id: change.id, type: "change"}
        change.reload
        change.release_id.should eql nil
        # TODO : check the content of the response after redirection
        response.should  redirect_to "/itil/releases/#{release.display_id}#associations"
      end

  end

  context "Bulk Actions" do
      it_behaves_like 'pick items from PCR', module_name: :release

      it "Pick release for current user" do

        @request.env['HTTP_REFERER'] = root_url
        notice = I18n.t("itil.release.flash.assigned_to_you")
        # we strip out all the {{data}}
        notice = notice.gsub /\%{\w+}/,""
        put :pick_releases, params: { ids: [release.display_id], id: "multiple"}
        response.should redirect_to root_url
        flash[:notice].should =~ /#{notice}/
        get :assign_to_agent
        response.should render_template "itil/releases/_assign_agent"
      end

      it "assign a release to agent" do

        put :assign, params: {id: release.display_id, owner_id: @agent.id}
        release.reload
        notice = I18n.t('item_noun',:module =>  "release" ,:count => 1)
        release.owner_id.should eql @agent.id
        response.should redirect_to itil_release_path(release)
        flash[:notice].should =~ /#{notice}/
      end

      it "assign multiple releases to agent" do
        request.env["HTTP_REFERER"] = '/previous_page'
        releases = []
        3.times do
          releases << create_release
        end
        release_ids = releases.map(&:display_id)
        put :assign, params: {ids: release_ids, owner_id: @agent.id, :id => 'multiple'}
        response.body.should =~ /previous_page/
      end

  end

  context "Quick Assign" do

      it "release to an agent" do

        patch :quick_assign, params: { assign: "agent", value: @agent.id, id: release.display_id}
        response.body.should be_eql({:success => true}.to_json)
        @account.releases.find_by(display_id: release.display_id).owner_id.should eql(@agent.id)
      end

      it "release to none" do

        patch :quick_assign, params: { assign: "agent", value: "-", id: release.display_id}
        response.body.should be_eql({:success => true}.to_json)
        @account.releases.find_by(display_id: release.display_id).owner_id.should eql nil
      end

      it "release's status" do

        patch :quick_assign, params: { assign: "status", value: "2", id: release.display_id}
        response.body.should be_eql({:success => true}.to_json)
        @account.releases.find_by(display_id: release.display_id).status.should eql 2
      end

      it "release's priority" do

        patch :quick_assign, params: { assign: "priority", value: "3", id: release.display_id}
        response.body.should be_eql({:success => true}.to_json)
        @account.releases.find_by(display_id: release.display_id).priority.should eql 3
      end

      it "release's field which is not supported for quick_assign" do
        put :quick_assign, params: { assign: "dummy_field", value: "_", id: release.display_id}
        response.body.should be_eql({:success => false}.to_json)
      end

  end

  context 'ITSM Client ACL Access Control' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
      stub_private_api
    end

    after(:each) do
      stub_public_api
    end

    let(:workspace) { Workspace.primary_workspace }
    let(:release) { create_release(workspace_id: workspace.display_id, requester_id: @agent.id) }

    it 'should update release to an agent succesfully' do
      patch :quick_assign, params: { assign: 'agent', value: @agent.id, id: release.display_id}
      expect(response).to have_http_status(:ok)
      expect(release.reload.owner_id).to eq(@agent.id)
    end
  end

  context "Tab Views listing" do

      it "associated notes" do

        note_params = { :to_emails=>[Faker::Internet.email], :body=> Faker::Lorem.paragraph,
              :notable_type=>"Itil::Release", :notable_id=> "#{release.id}"}
        note = create_itil_note(note_params)
        release.reload
        get :view_tab, params: {"tab_type"=>"notes", "id"=>release.id}
        get :view_tab, params: {"tab_type"=>"notes", "id"=>release.display_id}
        response.should render_template "itil/shared/tabs/_view_notes"
        response.body.should =~ /#{note.body}/

      end

      it "associated tasks" do

        task_params = { :title=> Faker::Lorem.sentence, :description=> Faker::Lorem.paragraph,
              :taskable_type=>"Itil::Release", :taskable_id=> release.id
        }
        task = create_task(task_params)
        release.reload
        get :view_tab, params: {:tab_type=>"tasks", :id=>release.display_id}
        response.should render_template "itil/shared/tabs/_view_tasks"
        response.body.should =~ /#{task.title}/

      end

      it "associated changes" do

        linked_changes = []
        5.times do
          change = create_change(:subject => Faker::Lorem.words(number: 2).join(" "))
          change.update(:release_id => release.id)
          linked_changes << change
        end
        release.reload
        get :view_tab, params: {:tab_type => "changes", :id => release.display_id}
        response.should render_template "itil/shared/tabs/_view_changes"
        linked_changes.each do |change|
          response.body.should =~ /#{change.subject}/
        end
      end

      it "associated CIs" do

        5.times do
          ci = create_config_item
          create_cmdb_request(item: ci, requestable: release)
        end
        release.reload
        get :view_tab, params: {tab_type: "ci", id: release.display_id}
        response.should render_template "itil/shared/tabs/_view_ci"
        release.config_items.each do |ci|
          response.body.should =~ /#{ci.name}/
        end
      end

      it "release activities" do
        release = create_release(created_at: Time.now)
        get :view_tab, params: {tab_type: "activity", id: release.display_id}
        response.should render_template "itil/shared/tabs/_view_activity"
        # TODO : Add some activities to the release
        release.activities.each do |activity|
          desc = I18n.t activity.short_descr
          date_time = formated_date(activity.created_at,
            {
              :format => :short_day_with_time,
              :include_year => true
            })
          # Workaround
          # desc contains Liquid::Template data
          # eg. "{{user_path}} created the problem. "
          # we strip out all the {{data}}
          desc = desc.gsub /{{\w+}}/,""
          response.body.should =~ /#{desc}/
          response.body.should =~ /#{date_time}/
        end
      end

  end

  context "More dropdown CLOSE option" do

      it "show close form" do
        get :show_close_form, params: { id: release.display_id }
        response.should render_template "itil/releases/_close_form"
        response.body.should =~ /#{release.description[0..246]}/
      end

      context "close release" do

          it "success" do
              post :close, params: {id: release.display_id, itil_release: { status: 5} }
              flash[:notice].should =~ /#{I18n.t("itil.release.close_notice.release_has_been_closed")}/
              response.should redirect_to itil_release_path(release)
              release.reload
              release.status.should eql 5
          end
          #negative_case
          it "failure" do
               post :close, params: {id: release.display_id, itil_release: { priority: 5} }
               response.should redirect_to itil_release_path(release)
               flash[:notice].to_s.should =~ /should be a valid priority/
          end

      end

  end

  context "Link release from change page" do

      it "show release form" do
        change = create_change(:subject => Faker::Lorem.words(number: 2).join(" "))
        get :new_release, params: { id: change.display_id, type: "ticket", redirect_to: itil_change_path(change) }
        response.should render_template "itil/releases/_new_release"
        response.body.should =~ /#{change.subject}/
      end

      it "create release and attach" do
        change = create_change(:subject => Faker::Lorem.words(number: 2).join(" "))
        now = (Time.now.to_f*1000).to_i
        itil_release_attrs = {
          :email => Faker::Internet.email,
          :requester_id => "",
          :subject => "New release #{now}",
          :status => "2",
          :priority => "1",
          :group_id => "",
          :release_body_attributes => {"description_html"=>"<p>Testing</p>"}
        }
        post :create, params: { change_id: change.display_id, itil_release: itil_release_attrs}
        # response.should redirect_to "itil/problems/#{problem.display_id}"
        change.reload
        change.release_id.should_not eql nil
        @account.releases.find(change.release_id).subject.should eql itil_release_attrs[:subject]
      end

  end

  context "other actions" do

        it "should do full paginate" do
          releases = []
          50.times do
            releases << create_release
          end
          get :full_paginate, params: { page: "1" }
          expect(response).to be_successful
          response.should render_template "itil/releases/full_paginate"
          response.body.should =~ /span class='current'.*1.*span/
          response.body.should =~ /a href='\/itil\/releases\?page=2' rel='next'.*2/
          response.body.should =~ /a href='\/itil\/releases\?page=2' class='next_page' rel='next' title=Next/
        end

        it "attach CI" do
          cis = []
          3.times do
            ci = create_config_item
            cis << ci
          end
          xhr :put, :attach_ci, { itil_release: {
            cmdb_requests_attributes: {
              item_ids: (cis.map(&:id)).join(",")
            } }, id: release.display_id }
          expect(response).to be_successful
          response.should render_template "itil/shared/_attach_ci"
          release.cmdb_requests.size.should eql cis.size
          cmdb_request_ci_ids = release.cmdb_requests.map(&:item_id)
          (cis.collect{|ci| ci.id} - cmdb_request_ci_ids).should be_empty
        end

        it "release_summary page" do

          get :release_summary, params: { id: release.display_id }
          response.should render_template "itil/shared/_update_itil_modules"
          response.body.should =~ /#{release.status_name}/
          response.body.should =~ /#{release.priority_name}/
        end

        it "renders completed rjs" do
          get :completed_check, params: { id:release.display_id }
          response.should render_template "itil/releases/_completed"
        end

  end

  describe "default_category" do

        before(:each) do
            @cat_name = Faker::Lorem.characters(number: 30)
            @sub_cat_name = Faker::Lorem.characters(number: 30)
            @item_cat_name = Faker::Lorem.characters(number: 30)
        end

        it "create" do
            itil_release_attrs = {
                      :email => Faker::Internet.email,
                      :requester_id => "",
                      :subject => "New release #{Time.zone.now}",
                      :status => "2",
                      :priority => "1",
                      :group_id => "",
                      :release_body_attributes => {"description_html"=>"<p>Testing</p>"}
                    }
            itil_release_attrs.merge!({:category => @cat_name, :sub_category => @sub_cat_name, :item_category => @item_cat_name })
            post :create, params: { :itil_release => itil_release_attrs }
            @rel = @account.releases.find_by(subject: itil_release_attrs[:subject])
        end

        it "update" do
            put :update, params: { :id => release.display_id, :itil_release => {:category => @cat_name, :sub_category => @sub_cat_name, :item_category => @item_cat_name} }
            @rel = @account.releases.find(release.id)
        end

        after(:each) do
            @rel.category.should be_eql(@cat_name)
            @rel.sub_category.should be_eql(@sub_cat_name)
            @rel.item_category.should be_eql(@item_cat_name)
        end
  end

  describe "Detach asset from release" do
      it "Should detach asset from a release" do
          release.cmdb_requests.clear
          cis = []
          3.times do
            ci = create_config_item
            cis << ci
          end

          xhr :put, :attach_ci, { itil_release: {
            cmdb_requests_attributes: {
              item_ids: (cis.map(&:id)).join(",")
            } }, id: release.display_id }

          release.cmdb_requests.reload.size.should eql cis.size
          cmdb_request_ci_ids = release.cmdb_requests.map(&:item_id)
          cmdb_req_asset_ids = release.config_items.map(&:display_id)

          length = cmdb_req_asset_ids.length

          assetids = cmdb_req_asset_ids[0..length-2]
          remaining_assets = cmdb_req_asset_ids[length-1..length]

          xhr :put, :detach_ci,
                    { itil_release: {
                      asset_ids: assetids
                    },
                    id: release.display_id, format: :json }
          response.body.should be_eql({:success => true}.to_json)

          # verifying the output
          @release = @account.releases.find_by(display_id: release.display_id)
          @release.cmdb_requests.size.should eql remaining_assets.length
          remaining_assets = @release.cmdb_requests.map(&:item_id)

          xhr :put, :detach_ci,
                    { itil_release: {
                      asset_ids: []
                    },
                    id: release.display_id, format: :json }
          response.body.should be_eql({:errors => {:error => "asset_ids are mandatory for detach_ci"}}.to_json)
          xhr :put, :detach_ci,
                    { itil_release: {
                      asset: []
                    },
                    id: release.display_id, format: :json }
          response.body.should be_eql({:errors => {:error => "asset_ids are mandatory for detach_ci"}}.to_json)

          invalid_asset = [assetids[-1]+100, assetids[-1]+200]
          xhr :put, :detach_ci,
                    { itil_release: {
                      asset_ids: invalid_asset
                    },
                    id: release.display_id, format: :json }
          response.body.should be_eql({:errors => {:error => "Invalid asset ids: '#{invalid_asset.join(',')}'"}}.to_json)
      end
  end

  describe "Model rspec for release" do

    before_all do
      release =  @account.releases.new(
          FactoryBot.attributes_for(
            :itil_release,
            :requester_id => @agent.id,
            :planned_start_date_date =>DateTime.now ,
            :planned_end_date_date => DateTime.now + 1.days,
            :work_start_date_date => DateTime.now + 2.days,
            :work_end_date_date => DateTime.now + 3.days
          )
        )
      release.save
    end

    it "should display encoded display_id" do
      release = @account.releases.last
      release.encode_display_id
      release.encode_display_id.should be_eql("[REL-#{release.display_id}]")
    end

    it "should render the indexed json" do
      release = @account.releases.last
      rlse = {}
      rlse = release.to_esv2_json
      rlse.should include release[:subject]
      rlse.should include release[:display_id].to_s
    end

    it "view_privilege" do
      release = @account.releases.last
      allow_any_instance_of(User).to receive(:view_releases).and_return(false)
      release.view_privilege_key.should be_eql :view_releases
    end

    it "edit_privilege" do
      release = @account.releases.last
      allow_any_instance_of(User).to receive(:edit_releases).and_return(false)
      release.edit_privilege_key.should be_eql :edit_releases
    end

    it "release drop" do
      release = @account.releases.last
      release_drop = release.to_liquid
      release_drop.type.should be_eql(Itil::ReleaseConstants.translate_release_type(release.release_type))
      release_drop.url.should_not be_nil
      release_drop.planned_start_date.should_not be_nil
      release_drop.planned_end_date.should_not be_nil
      release_drop.subject.should_not be_nil
      release_drop.status.should_not be_nil
      release_drop.id.should include release.display_id.to_s
      release_drop.requester.should be_eql(release.requester)
      release_drop.agent.should be_nil
      release_drop.group.should be_nil
      release_drop.description.should be_nil
      release_drop.priority.should_not be_nil
      release_drop.department.should be_nil
      release_drop.category_def.should be_nil
      release_drop.sub_category_def.should be_nil
      release_drop.item_category_def.should be_nil
    end

  end

    context "Cases for observer mode" do
        before_all do
          @test_group1 = create_group(@account, {:name => "Spec Testing Grp Helper",agent_list: "#{@agent.id}",observer_list: "#{@agent.id}"})
          @test_group2 = create_group(@account, {:name => "Spec Testing Grp Helper1"})

          @account.add_feature(:agent_assignability)
          @account.reset_feature_from_cache_variable
        end

        it "should assign the responder as nil invalid group agent combo is given" do
          Workspace.primary_workspace.make_current
          ws_info = {
            workspace_info: [
              { workspace_id: Workspace.current.display_id, observer_of: [], member_of: [], roles: [{ role_id: @account.roles.find_by(name: SpecConstants::SUPERVISOR)&.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']  }] }
            ]
          }
          agent1 = add_test_esm_agent(@account, ws_info)
          user1 = add_new_user(@account)
          problem = create_release({owner_id: agent1.id },@group)
          problem.owner_id.should be_nil
        end

        it "shoud throw error when invalid agent group combo is tried in pickup of problems" do
            problem = create_release({},@test_group1)
            put :pick_releases, params: { ids: [problem.display_id], id: "multiple"}
            flash[:bulk_failed_items_hash][:invalid_agent_group_items].should eql([problem.display_id])
            flash[:no_fade_error].should =~ /could not be assigned to you./
        end

        it "shoud throw error when invalid agent group combo is tried in assign of problems" do
            problem = create_release({},@test_group1)
            put :assign, params: {ids: [problem.display_id], owner_id: @agent.id, :id => 'multiple'}
            flash[:bulk_failed_items_hash][:invalid_agent_group_items].should eql([problem.display_id])
            flash[:no_fade_error].should =~ /could not be assigned./
        end
    end

    context "Agent Deactivation" do
        it "should fail release creation if assigning it to deactivated agent" do
          #creating deactivated agent
          Workspace.primary_workspace.make_current
          ws_info = {
            workspace_info: [
              { workspace_id: Workspace.current.display_id, observer_of: [], member_of: [], roles: [{ role_id: @account.roles.find_by(name: SpecConstants::SUPERVISOR)&.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']  }] }
            ],
            role: @account.roles.find_by(name: SpecConstants::SUPERVISOR)&.id
          }
          user = add_test_esm_agent(@account, ws_info)
          user.deleted = true
          user.save
          post :create, params: { itil_release: { email: Faker::Internet.email,
                                        subject: "New release - Agent Deactivation",
                                        status: "2",
                                        priority: "1",
                                        owner_id: user.id.to_s,
                                        release_body_attributes: {description_html: "<p>Testing</p>"}
                                      } }
          expect(response.body).to include("Owner #{I18n.t("js_translations.deactivation.agent_msg")}")
          user.destroy
        end

        it "Responder of release should be nil if release is reopen and assigned it to deactivated agent" do
          Workspace.primary_workspace.make_current
          ws_info = {
            workspace_info: [
              { workspace_id: Workspace.current.display_id, observer_of: [], member_of: [], roles: [{ role_id: @account.roles.find_by(name: SpecConstants::SUPERVISOR)&.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']  }] }
            ],
            role: @account.roles.find_by(name: SpecConstants::SUPERVISOR)&.id
          }
          user = add_test_esm_agent(@account, ws_info)
          release = create_release({owner_id: user.id, status: Itil::ReleaseConstants::COMPLETED})
          #Now making release owner as deactive agent
          user.deleted = true
          user.save
          expect(release.owner_id).to be_eql(user.id)
          release.reload
          #Now reopening release
          release.status = Itil::ReleaseConstants::OPEN
          release.save
          expect(release.owner_id).to be_eql(nil)
          user.destroy
        end

        it "Responder name of the release should be name with deactivated sign" do
          Workspace.primary_workspace.make_current
          ws_info = {
            workspace_info: [
              { workspace_id: Workspace.current.display_id, observer_of: [], member_of: [], roles: [{ role_id: @account.roles.find_by(name: SpecConstants::SUPERVISOR)&.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']  }] }
            ],
            role: @account.roles.find_by(name: SpecConstants::SUPERVISOR)&.id
          }
          user = add_test_esm_agent(@account, ws_info)
          release = create_release({owner_id: user.id, status: Itil::ReleaseConstants::COMPLETED})
          user.deleted = true
          user.save
          release.reload
          expect(release.owner.deactivated_name).to be_eql("#{release.owner.name} (#{I18n.t("js_translations.deactivation.deactivated")})")
          user.destroy
        end
    end

    describe "#detach_changes" do

    let(:release) { create_release }

    it "should detach change incidents" do
      changes = (0..1).inject([]) { |result| result << create_change(release_id: release.id) }
      release.deleted = true
      release.save.should be true
      changes.each { |change| change.reload.release_id.should be_nil }
    end

  end

  describe "#update_change" do

    it "should update change" do
      release= create_release
      change= create_change(release_id: release.id )
      change.reload.release_id.should be_eql release.id
    end

  end

  context "with access control" do
    before(:each) { stub_access_control }
    include_context "itil common roles and items", module_name: :release
    it_behaves_like "index", module_name: :release
    it_behaves_like "show", module_name: :release
    it_behaves_like "destroy", module_name: :release
    it_behaves_like "bulk actions", module_name: :release
    it_behaves_like "update", module_name: :release, parameter: "release_params"
  end

  context 'ESM Enabled Cases' do
    before(:each) do
      @primary_workspace = @account.workspaces.find_by(primary: true).make_current
      @primary_workspace.release_fields.create(get_workspace_default_field(:release)) if !@primary_workspace.release_fields.find_by(name: 'workspace_id')
    end

    it 'should get new release page' do
      @account.features.major_incident.destroy #  TODO: MIM:GA check the leakage point and remove this
      allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return({})
      get :new
      assert_response 200
    end

    it 'should get link release with change page' do
      allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return({})
      change = create_change( { subject: Faker::Lorem.words(number: 2).join(" "), workspace_id: @primary_workspace.display_id })
      get :new_release, params: { redirect_to: "/itil/changes/#{change.display_id}#associations", id: change.display_id }
      assert_response 200
    ensure
      change&.destroy
    end

    it 'should get applyworkspace partial page in new_release page' do
      allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return({})
      custom_text_field = @primary_workspace.release_fields.create({ name: "customtext_#{Time.zone.now}", label: 'CustomText', field_type: 'custom_text', position: 0, type: 'Itil::ReleaseField'})
      get :apply_workspace, params: { itil_release: { email: Faker::Internet.email,
                                             requester_id: '',
                                             subject: Faker::Lorem.words(number: 2).join(" "),
                                             status: Itil::ReleaseConstants::OPEN,
                                             priority: Itil::ReleaseConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                                             group_id: '',
                                             release_body_attributes: { description_html: '<p>Testing</p>' },
                                             planned_effort: 3,
                                             workspace_id: @primary_workspace.display_id
                                          }, format: 'js' }
      assert_response 200
      get :apply_workspace, params: { itil_release: { email: Faker::Internet.email,
                                             requester_id: '',
                                             subject: Faker::Lorem.words(number: 2).join(" "),
                                             status: Itil::ReleaseConstants::OPEN,
                                             priority: Itil::ReleaseConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                                             group_id: '',
                                             planned_effort: 3,
                                             workspace_id: @primary_workspace.display_id,
                                             custom_field_attributes: { "customtext_#{Time.zone.now}" => '' }
                                          }, format: 'js', redirect_to: '/itil/changes/3#associations' }
      assert_response 200
    ensure
      custom_text_field&.destroy
    end

    it 'should get applyworkspace partial page in associations page' do
      allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return({})
      change = create_change( { subject: Faker::Lorem.words(number: 2).join(" "), workspace_id: @primary_workspace.display_id })
      get :apply_workspace, params: { itil_release: { email: Faker::Internet.email,
                                             requester_id: '',
                                             subject: Faker::Lorem.words(number: 2).join(" "),
                                             status: Itil::ReleaseConstants::OPEN,
                                             priority: Itil::ReleaseConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                                             group_id: '',
                                             release_body_attributes: { description_html: '<p>Testing</p>' },
                                             planned_effort: 3,
                                             workspace_id: @primary_workspace.display_id
                                          },
                                          format: 'js',
                                          redirect_to: "/itil/changes/#{change.display_id}#associations",
                                          change_id: change.display_id }
      assert_response 200
      change&.destroy
      change = create_change( { subject: Faker::Lorem.words(number: 2).join(" "), workspace_id: @primary_workspace.display_id })
      get :apply_workspace, params: { itil_release: { email: Faker::Internet.email,
                                             requester_id: '',
                                             subject: Faker::Lorem.words(number: 2).join(" "),
                                             status: Itil::ReleaseConstants::OPEN,
                                             priority: Itil::ReleaseConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                                             group_id: '',
                                             release_body_attributes: { description_html: '<p>Testing</p>' },
                                             planned_effort: 3,
                                             workspace_id: @primary_workspace.display_id
                                          },
                                          format: 'js',
                                          change_id: change.display_id }
      assert_response 200
    ensure
      change&.destroy
    end

    it 'should get filter based releases' do
      get :index, format: 'js'
      assert_response 200
      additional_settings = @account.account_additional_settings_from_cache.additional_settings.merge({single_workspace_mode: true})
      @account.account_additional_settings.update(additional_settings: additional_settings)
      get :index, format: 'js'
      assert_response 200
    end
  end

  context '#ember usecases' do

    # new cases
    it 'should go to the ember new release page if ember is GA' do
      request.cookies['_itildesk_session'] = true
      get :new
      response.body.should =~ %r{a/releases/new\">redirected}
    end

    # index cases
    it 'should go to the ember release index page if ember is GA' do
      request.cookies['_itildesk_session'] = true # added this to mock as web request
      get :index
      response.body.should =~ %r{\/a\/releases\">redirected}
    end

    # show cases
    it 'should go to the ember release show page if ember is GA' do
      release = create_release
      request.cookies['_itildesk_session'] = true # added this to mock as web request
      get :show, params: { id: release.display_id }
      response.body.should =~ %r{a/releases/#{release.display_id}\">redirected}
    end
  end
end
