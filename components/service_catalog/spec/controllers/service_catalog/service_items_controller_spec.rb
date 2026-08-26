# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe ServiceCatalog::ServiceItemsController, type: :controller, v2_controller: true do
  routes { ServiceCatalog::Engine.routes }
  include Catalog::ItemHelper
  include WorkspacesHelper
  include SharedFieldsHelper
  include ClientHelper

  before do
    setup
  end

  let(:category) { create_service_category }
  let(:requester_groups) { @account.requester_groups.ids.take(2).sort }
  let(:agent_groups) { @account.groups.first.id }

  # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/AbcSize, MCop/CopDisableFinder
  def construct_service_item(category_id, options = {})
    {
      service_item:{
        name: options[:name] || Faker::Lorem.characters(number: 30),
        description: options[:description] || Faker::Lorem.paragraph(sentence_count: 3),
        short_description: options[:short_description] || Faker::Lorem.sentence(word_count: 3),
        category_id: category_id,
        visibility: options[:visibility] || Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft],
        cost: options.fetch(:cost) { Faker::Number.number(digits: 6).to_i },
        cost_visibility: options[:cost_visibility] || true,
        delivery_time: options[:delivery_time] || 12,
        delivery_time_visibility: options[:delivery_time_visibility] || true,
        group_visibility: options[:group_visibility] || Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level],
        requester_group_visibilities: options[:requester_group_visibilities] || { group_id: [requester_groups] },
        agent_group_visibility: options[:agent_group_visibility] || WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level],
        agent_group_visibilities: options[:agent_group_visibilities] || { group_id: [agent_groups] },
        custom_fields: options[:custom_fields] || [construct_custom_field({field_type: :custom_text})]
      }
    }.tap do |payload|
      payload[:workspace_id] = options[:workspace_id] if options[:workspace_id]
      payload[:service_item][:applicable_to_workspace_ids] = options[:applicable_to_workspace_ids] if options[:applicable_to_workspace_ids]
    end
  end

  def construct_custom_field(options = {})
    options[:label] ||= Faker::Lorem.characters(number: 30)
    options[:placeholder] ||= ''
    options[:required] = true unless options.key?(:required)
    options[:visible] = true
    options[:id] = options[:generate_id] ? generate_form_id : nil
    options[:choices] ||= []
    options[:action] ||= 'create'
    options[:field_type] ||= 'custom_text'
    options[:field_options] ||= {}
    options[:field_options][:visible_in_portal] ||= true
    options[:field_options][:content_name] ||= ''
    options
  end

  def fields_limit(type, limit)
    item_fields = []
    limit += 1
    (1..limit).each do |num_field|
      field_options = {content_name: "CF_#{num_field}" } if type == :custom_static_rich_text
      item_fields.push(construct_custom_field({field_type: type, label: "CF_#{num_field}", field_options: field_options || {} }))
    end
    item_fields
  end
  # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/AbcSize, MCop/CopDisableFinder

  describe 'Service item #create' do
    context 'Item should be created successfully' do
      it 'should create service item' do
        post :create, format: :json, params: construct_service_item(category.id)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should create an item with custom fields' do
        post :create, format: :json, params: construct_service_item(category.id)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should create a service item with static rich text custom field' do
        custom_field_construct = {
          field_type: 'custom_static_rich_text',
          label: '<h1>ABC</h1>',
          field_options: { content_name: Faker::Lorem.characters(number: 6) }
        }
        post :create, format: :json, params: construct_service_item(category.id, { custom_fields: [custom_field_construct] })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should create item with group visibility at group level' do
        requester_group_ids = @account.requester_groups.ids.take(2).sort
        construct_grp_visibilities = construct_service_item(category.id, { group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level] })
        construct_grp_visibilities[:service_item][:requester_group_visibilities] = { group_id: requester_group_ids }
        post :create, format: :json, params: construct_grp_visibilities
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should create a service item with agent group visibility for all_agents' do
        post :create, format: :json, params: construct_service_item(category.id, { agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:all_agents] })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should validate custom field position' do
        custom_fields = []
        5.times do
          custom_fields << construct_custom_field
        end
        post :create, format: :json, params: construct_service_item(category.id, { custom_fields: custom_fields })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['service_item']['custom_fields'].first['position']).to eq(1)
        expect(JSON.parse(response.body)['service_item']['custom_fields'].last['position']).to eq(5)
      end

      it 'should create sevice item with custom dropdown' do
        dropdown_field = construct_custom_field({ choices: [{ value: 'choice 1' }, { value: 'choice 2' }, { value: 'choice 3' }], field_type: :custom_dropdown })
        post :create, format: :json, params: construct_service_item(category.id, { custom_fields: [dropdown_field] })
        expect(response).to have_http_status(:ok)
      end

      it 'should create service item when user has edit_service_catalog privilege' do
        allow_any_instance_of(User).to receive(:privilege?).with(:edit_service_catalog, nil, {options: {workspace_id: nil, account_level_access: false}}).and_return(true)
        post :create, format: :json, params: construct_service_item(category.id)
        expect(response).to have_http_status(:ok)
        allow_any_instance_of(User).to receive(:privilege?).with(:edit_service_catalog, nil, {options: {workspace_id: nil, account_level_access: false}}).and_call_original
      end

      it 'should create a service item with custom fields in primary workspace' do
        post :create, format: :json, params: construct_service_item(category.id)
        expect(response.status).to eq(200)

      end

      it 'should create a service item with agent workspace visibilities' do
        construct_workspace_visibilities = construct_service_item(category.id, { agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:workspace_level] })
        construct_workspace_visibilities[:service_item][:agent_workspace_visibilities] = { workspace_ids: Account.current.workspaces_from_cache_by_display_ids.keys }
        post :create, format: :json, params: construct_workspace_visibilities
        expect(response.status).to eq(200)

      end

      it 'should create a service item with custom date time fields' do
        date_time_custom_fields = construct_custom_field({field_type: 'custom_date_time'})
        post :create, format: :json, params: construct_service_item(category.id, {custom_fields: [date_time_custom_fields]})
        expect(response.status).to eq(200)

      end

      it 'should create a service item when the workspace is in draft state and visibility is draft' do
        workspace = @account.workspaces.create({ name: Faker::Lorem.characters(number: 5), account_id: @account.id, state: Workspace::WORKSPACE_STATE[:draft], template_type: Workspace::TEMPLATE_TYPE[:it]}).make_current
        item_fields = construct_service_item(create_service_category(nil, workspace_id: workspace.display_id).id, { workspace_id: workspace.display_id })
        post :create, format: :json, params: item_fields
        expect(response.status).to eq(200)

      end

      it 'should call service_catalog_engine.url_for' do # Added for Line coverage, No explicit GET API is defined.
        expect(controller).to receive_message_chain(:service_catalog_engine, :url_for).with(only_path: false)
        controller.send(:engine_url_for)
      end

      context '#shared_field' do
        before do
          workspace_setup if @workspace_id.nil?
          update_reference_form if @form.nil?
          @user2 = add_new_user(@account)
          @rg = @account.requester_groups.create(name: 'Test Requester Group', filter_data: {match_type: 'all', filters: [] })
          @rg.requesters << @user2
          @category = create_catalog_category
          allow_any_instance_of(User).to receive(:privilege?).with(:edit_service_catalog, nil, {options: {workspace_id: @workspace_id, account_level_access: false}}).and_return(true)
          @form.create_field type: 1024, label: Faker::Name.name, required: false, field_options: { active: true, content_name: Faker::Name.name }
          custom_drop_down_params = construct_create_field_params(field_type: :custom_dropdown)
          @form.create_field custom_drop_down_params
          multi_drop_down_params = construct_create_field_params(field_type: :custom_multi_select_dropdown, workspace_id: @workspace_id, position: 1)
          @form.create_field multi_drop_down_params
          @form.create_field type: 1008, label: Faker::Name.name, required: false
          @form.create_field type: 1019, label: Faker::Name.name, required: false
          @form.create_field type: 1007, label: Faker::Name.name, required: false
          @form.create_field type: 1021, label: Faker::Name.name, required: false
          @form.create_field type: 1001, label: Faker::Name.name, required: false
          @form.create_field type: 1010, label: Faker::Name.name, required: false
          @form.create_field type: 1009, label: Faker::Name.name, required: false
        end

        context 'reference hash validations' do
          it 'should throw an with invalid reference field' do
            custom_fields_arr = []
            custom_fields_arr << construct_custom_field({ choices: [{ value: 'choice 1' }, { value: 'choice 2' }, { value: 'choice 3' }], field_type: :custom_dropdown })
            custom_fields_arr << { reference: [ {test: 'dfdfd'} ]}
            service_item_params = construct_service_item(@category.id, { custom_fields: custom_fields_arr, requester_group_visibilities: { group_id: [@rg.id]} })
            service_item_params[:workspace_id] = @workspace_id
            post :create, format: :json, params: service_item_params
            expect(response.status).to eq(400)
            expect(parsed_response['errors'][0]['message']).to eq(I18n.t('catalog.category.item.invalid_reference_type'))
          end

          it 'should throw an with invalid reference field extra keys' do
            custom_fields_arr = []
            custom_fields_arr << construct_custom_field({ choices: [{ value: 'choice 1' }, { value: 'choice 2' }, { value: 'choice 3' }], field_type: :custom_dropdown })
            custom_fields_arr << { reference: { field_id: 'dfdf', field_type: 'adfdf'}}
            service_item_params = construct_service_item(@category.id, { custom_fields: custom_fields_arr, requester_group_visibilities: { group_id: [@rg.id]} })
            service_item_params[:workspace_id] = @workspace_id
            post :create, format: :json, params: service_item_params
            expect(response.status).to eq(400)
            expect(parsed_response['errors'][0]['message']).to eq(I18n.t('catalog.category.item.invalid_reference_object_keys', keys: 'field_type'))
          end

          it 'should throw an with invalid reference field' do
            custom_fields_arr = []
            custom_fields_arr << construct_custom_field({ choices: [{ value: 'choice 1' }, { value: 'choice 2' }, { value: 'choice 3' }], field_type: :custom_dropdown })
            custom_fields_arr << { reference: { field_id: 1224444 }}
            service_item_params = construct_service_item(@category.id, { custom_fields: custom_fields_arr, requester_group_visibilities: { group_id: [@rg.id]} })
            service_item_params[:workspace_id] = @workspace_id
            post :create, format: :json, params: service_item_params
            expect(response.status).to eq(400)
            expect(parsed_response['errors'][0]['message']).to eq(I18n.t('catalog.category.item.invalid_reference_field_id'))
          end

          it 'should throw an with invalid reference form id' do
            custom_fields_arr = []
            custom_fields_arr << construct_custom_field({ choices: [{ value: 'choice 1' }, { value: 'choice 2' }, { value: 'choice 3' }], field_type: :custom_dropdown })
            custom_fields_arr << { reference: { field_id: @form.fields.first.id, form_id: 121112 }}
            service_item_params = construct_service_item(@category.id, { custom_fields: custom_fields_arr, requester_group_visibilities: { group_id: [@rg.id]} })
            service_item_params[:workspace_id] = @workspace_id
            post :create, format: :json, params: service_item_params
            expect(response.status).to eq(400)
            expect(parsed_response['errors'][0]['message']).to eq(I18n.t('catalog.category.item.invalid_reference_form_id'))
          end
        end

        context 'valid use cases' do
          it 'should create a service item with all shared fields type' do
            custom_fields_arr = []
            custom_fields_arr << construct_custom_field({ choices: [{ value: 'choice 1' }, { value: 'choice 2' }, { value: 'choice 3' }], field_type: :custom_dropdown })
            @form.fields.each { |field| custom_fields_arr << { reference: { field_id: field.id }} }
            service_item_params = construct_service_item(@category.id, { custom_fields: custom_fields_arr, requester_group_visibilities: { group_id: [@rg.id]} })
            service_item_params[:workspace_id] = @workspace_id
            post :create, format: :json, params: service_item_params
            expect(response).to have_http_status(:ok)
          end
        end
      end
    end

    context 'When Service Item are created with invalid case' do
      it 'should throw error when item with same name is created' do
        first_category = create_service_item(category.id)
        post :create, format: :json, params: construct_service_item(category.id, {name: first_category.name})
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors'][0]['message']).to eq(I18n.t('automations.duplicate_title'))
      end

      it 'should thrown error when mandatory fields are not present' do
        fields = { service_item: { name: nil, description: nil, short_description: nil, category_id: nil}}
        catalog_item_validation = ServiceCatalog::ServiceItemValidation.new(fields)
        expect(catalog_item_validation.valid?(:create)).to eq(false)
        catalog_item_validation.errors.each do |error|
          expect(error.type).to eq(:blank).or(eq(:missing_field))
        end
      end

      it 'should throw error when an item is created with more than 50 content field' do
        fields_with_limit = fields_limit(:custom_static_rich_text, Catalog::ItemFormField::STATIC_RICH_TEXT_FIELD_LIMIT)
        post :create, format: :json, params: construct_service_item(category.id, { custom_fields: fields_with_limit })
        expect(response.status).to eq(400)
        expect(JSON.parse(response.body)['message']).to eq(I18n.t('catalog.category.item.custom_fields.max_limit_reached', field_name: 'CF_51'))
      end

      it 'should throw error when an custom field is created with more than records limit' do
        fields_with_limit = fields_limit(:custom_multi_select_dropdown, Catalog::ItemFormField::MULTISELECT_FIELD_LIMIT)
        post :create, format: :json, params: construct_service_item(category.id, { custom_fields: fields_with_limit })
        expect(response.status).to eq(400)
        expect(JSON.parse(response.body)['message']).to eq(I18n.t('catalog.category.item.custom_fields.max_limit_reached', field_name: 'CF_21'))
      end

      it 'should return 400 bad request if the catalog category ID is invalid' do
        post :create, format: :json, params: construct_service_item(Account.current.catalog_categories.last.id + 1)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors'].first['message']).to eq('Invalid category id')
      end

      it 'should return 403 status code when created with invalid user privilege' do
        allow(controller).to receive(:esm_allowed?).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:edit_service_catalog, nil, {options: {workspace_id: nil, account_level_access: false}}).and_return(false)
        post :create, format: :json, params: construct_service_item(category.id)
        expect(response).to have_http_status(403)
        expect(JSON.parse(response.body)['message']).to eq(ErrorConstants::ERROR_MESSAGES[:access_denied])
        allow_any_instance_of(User).to receive(:privilege?).with(:edit_service_catalog, nil, {options: {workspace_id: nil, account_level_access: false}}).and_call_original
      end

      it 'should raise content_desc_limit error when length > 2000' do
        custom_field_construct = {
          field_type: 'custom_static_rich_text',
          label: Faker::Lorem.characters(number: 3000),
          field_options: { content_name: Faker::Lorem.characters(number: 6) }
        }
        post :create, format: :json, params: construct_service_item(category.id, { custom_fields: [custom_field_construct] })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['message']).to eq(I18n.t('catalog.category.item.custom_fields.desc_content_limit', field_name: custom_field_construct.dig(:field_options, :content_name)))
      end

      it 'should return 400 when invalid requester group IDs are provided' do
        requester_group_ids = [@account.requester_groups.last.id + 1]
        construct_grp_visibilities = construct_service_item(category.id, { group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level] })
        construct_grp_visibilities[:service_item][:requester_group_visibilities] = { group_id: requester_group_ids }
        post :create, format: :json, params: construct_grp_visibilities
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to be_present
      end

      it 'should raise an error when trying to create a custom fields with the same label' do
        label = Faker::Lorem.characters(number: 30)
        first_field = construct_custom_field({field_type: :custom_text, label: label})
        second_field = construct_custom_field({field_type: :custom_text, label: label})
        post :create, format: :json, params: construct_service_item(category.id, {custom_fields: [first_field, second_field] })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expected_response = JSON.parse(response.body)['message'].include?(I18n.t('catalog.category.item.custom_fields.name_taken', field_name: label))
        expect(expected_response).to be true
      end

      it 'should raise an error when trying to create a custom field with invalid field type' do
        label_one = Faker::Lorem.characters(number: 30)
        first_field = construct_custom_field({field_type: :custom_text, label: label_one})
        label_two = Faker::Lorem.characters(number: 30)
        second_field = construct_custom_field({field_type: :custom_number, label: label_two})
        post :create, format: :json, params: construct_service_item(category.id, {custom_fields: [first_field, second_field] })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expected_response = JSON.parse(response.body)['errors'].first['message'].include?("Custom field #{label_two} is not a valid field type")
        expect(expected_response).to be true
      end

      it 'should return 400 if displayed_to_requester is false and requester_can_edit is true' do
        custom_field = construct_custom_field({
          field_type: :custom_text,
          label: Faker::Lorem.characters(number: 30),
          field_options: {
            displayed_to_requester: false,
            requester_can_edit: true
          }
        })
        post :create, format: :json, params: construct_service_item(category.id, { custom_fields: [custom_field] })
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('displayed_to_requester', :boolean_true)])
      end

      it 'should return an error when creating a service item with empty agent workspace visibilities ids' do
        construct_workspace_visibilities = construct_service_item(category.id, { agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:workspace_level] })
        construct_workspace_visibilities[:service_item][:agent_workspace_visibilities] = { workspace_ids: [] }
        post :create, format: :json, params: construct_workspace_visibilities
        expect(response.status).to eq(400)
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('workspace_ids', I18n.t('js_translations.workspace.validation.invalid_workspace_id'))])

      end

      it 'should return an error when creating a service item with empty agent group visibilities ids' do
        construct_grp_visibilities = construct_service_item(category.id, { agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level] })
        construct_grp_visibilities[:service_item][:agent_group_visibilities] = { group_id: [] }
        post :create, format: :json, params: construct_grp_visibilities
        expect(response.status).to eq(400)
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('agent_group_visibilities', 'Invalid group_id')])

      end

      it 'should return an error message for invalid workspace id' do
        field = construct_service_item(category.id)
        field[:workspace_id] = 9999
        post :create, format: :json, params: field
        expect(JSON.parse(response.body)['message']).to eq(ErrorConstants::ERROR_MESSAGES[:access_denied])

      end

      it 'should raise error when workspace_id is global ws id' do
        item_fields = construct_service_item(create_service_category(nil, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).id, {visibility: 2, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})
        post :create, format: :json, params: item_fields
        expect(response.status).to eq(400)
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('workspace_id', I18n.t('js_translations.workspace.validation.invalid_workspace_id'))])

      end
    end

    context 'prepopulate validation for custom fields' do

      it 'should create text custom fields with prepopulation_value' do
        custom_field1 = construct_custom_field({
                                                field_type: :custom_text,
                                                label: Faker::Lorem.characters(number: 30),
                                                field_options: {
                                                  displayed_to_requester: true,
                                                  requester_can_edit: true,
                                                  prepopulation_value: '{{requester.first_name}}'
                                                }
                                              })
        post :create, format: :json, params: construct_service_item(category.id, { custom_fields: [custom_field1] })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should not create non text/para custom fields with prepopulation_value' do
        custom_field = construct_custom_field({
                                                field_type: :custom_date,
                                                label: Faker::Lorem.characters(number: 30),
                                                field_options: {
                                                  displayed_to_requester: false,
                                                  requester_can_edit: true,
                                                  prepopulation_value: '{{requester.first_name}}'
                                                }
                                              })
        post :create, format: :json, params: construct_service_item(category.id, { custom_fields: [custom_field] })
        expect(response).to have_http_status(:bad_request)
      end
    end

    context 'New SR fields - Rich Text Editor, Attachment, Formula Fields' do
      before do
        @account.features.rte_fields.create
        @account.features.formula_attachment_fields.create
        @account.enable_itsm_sr_new_fields!
        @account.enable_support_v2
      end

      after do
        @account.features.rte_fields.destroy
        @account.features.formula_attachment_fields.destroy
        @account.clear_itsm_sr_new_fields!
        @account.disable_support_v2
      end

      it 'should create rte field with prepopulation_value' do
        custom_rte_field = construct_custom_field({
                                                    field_type: :custom_rich_text,
                                                    label: Faker::Lorem.characters(number: 30),
                                                    field_options: {
                                                      placeholder: Faker::Lorem.characters(number: 20),
                                                      requester_can_edit: true,
                                                      displayed_to_requester: true,
                                                      prepopulation_value: '{{requester.job_title}}'
                                                    }
                                                  })
        post :create, format: :json, params: construct_service_item(category.id, {custom_fields: [custom_rte_field]})
        expect(response).to have_http_status(:success)
      end

      it 'should create an attachment field with maximum max_attachment_limit' do
        custom_at_field = construct_custom_field({
                                                   field_type: :custom_attachment,
                                                   label: "AT-#{SecureRandom.hex(8)}",
                                                   field_options: {
                                                     requester_can_edit: true,
                                                     displayed_to_requester: true,
                                                     max_attachment_limit: 10,
                                                     allowed_file_types: []
                                                   }
                                                 })
        post :create, format: :json, params: construct_service_item(category.id, {custom_fields: [custom_at_field]})
        expect(response).to have_http_status(:success)
      end

      it 'should create an attachment field with specific file types' do
        custom_at_field = construct_custom_field({
                                                   field_type: :custom_attachment,
                                                   label: Faker::Lorem.characters(number: 30),
                                                   field_options: {
                                                     requester_can_edit: true,
                                                     displayed_to_requester: true,
                                                     max_attachment_limit: 3,
                                                     allowed_file_types: %w[.pdf .docx]
                                                   }
                                                 })
        post :create, format: :json, params: construct_service_item(category.id, {custom_fields: [custom_at_field]})
        expect(response).to have_http_status(:success)
      end

      it 'should create an attachment field with any file type' do
        custom_at_field = construct_custom_field({
                                                   field_type: :custom_attachment,
                                                   label: Faker::Lorem.characters(number: 30),
                                                   field_options: {
                                                     requester_can_edit: true,
                                                     displayed_to_requester: true,
                                                     max_attachment_limit: 10,
                                                     allowed_file_types: []
                                                   }
                                                 })
        post :create, format: :json, params: construct_service_item(category.id, {custom_fields: [custom_at_field]})
        expect(response).to have_http_status(:success)
      end

      it 'should create an attachment with sanitized file types' do
        custom_at_field = construct_custom_field({
                                                   field_type: :custom_attachment,
                                                   label: Faker::Lorem.characters(number: 30),
                                                   field_options: {
                                                     requester_can_edit: true,
                                                     displayed_to_requester: true,
                                                     max_attachment_limit: 10,
                                                     allowed_file_types: %w[ [ PDF , doc]]
                                                   }
                                                 })
        post :create, format: :json, params: construct_service_item(category.id, {custom_fields: [custom_at_field]})
        expect(response).to have_http_status(:success)
      end

      it 'should not create field with invalid field type' do
        invalid_custom_field = construct_custom_field({
                                                        field_type: 'invalid_type',
                                                        field_options: {
                                                          requester_can_edit: true,
                                                          displayed_to_requester: true,
                                                          max_attachment_limit: 10,
                                                          allowed_file_types: %w[ [ PDF , doc, .xls]]
                                                        }
                                                      })
        post :create, format: :json, params: construct_service_item(category.id, {custom_fields: [invalid_custom_field]})
        expect(response).to have_http_status(:bad_request)
      end

      it 'should not create an attachment field with prepopulation_value' do
        custom_field = construct_custom_field({
                                                field_type: :custom_attachment,
                                                label: Faker::Lorem.characters(number: 30),
                                                field_options: {
                                                  displayed_to_requester: false,
                                                  requester_can_edit: true,
                                                  prepopulation_value: '{{requester.first_name}}'
                                                }
                                              })
        post :create, format: :json, params: construct_service_item(category.id, { custom_fields: [custom_field] })
        expect(response).to have_http_status(:bad_request)
      end

      it 'should not create rte field when feature is disabled' do
        @account.features.rte_fields.destroy
        custom_rte_field = construct_custom_field({
                                                    field_type: :custom_rich_text,
                                                    label: Faker::Lorem.characters(number: 30),
                                                    field_options: {
                                                      placeholder: Faker::Lorem.characters(number: 20),
                                                      requester_can_edit: true,
                                                      displayed_to_requester: true,
                                                      prepopulation_value: '{{requester.job_title}}'
                                                    }
                                                  })
        post :create, format: :json, params: construct_service_item(category.id, {custom_fields: [custom_rte_field]})
        expect(response).to have_http_status(:bad_request)
      end

      it 'should not create attachment field when feature is disabled' do
        @account.features.formula_attachment_fields.destroy
        custom_at_field = construct_custom_field({
                                                    field_type: :custom_attachment,
                                                    label: Faker::Lorem.characters(number: 30),
                                                    field_options: {
                                                      placeholder: Faker::Lorem.characters(number: 20),
                                                      requester_can_edit: true,
                                                      displayed_to_requester: true,
                                                      max_attachment_limit: 5
                                                    }
                                                  })
        post :create, format: :json, params: construct_service_item(category.id, {custom_fields: [custom_at_field]})
        expect(response).to have_http_status(:bad_request)
      end

      it 'should not create attachment field when max_attachment_limit exceeds the limit' do
        custom_at_field = construct_custom_field({
                                                    field_type: :custom_attachment,
                                                    label: Faker::Lorem.characters(number: 30),
                                                    field_options: {
                                                      placeholder: Faker::Lorem.characters(number: 20),
                                                      requester_can_edit: true,
                                                      displayed_to_requester: true,
                                                      max_attachment_limit: 11
                                                    }
                                                  })
        post :create, format: :json, params: construct_service_item(category.id, {custom_fields: [custom_at_field]})
        expect(response).to have_http_status(:bad_request)
      end

      it 'should not create attachment field when invalid value for allowed_file_types' do
        custom_at_field = construct_custom_field({
                                                   field_type: :custom_attachment,
                                                   label: Faker::Lorem.characters(number: 30),
                                                   field_options: {
                                                     placeholder: Faker::Lorem.characters(number: 20),
                                                     requester_can_edit: true,
                                                     displayed_to_requester: true,
                                                     allowed_file_types: '.pdf'
                                                   }
                                                 })
        post :create, format: :json, params: construct_service_item(category.id, {custom_fields: [custom_at_field]})
        expect(response).to have_http_status(:bad_request)
      end

      describe 'ServiceCatalog::ServiceObjects::ServiceItem#parse_fields' do
        describe 'sanitize_help_text call for formula fields' do
          let(:service_params) { { 'action' => 'create' } }
          let(:service_object) do
            obj = ServiceCatalog::ServiceObjects::ServiceItem.allocate
            obj.instance_variable_set(:@params, service_params)
            obj
          end

          before do
            # Mock methods that parse_fields calls
            allow(service_object).to receive(:sanitize_attachment_types)
            allow(service_object).to receive(:set_position)
            allow(service_object).to receive(:shared_field_referenced?).and_return(false)
            allow(service_object).to receive(:attachment_field?).and_return(false)
          end

          it 'sanitizes help_text for formula fields' do
            field = {
              field_type: :custom_text,
              'field_options' => {
                'formula' => 'true',
                'help_text' => +'<script>alert(0)</script>Safe text'
              },
              choices: nil,
              'id' => '123'
            }

            service_object.send(:parse_fields, field)

            # Verify the help_text was sanitized (HTML tags removed)
            expect(field['field_options']['help_text']).to eq('alert(0)Safe text')
          end

          it 'does not sanitize help_text for non-formula fields' do
            field = {
              field_type: :custom_text,
              'field_options' => { 'help_text' => '<b>Bold text</b>' },
              choices: nil,
              'id' => '123'
            }

            service_object.send(:parse_fields, field)

            # Verify help_text was NOT touched (still has HTML)
            expect(field['field_options']['help_text']).to eq('<b>Bold text</b>')
          end

          it 'handles formula fields without help_text gracefully' do
            field = {
              field_type: :custom_text,
              'field_options' => { 'formula' => 'true' },
              choices: nil,
              'id' => '123'
            }

            expect do
              service_object.send(:parse_fields, field)
            end.not_to raise_error
          end

          it 'handles formula fields with nil help_text gracefully' do
            field = {
              field_type: :custom_text,
              'field_options' => { 'formula' => 'true', 'help_text' => nil },
              choices: nil,
              'id' => '123'
            }

            expect do
              service_object.send(:parse_fields, field)
            end.not_to raise_error

            expect(field['field_options']['help_text']).to be_nil
          end

          it 'handles formula fields with empty help_text gracefully' do
            field = {
              field_type: :custom_text,
              'field_options' => { 'formula' => 'true', 'help_text' => '' },
              choices: nil,
              'id' => '123'
            }

            expect do
              service_object.send(:parse_fields, field)
            end.not_to raise_error

            expect(field['field_options']['help_text']).to eq('')
          end
        end
      end
    end
  end

  describe 'Service item #update' do
    before do
      workspace_setup if @workspace_id.nil?
      update_reference_form if @form.nil?
    end

    before(:each) do
      stub_public_api
      allow(@controller).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    end

    def construct_service_item_fields(service_item)
      fields = service_item.fields.as_json
      fields.each do |field|
        field['field_type'] = ServiceCatalog::ReferenceForm::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[field['type']] if field['type'].present?
      end
      fields
    end

    def requester_group_values(service_item, options = {})
      {
        group_visibility: options[:group_visibility] || service_item[:group_visibility] || Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level],
        requester_group_visibilities: options[:requester_group_visibilities] || service_item[:requester_group_visibilities] || { group_id: [requester_groups] },
      }
    end

    def agent_group_values(service_item, options = {})
      {
        agent_group_visibility: options[:agent_group_visibility] || service_item[:agent_group_visibility] || WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level],
        agent_group_visibilities: options[:agent_group_visibilities] || service_item[:agent_group_visibilities] || { group_id: [agent_groups] },
      }
    end

    def cost_values(service_item, options = {})
      {
        cost: service_item[:cost] || Faker::Number.number(digits: 6).to_i,
        cost_visibility: options[:cost_visibility] || service_item[:cost_visibility] || true,
      }
    end

    def construct_visibility_values(service_item, options = {})
      {
        visibility: options[:visibility] || service_item[:visibility] || Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft],
        delivery_time: options[:delivery_time] || service_item[:delivery_time] || 12,
        delivery_time_visibility: options[:delivery_time_visibility] || service_item[:delivery_time_visibility] || true,
      }
    end

    def construct_base_values(service_item, options = {})
      {
        name: options[:name] || service_item[:name] || Faker::Lorem.characters(number: 30),
        description: options[:description] || service_item[:description] || Faker::Lorem.paragraph(sentence_count: 3),
        short_description: options[:short_description] || service_item[:short_description] || Faker::Lorem.sentence(word_count: 3),
      }
    end

    def construct_service_item_update(category, service_item, options = {})
      custom_fields = (options[:custom_fields] || construct_service_item_fields(service_item)).map do |field|
          field.is_a?(Hash) ? field.except(:type, 'type') : field
        end
      payload = {
        service_item:{
          **construct_base_values(service_item, options),
          **agent_group_values(service_item, options),
          **requester_group_values(service_item, options),
          **construct_visibility_values(service_item, options),
          **cost_values(service_item, options),
          category_id: category.id,
          custom_fields: custom_fields
        },
        workspace_id: options[:workspace_id] || @workspace_id || category.workspace_id,
        id: service_item.display_id,
        version: 'v2'
      }
      return payload
    end

    context 'Service Item #Update V2' do
      it 'should update service item without custom fields' do
        new_category = create_catalog_category
        service_item = create_service_item(new_category.id)
        put :update, format: :json, params: { **construct_service_item_update(new_category, service_item), id: service_item.id, workspace_id: @workspace_id }
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should update a service item with all shared fields type' do
        workspace_setup if @workspace_id.nil?
        update_reference_form if @form.nil?
        new_category = create_catalog_category
        service_item = create_service_item(new_category.id)
        @form.create_field type: 1024, label: Faker::Name.name, required: false, field_options: { active: true, content_name: Faker::Name.name }
        custom_drop_down_params = construct_create_field_params(field_type: :custom_dropdown)
        @form.create_field custom_drop_down_params
        multi_drop_down_params = construct_create_field_params(field_type: :custom_multi_select_dropdown, workspace_id: @workspace_id, position: 1)
        @form.create_field multi_drop_down_params
        @form.create_field type: 1008, label: Faker::Name.name, required: false
        @form.create_field type: 1019, label: Faker::Name.name, required: false
        @form.create_field type: 1007, label: Faker::Name.name, required: false
        @form.create_field type: 1021, label: Faker::Name.name, required: false
        @form.create_field type: 1001, label: Faker::Name.name, required: false
        @form.create_field type: 1010, label: Faker::Name.name, required: false
        @form.create_field type: 1009, label: Faker::Name.name, required: false
        shared_fields_obj = []
        @form.fields.each { |field| shared_fields_obj << { reference: { field_id: field.id }} }
        service_item_params = construct_service_item_update(new_category, service_item)
        service_item_params[:custom_fields] = shared_fields_obj
        put :update, format: :json, params: service_item_params
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should update a service item with static rich text custom field' do
        custom_field_construct = {
          field_type: 'custom_static_rich_text',
          label: '<h1>ABC</h1>',
          field_options: { content_name: Faker::Lorem.characters(number: 6) }
        }
        new_category = create_catalog_category
        service_item = create_service_item(new_category.id)
        params = construct_service_item_update(new_category, service_item)
        params[:service_item][:custom_fields].push(custom_field_construct)
        put :update, format: :json, params: { **params, id: service_item.id, workspace_id: @workspace_id }
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should update item with group visibility at group level' do
        requester_group_ids = @account.requester_groups.ids.take(2).sort
        new_category = create_catalog_category
        service_item = create_service_item(new_category.id)
        params = construct_service_item_update(new_category, service_item)
        params[:service_item][:group_visibility] = Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level]
        params[:service_item][:requester_group_visibilities] = { group_id: requester_group_ids }
        put :update, format: :json, params: { **params, id: service_item.id, workspace_id: @workspace_id }
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should update a service item with agent group visibility for all_agents' do
        new_category = create_catalog_category
        service_item = create_service_item(new_category.id)
        params = construct_service_item_update(new_category, service_item)
        params[:service_item][:agent_group_visibility] = WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:all_agents]
        put :update, format: :json, params: { **params, id: service_item.id, workspace_id: @workspace_id }
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should validate custom field position' do
        custom_fields = []
        5.times do
          custom_fields << construct_custom_field
        end
        new_category = create_catalog_category
        service_item = create_service_item(new_category.id)
        params = construct_service_item_update(new_category, service_item)
        params[:service_item][:custom_fields] = custom_fields
        put :update, format: :json, params: { **params, id: service_item.id, workspace_id: @workspace_id }
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['service_item']['custom_fields'].first['position']).to eq(1)
        expect(JSON.parse(response.body)['service_item']['custom_fields'].last['position']).to eq(5)
      end

      it 'should update sevice item with custom dropdown' do
        new_category = create_catalog_category
        service_item = create_service_item(new_category.id)
        params = construct_service_item_update(new_category, service_item)
        params[:service_item][:custom_fields].push(construct_custom_field({ choices: [{ value: 'choice 1' }, { value: 'choice 2' }, { value: 'choice 3' }], field_type: :custom_dropdown }))
        put :update, format: :json, params: { **params, id: service_item.id, workspace_id: @workspace_id }
        expect(response).to have_http_status(:ok)
      end

      it 'should create a service item with agent workspace visibilities' do
        new_category = create_catalog_category
        service_item = create_service_item(new_category.id)
        params = construct_service_item_update(new_category, service_item)
        params[:service_item][:agent_group_visibility] = WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:workspace_level]
        params[:service_item][:agent_workspace_visibilities] = { workspace_ids: Account.current.workspaces_from_cache_by_display_ids.keys }
        put :update, format: :json, params: { **params, id: service_item.id, workspace_id: @workspace_id }
        expect(response.status).to eq(200)
      end

      it 'should update a service item with text shared field' do
        shared_field = create_shared_field
        new_category = create_catalog_category
        service_item = create_service_item(new_category.id)
        params = construct_service_item(new_category.id)
        params[:service_item][:custom_fields] = [custom_field_with_shared_field(shared_field)]
        params[:service_item][:name] = Faker::Lorem.characters(number: 30)
        put :update, format: :json, params: { **params, id: service_item.display_id, workspace_id: @workspace_id }
        expect(response.status).to eq(200)
      end

      it 'should update a service item with dropdown shared field' do
        shared_field = create_shared_field(1003)
        new_category = create_catalog_category
        service_item = create_service_item(new_category.id)
        params = construct_service_item_update(new_category, service_item)
        params[:service_item][:custom_fields] = [custom_field_with_shared_field(shared_field)]
        put :update, format: :json, params: { **params, id: service_item.display_id, workspace_id: @workspace_id }
        expect(response.status).to eq(200)
      end

      it 'should update a service item when the workspace is in draft state and visibility is draft' do
        workspace = @account.workspaces.create({ name: Faker::Lorem.characters(number: 5), account_id: @account.id, state: Workspace::WORKSPACE_STATE[:draft], template_type: Workspace::TEMPLATE_TYPE[:it]}).make_current
        @workspace_id = workspace.display_id
        new_category = create_catalog_category
        service_item = create_service_item(new_category.id)
        params = construct_service_item_update(new_category, service_item)
        put :update, format: :json, params: { **params, id: service_item.display_id, workspace_id: @workspace_id }
        expect(response.status).to eq(200)
      end

      context 'New SR fields - Rich Text Editor, Attachment and Formula fields' do
        before do
          @account.features.rte_fields.create
          @account.features.formula_attachment_fields.create
          @account.enable_itsm_sr_new_fields!
          @account.enable_support_v2
        end

        after do
          @account.features.rte_fields.destroy
          @account.features.formula_attachment_fields.destroy
          @account.clear_itsm_sr_new_fields!
          @account.disable_support_v2
        end

        it 'should successfully archive formula field' do
          new_category = create_catalog_category
          service_item = create_service_item_with_formula_field(new_category.id)

          fields = construct_service_item_fields(service_item)
          formula_field = fields.find { |f| f['field_options']['formula'] == 'true' }
          formula_field['field_options']['archived'] = 'true'
          formula_field['action'] = 'update'

          put :update, format: :json, params: construct_service_item_update(new_category, service_item, { custom_fields: fields })
          expect(response).to have_http_status(:ok)
        end
      end
    end

    context 'When Service Item is updated with invalid case' do
      it 'should throw an error when trying to update a deleted item' do
        new_category = create_catalog_category
        service_item = create_service_item_with_2_multiselect_dropdown_field(new_category.id)
        service_item.destroy
        put :update, format: :json, params: construct_service_item_update(new_category, service_item)
        expect(response).to_not have_http_status(200)
      end

      it 'should throw an error when trying to update an item with invalid workspace id' do
        new_category = create_catalog_category
        service_item = create_service_item_with_2_multiselect_dropdown_field(new_category.id)
        service_item_upd_params = construct_service_item_update(new_category, service_item)
        service_item_upd_params.delete(:workspace_id)
        service_item_upd_params[:service_item][:workspace_id] = 0
        put :update, format: :json, params: service_item_upd_params
        expect(response).to_not have_http_status(200)
      end

      it 'should throw error when item with same name is updated' do
        new_category = create_catalog_category
        service_item2 = create_service_item(new_category.id)
        service_item = create_service_item(new_category.id)
        params = construct_service_item_update(new_category, service_item)
        params[:service_item][:name] = service_item2.name
        put :update, format: :json, params: params
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors'][0]['message']).to eq(I18n.t('automations.duplicate_title'))
      end

      it 'should thrown error when mandatory fields are not present' do
        new_category = create_catalog_category
        service_item = create_service_item(new_category.id)
        params = construct_service_item_update(new_category, service_item)
        params[:service_item][:name] = nil
        params[:service_item][:description] = nil
        params[:service_item][:short_description] = nil
        params[:service_item][:category_id] = nil
        put :update, format: :json, params: params
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should throw error when an item is updated with more than 50 content field' do
        fields_with_limit = fields_limit(:custom_static_rich_text, Catalog::ItemFormField::STATIC_RICH_TEXT_FIELD_LIMIT)
        new_category = create_catalog_category
        service_item = create_service_item(new_category.id)
        params = construct_service_item_update(new_category, service_item)
        params[:service_item][:custom_fields] = fields_with_limit
        put :update, format: :json, params: params
        expect(response.status).to eq(400)
        expect(JSON.parse(response.body)['message']).to eq(I18n.t('catalog.category.item.custom_fields.max_limit_reached', field_name: 'CF_51'))
      end

      it 'should throw error when an custom field is created with more than records limit' do
        fields_with_limit = fields_limit(:custom_multi_select_dropdown, Catalog::ItemFormField::MULTISELECT_FIELD_LIMIT)
        new_category = create_catalog_category
        service_item = create_service_item(new_category.id)
        params = construct_service_item_update(new_category, service_item)
        params[:service_item][:custom_fields] = fields_with_limit
        put :update, format: :json, params: params
        expect(response.status).to eq(400)
        expect(JSON.parse(response.body)['message']).to eq(I18n.t('catalog.category.item.custom_fields.max_limit_reached', field_name: 'CF_21'))
      end

      it 'should return 400 bad request if the catalog category ID is invalid' do
        new_category = create_catalog_category
        service_item = create_service_item(new_category.id)
        params = construct_service_item_update(new_category, service_item)
        params[:service_item][:category_id] = Account.current.catalog_categories.last.id + 1
        put :update, format: :json, params: params
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors'].first['message']).to eq('Invalid category id')
      end

      it 'should raise content_desc_limit error when length > 2000' do
        custom_field_construct = {
          field_type: 'custom_static_rich_text',
          label: Faker::Lorem.characters(number: 3000),
          field_options: { content_name: Faker::Lorem.characters(number: 6) }
        }
        new_category = create_catalog_category
        service_item = create_service_item(new_category.id)
        params = construct_service_item_update(new_category, service_item)
        params[:service_item][:custom_fields] = [custom_field_construct]
        put :update, format: :json, params: params
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['message']).to eq(I18n.t('catalog.category.item.custom_fields.desc_content_limit', field_name: custom_field_construct.dig(:field_options, :content_name)))
      end

      it 'should return 400 when invalid requester group IDs are provided' do
        new_category = create_catalog_category
        service_item = create_service_item(new_category.id)
        params = construct_service_item_update(new_category, service_item)
        params[:service_item][:group_visibility] = Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level]
        params[:service_item][:requester_group_visibilities] = { group_id: [] }
        put :update, format: :json, params: params
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to be_present
      end

      it 'should raise an error when trying to create a custom fields with the same label' do
        label = Faker::Lorem.characters(number: 30)
        first_field = construct_custom_field({field_type: :custom_text, label: label})
        second_field = construct_custom_field({field_type: :custom_text, label: label})
        new_category = create_catalog_category
        service_item = create_service_item(new_category.id)
        params = construct_service_item_update(new_category, service_item)
        params[:service_item][:custom_fields] = [first_field, second_field]
        put :update, format: :json, params: params
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expected_response = JSON.parse(response.body)['message'].include?(I18n.t('catalog.category.item.custom_fields.name_taken', field_name: label))
        expect(expected_response).to be true
      end

      it 'should raise an error when trying to create a custom field with invalid field type' do
        label_one = Faker::Lorem.characters(number: 30)
        first_field = construct_custom_field({field_type: :custom_text, label: label_one})
        label_two = Faker::Lorem.characters(number: 30)
        second_field = construct_custom_field({field_type: :custom_number, label: label_two})
        new_category = create_catalog_category
        service_item = create_service_item(new_category.id)
        params = construct_service_item_update(new_category, service_item)
        params[:service_item][:custom_fields] = [first_field, second_field]
        put :update, format: :json, params: params
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expected_response = JSON.parse(response.body)['errors'].first['message'].include?("Custom field #{label_two} is not a valid field type")
        expect(expected_response).to be true
      end

      it 'should return 400 if displayed_to_requester is false and requester_can_edit is true' do
        custom_field = construct_custom_field({
          field_type: :custom_text,
          label: Faker::Lorem.characters(number: 30),
          field_options: {
            displayed_to_requester: false,
            requester_can_edit: true
          }
        })
        new_category = create_catalog_category
        service_item = create_service_item(new_category.id)
        params = construct_service_item_update(new_category, service_item)
        params[:service_item][:custom_fields] = [custom_field]
        put :update, format: :json, params: params
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('displayed_to_requester', :boolean_true)])
      end

      it 'should return an error when updating a service item with empty agent workspace visibilities ids' do
        new_category = create_catalog_category
        service_item = create_service_item(new_category.id)
        params = construct_service_item_update(new_category, service_item)
        params[:service_item][:agent_group_visibility] = WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:workspace_level]
        params[:service_item][:agent_workspace_visibilities] = { workspace_ids: [] }
        put :update, format: :json, params: params
        expect(response.status).to eq(400)
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('workspace_ids', I18n.t('js_translations.workspace.validation.invalid_workspace_id'))])
      end

      it 'should return an error when updating a service item with empty agent group visibilities ids' do
        new_category = create_catalog_category
        service_item = create_service_item(new_category.id)
        params = construct_service_item_update(new_category, service_item, { agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level]})
        params[:service_item][:agent_group_visibilities] = { group_id: [] }
        put :update, format: :json, params: params
        expect(response.status).to eq(400)
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('agent_group_visibilities', 'Invalid group_id')])
      end

      it 'should return an error message for invalid workspace id' do
        new_category = create_catalog_category
        service_item = create_service_item(new_category.id)
        params = construct_service_item_update(new_category, service_item)
        params[:workspace_id] = 9999
        put :update, format: :json, params: params
        expect(JSON.parse(response.body)['message']).to eq(ErrorConstants::ERROR_MESSAGES[:access_denied])
      end

      context 'Formula field validation on update' do
        before do
          @account.features.formula_attachment_fields.create
          @account.enable_itsm_sr_new_fields!
          @account.enable_support_v2
        end

        after do
          @account.features.formula_attachment_fields.destroy
          @account.clear_itsm_sr_new_fields!
          @account.disable_support_v2
        end

        it 'should fail to update formula field type (immutability)' do
          new_category = create_catalog_category
          service_item = create_service_item_with_formula_field(new_category.id)

          fields = construct_service_item_fields(service_item)
          formula_field = fields.find { |f| f['field_options']['formula'] == 'true' }
          formula_field['field_type'] = 'custom_decimal'
          formula_field['action'] = 'update'

          put :update, format: :json, params: construct_service_item_update(new_category, service_item, { custom_fields: fields })
          expect(response).to have_http_status(:bad_request)
          response_body = JSON.parse(response.body)
          error_message = response_body['message'] || response_body['errors']&.first&.dig('message')
          expect(error_message).to include('Field type cannot be changed after creation')
        end

        it 'should fail to archive custom field referenced in formula expression' do
          new_category = create_catalog_category
          service_item = create_service_item_with_referenced_formula_field(new_category.id)

          fields = construct_service_item_fields(service_item)
          referenced_field = fields.find { |f| f['field_options']['formula'] != 'true' }
          referenced_field['field_options']['archived'] = 'true'
          referenced_field['action'] = 'update'

          put :update, format: :json, params: construct_service_item_update(new_category, service_item, { custom_fields: fields })
          expect(response).to have_http_status(:bad_request)
          response_body = JSON.parse(response.body)
          error_message = response_body['message'] || response_body['errors']&.first&.dig('message')
          expect(error_message).to include("Referenced Field field can't be deleted/archived since it's used in 1 or more formula fields. Review them and try again.")
        end

        it 'should fail to delete custom field referenced in formula expression' do
          new_category = create_catalog_category
          service_item = create_service_item_with_referenced_formula_field(new_category.id)

          fields = construct_service_item_fields(service_item)
          referenced_field = fields.find { |f| f['field_options']['formula'] != 'true' }
          referenced_field['deleted'] = true
          referenced_field['action'] = 'update'

          put :update, format: :json, params: construct_service_item_update(new_category, service_item, { custom_fields: fields })
          expect(response).to have_http_status(:bad_request)
          response_body = JSON.parse(response.body)
          error_message = response_body['message'] || response_body['errors']&.first&.dig('message')
          expect(error_message).to include("Referenced Field field can't be deleted/archived since it's used in 1 or more formula fields. Review them and try again.")
        end

        it 'should NOT allow adding new formula field to existing service item' do
          new_category = create_catalog_category
          service_item = create_service_item(new_category.id)

          formula_field = construct_custom_field({
                                                   field_type: :custom_text,
                                                   label: Faker::Lorem.characters(number: 30),
                                                   field_options: {
                                                     requester_can_edit: true,
                                                     displayed_to_requester: true,
                                                     formula: 'true',
                                                     expr: "concat('Hello ', '{{name}}')",
                                                     visible_in_portal: true
                                                   }
                                                 })
          formula_field[:required] = false
          fields = construct_service_item_fields(service_item) + [formula_field]

          put :update, format: :json, params: construct_service_item_update(new_category, service_item, { custom_fields: fields })
          expect(response).to have_http_status(:bad_request)
          response_body = JSON.parse(response.body)
          error_message = response_body['message'] || response_body['errors']&.first&.dig('message')
          expect(error_message).to include('cannot be created via public API. Formula fields must be configured through the admin portal.')
        end

        it 'should NOT allow modifying formula field expression' do
          new_category = create_catalog_category
          service_item = create_service_item_with_formula_field(new_category.id)

          fields = construct_service_item_fields(service_item)
          formula_field = fields.find { |f| f['field_options']['formula'] == 'true' }
          formula_field['field_options']['expr'] = "concat('Updated: ', '{{name}}')"  # Changed expression
          formula_field['action'] = 'update'

          put :update, format: :json, params: construct_service_item_update(new_category, service_item, { custom_fields: fields })
          expect(response).to have_http_status(:bad_request)
          response_body = JSON.parse(response.body)
          error_message = response_body['message'] || response_body['errors']&.first&.dig('message')
          expect(error_message).to include('Formula expression cannot be modified.')
        end

        it 'should allow updating service item with unchanged formula field expression' do
          new_category = create_catalog_category
          service_item = create_service_item_with_formula_field(new_category.id)

          fields = construct_service_item_fields(service_item)
          # Don't modify the formula expression - keep it as is
          formula_field = fields.find { |f| f['field_options']['formula'] == 'true' }
          formula_field['action'] = 'update'

          put :update, format: :json, params: construct_service_item_update(new_category, service_item, { custom_fields: fields })
          expect(response).to have_http_status(:ok)
        end

        it 'should successfully archive formula field when expression unchanged' do
          new_category = create_catalog_category
          service_item = create_service_item_with_formula_field(new_category.id)

          fields = construct_service_item_fields(service_item)
          formula_field = fields.find { |f| f['field_options']['formula'] == 'true' }
          formula_field['field_options']['archived'] = 'true'
          # Keep expression unchanged
          formula_field['action'] = 'update'

          put :update, format: :json, params: construct_service_item_update(new_category, service_item, { custom_fields: fields })
          expect(response).to have_http_status(:ok)
        end
      end
    end
  end

  describe 'Service Item #destroy' do
    before do
      workspace_setup if @workspace_id.nil?
      update_reference_form if @form.nil?
    end

    before(:each) do
      stub_public_api
      allow(@controller).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    end

    it 'should delete a service item with no custom fields' do
      new_category = create_catalog_category
      service_item = create_service_item(new_category.id)
      delete :destroy, format: :json, params: { id: service_item.id, version: 'v2', workspace_id: @workspace_id}
      expect(response.status).to eq(204)
    end

    it 'should delete a service item with custom fields' do
      new_category = create_catalog_category
      service_item = create_service_item_with_custom_number_field(new_category.id)
      put :destroy, format: :json, params: { id: service_item.id, version: 'v2', workspace_id: @workspace_id}
      expect(response.status).to eq(204)
    end

    it 'should delete a service item with shared field' do
      new_category = create_catalog_category
      service_item = create_service_item_with_shared_field(new_category.id)
      put :destroy, format: :json, params: { id: service_item.id, version: 'v2', workspace_id: @workspace_id}
      expect(response.status).to eq(204)
    end

    it 'should throw error when deleting a service item' do
      new_category = create_catalog_category
      service_item = create_service_item_with_shared_field(new_category.id)
      allow_any_instance_of(Catalog::Item).to receive(:destroy).and_return(false)
      put :destroy, format: :json, params: { id: service_item.id, version: 'v2', workspace_id: @workspace_id}
      expect(response.status).to_not eq(204)
    end

    it 'should delete a service item with shared field and enqueued to sidekiq' do
      new_category = create_catalog_category
      service_item = create_service_item_with_shared_field(new_category.id)
      sr = create_service_request
      req_item = create_catalog_requested_item(sr.id, service_item.id, 1)
      req_item_value = req_item.build_requested_item_value
      req_item_value.requested_item_id = req_item.id
      req_item_value[service_item.fields[0].column_name] = 1234
      req_item_value[service_item.fields[1].column_name] = 'test1'
      req_item_value.save!
      Sidekiq::Worker.clear_all
      expect(Sidekiq::Worker.jobs.size).to eq(0)
      Sidekiq::Testing.fake! do
        put :destroy, format: :json, params: { id: service_item.id, version: 'v2', workspace_id: @workspace_id}
      end
      expect(response.status).to eq(204)
      expect(Sidekiq::Worker.jobs.size).to_not eq(0)
    end

    it 'should delete a service item with shared field and data' do
      new_category = create_catalog_category
      service_item = create_service_item_with_shared_field(new_category.id)
      sr = create_service_request
      req_item = create_catalog_requested_item(sr.id, service_item.id, 1)
      req_item_value = req_item.build_requested_item_value
      req_item_value.requested_item_id = req_item.id
      req_item_value[service_item.fields[0].column_name] = 1234
      req_item_value[service_item.fields[1].column_name] = 'test1'
      req_item_value.save!
      Sidekiq::Worker.clear_all
      expect(Sidekiq::Worker.jobs.size).to eq(0)
      Sidekiq::Testing.inline! do
        put :destroy, format: :json, params: { id: service_item.id, version: 'v2', workspace_id: @workspace_id}
      end
      expect(response.status).to eq(204)
    end

    it 'should thorw an error for invalid workspace_id' do
      new_category = create_catalog_category
      service_item = create_service_item(new_category.id)
      delete :destroy, format: :json, params: { id: service_item.id, version: 'v2', workspace_id: 999}
      expect(response.status).to_not eq(204)
    end

    it 'should thorw an error for invalid service item id' do
      delete :destroy, format: :json, params: { id: 100000, version: 'v2', workspace_id: @workspace_id}
      expect(response.status).to_not eq(204)
    end

    it 'should throw an error without privilege' do
      workspace = @account.workspaces.create({ name: Faker::Lorem.characters(number: 5), account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it]}).make_current
      new_category = create_service_category(ref_id: nil, workspace_id: workspace.display_id)
      service_item = create_service_item(new_category.id)
      delete :destroy, format: :json, params: { id: service_item.id, version: 'v2', workspace_id: @workspace_id}
      expect(response.status).to_not eq(204)
    end
  end

  context 'when account mode is MSP', account_mode: :msp do
    let(:workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
    let(:new_client) { create_client }
    let(:category) { create_service_category(workspace_id: workspace_id) }

    describe 'Service Item #create' do
      let(:applicable_to_workspace_ids) { [] }

      it 'creates service item' do
        post :create, format: :json, params: construct_service_item(category.id, { applicable_to_workspace_ids: applicable_to_workspace_ids })
        expect(response).to have_http_status(:ok)
        expect(parsed_response['service_item']['applicable_to_workspace_ids']).to eq(applicable_to_workspace_ids)
      end

      context 'when agent_workspace_visibilities is passed' do
        let(:agent_workspace_visibilities) { { workspace_ids: [Faker::Number.number(digits: 10)] } }
        let(:params) { construct_service_item(category.id, { applicable_to_workspace_ids: applicable_to_workspace_ids }) }
        before do
          params[:service_item][:agent_workspace_visibilities] = agent_workspace_visibilities
        end

        it 'throws an error' do
          post :create, format: :json, params: params
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern(:agent_workspace_visibilities, 'Unexpected/invalid field in request', code: :invalid_field)])
        end
      end

      context 'when applicable_to_workspace_ids is nil' do
        let(:applicable_to_workspace_ids) { nil }

        it 'throws an error' do
          post :create, format: :json, params: construct_service_item(category.id, { applicable_to_workspace_ids: applicable_to_workspace_ids })
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('applicable_to_workspace_ids', :blank, code: :missing_field)])
        end
      end

      context 'when valid applicable_to_workspace_ids are passed' do
        context 'when global workspace is passed' do
          let(:applicable_to_workspace_ids) { [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }

          it 'creates service item' do
            post :create, format: :json, params: construct_service_item(category.id, { applicable_to_workspace_ids: applicable_to_workspace_ids })
            expect(response).to have_http_status(:ok)
            expect(parsed_response['service_item']['applicable_to_workspace_ids']).to eq(applicable_to_workspace_ids)
          end
        end

        context 'when client is passed' do
          let(:applicable_to_workspace_ids) { [new_client.display_id] }

          it 'creates service item' do
            post :create, format: :json, params: construct_service_item(category.id, { applicable_to_workspace_ids: applicable_to_workspace_ids })
            expect(response).to have_http_status(:ok)
            expect(parsed_response['service_item']['applicable_to_workspace_ids']).to eq(applicable_to_workspace_ids)
          end
        end
      end

      context 'when invalid applicable_to_workspace_ids are passed' do
        context 'when global id is passed with client id' do
          let(:applicable_to_workspace_ids) { [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, new_client.display_id] }

          it 'throws an error' do
            post :create, format: :json, params: construct_service_item(category.id, { applicable_to_workspace_ids: applicable_to_workspace_ids })
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('applicable_to_workspace_ids', "Cannot use multiple values for applicable_to_workspace_ids when value for 'All Clients' is passed.")])
          end
        end

        context 'when invalid client id is passed' do
          let(:applicable_to_workspace_ids) { [Faker::Number.number(digits: 10)] }

          it 'throws an error' do
            post :create, format: :json, params: construct_service_item(category.id, { applicable_to_workspace_ids: applicable_to_workspace_ids })
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern(:applicable_to_workspace_ids, :invalid_client_id, invalid_client_ids: applicable_to_workspace_ids.join(','), code: :invalid_workspace_id)])
          end
        end
      end
    end

    describe 'Service Item #update' do
      let(:service_item) { create_service_item(category.id, { workspace_id: workspace_id }) }
      let(:params) do
        {
          service_item: {
            name: service_item.name,
            description: service_item.description,
            category_id: category.id,
            short_description: service_item.short_description,
            visibility: service_item.visibility
          }
        }
      end

      context 'when name is updated' do
        let(:name) { Faker::Lorem.characters(number: 30) }
        before do
          params[:service_item][:name] = name
        end

        it 'updates the service item' do
          put :update, params: construct_params({ id: service_item.display_id, **params })[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['service_item']['name']).to eq(name)
        end
      end

      context 'when applicable_to_workspace_ids is updated' do
        let(:applicable_to_workspace_ids) { [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }
        before do
          params[:service_item][:applicable_to_workspace_ids] = applicable_to_workspace_ids
        end

        it 'updates the service item' do
          put :update, params: construct_params({ id: service_item.display_id, **params })[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['service_item']['applicable_to_workspace_ids']).to eq(applicable_to_workspace_ids)
        end

        context 'when service item already has applicable_to_workspace_ids' do
          let(:service_item) { create_service_item(category.id, { workspace_id: workspace_id, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }) }
          let(:applicable_to_workspace_ids) { [new_client.display_id] }

          it 'updates the service item' do
            put :update, params: construct_params({ id: service_item.display_id, **params })[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['service_item']['applicable_to_workspace_ids']).to eq(applicable_to_workspace_ids)
          end
        end
      end
    end

    describe 'Service Item #destroy' do
      let(:service_item) { create_service_item(category.id, { workspace_id: workspace_id }) }

      it 'deletes the service item' do
        put :destroy, params: construct_params({ id: service_item.display_id })[:params]
        expect(response).to have_http_status(:no_content)
      end

      context 'when service item is not found' do
        it 'returns 404' do
          put :destroy, params: construct_params({ id: Faker::Number.number(digits: 10) })[:params]
          expect(response).to have_http_status(:not_found)
        end
      end
    end
  end

  def workspace_setup
    new_workspace = create_workspace(name: 'IT V2 Equivalent', template_type: :it)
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

  def create_catalog_category
    @account.features.service_catalog.create
    new_category = create_service_category(ref_id: nil, workspace_id: @workspace_id)
    new_category
  end

  def custom_field_with_shared_field(shared_field)
    options = { reference: { field_id: shared_field.id }} unless shared_field.nil?
    options
  end

  def create_shared_field(type = nil)
    case type
      when 1003
        shared_field = @form.create_field type: 1003, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_dropdown)[:field_options]
      else
        shared_field = @form.create_field type: type || 1001, label: Faker::Name.name, required: false
    end
    shared_field
  end

  def create_service_item_with_shared_field(category_id)
    shared_field = create_shared_field
    service_item = create_service_item_with_custom_number_field(category_id)
    service_item.create_field(label: shared_field.label, type: shared_field.type, derived: true, reference: { form_id: @form.service_form_id, field_id: shared_field.id }, field_options: shared_field.field_options, choices: shared_field.choices)
    service_item
  end
end
