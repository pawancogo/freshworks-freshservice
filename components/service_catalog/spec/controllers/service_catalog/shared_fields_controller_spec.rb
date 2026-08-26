# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe ServiceCatalog::SharedFieldsController, type: :controller, v2_controller: true do
  include SharedFieldsHelper
  include WorkspacesHelper
  include Catalog::ItemHelper

  routes { ServiceCatalog::Engine.routes }

  before do
    setup
    stub_private_api
    @ws = @account.workspaces.first
  end

  describe 'SharedFields Private API' do
    context 'Create' do
      it 'should create a number shared field' do
        create_field_basic_test(:custom_big_number)
      end

      it 'should create a decimal shared field' do
        create_field_basic_test(:custom_decimal)
      end

      it 'should create a text shared field' do
        create_field_basic_test(:custom_text)
      end

      it 'should create a paragraph shared field' do
        create_field_basic_test(:custom_paragraph)
      end

      it 'should create a checkbox shared field' do
        create_field_basic_test(:custom_checkbox)
      end

      it 'should create a url shared field' do
        create_field_basic_test(:custom_url)
      end

      it 'should create a date only shared field' do
        ws = @account.workspaces.first
        post :create, format: :json, params: construct_create_field_params(field_type: :custom_date_time, workspace_id: ws.display_id, position: 1, date_only: true)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        form = ws.service_catalog_reference_form
        field = form.find_field_by(:id, parsed_response['shared_field']['id'])
        expect(parsed_response['shared_field']['field_type']).to eq('custom_date_time')
        expect(parsed_response['shared_field']['field_options']['date_only'].to_bool).to eq(true)
        expect(parsed_response).to match_json_expression(build_show_api_response(field, form.service_form_id))
      end

      it 'should create a date time shared field' do
        ws = @account.workspaces.first
        post :create, format: :json, params: construct_create_field_params(field_type: :custom_date_time, workspace_id: ws.display_id, position: 1)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        form = ws.service_catalog_reference_form
        field = form.find_field_by(:id, parsed_response['shared_field']['id'])
        expect(parsed_response['shared_field']['field_type']).to eq('custom_date_time')
        expect(parsed_response['shared_field']['field_options']['date_only'].to_bool).to eq(false)
        expect(parsed_response).to match_json_expression(build_show_api_response(field, form.service_form_id))
      end

      it 'should create a content shared field' do
        ws = @account.workspaces.first
        label = '&lt;b&gt;Sample&lt;/b&gt; &lt;i&gt;Description&lt;/i&gt; &lt;u&gt;HTML&lt;/u&gt;'
        content_name = Faker::Lorem.sentence(word_count: 2)
        post :create, format: :json, params: construct_create_field_params(field_type: :custom_static_rich_text, workspace_id: ws.display_id, position: 1, label: label, content_name: content_name)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        form = ws.service_catalog_reference_form
        field = form.find_field_by(:id, parsed_response['shared_field']['id'])
        expect(parsed_response['shared_field']['field_type']).to eq('custom_static_rich_text')
        expect(parsed_response['shared_field']['field_options']['content_name']).to eq(content_name)
        expect(parsed_response['shared_field']['label']).to eq(CGI.unescapeHTML(label))
        expect(parsed_response).to match_json_expression(build_show_api_response(field, form.service_form_id))
      end

      it 'should create a single dropdown shared field' do
        create_field_basic_test(:custom_dropdown)
      end

      it 'should create a multi dropdown shared field' do
        wsp = @account.workspaces.first
        post :create, format: :json, params: construct_create_field_params(field_type: :custom_multi_select_dropdown, workspace_id: wsp.display_id, position: 1)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" } # expect_create_response(:custom_multi_select_dropdown, wsp) # This is returning duplicates choices, needs to be checked on formserv gem.
      end

      it 'should create a single lookup shared field' do
        create_field_basic_test(:custom_lookup_bigint)
      end

      it 'should create a multi lookup shared field' do
        create_field_basic_test(:custom_multi_lookup)
      end

      it 'should create a nested shared field' do
        ws = @account.workspaces.first
        post :create, format: :json, params: construct_create_field_params(field_type: :custom_nested_field, workspace_id: ws.display_id, position: 1)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['shared_field']['field_type']).to eq('nested_field')
      end

      it 'should create a nested shared field with 2 levels' do
        ws = @account.workspaces.first
        post :create, format: :json, params: construct_create_field_params(field_type: :custom_nested_field, workspace_id: ws.display_id, position: 1, two_levels: true)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['shared_field']['field_type']).to eq('nested_field')
      end

      it 'should create a single lookup field without any conditions' do
        wsp = @account.workspaces.first
        payload = construct_create_field_params(field_type: :custom_lookup_bigint, workspace_id: wsp.display_id, position: 1)
        payload[:field_options].delete(:conditions)
        post :create, format: :json, params: payload
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        expect_create_response(:custom_lookup_bigint, wsp)
      end

      it 'should create a shared field with label stripped' do
        ws = @account.workspaces.first
        create_params = construct_create_field_params(field_type: :custom_big_number, workspace_id: ws.display_id, position: 1)
        time_stamp = Time.zone.now
        create_params[:label] = "   #{time_stamp}   "
        post :create, format: :json, params: create_params
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['shared_field']['label']).to eq("#{time_stamp}")
      end

      it 'should create a shared field with label stripped for content field' do
        ws = @account.workspaces.first
        unique_token = SecureRandom.hex(8)
        create_params = construct_create_field_params(field_type: :custom_static_rich_text, label: Faker::Lorem.characters(number: 1000), workspace_id: ws.display_id, position: 1)
        time_stamp = Time.zone.now
        expected_content_name = "#{unique_token} #{time_stamp}"
        create_params[:field_options][:content_name] = "   #{expected_content_name}   "
        post :create, format: :json, params: create_params
        assert_response(201)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['shared_field']['field_options']['content_name']).to eq(expected_content_name)
      end

      it 'should create multiple shared fields with non-english characters' do
        ws = @account.workspaces.first
        create_params = construct_create_field_params(field_type: :custom_big_number, workspace_id: ws.display_id, position: 1)
        create_params[:label] = '拠点'
        post :create, format: :json, params: create_params
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        create_params = construct_create_field_params(field_type: :custom_big_number, workspace_id: ws.display_id, position: 1)
        create_params[:label] = '検証'
        post :create, format: :json, params: create_params
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should create a shared field with choices stripped' do
        ws = @account.workspaces.first
        create_params = construct_create_field_params(field_type: :custom_dropdown, workspace_id: ws.display_id, position: 1)
        choice_one, choice_two = '   test       ', 'abcd  '
        create_params[:choices][0][:value] = choice_one
        create_params[:choices][1][:value] = choice_two
        post :create, format: :json, params: create_params
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['shared_field']['choices'][0]['value']).to eq('test')
        expect(parsed_response['shared_field']['choices'][1]['value']).to eq('abcd')
      end

      it 'should throw 403 when service catalog feature is not enabled' do
        ws = @account.workspaces.first
        @account.features.service_catalog.destroy
        post :create, format: :json, params: construct_create_field_params(field_type: :custom_big_number, workspace_id: ws.display_id, position: 1)
        expect(response).to have_http_status(403)
      ensure
        @account.features.service_catalog.create
      end

      it 'should throw bad request when global workspace is used for field create' do
        post :create, format: :json, params: construct_create_field_params(field_type: :custom_big_number, workspace_id: 1, position: 1)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response['errors'].first['message']).to eq(ErrorConstants::ERROR_MESSAGES[:invalid_workspace].to_s)
      end

      it 'should throw 404 when form is not present for workspace' do
        ws = @account.workspaces.first
        allow_any_instance_of(Workspace).to receive(:service_catalog_reference_form).and_return(nil)
        post :create, format: :json, params: construct_create_field_params(field_type: :custom_big_number, workspace_id: ws.display_id, position: 1)
        expect(response).to have_http_status(404)
      end

      it 'should throw bad request when field limit is reached' do
        ws = @account.workspaces.first
        fake_field = double('Field', deleted: false)
        allow_any_instance_of(ServiceCatalog::ReferenceForm).to receive(:fields).and_return(Array.new(100, fake_field))
        post :create, format: :json, params: construct_create_field_params(field_type: :custom_big_number, workspace_id: ws.display_id, position: 1)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['errors'].first['message']).to eq(ErrorConstants::ERROR_MESSAGES[:max_field_limit].to_s)
      end

      it 'should throw bad request when field with existing label is created' do
        ws = @account.workspaces.first
        label = "dup-label-#{SecureRandom.hex(8)}"
        post :create, format: :json, params: construct_create_field_params(field_type: :custom_big_number, workspace_id: ws.display_id, position: 1, label: label)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        post :create, format: :json, params: construct_create_field_params(field_type: :custom_big_number, workspace_id: ws.display_id, position: 1, label: label)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['errors'].first['message']).to eq(ErrorConstants::ERROR_MESSAGES[:duplicate_field_label].to_s)
      end

      it 'should throw bad request when field with existing name is created' do
        ws = @account.workspaces.first
        label = "dup-name-#{SecureRandom.hex(8)}"
        post :create, format: :json, params: construct_create_field_params(field_type: :custom_big_number, workspace_id: ws.display_id, position: 1, label: label)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        shared_field_id = JSON.parse(response.body)['shared_field']['id']
        stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@ws.service_catalog_reference_form.service_form_id}/fields/#{shared_field_id}/associations/count").to_return(status: 200, body: { count: 0 }.to_json) if EnvHelper.mock_formserv?
        stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@ws.service_catalog_reference_form.service_form_id}/fields/#{shared_field_id}/associations?page_size=100").to_return(status: 200, body: { data: [] }.to_json) if EnvHelper.mock_formserv?
        Sidekiq::Testing.inline! { put :update, format: :json, params: { id: shared_field_id, workspace_id: ws.display_id, label: "renamed-#{SecureRandom.hex(8)}" } }
        expect(response).to have_http_status(202)
        post :create, format: :json, params: construct_create_field_params(field_type: :custom_big_number, workspace_id: ws.display_id, position: 1, label: label)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['errors'].first['message']).to eq(ErrorConstants::ERROR_MESSAGES[:duplicate_field_name].to_s)
      end

      it 'should throw bad request when field with invalid label is created' do
        ws = @account.workspaces.first
        post :create, format: :json, params: construct_create_field_params(field_type: :custom_big_number, workspace_id: ws.display_id, position: 1, label: [1, 2])
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      context 'Create RTE and Attachment shared fields' do
        before do
          Account.current.features.rte_fields.create
          Account.current.features.formula_attachment_fields.create
          allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
          allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
          allow(ReferenceForm::ServiceObjects::ValidateField).to receive(:field_limit_reached?).and_return(false)
        end

        it 'should create a rte shared field' do
          create_field_basic_test(:custom_rich_text)
        end

        it 'should create an attachment shared field' do
          create_field_basic_test(:custom_attachment)
        end

        it 'should create a rich text shared field with pre-population value' do
          ws = @account.workspaces.first
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_rich_text, workspace_id: ws.display_id, position: 1, field_options: { prepopulation_value: '{{requester.email}}'})
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          parsed_response = JSON.parse(response.body)

          expect(parsed_response['shared_field']['field_type']).to eq('custom_rich_text')
          expect(parsed_response['shared_field']['field_options']['prepopulation_value']).to eq('{{requester.email}}')
        end

        it 'should create an attachment shared field with max_attachment_limit' do
          ws = @account.workspaces.first
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_attachment, workspace_id: ws.display_id, position: 1, field_options: { max_attachment_limit: 5, allowed_file_types: [' PDF ', 'doc', '.xls'] })
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          parsed_response = JSON.parse(response.body)

          expect(parsed_response['shared_field']['field_type']).to eq('custom_attachment')
          limit = parsed_response.dig('shared_field', 'field_options', 'max_attachment_limit')
          expect(limit.to_i).to eq(5)
          expect(parsed_response['shared_field']['field_options']['allowed_file_types']).to eq(%w[.pdf .doc .xls].to_json)
        end

        it 'should throw bad request max_attachment_limit is an invalid value' do
          ws = @account.workspaces.first
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_attachment, workspace_id: ws.display_id, position: 1, field_options: { max_attachment_limit: 20 })
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          parsed_response = JSON.parse(response.body)
          expect(parsed_response['errors'].first['message']).to eq('We are unable to save your change(s) as maximum attachment file limit is invalid.')
        end

        it 'should throw bad request when attachment field has invalid allowed file types' do
          ws = @account.workspaces.first
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_attachment, workspace_id: ws.display_id, position: 1, field_options: { allowed_file_types: 'invalid data type' })
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          parsed_response = JSON.parse(response.body)
          expect(parsed_response['errors'].first['message']).to eq('The value provided is of type String.It should be of type Array')
        end
      end
    end

    context 'Update' do
      it 'should update a number shared field' do
        create_params = construct_create_field_params(position: 1)
        update_params = construct_update_field_params(placeholder: 'edited_placeholder', position: 1, label: create_params[:label])
        update_field_basic_test(create_params, update_params)
      end

      it 'should update a decimal shared field' do
        create_params = construct_create_field_params(field_type: :custom_decimal, position: 1)
        update_params = construct_update_field_params(field_type: :custom_decimal, placeholder: 'edited_placeholder', label: create_params[:label])
        update_field_basic_test(create_params, update_params)
      end

      it 'should update a text shared field' do
        create_params = construct_create_field_params(field_type: :custom_text, position: 1)
        update_params = construct_update_field_params(field_type: :custom_text, placeholder: 'edited_placeholder', label: create_params[:label])
        update_field_basic_test(create_params, update_params)
      end

      it 'should update a paragraph shared field' do
        create_params = construct_create_field_params(field_type: :custom_paragraph, position: 1)
        update_params = construct_update_field_params(field_type: :custom_paragraph, placeholder: 'edited_placeholder', label: create_params[:label])
        update_field_basic_test(create_params, update_params)
      end

      it 'should update a checkbox shared field' do
        create_params = construct_create_field_params(field_type: :custom_checkbox, position: 1)
        update_params = construct_update_field_params(field_type: :custom_checkbox, label: create_params[:label])
        update_field_basic_test(create_params, update_params)
      end

      it 'should update a url shared field' do
        create_params = construct_create_field_params(field_type: :custom_url, position: 1)
        update_params = construct_update_field_params(field_type: :custom_url, placeholder: 'edited_placeholder', label: create_params[:label])
        update_field_basic_test(create_params, update_params)
      end

      it 'should update a single dropdown shared field' do
        create_params = construct_create_field_params(field_type: :custom_dropdown, position: 1)
        update_params = construct_update_field_params(field_type: :custom_dropdown, label: create_params[:label])
        update_field_basic_test(create_params, update_params)
      end

      it 'should update a multi dropdown shared field' do
        create_params = construct_create_field_params(field_type: :custom_multi_select_dropdown, position: 1)
        update_params = construct_update_field_params(field_type: :custom_multi_select_dropdown, label: create_params[:label])
        update_field_basic_test(create_params, update_params, false)
      end

      it 'should update a single lookup shared field' do
        create_params = construct_create_field_params(field_type: :custom_lookup_bigint, position: 1)
        update_params = construct_update_field_params(field_type: :custom_lookup_bigint, placeholder: 'edited_placeholder', label: create_params[:label])
        update_field_basic_test(create_params, update_params)
      end

      it 'should update a multi lookup shared field' do
        create_params = construct_create_field_params(field_type: :custom_multi_lookup, position: 1)
        update_params = construct_update_field_params(field_type: :custom_multi_lookup, placeholder: 'edited_placeholder', position: 1, label: create_params[:label])
        update_field_basic_test(create_params, update_params)
      end

      it 'should update the label of shared field in the background post validation' do
        create_params = construct_create_field_params(position: 1)
        update_params = construct_update_field_params(placeholder: 'edited_placeholder', position: 1)
        post :create, format: :json, params: create_params
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        field_id = parsed_response['shared_field']['id']
        update_params[:id] = field_id
        put :update, format: :json, params: update_params
        expect(response).to have_http_status(202)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['shared_field']['field_options']['update_in_progress']).to be_truthy
        expect(parsed_response['shared_field']['label']).to eq(create_params[:label])
      end

      it 'should update the label of shared field in the background post validation (sidekiq inline)' do
        create_params = construct_create_field_params(position: 1)
        update_params = construct_update_field_params(placeholder: 'edited_placeholder', position: 1)
        post :create, format: :json, params: create_params
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        field_id = parsed_response['shared_field']['id']
        update_params[:id] = field_id
        stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@ws.service_catalog_reference_form.service_form_id}/fields/#{field_id}/associations/count").to_return(status: 200, body: { count: 0 }.to_json) if EnvHelper.mock_formserv?
        stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@ws.service_catalog_reference_form.service_form_id}/fields/#{field_id}/associations?page_size=100").to_return(status: 200, body: { data: [] }.to_json) if EnvHelper.mock_formserv?
        Sidekiq::Testing.inline! { put :update, format: :json, params: update_params }
        expect(response).to have_http_status(202)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['shared_field']['label']).to eq(update_params[:label])
      end

      it 'should update the stripped label of shared field in the background post validation (sidekiq inline)' do
        create_params = construct_create_field_params(position: 1)
        timestamp = Time.zone.now
        update_params = construct_update_field_params(placeholder: 'edited_placeholder', position: 1, label: "    #{timestamp}       ")
        post :create, format: :json, params: create_params
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        field_id = parsed_response['shared_field']['id']
        update_params[:id] = field_id
        stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@ws.service_catalog_reference_form.service_form_id}/fields/#{field_id}/associations/count").to_return(status: 200, body: { count: 0 }.to_json) if EnvHelper.mock_formserv?
        stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@ws.service_catalog_reference_form.service_form_id}/fields/#{field_id}/associations?page_size=100").to_return(status: 200, body: { data: [] }.to_json) if EnvHelper.mock_formserv?
        Sidekiq::Testing.inline! { put :update, format: :json, params: update_params }
        expect(response).to have_http_status(202)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['shared_field']['label']).to eq("#{timestamp}")
      end

      it 'should not update the label of shared field in the background when linked item already has another field with same label' do
        create_params = construct_create_field_params(position: 1)
        update_params = construct_update_field_params(placeholder: 'edited_placeholder', position: 1)
        post :create, format: :json, params: create_params
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        field_id = parsed_response['shared_field']['id']
        update_params[:id] = field_id
        catalog_item = create_service_item_with_custom_fields(create_service_category.id, { label_value: ['test_1', update_params[:label], 'test_2'] })
        allow_any_instance_of(Catalog::ItemFormField).to receive(:reference).and_return({ 'field_id' => field_id, 'form_id' => @account.workspaces.first.service_catalog_reference_form.service_form_id, 'field_options' => parsed_response['shared_field']['field_options'] })
        Sidekiq::Testing.inline! { post :link, format: :json, params: { workspace_id: @account.workspaces.first.display_id, id: field_id, form_ids: [catalog_item.id] } }
        stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@ws.service_catalog_reference_form.service_form_id}/fields/#{field_id}/associations/count").to_return(status: 200, body: { count: 1 }.to_json) if EnvHelper.mock_formserv?
        associations_mock = [{
          derived_form_id: catalog_item.service_form_id,
          derived_form_name: catalog_item.name,
          derived_field_id: catalog_item.fields.last.id,
          derived_field_column: catalog_item.fields.last.column_name
        }]
        stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@ws.service_catalog_reference_form.service_form_id}/fields/#{field_id}/associations?page_size=100").to_return(status: 200, body: { data: associations_mock }.to_json) if EnvHelper.mock_formserv?
        allow_any_instance_of(DerivedFieldSyncWorker).to receive(:sync_derived_fields).and_return(true)
        Sidekiq::Testing.inline! { put :update, format: :json, params: update_params }
        expect(response).to have_http_status(202)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['shared_field']['label']).to eq(create_params[:label])
      end

      it 'should not update the label of shared field in the background when there is another shared field with same label (Background)' do
        create_params = construct_create_field_params(position: 1)
        update_params = construct_update_field_params(placeholder: 'edited_placeholder', position: 1)
        post :create, format: :json, params: create_params
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        field_id = parsed_response['shared_field']['id']
        update_params[:id] = field_id
        allow(ReferenceForm::ServiceObjects::ValidateField).to receive(:label_uniqueness?).and_return(false)
        allow_any_instance_of(DerivedFieldSyncWorker).to receive(:sync_derived_fields).and_return(true)
        Sidekiq::Testing.inline! { put :update, format: :json, params: update_params }
        expect(response).to have_http_status(202)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['shared_field']['label']).to eq(create_params[:label])
      end

      it 'should not update the field when there is update in progress' do
        create_params = construct_create_field_params(position: 1)
        update_params = construct_update_field_params(placeholder: 'edited_placeholder', position: 1)
        post :create, format: :json, params: create_params
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        field_id = parsed_response['shared_field']['id']
        update_params[:id] = field_id
        put :update, format: :json, params: update_params
        expect(response).to have_http_status(202)
        update_params[:placeholder] = 'edited_placeholder_2'
        put :update, format: :json, params: update_params
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should update a content shared field content' do
        create_params = construct_create_field_params(field_type: :custom_static_rich_text, label: Faker::Lorem.characters(number: 1000), position: 1)
        update_params = construct_update_field_params(field_type: :custom_static_rich_text, label: Faker::Lorem.characters(number: 1000), position: 1)
        update_params[:field_options][:content_name] = create_params[:field_options][:content_name]
        post :create, format: :json, params: create_params
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        field_id = parsed_response['shared_field']['id']
        update_params[:id] = field_id
        put :update, format: :json, params: update_params
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should update a content shared field label' do
        create_params = construct_create_field_params(field_type: :custom_static_rich_text, label: Faker::Lorem.characters(number: 1000), position: 1)
        update_params = construct_update_field_params(field_type: :custom_static_rich_text, position: 1)
        update_params[:field_options][:content_name] = Faker::Lorem.sentence(word_count: 2)
        update_params.delete(:label)
        post :create, format: :json, params: create_params
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        field_id = parsed_response['shared_field']['id']
        update_params[:id] = field_id
        put :update, format: :json, params: update_params
        expect(response).to have_http_status(202)
      end

      it 'should throw bad request when field is updated and formserv throws error' do
        ws = @account.workspaces.first
        label = "formserv-err-#{SecureRandom.hex(8)}"
        post :create, format: :json, params: construct_create_field_params(field_type: :custom_big_number, workspace_id: ws.display_id, position: 1, label: label)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        error_messages = {'id' => ['invalid update']}
        errors = instance_double(ActiveModel::Errors, messages: error_messages, any?: true, none?: false)
        field_double = double('Field', errors: errors)
        allow_any_instance_of(ServiceCatalog::ReferenceForm).to receive(:update_field).and_return(field_double)
        update_params = construct_update_field_params(field_type: :custom_big_number, workspace_id: ws.display_id, position: 1)
        update_params[:id] = parsed_response['shared_field']['id']
        put :update, format: :json, params: update_params
        parsed_response = JSON.parse(response.body)
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response['errors'].first['message']).to eq('A field with same name already exists.')
      end

      it 'should update choices or fields of a nested shared field' do
        post :create, format: :json, params: construct_create_field_params(field_type: :custom_nested_field, workspace_id: @ws.display_id, position: 1)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['shared_field']['field_type']).to eq('nested_field')
        update_params = construct_update_field_params(field_type: :custom_nested_field, workspace_id: @ws.display_id, position: 1)
        update_params[:id], update_params[:label] = [parsed_response['shared_field']['id'], parsed_response['shared_field']['label']]
        update_params[:fields][0][:id], update_params[:fields][0][:label] = [parsed_response['shared_field']['fields'][0]['id'], parsed_response['shared_field']['fields'][0]['label']]
        update_params[:fields][0][:fields][0][:id], update_params[:fields][0][:fields][0][:label] = [parsed_response['shared_field']['fields'][0]['fields'][0]['id'], parsed_response['shared_field']['fields'][0]['fields'][0]['label']]
        put :update, format: :json, params: update_params
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should update choices or fields of a 2 level nested shared field' do
        post :create, format: :json, params: construct_create_field_params(field_type: :custom_nested_field, workspace_id: @ws.display_id, position: 1, two_levels: true)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['shared_field']['field_type']).to eq('nested_field')
        update_params = construct_update_field_params(field_type: :custom_nested_field, workspace_id: @ws.display_id, position: 1, two_levels: true)
        update_params[:id], update_params[:label] = [parsed_response['shared_field']['id'], parsed_response['shared_field']['label']]
        update_params[:fields][0][:id], update_params[:fields][0][:label] = [parsed_response['shared_field']['fields'][0]['id'], parsed_response['shared_field']['fields'][0]['label']]
        put :update, format: :json, params: update_params
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should update a nested shared field when choices and fields are not present' do
        post :create, format: :json, params: construct_create_field_params(field_type: :custom_nested_field, workspace_id: @ws.display_id, position: 1)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['shared_field']['field_type']).to eq('nested_field')
        update_params = construct_update_field_params(field_type: :custom_nested_field, workspace_id: @ws.display_id, position: 1)
        update_params[:id], update_params[:label] = [parsed_response['shared_field']['id'], parsed_response['shared_field']['label']]
        update_params.delete(:fields)
        put :update, format: :json, params: update_params
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should throw 404 when form is not present for workspace' do
        allow_any_instance_of(Workspace).to receive(:service_catalog_reference_form).and_return(nil)
        update_params = construct_update_field_params(field_type: :custom_big_number, workspace_id: @ws.display_id, position: 1)
        update_params[:id] = 'rand_id_for_test'
        put :update, format: :json, params: update_params
        expect(response).to have_http_status(404)
      end

      it 'should throw 404 when field is not found' do
        update_params = construct_update_field_params(field_type: :custom_big_number, workspace_id: @ws.display_id, position: 1)
        update_params[:id] = 'rand_id_for_test'
        put :update, format: :json, params: update_params
        expect(response).to have_http_status(404)
      end

      context 'Update RTE and Attachment shared fields' do
        before do
          Account.current.features.rte_fields.create
          Account.current.features.formula_attachment_fields.create
          allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
          allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
          allow(ReferenceForm::ServiceObjects::ValidateField).to receive(:field_limit_reached?).and_return(false)
        end

        it 'should update prepopulation value of a rich text editor shared field' do
          create_params = construct_create_field_params(field_type: :custom_rich_text, position: 1)
          update_params = construct_update_field_params(field_type: :custom_rich_text, field_options: { prepopulation_value: '{{requester.location_name}}' }, position: 1, label: create_params[:label])
          update_field_basic_test(create_params, update_params)
        end

        it 'should update max attachment limit of an attachment shared field' do
          create_params = construct_create_field_params(field_type: :custom_attachment, position: 1)
          update_params = construct_update_field_params(field_type: :custom_attachment, position: 1, label: create_params[:label], field_options: { max_attachment_limit: 5 })
          update_field_basic_test(create_params, update_params)
        end

        it 'should update label of a rich text shared field' do
          create_params = construct_create_field_params(field_type: :custom_rich_text, position: 1)
          update_params = construct_update_field_params(field_type: :custom_rich_text, label: 'Test Updated Label')
          post :create, format: :json, params: create_params
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          parsed_response = JSON.parse(response.body)
          field_id = parsed_response['shared_field']['id']
          update_params[:id] = field_id
          stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@ws.service_catalog_reference_form.service_form_id}/fields/#{field_id}/associations/count").to_return(status: 200, body: { count: 0 }.to_json) if EnvHelper.mock_formserv?
          stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@ws.service_catalog_reference_form.service_form_id}/fields/#{field_id}/associations?page_size=100").to_return(status: 200, body: { data: [] }.to_json) if EnvHelper.mock_formserv?
          Sidekiq::Testing.inline! { put :update, format: :json, params: update_params }
          expect(response).to have_http_status(202)
          parsed_response = JSON.parse(response.body)
          expect(parsed_response['shared_field']['label']).to eq('Test Updated Label')
        end
      end
    end

    context 'Show' do
      it 'should show a number shared field' do
        ws = @account.workspaces.first
        label = "show-field-#{SecureRandom.hex(8)}"
        post :create, format: :json, params: construct_create_field_params(field_type: :custom_big_number, workspace_id: ws.display_id, position: 1, label: label)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        get :show, format: :json, params: { workspace_id: @ws.display_id, id: parsed_response['shared_field']['id'] }
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect_create_response(parsed_response['shared_field']['field_type'], @ws)
      end

      context 'Show RTE and Attachment shared fields' do
        before do
          Account.current.features.rte_fields.create
          Account.current.features.formula_attachment_fields.create
          allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
          allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
          allow(ReferenceForm::ServiceObjects::ValidateField).to receive(:field_limit_reached?).and_return(false)
        end

        it 'should show a rich text shared field' do
          ws = @account.workspaces.first
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_rich_text, workspace_id: ws.display_id, position: 1)
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          parsed_response = JSON.parse(response.body)
          get :show, format: :json, params: { workspace_id: ws.display_id, id: parsed_response['shared_field']['id'] }
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['shared_field']['field_type']).to eq('custom_rich_text')
        end

        it 'should show an attachment shared field' do
          ws = @account.workspaces.first
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_attachment, workspace_id: ws.display_id, position: 1)
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          parsed_response = JSON.parse(response.body)
          get :show, format: :json, params: { workspace_id: ws.display_id, id: parsed_response['shared_field']['id'] }
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['shared_field']['field_type']).to eq('custom_attachment')
        end
      end
    end

    context 'Validations' do
      context 'Label' do
        it 'label nil' do
          params = construct_create_field_params(field_type: :custom_number)
          params[:label] = nil
          post :create, format: :json, params: params
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'label too small' do
          params = construct_create_field_params(field_type: :custom_number)
          params[:label] = ''
          post :create, format: :json, params: params
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'label too long' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, label: Faker::Lorem.sentence(word_count: 45))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'label number' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, label: 123)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'label for content field more than 255 less than 2000' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_static_rich_text, label: Faker::Lorem.characters(number: 1990))
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'label for content field more than 2000' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_static_rich_text, label: Faker::Lorem.characters(number: 2002))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'Placeholder' do
        it 'placeholder number' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, placeholder: 123)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'Position' do
        it 'position string' do
          params = construct_create_field_params(field_type: :custom_number)
          params[:position] = '123'
          post :create, format: :json, params: params
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'position zero' do
          params = construct_create_field_params(field_type: :custom_number)
          params[:position] = 0
          post :create, format: :json, params: params
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'Fields' do
        it 'fields array having nil' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, fields: [nil, {}])
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'Choices' do
        it 'choices array having nil' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, choices: [nil, {}])
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'Field Type' do
        it 'field type as nil' do
          params = construct_create_field_params(field_type: :custom_number)
          params[:field_type] = nil
          post :create, format: :json, params: params
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'field type random not in CUSTOM_FIELD_TYPES' do
          post :create, format: :json, params: construct_create_field_params(field_type: 'hashtag')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'field type should not be there on update' do
          params = construct_create_field_params(field_type: 'hashtag')
          params[:id] = @ws.service_catalog_reference_form.fields.first.id
          params[:field_type] = :custom_big_number
          put :update, format: :json, params: params
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'Visible in portal' do
        it 'as nil' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, visible_in_portal: nil)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'visible_in_portal' do
        it 'as nil' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, visible_in_portal: nil)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'as string' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, visible_in_portal: '123')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'as number' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, visible_in_portal: 123)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'displayed_to_requester' do
        it 'as string' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, displayed_to_requester: '123')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'as number' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, displayed_to_requester: 123)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'requester_can_edit' do
        it 'as string' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, requester_can_edit: '123')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'as number' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, requester_can_edit: 123)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'visible_in_agent_portal' do
        it 'as string' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, visible_in_agent_portal: '123')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'as number' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, visible_in_agent_portal: 123)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'visible_in_public' do
        it 'as string' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, visible_in_public: '123')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'as number' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, visible_in_public: 123)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'required_for_create' do
        it 'as string' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, required_for_create: '123')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'as number' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, required_for_create: 123)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'required_for_closure' do
        it 'as string' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, required_for_closure: '123')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'as number' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, required_for_closure: 123)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'dependent' do
        it 'as string' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, dependent: '123')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'as number' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, dependent: 123)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'date_only' do
        it 'as string' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, date_only: '123')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'as number' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, date_only: 123)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'pre_population_value' do
        # Labels must be unique per shared field on the reference form; Faker defaults collide across examples.
        let(:unique_pre_pop_field_label) { "prepop-sf-#{SecureRandom.hex(8)}" }

        context 'create fields with prepopulation value' do
          it 'should create a text field without prepopulation_value in field_options' do
            params = construct_create_field_params(field_type: :custom_text, label: unique_pre_pop_field_label)
            post :create, format: :json, params: params
            expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          end
          it 'should create a text field with prepopulation_value in field_options' do
            params = construct_create_field_params(field_type: :custom_text, label: unique_pre_pop_field_label)
            params[:field_options][:prepopulation_value] = '{{requester.first_name}}'
            post :create, format: :json, params: params
            expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          end
          it 'should not create a non text field with prepopulation_value in field_options' do
            params = construct_create_field_params(field_type: :custom_big_number, label: unique_pre_pop_field_label)
            params[:field_options][:prepopulation_value] = '{{requester.first_name}}'
            post :create, format: :json, params: params
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            JSON.parse(response.body)['errors'].first['message'].include?('prepopulated')
          end
          it 'should create a non text field without prepopulation_value in field_options' do
            params = construct_create_field_params(field_type: :custom_big_number, label: unique_pre_pop_field_label)
            post :create, format: :json, params: params
            expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          end
          it 'should not create a text field with invalid prepopulation_value in field_options' do
            params = construct_create_field_params(field_type: :custom_text, label: unique_pre_pop_field_label)
            params[:field_options][:prepopulation_value] = 'requester.first_name'
            post :create, format: :json, params: params
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            JSON.parse(response.body)['errors'].first['message'].include?('Invalid pre population')
          end
          it 'should not create a text field with multiple prepopulation_value in field_options' do
            params = construct_create_field_params(field_type: :custom_text, label: unique_pre_pop_field_label)
            params[:field_options][:prepopulation_value] = '{{requester.first_name}}{{requester.last_name}}'
            post :create, format: :json, params: params
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            JSON.parse(response.body)['errors'].first['message'].include?('Multiple pre population')
          end
        end
        context 'update fields with prepopulation value' do
          it 'should update a text field without prepopulation_value in field_options' do
            post :create, format: :json, params: construct_create_field_params(field_type: :custom_text, label: unique_pre_pop_field_label)
            expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
            parsed_response = JSON.parse(response.body)
            update_params = construct_update_field_params(field_type: :custom_text, workspace_id: @ws.display_id, position: 1)
            update_params[:id], update_params[:label] = [parsed_response['shared_field']['id'], parsed_response['shared_field']['label']]
            put :update, format: :json, params: update_params
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          end
          it 'should update a text field with prepopulation_value in field_options' do
            post :create, format: :json, params: construct_create_field_params(field_type: :custom_text, label: unique_pre_pop_field_label)
            expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
            parsed_response = JSON.parse(response.body)
            update_params = construct_update_field_params(field_type: :custom_text, workspace_id: @ws.display_id, position: 1)
            update_params[:id], update_params[:label] = [parsed_response['shared_field']['id'], parsed_response['shared_field']['label']]
            update_params[:field_options][:prepopulation_value] = '{{requester.first_name}}'
            put :update, format: :json, params: update_params
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          end
          it 'should not create a non text field with prepopulation_value in field_options' do
            post :create, format: :json, params: construct_create_field_params(field_type: :custom_big_number, label: unique_pre_pop_field_label)
            expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
            parsed_response = JSON.parse(response.body)
            update_params = construct_update_field_params(field_type: :custom_big_number, workspace_id: @ws.display_id, position: 1)
            update_params[:id], update_params[:label] = [parsed_response['shared_field']['id'], parsed_response['shared_field']['label']]
            update_params[:field_options][:prepopulation_value] = '{{requester.first_name}}'
            put :update, format: :json, params: update_params
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            JSON.parse(response.body)['errors'].first['message'].include?('prepopulated')
          end
          it 'should create a non text field without prepopulation_value in field_options' do
            post :create, format: :json, params: construct_create_field_params(field_type: :custom_big_number, label: unique_pre_pop_field_label)
            expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
            parsed_response = JSON.parse(response.body)
            update_params = construct_update_field_params(field_type: :custom_big_number, workspace_id: @ws.display_id, position: 1)
            update_params[:id], update_params[:label] = [parsed_response['shared_field']['id'], parsed_response['shared_field']['label']]
            put :update, format: :json, params: update_params
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          end
        end
      end

      context 'max_attachment_limit' do
        before do
          Account.current.features.rte_fields.create
          Account.current.features.formula_attachment_fields.create
          allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
          allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
          allow(ReferenceForm::ServiceObjects::ValidateField).to receive(:field_limit_reached?).and_return(false)
        end

        it 'should not allow more than the max_attachment_limit value' do
          params = construct_create_field_params(field_type: :custom_attachment)
          params[:field_options][:max_attachment_limit] = 11
          post :create, format: :json, params: params
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'should not allow zero value for max_attachment_limit' do
          params = construct_create_field_params(field_type: :custom_attachment)
          params[:field_options][:max_attachment_limit] = 0
          post :create, format: :json, params: params
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'should allow positive value between the min and max limit' do
          params = construct_create_field_params(field_type: :custom_attachment)
          params[:field_options][:max_attachment_limit] = 10
          post :create, format: :json, params: params
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        end
      end
    end

    context 'Sanitize' do
      it 'sanitize_field_specific use case' do
        object = ReferenceForm::ServiceObjects::SanitizeField.new({}, nil)
        object.send(:sanitize_field_specific, {})
        expect(object).not_to receive(:sanitize_content_field)
        expect(object).not_to receive(:sanitize_lookup_field)
      end
    end

    context 'Link' do
      before do
        allow_any_instance_of(Catalog::ItemFormField).to receive(:derived).and_return(true)
      end

      it 'should link field with all service items' do
        shared_field = @ws.service_catalog_reference_form.create_field(type: 1010, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
        allow_any_instance_of(Catalog::ItemFormField).to receive(:reference).and_return({ 'field_id' => shared_field.id, 'form_id' => @ws.service_catalog_reference_form.service_form_id, 'field_options' => shared_field.field_options })
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.inline! do
          post :link, format: :json, params: { workspace_id: @ws.display_id, id: shared_field.id, all_forms: true }
        end
        expect(response).to have_http_status(202)
        random_item = @ws.catalog_items.sample
        derived_field = random_item.fields.detect { |f| f.derived && f.reference['field_id'].eql?(shared_field.id) }
        expect(derived_field.derived).to eq(true)
        expect(derived_field.reference['form_id']).to eq(@ws.service_catalog_reference_form.service_form_id)
        expect(derived_field.reference['field_id']).to eq(shared_field.id)
        expect(derived_field.reference['field_options']).to eq(shared_field.field_options)
      end

      it 'should link field with selected service items' do
        shared_field = @ws.service_catalog_reference_form.create_field(type: 1010, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
        allow_any_instance_of(Catalog::ItemFormField).to receive(:reference).and_return({ 'field_id' => shared_field.id, 'form_id' => @ws.service_catalog_reference_form.service_form_id, 'field_options' => shared_field.field_options })
        form_ids = @ws.catalog_items.order('RAND()').limit(2).ids
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.inline! do
          post :link, format: :json, params: { workspace_id: @ws.display_id, id: shared_field.id, form_ids: form_ids }
        end
        expect(response).to have_http_status(202)
        items = @ws.catalog_items.where(id: form_ids)
        items.each do |item|
          derived_field = item.fields.detect { |f| f.derived && f.reference['field_id'].eql?(shared_field.id) }
          expect(derived_field.derived).to eq(true)
          expect(derived_field.reference['form_id']).to eq(@ws.service_catalog_reference_form.service_form_id)
          expect(derived_field.reference['field_id']).to eq(shared_field.id)
          expect(derived_field.reference['field_options']).to eq(shared_field.field_options)
        end
      end

      it 'should link custom lookup field with selected service items' do
        field_options = construct_create_field_params(field_type: :custom_decimal)[:field_options]
        field_options[:conditions] = { "agent": [{ "name": 'department_id', "operator": 'is', "value": 1, "display_name": 'HR' }], "requester": [{ "name": 'department_id', "operator": 'is', "value": 1, "display_name": 'HR' }] }.to_json
        field_options[:data_source] = 3
        shared_field = @ws.service_catalog_reference_form.create_field(type: 1010, label: Faker::Name.name, required: false, field_options: field_options)
        allow_any_instance_of(Catalog::ItemFormField).to receive(:reference).and_return({ 'field_id' => shared_field.id, 'form_id' => @ws.service_catalog_reference_form.service_form_id, 'field_options' => shared_field.field_options })
        form_ids = @ws.catalog_items.order('RAND()').limit(1).ids
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.inline! do
          post :link, format: :json, params: { workspace_id: @ws.display_id, id: shared_field.id, form_ids: form_ids }
        end
        expect(response).to have_http_status(202)
        items = @ws.catalog_items.where(id: form_ids)
        items.each do |item|
          derived_field = item.fields.detect { |f| f.derived && f.reference['field_id'].eql?(shared_field.id) }
          expect(derived_field.derived).to eq(true)
          expect(derived_field.reference['form_id']).to eq(@ws.service_catalog_reference_form.service_form_id)
          expect(derived_field.reference['field_id']).to eq(shared_field.id)
          expect(derived_field.reference['field_options']).to eq(shared_field.field_options)
          allow(derived_field).to receive(:reference).and_return({'field_id' => shared_field.id, 'form_id' => @ws.service_catalog_reference_form.service_form_id, 'field_options' => {'conditions' => [{ "name": 'department_id', "operator": 'is', "value": 1, "display_name": 'HR' }].to_json}})
          expect(derived_field.field_options['conditions'].is_a?(String)).to be_truthy
        end
      end

      it 'should link field with all service items using create API' do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.inline! do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_decimal, workspace_id: @ws.display_id, position: 1).merge(link: { all_forms: true })
        end
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        shared_field = @ws.service_catalog_reference_form.find_field_by(:id, JSON.parse(response.body)['shared_field']['id'])
        allow_any_instance_of(Catalog::ItemFormField).to receive(:reference).and_return({ 'field_id' => shared_field.id, 'form_id' => @ws.service_catalog_reference_form.service_form_id, 'field_options' => shared_field.field_options })
        random_item = @ws.catalog_items.sample
        derived_field = random_item.fields.detect { |f| f.derived && f.reference['field_id'].eql?(shared_field.id) }
        expect(derived_field.derived).to eq(true)
        expect(derived_field.reference['form_id']).to eq(@ws.service_catalog_reference_form.service_form_id)
        expect(derived_field.reference['field_id']).to eq(shared_field.id)
        expect(derived_field.reference['field_options']).to eq(shared_field.field_options)
      end

      it 'should link field with selected service items using create API' do
        form_ids = @ws.catalog_items.order('RAND()').limit(2).ids
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.inline! do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_decimal, workspace_id: @ws.display_id, position: 1).merge(link: { form_ids: form_ids })
        end
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        shared_field = @ws.service_catalog_reference_form.find_field_by(:id, JSON.parse(response.body)['shared_field']['id'])
        allow_any_instance_of(Catalog::ItemFormField).to receive(:reference).and_return({ 'field_id' => shared_field.id, 'form_id' => @ws.service_catalog_reference_form.service_form_id, 'field_options' => shared_field.field_options })
        items = @ws.catalog_items.where(id: form_ids)
        items.each do |item|
          derived_field = item.fields.detect { |f| f.derived && f.reference['field_id'].eql?(shared_field.id) }
          expect(derived_field.derived).to eq(true)
          expect(derived_field.reference['form_id']).to eq(@ws.service_catalog_reference_form.service_form_id)
          expect(derived_field.reference['field_id']).to eq(shared_field.id)
          expect(derived_field.reference['field_options']).to eq(shared_field.field_options)
        end
      end

      it 'should link nested shared field with service item' do
        form_ids = @ws.catalog_items.order('RAND()').limit(2).ids
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.inline! do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_nested_field, workspace_id: @ws.display_id, position: 1).merge(link: { form_ids: form_ids })
        end
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        shared_field = @ws.service_catalog_reference_form.find_field_by(:id, JSON.parse(response.body)['shared_field']['id'])
        allow_any_instance_of(Catalog::ItemFormField).to receive(:reference).and_return({ 'field_id' => shared_field.id, 'form_id' => @ws.service_catalog_reference_form.service_form_id, 'field_options' => shared_field.field_options })
        items = @ws.catalog_items.where(id: form_ids)
        items.each do |item|
          derived_field = item.fields.detect { |f| f.derived && f.reference['field_id'].eql?(shared_field.id) }
          expect(derived_field.derived).to eq(true)
          expect(derived_field.reference['form_id']).to eq(@ws.service_catalog_reference_form.service_form_id)
          expect(derived_field.reference['field_id']).to eq(shared_field.id)
          expect(derived_field.reference['field_options']).to eq(shared_field.field_options)
          derived_field.fields.each do |nf|
            expect(nf.column_name).not_to be_nil
          end
        end
      end

      it 'should link custom dropdown shared field with service item' do
        form_ids = @ws.catalog_items.order('RAND()').limit(2).ids
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.inline! do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_dropdown, workspace_id: @ws.display_id, position: 1).merge(link: { form_ids: form_ids })
        end
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        shared_field = @ws.service_catalog_reference_form.find_field_by(:id, JSON.parse(response.body)['shared_field']['id'])
        allow_any_instance_of(Catalog::ItemFormField).to receive(:reference).and_return({ 'field_id' => shared_field.id, 'form_id' => @ws.service_catalog_reference_form.service_form_id, 'field_options' => shared_field.field_options })
        items = @ws.catalog_items.where(id: form_ids)
        items.each do |item|
          derived_field = item.fields.detect { |f| f.derived && f.reference['field_id'].eql?(shared_field.id) }
          expect(derived_field.derived).to eq(true)
          expect(derived_field.reference['form_id']).to eq(@ws.service_catalog_reference_form.service_form_id)
          expect(derived_field.reference['field_id']).to eq(shared_field.id)
          expect(derived_field.reference['field_options']).to eq(shared_field.field_options)
        end
      end

      it 'should link content shared field with service item' do
        form_ids = @ws.catalog_items.order('RAND()').limit(2).ids
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.inline! do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_static_rich_text, workspace_id: @ws.display_id, position: 1, label: "&lt;b&gt;Sample&lt;/b&gt; &lt;i&gt;Description#{Faker::Lorem.word}&lt;/i&gt; &lt;u&gt;HTML&lt;/u&gt;", content_name: Faker::Lorem.sentence(word_count: 2)).merge(link: { form_ids: form_ids })
        end
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        shared_field = @ws.service_catalog_reference_form.find_field_by(:id, JSON.parse(response.body)['shared_field']['id'])
        allow_any_instance_of(Catalog::ItemFormField).to receive(:reference).and_return({ 'field_id' => shared_field.id, 'form_id' => @ws.service_catalog_reference_form.service_form_id, 'field_options' => shared_field.field_options })
        items = @ws.catalog_items.where(id: form_ids)
        items.each do |item|
          derived_field = item.fields.detect { |f| f.derived && f.reference['field_id'].eql?(shared_field.id) }
          expect(derived_field.derived).to eq(true)
          expect(derived_field.reference['form_id']).to eq(@ws.service_catalog_reference_form.service_form_id)
          expect(derived_field.reference['field_id']).to eq(shared_field.id)
          expect(derived_field.reference['field_options']).to eq(shared_field.field_options)
        end
      end

      it 'should not link when there is a field with same name already exists in the item' do
        label = Faker::Name.name
        shared_field = @ws.service_catalog_reference_form.create_field(type: 1010, label: label, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
        item = create_catalog_item
        item.create_field(type: 1001, label: label, required: false, field_options: construct_create_field_params(field_type: :custom_text)[:field_options])
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.inline! do
          post :link, format: :json, params: { workspace_id: @ws.display_id, id: shared_field.id, form_ids: [item.id] }
        end
        expect(response).to have_http_status(202)
        derived_field = item.fields.detect { |f| f.derived && f.reference['field_id'].eql?(shared_field.id) }
        expect(derived_field).to eq(nil)
      end

      it 'should not allow service item to create a field when there is a shared field with same name linked to the item' do
        label = Faker::Name.name
        @form = @ws.service_catalog_reference_form
        update_reference_form if @form.nil?
        shared_field = @form.create_field(type: 1010, label: label, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
        service_item = create_catalog_item
        field_params = { label: label, type: 1010, derived: true, reference: { form_id: shared_field.service_form_id, field_id: shared_field.id } }
        service_item.create_field field_params
        service_item.name = Faker::Name.name
        service_item.save
        response = service_item.create_field(type: 1010, label: label, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
        expect(response.errors.any?).to eq(true)
        expect(JSON.parse(response.errors.first.type)['developerMessage']).to eq("attribute 'name' - '#{shared_field.field_api_name}' already exists")
      end

      it 'should not link when field limit is exceeded for the given field type on item' do
        shared_field = @ws.service_catalog_reference_form.create_field(type: 1010, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
        item = create_catalog_item
        10.times do
          item.create_field(type: 1010, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
        end
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.inline! do
          post :link, format: :json, params: { workspace_id: @ws.display_id, id: shared_field.id, form_ids: [item.id] }
        end
        expect(response).to have_http_status(202)
        derived_field = item.fields.detect { |f| f.derived && f.reference['field_id'].eql?(shared_field.id) }
        expect(derived_field).to eq(nil)
      end

      it 'should throw 400 when invalid params are passed' do
        shared_field = @ws.service_catalog_reference_form.create_field(type: 1010, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
        post :link, format: :json, params: { workspace_id: @ws.display_id, id: shared_field.id, all_forms: true, xyz: 123 }
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should throw 400 when invalid data type params are passed' do
        shared_field = @ws.service_catalog_reference_form.create_field(type: 1010, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
        post :link, format: :json, params: { workspace_id: @ws.display_id, id: shared_field.id, all_forms: 123 }
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        post :link, format: :json, params: { workspace_id: @ws.display_id, id: shared_field.id, form_ids: 'abc' }
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should throw 400 when both all items and form_ids are passed' do
        shared_field = @ws.service_catalog_reference_form.create_field(type: 1010, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
        post :link, format: :json, params: { workspace_id: @ws.display_id, id: shared_field.id, all_forms: true, form_ids: @ws.catalog_items.order('RAND()').limit(2).ids }
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      context 'Link RTE and Attachment shared fields' do
        before do
          Account.current.features.rte_fields.create
          Account.current.features.formula_attachment_fields.create
          allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
          allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
          allow(ReferenceForm::ServiceObjects::ValidateField).to receive(:field_limit_reached?).and_return(false)
          @ws.make_current
        end

        it 'should link RTE field with all service items using create API' do
          Sidekiq::Worker.clear_all
          Sidekiq::Testing.inline! do
            post :create, format: :json, params: construct_create_field_params(field_type: :custom_rich_text, workspace_id: @ws.display_id, position: 1).merge(link: { all_forms: true })
          end
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          shared_field = @ws.service_catalog_reference_form.find_field_by(:id, JSON.parse(response.body)['shared_field']['id'])
          allow_any_instance_of(Catalog::ItemFormField).to receive(:reference).and_return({ 'field_id' => shared_field.id, 'form_id' => @ws.service_catalog_reference_form.service_form_id, 'field_options' => shared_field.field_options })
          random_item = @ws.catalog_items.sample
          derived_field = random_item.fields.detect { |f| f.derived && f.reference['field_id'].eql?(shared_field.id) }
          expect(derived_field.derived).to eq(true)
          expect(derived_field.reference['form_id']).to eq(@ws.service_catalog_reference_form.service_form_id)
          expect(derived_field.reference['field_id']).to eq(shared_field.id)
          expect(derived_field.reference['field_options']).to eq(shared_field.field_options)
        end

        it 'should link Attachment field with all service items using create API' do
          Sidekiq::Worker.clear_all
          Sidekiq::Testing.inline! do
            post :create, format: :json, params: construct_create_field_params(field_type: :custom_attachment, workspace_id: @ws.display_id, position: 1).merge(link: { all_forms: true })
          end
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          shared_field = @ws.service_catalog_reference_form.find_field_by(:id, JSON.parse(response.body)['shared_field']['id'])
          allow_any_instance_of(Catalog::ItemFormField).to receive(:reference).and_return({ 'field_id' => shared_field.id, 'form_id' => @ws.service_catalog_reference_form.service_form_id, 'field_options' => shared_field.field_options })
          random_item = @ws.catalog_items.sample
          derived_field = random_item.fields.detect { |f| f.derived && f.reference['field_id'].eql?(shared_field.id) }
          expect(derived_field.derived).to eq(true)
          expect(derived_field.reference['form_id']).to eq(@ws.service_catalog_reference_form.service_form_id)
          expect(derived_field.reference['field_id']).to eq(shared_field.id)
          expect(derived_field.reference['field_options']).to eq(shared_field.field_options)
        end

        it 'should link RTE shared field with selected service items via link endpoint' do
          shared_field = @ws.service_catalog_reference_form.create_field(type: 1028, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_rich_text)[:field_options])
          allow_any_instance_of(Catalog::ItemFormField).to receive(:reference).and_return({ 'field_id' => shared_field.id, 'form_id' => @ws.service_catalog_reference_form.service_form_id, 'field_options' => shared_field.field_options })
          form_ids = @ws.catalog_items.order('RAND()').limit(2).ids
          Sidekiq::Worker.clear_all
          Sidekiq::Testing.inline! do
            post :link, format: :json, params: { workspace_id: @ws.display_id, id: shared_field.id, form_ids: form_ids }
          end
          expect(response).to have_http_status(202)
          items = @ws.catalog_items.where(id: form_ids)
          items.each do |item|
            derived_field = item.fields.detect { |f| f.derived && f.reference['field_id'].eql?(shared_field.id) }
            expect(derived_field.derived).to eq(true)
            expect(derived_field.reference['form_id']).to eq(@ws.service_catalog_reference_form.service_form_id)
            expect(derived_field.reference['field_id']).to eq(shared_field.id)
            expect(derived_field.reference['field_options']).to eq(shared_field.field_options)
          end
        end

        it 'should link attachment shared field with selected service items via link endpoint' do
          shared_field = @ws.service_catalog_reference_form.create_field(type: 1014, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_rich_text)[:field_options])
          allow_any_instance_of(Catalog::ItemFormField).to receive(:reference).and_return({ 'field_id' => shared_field.id, 'form_id' => @ws.service_catalog_reference_form.service_form_id, 'field_options' => shared_field.field_options })
          form_ids = @ws.catalog_items.order('RAND()').limit(2).ids
          Sidekiq::Worker.clear_all
          Sidekiq::Testing.inline! do
            post :link, format: :json, params: { workspace_id: @ws.display_id, id: shared_field.id, form_ids: form_ids }
          end
          expect(response).to have_http_status(202)
          items = @ws.catalog_items.where(id: form_ids)
          items.each do |item|
            derived_field = item.fields.detect { |f| f.derived && f.reference['field_id'].eql?(shared_field.id) }
            expect(derived_field.derived).to eq(true)
            expect(derived_field.reference['form_id']).to eq(@ws.service_catalog_reference_form.service_form_id)
            expect(derived_field.reference['field_id']).to eq(shared_field.id)
            expect(derived_field.reference['field_options']).to eq(shared_field.field_options)
          end
        end
      end
    end
  end

  describe 'SharedFields Private API #index' do

    before(:each) do
      stub_private_api
      allow(@controller).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      workspace_setup
    end

    def add_shared_fields
      @form.create_field type: 1024, label: Faker::Name.name, required: false, field_options: { active: true, content_name: Faker::Name.name }
      @form.create_field type: 1003, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_dropdown)[:field_options]
      @form.create_field type: 1003, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_multi_select_dropdown, workspace_id: @workspace_id, position: 1)[:field_options]
      @form.create_field type: 1003, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_nested_field, workspace_id: @workspace_id, position: 2, two_levels: true)[:field_options]
      @form.create_field type: 1008, label: Faker::Name.name, required: false
      @form.create_field type: 1019, label: Faker::Name.name, required: false
      @form.create_field type: 1007, label: Faker::Name.name, required: false
      @form.create_field type: 1021, label: Faker::Name.name, required: false
      @form.create_field type: 1001, label: Faker::Name.name, required: false
      @form.create_field type: 1010, label: Faker::Name.name, required: false
      @form.create_field type: 1009, label: Faker::Name.name, required: false
    end

    it 'should return error with global workspace_id' do
      get :index, controller_params(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, order_by: 'label', order_type: 'asc' )
      expect(response.status).to_not eql(200)
    end

    it 'should return error with unprivileged workspace_id' do
      get :index, controller_params(workspace_id: 4, order_by: 'label', order_type: 'asc' )
      expect(response.status).to_not eql(200)
    end

    it 'should respond with 200 and empty shared_fields' do
      update_reference_form
      allow_any_instance_of(Workspace).to receive(:service_catalog_reference_form).and_return(@form)
      get :index, controller_params(workspace_id: @workspace_id, order_by: 'label', order_type: 'asc' )
      expect(response.status).to eq(200)
      expect(parsed_response['shared_fields'].size).to eq(0)
    end

    it 'should respond with 200 and shared_fields' do
      update_reference_form
      add_shared_fields
      get :index, controller_params(workspace_id: @workspace_id, order_by: 'label', order_type: 'asc' )
      expect(response.status).to eq(200)
      expect(parsed_response['shared_fields'].size).to eq(11)
    end

    it 'should respond with 200 and shared_fields with order_by and order_type' do
      update_reference_form
      add_shared_fields
      get :index, controller_params(workspace_id: @workspace_id, order_by: 'label', order_type: 'asc' )
      expect(response.status).to eq(200)
      expect(parsed_response['shared_fields'].size).to eq(11)
    end

    it 'should respond with 200 and shared_fields when filter is all' do
      update_reference_form
      add_shared_fields
      field = @form.fields.first
      @form.update_field field.id, field_options: { **field.field_options, archived: true }
      get :index, controller_params(workspace_id: @workspace_id, filter: 'all', order_by: 'label', order_type: 'asc' )
      expect(response.status).to eq(200)
      expect(parsed_response['shared_fields'].size).to eq(11)
      expect(parsed_response['shared_fields'].find { |field| field['archived'] == true }['id']).to eq(field.id)
      expect(parsed_response['shared_fields'].find { |field| field['field_options']['archived'] == true }['id']).to eq(field.id)
    end

    it 'should respond with 200 and shared_fields when filter is archived' do
      update_reference_form
      add_shared_fields
      field = @form.fields.first
      field.field_options[:archived] = true
      @form.save
      get :index, controller_params(workspace_id: @workspace_id, filter: 'archived', order_by: 'label', order_type: 'asc' )
      expect(response.status).to eq(200)
      expect(parsed_response['shared_fields'].size).to eq(1)
    end

    it 'should respond with 200 and shared_fields when filter is active' do
      update_reference_form
      add_shared_fields
      field = @form.fields.first
      field.field_options[:archived] = true
      @form.save
      get :index, controller_params(workspace_id: @workspace_id, filter: 'active', order_by: 'label', order_type: 'asc' )
      expect(response.status).to eq(200)
      expect(parsed_response['shared_fields'].size).to eq(10)
    end

    it 'should respond with 200 and shared_fields when order_by label and order_type asc' do
      update_reference_form
      add_shared_fields
      get :index, controller_params(workspace_id: @workspace_id, order_by: 'label', order_type: 'asc' )
      expect(response.status).to eq(200)
      expect(parsed_response['shared_fields'].size).to eq(11)
      actual_order = parsed_response['shared_fields'].pluck('label')
      fields = @form.fields.each { |field| field.label = field.field_options['content_name'] if field.service_field_type == :custom_static_rich_text }
      expected_order = fields.map(&:label)
      expect(actual_order).to eq(expected_order.sort)
    end

    it 'should respond with 200 and shared_fields when order_by label and order_type desc' do
      update_reference_form
      add_shared_fields
      get :index, controller_params(workspace_id: @workspace_id, order_by: 'label', order_type: 'desc' )
      expect(response.status).to eq(200)
      expect(parsed_response['shared_fields'].size).to eq(11)
      actual_order = parsed_response['shared_fields'].pluck('label')
      fields = @form.fields.each { |field| field.label = field.field_options['content_name'] if field.service_field_type == :custom_static_rich_text }
      expected_order = fields.map(&:label)
      expect(actual_order).to eq(expected_order.sort.reverse)
    end

    it 'should respond with 200 and shared_fields when order_by field_type and order_type asc' do
      update_reference_form
      add_shared_fields
      get :index, controller_params(workspace_id: @workspace_id, order_by: 'field_type', order_type: 'asc' )
      expect(response.status).to eq(200)
      expect(parsed_response['shared_fields'].size).to eq(11)
      actual_order = parsed_response['shared_fields'].pluck('translated_field_type')
      expected_order = @form.fields.map(&:translated_field_type).map(&:to_s)
      expected_order = expected_order.sort
      expect(actual_order).to eq(expected_order)
    end

    it 'should respond with 200 and shared_fields when order_by field_type and order_type desc' do
      update_reference_form
      add_shared_fields
      get :index, controller_params(workspace_id: @workspace_id, order_by: 'field_type', order_type: 'desc' )
      expect(response.status).to eq(200)
      expect(parsed_response['shared_fields'].size).to eq(11)
      actual_order = parsed_response['shared_fields'].pluck('translated_field_type')
      expected_order = @form.fields.map(&:translated_field_type).map(&:to_s)
      expected_order = expected_order.sort.reverse
      expect(actual_order).to eq(expected_order)
    end

    it 'should return error for invalid filter type' do
      get :index, controller_params(workspace_id: @workspace_id, filter: 'all_shared_fields', order_by: 'field_type', order_type: 'asc')
      expect(response.status).to eq(400)
      expect(parsed_response['description']).to eq('Validation failed')
      expect(parsed_response['errors'][0]['field']).to eq('filter')
      expect(parsed_response['errors'][0]['message']).to eq("It should be one of these values: 'all,archived,active'")
    end

    it 'should return error for invalid order_by field' do
      get :index, controller_params(workspace_id: @workspace_id, order_by: 'labelre', order_type: 'desc')
      expect(response.status).to eq(400)
      expect(parsed_response['description']).to eq('Validation failed')
      expect(parsed_response['errors'][0]['field']).to eq('order_by')
      expect(parsed_response['errors'][0]['message']).to eq("It should be one of these values: 'label,field_type'")
    end

    it 'should return error for invalid order_type type' do
      get :index, controller_params(workspace_id: @workspace_id, order_by: 'label', order_type: 'reverse')
      expect(response.status).to eq(400)
      expect(parsed_response['description']).to eq('Validation failed')
      expect(parsed_response['errors'][0]['field']).to eq('order_type')
      expect(parsed_response['errors'][0]['message']).to eq("It should be one of these values: 'asc,desc,ASC,DESC'")
    end
  end

  describe 'SharedFields Private API #destroy a shared field' do

    before(:each) do
      stub_private_api
      allow(@controller).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      workspace_setup
      update_reference_form
    end

    def create_shared_field
      @form.create_field type: 1001, label: Faker::Name.name, required: false
      @shared_field = @form.fields.first
      @shared_field
    end

    def link_shared_field(service_item)
      field_params = { label: Faker::Name.name, type: 1001, derived: true, reference: { form_id: @form.service_form_id, field_id: @shared_field.id } }
      service_item.create_field field_params
      service_item.name = Faker::Name.name
      service_item.save
    end

    it 'should return error with invalid field id' do
      delete :destroy, format: :json, params: { workspace_id: 4, id: 'all' }
      expect(response.status).to_not eql(204)
    end

    it 'should return error with invalid field type' do
      delete :destroy, format: :json, params: { workspace_id: @workspace_id, id: ['123'] }
      expect(response.status).to_not eql(204)
    end

    it 'should return error with invalid shared field id' do
      delete :destroy, format: :json, params: { workspace_id: 4, id: 1234 }
      expect(response.status).to_not eql(204)
    end

    it 'should return error with unprivileged workspace_id' do
      delete :destroy, format: :json, params: { workspace_id: 4, id: 'all' }
      expect(response.status).to_not eql(204)
    end

    it 'should respond with 204 and delete shared_field' do
      create_shared_field
      service_item = create_catalog_item
      link_shared_field(service_item)
      delete :destroy, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
      expect(response.status).to be(204)
    end

    it 'should respond with 204 and enqueued' do
      create_shared_field
      service_item = create_catalog_item
      link_shared_field(service_item)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        expect(Sidekiq::Queues.jobs_by_queue['bulk_actions'].size).to be_eql(0)
        delete :destroy, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
        expect(Sidekiq::Queues.jobs_by_queue['bulk_actions'].size).to be_eql(1)
      end
    end

    it 'should respond with 204 when data deletion raises error' do
      create_shared_field
      service_item = create_catalog_item
      link_shared_field(service_item)
      allow_any_instance_of(NullifyCustomFields::CatalogFormservDelete).to receive(:perform).and_raise(StandardError)
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field.id}/associations/count").to_return(status: 200, body: { count: 2 }.to_json) if EnvHelper.mock_formserv?
      associations_mock = [{
        derived_form_id: service_item.service_form_id,
        derived_form_name: service_item.name,
        derived_field_id: service_item.fields.last.id,
        derived_field_column: service_item.fields.last.column_name
      }]
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field.id}/associations?page_size=100").to_return(status: 200, body: { data: associations_mock }.to_json) if EnvHelper.mock_formserv?
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        delete :destroy, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
      end
    end

    it 'should respond with 204 when catalog_items is nil' do
      create_shared_field
      service_item = create_catalog_item
      link_shared_field(service_item)
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field.id}/associations/count").to_return(status: 200, body: { count: 2 }.to_json) if EnvHelper.mock_formserv?
      associations_mock = [{
        derived_form_id: service_item.service_form_id,
        derived_form_name: service_item.name,
        derived_field_id: service_item.fields.last.id,
        derived_field_column: service_item.fields.last.column_name
      }]
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field.id}/associations?page_size=100").to_return(status: 200, body: { data: associations_mock }.to_json) if EnvHelper.mock_formserv?
      Sidekiq::Worker.clear_all
      Workspace.current.catalog_items.destroy_all
      Sidekiq::Testing.inline! do
        delete :destroy, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
      end
    end

    it 'should respond with 204 when a derived field is deleted' do
      create_shared_field
      service_item1 = create_catalog_item
      link_shared_field(service_item1)
      service_item2 = create_catalog_item
      link_shared_field(service_item2)
      expect(service_item1.fields.size).to be_eql(2)
      expect(service_item2.fields.size).to be_eql(2)
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field.id}/associations/count").to_return(status: 200, body: { count: 2 }.to_json) if EnvHelper.mock_formserv?
      associations_mock = [
        {
        derived_form_id: service_item1.service_form_id,
        derived_form_name: service_item1.name,
        derived_field_id: service_item1.fields.last.id,
        derived_field_column: service_item1.fields.last.column_name
        }, {
        derived_form_id: service_item2.service_form_id,
        derived_form_name: service_item2.name,
        derived_field_id: service_item2.fields.last.id,
        derived_field_column: service_item2.fields.last.column_name
      }]
      service_item2.delete_field service_item2.fields.last.id
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field.id}/associations?page_size=100").to_return(status: 200, body: { data: associations_mock }.to_json) if EnvHelper.mock_formserv?
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        delete :destroy, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
      end
      expect(response.status).to be(204)
    end

    it 'should return derived form ids if associations callback is nil' do
      create_shared_field
      service_item1 = create_catalog_item
      link_shared_field(service_item1)
      service_item2 = create_catalog_item
      link_shared_field(service_item2)
      expect(service_item1.fields.size).to be_eql(2)
      expect(service_item2.fields.size).to be_eql(2)
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field.id}/associations/count").to_return(status: 200, body: { count: 2 }.to_json) if EnvHelper.mock_formserv?
      associations_mock = [
        {
        derived_form_id: service_item1.service_form_id,
        derived_form_name: service_item1.name,
        derived_field_id: service_item1.fields.last.id,
        derived_field_column: service_item1.fields.last.column_name
        }, {
        derived_form_id: service_item2.service_form_id,
        derived_form_name: service_item2.name,
        derived_field_id: service_item2.fields.last.id,
        derived_field_column: service_item2.fields.last.column_name
      }]
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field.id}/associations?page_size=100").to_return(status: 200, body: { data: associations_mock }.to_json) if EnvHelper.mock_formserv?
      service_form_ids = ServiceCatalog::ServiceObjects::SharedFieldAssociationsService.new({ form_id: @form.service_form_id, field_id: @shared_field.id }).modify_field_associations()
      expect(service_form_ids).to eql([service_item1.service_form_id, service_item2.service_form_id])
    end

    it 'should delete a shared field and its derived fields' do
      create_shared_field
      service_item = create_catalog_item
      link_shared_field(service_item)
      expect(service_item.fields.size).to be_eql(2)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        delete :destroy, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
      end
      expect(response.status).to be(204)
    end

    it 'should delete a shared field and its derived fields with multiple service items' do
      create_shared_field
      service_item1 = create_catalog_item
      link_shared_field(service_item1)
      service_item2 = create_catalog_item
      link_shared_field(service_item2)
      expect(service_item1.fields.size).to be_eql(2)
      expect(service_item2.fields.size).to be_eql(2)
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field.id}/associations/count").to_return(status: 200, body: { count: 2 }.to_json) if EnvHelper.mock_formserv?
      associations_mock = [
        {
        derived_form_id: service_item1.service_form_id,
        derived_form_name: service_item1.name,
        derived_field_id: service_item1.fields.last.id,
        derived_field_column: service_item1.fields.last.column_name
        }, {
        derived_form_id: service_item2.service_form_id,
        derived_form_name: service_item2.name,
        derived_field_id: service_item2.fields.last.id,
        derived_field_column: service_item2.fields.last.column_name
        }]
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field.id}/associations?page_size=100").to_return(status: 200, body: { data: associations_mock }.to_json) if EnvHelper.mock_formserv?
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        delete :destroy, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
      end
      expect(response.status).to be(204)
    end

    it 'should delete a shared field and its derived fields with duplicated shared field in a single service item' do
      create_shared_field
      service_item1 = create_catalog_item
      link_shared_field(service_item1)
      link_shared_field(service_item1)
      expect(service_item1.fields.size).to be_eql(3)
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field.id}/associations/count").to_return(status: 200, body: { count: 2 }.to_json) if EnvHelper.mock_formserv?
      associations_mock = [
        {
        derived_form_id: service_item1.service_form_id,
        derived_form_name: service_item1.name,
        derived_field_id: service_item1.fields[1].id,
        derived_field_column: service_item1.fields[1].column_name
        }, {
        derived_form_id: service_item1.service_form_id,
        derived_form_name: service_item1.name,
        derived_field_id: service_item1.fields[2].id,
        derived_field_column: service_item1.fields[2].column_name
        }]
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field.id}/associations?page_size=100").to_return(status: 200, body: { data: associations_mock }.to_json) if EnvHelper.mock_formserv?
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        delete :destroy, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
      end
      expect(response.status).to be(204)
    end

    it 'should return error when shared field is already deleted' do
      create_shared_field
      service_item = create_catalog_item
      link_shared_field(service_item)
      @form.delete_field @shared_field.id
      delete :destroy, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
      expect(response.status).to_not be(204)
    end

    it 'should delete a shared field, derived fields and data associated with the derived fields' do
      create_shared_field
      service_item = create_catalog_item
      link_shared_field(service_item)
      expect(service_item.fields.size).to be_eql(2)
      sr = create_service_request
      req_item = create_catalog_requested_item(sr.id, service_item.id, 1)
      req_item_value = req_item.build_requested_item_value
      req_item_value.requested_item_id = req_item.id
      req_item_value[service_item.fields.first.column_name] = 1234
      req_item_value[service_item.fields.last.column_name] = 'test'
      req_item_value.save!
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field.id}/associations/count").to_return(status: 200, body: { count: 1 }.to_json) if EnvHelper.mock_formserv?
      associations_mock = [{
        derived_form_id: service_item.service_form_id,
        derived_form_name: service_item.name,
        derived_field_id: service_item.fields.last.id,
        derived_field_column: service_item.fields.last.column_name
        }]
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field.id}/associations?page_size=100").to_return(status: 200, body: { data: associations_mock }.to_json) if EnvHelper.mock_formserv?
      first_label = service_item.fields.first.label
      last_label = service_item.fields.last.label
      expect(Workspace.current.catalog_items.last.requested_items.last.requested_item_values[first_label]).to eq(1234)
      expect(Workspace.current.catalog_items.last.requested_items.last.requested_item_values[last_label]).to eq('test')
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        delete :destroy, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
      end
      Workspace.current.catalog_items.last.reload
      expect(Workspace.current.catalog_items.last.requested_items.last.requested_item_values[first_label]).to eq(1234)
      expect(Workspace.current.catalog_items.last.requested_items.last.requested_item_values[last_label]).to eq(nil)
      expect(Workspace.current.catalog_items.last.fields.size).to be_eql(1)
      expect(response.status).to be(204)
    end

    it 'should handle the formserv associations count api error' do
      create_shared_field
      service_item = create_catalog_item
      link_shared_field(service_item)
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field.id}/associations/count").to_return(status: 200, body: { count: nil }.to_json) if EnvHelper.mock_formserv?
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        delete :destroy, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
      end
      expect(response.status).to be(204)
    end

    it 'should handle the formserv associations api error' do
      create_shared_field
      service_item = create_catalog_item
      link_shared_field(service_item)
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field.id}/associations/count").to_return(status: 200, body: { count: 1 }.to_json) if EnvHelper.mock_formserv?
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field.id}/associations?page_size=100").to_return(status: 200, body: { data: nil }.to_json) if EnvHelper.mock_formserv?
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        delete :destroy, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
      end
      expect(response.status).to be(204)
    end

    it 'should handle the formserv associations api pagination' do
      create_shared_field
      service_item = create_catalog_item
      link_shared_field(service_item)
      links = {
        next: {
          href: "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field.id}/associations?next_token=test_next&page_size=100"
        }
      }
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field.id}/associations/count").to_return(status: 200, body: { count: 110 }.to_json) if EnvHelper.mock_formserv?
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field.id}/associations?page_size=100").to_return(status: 200, body: { _links: links }.to_json) if EnvHelper.mock_formserv?
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        delete :destroy, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
      end
      expect(response.status).to be(204)
    end

    context 'Delete RTE and Attachment shared fields' do
      before do
        Account.current.features.rte_fields.create
        Account.current.features.formula_attachment_fields.create
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
        allow(ReferenceForm::ServiceObjects::ValidateField).to receive(:field_limit_reached?).and_return(false)
      end

      it 'should delete a rich text shared field' do
        post :create, format: :json, params: construct_create_field_params(field_type: :custom_rich_text, workspace_id: @workspace_id, position: 1)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        field_id = JSON.parse(response.body)['shared_field']['id']
        delete :destroy, format: :json, params: { workspace_id: @workspace_id, id: field_id }
        expect(response.status).to be(204)
      end

      it 'should delete an attachment shared field' do
        post :create, format: :json, params: construct_create_field_params(field_type: :custom_attachment, workspace_id: @workspace_id, position: 1)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        field_id = JSON.parse(response.body)['shared_field']['id']
        delete :destroy, format: :json, params: { workspace_id: @workspace_id, id: field_id }
        expect(response.status).to be(204)
      end
    end
  end

  describe 'SharedFields Private API #bulk_destroy multiple shared fields' do

    def wrap_cname(params)
      { shared_field: params}
    end

    before(:each) do
      stub_private_api
      allow(@controller).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      workspace_setup
      update_reference_form
    end

    def create_shared_fields
      @form.create_field type: 1001, label: 'text_field_1', required: false
      @form.create_field type: 1001, label: 'text_field_2', required: false
      @shared_field1 = @form.fields.first
      @shared_field2 = @form.fields.last
    end

    def link_shared_fields(service_item)
      field_params = { label: 'derived_field text1', type: 1001, derived: true, reference: { form_id: @form.service_form_id, field_id: @shared_field1.id } }
      service_item.create_field field_params
      field_params2 = { label: 'derived_field text2', type: 1001, derived: true, reference: { form_id: @form.service_form_id, field_id: @shared_field2.id } }
      service_item.create_field field_params2
      service_item.name = 'derived fields form upd'
      service_item.save
    end

    it 'should return error with invalid field ids' do
      post :destroy_multiple, format: :json, params: { shared_field: { ids: 'all'}, workspace_id: 4, version: 'private' }
      expect(response.status).to_not eql(204)
    end

    it 'should return error with invalid type of field ids' do
      post :destroy_multiple, format: :json, params: { shared_field: { ids: [1, 2, 3, 4]}, workspace_id: 4, version: 'private' }
      expect(response.status).to_not eql(204)
    end

    it 'should not throw error with non-existing field ids' do
      create_shared_fields
      link_shared_fields(create_catalog_item)
      post :destroy_multiple, format: :json, params: { shared_field: { ids: %w[3085069a-41e1-4ee3-a311-891a64c5a01f 3085069a-41e1-4ee3-a311-891a64c5a01g]}, workspace_id: @workspace_id, version: 'private' }
      expect(response.status).to be(204)
    end

    it 'should return error with unprivileged workspace_id' do
      allow(@controller).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(false)
      post :destroy_multiple, format: :json, params: { shared_field: { ids: 'all'}, workspace_id: 4, version: 'private' }
      expect(response.status).to_not eql(204)
    end

    it 'should respond with 204 and delete shared_fields' do
      create_shared_fields
      link_shared_fields(create_catalog_item)
      post :destroy_multiple, format: :json, params: { shared_field: { ids: [@shared_field1.id.to_s, @shared_field2.id.to_s]}, workspace_id: @workspace_id, version: 'private' }
      expect(response.status).to be(204)
    end

    it 'should respond with 204 and delete shared_fields (one shared field is already deleted)' do
      create_shared_fields
      @form.delete_field @shared_field1.id
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        post :destroy_multiple, format: :json, params: { shared_field: { ids: [@shared_field1.id.to_s, @shared_field2.id.to_s]}, workspace_id: @workspace_id, version: 'private' }
      end
      expect(response.status).to be(204)
    end

    it 'should respond with 204 and enqueued' do
      create_shared_fields
      link_shared_fields(create_catalog_item)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        expect(Sidekiq::Queues.jobs_by_queue['bulk_actions'].size).to be_eql(0)
        post :destroy_multiple, format: :json, params: { shared_field: { ids: [@shared_field1.id.to_s, @shared_field2.id.to_s]}, workspace_id: @workspace_id, version: 'private' }
        expect(Sidekiq::Queues.jobs_by_queue['bulk_actions'].size).to be_eql(1)
      end
    end

    it 'should delete shared fields and its derived fields' do
      create_shared_fields
      new_service_item = create_catalog_item
      link_shared_fields(new_service_item)
      expect(new_service_item.fields.size).to be_eql(3)
      post :destroy_multiple, format: :json, params: { shared_field: { ids: [@shared_field1.id.to_s, @shared_field2.id.to_s]}, workspace_id: @workspace_id, version: 'private' }
      expect(response.status).to be(204)
    end

    it 'should delete shared fields, derived fields and data associated with the derived fields' do
      create_shared_fields
      new_service_item = create_catalog_item
      link_shared_fields(new_service_item)
      expect(new_service_item.fields.size).to be_eql(3)
      sr = create_service_request
      req_item = create_catalog_requested_item(sr.id, new_service_item.id, 1)
      req_item_value = req_item.build_requested_item_value
      req_item_value.requested_item_id = req_item.id
      req_item_value[new_service_item.fields[0].column_name] = 1234
      req_item_value[new_service_item.fields[1].column_name] = 'test1'
      req_item_value[new_service_item.fields[2].column_name] = 'test2'
      req_item_value.save!
      Sidekiq::Worker.clear_all
      first_label = new_service_item.fields[0].label
      second_label = new_service_item.fields[1].label
      third_label = new_service_item.fields[2].label
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field1.id}/associations/count").to_return(status: 200, body: { count: 1 }.to_json) if EnvHelper.mock_formserv?
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field2.id}/associations/count").to_return(status: 200, body: { count: 1 }.to_json) if EnvHelper.mock_formserv?
      field1_associations_mock = [{
        derived_form_id: new_service_item.service_form_id,
        derived_form_name: new_service_item.name,
        derived_field_id: new_service_item.fields[1].id,
        derived_field_column: new_service_item.fields[1].column_name
      }]
      field2_associations_mock = [{
        derived_form_id: new_service_item.service_form_id,
        derived_form_name: new_service_item.name,
        derived_field_id: new_service_item.fields[2].id,
        derived_field_column: new_service_item.fields[2].column_name
      }]
      form_version = @form.version
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field1.id}/associations?page_size=100").to_return(status: 200, body: { data: field1_associations_mock }.to_json) if EnvHelper.mock_formserv?
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field2.id}/associations?page_size=100").to_return(status: 200, body: { data: field2_associations_mock }.to_json) if EnvHelper.mock_formserv?
      catalog_item = Workspace.current.catalog_items.find(new_service_item.id)
      expect(catalog_item.requested_items.last.requested_item_values[first_label]).to eq(1234)
      expect(catalog_item.requested_items.last.requested_item_values[second_label]).to eq('test1')
      expect(catalog_item.requested_items.last.requested_item_values[third_label]).to eq('test2')
      allow_any_instance_of(ServiceCatalog::ReferenceFormField).to receive(:deleted).and_return(true)
      Sidekiq::Testing.inline! do
        post :destroy_multiple, format: :json, params: { shared_field: { ids: [@shared_field1.id.to_s, @shared_field2.id.to_s]}, workspace_id: @workspace_id, version: 'private' }
      end
      expect(Workspace.current.service_catalog_reference_form.version).to_not eq(form_version)
      catalog_item = Workspace.current.catalog_items.find(new_service_item.id)
      expect(catalog_item.requested_items.last.requested_item_values[first_label]).to eq(1234)
      expect(catalog_item.requested_items.last.requested_item_values[second_label]).to eq(nil)
      expect(catalog_item.requested_items.last.requested_item_values[third_label]).to eq(nil)
      expect(catalog_item.fields.size).to be_eql(1)
      expect(response.status).to be(204)
    end
  end

  describe 'SharedFields Private API #linked_forms' do
    def create_shared_field
      @form.create_field type: 1001, label: Faker::Name.name, required: false
      @form.fields.last
    end

    def get_url(field)
      "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{field.id}/associations"
    end

    def link_shared_field(new_service_item, shared_field)
      field_params = { label: Faker::Name.name, type: 1001, derived: true, reference: { form_id: @form.service_form_id, field_id: shared_field.id } }
      derived_field = new_service_item.create_field field_params
      new_service_item.save
      stub_associations_request(new_service_item, shared_field, derived_field)
      derived_field
    end

    def stub_associations_request(new_service_item, shared_field, derived_field)
      associations_mock = [{
        derived_form_id: new_service_item.service_form_id,
        derived_form_name: new_service_item.name,
        derived_field_id: derived_field.id,
        derived_field_column: derived_field.column_name
     }]
      stub_request(:get, "#{get_url(shared_field)}/count").to_return(status: 200, body: { count: associations_mock.size }.to_json) if EnvHelper.mock_formserv?
      stub_request(:get, "#{get_url(shared_field)}?page_size=30").to_return(status: 200, body: { data: associations_mock }.to_json) if EnvHelper.mock_formserv?
    end

    it 'should return error with global workspace_id' do
      get :linked_forms, controller_params(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, id: '123', version: 'private')
      expect(response.status).to_not eql(200)
    end

    it 'should return error with unprivileged workspace_id' do
      get :linked_forms, controller_params(workspace_id: 44, id: '123', version: 'private')
      expect(response.status).to_not eql(200)
    end

    it 'should respond with 200 and empty linked catalog items message' do
      form_setup
      shared_field = create_shared_field
      create_catalog_item
      stub_request(:get, "#{get_url(shared_field)}/count").to_return(status: 200, body: { count: 0}.to_json) if EnvHelper.mock_formserv?
      stub_request(:get, "#{get_url(shared_field)}?page_size=30").to_return(status: 200, body: { data: [] }.to_json) if EnvHelper.mock_formserv?
      get :linked_forms, controller_params(workspace_id: @workspace_id, id: shared_field.id)
      expect(response.status).to eq(200)
    end

    it 'should respond with 200 and linked catalog items' do
      form_setup
      shared_field = create_shared_field
      new_item = create_catalog_item
      link_shared_field(new_item, shared_field)
      get :linked_forms, controller_params(workspace_id: @workspace_id, id: shared_field.id)
      expect(response.status).to eq(200)
      expect(parsed_response['linked_service_items'].size).to eq(1)
      expect(parsed_response['linked_service_items'][0]['category_id']).to eq(@category.id)
      expect(parsed_response['linked_service_items'][0]['category_name']).to eq(@category.name)
      expect(parsed_response['linked_service_items'][0]).to match_json_expression(build_linked_service_item_api_response(new_item))
    end

    it 'should respond with 200 and linked service items with next page' do
      stub_const('ServiceCatalog::ServiceObjects::SharedFieldAssociationsService::LINKED_SERVICE_ITEMS_PAGE_SIZE', 2)
      form_setup
      shared_field = create_shared_field
      create_catalog_category
      paginated_associations_mock = []
      4.times do
        new_item = create_catalog_item
        derived_field = link_shared_field(new_item, shared_field)
        paginated_associations_mock << {
          derived_form_id: new_item.service_form_id,
          derived_form_name: new_item.name,
          derived_field_id: derived_field.id,
          derived_field_column: derived_field.column_name
        }
      end
      stub_request(:get, "#{get_url(shared_field)}/count").to_return(status: 200, body: { count: 4 }.to_json) if EnvHelper.mock_formserv?
      stub_request(:get, "#{get_url(shared_field)}?page_size=2").to_return(status: 200, body: { data: paginated_associations_mock.first(2), _links: { 'next' => { 'href' => "#{get_url(shared_field)}?next_token=3456&page_size=2" } } }.to_json) if EnvHelper.mock_formserv?
      stub_request(:get, "#{get_url(shared_field)}?page_size=2&next_token=3456").to_return(status: 200, body: { data: paginated_associations_mock.last(2), _links: { 'prev' => { 'href' => "#{get_url(shared_field)}?prev_token=1234&page_size=2" } } }.to_json) if EnvHelper.mock_formserv?
      stub_request(:get, "#{get_url(shared_field)}?page_size=2&prev_token=1234").to_return(status: 200, body: { data: paginated_associations_mock.first(2), _links: { 'next' => { 'href' => "#{get_url(shared_field)}?next_token=3456&page_size=2" } } }.to_json) if EnvHelper.mock_formserv?
      allow_any_instance_of(Workspace).to receive(:service_catalog_reference_form).and_return(@form)
      get :linked_forms, controller_params(workspace_id: @workspace_id, id: shared_field.id)
      expect(response.status).to eq(200)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['meta']['count']).to eq(4)
      expect(parsed_response['linked_service_items'].size).to eq(2)
      first_page = parsed_response['linked_service_items'].pluck('name')
      get :linked_forms, controller_params(workspace_id: @workspace_id, id: shared_field.id, next_token: parsed_response['meta']['next_token'])
      expect(response.status).to eq(200)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['linked_service_items'].size).to eq(2)
      second_page = parsed_response['linked_service_items'].pluck('name')
      expect(first_page).to_not eq(second_page)
      get :linked_forms, controller_params(workspace_id: @workspace_id, id: shared_field.id, prev_token: parsed_response['meta']['prev_token'])
      parsed_response = JSON.parse(response.body)
      expect(response.status).to eq(200)
      expect(parsed_response['linked_service_items'].size).to eq(2)
      first_page_again = parsed_response['linked_service_items'].pluck('name')
      expect(first_page_again).to_not eq(second_page)
      expect(first_page_again).to eq(first_page)
    end
  end

  describe 'SharedFields Private API #unlink' do

    before(:each) do
      stub_private_api
      allow(@controller).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      if @workspace_id.nil?
        new_workspace = create_workspace(name: 'IT Equivalent', template_type: :it)
        new_workspace.make_current
        @workspace_id = new_workspace.display_id
        allow_any_instance_of(User).to receive(:user_workspaces_exclude_global).and_return([new_workspace])
      end
      update_reference_form
    end

    def create_shared_fields
      @form.create_field type: 1001, label: 'text_field_1', required: false
      @shared_field1 = @form.fields.first
    end

    def link_shared_fields(service_item)
      field_params = { label: 'derived_field text1', type: 1001, derived: true, reference: { form_id: @form.service_form_id, field_id: @shared_field1.id } }
      service_item.create_field field_params
      service_item.name = 'derived fields form upd'
    end

    it 'should unlink field with selected service items' do
        shared_field = @ws.service_catalog_reference_form.create_field(type: 1010, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
        allow_any_instance_of(Catalog::ItemFormField).to receive(:reference).and_return({ 'field_id' => shared_field.id, 'form_id' => @ws.service_catalog_reference_form.service_form_id, 'field_options' => shared_field.field_options })
        form_ids = @ws.catalog_items.order('RAND()').limit(2).ids
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.inline! do
          post :link, format: :json, params: { workspace_id: @ws.display_id, id: shared_field.id, form_ids: form_ids }
        end
        expect(response).to have_http_status(202)
        Sidekiq::Testing.inline! do
          post :unlink, format: :json, params: { workspace_id: @ws.display_id, id: shared_field.id, form_ids: form_ids }
        end
        expect(response).to have_http_status(202)
      end

    it 'should not unlink shared fields from catalog items and delete field data' do
      create_shared_fields
      new_service_item = create_service_item(create_service_category.id, { label: :number })
      field_params = { label: 'text1', type: 1001, derived: false }
      new_service_item.create_field field_params
      new_service_item.name = 'non derived fields form upd'
      new_service_item.save
      # link_shared_fields(new_service_item)
      expect(new_service_item.fields.size).to be_eql(1)
      sr = create_service_request
      req_item = create_catalog_requested_item(sr.id, new_service_item.id, 1)
      req_item_value = req_item.build_requested_item_value
      req_item_value.requested_item_id = req_item.id
      req_item_value[new_service_item.fields[0].column_name] = 'test1'
      req_item_value.save!
      Sidekiq::Worker.clear_all
      first_label = new_service_item.fields[0].label
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field1.id}/associations/count").to_return(status: 200, body: { count: 1 }.to_json) if EnvHelper.mock_formserv?
      field1_associations_mock = [{
                                    derived_form_id: new_service_item.service_form_id,
                                    derived_form_name: new_service_item.name,
                                    derived_field_id: new_service_item.fields[0].id,
                                    derived_field_column: new_service_item.fields[0].column_name
                                  }]
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field1.id}/associations?page_size=100").to_return(status: 200, body: { data: field1_associations_mock }.to_json) if EnvHelper.mock_formserv?
      expect(Account.current.catalog_items.last.requested_items.last.requested_item_values[first_label]).to eq('test1')
      allow_any_instance_of(Catalog::ItemFormField).to receive(:derived).and_return(false)
      allow_any_instance_of(Catalog::ItemFormField).to receive(:reference).and_return({})
      allow_any_instance_of(Catalog::ItemFormField).to receive(:deleted).and_return(true)
      allow_any_instance_of(Catalog::Item).to receive(:active_fields).and_return(new_service_item.fields)
      Sidekiq::Testing.inline! do
        post :unlink, params: construct_params({workspace_id: @workspace_id, id: @shared_field1.id.to_s, form_ids: [new_service_item.id]})[:params]
      end
      Account.current.catalog_items.last.reload
      expect(Account.current.catalog_items.last.requested_items.last.requested_item_values[first_label]).to eq(nil)
      expect(Account.current.catalog_items.last.fields.size).to be_eql(1)
      expect(response.status).to_not be(202)
    end

    it 'should fail unlink when update_field call fails' do
      create_shared_fields
      new_service_item = create_service_item(create_service_category.id, { label: :number })
      link_shared_fields(new_service_item)
      expect(new_service_item.fields.size).to be_eql(1)
      sr = create_service_request
      req_item = create_catalog_requested_item(sr.id, new_service_item.id, 1)
      req_item_value = req_item.build_requested_item_value
      req_item_value.requested_item_id = req_item.id
      req_item_value[new_service_item.fields[0].column_name] = 'test1'
      req_item_value.save!
      Sidekiq::Worker.clear_all
      first_label = new_service_item.fields[0].label
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field1.id}/associations/count").to_return(status: 200, body: { count: 1 }.to_json) if EnvHelper.mock_formserv?
      field1_associations_mock = [{
                                    derived_form_id: new_service_item.service_form_id,
                                    derived_form_name: new_service_item.name,
                                    derived_field_id: new_service_item.fields[0].id,
                                    derived_field_column: new_service_item.fields[0].column_name
                                  }]
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{@shared_field1.id}/associations?page_size=100").to_return(status: 200, body: { data: field1_associations_mock }.to_json) if EnvHelper.mock_formserv?
      expect(Account.current.catalog_items.last.requested_items.last.requested_item_values[first_label]).to eq('test1')
      allow_any_instance_of(Catalog::ItemFormField).to receive(:derived).and_return(true)
      allow_any_instance_of(Catalog::ItemFormField).to receive(:reference).and_return({ 'field_id' => @shared_field1.id, 'form_id' => @form.service_form_id })
      allow_any_instance_of(Catalog::ItemFormField).to receive(:deleted).and_return(true)
      allow_any_instance_of(Catalog::Item).to receive(:active_fields).and_return(new_service_item.fields)
      allow_any_instance_of(Catalog::Item).to receive(:update_field).and_return(double('UnlinkedField', errors: double('Errors', any?: true)))
      Sidekiq::Testing.inline! do
        post :unlink, params: construct_params({workspace_id: @workspace_id, id: @shared_field1.id.to_s, form_ids: [new_service_item.id]})[:params]
      end
      Account.current.catalog_items.last.reload
      expect(Account.current.catalog_items.last.requested_items.last.requested_item_values[first_label]).to eq(nil)
      expect(Account.current.catalog_items.last.fields.size).to be_eql(1)
      expect(response.status).to_not be(202)
    end

    it 'should throw 400 when invalid params are passed' do
      shared_field = @ws.service_catalog_reference_form.create_field(type: 1010, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
      post :unlink, format: :json, params: { workspace_id: @ws.display_id, id: shared_field.id, all_forms: true, xyz: 123 }
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should throw 400 when invalid data type params are passed' do
      shared_field = @ws.service_catalog_reference_form.create_field(type: 1010, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
      post :unlink, format: :json, params: { workspace_id: @ws.display_id, id: shared_field.id, all_forms: 123 }
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      post :unlink, format: :json, params: { workspace_id: @ws.display_id, id: shared_field.id, form_ids: 'abc' }
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should throw 400 when both all items and form_ids are passed' do
      shared_field = @ws.service_catalog_reference_form.create_field(type: 1010, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
      post :unlink, format: :json, params: { workspace_id: @ws.display_id, id: shared_field.id, all_forms: true, form_ids: @ws.catalog_items.order('RAND()').limit(2).ids }
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end
  end

  describe 'SharedFields #archive/unarchive' do
    context 'SharedFields Private API #archive_multiple shared fields' do

      def wrap_cname(params)
        { shared_field: params}
      end

      before(:each) do
        stub_private_api
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        workspace_setup
        update_reference_form
      end

      def create_shared_fields
        @form.create_field type: 1001, label: 'text_field_1', required: false
        @content_field = @form.create_field type: 1024, label: Faker::Name.name, required: false, field_options: { active: true, content_name: Faker::Name.name }
        @form.create_field type: 1001, label: 'text_field_2', required: false
        @shared_field1 = @form.fields.first
        @shared_field2 = @form.fields.last
      end

      def link_shared_fields(service_item)
        field_params = { label: 'derived_field text1', type: 1001, derived: true, reference: { form_id: @form.service_form_id, field_id: @shared_field1.id } }
        service_item.create_field field_params
        field_params2 = { label: 'derived_field text2', type: 1001, derived: true, reference: { form_id: @form.service_form_id, field_id: @shared_field2.id } }
        service_item.create_field field_params2
        service_item.name = 'derived fields form upd'
        service_item.save
      end

      it 'should return error with invalid field ids' do
        post :archive_multiple, format: :json, params: { shared_field: { ids: 'all'}, workspace_id: 4, version: 'private' }
        expect(response.status).to_not eql(200)
      end

      it 'should return error with invalid type of field ids' do
        post :archive_multiple, format: :json, params: { shared_field: { ids: [0, 2, 3, 4]}, workspace_id: @workspace_id, version: 'private' }
        expect(response.status).to_not eql(200)
      end

      it 'should not throw error with non-existing field ids' do
        create_shared_fields
        link_shared_fields(create_catalog_item)
        post :archive_multiple, format: :json, params: { shared_field: { ids: %w[3085069a-41e1-4ee3-a311-891a64c5a01f 3085069a-41e1-4ee3-a311-891a64c5a01g]}, workspace_id: @workspace_id, version: 'private' }
        expect(response.status).to be(207)
        expect(parsed_response['failed_count']).to be(2)
      end

      it 'should return error with unprivileged workspace_id' do
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(false)
        post :archive_multiple, format: :json, params: { shared_field: { ids: 'all'}, workspace_id: 4, version: 'private' }
        expect(response.status).to_not eql(204)
      end

      it 'should respond with 207 and archive shared_fields (one shared field is already deleted)' do
        create_shared_fields
        @form.delete_field @shared_field1.id
        post :archive_multiple, format: :json, params: { shared_field: { ids: [@shared_field1.id.to_s, @shared_field2.id.to_s]}, workspace_id: @workspace_id, version: 'private' }
        expect(response.status).to be(207)
      end

      it 'should archive shared fields' do
        create_shared_fields
        new_service_item = create_catalog_item
        link_shared_fields(new_service_item)
        expect(new_service_item.fields.size).to be_eql(3)
        post :archive_multiple, format: :json, params: { shared_field: { ids: [@shared_field1.id.to_s, @shared_field2.id.to_s]}, workspace_id: @workspace_id, version: 'private' }
        expect(response.status).to be(204)
        expect(Workspace.current.service_catalog_reference_form.fields[0].archived?).to eq(true)
        expect(Workspace.current.service_catalog_reference_form.fields[2].archived?).to eq(true)
        expect(Account.current.catalog_items.find(new_service_item.id).fields.size).to be_eql(3)
      end

      it 'should archive shared fields and not allow content field to archive' do
        create_shared_fields
        new_service_item = create_catalog_item
        link_shared_fields(new_service_item)
        expect(new_service_item.fields.size).to be_eql(3)
        post :archive_multiple, format: :json, params: { shared_field: { ids: [@shared_field1.id.to_s, @shared_field2.id.to_s, @content_field.id.to_s ]}, workspace_id: @workspace_id, version: 'private' }
        expect(response.status).to be(207)
        expect(Workspace.current.service_catalog_reference_form.fields[0].archived?).to eq(true)
        expect(Workspace.current.service_catalog_reference_form.fields[1].archived?).to eq(false)
        expect(Workspace.current.service_catalog_reference_form.fields[2].archived?).to eq(true)
        expect(Account.current.catalog_items.find(new_service_item.id).fields.size).to be_eql(3)
      end

      it 'should archive shared fields not allow to link/unlink' do
        create_shared_fields
        post :archive_multiple, format: :json, params: { shared_field: { ids: [@shared_field1.id.to_s, @shared_field2.id.to_s]}, workspace_id: @workspace_id, version: 'private' }
        expect(response.status).to be(204)
        expect(Workspace.current.service_catalog_reference_form.fields[0].archived?).to eq(true)
        expect(Workspace.current.service_catalog_reference_form.fields[2].archived?).to eq(true)
        post :link, format: :json, params: { workspace_id: @workspace_id, id: @shared_field1.id, all_forms: true }
        expect(response.status).to_not be(204)
        post :unlink, format: :json, params: { workspace_id: @workspace_id, id: @shared_field1.id, all_forms: true }
        expect(response.status).to_not be(204)
      end

      it 'should archive shared fields and enqueued' do
        create_shared_fields
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          expect(Sidekiq::Queues.jobs_by_queue['bulk_actions'].size).to be_eql(0)
          post :archive_multiple, format: :json, params: { shared_field: { ids: [@shared_field1.id.to_s, @shared_field2.id.to_s]}, workspace_id: @workspace_id, version: 'private' }
          expect(Sidekiq::Queues.jobs_by_queue['bulk_actions'].size).to be_eql(1)
        end
        expect(response.status).to be(204)
        expect(Workspace.current.service_catalog_reference_form.fields[0].archived?).to eq(true)
        expect(Workspace.current.service_catalog_reference_form.fields[2].archived?).to eq(true)
      end

      it 'should archive shared fields and push to central' do
        create_shared_fields
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.inline! do
          post :archive_multiple, format: :json, params: { shared_field: { ids: [@shared_field1.id.to_s]}, workspace_id: @workspace_id, version: 'private' }
        end
        expect(response.status).to be(204)
        expect(JSON.parse(Workspace.current.service_catalog_reference_form.fields.first.field_options[:reference_attributes])['archived']).to eq(true)
      end

      it 'should archive shared fields and not allow to update' do
        create_shared_fields
        post :archive_multiple, format: :json, params: { shared_field: { ids: [@shared_field1.id.to_s, @shared_field2.id.to_s]}, workspace_id: @workspace_id, version: 'private' }
        expect(response.status).to be(204)
        put :update, format: :json, params: { workspace_id: @workspace_id, id: @shared_field1.id, label: 'test' }
        expect(response.status).to_not be(204)
      end
    end

    context 'SharedFields Private API #unarchive_multiple shared fields' do

      def wrap_cname(params)
        { shared_field: params}
      end

      before(:each) do
        stub_private_api
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        workspace_setup
        update_reference_form
      end

      def create_shared_fields
        @form.create_field type: 1001, label: 'text_field_1', required: false
        @form.create_field type: 1001, label: 'text_field_2', required: false
        @shared_field1 = @form.fields.first
        @shared_field2 = @form.fields.last
      end

      def link_shared_fields(service_item)
        field_params = { label: 'derived_field text1', type: 1001, derived: true, reference: { form_id: @form.service_form_id, field_id: @shared_field1.id } }
        service_item.create_field field_params
        field_params2 = { label: 'derived_field text2', type: 1001, derived: true, reference: { form_id: @form.service_form_id, field_id: @shared_field2.id } }
        service_item.create_field field_params2
        service_item.name = 'derived fields form upd'
        service_item.save
      end

      def archive_shared_fields
        @form.update_field @shared_field1.id, { editable: false, required: false, field_options: { **@shared_field1.field_options, archived: true }}
        @form.update_field @shared_field2.id, { field_options: { **@shared_field2.field_options, archived: true } }
      end

      it 'should return error with invalid field ids' do
        post :unarchive_multiple, format: :json, params: { shared_field: { ids: 'all'}, workspace_id: 4, version: 'private' }
        expect(response.status).to_not eql(204)
      end

      it 'should return error with invalid type of field ids' do
        post :unarchive_multiple, format: :json, params: { shared_field: { ids: [1, 2, 3, 4]}, workspace_id: 4, version: 'private' }
        expect(response.status).to_not eql(204)
      end

      it 'should not throw error with non-existing field ids' do
        create_shared_fields
        link_shared_fields(create_catalog_item)
        archive_shared_fields
        post :unarchive_multiple, format: :json, params: { shared_field: { ids: %w[3085069a-41e1-4ee3-a311-891a64c5a01f 3085069a-41e1-4ee3-a311-891a64c5a01g]}, workspace_id: @workspace_id, version: 'private' }
        expect(response.status).to be(207)
      end

      it 'should return error with unprivileged workspace_id' do
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(false)
        post :unarchive_multiple, format: :json, params: { shared_field: { ids: 'all'}, workspace_id: 4, version: 'private' }
        expect(response.status).to_not eql(204)
      end

      it 'should respond with 204 and unarchive shared_fields' do
        create_shared_fields
        link_shared_fields(create_catalog_item)
        archive_shared_fields
        post :unarchive_multiple, format: :json, params: { shared_field: { ids: [@shared_field1.id.to_s, @shared_field2.id.to_s]}, workspace_id: @workspace_id, version: 'private' }
        expect(response.status).to be(204)
        expect(Workspace.current.service_catalog_reference_form.fields[0].archived?).to eq(false)
        expect(Workspace.current.service_catalog_reference_form.fields[1].archived?).to eq(false)
      end

      it 'should respond with 207 (one field is deleted) and unarchive shared_fields' do
        create_shared_fields
        @form.delete_field @shared_field1.id
        archive_shared_fields
        post :unarchive_multiple, format: :json, params: { shared_field: { ids: [@shared_field1.id.to_s, @shared_field2.id.to_s]}, workspace_id: @workspace_id, version: 'private' }
        expect(response.status).to be(207)
        expect(Workspace.current.service_catalog_reference_form.fields[0].archived?).to eq(false)
      end

      it 'should unarchive shared fields and push to central' do
        create_shared_fields
        archive_shared_fields
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.inline! do
          post :unarchive_multiple, format: :json, params: { shared_field: { ids: [@shared_field1.id.to_s]}, workspace_id: @workspace_id, version: 'private' }
        end
        expect(response.status).to be(204)
        expect(JSON.parse(Workspace.current.service_catalog_reference_form.fields.first.field_options[:reference_attributes])['archived']).to eq(false)
      end

      it 'should unarchive shared fields and allow to update' do
        create_shared_fields
        archive_shared_fields
        post :unarchive_multiple, format: :json, params: { shared_field: { ids: [@shared_field1.id.to_s, @shared_field2.id.to_s]}, workspace_id: @workspace_id, version: 'private' }
        expect(response.status).to be(204)
        put :update, format: :json, params: { workspace_id: @workspace_id, id: @shared_field1.id, label: Faker::Name.name }
        expect(response.status).to be(202)
      end
    end

    context 'SharedFields Private API #archive a shared field' do
      before(:each) do
        stub_private_api
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        workspace_setup
        update_reference_form
      end

      def create_shared_field
        @form.create_field type: 1001, label: Faker::Name.name, required: false
        @shared_field = @form.fields.first
        @shared_field
      end

      def create_shared_field_by_type(field_type)
        @form.create_field type: field_type, label: Faker::Name.name, required: false
        @shared_field = @form.fields.first
        @shared_field
      end

      def link_shared_field(service_item)
        field_params = { label: Faker::Name.name, type: 1001, derived: true, reference: { form_id: @form.service_form_id, field_id: @shared_field.id } }
        service_item.create_field field_params
        service_item.name = Faker::Name.name
        service_item.save
      end

      it 'should return error with invalid field id' do
        post :archive, format: :json, params: { workspace_id: 4, id: 'all' }
        expect(response.status).to_not eql(200)
      end

      it 'should return error with invalid field type' do
        post :archive, format: :json, params: { workspace_id: @workspace_id, id: ['123'] }
        expect(response.status).to_not eql(200)
      end

      it 'should return error with invalid shared field id' do
        post :archive, format: :json, params: { workspace_id: 4, id: 1234 }
        expect(response.status).to_not eql(200)
      end

      it 'should return error with unprivileged workspace_id' do
        post :archive, format: :json, params: { workspace_id: 4, id: 'all' }
        expect(response.status).to_not eql(200)
      end

      it 'should respond with 200 and archive shared_field' do
        create_shared_field
        service_item = create_catalog_item
        link_shared_field(service_item)
        post :archive, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
        expect(response.status).to be(200)
        expect(parsed_response['shared_field']).to_not be(nil)
        expect(parsed_response['shared_field']['field_options']['archived']).to be_eql('true')
        expect(Workspace.current.service_catalog_reference_form.find_field_by(:id, @shared_field.id).archived?).to eq(true)
      end

      it 'should archive a RTE shared_field' do
        create_shared_field_by_type(1028)
        service_item = create_catalog_item
        link_shared_field(service_item)
        post :archive, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
        expect(response.status).to be(200)
        expect(parsed_response['shared_field']).to_not be(nil)
        expect(parsed_response['shared_field']['field_options']['archived']).to be_eql('true')
        expect(Workspace.current.service_catalog_reference_form.find_field_by(:id, @shared_field.id).archived?).to eq(true)
      end

      it 'should archive an attachment shared_field' do
        create_shared_field_by_type(1014)
        service_item = create_catalog_item
        link_shared_field(service_item)
        post :archive, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
        expect(response.status).to be(200)
        expect(parsed_response['shared_field']).to_not be(nil)
        expect(parsed_response['shared_field']['field_options']['archived']).to be_eql('true')
        expect(Workspace.current.service_catalog_reference_form.find_field_by(:id, @shared_field.id).archived?).to eq(true)
      end

      it 'should return error when shared field is already deleted' do
        create_shared_field
        service_item = create_catalog_item
        link_shared_field(service_item)
        @form.delete_field @shared_field.id
        post :archive, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
        expect(response.status).to_not be(202)
      end

      it 'should archive shared field and retain derived fields' do
        create_shared_field
        new_service_item = create_catalog_item
        link_shared_field(new_service_item)
        expect(new_service_item.fields.size).to be_eql(2)
        post :archive, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
        expect(response.status).to be(200)
        expect(Workspace.current.service_catalog_reference_form.fields[0].archived?).to eq(true)
        expect(Account.current.catalog_items.find(new_service_item.id).fields.size).to be_eql(2)
      end

      it 'should throw an error if service form update fails' do
        error_messages = {'id' => ['invalid update']}
        errors = instance_double(ActiveModel::Errors, messages: error_messages, any?: true)
        field_double = double('Field', errors: errors)
        allow_any_instance_of(ServiceCatalog::ReferenceForm).to receive(:update_field).and_return(field_double)
        create_shared_field
        service_item = create_catalog_item
        link_shared_field(service_item)
        post :archive, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
        expect(response.status).to_not be(200)
      end

      it 'should return unarchived fields with flat_visible fields' do
        @form = Workspace.current.service_catalog_reference_form
        @form.create_field type: 1003, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_nested_field, workspace_id: @workspace_id, position: 2, two_levels: true)[:field_options]
        field = @form.fields.first
        expect(@form.flat_visible_fields.size).to_not eq(0)
        field.field_options[:archived] = 'true'
        @form.save
        expect(@form.flat_visible_fields.size).to be(0)
      end
    end

    context 'SharedFields Private API #unarchive a shared field' do
      before(:each) do
        stub_private_api
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        workspace_setup
        update_reference_form
      end

      def create_shared_field
        @form.create_field type: 1001, label: Faker::Name.name, required: false
        @shared_field = @form.fields.first
        @shared_field
      end

      def create_shared_field_by_type(field_type)
        @form.create_field type: field_type, label: Faker::Name.name, required: false
        @shared_field = @form.fields.first
        @shared_field
      end

      def link_shared_field(service_item)
        field_params = { label: Faker::Name.name, type: 1001, derived: true, reference: { form_id: @form.service_form_id, field_id: @shared_field.id } }
        service_item.create_field field_params
        service_item.name = Faker::Name.name
        service_item.save
      end

      def archive_shared_field
        @shared_field.field_options[:archived] = true
        @form.save
      end

      it 'should return error with invalid field id' do
        post :unarchive, format: :json, params: { workspace_id: 4, id: 'all' }
        expect(response.status).to_not eql(200)
      end

      it 'should return error with invalid field type' do
        post :unarchive, format: :json, params: { workspace_id: @workspace_id, id: ['123'] }
        expect(response.status).to_not eql(200)
      end

      it 'should return error with invalid shared field id' do
        post :unarchive, format: :json, params: { workspace_id: 4, id: 1234 }
        expect(response.status).to_not eql(200)
      end

      it 'should return error with unprivileged workspace_id' do
        post :unarchive, format: :json, params: { workspace_id: 4, id: 'all' }
        expect(response.status).to_not eql(200)
      end

      it 'should respond with 200 and unarchive shared_field' do
        create_shared_field
        service_item = create_catalog_item
        link_shared_field(service_item)
        archive_shared_field
        post :unarchive, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
        expect(response.status).to be(200)
        expect(parsed_response['shared_field']['field_options']['archived']).to be_eql('false')
        expect(Workspace.current.service_catalog_reference_form.find_field_by(:id, @shared_field.id).archived?).to eq(false)
      end

      context 'unarchive RTE shared field' do
        it 'should unarchive a RTE shared_field' do
          create_shared_field_by_type(1028)
          service_item = create_catalog_item
          link_shared_field(service_item)
          archive_shared_field

          allow_any_instance_of(Account).to receive(:features_included?).and_call_original
          allow_any_instance_of(Account).to receive(:features_included?).with(:rte_fields).and_return(true)
          allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
          allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)

          post :unarchive, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
          expect(response.status).to eq(200)
          expect(parsed_response['shared_field']['field_options']['archived']).to be_eql('false')
        end
      end

      context '#unarchive shared field restriction' do
        let!(:rte_field) { create_shared_field_by_type(1028) }

        before do
          # 1. Mark field as archived
          archive_shared_field
          # 2. Disable RTE feature
          allow(Account.current).to receive(:features_included?).and_call_original
          allow(Account.current).to receive(:features_included?).with(:rte_fields).and_return(false)
        end

        it 'returns 400 Bad Request when unarchiving RTE field without feature' do
          post :unarchive, format: :json, params: { id: rte_field.id, workspace_id: @workspace_id }

          expect(response.status).to eq(400)
          parsed_response = JSON.parse(response.body)
          expect(parsed_response['errors'].first['code']).to eq('feature_not_supported')
          expect(parsed_response['errors'].first['message']).to eq(I18n.t('catalog.category.item.rte_field_unarchive_blocked'))
        end
      end

      it 'should unarchive an attachment shared_field' do
        create_shared_field_by_type(1014)
        service_item = create_catalog_item
        link_shared_field(service_item)
        archive_shared_field
        post :unarchive, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
        expect(response.status).to be(200)
        expect(parsed_response['shared_field']['field_options']['archived']).to be_eql('false')
        expect(Workspace.current.service_catalog_reference_form.find_field_by(:id, @shared_field.id).archived?).to eq(false)
      end

      it 'should return error when shared field is already deleted' do
        create_shared_field
        service_item = create_catalog_item
        link_shared_field(service_item)
        archive_shared_field
        @form.delete_field @shared_field.id
        post :unarchive, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
        expect(response.status).to_not be(202)
      end

      it 'should return error when shared field is already unarchived' do
        create_shared_field
        service_item = create_catalog_item
        link_shared_field(service_item)
        archive_shared_field
        post :unarchive, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
        expect(response.status).to be(200)
        post :unarchive, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
        expect(response.status).to_not be(200)
      end

      it 'should throw error if service form update fails' do
        error_messages = {'id' => ['invalid update']}
        errors = instance_double(ActiveModel::Errors, messages: error_messages, any?: true)
        field_double = double('Field', errors: errors)
        allow_any_instance_of(ServiceCatalog::ReferenceForm).to receive(:update_field).and_return(field_double)
        create_shared_field
        service_item = create_catalog_item
        link_shared_field(service_item)
        archive_shared_field
        post :unarchive, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
        expect(response.status).to_not be(200)
      end

      it 'should archive shared field and retain derived fields' do
        create_shared_field
        new_service_item = create_catalog_item
        link_shared_field(new_service_item)
        archive_shared_field
        expect(new_service_item.fields.size).to be_eql(2)
        post :unarchive, format: :json, params: { workspace_id: @workspace_id, id: @shared_field.id.to_s }
        expect(response.status).to be(200)
        expect(Workspace.current.service_catalog_reference_form.fields[0].archived?).to eq(false)
        expect(Account.current.catalog_items.find(new_service_item.id).fields.size).to be_eql(2)
      end
    end
  end

  describe 'SharedFields Private API #consolidated_forms' do
    def create_shared_field
      @form.create_field type: 1001, label: Faker::Name.name, required: false
      @form.fields.last
    end

    def link_shared_field(new_service_item, shared_field)
      field_params = { label: Faker::Name.name, type: 1001, derived: true, reference: { form_id: @form.service_form_id, field_id: shared_field.id } }
      new_service_item.create_field field_params
      new_service_item.save
    end

    it 'should return error with global workspace_id' do
      get :consolidated_forms, controller_params(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, id: '123')
      expect(response.status).to_not eql(200)
    end

    it 'should return error with unprivileged workspace_id' do
      get :consolidated_forms, controller_params(workspace_id: 4, id: '123')
      expect(response.status).to_not eql(200)
    end

    it 'should return error with invalid pagination params' do
      form_setup
      shared_field = create_shared_field
      get :consolidated_forms, controller_params(workspace_id: @workspace_id, id: shared_field.id, page: 'abc', per_page: 'def')
      expect(response.status).to_not eql(200)
    end

    it 'should return error with invalid category_id' do
      form_setup
      shared_field = create_shared_field
      get :consolidated_forms, controller_params(workspace_id: @workspace_id, id: shared_field.id, page: 1, per_page: 30, category_id: 'wewew')
      expect(response.status).to_not eql(200)
    end

    it 'should return error with invalid min length search term' do
      form_setup
      shared_field = create_shared_field
      get :consolidated_forms, controller_params(workspace_id: @workspace_id, id: shared_field.id, page: 1, per_page: 30, search_term: 'w')
      expect(response.status).to_not eql(200)
    end

    it 'should return error with invalid max length search term' do
      form_setup
      shared_field = create_shared_field
      get :consolidated_forms, controller_params(workspace_id: @workspace_id, id: shared_field.id, page: 1, per_page: 30, search_term: Faker::Lorem.characters(number: 500))
      expect(response.status).to_not eql(200)
    end

    it 'should respond with 200 and empty catalog items' do
      form_setup
      shared_field = create_shared_field
      get :consolidated_forms, controller_params(workspace_id: @workspace_id, id: shared_field.id, page: 1, per_page: 30)
      expect(response.status).to eq(200)
    end

    it 'should respond with 200, empty catalog items' do
      form_setup
      shared_field = create_shared_field
      create_catalog_category
      get :consolidated_forms, controller_params(workspace_id: @workspace_id, id: shared_field.id, page: 1, per_page: 30)
      expect(response.status).to eq(200)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['service_items'].size).to eq(0)
    end

    it 'should respond with 200 and catalog items without linked true' do
      form_setup
      shared_field = create_shared_field
      new_item = create_catalog_item
      field1_associations_mock = {"form_association_status": [{
        "derived_form_id": new_item.service_form_id,
        "associated": false
      }]}
      stub_request(:post, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{shared_field.id}/associations/status").to_return(status: 200, body: field1_associations_mock.to_json) if EnvHelper.mock_formserv?
      get :consolidated_forms, controller_params(workspace_id: @workspace_id, id: shared_field.id)
      expect(response.status).to eq(200)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['service_items'].size).to eq(1)
      expect(parsed_response['service_items'][0]['linked']).to eq(false)
    end

    it 'should respond with 200 and catalog items' do
      form_setup
      shared_field = create_shared_field
      new_item = create_catalog_item
      link_shared_field(new_item, shared_field)
      field1_associations_mock = {"form_association_status": [{
        "derived_form_id": new_item.service_form_id,
        "associated": true
      }]}
      stub_request(:post, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{shared_field.id}/associations/status").to_return(status: 200, body: field1_associations_mock.to_json) if EnvHelper.mock_formserv?
      get :consolidated_forms, controller_params(workspace_id: @workspace_id, id: shared_field.id, page: 1, per_page: 30)
      expect(response.status).to eq(200)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['service_items'].size).to eq(1)
      expect(parsed_response['service_items'][0]['linked']).to eq(true)
    end

    it 'should respond 200 for catalog items search' do
      form_setup
      shared_field = create_shared_field
      new_item = create_catalog_item
      link_shared_field(new_item, shared_field)
      field1_associations_mock = {"form_association_status": [{
        "derived_form_id": new_item.service_form_id,
        "associated": true
      }]}
      stub_request(:post, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{shared_field.id}/associations/status").to_return(status: 200, body: field1_associations_mock.to_json) if EnvHelper.mock_formserv?
      get :consolidated_forms, controller_params(workspace_id: @workspace_id, id: shared_field.id, search_term: new_item.name)
      expect(response.status).to eq(200)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['service_items'].size).to eq(1)
      expect(parsed_response['service_items'][0]['linked']).to eq(true)
    end

    it 'should respond 200, empty catalog items and categories' do
      form_setup
      shared_field = create_shared_field
      create_catalog_category
      get :consolidated_forms, controller_params(workspace_id: @workspace_id, id: shared_field.id, search_term: 'test')
      expect(response.status).to eq(200)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['service_items'].size).to eq(0)
    end

    it 'should respond 200 for catalog items filter with category_id' do
      form_setup
      shared_field = create_shared_field
      service_form_ids_association = []
      2.times do
        new_item = create_catalog_item
        service_form_ids_association << { "derived_form_id": new_item.service_form_id, "associated": true }
        link_shared_field(new_item, shared_field)
      end
      stub_request(:post, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{shared_field.id}/associations/status").to_return(status: 200, body: { data: {"form_association_status": service_form_ids_association} }.to_json) if EnvHelper.mock_formserv?
      get :consolidated_forms, controller_params(workspace_id: @workspace_id, id: shared_field.id, category_id: @category.id)
      expect(response.status).to eq(200)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['service_items'].size).to_not eq(0)
    end

    it 'should respond 200 for catalog items including drafted and filter with category_id' do
      form_setup
      shared_field = create_shared_field
      service_form_ids_association = []
      create_catalog_category
      2.times do
        new_item = create_catalog_item(@category)
        service_form_ids_association << { "derived_form_id": new_item.service_form_id, "associated": true }
        link_shared_field(new_item, shared_field)
      end
      new_category = create_service_category
      drafted_item = create_catalog_item(new_category)
      drafted_item[:visibility] = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]
      drafted_item.save
      stub_request(:post, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{shared_field.id}/associations/status").to_return(status: 200, body: { data: {"form_association_status": service_form_ids_association} }.to_json) if EnvHelper.mock_formserv?
      get :consolidated_forms, controller_params(workspace_id: @workspace_id, id: shared_field.id, category_id: @category.id)
      expect(response.status).to eq(200)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['service_items'].size).to eq(2)
      # without category_id
      get :consolidated_forms, controller_params(workspace_id: @workspace_id, id: shared_field.id)
      expect(response.status).to eq(200)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['service_items'].size).to eq(3)

    end

    it 'should respond 200 and catalog items with pagination' do
      form_setup
      shared_field = create_shared_field
      service_form_ids_association = []
      10.times do |i|
        new_item = create_catalog_item
        ((i & 1) == 0) && link_shared_field(new_item, shared_field) && service_form_ids_association << { "derived_form_id": new_item.service_form_id, "associated": true }
      end
      stub_request(:post, "#{FORMSERV_CONFIG['formserv_url']}/#{@form.service_form_id}/fields/#{shared_field.id}/associations/status").to_return(status: 200, body: { data: {"form_association_status": service_form_ids_association} }.to_json) if EnvHelper.mock_formserv?
      get :consolidated_forms, controller_params(workspace_id: @workspace_id, id: shared_field.id, page: 1, per_page: 4)
      expect(response.status).to eq(200)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['service_items'].size).to eq(4)
      first_page = parsed_response['service_items'].pluck('name')
      get :consolidated_forms, controller_params(workspace_id: @workspace_id, id: shared_field.id, page: 2, per_page: 4)
      expect(response.status).to eq(200)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['service_items'].size).to eq(4)
      second_page = parsed_response['service_items'].pluck('name')
      expect(first_page).to_not eq(second_page)
      get :consolidated_forms, controller_params(workspace_id: @workspace_id, id: shared_field.id, page: 3, per_page: 4)
      parsed_response = JSON.parse(response.body)
      expect(response.status).to eq(200)
      expect(parsed_response['service_items'].size).to eq(2)
      third_page = parsed_response['service_items'].pluck('name')
      expect(third_page).to_not eq(first_page)
      expect(third_page).to_not eq(second_page)
    end
  end

  describe 'adhoc cases' do
    describe '.set_form_fields' do

      it 'sets @form_fields to []' do
        ::LookupFields::ViewHandler.set_form_fields('any_module', 1, 1, 1)
        form_fields = ::LookupFields::ViewHandler.instance_variable_get(:@form_fields)
        expect(form_fields).to eq([])
      end
    end

    describe '#formserv_fields' do
      let(:test_host) do
        Class.new do
          include ::Catalog::FormservMethods
          attr_writer :custom_fields
          def deserialize_conditions(options); end
          def run_formserv_fields; formserv_fields; end
        end.new
      end

      context 'when a custom field is derived' do
        let(:reference_options) { { 'some_key' => 'some_value' } }
        let(:reference_hash) { { 'field_options' => reference_options } }
        let(:custom_field) do
          instance_double(
            'CustomField',
            lookup_field?: true,
            regex_validation_field?: false,
            custom_validation_field?: false,
            multi_lookup_field?: false,
            has_section?: false,
            attachment_field?: false,
            derived: true,
            field_options: {},
            reference: reference_hash,
            formula_field?: false
          )
        end

        before do
          allow(custom_field).to receive(:dig).with('field_options').and_return(custom_field.field_options)
          test_host.custom_fields = [custom_field]
        end

        it 'when field_options are not present' do
          allow(reference_hash).to receive(:dig).and_return(nil)
          expect(test_host).to receive(:deserialize_conditions)
                                 .with(custom_field)
                                 .and_return('deserialized_main_options')
                                 .ordered
          expect(test_host).not_to receive(:deserialize_conditions).with(custom_field, reference_options)
          test_host.run_formserv_fields
        end
        it 'when reference is not present' do
          allow(custom_field).to receive(:reference).and_return(nil)
          expect(test_host).to receive(:deserialize_conditions)
                                 .with(custom_field)
                                 .and_return('deserialized_main_options')
                                 .ordered
          expect(test_host).not_to receive(:deserialize_conditions).with(custom_field, reference_options)
          test_host.run_formserv_fields
        end
      end
      context 'when a custom field is not derived' do

        let(:reference_options) { { 'some_key' => 'some_value' } }
        let(:reference_hash) { { 'field_options' => reference_options } }
        let(:custom_field) do
          instance_double(
            'CustomField',
            lookup_field?: true,
            multi_lookup_field?: false,
            regex_validation_field?: false,
            custom_validation_field?: false,
            has_section?: false,
            attachment_field?: false,
            derived: false,
            field_options: {},
            reference: reference_hash,
            formula_field?: false
          )
        end

        before do
          allow(custom_field).to receive(:dig).with('field_options').and_return(custom_field.field_options)
          test_host.custom_fields = [custom_field]
        end

        it 'should not call de serialise' do
          expect(test_host).to receive(:deserialize_conditions)
                                 .with(custom_field)
                                 .and_return('deserialized_main_options')
                                 .ordered
          expect(test_host).not_to receive(:deserialize_conditions).with(custom_field, reference_options)
          test_host.run_formserv_fields
        end
      end
    end

    describe '#deserialise formserv method' do
      let(:test_host) do
        Class.new do
          include ::Catalog::FormservMethods
          attr_writer :custom_fields
          def run_deserialize_conditions(custom_field, options = nil); deserialize_conditions(custom_field, options); end
        end.new
      end
      let(:reference_options) { { 'conditions' => [] } }
      let(:normal_options) { { 'consitions' => [] } }
      let(:reference_hash) { { 'field_options' => reference_options } }
      let(:custom_field) do
        instance_double(
          'CustomField',
          lookup_field?: true,
          multi_lookup_field?: false,
          has_section?: false,
          attachment_field?: false,
          derived: true,
          field_options: normal_options,
          reference: reference_hash
        )
      end

      it 'flag enable case 1' do
        expect(reference_options).to receive(:dig)
        test_host.run_deserialize_conditions(custom_field, reference_options)
      end
      it 'flag enable case 2' do
        expect(normal_options).to receive(:dig)
        test_host.run_deserialize_conditions(custom_field)
      end
    end

    describe '#sanitize_reference_conditions' do
      let(:dummy_class) do
        Class.new do
          include ::LookupFields::FieldConstructionMethods
        end.new
      end

      subject { dummy_class.send(:sanitize_reference_conditions, field) }

      context 'when conditions is nil' do
        let(:field) do
          {
            'reference' => {
              'field_options' => {
                'conditions' => nil
              }
            }
          }
        end

        it 'does nothing' do
          expect { subject }.not_to change { field['reference']['field_options']['conditions'] }
        end
      end

      context 'when conditions is a String' do
        let(:field) do
          {
            'reference' => {
              'field_options' => {
                'conditions' => '{"agent":[]}'
              }
            }
          }
        end

        it 'does nothing' do
          expect { subject }.not_to change { field['reference']['field_options']['conditions'] }
        end
      end

      context 'when conditions is a Hash' do
        let(:conditions_hash) { { 'agent' => [{ 'name' => 'id' }] } }
        let(:field) do
          {
            'reference' => {
              'field_options' => {
                'conditions' => conditions_hash
              }
            }
          }
        end

        it 'converts conditions to JSON string' do
          subject
          expect(field['reference']['field_options']['conditions']).to eq(conditions_hash.to_json)
        end
      end

      context 'when reference or field_options is missing' do
        let(:field) { {} }

        it 'does not raise an error' do
          expect { subject }.not_to raise_error
        end
      end
    end
    describe '#validate_lookup_field_creation' do
      let(:dummy_class) do
        Class.new do
          include ::LookupFields::FieldConstructionMethods
        end.new
      end

      let(:field) do
        {
          type: 501,
          reference: reference,
          field_options: {
            conditions: '{}',
            data_source: 'some_source'
          },
          action: 'create'
        }
      end

      let(:param_obj) { { fields: [field] } }

      before do
        allow(Catalog::ItemFormField).to receive(:lookup_field_check).and_return(true)
        allow(dummy_class).to receive(:parse_conditions).and_return({})
        allow(dummy_class).to receive(:condition_whitelist).and_return(true)
      end

      context 'when shared fields are enabled and reference is present' do
        let(:account_flag) { true }
        let(:reference) { { field_options: {} } }

        it 'calls sanitize_reference_conditions' do
          expect(dummy_class).to receive(:sanitize_reference_conditions).with(field)
          dummy_class.validate_lookup_field_creation(param_obj)
        end
      end

      context 'when reference is nil' do
        let(:account_flag) { true }
        let(:reference) { nil }

        it 'does not call sanitize_reference_conditions' do
          expect(dummy_class).not_to receive(:sanitize_reference_conditions)
          dummy_class.validate_lookup_field_creation(param_obj)
        end
      end
    end

  end

  def update_reference_form
    @account = Account.current
    Workspace.current.build_service_catalog_reference_form(name: 'Service Catalog Reference Form', active: true) if Workspace.current.service_catalog_reference_form.blank?
    @form = Workspace.current.service_catalog_reference_form
    @form.save
    @form
  end

  def create_catalog_category
    @account.features.service_catalog.create
    @category = create_service_category
    @category
  end

  def form_setup
    stub_private_api
    allow(@controller).to receive(:allowed_to_access?).and_return(true)
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    workspace_setup if @workspace_id.nil?
    update_reference_form
  end

  def workspace_setup
    new_workspace = create_workspace(name: 'IT Equivalent', template_type: :it)
    new_workspace.make_current
    @workspace_id = new_workspace.display_id
    allow_any_instance_of(User).to receive(:user_workspaces_exclude_global).and_return([new_workspace])
  end

  describe '#validate_custom_validation_limit' do
    let(:limit) { Catalog::CustomValidationFieldValidator::MAX_SHARED_FIELD_CUSTOM_VALIDATION_FIELDS_LIMIT }

    it 'returns early when params have no validation_constraint' do
      allow(controller).to receive(:params).and_return(
        ActionController::Parameters.new(shared_field: { field_options: {} })
      )
      allow(controller).to receive(:cname).and_return(:shared_field)
      expect(controller).not_to receive(:render_field_error)
      controller.send(:validate_custom_validation_limit)
    end

    it 'returns early when validation_enabled count is below limit' do
      form = @ws.service_catalog_reference_form
      fields_with_validation = Array.new(2) { |i| double('Field', id: i + 1, validation_enabled?: true) }
      allow(controller).to receive(:params).and_return(
        ActionController::Parameters.new(shared_field: { field_options: { 'validation_constraint' => '> 0' } }, action: 'create')
      )
      allow(controller).to receive(:cname).and_return(:shared_field)
      controller.instance_variable_set(:@form, form)
      allow(form).to receive(:fields).and_return(fields_with_validation)
      expect(controller).not_to receive(:render_field_error)
      controller.send(:validate_custom_validation_limit)
    end

    it 'uses all form fields for create and renders error when count >= limit' do
      form = @ws.service_catalog_reference_form
      fields_at_limit = Array.new(limit) { |i| double('Field', id: i + 1, validation_enabled?: true) }
      allow(controller).to receive(:params).and_return(
        ActionController::Parameters.new(shared_field: { field_options: { 'validation_constraint' => '> 0' } }, action: 'create')
      )
      allow(controller).to receive(:cname).and_return(:shared_field)
      controller.instance_variable_set(:@form, form)
      allow(form).to receive(:fields).and_return(fields_at_limit)
      expect(controller).to receive(:render_field_error).with(
        nil,
        ErrorConstants::ERROR_MESSAGES[:max_custom_validation_limit] % { limit: limit },
        :max_custom_validation_limit
      )
      controller.send(:validate_custom_validation_limit)
    end

    it 'excludes current field for update and renders error when other fields count >= limit' do
      form = @ws.service_catalog_reference_form
      current_id = 99
      other_fields = Array.new(limit) { |i| double('Field', id: i + 1, validation_enabled?: true) }
      allow(controller).to receive(:params).and_return(
        ActionController::Parameters.new(shared_field: { field_options: { 'validation_constraint' => '> 0' } }, action: 'update', id: current_id.to_s)
      )
      allow(controller).to receive(:cname).and_return(:shared_field)
      controller.instance_variable_set(:@form, form)
      allow(form).to receive(:fields).and_return(other_fields + [double('Field', id: current_id, validation_enabled?: true)])
      expect(controller).to receive(:render_field_error).with(
        nil,
        ErrorConstants::ERROR_MESSAGES[:max_custom_validation_limit] % { limit: limit },
        :max_custom_validation_limit
      )
      controller.send(:validate_custom_validation_limit)
    end
  end

  def create_field_basic_test(field_type)
    wsp = @account.workspaces.first
    post :create, format: :json, params: construct_create_field_params(field_type: field_type, workspace_id: wsp.display_id, position: 1)
    expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    expect_create_response(field_type, wsp)
  end

  def update_field_basic_test(create_params, update_params, validate_response = true)
    post :create, format: :json, params: create_params
    expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    parsed_response = JSON.parse(response.body)
    field_id = parsed_response['shared_field']['id']
    field_type = parsed_response['shared_field']['field_type']
    update_params[:id] = field_id
    put :update, format: :json, params: update_params
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect_update_response(field_type, field_id) if validate_response
  end

  def expect_create_response(field_type, wsp)
    parsed_response = JSON.parse(response.body)
    form = wsp.service_catalog_reference_form
    field = form.find_field_by(:id, parsed_response['shared_field']['id'])
    expect(parsed_response['shared_field']['field_type']).to eq(field_type.to_s)
    expect(parsed_response).to match_json_expression(build_show_api_response(field, form.service_form_id))
  end

  def expect_update_response(field_type, field_id)
    parsed_response = JSON.parse(response.body)
    form = @ws.service_catalog_reference_form
    field = form.find_field_by(:id, field_id)
    expect(parsed_response['shared_field']['field_type']).to eq(field_type.to_s)
    expect(parsed_response).to match_json_expression(build_show_api_response(field, form.service_form_id))
  end

  def create_catalog_item(category = nil)
    @account.features.service_catalog.create
    category = create_catalog_category if category.nil?
    service_item = create_service_item_with_custom_number_field(category.id, { label: :number })
    service_item
  end
end
