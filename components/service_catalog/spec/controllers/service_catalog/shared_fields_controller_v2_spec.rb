# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe ServiceCatalog::SharedFieldsController, type: :controller, v2_controller: true do
  include SharedFieldsHelper
  include WorkspacesHelper
  include Catalog::ItemHelper

  routes { ServiceCatalog::Engine.routes }

  before do
    setup
  end

  describe 'SharedFields V2 API #create' do
    before(:each) do
      stub_public_api
      workspace_setup if @workspace_id.nil?
      update_reference_form if @form.nil?
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow(@controller).to receive(:allowed_to_access?).and_return(true)
    end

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
      post :create, format: :json, params: construct_create_field_params(field_type: :custom_date_time, workspace_id: @workspace_id, position: 1, date_only: true)
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      parsed_response = JSON.parse(response.body)
      field = @form.find_field_by(:id, parsed_response['shared_field']['id'])
      expect(parsed_response['shared_field']['field_type']).to eq('custom_date_time')
      expect(parsed_response['shared_field']['field_options']['date_only'].to_bool).to eq(true)
      expect(parsed_response).to match_json_expression(build_show_api_response(field, @form.service_form_id))
    end

    it 'should create a date time shared field' do
      post :create, format: :json, params: construct_create_field_params(field_type: :custom_date_time, workspace_id: @workspace_id, position: 1)
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      parsed_response = JSON.parse(response.body)
      field = @form.find_field_by(:id, parsed_response['shared_field']['id'])
      expect(parsed_response['shared_field']['field_type']).to eq('custom_date_time')
      expect(parsed_response['shared_field']['field_options']['date_only'].to_bool).to eq(false)
      expect(parsed_response).to match_json_expression(build_show_api_response(field, @form.service_form_id))
    end

    it 'should create a content shared field' do
      label = '&lt;b&gt;Sample&lt;/b&gt; &lt;i&gt;Description&lt;/i&gt; &lt;u&gt;HTML&lt;/u&gt;'
      content_name = Faker::Lorem.sentence(word_count: 2)
      post :create, format: :json, params: construct_create_field_params(field_type: :custom_static_rich_text, workspace_id: @workspace_id, position: 1, label: label, content_name: content_name)
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      parsed_response = JSON.parse(response.body)
      field = @form.find_field_by(:id, parsed_response['shared_field']['id'])
      expect(parsed_response['shared_field']['field_type']).to eq('custom_static_rich_text')
      expect(parsed_response['shared_field']['field_options']['content_name']).to eq(content_name)
      expect(parsed_response['shared_field']['label']).to eq(CGI.unescapeHTML(label))
      expect(parsed_response).to match_json_expression(build_show_api_response(field, @form.service_form_id))
    end

    it 'should create a single dropdown shared field' do
      create_field_basic_test(:custom_dropdown)
    end

    it 'should create a multi dropdown shared field' do
      params = construct_create_field_params(field_type: :custom_multi_select_dropdown, workspace_id: @workspace_id, position: 1)
      post :create, format: :json, params: params
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      expect(parsed_response['shared_field']['choices'].size).to eql(params[:choices].size)
    end

    it 'should not create a single lookup shared field' do
      post :create, format: :json, params: construct_create_field_params(field_type: :custom_lookup_bigint, workspace_id: @workspace_id, position: 1)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['errors'][0]['field']).to eql('field_type')
    end

    it 'should not create a multi lookup shared field' do
      post :create, format: :json, params: construct_create_field_params(field_type: :custom_multi_lookup, workspace_id: @workspace_id, position: 1)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['errors'][0]['field']).to eql('field_type')
    end

    it 'should not create a nested shared field' do
      params = construct_create_field_params(field_type: :custom_nested_field, position: 1, workspace_id: @workspace_id)
      post :create, format: :json, params: params
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['errors'][0]['message']).to eql('Unexpected/invalid field in request')
      expect(parsed_response['errors'][0]['field']).to eql('fields')
    end

    it 'should not create a nested shared field without fields and with dependent true' do
      params = construct_create_field_params(field_type: :custom_nested_field, position: 1, workspace_id: @workspace_id)
      params.delete(:fields)
      post :create, format: :json, params: params
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['errors'][0]['field']).to eql('field_options')
    end

    it 'should throw bad request when global workspace is used for field create' do
      post :create, format: :json, params: construct_create_field_params(field_type: :custom_big_number, workspace_id: 1, position: 1)
      expect(response).to_not have_http_status(201)
    end

    it 'should throw 404 when form is not present for workspace' do
      allow_any_instance_of(Workspace).to receive(:service_catalog_reference_form).and_return(nil)
      post :create, format: :json, params: construct_create_field_params(field_type: :custom_big_number, workspace_id: @workspace_id, position: 1)
      expect(response).to have_http_status(404)
    end

    it 'should throw bad request when field limit is reached' do
      allow_any_instance_of(ServiceCatalog::ReferenceForm).to receive(:fields).and_return(Array.new(100) { double('Field', deleted: false) })
      post :create, format: :json, params: construct_create_field_params(field_type: :custom_big_number, workspace_id: @workspace_id, position: 1)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['errors'].first['message']).to eq(ErrorConstants::ERROR_MESSAGES[:max_field_limit].to_s)
    end

    it 'should throw bad request when field with existing label is created' do
      label = "dup-label-#{SecureRandom.hex(8)}"
      post :create, format: :json, params: construct_create_field_params(field_type: :custom_big_number, workspace_id: @workspace_id, position: 1, label: label)
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      post :create, format: :json, params: construct_create_field_params(field_type: :custom_big_number, workspace_id: @workspace_id, position: 1, label: label)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['errors'].first['message']).to eq(ErrorConstants::ERROR_MESSAGES[:duplicate_field_label].to_s)
    end

    it 'should throw bad request when field with invalid label is created' do
      post :create, format: :json, params: construct_create_field_params(field_type: :custom_big_number, workspace_id: @workspace_id, position: 1, label: [1, 2])
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end

    context 'Create RTE and attachment shared fields' do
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
    end

    context 'Validations' do
      context 'Label' do
        it 'label nil' do
          params = construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, version: 'v2')
          params[:label] = nil
          post :create, format: :json, params: params
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'label too small' do
          params = construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, version: 'v2')
          params[:label] = ''
          post :create, format: :json, params: params
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'label too long' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, label: Faker::Lorem.sentence(word_count: 45), version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'label number' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, label: 123, version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'label for content field more than 255 less than 2000' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_static_rich_text, workspace_id: @workspace_id, label: Faker::Lorem.characters(number: 1990), version: 'v2')
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'label for content field more than 2000' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_static_rich_text, workspace_id: @workspace_id, label: Faker::Lorem.characters(number: 2002), version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end

        # This test will not work as expected since populate_meta_data gets called before the validation kicks in, and since
        # content_name is nil. it will call gsub on content name an throw an error inside.
        # it 'content field without content name' do
        #   params = construct_create_field_params(field_type: :custom_static_rich_text, workspace_id: @workspace_id, label: Faker::Lorem.characters(number: 10), version: 'v2')
        #   params[:field_options].delete(:content_name)
        #   post :create, format: :json, params: params
        #   expect(response).to have_http_status(400)
        # end
      end

      context 'Placeholder' do
        it 'should throw bad request when field with invalid placeholder is added to the datefield' do
          ws = @account.workspaces.first
          params = construct_create_field_params(field_type: :custom_date_time, workspace_id: @workspace_id, position: 1, date_only: true)
          params[:placeholder] = 'test'
          post :create, format: :json, params: params
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(parsed_response['errors'][0]['message']).to eq(I18n.t('reference_form.validation.invalid_placeholder'))
        end
        it 'placeholder number' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, placeholder: 123, version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'field_options' do
        it 'should not throw 500 when field_options is not present' do
          params = construct_create_field_params(field_type: :custom_dropdown, workspace_id: @workspace_id, position: 1, version: 'v2')
          params.delete(:field_options)
          post :create, format: :json, params: params
          expect(response).to_not have_http_status(500)
        end
      end

      context 'Position' do
        it 'position string' do
          params = construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, version: 'v2')
          params[:position] = '123'
          post :create, format: :json, params: params
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'position zero' do
          params = construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, version: 'v2')
          params[:position] = 0
          post :create, format: :json, params: params
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'Fields' do
        it 'fields array having nil' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, fields: [nil, {}], version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'Choices' do
        it 'should not create a single dropdown shared field with invalid position datatype' do
          create_params = construct_create_field_params(field_type: :custom_dropdown, workspace_id: @workspace_id, position: 1, version: 'v2')
          create_params.delete(:placeholder)
          create_params[:choices][0][:position] = '1'
          post :create, format: :json, params: create_params
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'choices array having empty' do
          params = construct_create_field_params(field_type: :custom_dropdown, workspace_id: @workspace_id, version: 'v2')
          params[:choices] = []
          post :create, format: :json, params: params
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'choices array with postion removed empty' do
          params = construct_create_field_params(field_type: :custom_dropdown, workspace_id: @workspace_id, version: 'v2')
          params[:choices][0].delete(:position)
          post :create, format: :json, params: params
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'choices array with postion is string' do
          params = construct_create_field_params(field_type: :custom_dropdown, workspace_id: @workspace_id, version: 'v2')
          params[:choices][0][:position] = '1'
          post :create, format: :json, params: params
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'choices array having nil' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_dropdown, workspace_id: @workspace_id, choices: [nil, {}], version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'Field Type' do
        it 'field type as nil' do
          params = construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, version: 'v2')
          params[:field_type] = nil
          post :create, format: :json, params: params
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'field type random not in CUSTOM_FIELD_TYPES' do
          post :create, format: :json, params: construct_create_field_params(field_type: 'hashtag', workspace_id: @workspace_id, version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'field type should not be there on update' do
          params = construct_create_field_params(field_type: :custom_big_number, workspace_id: @workspace_id, position: 1)
          post :create, format: :json, params: params
          params[:id] = @form.fields.first.id
          params[:field_type] = :custom_number
          put :update, format: :json, params: params
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'Visible in portal' do
        it 'as nil' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, visible_in_portal: nil, version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'visible_in_portal' do
        it 'as nil' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, visible_in_portal: nil, version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'as string' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, visible_in_portal: '123', version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'as number' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, visible_in_portal: 123, version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'displayed_to_requester' do
        it 'as string' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, displayed_to_requester: '123', version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'as number' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, displayed_to_requester: 123, version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'requester_can_edit' do
        it 'as string' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, requester_can_edit: '123', version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'as number' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, requester_can_edit: 123, version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'visible_in_agent_portal' do
        it 'as string' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, visible_in_agent_portal: '123', version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'as number' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, visible_in_agent_portal: 123, version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'visible_in_public' do
        it 'as string' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, visible_in_public: '123', version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'as number' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, visible_in_public: 123, version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'required_for_create' do
        it 'as string' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, required_for_create: '123', version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'as number' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, required_for_create: 123, version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'required_for_closure' do
        it 'as string' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, required_for_closure: '123', version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'as number' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, required_for_closure: 123, version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'dependent' do
        it 'as string' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, dependent: '123', version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'as number' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, dependent: 123, version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'date_only' do
        it 'as string' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, date_only: '123', version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
        it 'as number' do
          post :create, format: :json, params: construct_create_field_params(field_type: :custom_number, workspace_id: @workspace_id, date_only: 123, version: 'v2')
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'allowed_file_types' do
        it 'as string' do
          params = construct_create_field_params(field_type: :custom_attachment, workspace_id: @workspace_id, position: 1, version: 'v2')
          params[:field_options][:allowed_file_types] = 'pdf, docx'
          post :create, format: :json, params: params
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'max_attachment_limit' do
        it 'greater than maximum attachment limit' do
          params = construct_create_field_params(field_type: :custom_attachment, workspace_id: @workspace_id, position: 1, version: 'v2')
          params[:field_options][:max_attachment_limit] = 20
          post :create, format: :json, params: params
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end
    end
  end

  describe 'SharedFields V2 API #update' do
    before(:each) do
      stub_public_api
      workspace_setup if @workspace_id.nil?
      update_reference_form if @form.nil?
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow(@controller).to receive(:allowed_to_access?).and_return(true)
    end
    it 'should update a number shared field' do
      create_params = construct_create_field_params(field_type: :custom_big_number, position: 1, workspace_id: @workspace_id, version: 'v2')
      update_params = construct_update_field_params(field_type: :custom_big_number, placeholder: 'edited_placeholder', position: 1, workspace_id: @workspace_id, version: 'v2')
      update_field_basic_test(create_params, update_params)
    end

    it 'should update a decimal shared field' do
      create_params = construct_create_field_params(field_type: :custom_decimal, workspace_id: @workspace_id, position: 1, version: 'v2')
      update_params = construct_update_field_params(field_type: :custom_decimal, workspace_id: @workspace_id, placeholder: 'edited_placeholder', version: 'v2')
      update_field_basic_test(create_params, update_params)
    end

    it 'should update a text shared field' do
      create_params = construct_create_field_params(field_type: :custom_text, workspace_id: @workspace_id, position: 1, version: 'v2')
      update_params = construct_update_field_params(field_type: :custom_text, workspace_id: @workspace_id, placeholder: 'edited_placeholder', version: 'v2')
      update_field_basic_test(create_params, update_params)
    end

    it 'should update a paragraph shared field' do
      create_params = construct_create_field_params(field_type: :custom_paragraph, workspace_id: @workspace_id, position: 1, version: 'v2')
      update_params = construct_update_field_params(field_type: :custom_paragraph, workspace_id: @workspace_id, placeholder: 'edited_placeholder', version: 'v2')
      update_field_basic_test(create_params, update_params)
    end

    it 'should update a checkbox shared field' do
      create_params = construct_create_field_params(field_type: :custom_checkbox, workspace_id: @workspace_id, position: 1, version: 'v2')
      update_params = construct_update_field_params(field_type: :custom_checkbox, workspace_id: @workspace_id, version: 'v2')
      update_field_basic_test(create_params, update_params)
    end

    it 'should update a url shared field' do
      create_params = construct_create_field_params(field_type: :custom_url, workspace_id: @workspace_id, position: 1, version: 'v2')
      update_params = construct_update_field_params(field_type: :custom_url, workspace_id: @workspace_id, placeholder: 'edited_placeholder', version: 'v2')
      update_field_basic_test(create_params, update_params)
    end

    it 'should update a single dropdown shared field' do
      create_params = construct_create_field_params(field_type: :custom_dropdown, workspace_id: @workspace_id, position: 1, version: 'v2')
      update_params = construct_update_field_params(field_type: :custom_dropdown, workspace_id: @workspace_id, version: 'v2')
      update_field_basic_test(create_params, update_params)
    end

    it 'should update a multi dropdown shared field' do
      create_params = construct_create_field_params(field_type: :custom_multi_select_dropdown, workspace_id: @workspace_id, position: 1, version: 'v2')
      update_params = construct_update_field_params(field_type: :custom_multi_select_dropdown, workspace_id: @workspace_id, version: 'v2')
      update_field_basic_test(create_params, update_params, false)
    end

    it 'should throw bad request when field is updated and formserv throws error' do
      label = Faker::Lorem.sentence(word_count: 2)
      post :create, format: :json, params: construct_create_field_params(field_type: :custom_big_number, workspace_id: @workspace_id, position: 1, label: label, version: 'v2')
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      parsed_response = JSON.parse(response.body)
      error_messages = {'id' => ['invalid update']}
      errors = instance_double(ActiveModel::Errors, messages: error_messages, any?: true, none?: false)
      field_double = double('Field', errors: errors)
      allow_any_instance_of(ServiceCatalog::ReferenceForm).to receive(:update_field).and_return(field_double)
      update_params = construct_update_field_params(field_type: :custom_big_number, workspace_id: @workspace_id, position: 1)
      update_params[:id] = parsed_response['shared_field']['id']
      put :update, format: :json, params: update_params
      parsed_response = JSON.parse(response.body)
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors'].first['message']).to eq('A field with same name already exists.')
    end

    it 'should throw 404 when form is not present for workspace' do
      allow_any_instance_of(Workspace).to receive(:service_catalog_reference_form).and_return(nil)
      update_params = construct_update_field_params(field_type: :custom_big_number, workspace_id: @workspace_id, position: 1)
      update_params[:id] = 'rand_id_for_test'
      put :update, format: :json, params: update_params
      expect(response).to have_http_status(404)
    end

    it 'should throw 404 when field is not found' do
      update_params = construct_update_field_params(field_type: :custom_big_number, workspace_id: @workspace_id, position: 1)
      update_params[:id] = 'rand_id_for_test'
      put :update, format: :json, params: update_params
      expect(response).to have_http_status(404)
    end

    context 'Update RTE and attachment shared fields' do
      before do
        Account.current.features.rte_fields.create
        Account.current.features.formula_attachment_fields.create
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
        allow(ReferenceForm::ServiceObjects::ValidateField).to receive(:field_limit_reached?).and_return(false)
      end

      it 'should update a RTE shared field' do
        create_params = construct_create_field_params(field_type: :custom_rich_text, workspace_id: @workspace_id, position: 1, version: 'v2')
        update_params = construct_update_field_params(field_type: :custom_rich_text, field_options: { prepopulation_value: '{{requester.location_name}}' },  workspace_id: @workspace_id, version: 'v2')
        update_field_basic_test(create_params, update_params)
      end

      it 'should update a attachment shared field' do
        create_params = construct_create_field_params(field_type: :custom_attachment, workspace_id: @workspace_id, position: 1, version: 'v2')
        update_params = construct_update_field_params(field_type: :custom_attachment, field_options: { max_attachment_limit: 5 }, workspace_id: @workspace_id, version: 'v2')
        update_field_basic_test(create_params, update_params)
      end
    end
  end

  describe 'SharedFields V2 API #show' do
    before(:each) do
      stub_public_api
      workspace_setup if @workspace_id.nil?
      update_reference_form if @form.nil?
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow(@controller).to receive(:allowed_to_access?).and_return(true)
    end

    it 'should show a number shared field' do
      label = Faker::Lorem.sentence(word_count: 2)
      post :create, format: :json, params: construct_create_field_params(field_type: :custom_big_number, workspace_id: @workspace_id, position: 1, label: label, version: 'v2')
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      parsed_response = JSON.parse(response.body)
      get :show, format: :json, params: { workspace_id: @workspace_id, id: parsed_response['shared_field']['id'], version: 'v2' }
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect_create_response(parsed_response['shared_field']['field_type'], Workspace.current)
    end

    it 'should not show a number shared field if it is soft deleted' do
      label = Faker::Lorem.sentence(word_count: 2)
      post :create, format: :json, params: construct_create_field_params(field_type: :custom_big_number, workspace_id: @workspace_id, position: 1, label: label, version: 'v2')
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      parsed_response = JSON.parse(response.body)
      Workspace.current.service_catalog_reference_form.update_field parsed_response['shared_field']['id'], { deleted: true }
      get :show, format: :json, params: { workspace_id: @workspace_id, id: parsed_response['shared_field']['id'] }
      expect(response).to have_http_status(404)
    end
  end

  describe 'SharedFields V2 API #index' do
    before(:each) do
      stub_public_api
      allow(@controller).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      workspace_setup if @workspace_id.nil?
    end

    def add_shared_fields
      @form.create_field type: 1024, label: Faker::Name.name, required: false, field_options: { content_name: Faker::Lorem.sentence(word_count: 8) }
      @form.create_field type: 1003, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_dropdown)[:field_options]
      @form.create_field type: 1003, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_multi_select_dropdown, workspace_id: @workspace_id, position: 1)[:field_options]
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
      allow(@controller).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(false)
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
      expect(parsed_response['shared_fields'].size).to eq(10)
    end

    it 'should respond with 200 and shared_fields with order_by and order_type' do
      update_reference_form
      add_shared_fields
      get :index, controller_params(workspace_id: @workspace_id, order_by: 'label', order_type: 'asc' )
      expect(response.status).to eq(200)
      expect(parsed_response['shared_fields'].size).to eq(10)
    end

    it 'should respond with 200 and shared_fields when filter is archived' do
      update_reference_form
      add_shared_fields
      @form.update_field @form.fields.first.id, { field_options: { archived: true }}
      get :index, controller_params(workspace_id: @workspace_id, filter: 'archived', order_by: 'label', order_type: 'asc' )
      expect(response.status).to eq(200)
      expect(parsed_response['shared_fields'].size).to eq(1)
    end

    it 'should respond with 200 and shared_fields when filter is active' do
      update_reference_form
      add_shared_fields
      @form.update_field @form.fields.first.id, { field_options: { archived: true }}
      get :index, controller_params(workspace_id: @workspace_id, filter: 'active', order_by: 'label', order_type: 'asc' )
      expect(response.status).to eq(200)
      expect(parsed_response['shared_fields'].size).to eq(9)
    end

    it 'should respond with 200 and shared_fields when order_by label and order_type asc' do
      update_reference_form
      add_shared_fields
      get :index, controller_params(workspace_id: @workspace_id, order_by: 'label', order_type: 'asc' )
      expect(response.status).to eq(200)
      expect(parsed_response['shared_fields'].size).to eq(10)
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
      expect(parsed_response['shared_fields'].size).to eq(10)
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
      expect(parsed_response['shared_fields'].size).to eq(10)
      actual_order = parsed_response['shared_fields'].pluck('translated_field_type')
      expected_order = @form.fields.map(&:translated_field_type).map(&:to_s)
      expected_order = expected_order.sort
      expect(actual_order).to eq(expected_order)
    end

    it 'should respond with 200 and shared_fields when order_by field_type and order_type desc' do
      update_reference_form
      add_shared_fields
      get :index, controller_params(workspace_id: @workspace_id, order_by: 'field_type', order_type: 'desc', version: 'v2')
      expect(response.status).to eq(200)
      expect(parsed_response['shared_fields'].size).to eq(10)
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

  describe 'SharedFields V2 API #destroy' do

    before(:each) do
      stub_public_api
      allow(@controller).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      workspace_setup if @workspace_id.nil?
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
      delete :destroy, controller_params(workspace_id: 4, id: 'all', version: 'v2')
      expect(response.status).to_not eql(204)
    end

    it 'should return error with invalid param type' do
      delete :destroy, controller_params(workspace_id: @workspace_id, id: ['123'], version: 'v2')
      expect(response.status).to_not eql(204)
    end

    it 'should return error with invalid shared field id' do
      delete :destroy, controller_params(workspace_id: 4, id: 1234, version: 'v2')
      expect(response.status).to_not eql(204)
    end

    it 'should return error with unprivileged workspace_id' do
      delete :destroy, controller_params(workspace_id: 4, id: 'all', version: 'v2')
      expect(response.status).to_not eql(204)
    end

    it 'should respond with 200 and delete shared_field' do
      create_shared_field
      service_item = create_catalog_item
      link_shared_field(service_item)
      delete :destroy, controller_params(workspace_id: @workspace_id, id: @shared_field.id.to_s, version: 'v2')
      expect(response.status).to be(204)
    end

    it 'should respond with 204 and enqueued' do
      create_shared_field
      service_item = create_catalog_item
      link_shared_field(service_item)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        expect(Sidekiq::Queues.jobs_by_queue['bulk_actions'].size).to be_eql(0)
        delete :destroy, controller_params(workspace_id: @workspace_id, id: @shared_field.id.to_s, version: 'v2')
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
        delete :destroy, controller_params(workspace_id: @workspace_id, id: @shared_field.id.to_s, version: 'v2')
      end
      expect(response.status).to be(204)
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
        delete :destroy, controller_params(workspace_id: @workspace_id, id: @shared_field.id.to_s, version: 'v2')
      end
      expect(response.status).to be(204)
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
        delete :destroy, controller_params(workspace_id: @workspace_id, id: @shared_field.id.to_s, version: 'v2')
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
        delete :destroy, controller_params(workspace_id: @workspace_id, id: @shared_field.id.to_s, version: 'v2')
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
        delete :destroy, controller_params(workspace_id: @workspace_id, id: @shared_field.id.to_s, version: 'v2')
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
        delete :destroy, controller_params(workspace_id: @workspace_id, id: @shared_field.id.to_s, version: 'v2')
      end
      expect(response.status).to be(204)
    end

    it 'should return error when shared field is already deleted' do
      create_shared_field
      service_item = create_catalog_item
      link_shared_field(service_item)
      @form.delete_field @shared_field.id
      delete :destroy, controller_params(workspace_id: @workspace_id, id: @shared_field.id.to_s, version: 'v2')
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
        delete :destroy, controller_params(workspace_id: @workspace_id, id: @shared_field.id.to_s, version: 'v2')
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
        delete :destroy, controller_params(workspace_id: @workspace_id, id: @shared_field.id.to_s, version: 'v2')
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
        delete :destroy, controller_params(workspace_id: @workspace_id, id: @shared_field.id.to_s, version: 'v2')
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
        delete :destroy, controller_params(workspace_id: @workspace_id, id: @shared_field.id.to_s, version: 'v2')
      end
      expect(response.status).to be(204)
    end
  end

  def create_catalog_category
    @account.features.service_catalog.create
    @category = create_service_category
    @category
  end

  def create_catalog_item
    create_catalog_category if @category.nil?
    new_service_item = create_service_item_with_custom_number_field(@category.id, { label: :number })
    new_service_item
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

  def update_reference_form
    @account = Account.current
    Workspace.current.build_service_catalog_reference_form(name: 'Service Catalog Reference Form', active: true) if Workspace.current.service_catalog_reference_form.blank?
    @form = Workspace.current.service_catalog_reference_form
    @form.save
    @form
  end

  def create_field_basic_test(field_type)
    post :create, format: :json, params: construct_create_field_params(field_type: field_type, workspace_id: @workspace_id, position: 1, version: 'v2')
    expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    expect_create_response(field_type, Workspace.find_by(display_id: @workspace_id))
  end

  def update_field_basic_test(create_params, update_params, validate_response = true)
    post :create, format: :json, params: create_params
    expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    parsed_response = JSON.parse(response.body)
    field_id = parsed_response['shared_field']['id']
    field_type = parsed_response['shared_field']['field_type']
    update_params[:id] = field_id
    put :update, format: :json, params: update_params
    expect(response).to have_http_status(202)
    expect_update_response(field_type, field_id) if validate_response
  end

  def expect_create_response(field_type, wsp)
    parsed_response = JSON.parse(response.body)
    field = wsp.service_catalog_reference_form.find_field_by(:id, parsed_response['shared_field']['id'])
    expect(parsed_response['shared_field']['field_type']).to eq(field_type.to_s)
    expect(parsed_response).to match_json_expression(build_show_api_response(field, @form.service_form_id))
  end

  def expect_update_response(field_type, field_id)
    parsed_response = JSON.parse(response.body)
    field = @form.find_field_by(:id, field_id)
    expect(parsed_response['shared_field']['field_type']).to eq(field_type.to_s)
    expect(parsed_response).to match_json_expression(build_show_api_response(field, @form.service_form_id))
  end
end
