# frozen_string_literal: true
require_relative('../../spec_helper')
module Cloud
  class MockedResponse
    attr_reader :status, :headers, :body

    def initialize(status:, headers:, body:)
      @status = status
      @headers = headers
      @body = body
    end

    def key?(key)
      @body.key?(key.to_s)
    end
  end

  RSpec.describe AssetsController, v2_controller: true do

    routes { Asset::Engine.routes }
    include(Asset::AssetsTestHelper)
    include(Itil::ItilModuleHelper)
    include(AsyncApiJobsHelper)
    include(Workflow::SeedWfMethods)

    let(:app_response) do
      MockedResponse.new(status: 200, headers: { 'content-type' => 'application/json' }, body: { 'installations' => [{ 'id' => '743181', 'app_id' => '26518', 'version_id' => '458762', 'enabled' => true, 'settings' => { 'storeData' => [{ 'config_id' => 'e97ba14a35774cd1ac4d4fa48d130090' }] } }] })
    end
    let(:empty_app_response) do
      MockedResponse.new(status: 200, headers: { 'content-type' => 'application/json' }, body: { 'installations' => [] })
    end
    let(:request_client_instance) { instance_double(FreshRequest::Client) }

    before do
      initial_setup
    end

    before_all do
      RSpec::Mocks.with_temporary_scope do
        clear_catalog_items_workflows
        seed_cloud_action_items
      end
    end

    before(:each) do
      Cmdb::ConfigItem.all.each { |asset| asset.destroy }
      mock_orch_app_data
    end

    def extract_response(response)
      parse_response(response.body)['errors'].flat_map(&:to_a).to_h['message']
    end

    def expected_catalog_count(ref_id)
      Cloud::CloudConstants::CLOUD_CATALOG_ITEMS_MAP[ref_id].map { |_k, v| v }.size
    end

    def seed_cloud_action_items
      Sidekiq::Testing.inline! do
        allow_any_instance_of(Workflow::SeedWfMethods).to receive(:send_main_event_to_es).with(anything).and_return('success')
        @account.reload.enable_itam_deprecated_cloud_actions!
        message = { app_name: 'aws_cloud_discovery', config: { storeData: [] }, account_id: @account.id }
        SidekiqWorker.enqueue(Workflow::SeedOrchWfWorker, message)
      end
    end

    def clear_catalog_items_workflows
      Account.current.catalog_items.joins("INNER JOIN catalog_categories as cats ON cats.id = catalog_items.category_id AND cats.name = 'Cloud'").where("catalog_items.name like '% - AWS%'").each { |cat_item| cat_item.destroy! }
      Account.current.workflows.where("name like '% - AWS%'").each { |wf| wf.destroy! }
    end

    def mock_orch_app_data
      stub_source_account_id
      stub_memcache_keys
      stub_request_client
    end

    def stub_source_account_id
      allow_any_instance_of(Cmdb::ConfigItem).to receive(:get_source_account_id).and_return('e97ba14a35774cd1ac4d4fa48d130090')
    end

    def stub_memcache_keys
      allow(MemcacheKeys).to receive(:get_from_cache).with(MemcacheKeys.key(:cloud_management_apps_v1, @account.id)).and_return({ 26518 => app_response })
      allow(MemcacheKeys).to receive(:get_from_cache).and_call_original
    end

    def stub_request_client
      allow(controller).to receive(:request_client).and_return(request_client_instance)
      allow(request_client_instance).to receive(:get).and_return(app_response)
    end

    let(:cloud_ci_type) { @account.ci_types.cloud }

    describe('catalog-item') do
      before do
        @account.reload.enable_itam_deprecated_cloud_actions!
      end

      before(:each) do
        Current.private_api = true
      end

      it 'should seed cloud catalog items and workflows for take cloud actions feature' do
        supported_cloud_actions = Cloud::CloudConstants::CLOUD_CATALOG_ITEMS_MAP.map { |_k, v| v.map { |_a, b| b } }.flatten
        cloud_catalog_items = @account.catalog_items.joins('INNER JOIN catalog_categories ON catalog_categories.id = catalog_items.category_id').where('catalog_categories.name = ? and catalog_items.name in (?)', Cloud::CloudConstants::CLOUD_CATALOG_CATEGORY_NAME, supported_cloud_actions)
        cloud_workflows = @account.workflows.where('name in (?)', supported_cloud_actions)
        expect(cloud_catalog_items.size).to eq(13)
        expect(cloud_workflows.size).to eq(13)
      end

      it 'should render absent config item when fetching list of supported catalog item for a config item' do
        @account.reload.clear_itam_deprecated_cloud_actions!
        get(:render_catalog_item, controller_params(config_item_id: '1'))
        assert_response(400)
        expect(extract_response(response)).to eq('Either you do not have access to following assets or they do not exist: 1')
      end

      it 'should render appropriate error message if asset type of selected config item does not support take action functionality' do
        azure_app_gateway_ci_type_id = @account.ci_types.find_by(ref_id: 110210000000000)
        item = create_config_item({ ci_type_id: azure_app_gateway_ci_type_id.id, created_at: Time.zone.now - 1.day })
        item.source_mappings.create(source_id: 8, source_account_id: 'e97ba14a35774cd1ac4d4fa48d130090')
        get(:render_catalog_item, controller_params(config_item_id: item.id, app_id: 26518))
        assert_response(400)
        expect(extract_response(response)).to eq('Take action is not supported for asset type ' + azure_app_gateway_ci_type_id.label)
      end

      it 'should return list of supported catalog items for the supplied config item id of aws virtual machine type' do
        aws_vm_ci_type_id = @account.ci_types.find_by(ref_id: 110010025000000)
        item = create_config_item({ ci_type_id: aws_vm_ci_type_id.id, created_at: Time.zone.now - 1.day })
        item.source_mappings.create(source_id: 8, source_account_id: 'e97ba14a35774cd1ac4d4fa48d130090')
        expected_actions_count = Cloud::CloudConstants::CLOUD_CATALOG_ITEMS_MAP[item.ci_type.ref_id].map { |_k, v| v }.size
        get(:render_catalog_item, controller_params(config_item_id: item.id, app_id: 26518))
        assert_response(200)
        expect(parse_response(response.body)['catalog_items'].size).to eq(expected_actions_count)
      end

      it 'should return list of supported catalog items for the supplied config item id of aws disk type' do
        aws_disk_ci_type_id = @account.ci_types.find_by(ref_id: 110020025000000)
        item = create_config_item({ ci_type_id: aws_disk_ci_type_id.id, created_at: Time.zone.now - 1.day })
        item.source_mappings.create(source_id: 8, source_account_id: 'e97ba14a35774cd1ac4d4fa48d130090')
        get(:render_catalog_item, controller_params(config_item_id: item.id, app_id: 26518))
        assert_response(200)
        expect(parse_response(response.body)['catalog_items'].size).to eq(expected_catalog_count(item.ci_type.ref_id))
      end

      it 'should return list of supported catalog items for the supplied config item id of aws vpc' do
        aws_vpc_ci_type_id = @account.ci_types.find_by(ref_id: 110130005000000)
        item = create_config_item({ ci_type_id: aws_vpc_ci_type_id.id, created_at: Time.zone.now - 1.day })
        item.source_mappings.create(source_id: 8, source_account_id: 'e97ba14a35774cd1ac4d4fa48d130090')
        get(:render_catalog_item, controller_params(config_item_id: item.id, app_id: 26518))
        assert_response(200)
        expect(parse_response(response.body)['catalog_items'].size).to eq(expected_catalog_count(item.ci_type.ref_id))
      end

      it 'should return list of supported catalog items for the supplied config item id of aws subnet' do
        aws_subnet_ci_type_id = @account.ci_types.find_by(ref_id: 110140005000000)
        item = create_config_item({ ci_type_id: aws_subnet_ci_type_id.id, created_at: Time.zone.now - 1.day })
        item.source_mappings.create(source_id: 8, source_account_id: 'e97ba14a35774cd1ac4d4fa48d130090')
        get(:render_catalog_item, controller_params(config_item_id: item.id, app_id: 26518))
        assert_response(200)
        expect(parse_response(response.body)['catalog_items'].size).to eq(expected_catalog_count(item.ci_type.ref_id))
      end

      it 'should return list of supported catalog items for the supplied config item id of aws security group' do
        aws_security_group_ci_type_id = @account.ci_types.find_by(ref_id: 110080005000000)
        item = create_config_item({ ci_type_id: aws_security_group_ci_type_id.id, created_at: Time.zone.now - 1.day })
        item.source_mappings.create(source_id: 8, source_account_id: 'e97ba14a35774cd1ac4d4fa48d130090')
        get(:render_catalog_item, controller_params(config_item_id: item.id, app_id: 26518))
        assert_response(200)
        expect(parse_response(response.body)['catalog_items'].size).to eq(expected_catalog_count(item.ci_type.ref_id))
      end

      it 'should return list of supported catalog items for the supplied config item id of aws key pair' do
        aws_key_pair_ci_type_id = @account.ci_types.find_by(ref_id: 110160005000000)
        item = create_config_item({ ci_type_id: aws_key_pair_ci_type_id.id, created_at: Time.zone.now - 1.day })
        item.source_mappings.create(source_id: 8, source_account_id: 'e97ba14a35774cd1ac4d4fa48d130090')
        get(:render_catalog_item, controller_params(config_item_id: item.id, app_id: 26518))
        assert_response(200)
        expect(parse_response(response.body)['catalog_items'].size).to eq(expected_catalog_count(item.ci_type.ref_id))
      end

      it 'should return list of supported catalog items for the supplied config item id of aws image' do
        aws_image_ci_type_id = @account.ci_types.find_by(ref_id: 110060005000000)
        item = create_config_item({ ci_type_id: aws_image_ci_type_id.id, created_at: Time.zone.now - 1.day })
        item.source_mappings.create(source_id: 8, source_account_id: 'e97ba14a35774cd1ac4d4fa48d130090')
        get(:render_catalog_item, controller_params(config_item_id: item.id, app_id: 26518))
        assert_response(200)
        expect(parse_response(response.body)['catalog_items'].size).to eq(expected_catalog_count(item.ci_type.ref_id))
      end

      it 'should return error in case the supplied source account id of aws virtual machine type is incorrect' do
        aws_vm_ci_type_id = @account.ci_types.find_by(ref_id: 110010025000000)
        allow_any_instance_of(Cmdb::ConfigItem).to receive(:get_source_account_id).and_return('aws_test')
        item = create_config_item({ ci_type_id: aws_vm_ci_type_id.id, created_at: Time.zone.now - 1.day })
        item.source_mappings.create(source_id: 8, source_account_id: 'incorrect_id')
        get(:render_catalog_item, controller_params(config_item_id: item.id, app_id: 26518))
        assert_response(400)
        expect(extract_response(response)).to eq('The marketplace app config for selected asset ' + item.name + ' has been deleted')
      end

      it 'should return error in case the installed apps object is blank' do
        aws_vm_ci_type_id = @account.ci_types.find_by(ref_id: 110010025000000)
        allow(MemcacheKeys).to receive(:get_from_cache).with(MemcacheKeys.key(:cloud_management_apps_v1, @account.id)).and_return({ 26518 => empty_app_response })
        allow(request_client_instance).to receive(:get).and_return(empty_app_response)
        item = create_config_item({ ci_type_id: aws_vm_ci_type_id.id, created_at: Time.zone.now - 1.day })
        item.source_mappings.create(source_id: 8, source_account_id: 'e97ba14a35774cd1ac4d4fa48d130090')
        get(:render_catalog_item, controller_params(config_item_id: item.id, app_id: 26518))
        assert_response(400)
        expect(extract_response(response)).to eq('The marketplace app config for selected asset ' + item.name + ' has been deleted')
      end

      it 'handles exception in fetch_cloud_management_apps' do
        allow(controller).to receive(:request_client).and_raise(StandardError, 'HTTP call failed')
        aws_vm_ci_type_id = @account.ci_types.find_by(ref_id: 110010025000000)
        allow(MemcacheKeys).to receive(:get_from_cache).with(MemcacheKeys.key(:cloud_management_apps_v1, @account.id)).and_return(nil)
        allow(request_client_instance).to receive(:get).and_return(empty_app_response)
        item = create_config_item({ ci_type_id: aws_vm_ci_type_id.id, created_at: Time.zone.now - 1.day })
        item.source_mappings.create(source_id: 8, source_account_id: 'e97ba14a35774cd1ac4d4fa48d130090')
        get(:render_catalog_item, controller_params(config_item_id: item.id, app_id: 26518))
        assert_response(400)
        expect(extract_response(response)).to eq('The marketplace app config for selected asset ' + item.name + ' has been deleted')
      end

      it 'should render error if seeded cloud catalog items for take action functionality are absent' do
        @account.catalog_items.joins("INNER JOIN catalog_categories as cats ON cats.id = catalog_items.category_id AND cats.name = 'Cloud'").destroy_all
        # allow(MemcacheKeys).to receive(:get_from_cache).with(MemcacheKeys.key(:cloud_management_apps_v1, @account.id)).and_return({ 26518 => app_response })
        # allow(request_client_instance).to receive(:get).and_return(app_response)
        aws_image_ci_type_id = @account.ci_types.find_by(ref_id: 110060005000000)
        item = create_config_item({ ci_type_id: aws_image_ci_type_id.id, created_at: Time.zone.now - 1.day })
        item.source_mappings.create(source_id: 8, source_account_id: 'e97ba14a35774cd1ac4d4fa48d130090')
        get(:render_catalog_item, controller_params(config_item_id: item.id, app_id: 26518))
        assert_response(400)
        expect(extract_response(response)).to eq('Catalog items have been removed, please reach out to Freshservice support')
      end
    end
  end
end
