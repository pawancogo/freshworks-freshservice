require 'spec_helper'

RSpec.describe Helpdesk::CannedResponses::FoldersController, type: :controller do
  include CannedResponsesHelper
  include WorkspaceHelper

  setup :activate_authlogic

  before_all do
    @cr_folder_1 = create_cr_folder({:name => "CR Folder"})
    @cr_folder_2 = create_cr_folder({:name => "Additional CR Folder"})
    @folder = @account.canned_response_folders.default_folder.last
    @pfolder = @account.canned_response_folders.personal_folder.first
  end

  before(:each) do
    login_admin
  end

  it 'should render the folder index template when @current_folder is nil' do
    allow(controller).to receive_message_chain(:scoper, :personal_folder).and_return([])
    allow(controller).to receive_message_chain(:scoper, :default_folder).and_return([])
    allow(controller).to receive_message_chain(:scoper, :all).and_return([])
    new_folder = double('new_folder', save: true)
    allow(controller).to receive_message_chain(:scoper, :new).and_return(new_folder)
    get :index
    response.should render_template("helpdesk/canned_responses/folders/index")
  end

  it "should go to the folder index page" do
    get :index
    response.should render_template("helpdesk/canned_responses/folders/index")
    response.body.should =~ /Personal/
  end

  it "should redirect to login page in cas of access denied for global workspace" do
    controller.instance_variable_set(:@current_workspace, Workspace.global_workspace)
    get :index
    expect(response).to redirect_to("/support/login")
  end

  it "should render create new folder template" do
    xhr :get, :new
    response.status == 200
  end

  it "should create a new folder" do
    @now = (Time.now.to_f*1000).to_i
    get :new
    should redirect_to "/ws/#{Workspace.primary_workspace.display_id}/admin/canned_responses/folders"
    post :create, params: { :admin_canned_responses_folder => {:name => "New CR Folder #{@now}"} }
    @account.canned_response_folders.find_by(name: "New CR Folder #{@now}").should_not be_nil
  end

  it "should not create a new folder with less than 3 characters" do
    post :create, params: { :admin_canned_responses_folder => {:name => "cr"} }
    @account.canned_response_folders.find_by(name: "cr").should be_nil
  end

  it "should update a folder" do
    get :edit
    response.should_not be_nil
    put :update, params: { :id => @cr_folder_1.id,
                   :admin_canned_responses_folder => { :name => "Updated CR Folder #{@now}" }
                   }
    @account.canned_response_folders.find_by(name: "Updated CR Folder #{@now}").should_not be_nil
  end

  it "should not update folder name if the name has less than 3 characters" do
    put :update, params: { :id => @cr_folder_1.id,
                   :admin_canned_responses_folder => { :name => "CR" }
                   }
    folder = @account.canned_response_folders.find(@cr_folder_1.id)
    folder.name.should_not eql "CR"
  end

  it "should view a folder" do
    get :show, params: { :id => @cr_folder_2.id }
    response.body.should =~ /Additional CR Folder/
  end

  it "should delete a folder" do
    delete :destroy, params: { :id => @cr_folder_1.id }
    @account.canned_response_folders.find_by(id: @cr_folder_1.id).should be_nil
  end

  it "should delete a folder - Js format" do
    delete :destroy, params: { :id => @cr_folder_2.id }, :format => 'js'
    @account.canned_response_folders.find_by(id: @cr_folder_2.id).should be_nil
  end

  it "should not update a General folder" do
    begin
      put :update, params: { :id => @folder.id,
                     :admin_canned_responses_folder => { :name => "Updated General #{@now}" }
                     }
    rescue Exception => e
      folder = @account.canned_response_folders.find(@folder.id)
      folder.name.should_not eql "Updated General #{@now}"
    end
  end

  it "should not update a Personal folder" do
    begin
      put :update, params: { :id => @pfolder.id,
                     :admin_canned_responses_folder => { :name => "Updated General #{@now}" }
                     }
    rescue Exception => e
      folder = @account.canned_response_folders.find(@pfolder.id)
      folder.name.should_not eql "Updated General #{@now}"
    end
  end

  it "should not delete a General folder" do
    begin
      delete :destroy, params: { :id => @folder.id }
    rescue Exception => e
      @account.canned_response_folders.find(@folder.id).should_not be_nil
    end
  end

  it "should not delete a Personal folder" do
    begin
      delete :destroy, params; { :id => @pfolder.id }
    rescue Exception => e
      @account.canned_response_folders.find(@pfolder.id).should_not be_nil
    end
  end

  describe 'ESM cases' do
    before_all do
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
      @test_object = Object.new.extend(AutomationControllerMethods)
    end

    it "should go to the folder index page" do
      get :index
      response.should render_template("helpdesk/canned_responses/folders/index")
      response.body.should =~ /Personal/
    end
    it "should delete a folder" do
      delete :destroy, params: { id: @cr_folder_1.id }
      @account.canned_response_folders.find_by(id: @cr_folder_1.id).should be_nil
    end

    it "should update a folder" do
      get :edit
      response.should_not be_nil
      put :update, params: { id: @cr_folder_1.id,
                     admin_canned_responses_folder: { name: "Updated CR Folder #{@now}" }
                    }
      @account.canned_response_folders.find_by(name: "Updated CR Folder #{@now}").should_not be_nil
    end

    it "esm authorization biz agent coverage" do
      allow_any_instance_of(User).to receive(:business_team_addon_agent?).and_return(true)
      get :edit
      response.should_not be_nil
      allow_any_instance_of(User).to receive(:business_team_addon_agent?).and_return(false)
      get :edit
      response.should_not be_nil
    end
  end

  describe 'when account is msp', account_mode: :msp do
    before_all do
      @msp_ws = @account.workspaces.primary_workspace || @account.workspaces.first
      @msp_ws.make_current

      @general_folder = Admin::CannedResponses::Folder.find_by(name: 'General', workspace_id: @msp_ws.display_id)
      @personal_folder = Admin::CannedResponses::Folder.find_by(name: "Personal_#{Account.current.id}", workspace_id: @msp_ws.display_id)
    end

    it "should redirect to the folder index page" do
      get :index
      response.should render_template("helpdesk/canned_responses/folders/index")
      expect(assigns(:current_folder)).to eq(@personal_folder)
    end

    it "should redirect to the General folder index page when tab is shared" do
      get :index, params: { tab: "shared" }
      response.should render_template("helpdesk/canned_responses/folders/index")
      expect(assigns(:current_folder)).to eq(@general_folder)
    end
  end
end
