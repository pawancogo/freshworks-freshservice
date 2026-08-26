require 'spec_helper'
Dir.glob("#{Rails.root}/api/app/controllers/api_integrations/api_freshbooks_controller.rb") do |file|
  require(file)
end
module ApiIntegrations
  RSpec.describe ApiFreshbooksController, type: :controller, v2_controller: true do
    before { setup }

    include ApiFreshbooksTestHelper
    include ControllerTestHelper
    def request_params
      { :version => "_", :format => :json }
    end
    def wrap_cname(params = {})
      { :freshbooks => params }
    end
    it "app not found" do
      destroy_freshbooks_app
      get(:fetch_staff, controller_params)
      expect(JSON.parse(@response.body)).to(eq(nil))
      install_freshbooks_app
    end
    it "fetch staff" do
      freshbooks_app_setup
      allow_any_instance_of(Account).to(receive(:installed_app_data).and_return(@fb_app))
      allow_any_instance_of(HttpRequestProxy).to(receive(:fetch).and_return(:text => staff_list_resp.to_json, :content_type => "application/json", :status => 200))
      get(:fetch_staff, controller_params)
      assert_response(200)
      response_data = JSON.parse(@response.body)
      expect(response_data).to(eq({ "res_code" => 200, "exception" => false, "json_data" => staff_list_resp }.deep_stringify_keys!))
      cleanup_after_test
    end
    it "fetch clients" do
      freshbooks_app_setup
      allow_any_instance_of(Account).to(receive(:installed_app_data).and_return(@fb_app))
      allow_any_instance_of(HttpRequestProxy).to(receive(:fetch).and_return(:text => clients_list_resp.to_json, :content_type => "application/json", :status => 200))
      get(:fetch_clients, controller_params(:page => 1, :per_page => 15))
      assert_response(200)
      response_data = JSON.parse(@response.body)
      expect(response_data).to(eq({ "res_code" => 200, "exception" => false, "json_data" => clients_list_resp }.deep_stringify_keys!))
      cleanup_after_test
    end
    it "fetch tasks" do
      freshbooks_app_setup
      allow_any_instance_of(Account).to(receive(:installed_app_data).and_return(@fb_app))
      allow_any_instance_of(HttpRequestProxy).to(receive(:fetch).and_return(:text => tasks_list_resp.to_json, :content_type => "application/json", :status => 200))
      get(:fetch_tasks, controller_params(:page => 1, :per_page => 15))
      assert_response(200)
      response_data = JSON.parse(@response.body)
      expect(response_data).to(eq({ "res_code" => 200, "exception" => false, "json_data" => tasks_list_resp }.deep_stringify_keys!))
      cleanup_after_test
    end
    it "create task" do
      freshbooks_app_setup
      allow_any_instance_of(Account).to(receive(:installed_app_data).and_return(@fb_app))
      allow_any_instance_of(HttpRequestProxy).to(receive(:fetch).and_return(:text => created_task.to_json, :content_type => "application/json", :status => 200))
      post(:create_task, params: construct_params(task_body)[:params])
      assert_response(200)
      response_data = JSON.parse(@response.body)
      expect(response_data).to(eq({ "res_code" => 200, "exception" => false, "json_data" => created_task }.deep_stringify_keys!))
      cleanup_after_test
    end
    it "fetch projects" do
      freshbooks_app_setup
      allow_any_instance_of(Account).to(receive(:installed_app_data).and_return(@fb_app))
      allow_any_instance_of(HttpRequestProxy).to(receive(:fetch).and_return(:text => projects_list_resp.to_json, :content_type => "application/json", :status => 200))
      get(:fetch_projects, controller_params(:page => 1, :per_page => 15))
      assert_response(200)
      response_data = JSON.parse(@response.body)
      expect(response_data).to(eq({ "res_code" => 200, "exception" => false, "json_data" => projects_list_resp }.deep_stringify_keys!))
      cleanup_after_test
    end
    it "create fb time entry" do
      freshbooks_app_setup
      allow_any_instance_of(Account).to(receive(:installed_app_data).and_return(@fb_app))
      allow_any_instance_of(HttpRequestProxy).to(receive(:fetch).and_return(:text => created_fb_time_entry.to_json, :content_type => "application/json", :status => 200))
      remote_intg_id = 5100
      time_sheet = get_time_sheet
      post(:create_time_entry, construct_params({ :version => "private" }, time_entry_body(time_sheet.id)))
      assert_response(200)
      response_data = JSON.parse(@response.body)
      expect(response_data).to(eq({ "res_code" => 200, "exception" => false, "json_data" => created_fb_time_entry }.deep_stringify_keys!))
      intg_res = @fb_app.integrated_resources.where(:remote_integratable_id => remote_intg_id).first
      expect((intg_res != nil)).to be_truthy
      expect(time_sheet.id).to(eq(intg_res.local_integratable_id))
      time_sheet.destroy
      cleanup_after_test
    end
    it "update fb time entry" do
      freshbooks_app_setup
      allow_any_instance_of(Account).to(receive(:installed_app_data).and_return(@fb_app))
      allow_any_instance_of(HttpRequestProxy).to(receive(:fetch).and_return(:text => updated_fb_time_entry.to_json, :content_type => "application/json", :status => 200))
      remote_intg_id = "37707917"
      time_sheet = get_time_sheet
      get_fb_intg_resource(remote_intg_id, time_sheet.id)
      put(:update_time_entry, construct_params({ :version => "private" }, update_time_entry_body(time_sheet.id, "Latest note", 9000)))
      assert_response(200)
      response_data = JSON.parse(@response.body)
      expect(response_data).to(eq({ "res_code" => 200, "exception" => false, "json_data" => updated_fb_time_entry }.deep_stringify_keys!))
      intg_res_latest = @fb_app.integrated_resources.where(:remote_integratable_id => remote_intg_id).first
      expect((intg_res_latest != nil)).to be_truthy
      expect(time_sheet.id).to(eq(intg_res_latest.local_integratable_id))
      time_sheet.destroy
      cleanup_after_test
    end
    it "delete fb time entry" do
      freshbooks_app_setup
      allow_any_instance_of(Account).to(receive(:installed_app_data).and_return(@fb_app))
      allow_any_instance_of(HttpRequestProxy).to(receive(:fetch).and_return(:text => nil, :content_type => "application/json", :status => 204))
      time_sheet = get_time_sheet
      remote_intg_id = "37707917"
      get_fb_intg_resource(remote_intg_id, time_sheet.id)
      post(:delete_time_entry, controller_params("time_entry_id" => remote_intg_id))
      assert_response(204)
      expect(JSON.parse(@response.body)["json_data"].first).to(be_nil)
      cleanup_after_test
    end
    it "freshbooks api failure" do
      freshbooks_app_setup
      allow_any_instance_of(Account).to(receive(:installed_app_data).and_return(@fb_app))
      allow_any_instance_of(FreshbooksHelper).to(
        receive(:get_response_from_freshbooks).and_return({ res_code: 404, error: 'Time Entry Not found', exception: true })
      )
      remote_intg_id = "37707917"
      post(:delete_time_entry, controller_params("time_entry_id" => remote_intg_id))
      expect("res_code" => 404, "exception" => true, "error" => "Time Entry Not found").to(eq(JSON.parse(@response.body)))
    end
    it "freshbooks api response process failure" do
      freshbooks_app_setup
      allow_any_instance_of(Account).to(receive(:installed_app_data).and_return(@fb_app))
      allow_any_instance_of(HttpRequestProxy).to(receive(:fetch).and_return(:text => { :error => "Time Entry Not found" }.to_json, :content_type => "application/json", :status => 404))
      expect(controller).to receive(:handle_error_res).and_raise("Exception - Invalid JSON passed")
      remote_intg_id = "37707917"
      post(:delete_time_entry, controller_params("time_entry_id" => remote_intg_id))
      expect("res_code" => 404, "exception" => true, "error" => "Exception: Cannot process your request").to(eq(JSON.parse(@response.body)))
    end
    it "fetch staff with business agent" do
      begin
        (allow_any_instance_of(Account).to(receive(:business_agent_type_addon?).and_return(true))
        allow_any_instance_of(User).to(receive(:business_agent?).and_return(true))
        freshbooks_app_setup
        allow_any_instance_of(Account).to(receive(:installed_app_data).and_return(@fb_app))
        allow_any_instance_of(HttpRequestProxy).to(receive(:fetch).and_return(:text => staff_list_resp.to_json, :content_type => "application/json", :status => 200))
        get(:fetch_staff, controller_params)
        assert_response(200)
        cleanup_after_test)
      ensure


      end
    end
    def cleanup_after_test


    end
    def freshbooks_app_setup
      destroy_freshbooks_app
      install_freshbooks_app
    end
    after do
      destroy_freshbooks_app


    end
  end
end
