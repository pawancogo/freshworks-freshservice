# frozen_string_literal: true
require_relative '../../spec_helper'

describe Cmdb::ConfigItem do
  include Redis::OthersRedis
  include Cmdb::DiscoveryHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper

  before_all do
    @redis_key = Itil::RedisKeys::TOTAL_ASSETS % { account_id: @account.id }
    @itil_sub = @account.itil_subscription
    @computer_type_id = Cmdb::CiType.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:computer] }).id
    @hardware_type_id = Cmdb::CiType.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware] }).id
    @service_type_id = Cmdb::CiType.services.id
  end

  before do
    set_others_redis_key(@redis_key, @itil_sub.total_managed_assets)
  end

  describe '#asset create' do
    before do
      @prev_managed_assets_count = @itil_sub.total_managed_assets
    end

    it 'should increment the managed assets counter if an asset is created via discovery source' do
      RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL['Itil::ScanAgent']
      @account.config_items.create({ author_type: 'Itil::ScanAgent', author_id: get_scan_agent(true), ci_type_id: @computer_type_id, name: Faker::Lorem.characters(number: 30) })
      expect(get_others_redis_key(@redis_key).to_i).to eql(@prev_managed_assets_count + 1)
    end

    it 'should not increment the counter for discovered assets under excluded ci types' do
      other_devices_type_id = Cmdb::CiType.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:other_devices] }).id
      RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL['Itil::Probe']
      @account.config_items.create({ author_type: 'Itil::Probe', author_id: get_probe(true), ci_type_id: other_devices_type_id, name: Faker::Lorem.characters(number: 30) })
      expect(get_others_redis_key(@redis_key).to_i).to eql @prev_managed_assets_count
    end

    it 'should not increment the counter if an asset is created by user' do
      @account.config_items.create({ author_type: 'User', author_id: User.current&.id, ci_type_id: @computer_type_id, name: Faker::Lorem.characters(number: 30) })
      expect(get_others_redis_key(@redis_key).to_i).to eql @prev_managed_assets_count
    end

    it 'should create the asset in disabled state if the subscribed assets limit is reached' do
      set_others_redis_key(@redis_key, @itil_sub.asset_limit)
      allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
      RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL['Itil::ScanAgent']
      ci = @account.config_items.create({ author_type: 'Itil::ScanAgent', author_id: get_scan_agent(true), ci_type_id: @computer_type_id, name: Faker::Lorem.characters(number: 30) })
      expect(ci.reload.disabled).to be_truthy
      expect(get_others_redis_key(@redis_key).to_i).to eql @itil_sub.asset_limit
    end

    it 'should reset the managed assets counter key if unknown exception is raised after updating the redis' do
      allow_any_instance_of(Cmdb::ConfigItem).to receive(:assign_level_fields).and_raise(StandardError)
      RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL['Itil::ScanAgent']
      @account.config_items.create({ author_type: 'Itil::ScanAgent', author_id: get_scan_agent(true), ci_type_id: @computer_type_id, name: Faker::Lorem.characters(number: 30) }) rescue nil
      expect(get_others_redis_key(@redis_key)).to be_nil
    end

    it 'should not reset the managed assets counter key if unknown exception is raised before updating the redis' do
      allow_any_instance_of(Itil::ItilSubscription).to receive(:set_asset_count).and_raise(StandardError)
      RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL['Itil::ScanAgent']
      @account.config_items.create({ author_type: 'Itil::ScanAgent', author_id: get_scan_agent(true), ci_type_id: @computer_type_id, name: Faker::Lorem.characters(number: 30) }) rescue nil
      expect(get_others_redis_key(@redis_key)).not_to be_nil
    end

    it 'should not validate the create request for duplicate process identification' do
      expect_any_instance_of(Cmdb::ConfigItem).not_to receive(:discard_duplicate_process)
      expect_any_instance_of(Cmdb::ConfigItem).not_to receive(:push_ci_process_to_set)
      RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL['Itil::ScanAgent']
      @account.config_items.create({ author_type: 'Itil::ScanAgent', author_id: get_scan_agent(true), ci_type_id: @computer_type_id, name: Faker::Lorem.characters(number: 30) })
      expect(get_others_redis_key(@redis_key).to_i).to eql(@prev_managed_assets_count + 1)
    end

    it 'should not create an asset with existing asset tag when asset tag is marked unique' do
      time_now = Time.now.to_i
      asset_tag = "test_#{time_now}"
      duplicate_asset_tag = "tEsT_#{time_now}"
      set_field_as_mandatory(name: 'asset_tag', is_unique: true)
      current_asset_count = @account.config_items.count
      @account.config_items.create({ci_type_id: @service_type_id, name: Faker::Lorem.characters(number: 30), asset_tag: asset_tag})
      asset = @account.config_items.create({ci_type_id: @service_type_id, name: Faker::Lorem.characters(number: 30), asset_tag: duplicate_asset_tag})
      expect(@account.config_items.count).to be_eql(current_asset_count + 1)
      expect(asset.errors.full_messages.first).to be_eql('Asset Tag must be unique')
    end

    it 'should not create an asset with existing asset name when asset name is marked unique' do
      time_now = Time.now.to_i
      asset_name = "test_#{time_now}"
      duplicate_asset_name = "tEsT_#{time_now}"
      set_field_as_mandatory(name: 'name', is_unique: true)
      current_asset_count = @account.config_items.count
      @account.config_items.create({ci_type_id: @service_type_id, name: asset_name, asset_tag: Faker::Lorem.characters(number: 30)})
      asset = @account.config_items.create({ci_type_id: @service_type_id, name: duplicate_asset_name, asset_tag: Faker::Lorem.characters(number: 30)})
      expect(@account.config_items.count).to be_eql(current_asset_count + 1)
      expect(asset.errors.full_messages.first).to be_eql('Display Name must be unique')
    end

    it 'should create an asset with existing asset tag and name when asset tag and name is not marked unique' do
      time_now = Time.now.to_i
      asset_name, duplicate_asset_name = "test_asset_#{time_now}", "teSt_Asset_#{time_now}"
      asset_tag, duplicate_asset_tag = "test_#{time_now}", "tEsT_#{time_now}"
      set_field_as_mandatory(name: 'asset_tag', is_unique: false)
      set_field_as_mandatory(name: 'name', is_unique: false)
      current_asset_count = @account.config_items.count
      @account.config_items.create({ci_type_id: @service_type_id, name: asset_name, asset_tag: asset_tag})
      @account.config_items.create({ci_type_id: @service_type_id, name: duplicate_asset_name, asset_tag: duplicate_asset_tag})
      expect(@account.config_items.count).to be_eql(current_asset_count + 2)
    end

  end

  describe '#department_used_by' do
    let(:department_not_linked_to_user) { create_department }
    let(:users_department) { create_department }
    let(:requester) do
      user = add_new_user(@account)
      user.department_users.create!(department_id: users_department.id)
      user
    end

    after do
      RequestStore.store.delete(:channel_api)
    end

    context 'when used_by user is not a member of the asset department' do
      it 'adds base error when not a channel API request (covers departmet_used_by_error)' do
        asset = @account.config_items.build(
          ci_type_id: @service_type_id,
          name: Faker::Lorem.characters(number: 30),
          asset_tag: Faker::Lorem.characters(number: 20),
          department_id: department_not_linked_to_user.id,
          user_id: requester.id
        )
        expect(asset).not_to be_valid
        expect(asset.errors[:base]).to include(I18n.t('cmdb.departmet_used_by_error'))
      end

      it 'clears department_id and remains valid when channel API request (covers channel_api branch)' do
        RequestStore.store[:channel_api] = true
        asset = @account.config_items.build(
          ci_type_id: @service_type_id,
          name: Faker::Lorem.characters(number: 30),
          asset_tag: Faker::Lorem.characters(number: 20),
          department_id: department_not_linked_to_user.id,
          user_id: requester.id
        )
        expect(asset).to be_valid
        expect(asset.department_id).to be_nil
        expect(asset.user_id).to eq(requester.id)
      end

      it 'persists with nil department_id on create when channel API request' do
        RequestStore.store[:channel_api] = true
        asset = @account.config_items.create!(
          ci_type_id: @service_type_id,
          name: Faker::Lorem.characters(number: 30),
          asset_tag: Faker::Lorem.characters(number: 20),
          department_id: department_not_linked_to_user.id,
          user_id: requester.id
        )
        expect(asset.reload.department_id).to be_nil
        expect(asset.user_id).to eq(requester.id)
      end

      it 'clears mismatched department_id on update when channel API request' do
        RequestStore.store[:channel_api] = true
        asset = @account.config_items.create!(
          ci_type_id: @service_type_id,
          name: Faker::Lorem.characters(number: 30),
          asset_tag: Faker::Lorem.characters(number: 20),
          department_id: users_department.id,
          user_id: requester.id
        )
        asset.department_id = department_not_linked_to_user.id
        expect(asset.save).to be(true)
        expect(asset.reload.department_id).to be_nil
      end
    end
  end

  describe '#lookup field for assets - central payload changes' do
    before(:each) do
      @account.enable_itam_asset_custom_lookup!
      @product = create_itil_product
    end

    def create_lookup_field_for_source(data_source_id)
      create_ci_type_field({
                             label: "lf_#{Faker::Lorem.characters(number: 10)}",
                             ci_type_id: "#{@computer_type_id}",
                             col_type: 'dropdown',
                             field_type: 'custom_lookup',
                             table_name: 'cmdb_ci_level_2_fields',
                             column_name: 'lf_bigint_ci_01',
                             field_options: {data_source: data_source_id.to_s, conditions: []},
                             required: false
                           })
    end

    def setup_central_payload_test(lookup_field, level_field_attributes)
      Sidekiq::Worker.clear_all
      create_test_asset(level_field_attributes)
      v2_params = extract_v2_params_for_cmdb_config_item
      v2_response = generate_v2_response(v2_params)

      build_result(v2_response, lookup_field)
    end

    def create_test_asset(level_field_attributes)
      Sidekiq::Testing.fake! do
        @asset = create_config_item({
                                      name: Faker::Lorem.characters(number: 30),
                                      ci_type_id: @computer_type_id,
                                      level_field_attributes: level_field_attributes
                                    })
      end
    end

    def extract_v2_params_for_cmdb_config_item
      v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
      v2_params.map!(&:deep_symbolize_keys!)
      v2_params.find { |x| x[:args][0][:params][:class_name] == 'Cmdb::ConfigItem' }[:args][0][:params]
    end

    def generate_v2_response(v2_params)
      v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
      v2_obj.safe_send(:build_payload, v2_params)
    end

    def build_result(v2_response, lookup_field)
      {
        properties: v2_response.dig(:payload, :model_properties, :type_fields).find { |field| field[:id] == lookup_field.id },
        changes: v2_response.dig(:payload, :changes, :model_changes, :type_fields)&.dig(lookup_field.name.to_sym)
      }
    end

    LookupFields::Constants::DATA_SOURCES.each do |data_source_id, data_source_token, _, data_source_class, _|
      context "with data source: #{data_source_token} (id: #{data_source_id})" do
        let(:lookup_field) { create_lookup_field_for_source(data_source_id) }
        let(:lookup_value_id) { 123 }
        let(:lookup_entity_name) { "Lookup Entity #{data_source_token}" }
        let(:lookup_response) { {id: lookup_value_id, value: lookup_entity_name} }

        it 'sends name for related lookup field value instead of id in central payload' do
          # Setup stubs based on data source type
          if data_source_token == :agent_groups
            agent_group = double('group', name: lookup_entity_name)
            allow(data_source_class.constantize).to receive(:find).with(lookup_value_id).and_return(agent_group)
          else
            allow_any_instance_of(Cmdb::ConfigItem).to receive(:get_value_by_lookup_field_name)
                                                         .with(lookup_field.name, lookup_value_id)
                                                         .and_return(lookup_response)
          end
          # Mock the lookup field value retrieval
          allow_any_instance_of(Cmdb::ConfigItem).to receive(:get_value_by_lookup_field)
                                                       .with(lookup_field, lookup_value_id)
                                                       .and_return(lookup_response)

          level_field_attributes = {
            "asset_state_#{@hardware_type_id}": rand(1..5),
            "product_#{@hardware_type_id}": @product.id,
            "serial_number_#{@hardware_type_id}": @test_serial_number,
            "mac_address_#{@computer_type_id}": @test_mac_address,
            "uuid_#{@computer_type_id}": @test_uuid,
            "#{lookup_field.name}": lookup_value_id
          }

          result = setup_central_payload_test(lookup_field, level_field_attributes)

          # Verify the correct name is used in the payload
          expect(result[:properties][:value]).to eq(lookup_entity_name)
          expect(result[:changes][1][1]).to eq(lookup_entity_name) if result[:changes]
        end

        it 'handles nil values for lookup fields in central payload' do
          # Setup stubs for nil lookup value
          if data_source_token == :agent_groups
            allow(data_source_class.constantize).to receive(:find).with(nil).and_return(nil)
          else
            allow_any_instance_of(Cmdb::ConfigItem).to receive(:get_value_by_lookup_field_name)
                                                         .with(lookup_field.name, nil)
                                                         .and_return(nil)
          end

          level_field_attributes = {
            "asset_state_#{@hardware_type_id}": rand(1..5),
            "product_#{@hardware_type_id}": @product.id,
            "#{lookup_field.name}": nil
          }

          result = setup_central_payload_test(lookup_field, level_field_attributes)
          expect(result[:properties][:value]).to be_nil
        end

        it "handles nil values from fetch_field_value's database sql query and get_value_by_lookup_field_name lookup fields in central payload" do
          # Setup stubs for nil lookup value
          if data_source_token == :agent_groups
            allow(data_source_class.constantize).to receive(:find).with(lookup_value_id).and_return(nil)
          else
            allow_any_instance_of(Cmdb::ConfigItem).to receive(:get_value_by_lookup_field_name)
                                                         .with(lookup_field.name, lookup_value_id)
                                                         .and_return(nil)
          end

          level_field_attributes = {
            "asset_state_#{@hardware_type_id}": rand(1..5),
            "product_#{@hardware_type_id}": @product.id,
            "#{lookup_field.name}": lookup_value_id
          }

          result = setup_central_payload_test(lookup_field, level_field_attributes)
          expect(result[:properties][:value]).to be_nil
        end
      end
    end
  end

  describe '#asset pricing v2' do
    context 'when asset pricing v2 flag exists' do
      before(:each) do
        @account.enable_itam_asset_pricing_v2!
        @current_count = @itil_sub.total_managed_assets
        set_others_redis_key(@redis_key, @itil_sub.total_managed_assets)
      end

      after(:each) do
        @account.clear_itam_asset_pricing_v2!
        remove_others_redis_key(@redis_key)
      end

      context 'increment/decrement - basic' do
        it 'should consider User creation as managed source' do
          ci = @account.config_items.create({ ci_type_id: @computer_type_id, name: Faker::Lorem.characters(number: 30) })
          expect(@itil_sub.total_managed_assets).to eql(@current_count + 1)
          expect(get_others_redis_key(@redis_key).to_i).to eql(@current_count.to_i + 1)
          ci.update(deleted: true)
          expect(@itil_sub.total_managed_assets).to eql(@current_count)
          expect(get_others_redis_key(@redis_key).to_i).to eql(@current_count.to_i)
        end

        it 'should consider service type asset creation as managed asset' do
          ci = @account.config_items.create({ ci_type_id: @service_type_id, name: Faker::Lorem.characters(number: 30) })
          expect(@itil_sub.total_managed_assets).to eql(@current_count + 1)
          expect(get_others_redis_key(@redis_key).to_i).to eql(@current_count.to_i + 1)
          ci.update(deleted: true)
          expect(@itil_sub.total_managed_assets).to eql(@current_count)
          expect(get_others_redis_key(@redis_key).to_i).to eql(@current_count.to_i)
        end

        it 'should not increment/decrement count when non managed asset key changes happen' do
          ci = @account.config_items.create({ ci_type_id: @service_type_id, name: Faker::Lorem.characters(number: 30) })
          expect(@itil_sub.total_managed_assets).to eql(@current_count + 1)
          expect(get_others_redis_key(@redis_key).to_i).to eql(@current_count.to_i + 1)
          ci.update(name: 'name changed')
          expect(@itil_sub.total_managed_assets).to eql(@current_count + 1)
          expect(get_others_redis_key(@redis_key).to_i).to eql(@current_count.to_i + 1)
        end

        it 'should consider s3 type asset creation as 0.1 for managed asset calc' do
          ci = @account.config_items.create({ ci_type_id: Cmdb::CiType.aws_s3_bucket.id, name: Faker::Lorem.characters(number: 30) })
          expect(@itil_sub.total_managed_assets).to eql(@current_count + 0.1)
          expect(get_others_redis_key(@redis_key).to_f).to eql(@current_count + 0.1)
          ci.update(deleted: true)
          expect(@itil_sub.total_managed_assets).to eql(@current_count)
          expect(get_others_redis_key(@redis_key).to_i).to eql(@current_count.to_i)
        end

        it 'should consider s3 type change to other type and tally 0.9 for managed asset calc' do
          ci = @account.config_items.create({ ci_type_id: Cmdb::CiType.aws_s3_bucket.id, name: Faker::Lorem.characters(number: 30) })
          expect(@itil_sub.total_managed_assets).to eql(@current_count + 0.1)
          expect(get_others_redis_key(@redis_key).to_f).to eql(@current_count + 0.1)
          ci.update(ci_type_id: @service_type_id)
          expect(@itil_sub.total_managed_assets).to eql(@current_count + 1.0) # 0.1 + 0.9
          expect(get_others_redis_key(@redis_key).to_i).to eql(@current_count.to_i + 1)
          ci.update(ci_type_id: Cmdb::CiType.aws_s3_bucket.id)
          expect(@itil_sub.total_managed_assets).to eql(@current_count + 0.1) # reducing 0.9 from previously added count
          expect(get_others_redis_key(@redis_key).to_f).to eql(@current_count + 0.1)
        end

        it 'should not inc/decrement count when asset type change happens without s3' do
          ci = @account.config_items.create({ ci_type_id: Cmdb::CiType.computer.id, name: Faker::Lorem.characters(number: 30) })
          expect(@itil_sub.total_managed_assets).to eql(@current_count + 1)
          expect(get_others_redis_key(@redis_key).to_i).to eql(@current_count.to_i + 1)
          @account.users.last.make_current
          ci.update(ci_type_id: Cmdb::CiType.hardware.id)
          expect(@itil_sub.total_managed_assets).to eql(@current_count + 1)
          expect(get_others_redis_key(@redis_key).to_i).to eql(@current_count.to_i + 1)
          User.reset_current
        end
      end

      context 'managed assets calc - advanced' do
        before(:each) do
          @account.enable_itam_advanced!
        end

        after(:each) do
          @account.clear_itam_advanced!
          RequestStore.store[:discovery_author] = nil
        end

        it 'should consider User creation as managed source' do
          ci = @account.config_items.create({ ci_type_id: @computer_type_id, name: Faker::Lorem.characters(number: 30) })
          expect(@itil_sub.total_managed_assets).to eql(@current_count + 1)
          expect(get_others_redis_key(@redis_key).to_i).to eql(@current_count.to_i + 1)
          ci.update(deleted: true)
          expect(@itil_sub.total_managed_assets).to eql(@current_count)
          expect(get_others_redis_key(@redis_key).to_i).to eql(@current_count.to_i)
        end

        it 'should consider service type asset creation as managed asset' do
          ci = @account.config_items.create({ ci_type_id: @service_type_id, name: Faker::Lorem.characters(number: 30) })
          expect(@itil_sub.total_managed_assets).to eql(@current_count + 1)
          expect(get_others_redis_key(@redis_key).to_i).to eql(@current_count.to_i + 1)
          ci.update(deleted: true)
          expect(@itil_sub.total_managed_assets).to eql(@current_count)
          expect(get_others_redis_key(@redis_key).to_i).to eql(@current_count.to_i)
        end

        it 'should not increment/decrement count when non managed asset key changes happen' do
          ci = @account.config_items.create({ ci_type_id: @service_type_id, name: Faker::Lorem.characters(number: 30) })
          expect(@itil_sub.total_managed_assets).to eql(@current_count + 1)
          expect(get_others_redis_key(@redis_key).to_i).to eql(@current_count.to_i + 1)
          ci.update(name: 'name changed')
          expect(@itil_sub.total_managed_assets).to eql(@current_count + 1)
          expect(get_others_redis_key(@redis_key).to_i).to eql(@current_count.to_i + 1)
        end

        it 'should consider s3 type asset creation as 0.1 for managed asset calc' do
          ci = @account.config_items.create({ ci_type_id: Cmdb::CiType.aws_s3_bucket.id, name: Faker::Lorem.characters(number: 30) })
          expect(@itil_sub.total_managed_assets).to eql(@current_count + 0.1)
          expect(get_others_redis_key(@redis_key).to_f).to eql(@current_count + 0.1)
          ci.update(deleted: true)
          expect(@itil_sub.total_managed_assets).to eql(@current_count)
          expect(get_others_redis_key(@redis_key).to_i).to eql(@current_count.to_i)
        end

        it 'should not consider D42 created asset as managed source' do
          RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL['Device 42']
          ci = @account.config_items.create({ author_type: 'Device 42', author_id: get_scan_agent(true), ci_type_id: @computer_type_id, name: Faker::Lorem.characters(number: 30) })
          expect(@itil_sub.total_managed_assets).to eql(@current_count)
          ci.update(name: 'test asset')
          expect(@itil_sub.total_managed_assets).to eql(@current_count)
          ci.update(deleted: true)
          expect(@itil_sub.total_managed_assets).to eql(@current_count)
        end

        it 'should not consider D42 touched asset as managed source' do
          RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL['Itil::ScanAgent']
          ci = @account.config_items.create({ author_type: 'Itil::ScanAgent', author_id: get_scan_agent(true), ci_type_id: @computer_type_id, name: Faker::Lorem.characters(number: 30) })
          expect(@itil_sub.total_managed_assets).to eql(@current_count + 1)
          RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL['Device 42']
          ci.update(name: 'test')
          expect(@itil_sub.total_managed_assets).to eql(@current_count)
        end
      end
    end
  end

  describe '#advanced itam' do

    before do
      @prev_managed_assets_count = @itil_sub.total_managed_assets
    end

    it 'should return managed assets as 0 if account is in advanced itam mode when' do
      RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL['Itil::ScanAgent']
      ci = @account.config_items.create({ author_type: 'Itil::ScanAgent', author_id: get_scan_agent(true), ci_type_id: @computer_type_id, name: Faker::Lorem.characters(number: 30) })
      expect(@itil_sub.total_managed_assets).to eql(@prev_managed_assets_count + 1)
      @account.enable_itam_advanced!
      ci.update(name: 'testing redis inc')
      expect(@itil_sub.total_managed_assets).to be(0)
      @account.clear_itam_advanced!
    end
  end

  describe '#asset destroy' do
    it 'should decrement the counter on destroying a managed asset' do
      RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL['Itil::ScanAgent']
      managed_asset = @account.config_items.create({ author_type: 'Itil::ScanAgent', author_id: get_scan_agent(true), ci_type_id: @computer_type_id, name: Faker::Lorem.characters(number: 30) })
      prev_managed_ci_count = @itil_sub.total_managed_assets
      managed_asset.destroy
      expect(get_others_redis_key(@redis_key).to_i).to eql(prev_managed_ci_count - 1)
    end

    it 'should not decrement the counter on destroying an unmanaged asset' do
      prev_managed_ci_count = @itil_sub.total_managed_assets
      asset = @account.config_items.create({ author_type: 'User', author_id: User.current&.id, ci_type_id: @computer_type_id, name: Faker::Lorem.characters(number: 30) })
      asset.destroy
      expect(get_others_redis_key(@redis_key).to_i).to eql prev_managed_ci_count
    end
  end

  describe '#asset update' do
    it 'should trigger duplicate process identifer methods' do
      expect_any_instance_of(Cmdb::ConfigItem).to receive(:discard_duplicate_process).once
      expect_any_instance_of(Cmdb::ConfigItem).to receive(:push_ci_process_to_set).once
      RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL['Itil::Probe']
      ci = @account.config_items.create({ author_type: 'Itil::Probe', author_id: get_probe(true), ci_type_id: @computer_type_id, name: Faker::Lorem.characters(number: 30) })
      ci.update(deleted: true)
      expect(ci.reload.deleted).to be_truthy
    end

    it 'should discard the transaction if duplicate process is found due to race' do
      redis_set = Redis::RedisKeys.key(:managed_asset_transactions, Account.current.id)
      RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL['Itil::ScanAgent']
      ci = @account.config_items.create({ author_type: 'Itil::ScanAgent', author_id: get_scan_agent(true), ci_type_id: @computer_type_id, name: Faker::Lorem.characters(number: 30) })
      get_others_redis_sadd(redis_set, "#{ci.display_id}:#{Cmdb::CmdbConstants::ASSETS_COUNTER_DECREMENT}")
      error_msg = "Race condition observed for account: #{@account.id}, display_id: #{ci.display_id} operation: #{Cmdb::CmdbConstants::ASSETS_COUNTER_DECREMENT}"
      expect(Rails.logger).to receive(:error).with(error_msg)
      ci.update(deleted: true)
      expect(ci.reload.deleted).to be_falsey
      remove_others_redis_key(redis_set)
    end

    it 'should not decrement the counter on deleting a discovered asset under excluded ci types' do
      other_devices_type_id = Cmdb::CiType.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:other_devices] }).id
      RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL['Itil::Probe']
      ci = @account.config_items.create({ author_type: 'Itil::Probe', author_id: get_probe(true), ci_type_id: other_devices_type_id, name: Faker::Lorem.characters(number: 30) })
      prev_managed_ci_count = @itil_sub.total_managed_assets
      ci.update(deleted: true)
      expect(ci.reload.deleted).to be_truthy
      expect(get_others_redis_key(@redis_key).to_i).to eql prev_managed_ci_count
    end

    it 'should unlink scan agent if linked asset is not of supported asset type after update' do
      sc_agent = create_scan_agent('windows', nil, false)
      linked_asset = sc_agent.config_item
      current_impact = linked_asset.impact
      impact_to_update = [Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS.to_h.values - [current_impact]].sample
      allow_any_instance_of(Cmdb::ConfigItem).to receive(:managed_by_native_sources?).and_return(true)
      allow_any_instance_of(Cmdb::ConfigItem).to receive(:scan_agent_supported_ci_type?).and_return(false)
      linked_asset.update(impact: impact_to_update)
      expect(sc_agent.reload.config_item_id).to be_nil
    end

    it 'should not update an asset with existing asset tag when asset tag is marked unique' do
      time_now = Time.now.to_i
      asset_tag = "test_#{time_now}"
      duplicate_asset_tag = "tEsT_#{time_now}"
      set_field_as_mandatory(name: 'asset_tag', is_unique: true)
      @account.config_items.create({ci_type_id: @service_type_id, name: Faker::Lorem.characters(number: 30), asset_tag: asset_tag})
      asset = @account.config_items.create({ci_type_id: @service_type_id, name: Faker::Lorem.characters(number: 30), asset_tag: Faker::Lorem.characters(number: 30)})
      asset.update(asset_tag: duplicate_asset_tag)
      expect(asset.reload.asset_tag).not_to be_eql(duplicate_asset_tag)
      expect(asset.errors.full_messages.first).to be_eql('Asset Tag must be unique')
    end

    it 'should not update an asset with existing asset name when asset name is marked unique' do
      time_now = Time.now.to_i
      asset_name = "test_#{time_now}"
      duplicate_asset_name = "tEsT_#{time_now}"
      set_field_as_mandatory(name: 'name', is_unique: true)
      @account.config_items.create({ci_type_id: @service_type_id, name: asset_name, asset_tag: Faker::Lorem.characters(number: 30)})
      asset = @account.config_items.create({ci_type_id: @service_type_id, name: Faker::Lorem.characters(number: 30), asset_tag: Faker::Lorem.characters(number: 30)})
      asset.update(name: duplicate_asset_name)
      expect(asset.reload.name).not_to be_eql(duplicate_asset_name)
      expect(asset.errors.full_messages.first).to be_eql('Display Name must be unique')
    end

    it 'should update an asset with existing asset tag and name when asset tag and name is not marked unique' do
      time_now = Time.now.to_i
      asset_name, duplicate_asset_name = "test_asset_#{time_now}", "teSt_Asset_#{time_now}"
      asset_tag, duplicate_asset_tag = "test_#{time_now}", "tEsT_#{time_now}"
      set_field_as_mandatory(name: 'asset_tag', is_unique: false)
      set_field_as_mandatory(name: 'name', is_unique: false)
      @account.config_items.create({ci_type_id: @service_type_id, name: asset_name, asset_tag: asset_tag})
      asset = @account.config_items.create({ci_type_id: @service_type_id, name: Faker::Lorem.characters(number: 30), asset_tag: Faker::Lorem.characters(number: 30)})
      asset.update(name: duplicate_asset_name, asset_tag: duplicate_asset_tag)
      expect(asset.reload.name).to be_eql(duplicate_asset_name)
      expect(asset.asset_tag).to be_eql(duplicate_asset_tag)
    end

    it 'should push to central with empty changes when update payload has only empty type_fields as change' do
      name = Faker::Lorem.characters(number: 30)
      @account.config_items.create({ci_type_id: @computer_type_id, name: name})
      allow_any_instance_of(Cmdb::ConfigItem).to receive(:changes).and_return({type_fields: {}})
      expect_any_instance_of(Cmdb::ConfigItem).to receive(:push_to_central_v2)
      ci = Cmdb::ConfigItem.find_by(name: name)
      ci.save
    end

    context 'Update association ES' do
      it 'should enqueue bulk search reindex job for ticket/change/release association when there is update in name' do
        ci = @account.config_items.create({ author_type: 'Itil::ScanAgent', author_id: get_scan_agent(true), ci_type_id: @computer_type_id, name: Faker::Lorem.characters(number: 30), deleted: true })
        Sidekiq::Testing.fake! do
          Sidekiq::Worker.clear_all
          ci.update(name: Faker::Lorem.words(number: 2).join(' '))
          es_bulk_jobs = Sidekiq::Worker.jobs.select { |job| job['queue'] == 'es_bulk_index' }
          expect(es_bulk_jobs.size).to be_eql(5) # 2 each for ticket, change (Asset+Service) and 1 for release (Asset)
        end
      end
    end

    context 'unmanaged to managed transition' do
      before do
        RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL['Itil::ScanAgent']
      end

      it 'should increment the counter if a deleted managed asset is restored' do
        ci = @account.config_items.create({ author_type: 'Itil::ScanAgent', author_id: get_scan_agent(true), ci_type_id: @computer_type_id, name: Faker::Lorem.characters(number: 30), deleted: true })
        prev_managed_ci_count = @itil_sub.total_managed_assets
        ci.update(deleted: false)
        expect(ci.reload.deleted).to be_eql(false)
        expect(get_others_redis_key(@redis_key).to_i).to eql(prev_managed_ci_count + 1)
      end

      it 'should not increment the counter if assets limit is reached during restore' do
        ci = @account.config_items.create({ author_type: 'Itil::ScanAgent', author_id: get_scan_agent(true), ci_type_id: @computer_type_id, name: Faker::Lorem.characters(number: 30), deleted: true })
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        set_others_redis_key(@redis_key, @itil_sub.asset_limit)
        ci.update(deleted: false)
        expect(ci.reload.deleted).to be_eql(true)
        expect(get_others_redis_key(@redis_key).to_i).to eql @itil_sub.asset_limit
      end

      it 'should not increment the counter if assets limit is reached before the restore transaction' do
        ci = @account.config_items.create({ author_type: 'Itil::ScanAgent', author_id: get_scan_agent(true), ci_type_id: @computer_type_id, name: Faker::Lorem.characters(number: 30), deleted: true })
        set_others_redis_key(@redis_key, @itil_sub.asset_limit)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        allow_any_instance_of(Itil::ItilSubscription).to receive(:asset_limit_reached?).and_return(false)
        ci.update(deleted: false)
        expect(ci.errors.full_messages.first).to be_eql('Asset limit reached')
        expect(ci.reload.deleted).to be_truthy
        expect(get_others_redis_key(@redis_key).to_i).to eql @itil_sub.asset_limit
      end

      it 'should increment the counter if a disabled managed asset is restored' do
        set_others_redis_key(@redis_key, @itil_sub.asset_limit)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        ci = @account.config_items.create({ author_type: 'Itil::ScanAgent', author_id: get_scan_agent(true), ci_type_id: @computer_type_id, name: Faker::Lorem.characters(number: 30) })
        prev_managed_ci_count = @itil_sub.total_managed_assets
        set_others_redis_key(@redis_key, @itil_sub.total_managed_assets)
        ci.update(disabled: false)
        expect(ci.reload.disabled).to be_falsey
        expect(get_others_redis_key(@redis_key).to_i).to eql(prev_managed_ci_count + 1)
      end

      it 'should increment the counter if a user created asset is updated by discovery' do
        RequestStore.store[:discovery_author] = nil
        ci = @account.config_items.create({ author_type: 'User', author_id: User.current&.id, ci_type_id: @computer_type_id, name: Faker::Lorem.characters(number: 30) })
        prev_managed_ci_count = @itil_sub.total_managed_assets
        RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL['Itil::ScanAgent']
        ci.update({ name: Faker::Lorem.characters(number: 30) })
        expect(ci.reload.sources.map { |source| source['value'] }).to include(Cmdb::CmdbHelper::AUTHORS_LABEL['Itil::ScanAgent'])
        expect(get_others_redis_key(@redis_key).to_i).to eql(prev_managed_ci_count + 1)
      end

      it 'should increment the counter on enabling discovery for an asset' do
        ci = @account.config_items.create({ author_type: 'Itil::ScanAgent', author_id: get_scan_agent(true), ci_type_id: @computer_type_id, name: Faker::Lorem.characters(number: 30), is_discovery_enabled: false })
        prev_managed_ci_count = @itil_sub.total_managed_assets
        ci.update(is_discovery_enabled: true)
        expect(ci.reload.is_discovery_enabled).to be_truthy
        expect(get_others_redis_key(@redis_key).to_i).to eql(prev_managed_ci_count + 1)
      end
    end

    context 'managed to unmanaged transition' do
      before do
        RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL['Itil::ScanAgent']
        @managed_ci = @account.config_items.create({ author_type: 'Itil::ScanAgent', author_id: get_scan_agent(true), ci_type_id: @computer_type_id, name: Faker::Lorem.characters(number: 30) })
        @prev_managed_cis_count = @itil_sub.total_managed_assets
      end

      it 'should decrement the counter if a managed asset is deleted' do
        @managed_ci.update(deleted: true)
        expect(get_others_redis_key(@redis_key).to_i).to eql(@prev_managed_cis_count - 1)
      end

      it 'should decrement the counter on disabling discovery for an asset' do
        @managed_ci.update(is_discovery_enabled: false)
        expect(get_others_redis_key(@redis_key).to_i).to eql(@prev_managed_cis_count - 1)
      end

      it 'should not disable discovery when it has asset limit' do
        @managed_ci.update(disabled: true)
        expect(@managed_ci.reload.disabled).to be_falsey
      end

      it 'should disable discovery when it has asset limit and is from workspace archival' do
        @managed_ci.update(disabled: true, from_workspace_archival: true)
        expect(@managed_ci.reload.disabled).to be_truthy
      end
    end

    context 'generate api_name based on the unique attributes' do
      before do
        others_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:others]).id
        @other_asset = @account.config_items.create({ author_type: 'Itil::ScanAgent', author_id: get_scan_agent(true), ci_type_id: others_type_id, name: Faker::Lorem.characters(number: 30) })
      end

      it 'returns empty value for serial number, mac_address, ip_address, cloud_item_id attributes for the others type asset' do
        expect(@other_asset.serial_number_attribute).to be_nil
        expect(@other_asset.primary_mac_address_attribute).to be_nil
        expect(@other_asset.ip_address_attribute).to be_nil
        expect(@other_asset.cloud_item_id_attribute).to be_nil
      end
    end
  end

  describe 'identifier_hash' do

    let(:product) { create_itil_product }

    before_all do
      @aws_vm_type = Cmdb::CiType.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:aws_vm] })
      @test_serial_number, @test_mac_address, @test_uuid = 'abc', '192.168.0.1', 'xyz-abc'
      @hardware_ci_type_ref_id = Cmdb::CiType.hardware.ref_id
    end

    context 'create and update cases for computer asset type' do

      before(:each) do
        @test_computer_asset = create_config_item({ name: "test_asset_#{Time.now.to_i}", ci_type_id: @computer_type_id, level_field_attributes: { "asset_state_#{@hardware_type_id}" => rand(1..5) , "product_#{@hardware_type_id}" => product.id, "serial_number_#{@hardware_type_id}" => @test_serial_number, "mac_address_#{@computer_type_id}" => @test_mac_address, "uuid_#{@computer_type_id}" => @test_uuid } })
      end

      it 'should assign identifier_hash when computer asset is created' do
        expected_identifier_hash = Digest::MD5.hexdigest("#{@test_serial_number}-#{@test_mac_address}-#{@test_uuid}-#{@hardware_ci_type_ref_id}")
        expect(@test_computer_asset.identifier_hash).to eql(expected_identifier_hash)
      end

      it 'should not set identifier_hash when computer asset is created and serial_number is not set' do
        test_computer_asset = create_config_item({ name: "test_asset_#{Time.now.to_i}", ci_type_id: @computer_type_id, level_field_attributes: { "asset_state_#{@hardware_type_id}" => rand(1..5) , "product_#{@hardware_type_id}" => product.id, "serial_number_#{@hardware_type_id}" => nil, "mac_address_#{@computer_type_id}" => @test_mac_address, "uuid_#{@computer_type_id}" => @test_uuid } })
        expect(test_computer_asset.identifier_hash).to be_nil
      end

      it 'should set identifier_hash to null if serial_number value is updated to null' do
        updated_serial_number = nil
        @test_computer_asset.update(level_field_attributes: { "serial_number_#{@hardware_type_id}" => updated_serial_number } )
        expect(@test_computer_asset.reload.identifier_hash).to be_nil
      end

      it 'should update identifier hash when all fields are updated that are required for computing hash' do
        updated_serial_number, updated_mac_address, updated_uuid = 'cba', '192.168.0.2', 'abc-xyz'
        @test_computer_asset.update(level_field_attributes: { "serial_number_#{@hardware_type_id}" => updated_serial_number, "mac_address_#{@computer_type_id}" => updated_mac_address, "uuid_#{@computer_type_id}" => updated_uuid } )
        expected_identifier_hash = Digest::MD5.hexdigest("#{updated_serial_number}-#{updated_mac_address}-#{updated_uuid}-#{@hardware_ci_type_ref_id}")
        expect(@test_computer_asset.reload.identifier_hash).to eql(expected_identifier_hash)
      end

      it 'should update identifier hash when single field is updated that is required for computing hash' do
        updated_serial_number = 'cba'
        @test_computer_asset.update(level_field_attributes: { "serial_number_#{@hardware_type_id}" => updated_serial_number})
        expected_identifier_hash = Digest::MD5.hexdigest("#{updated_serial_number}-#{@test_mac_address}-#{@test_uuid}-#{@hardware_ci_type_ref_id}")
        expect(@test_computer_asset.reload.identifier_hash).to eql(expected_identifier_hash)
      end

      it 'should update identifier hash when field value is nullified that is required for computing hash' do
        updated_mac_address = nil
        @test_computer_asset.update(level_field_attributes: { "mac_address_#{@computer_type_id}" => updated_mac_address})
        expected_identifier_hash = Digest::MD5.hexdigest("#{@test_serial_number}-#{@test_uuid}-#{@hardware_ci_type_ref_id}")
        expect(@test_computer_asset.reload.identifier_hash).to eql(expected_identifier_hash)
      end

    end

    context 'SNMP asset type' do

      %w(printer router switch firewall access_point snmp).each_with_index do |snmp_type, i|
        it "should assign identifier_hash when #{snmp_type} asset is created" do
          test_snmp_serial_number, test_snmp_mac_address = "abc-#{i}", "192.168.0.#{i}"
          snmp_asset_type = Cmdb::CiType.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[snmp_type.to_sym] })
          test_snmp_asset = create_config_item({ name: "test_asset_#{Time.now.to_i}", ci_type_id: snmp_asset_type.id, level_field_attributes: { "serial_number_#{@hardware_type_id}" => test_snmp_serial_number, "mac_address_#{snmp_asset_type.id}" => test_snmp_mac_address } })
          expected_identifier_hash = Digest::MD5.hexdigest("#{test_snmp_serial_number}-#{test_snmp_mac_address}-#{@hardware_ci_type_ref_id}")
          expect(test_snmp_asset.identifier_hash).to eql(expected_identifier_hash)
        end

        it "should not set identifier_hash when #{snmp_type} asset is created and serial_number is not set" do
          test_snmp_mac_address = "192.168.0.#{i}"
          snmp_asset_type = Cmdb::CiType.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[snmp_type.to_sym] })
          test_snmp_asset = create_config_item({ name: "test_asset_#{Time.now.to_i}", ci_type_id: snmp_asset_type.id, level_field_attributes: { "serial_number_#{@hardware_type_id}" => nil, "mac_address_#{snmp_asset_type.id}" => test_snmp_mac_address } })
          expect(test_snmp_asset.identifier_hash).to be_nil
        end
      end

    end

    it 'should not create an duplicate asset when two asset has same identifier_hash' do
      test_asset_names = []
      allow_any_instance_of(Cmdb::ConfigItem).to receive(:serial_number_occupied?).and_return(false)
      2.times do |i|
        test_asset_names << "test_asset_#{Time.now.to_i}"
        create_config_item({ name: test_asset_names[i - 1], ci_type_id: @computer_type_id, level_field_attributes: { "asset_state_#{@hardware_type_id}" => rand(1..5) , "product_#{@hardware_type_id}" => product.id, "serial_number_#{@hardware_type_id}" => @test_serial_number, "mac_address_#{@computer_type_id}" => @test_mac_address, "uuid_#{@computer_type_id}" => @test_uuid } })
      end
      expect(Cmdb::ConfigItem.where(name: test_asset_names).count).to eq(1)
    end

    it 'should not update identifier hash when cloud asset touched by probe/scan_agent is updated by other sources' do
      test_cloud_asset = @account.config_items.create({ name: "test_cloud_asset_#{Time.now.to_i}", ci_type_id: @aws_vm_type.id, author_type: 'Itil::ScanAgent', level_field_attributes: { "item_id_#{@aws_vm_type.parent_ci_type}" => 'INS1234TANCE' }, from_discovery: true, identifier_hash: Asset::AssetMd5HashGenerator.call([@test_serial_number, @test_mac_address, @test_uuid, Cmdb::CiType.cloud.ref_id]) })
      test_cloud_asset.reload.update(level_field_attributes: { "item_id_#{@aws_vm_type.parent_ci_type}" => 'INSTANCE-1234' })
      expected_identifier_hash = Digest::MD5.hexdigest("#{@test_serial_number}-#{@test_mac_address}-#{@test_uuid}-#{Cmdb::CiType.cloud.ref_id}")
      expect(test_cloud_asset.reload.identifier_hash).to eql(expected_identifier_hash)
    end

    it 'should not generate identifier for not supported types' do
      consumable_type = Cmdb::CiType.consumable
      test_consumable_asset = create_config_item({ name: "test_asset_#{Time.now.to_i}", ci_type_id: consumable_type.id, level_field_attributes: {"state_#{consumable_type.id}" => rand(1..5) , "product_#{consumable_type.id}" => product.id}})
      expect(test_consumable_asset.identifier_hash).to be_nil
    end
  end

  context 'initialize_meta before destroy' do
    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Service with nil meta is destroyed without raising error
    # Impact: Ensures destroy callback handles nil meta gracefully
    it 'does not raise error when a service with nil meta is destroyed' do
      service = @account.config_items.create!(ci_type_id: @service_type_id, name: Faker::Lorem.characters(number: 30))
      service.update_column(:meta, nil)
      service.reload
      expect { service.destroy! }.not_to raise_error
      expect(service).to be_destroyed
    end

    # Classification: Medium Importance
    # Type: Happy Path
    # Scenario: initialize_meta preserves existing meta values
    # Impact: Ensures idempotency of the callback for services with existing meta
    it 'does not overwrite existing meta values' do
      service = @account.config_items.create!(ci_type_id: @service_type_id, name: Faker::Lorem.characters(number: 30))
      service.update_column(:meta, { 'health_downtime' => '2024-01-01T00:00:00Z' })
      service.reload
      existing_meta = service.meta.dup
      service.initialize_meta
      expect(service.meta).to eq(existing_meta)
    end
  end
end
