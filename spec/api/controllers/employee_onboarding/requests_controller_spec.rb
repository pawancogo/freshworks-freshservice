# frozen_string_literal: true
require 'spec_helper'
module EmployeeOnboarding
  RSpec.describe RequestsController, type: :controller, v2_controller: true do
    include OnboardingFormsHelper
    include TicketHelper
    include Catalog::ItemHelper
    include JsonPattern
    include ControllerTestHelper
    include GroupsTestHelper
    include OnboardingLookupHelper
    before do
      setup
      request.headers["X-Run-As-Requester"] = nil
      login_as(@test_agent)
    end
    before_all do
      @account = Account.fetch_by_id(@account.id)
      @account.make_current
      @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
      build_form if @account.employee_onboarding_form.nil?
      @account.employee_onboarding_form.update_active(true)
      @test_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
      @account.onboarding_kits.destroy_all
      @account.employee_onboardings.destroy_all
    end
    it "onboarding request empty email" do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      post(:create, construct_params(fields: ({})))
      assert_response(400)
    end
    it "onboarding request requester email blank" do
      begin
        delete_all_actors_with_forms
        create_v2_fields_and_actors
        allow_any_instance_of(EmployeeOnboarding::RequestsController).to receive(:requester_email).and_return(false)
        post(:create, construct_params(fields: ({})))
        assert_response(400)
      ensure

      end
    end
    it "onboarding request empty actors" do
      delete_all_actors_with_forms
      load_employee_onboarding_form.reload.bulk_update_fields({fields: v2_fields})
      sync_eob_data
      post(:create, construct_params(fields: ({})))
      assert_response(400)
    end
    it "onboarding request with inactive eob" do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      @account.employee_onboarding_form.update_active(false)
      post(:create, construct_params(fields: ({})))
      assert_response(400)
    end
    it "onboarding request with required fields not filled" do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      post(:create, construct_params(fields: ({})))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json([actual_response["errors"][0]], [bad_request_error_pattern(:actor_3, "It should be in the 'valid email address' format", code: :missing_field)])
      match_custom_json([actual_response["errors"][1]], [bad_request_error_pattern(:actor_2, "It should not be blank as this is a mandatory field", code: :missing_field)])
    end
    it "onboaridng request create fail" do
      begin
        (delete_all_actors_with_forms
        create_v2_fields_and_actors
        header_params
        allow_any_instance_of(OnboardingRequest).to receive(:save).and_return(false)
        form = @account.reload.employee_onboarding_form.actor_form
        @eob_api = true
        req_data = create_req_data(form.fields)
        post(:create, construct_params(fields: req_data))
        assert_response(500))
      ensure

      end
    end
    it "onboarding request hrms" do
      @account.employee_onboarding_form.update_active(true)
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      create_sample_kit
      form = @account.reload.employee_onboarding_form.reload.actor_form
      @eob_api = true
      req_data = create_req_data(form.active_fields)
      post(:create, construct_params(fields: req_data))
      p("Response: #{JSON.parse(response.body)}")
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response, "onboarding_request" => summary_json(OnboardingRequest.last, true))
      assert_includes(OnboardingRequest.last.actor_data.first.item_data.keys.map(&:to_i), @item.id)
    end
    it "onboarding request hrms with catalog items requester visibility" do
      @account.employee_onboarding_form.update_active(true)
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      create_sample_kit_for_requester_group_visibility
      form = @account.reload.employee_onboarding_form.reload.actor_form
      @eob_api = true
      req_data = create_req_data(form.active_fields)
      post(:create, construct_params(fields: req_data))
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response, "onboarding_request" => summary_json(OnboardingRequest.last, true))
      assert_includes(OnboardingRequest.last.actor_data.first.item_data.keys.map(&:to_i), @item.id)
    end
    it 'onboarding request with custom attachment' do
      @account.employee_onboarding_form.update_active(true)
      delete_all_actors_with_forms
      create_v2_fields_and_actors(v2_fields_attachment)
      header_params
      create_sample_kit_for_requester_group_visibility
      form = @account.reload.employee_onboarding_form.reload.actor_form
      @eob_api = true
      req_data = create_req_data(form.active_fields)
      post(:create, params: construct_params(fields: req_data)[:params])
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response, 'onboarding_request' => summary_json(OnboardingRequest.last, true))
      assert_includes(OnboardingRequest.last.actor_data.first.item_data.keys.map(&:to_i), @item.id)
    end
    it "onboarding request hrms without catalog items requester visibility" do
      @account.employee_onboarding_form.update_active(true)
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      @requester_group = add_requester_group(@account, add_new_user(@account))
      create_sample_kit_for_requester_group_visibility
      form = @account.reload.employee_onboarding_form.reload.actor_form
      @eob_api = true
      req_data = create_req_data(form.active_fields)
      post(:create, construct_params(fields: req_data))
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response, "onboarding_request" => summary_json(OnboardingRequest.last, true))
      expect(OnboardingRequest.last.actor_data.first.item_data.keys.map(&:to_i)).to_not include @item.id
    end
    it "onboarding request sanitize" do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      add_sample_department
      @eob_api = true
      form = @account.reload.employee_onboarding_form.actor_form
      sample_req = create_req_data(form.fields)
      req_data = { "employee_name" => "<script>Sample</script>", "actor_3" => "</script>testeob@gmail.com</script>", "department_name" => get_lookup_value(6), "actor_2" => get_lookup_value(5), "doj" => nil, "msf_reporting_managers"=>["testuseronboarding@yopmail.com", User.first.email, User.find_by(id: 4).email], "msf_multiselect_field_test"=>sample_req["msf_multiselect_field_test"]}
      post(:create, construct_params(fields: req_data))
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response, "onboarding_request" => summary_json(OnboardingRequest.last, true))
      expect("Sample").to(eq(OnboardingData.last.field_data[0]["value"]))
    end
    it 'create onboarding request amp sanitize with dropdown field choices' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors_with_amp_value_choices
      header_params
      @eob_api = true
      form = @account.reload.employee_onboarding_form.actor_form
      sample_req = create_req_data(form.fields)
      req_data = { 'employee_name' => '<script>Sample</script>', 'actor_3' => '</script>testeob@gmail.com</script>', 'department_name' => get_lookup_value(6), 'actor_2' => get_lookup_value(5), 'doj' => nil, 'msf_reporting_managers' => ['testuseronboarding@yopmail.com', User.first.email, User.find_by(id: 4).email], 'msf_multiselect_field_test' => sample_req['msf_multiselect_field_test'][0] + 'amp;', 'cf_dropdown_field_test' => sample_req['cf_dropdown_field_test'] + 'amp;'}
      post(:create, params: construct_params(fields: req_data)[:params])
      assert_response(201)
    end
    it 'onboarding request amp sanitize with multiselect_drop_down_choices' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors_with_amp_value_choices
      header_params
      @eob_api = true
      form = @account.reload.employee_onboarding_form.actor_form
      sample_req = create_req_data(form.fields)
      req_data = { 'employee_name' => '<script>Sample</script>', 'actor_3' => '</script>testeob@gmail.com</script>', 'department_name' => get_lookup_value(6), 'actor_2' => get_lookup_value(5), 'doj' => nil, 'msf_reporting_managers' => ['testuseronboarding@yopmail.com', User.first.email, User.find_by(id: 4).email], 'msf_multiselect_field_test' => sample_req['msf_multiselect_field_test'][0] + 'amp;'}
      post(:create, params: construct_params(fields: req_data)[:params])
      assert_response(201)
    end
    it 'should not onboarding request amp sanitize with invalid multiselect_drop_down_choices' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors_with_amp_value_choices
      header_params
      @eob_api = true
      form = @account.reload.employee_onboarding_form.actor_form
      sample_req = create_req_data(form.fields)
      req_data = { 'employee_name' => '<script>Sample</script>', 'actor_3' => '</script>testeob@gmail.com</script>', 'department_name' => get_lookup_value(6), 'actor_2' => get_lookup_value(5), 'doj' => nil, 'msf_reporting_managers' => ['testuseronboarding@yopmail.com', User.first.email, User.find_by(id: 4).email], 'msf_multiselect_field_test' => { 'test' => sample_req['msf_multiselect_field_test'][0] + 'amp;'}}
      post(:create, params: construct_params(fields: req_data)[:params])
      assert_response(400)
    end
    it 'should not onboarding request amp sanitize with invalid multiselect_drop_down_choices' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors_with_amp_value_choices
      header_params
      @eob_api = true
      @account.reload.employee_onboarding_form.actor_form
      req_data = { 'employee_name' => '<script>Sample</script>', 'actor_3' => '</script>testeob@gmail.com</script>', 'department_name' => get_lookup_value(6), 'actor_2' => get_lookup_value(5), 'doj' => nil, 'msf_reporting_managers' => ['testuseronboarding@yopmail.com', User.first.email, User.find_by(id: 4).email], 'msf_multiselect_field_test' => 124}
      post(:create, params: construct_params(fields: req_data)[:params])
      assert_response(400)
    end
    it "onboarding request success" do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      form = @account.reload.employee_onboarding_form.actor_form
      @eob_api = true
      req_data = create_req_data(form.fields)
      post(:create, construct_params(fields: req_data))
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response, "onboarding_request" => summary_json(OnboardingRequest.last, true))
    end
    it "Raise onboarding request behalf of a user by adding initiator_id success" do
      login_as(get_admin)
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      @requester = add_new_user(@account, email: "testuseronboardingapi@yopmail.com")
      @requester_group = add_requester_group(@account, @requester)
      update_form_group_v2(requester: ([@requester_group.id]))
      form = @account.reload.employee_onboarding_form.actor_form
      @eob_api = true
      req_data = create_req_data(form.fields)
      post(:create, construct_params(initiator_id: @requester.id, fields: req_data))
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response, "onboarding_request" => summary_json(OnboardingRequest.last, true))
    end
    it "Should raise 400 on raising onboarding request behalf of a user by adding initiator_id where initiator_id is nil" do
      login_as(get_admin)
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      form = @account.reload.employee_onboarding_form.actor_form
      @requester = add_new_user(@account, email: "testuseronboardingapi@yopmail.com")
      @eob_api = true
      req_data = create_req_data(form.fields)
      post(:create, construct_params(initiator_id: nil, fields: req_data))
      assert_response(400)
    end
    it "Should raise 400 on raising onboarding request behalf of a user by adding initiator_id where initiator_id is invail pattern" do
      login_as(get_admin)
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      @requester = add_new_user(@account, email: "testuseronboardingapi@yopmail.com")
      @requester_group = add_requester_group(@account, @requester)
      update_form_group_v2(requester: ([@requester_group.id]))
      form = @account.reload.employee_onboarding_form.actor_form
      @eob_api = true
      req_data = create_req_data(form.fields)
      post(:create, construct_params(initiator_id: @requester.id.to_s, fields: req_data))
      assert_response(400)
    end
    it "Should raise 404 record not found on raising onboarding request behalf of a user by adding initiator_id where initiator_id is id not present in the system" do
      login_as(get_admin)
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      form = @account.reload.employee_onboarding_form.actor_form
      @eob_api = true
      req_data = create_req_data(form.fields)
      post(:create, construct_params(initiator_id: 1234567, fields: req_data))
      assert_response(404)
    end
    it "Non admin shouldn't Raise onboarding request behalf of a user by adding initiator_id" do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      @requester = add_new_user(@account, email: "testuseronboardingapi@yopmail.com")
      @requester_group = add_requester_group(@account, @requester)
      update_form_group_v2(requester: ([@requester_group.id]))
      form = @account.reload.employee_onboarding_form.actor_form
      @eob_api = true
      req_data = create_req_data(form.fields)
      post(:create, construct_params(initiator_id: @requester.id, fields: req_data))
      assert_response(403)
    end
    it "create onboarding request with dynamic section" do
      delete_all_actors_with_forms
      create_v2_fields_and_actors(v2_fields(form_default_fields_v2_with_dynamic_sections))
      header_params
      form = @account.reload.employee_onboarding_form.actor_form
      @eob_api = true
      req_data = create_req_data(form.fields)
      post(:create, params: construct_params(fields: req_data)[:params])
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response, 'onboarding_request' => summary_json(OnboardingRequest.last, true))
    end
    it "onboarding with missing dynamic section fields" do
      delete_all_actors_with_forms
      create_v2_fields_and_actors(v2_fields(form_default_fields_v2_with_dynamic_sections))
      header_params
      form = @account.reload.employee_onboarding_form.actor_form
      @eob_api = true
      req_data = create_req_data(form.fields)
      section_field = form.fields.select(&:has_section?).first
      section_fields = section_field.section_for(req_data[section_field.name]).map(&:name)
      req_data.delete_if { |name| section_fields.include?(name) }
      post(:create, params: construct_params(fields: req_data))
      assert_response(400)
    end
    it 'create onboarding request with locations dynamic section' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors(v2_fields(form_default_fields_v2_with_lookup_dynamic_sections))
      @account.employee_onboarding_form.clear_fields
      header_params
      form = @account.reload.employee_onboarding_form.actor_form
      @eob_api = true
      req_data = create_req_data(form.fields)
      dd_field = form.fields.last
      chosen_dd_choice_id = dd_field.choices.find { |choice| choice.value == req_data[dd_field.name] }.dependent_ids[:field].first
      chosen_field_name = dd_field.fields.find { |f| f.id == chosen_dd_choice_id }.name
      post(:create, params: construct_params(fields: req_data)[:params])
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response, 'onboarding_request' => summary_json(OnboardingRequest.last, true))
      fields_cache = build_fields_cache([OnboardingRequest.last])
      expect(fields_cache[chosen_field_name]).to be_present
      expect(fields_cache[chosen_field_name].size).to eq(1)
      expect(fields_cache[chosen_field_name].first.first).to eq(req_data[chosen_field_name].to_i)
    end
    it "onboarding request form with dynamic section" do
      delete_all_actors_with_forms
      create_v2_fields_and_actors(v2_fields(form_default_fields_v2_with_dynamic_sections))
      section_field = @account.employee_onboarding_form.actor_form.fields.select(&:has_section?).first
      header_params
      get(:form, format: 'json', params: controller_params)
      assert_response(200)
      actual_response = parse_response(response.body)
      section_response = actual_response['fields'].detect do |field|
        (field['name'] == section_field.name)
      end
      expect(true).to(eq(section_response['has_dynamic_sections']))
      expect(true).to(eq(section_response.key?('sections')))
      expect([]).to(eq(section_response['sections'].select { |field| field['has_dynamic_section'] }))
      expect([]).to(eq(section_response['sections'].select { |field| field.key?('sections') }))
    end
    it "onboarding request show without proper eob" do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      @account.employee_onboarding_form.update_active(true)
      @requester = add_new_user(@account, email: "testuseronboarding@yopmail.com")
      @user = @requester
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      get(:show, construct_params(id: OnboardingRequest.last.display_id))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it 'onboarding request show with proper privilege' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      @account.employee_onboarding_form.update_active(true)
      allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
      allow_any_instance_of(User).to(receive(:privilege?).with(:view_all_onboarding_requests).and_return(true))
      allow_any_instance_of(User).to(receive(:admin_tasks).and_return(true))
      allow_any_instance_of(User).to(receive(:onboarding_user?).and_return(true))
      @requester = add_new_user(@account, email: 'testuseronboarding@yopmail.com')
      @user = @requester
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      get(:show, {params: {version: 'v2', format: :json, id: OnboardingRequest.last.display_id}})
      assert_response(200)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response, 'onboarding_request' => summary_json(OnboardingRequest.last, true))
    end

    it 'Onboarding request show(preload) with bo_lookup fields' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors_with_bo_lookup
      @account.employee_onboarding_form.update_active(true)
      allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
      allow_any_instance_of(User).to(receive(:privilege?).with(:view_all_onboarding_requests).and_return(true))
      allow_any_instance_of(User).to(receive(:admin_tasks).and_return(true))
      allow_any_instance_of(User).to(receive(:onboarding_user?).and_return(true))
      @requester = add_new_user(@account, email: 'testuseronboarding@yopmail.com')
      @user = @requester
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      field_types = %i(text)
      lego_entity = LegoEntityFaker.lego_entity(field_types)
      class DummyLegoRecord; attr_accessor :data; def initialize(args); @data = [DummyLegoRecordData.new(args)]; end; end
      class DummyLegoRecordData; attr_accessor :id, :entity_id, :data, :version; def initialize(args); args.each { |k, v| instance_variable_set("@#{k}", v) }; end; end
      records = DummyLegoRecord.new({id: '12-1', entity_id: lego_entity.id, data: {bo_created_by: '6', bo_display_id: 1, test: 'pavan', bo_updated_at: '2024-09-04T14:18:31.096Z', bo_updated_by: '6', bo_created_at: '2024-09-04T14:18:31.096Z'}, version: 1})
      allow_any_instance_of(OnboardingLookupHelper).to receive(:load_bo).and_return(lego_entity)
      allow_any_instance_of(OnboardingLookupHelper).to receive(:fetch_entity_id_field).and_return('test')
      allow_any_instance_of(OnboardingLookupHelper).to receive(:fetch_multiple_lego_records).and_return(records)
      get(:show, {params: {version: 'v2', format: :json, id: OnboardingRequest.last.display_id}})
      assert_response(200)
    end

    it 'Onboarding request show(preload) with bo_lookup fields and enity_field is empty' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors_with_bo_lookup
      @account.employee_onboarding_form.update_active(true)
      allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
      allow_any_instance_of(User).to(receive(:privilege?).with(:view_all_onboarding_requests).and_return(true))
      allow_any_instance_of(User).to(receive(:admin_tasks).and_return(true))
      allow_any_instance_of(User).to(receive(:onboarding_user?).and_return(true))
      @requester = add_new_user(@account, email: 'testuseronboarding@yopmail.com')
      @user = @requester
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      field_types = %i(text)
      lego_entity = LegoEntityFaker.lego_entity(field_types)
      class DummyLegoRecord; attr_accessor :data; def initialize(args); @data = [DummyLegoRecordData.new(args)]; end; end
      class DummyLegoRecordData; attr_accessor :id, :entity_id, :data, :version; def initialize(args); args.each { |k, v| instance_variable_set("@#{k}", v) }; end; end
      records = DummyLegoRecord.new({id: '12-1', entity_id: lego_entity.id, data: {bo_created_by: '6', bo_display_id: 1, test: 'pavan', bo_updated_at: '2024-09-04T14:18:31.096Z', bo_updated_by: '6', bo_created_at: '2024-09-04T14:18:31.096Z'}, version: 1})
      allow_any_instance_of(OnboardingLookupHelper).to receive(:load_bo).and_return(lego_entity)
      allow_any_instance_of(OnboardingLookupHelper).to receive(:fetch_entity_id_field).and_return(nil)
      allow_any_instance_of(OnboardingLookupHelper).to receive(:fetch_multiple_lego_records).and_return(records)
      get(:show, {params: {version: 'v2', format: :json, id: OnboardingRequest.last.display_id}})
      assert_response(200)
    end

    it 'Onboarding request show(preload) with lego entity nil' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors_with_bo_lookup
      @account.employee_onboarding_form.update_active(true)
      allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
      allow_any_instance_of(User).to(receive(:privilege?).with(:view_all_onboarding_requests).and_return(true))
      allow_any_instance_of(User).to(receive(:admin_tasks).and_return(true))
      allow_any_instance_of(User).to(receive(:onboarding_user?).and_return(true))
      @requester = add_new_user(@account, email: 'testuseronboarding@yopmail.com')
      @user = @requester
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      allow_any_instance_of(OnboardingLookupHelper).to receive(:load_bo).and_return(nil)
      get(:show, {params: {version: 'v2', format: :json, id: OnboardingRequest.last.display_id}})
      assert_response(200)
    end

    it 'onboarding request bo_lookup_values with value hash having nil value' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors_with_bo_lookup
      @account.employee_onboarding_form.update_active(true)
      allow_any_instance_of(LookupFields::BoLookupHelper).to receive(:requestable).and_return(@account.employee_onboardings.last)
      test_instance = Object.new.extend(LookupFields::BoLookupHelper)
      bo_value_hash = {'1' => {'bo_lookup_field' => nil}}
      test_instance.bo_lookup_values(bo_value_hash)
      assert_response(200)
    end

    it 'onboarding request bo_lookup_values with nil value' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors_with_bo_lookup
      @account.employee_onboarding_form.update_active(true)
      allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
      allow_any_instance_of(User).to(receive(:privilege?).with(:view_all_onboarding_requests).and_return(true))
      allow_any_instance_of(User).to(receive(:admin_tasks).and_return(true))
      allow_any_instance_of(User).to(receive(:onboarding_user?).and_return(true))
      @requester = add_new_user(@account, email: 'testuseronboarding@yopmail.com')
      @user = @requester
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      allow_any_instance_of(LookupFields::BoLookupHelper).to receive(:requestable).and_return(@account.employee_onboardings.last)
      allow_any_instance_of(LookupFields::BoLookupHelper).to(receive(:defined?).with(:requestable).and_return(true))
      allow_any_instance_of(LookupFields::BoLookupHelper).to receive(:requestable).and_return(double('requestable', respond_to?: ->(method) { method == 'lookup_attribute' }, public_send: ->(method) { (method == 'lookup_attribute') ? {'bo_lookup_field' => nil} : nil }))
      test_instance = Object.new.extend(LookupFields::BoLookupHelper)
      bo_value_hash = {'1' => {'bo_lookup_field1' => 1}}
      test_instance.bo_lookup_values(bo_value_hash)
      assert_response(200)
    end

    it 'onboarding request bo_lookup_values with value hash having nil value without requestable' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors_with_bo_lookup
      @account.employee_onboarding_form.update_active(true)
      test_instance = Object.new.extend(LookupFields::BoLookupHelper)
      bo_value_hash = {'1' => {'bo_lookup_field' => nil}}
      test_instance.bo_lookup_values(bo_value_hash)
      assert_response(200)
    end

    it 'onboarding request preload when actor_form is nil' do
      delete_all_actors_with_forms
      test_instance = Object.new.extend(OnboardingLookupHelper)
      test_instance.safe_send(:build_lookup_hash, {}, [], 1, {})
      assert_response(200)
    end

    it 'onboarding request preload when actor is not present' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      @account.employee_onboarding_form.update_active(true)
      test_instance = Object.new.extend(OnboardingLookupHelper)
      test_instance.safe_send(:build_lookup_hash, {}, [], 10, {})
      assert_response(200)
    end

    it 'onboarding request index when requests onboarding data is nil' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      @account.employee_onboarding_form.update_active(true)
      allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
      allow_any_instance_of(User).to(receive(:privilege?).with(:view_all_onboarding_requests).and_return(true))
      allow_any_instance_of(User).to(receive(:admin_tasks).and_return(true))
      allow_any_instance_of(User).to(receive(:onboarding_user?).and_return(true))
      @requester = add_new_user(@account, email: 'testuseronboarding@yopmail.com')
      @user = @requester
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      test_instance = Object.new.extend(OnboardingLookupHelper)
      allow_any_instance_of(OnboardingRequest).to(receive(:stakeholder_actor_data).with(1).and_return(nil))
      test_instance.safe_send(:build_referenced_ids, [@account.employee_onboardings.last], [], 1)
      assert_response(200)
    end

    it 'onboarding request build_fields_cache perload when actor_forms are nil' do
      delete_all_actors_with_forms
      test_instance = Object.new.extend(OnboardingLookupHelper)
      test_instance.safe_send(:build_fields_cache, [])
      assert_response(200)
    end

    it "onboarding request show without active eob" do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      @account.employee_onboarding_form.update_active(false)
      @requester = add_new_user(@account, email: "testuseronboarding@yopmail.com")
      @user = @requester
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      get(:show, construct_params(id: OnboardingRequest.last.display_id))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
      @account.employee_onboarding_form.update_active(true)
    end
    it "onboarding request show" do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      @user = @requester
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      get(:show, construct_params(id: OnboardingRequest.last.display_id))
      assert_response(200)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response, "onboarding_request" => summary_json(OnboardingRequest.last, true))
    end
    it 'should throw requester email missing error' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      @user = @requester
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      allow_any_instance_of(EmployeeOnboarding::RequestsController).to receive(:requester_email).and_return(nil)
      get(:show, params: { id: OnboardingRequest.last.display_id })
      assert_response(400)
    end
    it 'should throw bad request error' do
       delete_all_actors_with_forms
       create_v2_fields_and_actors
       header_params
       @user = @requester
       @actor_id = 1
       form = @account.employee_onboarding_form.actor_form
       form_data = construct_form_data(form.fields)
       create_onboarding_request(form_data.to_json)
       allow_any_instance_of(EmployeeOnboardingForm).to receive(:active_users).and_return(nil)
       get(:show, params: { id: OnboardingRequest.last.display_id })
       assert_response(404)
     end
    it 'should throw bad request error for not getting the email from accounts' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      @user = @requester
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      allow_any_instance_of(Account).to receive(:get_user_for_email).and_return(nil)
      get(:show, params: { id: OnboardingRequest.last.display_id })
      assert_response(403)
    end
    it "onboarding request show with invalid requester" do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      @user = @requester
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      header_params(header_email: add_new_user(@account).email)
      get(:show, construct_params(id: OnboardingRequest.last.display_id))
      assert_response(403)
    end
    it "onboarding index without proper eob" do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      @account.employee_onboarding_form.update_active(true)
      @requester = add_new_user(@account, email: "testuseronboarding@yopmail.com")
      @user = @requester
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      get(:index, controller_params)
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it "onboarding request index without active eob" do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      @account.employee_onboarding_form.update_active(false)
      @requester = add_new_user(@account, email: "testuseronboarding@yopmail.com")
      @user = @requester
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      get(:index, controller_params)
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
      @account.employee_onboarding_form.update_active(true)
    end
    it "onboarding request index" do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      @user = @requester
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      create_onboarding_request(form_data.to_json)
      get(:index, controller_params)
      assert_response(200)
      actual_response = parse_response(response.body)
      index_array = []
      OnboardingRequest.all.each { |o| (index_array << request_create_json(o)) }
      match_custom_json(actual_response, "onboarding_requests" => index_array)
    end
    it "onboarding request ticket without active eob" do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      @account.employee_onboarding_form.update_active(false)
      header_params
      @tmp_name = "Test Template"
      @parent_template = (ob_parent_template or create_onboarding_template({ name: (@tmp_name) }, true))
      @template = create_onboarding_template(name: "Child Template")
      @user = @requester
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      onb_req = @account.employee_onboardings.awaiting_information(@user).first
      onb_req.status = 3
      onb_req.ticket_id = create_ticket(requester_id: @user.id).id
      onb_req.save!
      get(:tickets, construct_params(id: onb_req.display_id))
      assert_response(403)
      @account.employee_onboarding_form.update_active(true)
    end
    it "onboarding request ticket without proper eob" do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      @requester = add_new_user(@account, email: "testuseronboarding@yopmail.com")
      @user = @requester
      @tmp_name = "Test Template"
      @parent_template = (ob_parent_template or create_onboarding_template({ name: (@tmp_name) }, true))
      @template = create_onboarding_template(name: "Child Template")
      @user = @requester
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      onb_req = @account.employee_onboardings.awaiting_information(@user).first
      onb_req.status = 3
      onb_req.ticket_id = create_ticket(requester_id: @user.id).id
      onb_req.save!
      get(:tickets, construct_params(id: onb_req.display_id))
      assert_response(403)
    end
    it "onboarding request ticket" do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      @tmp_name = "Test Template"
      @parent_template = (ob_parent_template or create_onboarding_template({ name: (@tmp_name) }, true))
      @template = create_onboarding_template(name: "Child Template")
      @user = @requester
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      onb_req = @account.employee_onboardings.awaiting_information(@user).first
      onb_req.status = 3
      onb_req.ticket_id = create_ticket(requester_id: @user.id).id
      onb_req.save!
      get(:tickets, construct_params(id: onb_req.display_id))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response.any?).to(eq(true))
    end
    it "onboarding request form" do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      get(:form, controller_params)
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response.any?).to(eq(true))
    end
    it "onboarding request index with super user inactive eob" do
      login_admin
      @account.employee_onboarding_form.update_active(false)
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      get(:index, controller_params)
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it "onboarding request index with super user login as agent" do
      login_as(@test_agent)
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      get(:index, controller_params)
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it "onboarding request index with super user" do

      delete_all_actors_with_forms
      create_v2_fields_and_actors
      @account.employee_onboarding_form.update_active(true)
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      @user = add_new_user(@account)
      create_onboarding_request(form_data.to_json)
      @user = get_admin
      create_onboarding_request(form_data.to_json)
      login_as(get_admin)
      get(:index, controller_params)
      assert_response(200)
      actual_response = parse_response(response.body)
      index_array = []
      OnboardingRequest.all.each { |o| (index_array << request_create_json(o)) }
      match_custom_json(actual_response, "onboarding_requests" => index_array)
    end
    it "onboarding request show with super user" do

      delete_all_actors_with_forms
      create_v2_fields_and_actors
      @account.employee_onboarding_form.update_active(true)
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      @user = add_new_user(@account)
      create_onboarding_request(form_data.to_json)
      login_as(get_admin)
      get(:show, construct_params(id: OnboardingRequest.last.display_id))
      assert_response(200)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response, "onboarding_request" => summary_json(OnboardingRequest.last, true))
    end
    it "onboarding request form with super user" do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      login_as(get_admin)
      get(:form, controller_params)
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response.any?).to(eq(true))
    end
    it "onboarding request ticket with super user" do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      @user = add_new_user(@account)
      @tmp_name = "Test Template"
      @parent_template = (ob_parent_template or create_onboarding_template({ name: (@tmp_name) }, true))
      @template = create_onboarding_template(name: "Child Template")
      @actor_id = 1
      form = @account.employee_onboarding_form.actor_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      onb_req = @account.employee_onboardings.awaiting_information(@user).first
      onb_req.status = 3
      onb_req.ticket_id = create_ticket(requester_id: @user.id).id
      onb_req.save!
      login_as(get_admin)
      get(:tickets, construct_params(id: onb_req.display_id))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response.any?).to(eq(true))
    end

    it 'onboarding request with catalog items mandatory fields with prefill data' do
      @account.employee_onboarding_form.update_active(true)
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      create_sample_kit_with_prefill_items
      form = @account.reload.employee_onboarding_form.reload.actor_form
      @eob_api = true
      req_data = create_req_data(form.active_fields)
      post(:create, params: construct_params(fields: req_data)[:params])
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response, 'onboarding_request' => summary_json(OnboardingRequest.last, true))
      puts @item.id
      puts OnboardingRequest.last.actor_data.first.item_data
      assert_includes(OnboardingRequest.last.actor_data.first.item_data[@item.id.to_s], {'name' => 'cf_reponame_1', 'value' => 'testrepo'})
    end

    it 'onboarding request with catalog items custom mandatory fields with no prefill data' do
      @account.employee_onboarding_form.update_active(true)
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      create_sample_kit_with_mandatory_custom_fields_with_no_prefill_data
      form = @account.reload.employee_onboarding_form.reload.actor_form
      @eob_api = true
      req_data = create_req_data(form.active_fields)
      post(:create, params: construct_params(fields: req_data)[:params])
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response, 'onboarding_request' => summary_json(OnboardingRequest.last, true))
      refute_includes(OnboardingRequest.last.actor_data.first.item_data.keys.map(&:to_i), @item.id)
    end

    it 'onboarding request with catalog items custom mandatory fields with some prefill data' do
      @account.employee_onboarding_form.update_active(true)
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      create_sample_kit_with_mandatory_custom_fields_with_some_prefill_data
      form = @account.reload.employee_onboarding_form.reload.actor_form
      @eob_api = true
      req_data = create_req_data(form.active_fields)
      post(:create, params: construct_params(fields: req_data)[:params])
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response, 'onboarding_request' => summary_json(OnboardingRequest.last, true))
      refute_includes(OnboardingRequest.last.actor_data.first.item_data.keys.map(&:to_i), @item.id)
    end

    it 'onboarding request with catalog items mandatory without required fields' do
      @account.employee_onboarding_form.update_active(true)
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      create_sample_kit_item_mandatory_without_required_fields
      form = @account.reload.employee_onboarding_form.reload.actor_form
      @eob_api = true
      req_data = create_req_data(form.active_fields)
      post(:create, params: construct_params(fields: req_data)[:params])
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response, 'onboarding_request' => summary_json(OnboardingRequest.last, true))
      assert_includes(OnboardingRequest.last.actor_data.first.item_data.keys.map(&:to_i), @item.id)
    end

    it 'onboarding request with catalog items with dynamic section with prefill required fields' do
      @account.employee_onboarding_form.update_active(true)
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      create_service_item_with_dynamic_section
      form = @account.reload.employee_onboarding_form.reload.actor_form
      @eob_api = true
      req_data = create_req_data(form.active_fields)
      post(:create, params: construct_params(fields: req_data)[:params])
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response, 'onboarding_request' => summary_json(OnboardingRequest.last, true))
      assert_includes(OnboardingRequest.last.actor_data.first.item_data.keys.map(&:to_i), @item.id)
    end

    it 'onboarding request with catalog items with dynamic section without prefill required fields' do
      @account.employee_onboarding_form.update_active(true)
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      create_service_item_with_dynamic_section_without_prefill
      form = @account.reload.employee_onboarding_form.reload.actor_form
      @eob_api = true
      req_data = create_req_data(form.active_fields)
      post(:create, params: construct_params(fields: req_data)[:params])
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response, 'onboarding_request' => summary_json(OnboardingRequest.last, true))
      refute_includes(OnboardingRequest.last.actor_data.first.item_data.keys.map(&:to_i), @item.id)
    end

    it 'onboarding request with catalog items with dependent nested fields' do
      @account.employee_onboarding_form.update_active(true)
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      create_sample_kit_with_dependent_fields
      form = @account.reload.employee_onboarding_form.reload.actor_form
      @eob_api = true
      req_data = create_req_data(form.active_fields)
      post(:create, params: construct_params(fields: req_data)[:params])
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response, 'onboarding_request' => summary_json(OnboardingRequest.last, true))
      item_data = OnboardingRequest.last.actor_data.first.item_data
      assert_includes(item_data.keys.map(&:to_i), @item.id)
      assert(item_data[@item.id.to_s].any? { |data| data.key?('options_meta') })
    end

    it 'should not create onboarding request with deleted user in actor' do
      @account.employee_onboarding_form.update_active(true)
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      header_params
      form = @account.reload.employee_onboarding_form.actor_form
      @eob_api = true
      req_data = create_req_data(form.fields)
      # Avoid @requester (X-Run-As-Requester) or @test_agent (API session): soft-deleting either yields 403 before validation (400).
      deleted_actor = add_new_user(@account, email: "eob_deleted_actor#{SecureRandom.hex(4)}@yopmail.com")
      deleted_actor.deleted = true
      deleted_actor.save(validate: false)
      req_data['actor_2'] = deleted_actor.email
      post :create, params: construct_params(fields: req_data)[:params]
      assert_response(400)
    end

    private

    def header_params(header_email: "testuseronboarding@yopmail.com")
      @requester = add_new_user(@account, email: header_email)
      @requester_group = add_requester_group(@account, @requester)
      update_form_group_v2(requester: ([@requester_group.id]))
      request.headers["X-Run-As-Requester"] = @requester.email
    end
    def header_params_agent(header_email: "testuseronboardingagent@yopmail.com")
      @agent_group = create_group(@account)
      update_form_group_v2(agent: ([@agent_group.id]))
      @eob_agent = add_test_agent(@account, group_id: @agent_group.id, role: (@account.roles.find_by(name: 'IT Agent')&.id))
      request.headers["X-Run-As-Requester"] = @eob_agent.email
    end
    def create_sample_kit
      create_service_category_with_visiblity
      @item = create_service_item(@category.id)
      kit_details = { name: "Chennai Dev kit", items: ([{ "id" => @item.id, "required" => true }]), conditions: ({ data: ([]) }), actor_id: 1 }
      build_kit(kit_details)
    end
    def create_sample_kit_for_agent_group_visibility
      create_service_category_with_visiblity
      @item = create_service_item(@category.id, agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: ({ group_id: @agent_group.id }))
      kit_details = { name: "Chennai Dev kit", items: ([{ "id" => @item.id, "required" => true }]), conditions: ({ data: ([]) }), actor_id: 1 }
      build_kit(kit_details)
    end
    def create_sample_kit_with_multiselect_fields
      create_service_category_with_visiblity
      @item = create_service_item(@category.id, agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: ({ group_id: @agent_group.id }))
      field_id_data_source_mapping = @account.reload.employee_onboarding_form.actor_form.active_fields.select do |field|
        field if field.multi_select_field?
      end.collect do |f|
        [f.id, f]
      end.compact
      data_array = []
      field_id_data_source_mapping.each do |id, data_source|
        (data_array << { field: id, value: [get_field_value(data_source)[:value]].flatten, operator: ["includes"].sample })
      end
      kit_details = { name: "Chennai Dev kit", items: ([{ "id" => @item.id, "required" => true }]), conditions: ({ data: data_array }), actor_id: 1 }
      build_kit(kit_details)
    end
    def create_sample_kit_for_requester_group_visibility
      create_service_category_with_visiblity
      @item = create_service_item(@category.id, group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], requester_group_visibilities: ({ group_id: @requester_group.id }))
      kit_details = { name: "Chennai Dev kit", items: ([{ "id" => @item.id, "required" => true }]), conditions: ({ data: ([]) }), actor_id: 1 }
      build_kit(kit_details)
    end

    def create_sample_kit_with_prefill_items
      create_service_category_with_visiblity
      @item = create_service_item_with_custom_nested_fields(@category.id, {label_value: [:text]})
      kit_details = { name: 'Chennai Dev kit', items: ([{ 'id' => @item.id, 'required' => true, 'prefillData' => [{'name' => 'cf_reponame_1', 'value' => 'testrepo'}]}]), conditions: ({ data: ([]) }), actor_id: 1 }
      build_kit(kit_details)
    end

    def create_sample_kit_with_mandatory_custom_fields_with_no_prefill_data
      create_service_category_with_visiblity
      @item = create_service_item_with_custom_fields(@category.id, {label_value: [:number, :decimal, :checkbox]})
      kit_details = { name: 'Chennai Dev kit', items: ([{ 'id' => @item.id, 'required' => true}]), conditions: ({ data: ([]) }), actor_id: 1 }
      build_kit(kit_details)
    end

    def create_sample_kit_with_mandatory_custom_fields_with_some_prefill_data
      create_service_category_with_visiblity
      @item = create_service_item_with_custom_fields(@category.id, {label_value: [:number, :decimal, :checkbox]})
      kit_details = { name: 'Chennai Dev kit', items: ([{ 'id' => @item.id, 'required' => true, 'prefillData' => [{'name' => 'cf_number_1', 'value' => 1234}]}]), conditions: ({ data: ([]) }), actor_id: 1 }
      build_kit(kit_details)
    end

    def create_service_item_with_dynamic_section
      create_service_category_with_visiblity
      @item = create_service_item_with_dynamic_section_for_first_choice(@category.id, {label_value: [:dropdown]})
      kit_details = { name: 'Chennai Dev kit', items: ([{ 'id' => @item.id, 'required' => true, 'prefillData' => [{'name' => @item.fields[0].name, 'value' => @item.fields[0].choices[0].value}, {'name' => @item.fields[0].fields[0].name, 'value' => 'firstchoice'}, {'name' => @item.fields[0].fields[1].name, 'value' => 'testvalue'}]}]), conditions: ({ data: ([]) }), actor_id: 1 }
      build_kit(kit_details)
    end

    def create_service_item_with_dynamic_section_without_prefill
      create_service_category_with_visiblity
      @item = create_service_item_with_dynamic_section_for_first_choice(@category.id, {label_value: [:dropdown]})
      kit_details = { name: 'Chennai Dev kit', items: ([{ 'id' => @item.id, 'required' => true, 'prefillData' => [{'name' => @item.fields[0].name, 'value' => @item.fields[0].choices[0].value}]}]), conditions: ({ data: ([]) }), actor_id: 1 }
      build_kit(kit_details)
    end

    def create_sample_kit_item_mandatory_without_required_fields
      create_service_category_with_visiblity
      @item = create_service_item_with_custom_nested_fields(@category.id, {label_value: [:text], required: false})
      kit_details = { name: 'Chennai Dev kit', items: ([{ 'id' => @item.id, 'required' => true, 'prefillData' => [{'name' => 'cf_reponame_1', 'value' => 'testrepo'}]}]), conditions: ({ data: ([]) }), actor_id: 1 }
      build_kit(kit_details)
    end

    def create_sample_kit_with_dependent_fields
      create_service_category_with_visiblity
      @item = create_service_item_with_custom_nested_fields(@category.id, {label_value: [:text], required: false})
      kit_details = { name: 'Chennai Dev kit', items: ([{ 'id' => @item.id, 'required' => true, 'prefillData' => [{'name' => 'cf_dependent_1', 'value' => 'category 2', 'rule_type' => 'nested_rule', 'field_type' => 'nested_field', 'nested_label' => 'category 2', 'nested_rules' => [{'name' => 'cf_02_category1_1', 'value' => 'subcategory 1'}, {'name' => 'cf_01_category2_1', 'value' => 'item 2'}]}]}]), conditions: ({ data: ([]) }), actor_id: 1 }
      build_kit(kit_details)
    end

    def create_service_category_with_visiblity
      @category = create_service_category
      @category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
      @category.save!
      @category
    end
    def build_kit(kit_details)
      kit = @account.onboarding_kits.build
      kit.field_data = kit_details.except(:items, :actor_id)
      kit.item_data = kit_details[:items]
      kit.actor_id = kit_details[:actor_id]
      kit.save!
      @account.clear_kits_index_from_cache
    end
  end
end
