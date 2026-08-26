# frozen_string_literal: true
require_relative('../../spec_helper')
module Cloud
  RSpec.describe AssetsController, v2_controller: true do
    routes { Asset::Engine.routes }
    include(ResponseFormatHelper)
    include(Asset::AssetsTestHelper)
    include(JsonPattern)
    include(Itil::ItilModuleHelper)
    include(AsyncApiJobsHelper)

    CLOUD_SIDELOADS = %w(ci_type_name location_name used_by department_name agent_name group_name)

    before do
      initial_setup
      common_setup
    end

    def common_setup
      User.first.make_current
      Cmdb::ConfigItem.all.each { |asset| asset.destroy }
    end

    let(:cloud_ci_type) { @account.ci_types.cloud }

    def wrap_cname(params = {})
      { assets: params }
    end

    describe('index') do
      it('should list only cloud and its subtype assets with type fields and pagination') do
        @items = []
        2.times do
          @items << create_config_item({ ci_type_id: @account.ci_types.services.id})
        end
        3.times do
          @items << create_config_item({ ci_type_id: @account.ci_types.cloud.id})
        end

        get :index, controller_params(version: 'private', format: :json, include: 'type_fields', per_page: 2, page: 1)

        assert_response 200
        response_hash = JSON.parse(response.body)
        assert_equal 2, response_hash['cloud_assets'].size
        assert_equal asset_index_pattern(@items.reverse.slice(0, 2), CLOUD_SIDELOADS + ['type_fields'], 'cloud_assets').merge!(meta(3, 2, 1)), response_hash
      end

      it 'should list cloud assets ordered by base field' do
        @items = []
        asset_tags = %w(Asset-12 Asset-10 Asset-14)
        3.times do|i|
          @items << create_config_item({ ci_type_id: @account.ci_types.cloud.id, asset_tag: asset_tags[i]})
        end

        get :index, controller_params(version: 'private', format: :json, order_by: 'asset_tag', order_type: 'asc')

        assert_response 200
        response_hash = JSON.parse(response.body)
        assert_equal 3, response_hash['cloud_assets'].size
        assert_equal asset_index_pattern([@items[1], @items[0], @items[2]], CLOUD_SIDELOADS, 'cloud_assets').merge!(meta(3, 1, 1)), response_hash
      end

      it('should list cloud assets ordered by association field')do
        @items = []
        locations = []
        locations << create_location({name: 'Bolivia'})
        locations << create_location({name: 'Chile'})
        locations << create_location({name: 'Angola'})
        3.times do|i|
          @items << create_config_item({ ci_type_id: @account.ci_types.cloud.id, location_id: locations[i].id})
        end

        get :index, controller_params(version: 'private', format: :json, order_type: 'asc', order_by: 'location_name')

        assert_response 200
        response_hash = JSON.parse(response.body)
        assert_equal 3, response_hash['cloud_assets'].size
        assert_equal asset_index_pattern([@items[2], @items[0], @items[1]], CLOUD_SIDELOADS, 'cloud_assets').merge!(meta(3, 1, 1)), response_hash
      ensure
        locations.each { |item| item.destroy }
      end

      it('should list cloud assets ordered type field')do
        @items = []
        regions = %w(US AU IND)
        region_field_name = @account.ci_type_fields.find_by(field_type: 'default_region').name
        3.times do|i|
          @items << create_config_item({ ci_type_id: @account.ci_types.cloud.id, level_field_attributes: { region_field_name => regions[i]}})
        end

        get :index, controller_params(version: 'private', format: :json, order_type: 'asc', order_by: region_field_name)

        assert_response 200
        response_hash = JSON.parse(response.body)
        assert_equal 3, response_hash['cloud_assets'].size
        assert_equal asset_index_pattern([@items[1], @items[2], @items[0]], CLOUD_SIDELOADS, 'cloud_assets').merge!(meta(3, 1, 1)), response_hash
      end

      it('should show validation error when order type is not valid')do
        @items = []
        3.times do
          @items << create_config_item({ ci_type_id: @account.ci_types.cloud.id})
        end

        get :index, controller_params(version: 'private', format: :json, order_type: 'asc', order_by: 'something')

        assert_response(:bad_request)
      end
    end

    describe('search') do
      it 'should list cloud assets matching search term ordered by supported field' do
        @items = []
        3.times do
          @items << create_config_item({ ci_type_id: @account.ci_types.cloud.id})
        end
        search_term = @items[0].name

        expect(Cmdb::ConfigItem).to receive(:search_ci).with(@account, @account.ci_types.cloud, 1, { sSearch: search_term, iSortCol_0: 'location_name', sSortDir_0: 'asc' }, false, nil, 2)
                                                       .and_return(Search::Utils.wrap_paginate([@items[0]], 1, 0, 1))
        get :index, controller_params(version: 'private', format: :json, order_type: 'asc', order_by: 'location_name', search: search_term, page: 1, per_page: 2)

        expect(response).to be_successful
        response.body.should =~ /\"name\":\"#{search_term}\"/
      end

      it 'should show validation error when order by is not supported or invalid' do
        @items = []
        3.times do
          @items << create_config_item({ ci_type_id: @account.ci_types.cloud.id})
        end
        search_term = @items[0].name

        get :index, controller_params(version: 'private', format: :json, order_type: 'asc', order_by: 'usage_type', search: search_term, page: 1, per_page: 2)

        assert_response(:bad_request)
      end
    end

    describe('filter') do

      context 'validations' do

        it 'should return access denied error when agent does not have privilege' do
          allow_any_instance_of(User).to receive(:privilege?).with(:view_ci, nil, options: { workspace_id: nil, account_level_access: false }).and_return(false)

          get :index, controller_params(version: 'private', format: :json, filter_name: 'all_assets')

          expect(response).to have_http_status(403)
          expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
        end

        it 'should return bad request error when asset_type_id is not cloud type' do
          hardware_ci_type_id = @account.ci_types.hardware.id

          get :index, controller_params(version: 'private', format: :json, filter_name: 'all_assets', query_hash: ActiveSupport::JSON.encode([{condition: 'ci_type_id', operator: 'is', value: "#{hardware_ci_type_id}"}]))

          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('query_hash[0]', :invalid_cloud_asset_type, {id: hardware_ci_type_id})])
        end

        it 'should return bad request when filter is applied on trash assets' do
          get :index, controller_params(version: 'private', format: :json, filter_name: 'deleted', query_hash: ActiveSupport::JSON.encode([{condition: 'location_id', operator: 'is_in', value: %w[1 2]}]))

          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('query_hash', :asset_filters_not_allowed_in_trash)])
        end

        it 'should return bad request when invalid static view is passed' do
          get :index, controller_params(version: 'private', format: :json, filter_name: 'invalid_view', query_hash: ActiveSupport::JSON.encode([{condition: 'location_id', operator: 'is_in', value: %w[1 2]}]))

          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('filter_name', :not_included, list: Cloud::CloudConstants::STATIC_VIEWS_TO_DEFAULT_FILTER_NAME.keys.join(','))])
        end

        it 'should return bad request error when filter query_hash format is invalid' do
          get :index, controller_params(version: 'private', format: :json, filter_name: 'all_assets', query_hash: ActiveSupport::JSON.encode([{con: 'location_id', op: 'is_in', value: '11'}, {condition: 'department_id', operator: 'is_in'}]))

          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('query_hash[0]', 'condition: This field cannot be empty & operator: This field cannot be empty'), bad_request_error_pattern('query_hash[1]', 'value: This field cannot be empty')])
        end

        it 'should return bad request error when filter and sort fields are invalid' do
          hardware_asset_type_field = Cmdb::CiTypeField.find_by(field_type: 'default_warranty').name

          get :index, controller_params(version: 'private', format: :json, filter_name: 'all_assets', query_hash: ActiveSupport::JSON.encode([{condition: 'ci_type_id', operator: 'is', value: "#{cloud_ci_type.id}"}, {condition: hardware_asset_type_field, operator: 'is_in', value: ['11']}]), order_by: hardware_asset_type_field)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('query_hash[1]', 'condition: Unexpected/invalid field in request')])
        end

      end

      context 'filter and sorting' do

        it 'should list assets with static view - asset added in last 30 days' do
          @items = []
          2.times do |i|
            @items << create_config_item({ ci_type_id: cloud_ci_type.id, created_at: Time.zone.now - i.days})
          end
          created_at_date = Time.zone.now - 31.days
          @items << create_config_item({ ci_type_id: cloud_ci_type.id, created_at: created_at_date, updated_at: created_at_date})

          get :index, controller_params(version: 'private', format: :json, filter_name: 'assets_added_in_last_30_days')

          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = parsed_response
          assert_equal 2, response_hash['cloud_assets'].size
          assert_equal asset_index_pattern([@items[1], @items[0]], CLOUD_SIDELOADS, 'cloud_assets').merge!(meta(2, 1, 1)), response_hash
        end

        it 'should list assets with static view - trash' do
          @items = []
          2.times do |_i|
            @items << create_config_item({ ci_type_id: cloud_ci_type.id, deleted: true}) # deleted assets
          end
          @items << create_config_item({ ci_type_id: cloud_ci_type.id})

          get :index, controller_params(version: 'private', format: :json, filter_name: 'deleted')

          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = parsed_response
          assert_equal 2, response_hash['cloud_assets'].size
          assert_equal asset_index_pattern([@items[1], @items[0]], CLOUD_SIDELOADS, 'cloud_assets').merge!(meta(2, 1, 1)), response_hash
        end

        it 'should filter assets with base and custom fields' do
          locations = [create_location({name: 'Bolivia'}), create_location({name: 'Chile'}), create_location({name: 'Angola'})]
          custom_dropdown_choices = ['first choice', 'second_choice', 'third_choice']
          custom_dropdown_field = create_ci_type_field({ci_type_id: cloud_ci_type.id, col_type: 'dropdown', field_type: 'custom_dropdown', count: 3, choices: custom_dropdown_choices})
          @items = []
          3.times do |i|
            @items << create_config_item({ ci_type_id: cloud_ci_type.id, location_id: locations[i].id, level_field_attributes: {custom_dropdown_field.name => custom_dropdown_choices[i]}})
          end

          get :index, controller_params(version: 'private', format: :json, filter_name: 'all_assets', include: 'type_fields', query_hash: ActiveSupport::JSON.encode([{condition: 'location_id', operator: 'is_in', value: ["#{locations[0].id}", "#{locations[1].id}"]}, {condition: custom_dropdown_field.name, operator: 'is_in', value: ["#{custom_dropdown_choices[0]}", "#{custom_dropdown_choices[1]}"]}]))

          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = parsed_response
          assert_equal 2, response_hash['cloud_assets'].size
          assert_equal asset_index_pattern([@items[1], @items[0]], CLOUD_SIDELOADS + ['type_fields'], 'cloud_assets').merge!(meta(2, 1, 1)), response_hash
        end

        it 'should filter assets with nested fields' do
          custom_nested_field = create_nested_custom_field(ci_type_id: cloud_ci_type.id)
          dependent_fields = custom_nested_field.nested_fields.pluck(:name)
          level1_picklist_value = custom_nested_field.picklist_values.first
          level2_picklist_value = level1_picklist_value.sub_picklist_values.first
          level3_picklist_value = level2_picklist_value.sub_picklist_values.first
          @items = [create_config_item({ ci_type_id: cloud_ci_type.id})]
          2.times do |_i|
            @items << create_config_item({ ci_type_id: cloud_ci_type.id, level_field_attributes: {custom_nested_field.name => level1_picklist_value.value, dependent_fields[0] => level2_picklist_value.value, dependent_fields[1] => level3_picklist_value.value}})
          end

          get :index, controller_params(version: 'private', format: :json, filter_name: 'all_assets', query_hash: ActiveSupport::JSON.encode([{condition: custom_nested_field.name, operator: 'is', value: "#{level1_picklist_value.value}"}, {condition: dependent_fields[0], operator: 'is', value: "#{level2_picklist_value.value}"}, {condition: dependent_fields[1], operator: 'is', value: "#{level3_picklist_value.value}"}]))

          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = parsed_response
          assert_equal 2, response_hash['cloud_assets'].size
          assert_equal asset_index_pattern([@items[2], @items[1]], CLOUD_SIDELOADS, 'cloud_assets').merge!(meta(2, 1, 1)), response_hash
        end

        it 'should filter assets along with pagination' do
          locations = [create_location({name: 'Bolivia'}), create_location({name: 'Chile'})]
          @items = []
          6.times do |_i|
            @items << create_config_item({ ci_type_id: cloud_ci_type.id, location_id: locations[0].id})
          end
          @items << create_config_item({ ci_type_id: cloud_ci_type.id, location_id: locations[1].id})

          get :index, controller_params(version: 'private', format: :json, filter_name: 'all_assets', query_hash: ActiveSupport::JSON.encode([{condition: 'location_id', operator: 'is_in', value: ["#{locations[0].id}"]}]), page: 2, per_page: 3)

          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = parsed_response
          assert_equal 3, response_hash['cloud_assets'].size
          assert_equal asset_index_pattern([@items[2], @items[1], @items[0]], CLOUD_SIDELOADS, 'cloud_assets').merge!(meta(6, 2, 2)), response_hash
        end

        it 'should sort assets with base field in asc order' do
          locations = [create_location({name: 'Bolivia'}), create_location({name: 'Chile'})]
          @items = []
          2.times do |i|
            @items << create_config_item({ ci_type_id: cloud_ci_type.id, location_id: locations[i].id})
          end

          get :index, controller_params(version: 'private', format: :json, filter_name: 'all_assets', order_by: 'location_name', order_type: 'asc')

          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = parsed_response
          assert_equal 2, response_hash['cloud_assets'].size
          assert_equal asset_index_pattern([@items[0], @items[1]], CLOUD_SIDELOADS, 'cloud_assets').merge!(meta(2, 1, 1)), response_hash
        end

        it 'should sort assets with base field in desc order' do
          locations = [create_location({name: 'Bolivia'}), create_location({name: 'Chile'})]
          @items = []
          2.times do |i|
            @items << create_config_item({ ci_type_id: cloud_ci_type.id, location_id: locations[i].id})
          end

          get :index, controller_params(version: 'private', format: :json, filter_name: 'all_assets', order_by: 'location_name', order_type: 'desc')

          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = parsed_response
          assert_equal 2, response_hash['cloud_assets'].size
          assert_equal asset_index_pattern([@items[1], @items[0]], CLOUD_SIDELOADS, 'cloud_assets').merge!(meta(2, 1, 1)), response_hash
        end

        it 'should sort assets with custom field in asc order' do
          custom_text_field = create_ci_type_field({ci_type_id: cloud_ci_type.id})
          custom_text_field_values = %w[aws gcp]
          @items = []
          2.times do |i|
            @items << create_config_item({ ci_type_id: cloud_ci_type.id, level_field_attributes: { custom_text_field.name => custom_text_field_values[i] }})
          end

          get :index, controller_params(version: 'private', format: :json, filter_name: 'all_assets', order_by: custom_text_field.name, order_type: 'asc')

          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = parsed_response
          assert_equal 2, response_hash['cloud_assets'].size
          assert_equal asset_index_pattern([@items[0], @items[1]], CLOUD_SIDELOADS, 'cloud_assets').merge!(meta(2, 1, 1)), response_hash
        end

        it 'should sort assets with custom field in desc order' do
          custom_text_field = create_ci_type_field({ci_type_id: cloud_ci_type.id})
          custom_text_field_values = %w[aws gcp]
          @items = []
          2.times do |i|
            @items << create_config_item({ ci_type_id: cloud_ci_type.id, level_field_attributes: { custom_text_field.name => custom_text_field_values[i] }})
          end

          get :index, controller_params(version: 'private', format: :json, filter_name: 'all_assets', order_by: custom_text_field.name, order_type: 'desc')

          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = parsed_response
          assert_equal 2, response_hash['cloud_assets'].size
          assert_equal asset_index_pattern([@items[1], @items[0]], CLOUD_SIDELOADS, 'cloud_assets').merge!(meta(2, 1, 1)), response_hash
        end

        it 'should sort assets with level 2 nested field in desc order' do
          custom_nested_field = create_nested_custom_field(ci_type_id: cloud_ci_type.id)
          dependent_fields = custom_nested_field.nested_fields.pluck(:name)
          level1_picklist_value = custom_nested_field.picklist_values.first
          level2_picklist_value = level1_picklist_value.sub_picklist_values.first
          @items = [create_config_item({ ci_type_id: cloud_ci_type.id})]
          @items << create_config_item({ ci_type_id: cloud_ci_type.id, level_field_attributes: {custom_nested_field.name => level1_picklist_value.value, dependent_fields[0] => level2_picklist_value.value}})

          get :index, controller_params(version: 'private', format: :json, filter_name: 'all_assets', order_by: dependent_fields[0], order_type: 'desc')

          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = parsed_response
          assert_equal 2, response_hash['cloud_assets'].size
          assert_equal asset_index_pattern([@items[1], @items[0]], CLOUD_SIDELOADS, 'cloud_assets').merge!(meta(2, 1, 1)), response_hash
        end

        it 'should sort assets along with pagination' do
          locations = [create_location({name: 'Bolivia'}), create_location({name: 'Chile'})]
          @items = []
          2.times do |i|
            @items << create_config_item({ ci_type_id: cloud_ci_type.id, location_id: locations[i].id})
          end

          get :index, controller_params(version: 'private', format: :json, filter_name: 'assets_added_in_last_30_days', order_by: 'location_name', order_type: 'desc', per_page: 1, page: 2)

          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = parsed_response
          assert_equal 1, response_hash['cloud_assets'].size
          assert_equal asset_index_pattern([@items[0]], CLOUD_SIDELOADS, 'cloud_assets').merge!(meta(2, 2, 2)), response_hash
        end

        it 'should filter and sort assets with pagination' do
          custom_dropdown_choices = %w[aws azure gcp dropbox]
          custom_dropdown_field = create_ci_type_field({ci_type_id: cloud_ci_type.id, col_type: 'dropdown', field_type: 'custom_dropdown', count: 4, choices: custom_dropdown_choices})
          locations = [create_location({name: 'Bolivia'}), create_location({name: 'Chile'})]
          @items = []
          4.times do |i|
            @items << create_config_item({ ci_type_id: cloud_ci_type.id, level_field_attributes: { custom_dropdown_field.name => custom_dropdown_choices[i] }, location_id: locations[i % 2].id})
          end
          @items << create_config_item({ ci_type_id: cloud_ci_type.id, level_field_attributes: { custom_dropdown_field.name => custom_dropdown_choices[0] }})

          get :index, controller_params(version: 'private', format: :json, filter_name: 'assets_added_in_last_30_days', query_hash: ActiveSupport::JSON.encode([{condition: 'location_id', operator: 'is_in', value: ["#{locations[0].id}", "#{locations[1].id}"]}, {condition: custom_dropdown_field.name, operator: 'is_in', value: custom_dropdown_choices}]), order_by: custom_dropdown_field.name, order_type: 'desc', per_page: 2, page: 2)

          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = parsed_response
          assert_equal 2, response_hash['cloud_assets'].size
          assert_equal asset_index_pattern([@items[1], @items[0]], CLOUD_SIDELOADS, 'cloud_assets').merge!(meta(4, 2, 2)), response_hash
        end
      end
    end

    describe('bulk-destroy') do

      before(:each) do
        Current.private_api = true
      end

      it 'should render access denied bulk destroy without delete ci' do
        allow_any_instance_of(User).to(receive(:privilege?).and_return(false))
        delete(:bulk_destroy, controller_params(ids: '1,2,3'))
        assert_response(403)
        match_json(request_error_pattern(:access_denied))
      end

      it 'should render bad request error for bulk destroy with invalid params' do
        delete(:bulk_destroy, controller_params)
        assert_response(400)
        match_json([bad_request_error_pattern('ids', :missing_field)])
      end

      it 'should render bad request error for bulk destroy with greater than max limit' do
        delete(:bulk_destroy, controller_params(ids: (1..101).map { |i| i }.join(',')))
        assert_response(400)
        expect(request_error_pattern(:max_asset, 400).to_json).to(eq(response.body))
      end

      it 'should render success and return job details' do
        @items = []
        2.times do |i|
          @items << create_config_item({ ci_type_id: cloud_ci_type.id, created_at: Time.zone.now - i.days})
        end
        request_id = SecureRandom.uuid
        allow_any_instance_of(ActionController::TestRequest).to(receive(:uuid).and_return(request_id))
        allow(CloudAdapter::Storage).to receive(:store)
        delete(:bulk_destroy, controller_params(ids: @items.map(&:id).join(',')))
        assert_response(202)
        actual_response = parse_response(response.body)
        job_details = job_details_from_redis(Account.current.id, request_id)
        expect(AsyncApiJobsHelper::ASYNC_API_JOB_STATUSES['QUEUED'].to_s).to(eq(job_details['status_id']))
        expect(actual_response['job_id']).to(eq(request_id))
        expect(actual_response['href']).to(match("/api/_/jobs/#{request_id}"))
      end
    end

    describe('bulk-update') do

      before(:each) do
        Current.private_api = true
      end

      it 'should render access denied bulk update without delete ci' do
        allow_any_instance_of(User).to(receive(:privilege?).and_return(false))
        delete(:bulk_update, controller_params(ids: '1,2,3'))
        assert_response(403)
        match_json(request_error_pattern(:access_denied))
      end

      it 'should render bad request error for bulk update with invalid params' do
        delete(:bulk_update, controller_params(invalid_param: '1,2,3'))
        assert_response(400)
        match_json([bad_request_error_pattern('ids', :missing_field)])
      end

      it 'should render bad request error for bulk update with greater than max limit' do
        delete(:bulk_update, controller_params(ids: (1..101).map { |i| i }.join(',')))
        assert_response(400)
        expect(request_error_pattern(:max_asset, 400).to_json).to(eq(response.body))
      end

      it 'should render success and return job details' do
        @items = []
        2.times do |i|
          @items << create_config_item({ ci_type_id: cloud_ci_type.id, created_at: Time.zone.now - i.days})
        end
        request_id = SecureRandom.uuid
        allow_any_instance_of(ActionController::TestRequest).to(receive(:uuid).and_return(request_id))
        allow(CloudAdapter::Storage).to receive(:store)
        new_asset_name = "#{Faker::Lorem.words(number: 1).join}"
        put(:bulk_update, construct_params(ids: @items.map(&:id).join(','), name: new_asset_name, asset_type_id: cloud_ci_type.id))
        assert_response(202)
        actual_response = parse_response(response.body)
        job_details = job_details_from_redis(Account.current.id, request_id)
        expect(AsyncApiJobsHelper::ASYNC_API_JOB_STATUSES['QUEUED'].to_s).to(eq(job_details['status_id']))
        expect(actual_response['job_id']).to(eq(request_id))
        expect(actual_response['href']).to(match("/api/_/jobs/#{request_id}"))
      end
    end

    describe('bulk-delete-forever') do

      before(:each) do
        Current.private_api = true
      end

      it 'should render access denied bulk delete forever without delete ci' do
        allow_any_instance_of(User).to(receive(:privilege?).and_return(false))
        delete(:bulk_delete_forever, controller_params(ids: '1,2,3'))
        assert_response(403)
        match_json(request_error_pattern(:access_denied))
      end

      it 'should render bad request error for bulk delete forever with invalid params' do
        delete(:bulk_delete_forever, controller_params(id: '1,2,3'))
        assert_response(400)
        match_json([bad_request_error_pattern('ids', :missing_field)])
      end

      it 'should render bad request error for bulk delete forever with greater than max limit' do
        delete(:bulk_delete_forever, controller_params(ids: (1..101).map { |i| i }.join(',')))
        assert_response(400)
        expect(request_error_pattern(:max_asset, 400).to_json).to(eq(response.body))
      end

      it 'should render success and delete the asset forever' do
        @items = []
        2.times do |i|
          item = create_config_item({ ci_type_id: cloud_ci_type.id, created_at: Time.zone.now - i.days})
          @items << item
          item.update(deleted: true)
        end
        item_ids = @items.map(&:id)
        Sidekiq::Testing.inline! do
          delete(:bulk_delete_forever, controller_params(ids: item_ids.join(',')))
          assert_response(204)
          asset_count = Cmdb::ConfigItem.where(id: item_ids).count
          expect(asset_count).to(eq(0))
        end
      end
    end

    describe('bulk-restore') do

      before(:each) do
        Current.private_api = true
      end

      it 'should render access denied bulk restore forever without delete ci' do
        allow_any_instance_of(User).to(receive(:privilege?).and_return(false))
        put(:bulk_restore, controller_params(ids: '1,2,3'))
        assert_response(403)
        match_json(request_error_pattern(:access_denied))
      end

      it 'should render bad request error for bulk restore forever with invalid params' do
        put(:bulk_restore, controller_params(id: '1,2,3'))
        assert_response(400)
        match_json([bad_request_error_pattern('ids', :missing_field)])
      end

      it 'should render bad request error for bulk restore forever with greater than max limit' do
        put(:bulk_restore, controller_params(ids: (1..101).map { |i| i }.join(',')))
        assert_response(400)
        expect(request_error_pattern(:max_asset, 400).to_json).to(eq(response.body))
      end

      it 'should restore all the given deleted assets' do
        @items = []
        2.times do |i|
          item = create_config_item({ ci_type_id: cloud_ci_type.id, created_at: Time.zone.now - i.days})
          @items << item
          item.update(deleted: true)
        end
        item_ids = @items.map(&:id)
        put(:bulk_restore, controller_params(ids: item_ids.join(',')))
        assert_response(200)
        asset_count = Cmdb::ConfigItem.active.where(id: item_ids).count
        expect(asset_count).to(eq(2))
      end

      it 'should render multi status for restoring assets' do
        @items = []
        2.times do |i|
          item = create_config_item({ ci_type_id: cloud_ci_type.id, created_at: Time.zone.now - i.days})
          @items << item
          item.update(deleted: true)
        end
        item_ids = @items.map(&:id) + [10001, 10002]
        put(:bulk_restore, controller_params(ids: item_ids.join(',')))
        assert_response(207)
        asset_count = Cmdb::ConfigItem.active.where(id: item_ids).count
        expect(asset_count).to(eq(2))
      end

      # commenting this case as the stub is failing after including handle_record_not_unique in config_item modle. This is existing bug in rspec -  https://github.com/rspec/rspec-mocks/issues/781
      # it 'should render error status for invalid restore' do
      #   @items = []
      #   2.times do |i|
      #     item = create_config_item({ ci_type_id: cloud_ci_type.id, created_at: Time.zone.now - i.days})
      #     @items << item
      #     item.update(deleted: true)
      #   end
      #   item_ids = @items.map(&:id)
      #   allow_any_instance_of(Cmdb::ConfigItem).to receive(:save).and_return(false)
      #   put(:bulk_restore, controller_params(ids: item_ids.join(',')))
      #   assert_response(400)
      #   asset_count = Cmdb::ConfigItem.active.where(id: item_ids).count
      #   expect(asset_count).to(eq(0))
      # end
    end

    describe('empty-trash') do

      before(:each) do
        Current.private_api = true
      end

      it 'should render access denied empty trash without delete ci' do
        allow_any_instance_of(User).to(receive(:privilege?).and_return(false))
        delete(:empty_trash, controller_params)
        assert_response(403)
        match_json(request_error_pattern(:access_denied))
      end

      it 'should clear all the trashed assets' do
        @items = []
        2.times do |i|
          item = create_config_item({ ci_type_id: cloud_ci_type.id, created_at: Time.zone.now - i.days})
          @items << item
          item.update(deleted: true)
        end
        item_ids = @items.map(&:id)
        Sidekiq::Testing.inline! do
          delete(:empty_trash, controller_params)
          assert_response(204)
          asset_count = Cmdb::ConfigItem.where(id: item_ids).count
          expect(asset_count).to(eq(0))
        end
      end
    end

    after do
      teardown
      Cmdb::ConfigItem.all.each { |asset| asset.destroy }
    end
  end
end
