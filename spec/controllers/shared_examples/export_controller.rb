# NOTE: ExportController is the mother of ItilExportController & CiExportController. It has no exposed actions (routes) as such.
shared_examples_for :ExportController do

  include WorkspaceHelper
  before(:each) do
    login_admin
  end

  it "should render configure_export partial" do
    get :configure_export, params: { id: @module_type }
    expect(response).to be_successful
    response.should render_template (@module_type == "ci" ? "cmdb/items/_configure_export" : "itil/shared/_configure_export")
  end

  it "should set #{@module_type} as export type" do
    get :configure_export, params: { id: @module_type }
    expect(response).to be_successful
    assigns(:export_type).should eql @module_type
  end

  it "should set #{@module_type} as export type - ESM cases" do

    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @global_ws.make_current
    User.current.user_roles.each do |user_role|
      RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}).call
    end
    WorkspacePrivilege.all.delete_all
    User.current.workspace_privileges.create({ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
    get :configure_export, params: { id: @module_type }
    expect(response).to be_successful
    assigns(:export_type).should eql @module_type
  ensure
    @global_ws&.destroy
    User.current.user_roles.each do |user_role|
      RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: nil}).call
    end
    User.current.workspace_privileges.destroy_all
    WorkspacePrivilege.all.delete_all
  end

  it "should enqueue csv export job" do
    prev_job_count = Sidekiq::Queues.jobs_by_queue['module_export'].count
    params = {
      'export_type': @module_type,
      'data_hash': "[{\"condition\": \"owner_id\", \"operator\": \"is_in\", \"ff_name\": \"default\", \"value\": \"0,-1\"}, {\"condition\": \"created_at\", \"operator\": \"is_greater_than\", \"ff_name\": \"default\", \"value\": \"six_months\"}, {\"condition\": \"status\", \"operator\": \"is_in\", \"ff_name\": \"default\", \"value\": \"1\"}]",
      'format': 'csv',
      'state_filter': 'created_at',
      'date_filter': '30', 'start_date': '', 'end_date': '',
      'export_fields': {
        'requester_info': 'Requester'
      }
    }
    Sidekiq::Testing.fake! do
      post :export_csv, params: params
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].count).to eql(prev_job_count + 1)
    end
  end


  it "should enqueue xls export job" do
    prev_job_count = Sidekiq::Queues.jobs_by_queue['module_export'].count
    params = {
      'export_type': @module_type,
      'data_hash': "[{\"condition\": \"owner_id\", \"operator\": \"is_in\", \"ff_name\": \"default\", \"value\": \"0,-1\"}, {\"condition\": \"created_at\", \"operator\": \"is_greater_than\", \"ff_name\": \"default\", \"value\": \"six_months\"}, {\"condition\": \"status\", \"operator\": \"is_in\", \"ff_name\": \"default\", \"value\": \"1\"}]",
      'format': 'xlsx',
      'state_filter': 'created_at',
      'date_filter': '30', 'start_date': '', 'end_date': '',
      'export_fields': {
        'requester_info': 'Requester'
      }
    }
    Sidekiq::Testing.fake! do
      post :export_csv, params: params
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].count).to eql(prev_job_count + 1)
    end
  end

end
