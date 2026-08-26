# frozen_string_literal: true
require 'spec_helper'
module Central
  RSpec.describe SyncController, type: :controller, v2_controller: true do
    include JsonPattern
    before do
      setup
    end
    def wrap_cname(params)
      { api_categories: params }
    end
    it "sync with invalid fields" do
      post(:sync, controller_params({ account_id: @account.id, model: "ticket" }, false))
      assert_response(400)
      json_body = JSON.parse(response.body)
      expect(json_body["description"]).to(eq("Validation failed"))
      base_err = json_body["errors"].select { |e| (e["field"] == "base") }.first["message"]
      expect(base_err).to(eq("one of [created_at, updated_at, resolved_at, closed_at, display_id, id] should be present"))
    end
    it "sync with invalid model" do
      post(:sync, controller_params({ account_id: @account.id, model: "dummy" }, false))
      assert_response(400)
      json_body = JSON.parse(response.body)
      expect(json_body["description"]).to(eq("Validation failed"))
      model_err_code = json_body["errors"].select { |e| (e["field"] == "model") }.first["code"]
      expect(model_err_code).to(eq("invalid_value"))
    end
    it "sync with invalid date format" do
      post(:sync, controller_params({ account_id: @account.id, model: "ticket", created_at: ({ start: "23/12/2020", end: "24/12/2020" }) }, false))
      assert_response(400)
      json_body = JSON.parse(response.body)
      expect(json_body["description"]).to(eq("Validation failed"))
      date_err = json_body["errors"].select { |e| (e["field"] == "created_at") }.first
      expect(date_err["code"]).to(eq("invalid_value"))
      expect(date_err["message"]).to(eq("must be in valid format"))
    end
    it "sync with invalid date exceed range" do
      post(:sync, controller_params({ account_id: @account.id, model: "ticket", created_at: ({ start: (Time.now.utc - 3.days).to_s, end: Time.zone.now.to_s }) }, false))
      assert_response(400)
      json_body = JSON.parse(response.body)
      expect(json_body["description"]).to(eq("Validation failed"))
      date_err = json_body["errors"].select { |e| (e["field"] == "created_at") }.first
      expect(date_err["code"]).to(eq("invalid_value"))
      expect(date_err["message"]).to(eq("date range should not exceed 24 hours"))
    end
    it "sync with invalid display id" do
      post(:sync, controller_params({ account_id: @account.id, model: "change", display_id: 123 }, false))
      assert_response(400)
      json_body = JSON.parse(response.body)
      expect(json_body["description"]).to(eq("Validation failed"))
      date_err = json_body["errors"].select { |e| (e["field"] == "display_id") }.first
      expect(date_err["code"]).to(eq("invalid_value"))
      expect(date_err["message"]).to(eq("should be an array"))
    end
    it "sync with invalid pipeline" do
      post(:sync, controller_params({ account_id: @account.id, meta: "testing_meta", model: "change", display_id: ([12]), pipeline: "test" }, false))
      assert_response(400)
      json_body = JSON.parse(response.body)
      expect(json_body["description"]).to(eq("Validation failed"))
      date_err = json_body["errors"].select { |e| (e["field"] == "pipeline") }.first
      expect(date_err["code"]).to(eq("invalid_value"))
      expect(date_err["message"]).to(eq("is not included in the list"))
    end
    it "sync with invalid problem id" do
      invalid_param_check({ account_id: @account.id, model: "time_sheet", problem_id: -232 }, "problem_id")
    end
    it "sync status not found" do
      get(:sync_status, controller_params(job_id: "1234343"))
      assert_response(404)
    end
    it "sync scheduled with status for ticket module" do
      Sidekiq::Testing.fake! do
        post(:sync, controller_params({ account_id: @account.id, model: "ticket", meta: "testing_meta", display_id: ([12]) }, false))
        assert_response(202)
        json_body = JSON.parse(response.body)
        res_job_id = json_body["job_id"]
        expect(res_job_id.present?).to(eq(true))
        sync_status_check(res_job_id)
      end
    end
    it "sync scheduled with status with pipeline" do
      Sidekiq::Testing.fake! do
        resync_status_check(account_id: @account.id, model: "ticket", meta: "testing_meta", id: ([12]))
        resync_status_check(account_id: @account.id, model: "ticket", meta: "testing_meta", display_id: ([12]))
        invalid_param_check({ account_id: @account.id, model: "ticket", meta: "testing_meta", display_id: -12 }, "display_id", "should be an array")
      end
    end
    it "sync scheduled with status" do
      Sidekiq::Testing.fake! do
        resync_status_check(account_id: @account.id, model: "status", meta: "testing_meta", module_type: "change")
        resync_status_check(account_id: @account.id, model: "status", meta: "testing_meta", module_type: "problem")
        resync_status_check(account_id: @account.id, model: "status", meta: "testing_meta", module_type: "release")
        resync_status_check(account_id: @account.id, model: "status", meta: "testing_meta", id: ([12]))
        invalid_param_check({ account_id: @account.id, model: "status", meta: "testing_meta", module_type: -12 }, "module_type", "should be a valid module name")
        resync_status_check(account_id: @account.id, model: "status", meta: "testing_meta", created_at: ({ start: "01-01-2021", end: "02-01-2021" }))
        resync_status_check(account_id: @account.id, model: "status", meta: "testing_meta", updated_at: ({ start: "01-01-2021", end: "02-01-2021" }))
      end
    end
    it "sync scheduled with group" do
      Sidekiq::Testing.fake! do
        resync_status_check(account_id: @account.id, model: "group", meta: "testing_meta", id: ([12]))
        invalid_param_check({ account_id: @account.id, model: "group", meta: "testing_meta", id: -12 }, "id", "should be an array")
        resync_status_check(account_id: @account.id, model: "group", meta: "testing_meta", created_at: ({ start: "01-01-2021", end: "02-01-2021" }))
        resync_status_check(account_id: @account.id, model: "group", meta: "testing_meta", updated_at: ({ start: "01-01-2021", end: "02-01-2021" }))
      end
    end
    it "sync scheduled with ticket status" do
      Sidekiq::Testing.fake! do
        resync_status_check(account_id: @account.id, model: "ticket_status", meta: "testing_meta", id: ([12]))
        resync_status_check(account_id: @account.id, model: "ticket_status", meta: "testing_meta", created_at: ({ start: "01-01-2021", end: "02-01-2021" }))
        resync_status_check(account_id: @account.id, model: "ticket_status", meta: "testing_meta", updated_at: ({ start: "01-01-2021", end: "02-01-2021" }))
      end
    end
    it "sync scheduled with approval with change" do
      Sidekiq::Testing.fake! do
        resync_status_check(account_id: @account.id, model: "approval", meta: "testing_meta", change_id: 12)
        resync_status_check(account_id: @account.id, model: "approval", meta: "testing_meta", created_at: ({ start: "01-01-2021", end: "02-01-2021" }))
        resync_status_check(account_id: @account.id, model: "approval", meta: "testing_meta", updated_at: ({ start: "01-01-2021", end: "02-01-2021" }))
        resync_status_check(account_id: @account.id, model: "approval", meta: "testing_meta", ticket_id: 12)
        invalid_param_check({ account_id: @account.id, model: "approval", meta: "testing_meta", id: -12 }, "id", "should be an array")
        invalid_param_check({ account_id: @account.id, model: "approval", meta: "testing_meta", id: -12 }, "id", "should be an array")
      end
    end
    it "sync call for survey with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "survey", meta: "testing_meta", id: ([12, 13]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "survey", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "survey", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
      end
    end
    it "sync call for survey with invalid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_fail({ account_id: @account.id, model: "survey", meta: "testing_meta" }, "[created_at, updated_at, id]")
      end
    end
    it "sync call for survey result with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "survey_result", meta: "testing_meta", survey_id: 12 }, false)
        sync_call_should_pass({ account_id: @account.id, model: "survey_result", meta: "testing_meta", ticket_id: 12 }, false)
        sync_call_should_pass({ account_id: @account.id, model: "survey_result", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "survey_result", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
      end
    end
    it "sync call for survey result with invalid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_fail({ account_id: @account.id, model: "survey_result", meta: "testing_meta" }, "[created_at, updated_at, ticket_id, survey_id, id]")
      end
    end
    it "sync call for config item with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "config_item", meta: "testing_meta", id: ([32, 33]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "config_item", meta: "testing_meta", display_id: ([12, 13]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "config_item", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "config_item", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
      end
    end
    it "sync call for cmdb location with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "cmdb_location", meta: "testing_meta", id: ([12, 13]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "cmdb_location", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "cmdb_location", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
      end
    end
    it "sync call for ci type with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "ci_type", meta: "testing_meta", id: ([12, 13]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "ci_type", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "ci_type", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
      end
    end
    it "sync call for config item with invalid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_fail({ account_id: @account.id, model: "config_item", meta: "testing_meta" }, "[created_at, updated_at, display_id, id]")
      end
    end
    it "sync call for cmdb location with invalid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_fail({ account_id: @account.id, model: "cmdb_location", meta: "testing_meta" }, "[created_at, updated_at, id]")
      end
    end
    it "sync call for ci type with invalid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_fail({ account_id: @account.id, model: "ci_type", meta: "testing_meta" }, "[created_at, updated_at, id]")
      end
    end
    it "sync call for problem with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "problem", meta: "testing_meta", id: ([33, 34]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "problem", meta: "testing_meta", display_id: ([12, 13]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "problem", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "problem", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
      end
    end
    it "sync call for change with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "change", meta: "testing_meta", id: ([33, 34]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "change", meta: "testing_meta", display_id: ([12, 13]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "change", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "change", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
      end
    end
    it "sync call for department with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "department", meta: "testing_meta", id: ([12, 13]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "department", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "department", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
      end
    end
    it "sync call for task with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "task", meta: "testing_meta", ticket_id: 12 }, false)
        sync_call_should_pass({ account_id: @account.id, model: "task", meta: "testing_meta", problem_id: 12 }, false)
        sync_call_should_pass({ account_id: @account.id, model: "task", meta: "testing_meta", change_id: 12 }, false)
        sync_call_should_pass({ account_id: @account.id, model: "task", meta: "testing_meta", release_id: 12 }, false)
        sync_call_should_pass({ account_id: @account.id, model: "task", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "task", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
      end
    end
    it "sync call for time sheet with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "time_sheet", meta: "testing_meta", ticket_id: 12 }, false)
        sync_call_should_pass({ account_id: @account.id, model: "time_sheet", meta: "testing_meta", problem_id: 12 }, false)
        sync_call_should_pass({ account_id: @account.id, model: "time_sheet", meta: "testing_meta", change_id: 12 }, false)
        sync_call_should_pass({ account_id: @account.id, model: "time_sheet", meta: "testing_meta", release_id: 12 }, false)
        sync_call_should_pass({ account_id: @account.id, model: "time_sheet", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "time_sheet", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
      end
    end
    it "sync call for release with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "release", meta: "testing_meta", id: ([33, 34]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "release", meta: "testing_meta", display_id: ([12, 13]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "release", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "release", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
      end
    end
    it "sync call for itil nested field" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "itil_nested_field", meta: "testing_meta", id: ([12, 13]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "itil_nested_field", meta: "testing_meta", module_type: "release" }, false)
        sync_call_should_pass({ account_id: @account.id, model: "itil_nested_field", meta: "testing_meta", module_type: "change" }, false)
        sync_call_should_pass({ account_id: @account.id, model: "itil_nested_field", meta: "testing_meta", module_type: "problem" }, false)
        sync_call_should_pass({ account_id: @account.id, model: "itil_nested_field", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "itil_nested_field", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_fail({ account_id: @account.id, model: "itil_nested_field", meta: "testing_meta" }, "[created_at, updated_at, module_type, id]")
      end
    end
    it "sync call for release field" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "release_field", meta: "testing_meta", id: ([12, 13]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "release_field", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "release_field", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_fail({ account_id: @account.id, model: "release_field", meta: "testing_meta" }, "[created_at, updated_at, id]")
      end
    end
    it "sync call for problem field" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "problem_field", meta: "testing_meta", id: ([12, 13]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "problem_field", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "problem_field", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_fail({ account_id: @account.id, model: "problem_field", meta: "testing_meta" }, "[created_at, updated_at, id]")
      end
    end
    it "sync call for change field" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "change_field", meta: "testing_meta", id: ([12, 13]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "change_field", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "change_field", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_fail({ account_id: @account.id, model: "change_field", meta: "testing_meta" }, "[created_at, updated_at, id]")
      end
    end
    it "sync call for ticket source" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "ticket_source", meta: "testing_meta", id: ([12, 13]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "ticket_source", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "ticket_source", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "ticket_source", meta: "testing_meta", choice_id: ([1, 2]) }, false)
        sync_call_should_fail({ account_id: @account.id, model: "ticket_source", meta: "testing_meta" }, "[created_at, updated_at, choice_id, id]")
      end
    end
    it "sync call for requested item" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "requested_item", meta: "testing_meta", id: ([12, 13]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "requested_item", meta: "testing_meta", service_request_id: 12 }, false)
        sync_call_should_pass({ account_id: @account.id, model: "requested_item", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "requested_item", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_fail({ account_id: @account.id, model: "requested_item", meta: "testing_meta" }, "[created_at, updated_at, id, service_request_id]")
      end
    end
    it "sync call for catalog category with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "catalog_category", meta: "testing_meta", id: ([12, 13]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "catalog_category", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "catalog_category", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
      end
    end
    it "sync call for catalog item with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "catalog_item", meta: "testing_meta", id: ([33, 34]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "catalog_item", meta: "testing_meta", display_id: ([12, 13]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "catalog_item", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "catalog_item", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "catalog_item", meta: "testing_meta", status: "published" }, false)
        sync_call_should_pass({ account_id: @account.id, model: "catalog_item", meta: "testing_meta", status: "draft" }, false)
      end
    end
    it "sync call for catalog item with invalid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_fail({ account_id: @account.id, model: "catalog_item", meta: "testing_meta" }, "[created_at, updated_at, display_id, id, status]")
        invalid_param_check({ account_id: @account.id, model: "catalog_item", meta: "testing_meta", status: (["published"]) }, "status", "should be a string")
        invalid_param_check({ account_id: @account.id, model: "catalog_item", meta: "testing_meta", status: "draft123" }, "status", "should be a valid status")
      end
    end
    it "sync call for solution article with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "article", meta: "testing_meta", id: ([33, 34]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "article", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "article", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "article", meta: "testing_meta", status: "published" }, false)
        sync_call_should_pass({ account_id: @account.id, model: "article", meta: "testing_meta", status: "draft" }, false)
      end
    end
    it "sync call for solution article with invalid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_fail({ account_id: @account.id, model: "article", meta: "testing_meta" }, "[created_at, updated_at, id, status]")
        invalid_param_check({ account_id: @account.id, model: "article", meta: "testing_meta", status: (["published"]) }, "status", "should be a string")
        invalid_param_check({ account_id: @account.id, model: "article", meta: "testing_meta", status: "draft123" }, "status", "should be a valid status")
      end
    end
    it "sync call for tag with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "tag", meta: "testing_meta", id: ([12, 13]) }, false)
      end
    end
    it "sync call for tag use with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "tag_use", meta: "testing_meta", ticket_id: 101 }, false)
        sync_call_should_pass({ account_id: @account.id, model: "tag_use", meta: "testing_meta", user_id: 201 }, false)
      end
    end
    it "sync call for ticket field with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "ticket_field", meta: "testing_meta", id: ([12, 13]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "ticket_field", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "ticket_field", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
      end
    end
    it "sync call for nested ticket field with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "nested_ticket_field", meta: "testing_meta", id: ([12, 13]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "nested_ticket_field", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "nested_ticket_field", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
      end
    end
    it "sync scheduled with user" do
      Sidekiq::Testing.fake! do
        resync_status_check(account_id: @account.id, model: "user", meta: "testing_meta", id: ([12]))
        invalid_param_check({ account_id: @account.id, model: "user", meta: "testing_meta", id: -12 }, "id", "should be an array")
        resync_status_check(account_id: @account.id, model: "user", meta: "testing_meta", created_at: ({ start: "01-01-2021", end: "02-01-2021" }))
        resync_status_check(account_id: @account.id, model: "user", meta: "testing_meta", updated_at: ({ start: "01-01-2021", end: "02-01-2021" }))
      end
    end
    it "sync call for ci type field with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "ci_type_field", meta: "testing_meta", id: ([12]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "ci_type_field", meta: "testing_meta", ci_type_id: 21 }, false)
        sync_call_should_pass({ account_id: @account.id, model: "ci_type_field", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "ci_type_field", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
      end
    end
    it "sync call for nested field field with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "nested_field", meta: "testing_meta", id: ([12]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "nested_field", meta: "testing_meta", ci_type_field_id: 21 }, false)
        sync_call_should_pass({ account_id: @account.id, model: "nested_field", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "nested_field", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
      end
    end
    it "sync call for agent with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "agent", meta: "testing_meta", user_id: 14 }, false)
        sync_call_should_pass({ account_id: @account.id, model: "agent", meta: "testing_meta", created_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "agent", meta: "testing_meta", updated_at: ({ start: "24-12-2020", end: "25-12-2020" }) }, false)
      end
    end
    it "sync call for account with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "account", meta: "testing_meta" }, false)
      end
    end
    it "sync call for time sheet form with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "time_sheet_form", meta: "testing_meta" }, false)
      end
    end
    it "sync call for catalog item form field with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: 'catalog_item_form_field', meta: 'testing_meta', catalog_item_id: [23] }, false)
      end
    end
    it "sync call for purchase order form with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "purchase_order_form", meta: "testing_meta" }, false)
      end
    end
    it "sync call for cmdb contract with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "cmdb_contract", meta: "testing_meta", id: ([1, 2]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "cmdb_contract", meta: "testing_meta", created_at: ({ start: "24-04-2021", end: "24-04-2021" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "cmdb_contract", meta: "testing_meta", updated_at: ({ start: "25-04-2021", end: "25-04-2021" }) }, false)
      end
    end
    it "sync call for application category with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "application_category", meta: "testing_meta", id: ([1, 2]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "application_category", meta: "testing_meta", created_at: ({ start: "24-04-2021", end: "24-04-2021" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "application_category", meta: "testing_meta", updated_at: ({ start: "25-04-2021", end: "25-04-2021" }) }, false)
      end
    end
    it "sync call for application category with invalid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_fail({ account_id: @account.id, model: "application_category", meta: "testing_meta" }, "[created_at, updated_at, id]")
      end
    end
    it "sync call for application installation with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "application_installation", meta: "testing_meta", id: ([1, 2]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "application_installation", meta: "testing_meta", application_id: ([1, 2]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "application_installation", meta: "testing_meta", config_item_id: ([1, 2]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "application_installation", meta: "testing_meta", created_at: ({ start: "24-04-2021", end: "24-04-2021" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "application_installation", meta: "testing_meta", updated_at: ({ start: "25-04-2021", end: "25-04-2021" }) }, false)
      end
    end
    it "sync call for application installation with invalid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_fail({ account_id: @account.id, model: "application_installation", meta: "testing_meta" }, "[created_at, updated_at, application_id, config_item_id, id]")
      end
    end
    it "sync call for application source with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "application_source", meta: "testing_meta", id: ([1, 2]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "application_source", meta: "testing_meta", choice_id: ([1, 2]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "application_source", meta: "testing_meta", created_at: ({ start: "24-04-2021", end: "24-04-2021" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "application_source", meta: "testing_meta", updated_at: ({ start: "25-04-2021", end: "25-04-2021" }) }, false)
      end
    end
    it "sync call for application source with invalid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_fail({ account_id: @account.id, model: "application_source", meta: "testing_meta" }, "[created_at, updated_at, choice_id, id]")
      end
    end
    it "sync call for application user with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "application_user", meta: "testing_meta", id: ([1, 2]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "application_user", meta: "testing_meta", application_id: ([1, 2]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "application_user", meta: "testing_meta", user_id: 1 }, false)
        sync_call_should_pass({ account_id: @account.id, model: "application_user", meta: "testing_meta", created_at: ({ start: "24-04-2021", end: "24-04-2021" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "application_user", meta: "testing_meta", updated_at: ({ start: "25-04-2021", end: "25-04-2021" }) }, false)
      end
    end
    it "sync call for application user with invalid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_fail({ account_id: @account.id, model: "application_user", meta: "testing_meta" }, "[created_at, updated_at, user_id, application_id, id]")
      end
    end
    it "sync call for application user source with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "application_user_source", meta: "testing_meta", id: ([1, 2]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "application_user_source", meta: "testing_meta", choice_id: ([1, 2]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "application_user_source", meta: "testing_meta", created_at: ({ start: "24-04-2021", end: "24-04-2021" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "application_user_source", meta: "testing_meta", updated_at: ({ start: "25-04-2021", end: "25-04-2021" }) }, false)
      end
    end
    it "sync call for application user source with invalid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_fail({ account_id: @account.id, model: "application_user_source", meta: "testing_meta" }, "[created_at, updated_at, choice_id, id]")
      end
    end
    it "sync call for application form" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "application_form", meta: "testing_meta" }, false)
      end
    end
    it "sync call for cmdb contract with invalid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_fail({ account_id: @account.id, model: "cmdb_contract", meta: "testing_meta" }, "[created_at, updated_at, display_id, id]")
      end
    end
    it "sync call for contract renewal with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "contract_renewal", meta: "testing_meta", contract_id: ([12]) }, false)
      end
    end
    it "sync call for contract type with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "contract_type", meta: "testing_meta", contract_type_id: ([2, 3]) }, false)
      end
    end
    it "sync call for contract type field with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "contract_type_field", meta: "testing_meta", contract_type_id: ([2, 3]) }, false)
      end
    end
    it "sync call for application with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "application", meta: "testing_meta", id: ([2, 3]) }, false)
      end
    end
    it "sync call for vendor with valid params" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "vendor", meta: "testing_meta", id: ([2, 3]) }, false)
      end
    end
    it "sync call for contract static property" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "contract_static_property", meta: "testing_meta" }, false)
      end
    end
    it "sync call for purchase order static property" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "purchase_order_static_property", meta: "testing_meta" }, false)
      end
    end
    it "sync call for email config" do
      Sidekiq::Testing.fake! do
        sync_call_should_pass({ account_id: @account.id, model: "email_config", meta: "testing_meta", id: ([1, 2]) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "email_config", meta: "testing_meta", created_at: ({ start: "24-04-2021", end: "24-04-2021" }) }, false)
        sync_call_should_pass({ account_id: @account.id, model: "email_config", meta: "testing_meta", updated_at: ({ start: "25-04-2021", end: "25-04-2021" }) }, false)
        sync_call_should_fail({ account_id: @account.id, model: "email_config", meta: "testing_meta" }, "[created_at, updated_at, id]")
      end
    end

    private

    def resync_status_check(params)
      post(:sync, controller_params(params, false))
      assert_response(202)
      json_body = JSON.parse(response.body)
      res_job_id = json_body["job_id"]
      assert(res_job_id.present?)
      sync_status_check(res_job_id)
    end
    def sync_status_check(res_job_id)
      post(:sync_status, controller_params(account_id: @account.id, job_id: res_job_id))
      assert_response(200)
      json_body = JSON.parse(response.body)
      assert_equal(res_job_id, json_body["job_id"])
      assert_equal("SCHEDULED", json_body["status"])
    end
    def sync_call_should_pass(params, query_string = false)
      post(:sync, controller_params(params, query_string))
      assert_response(202)
      json_body = JSON.parse(response.body)
      res_job_id = json_body["job_id"]
      assert(res_job_id.present?)
    end
    def invalid_param_check(params, field, assert_response = "should be a positive integer")
      post(:sync, controller_params(params, false))
      assert_response(400)
      json_body = JSON.parse(response.body)
      assert_equal("Validation failed", json_body["description"])
      date_err = json_body["errors"].select { |e| (e["field"] == field) }.first
      assert_equal("invalid_value", date_err["code"])
      assert_equal(assert_response, date_err["message"])
    end
    def sync_call_should_fail(params, filter_array)
      post(:sync, controller_params(params, false))
      assert_response(400)
      json_body = JSON.parse(response.body)
      assert_equal("Validation failed", json_body["description"])
      base_err = json_body["errors"].select { |e| (e["field"] == "base") }.first["message"]
      assert_equal("one of #{filter_array} should be present", base_err)
    end

  end
end
