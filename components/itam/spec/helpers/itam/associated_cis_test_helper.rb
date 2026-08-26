# frozen_string_literal: true
module Itam
  module AssociatedCisTestHelper
    def initialize_association_variables
      @department = create_itil_department
      @location = create_location
      @user = add_test_agent(@account)
    end

    def create_itam_cmdb_requests(types, item, count: 1, item_id_from: 1)
      (item_id_from...(item_id_from + count)).each_with_object({}) do |id, obj|
        types.each do |type|
          obj[type] ||= []
          obj[type] << item.cmdb_requests.create!(item_id: id, item_type: Itam::Cmdb::Request::ITEM_TYPE_WITH_SOFTWARE[type.to_sym])
        end
      end
    end

    def generate_response(cmdb_requests, user_ids: [], department_ids: [], location_ids: [], impact: 'low')
      response = Itam::Constants::API_KEYS_BY_CONFIG_ITEM_NAMES.values.index_with([]).with_indifferent_access
      cmdb_requests.each_with_object(response) do |cmdb_request, response|
        response[Itam::Constants::API_KEYS_BY_CONFIG_ITEM_NAMES[cmdb_request.item_type_name]] << {
          Itam::Constants::ID_FIELDS_BY_CONFIG_ITEM_TYPES[cmdb_request.item_type_name] => cmdb_request.item_id,
          name: cmdb_request.item_name,
          user_id: user_ids.sample,
          department_id: department_ids.sample,
          location_id: location_ids.sample,
          impact: impact
        }
      end
    end

    def generate_error_response(cmdb_requests)
      response = { 'errors' => [] }.with_indifferent_access
      cmdb_requests.each_with_object(response) do |cmdb_request, response|
        category = cmdb_request.item_type_name.to_s
        response['errors'] << {
          code: 1,
          id: cmdb_request.item_id,
          category: category,
          msg: "#{category.humanize} not found with provided id"
        }
      end
    end

    def stub_list_config_items_channel_api(response)
      stub_request(:get, "#{Itam::ITAM_CONFIG['endpoint']}#{Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items]}")
        .with(query: hash_including({ 'page' => '1', 'per_page' => '1000' }))
        .to_return(
          status: 200,
          body: response.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )
    end

    def stub_d42_channel_get_apis(response: {}, endpoint: :config_items)
      stub_request(:get, "#{Itam::ITAM_CONFIG['endpoint']}#{Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[endpoint]}")
        .with(query: hash_including({ 'page' => '1' }))
        .to_return(
          status: 200,
          body: response.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )
    end

    def initialize_count_variables(item)
      @cis_total_count = item.cmdb_requests.exclude_archived_ws.cis.count
      @cis_total_pages = (@cis_total_count / ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page].to_f).ceil
      @services_total_count = item.cmdb_requests.exclude_archived_ws.services.count
      @services_total_pages = (@services_total_count / ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page].to_f).ceil
    end

    def businessapp_update_response
      {
        businessapps: [
          {
            workspace_id: Faker::Number.between(from: 1, to: 10),
            health_status: Itam::Constants::BUSINESS_SERVICE_HEALTH_STATUSES.values.sample,
            technical_app_owner: Faker::Name.name,
            custom_fields: [],
            app_type: ['Commercial Off the Shelf (COTS)', 'In-house Developed', 'SaaS'].sample,
            is_contains_pii: [true, false, nil].sample&.to_s || 'null',
            name: Faker::App.name,
            dr_time_goal: nil,
            is_internet_accessible: %w(y n).sample,
            service_level: Faker::Number.between(from: 1, to: 3).to_s,
            business_app_owner: Faker::Job.field,
            migration_group: Faker::Company.industry,
            last_changed: Faker::Time.backward(days: 365, period: :evening).iso8601,
            notes: nil
          }
        ]
      }
    end

    def stub_update_business_service_channel_api
      stubbed_response = businessapp_update_response.to_json
      stub_request(:post, /#{Regexp.escape(Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:business_services])}/)
        .to_return(
          status: 200,
          body: businessapp_update_response.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )
      stubbed_response
    end

    def stub_impacts_response(impacted_service_ids)
      allow(Itam::Services::Cmdb::ImpactedServicesReader).to receive(:new).and_return(double('Reader', list: build_impacts_response(impacted_service_ids)))
    end

    def build_impacts_response(ids, generate_empty = false)
      {
        'meta' => {
          'page' => 1,
          'total_count' => 30,
          'per_page' => 30
        },
        'associations' => generate_empty ? [] : ids.map do |id|
          {
            'type' => 'businessapp',
            'id' => id.to_s,
            'name' => "asset_#{id}",
            'level' => 1,
            'health_status' => Itam::Constants::BUSINESS_SERVICE_HEALTH_STATUSES.values.sample
          }
        end
      }
    end
  end
end
