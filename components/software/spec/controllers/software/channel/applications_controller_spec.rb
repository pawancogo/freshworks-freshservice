# frozen_string_literal: true
require_relative '../../../spec_helper'

module Software
  module Channel
    RSpec.describe ApplicationsController, type: :controller, v2_controller: true do
      routes { Software::Engine.routes }
      include(Software::ApplicationsTestHelper)
      include(Software::ApplicationInstallationsTestHelper)
      include(::Contract::ContractsTestHelper)
      include(Software::ApplicationUsersTestHelper)
      include(JsonPattern)
      before do
        setup
        common_setup
      end
      def common_setup
        stub_public_api
        @account.features.saas_app_management.create
        MemoizeUntil.clear_now_for(:day, :software_id_vs_names)
        Directory::Software.create(name: 'Freshservice', alternate_names: (%w[FS FService freshservice]), publisher_name: 'Freshworks', official_url: 'www.freshservice.com', category: (['IT Service Management']), is_suite: false)
        Directory::Software.create(name: 'Freshdesk', alternate_names: (['freshdesk']), publisher_name: 'Freshworks', official_url: 'www.freshdesk.com', category: (['customer service software']), is_suite: false)
        Directory::Software.create(name: 'box', alternate_names: (['box']), publisher_name: 'Box', official_url: 'https://www.box.com/home', category: (['Cloud Content Collaboration']), is_suite: false)
      end
      def wrap_cname(params = {})
        { application: params }
      end
      it('find or create without name given') do
        stub_private_api
        post(:find_or_create, construct_params(label: 'freshservice', source: 'software', application_type: 'saas', instance_identifier: 'one.fs.com', version: 'private'))
        assert_response(400)
        match_json([bad_request_error_pattern('name', :missing_field, code: :missing_field)])
      end
      it('find or create without label given') do
        stub_private_api
        post(:find_or_create, construct_params(name: 'Freshservice', source: 'software', application_type: 'saas', version: 'private'))
        assert_response(400)
        match_json([bad_request_error_pattern('label', :missing_field, code: :missing_field)])
      end
      it('find or create without application type') do
        stub_private_api
        post(:find_or_create, construct_params(name: 'Freshservice', source: 'software', label: 'freshservice', version: 'private'))
        assert_response(400)
        match_json([bad_request_error_pattern('application_type', :missing_field, code: :missing_field)])
      end
      it('find or create with invalid field in request') do
        stub_private_api
        allow_any_instance_of(ApplicationsController).to(receive(:set_category_manufacturer).and_return(true))
        post(:find_or_create, construct_params(invalid_field: 'invalid_value', source: 'software', application_type: 'saas', name: 'Freshservice', label: 'freshservice', version: 'private'))
        assert_response(200)
      end
      it('find or create with directory ref id in request') do
        stub_private_api
        allow_any_instance_of(ApplicationsController).to(receive(:set_category_manufacturer).and_return(true))
        post(:find_or_create, construct_params(application_type: 'saas', source: 'software', name: 'Freshservice', label: 'freshservice', version: 'private'))
        assert_response(200)
      end
      it('find or create with non string name') do
        stub_private_api
        post(:find_or_create, construct_params(name: 0, source: 'software', label: 'freshservice', application_type: 'saas', version: 'private'))
        assert_response(400)
        match_json([bad_request_error_pattern('name', :datatype_mismatch, expected_data_type: (String), prepend_msg: :input_received, given_data_type: (Integer), code: :datatype_mismatch)])
      end
      it('find or create with name exceeding char limit') do
        stub_private_api
        post(:find_or_create, construct_params(name: ('a' * 257), source: 'software', label: 'freshservice', application_type: 'saas', version: 'private'))
        assert_response(400)
        match_json([bad_request_error_pattern('name', :too_long_too_short, element_type: 'characters', current_count: 257, min_count: 1, max_count: (ApiConstants::MAX_LENGTH_STRING), code: :invalid_value)])
      end
      it('find or create with non string label') do
        stub_private_api
        post(:find_or_create, construct_params(name: 'Freshservice', source: 'software', label: 0, application_type: 'saas', version: 'private'))
        assert_response(400)
        match_json([bad_request_error_pattern('label', :datatype_mismatch, expected_data_type: (String), prepend_msg: :input_received, given_data_type: (Integer), code: :datatype_mismatch)])
      end
      it('find or create with label exceeding char limit') do
        stub_private_api
        post(:find_or_create, construct_params(name: 'Freshservice', source: 'software', label: ('a' * 257), application_type: 'saas', version: 'private'))
        assert_response(400)
        match_json([bad_request_error_pattern('label', :too_long_too_short, element_type: 'characters', current_count: 257, min_count: 1, max_count: (ApiConstants::MAX_LENGTH_STRING), code: :invalid_value)])
      end
      it('find or create with instance identifier exceeding char limit') do
        stub_private_api
        post(:find_or_create, construct_params(name: 'Freshservice', source: 'software', label: 'freshservice', instance_identifier: ('a' * 257), application_type: 'saas', version: 'private'))
        assert_response(400)
        match_json([bad_request_error_pattern('instance_identifier', :too_long_too_short, element_type: 'characters', current_count: 257, min_count: 1, max_count: (ApiConstants::MAX_LENGTH_STRING), code: :invalid_value)])
      end
      it('find or create with non string app type') do
        stub_private_api
        post(:find_or_create, construct_params(name: 'chrome', source: 'software', label: 'freshservice', application_type: 1, version: 'private'))
        assert_response(400)
        match_json([bad_request_error_pattern('application_type', :datatype_mismatch, expected_data_type: (String), prepend_msg: :input_received, given_data_type: (Integer), code: :datatype_mismatch)])
      end
      it('find or create with invalid app type') do
        stub_private_api
        post(:find_or_create, construct_params(name: 'chrome', source: 'software', label: 'freshservice', application_type: 'sample', version: 'private'))
        assert_response(400)
        match_json([bad_request_error_pattern('application_type', :"It should be one of these values: 'desktop,saas,mobile'", code: :invalid_value)])
      end
      it('find or create with invalid status') do
        stub_private_api
        post(:find_or_create, construct_params(name: 'chrome', source: 'software', label: 'freshservice', application_type: 'saas', status: 'sample', version: 'private'))
        assert_response(400)
        match_json([bad_request_error_pattern('status', :"It should be one of these values: 'restricted,ignored,managed,discovered,disabled,in review,needs review'", code: :invalid_value)])
      end
      it('find or create with non string status') do
        stub_private_api
        post(:find_or_create, construct_params(name: 'chrome', source: 'software', label: 'freshservice', application_type: 'saas', status: 1, version: 'private'))
        assert_response(400)
        match_json([bad_request_error_pattern('status', :datatype_mismatch, expected_data_type: (String), prepend_msg: :input_received, given_data_type: (Integer), code: :datatype_mismatch)])
      end
      it('find or create with non string description') do
        stub_private_api
        post(:find_or_create, construct_params(name: 'chrome', source: 'software', label: 'freshservice', application_type: 'saas', description: 1, version: 'private'))
        assert_response(400)
        match_json([bad_request_error_pattern('description', :datatype_mismatch, expected_data_type: (String), prepend_msg: :input_received, given_data_type: (Integer), code: :datatype_mismatch)])
      end
      it('find or create with desc exceeding char limit') do
        stub_private_api
        post(:find_or_create, construct_params(name: 'chrome', source: 'software', label: 'freshservice', application_type: 'saas', description: ('a' * 2001), version: 'private'))
        assert_response(400)
        match_json([bad_request_error_pattern('description', :"Has 2001 characters, it can have maximum of 2000 characters")])
      end
      it('find or create with non string notes') do
        stub_private_api
        post(:find_or_create, construct_params(name: 'chrome', source: 'software', label: 'freshservice', application_type: 'saas', notes: 1, version: 'private'))
        assert_response(400)
        match_json([bad_request_error_pattern('notes', :datatype_mismatch, expected_data_type: (String), prepend_msg: :input_received, given_data_type: (Integer), code: :datatype_mismatch)])
      end
      it('find or create with notes exceeding char limit') do
        stub_private_api
        post(:find_or_create, construct_params(name: 'chrome', source: 'software', label: 'freshservice', application_type: 'saas', notes: ('a' * 2001), version: 'private'))
        assert_response(400)
        match_json([bad_request_error_pattern('notes', :"Has 2001 characters, it can have maximum of 2000 characters")])
      end
      it('find or create with non string category') do
        stub_private_api
        post(:find_or_create, construct_params(name: 'chrome', source: 'software', label: 'freshservice', application_type: 'saas', category: 1, version: 'private'))
        assert_response(400)
        match_json([bad_request_error_pattern('category', :datatype_mismatch, expected_data_type: (String), prepend_msg: :input_received, given_data_type: (Integer), code: :datatype_mismatch)])
      end
      it('find or create with category exceeding char limit') do
        stub_private_api
        post(:find_or_create, construct_params(name: 'chrome', source: 'software', label: 'freshservice', application_type: 'saas', category: ('a' * 257), version: 'private'))
        assert_response(400)
        match_json([bad_request_error_pattern('category', :"Has 257 characters, it can have maximum of 255 characters", code: :invalid_value)])
      end
      it('find or create with non array sources') do
        stub_private_api
        post(:find_or_create, construct_params(name: 'chrome', source: 'software', label: 'freshservice', application_type: 'saas', sources: 1, version: 'private'))
        assert_response(400)
        match_json([bad_request_error_pattern('sources', :datatype_mismatch, expected_data_type: (Array), prepend_msg: :input_received, given_data_type: (Integer), code: :datatype_mismatch)])
      end
      it('find or create with more than 10 sources') do
        stub_private_api
        app_name = ('app' + Time.now.to_i.to_s)
        sources = []
        11.times { |i| (sources << "source_#{i}") }
        post(:find_or_create, construct_params(name: app_name, source: 'software', label: 'freshservice', application_type: 'saas', sources: sources, version: 'private'))
        assert_response(400)
        match_json([bad_request_error_pattern('sources', :"Sources can have maximum of 10 values", code: :invalid_value)])
      end
      it('find or create with array of non string values as sources') do
        stub_private_api
        post(:find_or_create, construct_params(name: 'chrome', source: 'software', label: 'freshservice', application_type: 'saas', sources: ([1]), version: 'private'))
        assert_response(400)
        error_pattern = bad_request_error_pattern('sources', :"It should be of type String", code: :datatype_mismatch)
        error_pattern[:nested_field] = 'sources.[0]'
        match_json([error_pattern])
      end
      it('find or create with array of string exceeding char limit in sources') do
        stub_private_api
        post(:find_or_create, construct_params(name: 'chrome', source: 'software', label: 'freshservice', application_type: 'saas', sources: ([('a' * 51)]), version: 'private'))
        assert_response(400)
        error_pattern = bad_request_error_pattern('sources', :too_long_too_short, element_type: 'characters', current_count: 51, min_count: 1, max_count: 50, code: :invalid_value)
        error_pattern[:nested_field] = 'sources.[0]'
        match_json([error_pattern])
      end
      it('find or create without saas management featue') do
        begin
          (stub_private_api
           @account.features.cmdb.destroy
           @account.features.saas_app_management.destroy
           @account.reload
           post(:find_or_create, construct_params(name: 'chrome', source: 'software', label: 'freshservice', application_type: 'saas', version: 'private'))
           assert_response(403)
           match_json(request_error_pattern(:require_feature, feature: 'Cmdb,Saas App Management')))
        ensure
          (@account.features.cmdb.create
           @account.features.saas_app_management.create)
        end
      end
      it('find or create') do
        stub_private_api
        input_params = { name: Faker::Lorem.words(number: 3).join(''), label: Faker::Lorem.words(number: 3).join(''), source: 'software', instance_identifier: Faker::Lorem.words(number: 3).join(''), description: Faker::Lorem.words(number: 10).join(''), category: ('cat' + Time.now.to_i.to_s), notes: Faker::Lorem.words(number: 10).join(''), status: 'managed', application_type: 'saas', version: 'private' }
        allow_any_instance_of(ApplicationsController).to(receive(:set_category_manufacturer).and_return(true))
        post(:find_or_create, construct_params(input_params))
        assert_response(201)
        app = @account.cmdb_applications.find_by(name: input_params[:label])
        expect(app).to_not(be_nil)
        expected_response = app_show_pattern(app, true)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response))
      end
      it('find or create by matching ref id and inst id') do
        stub_private_api
        ref_software = load_software(name: 'Freshservice')
        app = create_application(instance_identifier: Faker::Lorem.words(number: 3).join(''), directory_ref_id: ref_software.id)
        input_params = { name: 'Freshservice', source: 'software', label: Faker::Lorem.words(number: 3).join(''), instance_identifier: app.instance_identifier, description: Faker::Lorem.words(number: 10).join(''), category: ('cat' + Time.now.to_i.to_s), notes: Faker::Lorem.words(number: 10).join(''), status: 'managed', application_type: 'saas', version: 'private' }
        allow_any_instance_of(ApplicationsController).to(receive(:set_category_manufacturer).and_return(true))
        post(:find_or_create, construct_params(input_params))
        assert_response(200)
        app.reload
        expect(app).to_not(be_nil)
        expected_response = app_show_pattern(app, true)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response))
      end
      it('find or create by matching ref id and inst id in uppercase') do
        stub_private_api
        ref_software = load_software(name: 'Freshservice')
        app = create_application(instance_identifier: Faker::Lorem.words(number: 3).join(''), directory_ref_id: ref_software.id)
        input_params = { name: 'Freshservice', source: 'software', label: Faker::Lorem.words(number: 3).join(''), application_type: 'saas', instance_identifier: app.instance_identifier.upcase }
        allow_any_instance_of(ApplicationsController).to(receive(:set_category_manufacturer).and_return(true))
        post(:find_or_create, construct_params(input_params))
        assert_response(200)
        app.reload
        expect(app).to_not(be_nil)
        expected_response = app_show_pattern(app, true)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response))
      end
      it('find or create by matching ref id and inst id in capitalcase') do
        stub_private_api
        ref_software = load_software(name: 'Freshservice')
        app = create_application(instance_identifier: Faker::Lorem.words(number: 3).join(''), directory_ref_id: ref_software.id)
        input_params = { name: 'Freshservice', source: 'software', label: Faker::Lorem.words(number: 3).join(''), instance_identifier: app.instance_identifier.capitalize, description: Faker::Lorem.words(number: 10).join(''), category: ('cat' + Time.now.to_i.to_s), notes: Faker::Lorem.words(number: 10).join(''), status: 'managed', application_type: 'saas', sources: ([('desktop_' + Time.now.to_i.to_s), ('saas_' + Time.now.to_i.to_s)]), version: 'private' }
        allow_any_instance_of(ApplicationsController).to(receive(:set_category_manufacturer).and_return(true))
        post(:find_or_create, construct_params(input_params))
        assert_response(200)
        app.reload
        expect(app).to_not(be_nil)
        expected_response = app_show_pattern(app, true)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response))
      end
      it('find or create by matching ref id and label') do
        stub_private_api
        ref_software = load_software(name: 'Freshservice')
        app = create_application(directory_ref_id: ref_software.id)
        input_params = { name: 'Freshservice', source: 'software', label: app.name, instance_identifier: Faker::Lorem.words(number: 3).join(''), description: Faker::Lorem.words(number: 10).join(''), category: ('cat' + Time.now.to_i.to_s), notes: Faker::Lorem.words(number: 10).join(''), status: 'managed', application_type: 'saas', sources: ([('desktop_' + Time.now.to_i.to_s), ('saas_' + Time.now.to_i.to_s)]), version: 'private' }
        allow_any_instance_of(ApplicationsController).to(receive(:set_category_manufacturer).and_return(true))
        post(:find_or_create, construct_params(input_params))
        assert_response(200)
        app = @account.cmdb_applications.find_by(name: input_params[:label])
        expect(app).to_not(be_nil)
        expected_response = app_show_pattern(app, true)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response))
      end
      it('find or create by matching ref id and name') do
        stub_private_api
        ref_software = load_software(name: 'Freshdesk')
        create_application(name: 'Freshdesk', directory_ref_id: ref_software.id)
        input_params = { name: 'Freshdesk', source: 'software', label: Faker::Lorem.words(number: 3).join(''), instance_identifier: Faker::Lorem.words(number: 3).join(''), description: Faker::Lorem.words(number: 10).join(''), category: ('cat' + Time.now.to_i.to_s), notes: Faker::Lorem.words(number: 10).join(''), status: 'managed', application_type: 'saas', sources: ([('desktop_' + Time.now.to_i.to_s), ('saas_' + Time.now.to_i.to_s)]), version: 'private' }
        allow_any_instance_of(ApplicationsController).to(receive(:set_category_manufacturer).and_return(true))
        post(:find_or_create, construct_params(input_params))
        assert_response(200)
        app = @account.cmdb_applications.find_by(name: input_params[:name])
        expect(app).to_not(be_nil)
        expected_response = app_show_pattern(app, true)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response))
      end
      it('find or create by matching ref id and label without inst id') do
        stub_private_api
        ref_software = load_software(name: 'Freshservice')
        app = create_application(directory_ref_id: ref_software.id, instance_identifier: Faker::Lorem.words(number: 3).join(''))
        input_params = { name: 'Freshservice', source: 'software', label: app.name, description: Faker::Lorem.words(number: 10).join(''), category: ('cat' + Time.now.to_i.to_s), notes: Faker::Lorem.words(number: 10).join(''), status: 'managed', application_type: 'saas', sources: ([('desktop_' + Time.now.to_i.to_s), ('saas_' + Time.now.to_i.to_s)]), version: 'private' }
        allow_any_instance_of(ApplicationsController).to(receive(:set_category_manufacturer).and_return(true))
        post(:find_or_create, construct_params(input_params))
        assert_response(200)
        app = @account.cmdb_applications.find_by(name: input_params[:label])
        expect(app).to_not(be_nil)
        expected_response = app_show_pattern(app, true)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response))
      end
      it('find or create by matching ref id and name without inst id') do
        stub_private_api
        ref_software = load_software(name: 'Freshdesk')
        create_application(name: 'Freshdesk', directory_ref_id: ref_software.id, instance_identifier: Faker::Lorem.words(number: 3).join(''))
        input_params = { name: 'Freshdesk', source: 'software', label: Faker::Lorem.words(number: 3).join(''), description: Faker::Lorem.words(number: 10).join(''), category: ('cat' + Time.now.to_i.to_s), notes: Faker::Lorem.words(number: 10).join(''), status: 'managed', application_type: 'saas', sources: ([('desktop_' + Time.now.to_i.to_s), ('saas_' + Time.now.to_i.to_s)]), version: 'private' }
        allow_any_instance_of(ApplicationsController).to(receive(:set_category_manufacturer).and_return(true))
        post(:find_or_create, construct_params(input_params))
        assert_response(200)
        app = @account.cmdb_applications.find_by(name: input_params[:name])
        expect(app).to_not(be_nil)
        expected_response = app_show_pattern(app, true)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response))
        app.destroy
      end
      it('find or create by matching ref id and with label name inst id mismatch') do
        stub_private_api
        ref_software = load_software(name: 'Freshdesk')
        create_application(name: 'Freshdesk', directory_ref_id: ref_software.id, instance_identifier: Faker::Lorem.words(number: 3).join(''))
        input_params = { name: Faker::Lorem.words(number: 3).join(''), source: 'software', label: Faker::Lorem.words(number: 3).join(''), instance_identifier: Faker::Lorem.words(number: 3).join(''), description: Faker::Lorem.words(number: 10).join(''), category: ('cat' + Time.now.to_i.to_s), notes: Faker::Lorem.words(number: 10).join(''), status: 'managed', application_type: 'saas', version: 'private' }
        allow_any_instance_of(ApplicationsController).to(receive(:set_category_manufacturer).and_return(true))
        post(:find_or_create, construct_params(input_params))
        assert_response(201)
        app = @account.cmdb_applications.find_by(name: input_params[:label])
        expect(app).to_not(be_nil)
        expected_response = app_show_pattern(app, true)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response))
      end
      it('find or create by ref id mismatch label match') do
        stub_private_api
        create_application(name: 'Freshdesk')
        input_params = { name: Faker::Lorem.words(number: 3).join(''), source: 'software', label: 'Freshdesk', instance_identifier: Faker::Lorem.words(number: 3).join(''), description: Faker::Lorem.words(number: 10).join(''), category: ('cat' + Time.now.to_i.to_s), notes: Faker::Lorem.words(number: 10).join(''), status: 'managed', application_type: 'saas', sources: ([('desktop_' + Time.now.to_i.to_s), ('saas_' + Time.now.to_i.to_s)]), version: 'private' }
        allow_any_instance_of(ApplicationsController).to(receive(:set_category_manufacturer).and_return(true))
        post(:find_or_create, construct_params(input_params))
        assert_response(200)
        app = @account.cmdb_applications.find_by(name: input_params[:label])
        expect(app).to_not(be_nil)
        expected_response = app_show_pattern(app, true)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response))
      end
      it('find or create by ref id mismatch name match') do
        stub_private_api
        create_application(name: 'Freshdesk')
        input_params = { name: 'Freshdesk', source: 'software', label: Faker::Lorem.words(number: 3).join(''), instance_identifier: Faker::Lorem.words(number: 3).join(''), description: Faker::Lorem.words(number: 10).join(''), category: ('cat' + Time.now.to_i.to_s), notes: Faker::Lorem.words(number: 10).join(''), status: 'managed', application_type: 'saas', sources: ([('desktop_' + Time.now.to_i.to_s), ('saas_' + Time.now.to_i.to_s)]), version: 'private' }
        allow_any_instance_of(ApplicationsController).to(receive(:set_category_manufacturer).and_return(true))
        post(:find_or_create, construct_params(input_params))
        assert_response(200)
        app = @account.cmdb_applications.find_by(name: input_params[:name])
        expect(app).to_not(be_nil)
        expected_response = app_show_pattern(app, true)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response))
      end
      it('find or create with ref id mismatch and label in uppercase') do
        stub_private_api
        app_name = 'Freshdesk'
        create_application(name: app_name)
        input_params = { name: Faker::Lorem.words(number: 3).join(''), source: 'software', label: app_name.upcase, instance_identifier: Faker::Lorem.words(number: 3).join(''), description: Faker::Lorem.words(number: 10).join(''), category: ('cat' + Time.now.to_i.to_s), notes: Faker::Lorem.words(number: 10).join(''), status: 'managed', application_type: 'saas', sources: ([('desktop_' + Time.now.to_i.to_s), ('saas_' + Time.now.to_i.to_s)]), version: 'private' }
        allow_any_instance_of(ApplicationsController).to(receive(:set_category_manufacturer).and_return(true))
        post(:find_or_create, construct_params(input_params))
        assert_response(200)
        app = @account.cmdb_applications.find_by(name: app_name)
        expect(app).to_not(be_nil)
        expected_response = app_show_pattern(app, true)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response))
      end
      it('find or create with ref id mismatch and label in capitalcase') do
        stub_private_api
        app_name = 'Freshdesk'
        create_application(name: app_name)
        input_params = { name: Faker::Lorem.words(number: 3).join(''), source: 'software', label: app_name.capitalize, instance_identifier: Faker::Lorem.words(number: 3).join(''), description: Faker::Lorem.words(number: 10).join(''), category: ('cat' + Time.now.to_i.to_s), notes: Faker::Lorem.words(number: 10).join(''), status: 'managed', application_type: 'saas', sources: ([('desktop_' + Time.now.to_i.to_s), ('saas_' + Time.now.to_i.to_s)]), version: 'private' }
        allow_any_instance_of(ApplicationsController).to(receive(:set_category_manufacturer).and_return(true))
        post(:find_or_create, construct_params(input_params))
        assert_response(200)
        app = @account.cmdb_applications.find_by(name: app_name)
        expect(app).to_not(be_nil)
        expected_response = app_show_pattern(app, true)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response))
      end
      it('find or create with ref id mismatch and name in uppercase') do
        stub_private_api
        app_name = 'Freshdesk'
        create_application(name: app_name)
        input_params = { name: app_name.upcase, source: 'software', label: Faker::Lorem.words(number: 3).join(''), instance_identifier: Faker::Lorem.words(number: 3).join(''), description: Faker::Lorem.words(number: 10).join(''), category: ('cat' + Time.now.to_i.to_s), notes: Faker::Lorem.words(number: 10).join(''), status: 'managed', application_type: 'saas', sources: ([('desktop_' + Time.now.to_i.to_s), ('saas_' + Time.now.to_i.to_s)]), version: 'private' }
        allow_any_instance_of(ApplicationsController).to(receive(:set_category_manufacturer).and_return(true))
        post(:find_or_create, construct_params(input_params))
        assert_response(200)
        app = @account.cmdb_applications.find_by(name: app_name)
        expect(app).to_not(be_nil)
        expected_response = app_show_pattern(app, true)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response))
      end
      it('find or create with ref id mismatch and name in capitalcase') do
        stub_private_api
        app_name = 'Freshdesk'
        create_application(name: app_name)
        input_params = { name: app_name.capitalize, source: 'software', label: Faker::Lorem.words(number: 3).join(''), instance_identifier: Faker::Lorem.words(number: 3).join(''), description: Faker::Lorem.words(number: 10).join(''), category: ('cat' + Time.now.to_i.to_s), notes: Faker::Lorem.words(number: 10).join(''), status: 'managed', application_type: 'saas', sources: ([('desktop_' + Time.now.to_i.to_s), ('saas_' + Time.now.to_i.to_s)]), version: 'private' }
        allow_any_instance_of(ApplicationsController).to(receive(:set_category_manufacturer).and_return(true))
        post(:find_or_create, construct_params(input_params))
        assert_response(200)
        app = @account.cmdb_applications.find_by(name: app_name)
        expect(app).to_not(be_nil)
        expected_response = app_show_pattern(app, true)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response))
      end
      it('find or create by ref id mismatch') do
        stub_private_api
        input_params = { name: 'Freshsales', source: 'software', label: Faker::Lorem.words(number: 3).join(''), instance_identifier: Faker::Lorem.words(number: 3).join(''), description: Faker::Lorem.words(number: 10).join(''), category: ('cat' + Time.now.to_i.to_s), notes: Faker::Lorem.words(number: 10).join(''), status: 'managed', application_type: 'saas', version: 'private' }
        allow_any_instance_of(ApplicationsController).to(receive(:set_category_manufacturer).and_return(true))
        post(:find_or_create, construct_params(input_params))
        assert_response(201)
        app = @account.cmdb_applications.find_by(name: input_params[:label])
        expect(app).to_not(be_nil)
        expected_response = app_show_pattern(app, true)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response))
      end
      it('find or create by matching label and inst id') do
        stub_private_api
        label = Faker::Lorem.words(number: 3).join('')
        instance_identifier = Faker::Lorem.words(number: 3).join('')
        create_application(name: ((label + '-') + instance_identifier))
        input_params = { name: 'Freshsales', source: 'software', label: label, instance_identifier: instance_identifier, description: Faker::Lorem.words(number: 10).join(''), category: ('cat' + Time.now.to_i.to_s), notes: Faker::Lorem.words(number: 10).join(''), status: 'managed', application_type: 'saas', sources: ([('desktop_' + Time.now.to_i.to_s), ('saas_' + Time.now.to_i.to_s)]), version: 'private' }
        allow_any_instance_of(ApplicationsController).to(receive(:set_category_manufacturer).and_return(true))
        post(:find_or_create, construct_params(input_params))
        assert_response(200)
        app = @account.cmdb_applications.find_by(name: ((label + '-') + instance_identifier))
        expect(app).to_not(be_nil)
        expected_response = app_show_pattern(app, true)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response))
      end
      it('find or create by matching label matching inst id') do
        stub_private_api
        app = create_application(instance_identifier: Faker::Lorem.words(number: 3).join(''))
        input_params = { name: 'Freshsales', source: 'software', label: app.name, instance_identifier: app.instance_identifier, description: Faker::Lorem.words(number: 10).join(''), category: ('cat' + Time.now.to_i.to_s), notes: Faker::Lorem.words(number: 10).join(''), status: 'managed', application_type: 'saas', sources: ([('desktop_' + Time.now.to_i.to_s), ('saas_' + Time.now.to_i.to_s)]), version: 'private' }
        allow_any_instance_of(ApplicationsController).to(receive(:set_category_manufacturer).and_return(true))
        post(:find_or_create, construct_params(input_params))
        assert_response(200)
        app = @account.cmdb_applications.find_by(name: input_params[:label])
        expect(app).to_not(be_nil)
        expected_response = app_show_pattern(app, true)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response))
      end
      it('find or create by label match inst id mismatch') do
        stub_private_api
        app = create_application(instance_identifier: Faker::Lorem.words(number: 3).join(''))
        input_params = { name: 'Freshsales', source: 'software', label: app.name, instance_identifier: Faker::Lorem.words(number: 3).join(''), description: Faker::Lorem.words(number: 10).join(''), category: ('cat' + Time.now.to_i.to_s), notes: Faker::Lorem.words(number: 10).join(''), status: 'managed', application_type: 'saas', version: 'private' }
        allow_any_instance_of(ApplicationsController).to(receive(:set_category_manufacturer).and_return(true))
        post(:find_or_create, construct_params(input_params))
        assert_response(201)
        app = @account.cmdb_applications.find_by(name: ((input_params[:label] + '-') + input_params[:instance_identifier]))
        expect(app).to_not(be_nil)
        expected_response = app_show_pattern(app, true)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response))
      end
      it('find or create by matching name matching inst id') do
        stub_private_api
        app = create_application(instance_identifier: Faker::Lorem.words(number: 3).join(''))
        input_params = { name: app.name, source: 'software', label: Faker::Lorem.words(number: 3).join(''), instance_identifier: app.instance_identifier, description: Faker::Lorem.words(number: 10).join(''), category: ('cat' + Time.now.to_i.to_s), notes: Faker::Lorem.words(number: 10).join(''), status: 'managed', application_type: 'saas', sources: ([('desktop_' + Time.now.to_i.to_s), ('saas_' + Time.now.to_i.to_s)]), version: 'private' }
        allow_any_instance_of(ApplicationsController).to(receive(:set_category_manufacturer).and_return(true))
        post(:find_or_create, construct_params(input_params))
        assert_response(200)
        app = @account.cmdb_applications.find_by(name: input_params[:name])
        expect(app).to_not(be_nil)
        expected_response = app_show_pattern(app, true)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response))
      end
      it('find or create by name match inst id mismatch') do
        stub_private_api
        app = create_application(instance_identifier: Faker::Lorem.words(number: 3).join(''))
        input_params = { name: app.name, source: 'software', label: Faker::Lorem.words(number: 3).join(''), instance_identifier: Faker::Lorem.words(number: 3).join(''), description: Faker::Lorem.words(number: 10).join(''), category: ('cat' + Time.now.to_i.to_s), notes: Faker::Lorem.words(number: 10).join(''), status: 'managed', application_type: 'saas', version: 'private' }
        allow_any_instance_of(ApplicationsController).to(receive(:set_category_manufacturer).and_return(true))
        post(:find_or_create, construct_params(input_params))
        assert_response(201)
        app = @account.cmdb_applications.find_by(name: ((input_params[:label] + '-') + input_params[:instance_identifier]))
        expect(app).to_not(be_nil)
        expected_response = app_show_pattern(app, true)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response))
      end
      it('find or create for category and manufacturer enrichment') do
        stub_private_api
        ref_software = load_software(name: 'Freshdesk')
        label = Faker::Lorem.words(number: 3).join('')
        input_params = { name: 'Freshdesk', source: 'software', label: label, description: Faker::Lorem.words(number: 10).join(''), status: 'managed', application_type: 'saas', version: 'private' }
        allow_any_instance_of(ApplicationsController).to receive(:set_category_manufacturer).and_wrap_original do |original_method, *args|
          controller.params['application'].permit!
          original_method.call(*args)
        end
        post(:find_or_create, construct_params(input_params))
        app = @account.cmdb_applications.find_by(name: label)
        assert_response(201)
        expect(app).to_not(be_nil)
        expect(app.category_name).to(eq(ref_software.category&.first))
        expect(app.manufacturer_name).to(eq(ref_software.publisher_name))
      end
      it('category and manufacturer enrichment for an existing application') do
        stub_private_api
        ref_software = load_software(name: 'Freshdesk')
        app_name = 'Freshdesk'
        app = create_application(name: app_name)
        app.category_id = app.manufacturer_id = nil
        app.save
        label = Faker::Lorem.words(number: 3).join('')
        input_params = { name: app_name, source: 'software', label: label, description: Faker::Lorem.words(number: 10).join(''), status: 'managed', application_type: 'saas', version: 'private' }
        allow_any_instance_of(ApplicationsController).to receive(:set_category_manufacturer).and_wrap_original do |original_method, *args|
          controller.params['application'].permit!
          original_method.call(*args)
        end
        post(:find_or_create, construct_params(input_params))
        app = @account.cmdb_applications.find_by(name: app_name)
        assert_response(200)
        expect(app).to_not(be_nil)
        expect(app.category_name).to(eq(ref_software.category&.first))
        expect(app.manufacturer_name).to(eq(ref_software.publisher_name))
      end
      it('find or create for case insensitive enrichment') do
        stub_private_api
        ref_software = load_software(name: 'Box')
        label = Faker::Lorem.words(number: 3).join('')
        input_params = { name: 'Box', source: 'software', label: label, description: Faker::Lorem.words(number: 10).join(''), status: 'managed', application_type: 'saas', version: 'private' }
        allow_any_instance_of(ApplicationsController).to receive(:set_category_manufacturer).and_wrap_original do |original_method, *args|
          controller.params['application'].permit!
          original_method.call(*args)
        end
        post(:find_or_create, construct_params(input_params))
        app = @account.cmdb_applications.find_by(name: label)
        assert_response(201)
        expect(app).to_not(be_nil)
        expect(app.category_name).to(eq(ref_software.category&.first))
        expect(app.manufacturer_name).to(eq(ref_software.publisher_name))
      end
      it('find or create for usage fields') do
        stub_private_api
        ref_software = load_software(name: 'Box')
        label = Faker::Lorem.words(number: 3).join('')
        input_params = { name: 'Box', source: 'software', label: label, description: Faker::Lorem.words(number: 10).join(''), status: 'managed', application_type: 'saas', insights_enabled: false, minimum_usage_threshold: 40, version: 'private' }
        allow_any_instance_of(ApplicationsController).to receive(:set_category_manufacturer).and_wrap_original do |original_method, *args|
          controller.params['application'].permit!
          original_method.call(*args)
        end
        post(:find_or_create, construct_params(input_params))
        app = @account.cmdb_applications.find_by(name: label)
        assert_response(201)
        expect(app).to_not(be_nil)
        expect(app.category_name).to(eq(ref_software.category&.first))
        expect(app.manufacturer_name).to(eq(ref_software.publisher_name))
        expect(app.minimum_usage_threshold).to(eq(40))
        expect(app.insights_enabled).to(eq(false))
      end
      context 'Bulk destroy applications by config_id -' do
        it('bulk destroy for multiple apps') do
          stub_private_api
          apps = []
          config_id = SecureRandom.uuid
          3.times { (apps << create_application({config_id: config_id})) }
          allow_any_instance_of(ApplicationsController).to(receive(:check_contract_associations).and_return([]))
          delete(:bulk_destroy_by_config_id, controller_params(config_id: config_id))
          assert_response(202)
          expect(Cmdb::Application.where(name: apps.map(&:name))).to(be_empty)
        end
        it('bulk destroy without config_id') do
          stub_private_api
          expect do
            delete(:bulk_destroy_by_config_id, controller_params)
          end.to raise_error(ActionController::UrlGenerationError)
        end
        it('bulk destroy with ids empty') do
          stub_private_api
          delete(:bulk_destroy_by_config_id, controller_params(config_id: ''))
          assert_response(400)
          match_json([bad_request_error_pattern('config_id', :missing_field)])
        end
        it('bulk destroy with installations associated') do
          stub_private_api
          apps = []
          config_id = SecureRandom.uuid
          3.times do
            app = create_application({config_id: config_id})
            create_installation(application: app)
            (apps << app)
          end
          allow_any_instance_of(ApplicationsController).to(receive(:check_contract_associations).and_return([]))
          delete(:bulk_destroy_by_config_id, controller_params(config_id: config_id))
          assert_response(202)
          expect(Cmdb::Application.where(name: apps.map(&:name))).to(be_empty)
        end
        it('bulk destroy with no softwares associated with config_id') do
          stub_private_api
          config_id = SecureRandom.uuid
          delete(:bulk_destroy_by_config_id, controller_params(config_id: config_id))
          assert_response(202)
        end
      end

      after do
        Cmdb::Application.unscoped.where(account_id: @account.id).each do |app|
          app.destroy
        end
        Cmdb::ApplicationCategory.all.each { |app_cat| app_cat.destroy }
        Itil::Vendor.where(vendor_type: 1).all.each do |publisher|
          publisher.destroy
        end
        Cmdb::ApplicationSource.destroy_all
      end
    end
  end
end
