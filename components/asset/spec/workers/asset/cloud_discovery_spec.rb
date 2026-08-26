# frozen_string_literal: true
require_relative '../../spec_helper'

class Asset::CloudDiscoverySpec
  @azure_vm_payload = {}
  @azure_disk_payload = {}
  describe Asset::CloudDiscovery::AssetsDataProcessor do
    include Asset::CloudDiscoverySpecHelper
    setup :activate_authlogic

    before do
      @account.make_current
      @azure_vm_payload = get_azure_vm_payload
      @azure_disk_payload = get_azure_disk_payload
      @aws_vm_payload = get_aws_vm_payload
      @vmware_vcenter_vm_payload = get_vmware_vcenter_vm_payload
      @vmware_vcenter_disk_payload = get_vmware_vcenter_disk_payload
      @vmware_vcenter_host_payload = get_vmware_vcenter_host_payload
      @aws_image_payload = get_aws_image_payload
      @aws_node_payload = get_aws_node_payload
      @azure_image_payload = get_azure_image_payload
      @aws_lb_payload = get_aws_lb_payload
      @azure_lb_payload = get_azure_lb_payload
      @aws_public_ip_payload = get_aws_public_ip_payload
      @azure_public_ip_payload = get_azure_public_ip_payload
      @aws_ni_payload = get_aws_ni_payload
      @azure_ni_payload = get_azure_ni_payload
      @aws_vpc_payload = get_aws_vpc_payload
      @azure_vpc_payload = get_azure_vpc_payload
      @aws_subnet_payload = get_aws_subnet_payload
      @azure_subnet_payload = get_azure_subnet_payload
      @aws_sg_payload = get_aws_sg_payload
      @azure_sg_payload = get_azure_sg_payload
      @aws_rds_payload = get_aws_rds_payload
      @aws_key_pair_payload = get_aws_key_pair_payload
      @aws_s3_bucket_payload = get_aws_s3_bucket_payload
      @azure_key_vault_payload = get_azure_key_vault_payload
      @azure_subscription_payload = get_azure_subscription_payload
      @azure_resource_group_payload = get_azure_resource_group_payload
      @azure_application_gateway_payload = get_azure_application_gateway_payload
      @vmware_vcenter_datacenter_payload = get_vmware_vcenter_datacenter_payload
      @vmware_vcenter_datastore_payload = get_vmware_vcenter_datastore_payload
      @datacenter_datastore_relations_payload = get_datacenter_datastore_relations_payload(@vmware_vcenter_datacenter_payload, @vmware_vcenter_datastore_payload)
      @datacenter_host_relations_payload = get_datacenter_host_relations_payload(@vmware_vcenter_datacenter_payload, @vmware_vcenter_host_payload)
      @datacenter_vm_relations_payload = get_datacenter_vm_relations_payload(@vmware_vcenter_datacenter_payload, @vmware_vcenter_vm_payload)
      @datastore_host_relations_payload = get_datastore_host_relations_payload(@vmware_vcenter_datastore_payload, @vmware_vcenter_host_payload)
      @datastore_vm_relations_payload = get_datastore_vm_relations_payload(@vmware_vcenter_datastore_payload, @vmware_vcenter_vm_payload)
      @vmware_vcenter_network_payload = get_vmware_vcenter_network_payload
      @datacenter_network_relations_payload = get_datacenter_network_relations_payload(@vmware_vcenter_datacenter_payload, @vmware_vcenter_network_payload)
      @network_host_relations_payload = get_network_host_relations_payload(@vmware_vcenter_network_payload, @vmware_vcenter_host_payload)
      @network_vm_relations_payload = get_network_vm_relations_payload(@vmware_vcenter_network_payload, @vmware_vcenter_vm_payload)
      @vmware_vcenter_resourcepool_payload = get_vmware_vcenter_resourcepool_payload
      @resourcepool_vm_relations_payload = get_resourcepool_vm_relations_payload(@vmware_vcenter_resourcepool_payload, @vmware_vcenter_vm_payload)
      @resourcepool_childresourcepool_relations_payload = get_resourcepool_child_resourcepool_relations_payload(@vmware_vcenter_resourcepool_payload, @vmware_vcenter_resourcepool_payload)
      @vmware_vcenter_image_payload = get_vmware_vcenter_image_payload
    end

    before_all do
      @account.make_current
      # Erm::Migrate::CloudDiscovery.execute!
      # Erm::Migrate::VmwareVcenterCloudDiscovery.execute!
      Erm::Migrate::CloudDiscoveryPhase2.execute!
      Erm::Migrate::VmwareVcenterCloudDiscoveryPhase2.execute!
      Erm::Migrate::VmwareVcenterImage.execute!
      Erm::Migrate::CloudDiscoveryPhase3Aws.execute!
      Erm::Migrate::CloudDiscoveryPhase3Azure.execute!
      Erm::Migrate::EksKubernetesCloudDiscovery.execute!
      Erm::Migrate::AdvancedCloudHierarchyMigration.execute!
      @account.config_items.destroy_all
    end

    context 'Migration - CI Types and CI Fields', :sidekiq_testing_inline do
      before do
        @account.reload
      end

      it 'should execute cloud discovery migration' do
        ci_type_ids = @account.ci_types.where('ref_id in (?)', [110010000000000, 110010025000000, 110010030000000, 110020000000000, 110020025000000, 110020030000000]).ids
        ci_type_fields = @account.ci_type_fields.where('ci_type_id in (?)', ci_type_ids)
        expect(ci_type_ids.count).to be_eql(6)
        expect(ci_type_fields.count).to be_eql(50)
      end

      it 'should execute vmware vcenter cloud discovery migration' do
        ci_type_ids = @account.ci_types.where('ref_id in (?)', [110030000000000, 110030005000000, 110010040000000, 110020040000000]).ids
        ci_type_fields = @account.ci_type_fields.where('ci_type_id in (?)', ci_type_ids)
        expect(ci_type_ids.count).to be_eql(4)
        expect(ci_type_fields.count).to be_eql(47)
      end

      it 'should execute cloud discovery phase 2 migration' do
        ci_type_ids = @account.ci_types.where('ref_id in (?)', [110060000000000, 110070000000000, 110060005000000, 110060010000000, 110070005000000, 110070010000000, 110080000000000, 110080005000000, 110080010000000, 110110000000000, 110110005000000, 110110010000000, 110120000000000, 110120005000000, 110120010000000, 110150000000000, 110150005000000, 110130000000000, 110130005000000, 110130010000000, 110140000000000, 110140005000000, 110140010000000]).ids
        ci_type_fields = @account.ci_type_fields.where('ci_type_id in (?)', ci_type_ids)
        expect(ci_type_ids.count).to be_eql(23)
        expect(ci_type_fields.count).to be_eql(146)
      end

      # VMware Phase2 migration
      it 'should execute vmware vcenter cloud datastore & datacenters discovery migration' do
        ci_type_ids = @account.ci_types.where('ref_id in (?)', [110040000000000, 110040005000000, 110050000000000, 110050005000000, 110090000000000, 110090005000000, 110100000000000, 110100005000000]).ids
        ci_type_fields = @account.ci_type_fields.where('ci_type_id in (?)', ci_type_ids)
        expect(ci_type_ids.count).to be_eql(8)
        expect(ci_type_fields.count).to be_eql(51)
      end

      # VMware Image migration
      it 'should execute vmware vcenter image migration' do
        ci_type_ids = @account.ci_types.where('ref_id = ?', 110060015000000).ids
        ci_type_fields = @account.ci_type_fields.where('ci_type_id in (?)', ci_type_ids)
        expect(ci_type_ids.count).to be_eql(1)
        expect(ci_type_fields.count).to be_eql(15)
      end

      # Cloud Discovery Phase-3 AWS migration
      it 'should execute cloud discovery phase 3 aws migration' do
        ci_type_ids = @account.ci_types.where('ref_id in (?)', [110160000000000, 110160005000000, 110170000000000, 110170005000000]).ids
        ci_type_fields = @account.ci_type_fields.where('ci_type_id in (?)', ci_type_ids)
        expect(ci_type_ids.count).to be_eql(4)
        expect(ci_type_fields.count).to be_eql(9)
      end

      # Cloud Discovery Phase-3 Azure migration
      it 'should execute cloud discovery phase 3 azure migration' do
        ci_type_ids = @account.ci_types.where('ref_id in (?)', [110180000000000, 110180005000000, 110190000000000, 110190005000000, 110200000000000, 110200005000000, 110210000000000, 110210005000000]).ids
        ci_type_fields = @account.ci_type_fields.where('ci_type_id in (?)', ci_type_ids)
        expect(ci_type_ids.count).to be_eql(8)
        expect(ci_type_fields.count).to be_eql(26)
      end
    end

    let(:asset) { get_aws_node_payload }
    context 'Create Assets in Compute Hierarchy', :sidekiq_testing_inline do
      before do
        @account.reload
        @account.enable_advanced_cloud_hierarchy_migration!
        allow(CloudAdapter::Storage).to receive(:exists?).and_return(false)
      end

      it 'should process azure vm payload in compute hierarchy' do
        azure_vm_payload = get_azure_vm_payload
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: azure_vm_payload }) }
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_disk_payload }) }
        relations_payload = get_relations_payload(azure_vm_payload, @azure_disk_payload)
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::RelationsDataProcessor.perform_async({ msg: relations_payload }) }
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: azure_vm_payload }) }
        assets = Cmdb::ConfigItem.joins(:cmdb_ci_level_1_field).where(["#{Cmdb::CiLevel_1Field.compute_item_id_field} in (?)", azure_vm_payload[:payload].map { |s| s[0][:data][:item_id] }])
        expect(assets.size).to be_eql(5)
      end

      it 'should create cmdb_source_mapping entry while creating new vm asset in compute hierarchy' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_vm_payload }) }
        source_account_id = @azure_vm_payload[:metadata][:config_id]
        source_id = Cmdb::CmdbHelper::SOURCE_ID_BY_AUTHOR_LABEL['Azure Discovery']
        source_mappings = Cmdb::SourceMapping.where(source_account_id: source_account_id, account_id: @account.id, item_type: Cmdb::SourceMapping::ITEM_TYPES[:config_item], source_id: source_id)
        expect(source_mappings.size).to be_eql(@azure_vm_payload[:payload].size)
      end

      it 'should not update asset with updated name' do
        azure_vm_payload = get_azure_vm_payload
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: azure_vm_payload }) }
        previous_name = azure_vm_payload[:payload][0][0][:data][:item_name]
        asset_id = azure_vm_payload[:payload][0][0][:data][:item_id]
        azure_vm_payload[:payload][0][0][:data][:item_name] = Faker::Lorem.characters(number: 300)
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: azure_vm_payload}) }
        asset = Cmdb::ConfigItem.joins(:cmdb_ci_level_1_field).where(["#{Cmdb::CiLevel_1Field.compute_item_id_field} in (?)", asset_id])
        expect(asset[0][:name]).to be_eql(previous_name)
      end

      it 'should process azure disk payload in old hierarchy' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_disk_payload }) }
        assets = Cmdb::ConfigItem.joins(:cmdb_ci_level_1_field).where(["#{Cmdb::CiLevel_1Field.cloud_item_id_field} in (?)", @azure_disk_payload[:payload].map { |s| s[0][:data][:item_id] }])
        expect(assets.size).to be_eql(5)
      end

      it 'should process all aws node payload in compute hierarchy' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @aws_node_payload }) }
        assets = Cmdb::ConfigItem.joins(:cmdb_ci_level_1_field).where(["#{Cmdb::CiLevel_1Field.compute_item_id_field} in (?)", @aws_node_payload[:payload].map { |s| s[0][:data][:item_id] }])
        expect(assets.size).to be_eql(5)
      end

      it 'should not process 1 aws node payload out of 5  in compute hierarchy' do
        aws_node_payload = asset
        aws_node_payload[:payload][0][0][:data][:item_name] = Faker::Lorem.characters(number: 300)
        allow(asset).to receive(:cmdb_ci_level_1_field).and_return(nil)
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: aws_node_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:compute_aws_node)}")
        expect(assets.size).to be_eql(4)
      end

      it 'should raise error by having random type in aws node payload' do
        aws_node_payload = get_aws_node_payload
        aws_node_payload[:payload][0][1][:type] = Faker::Name.name
        expect do
          Sidekiq::Testing.inline! do
            Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: aws_node_payload })
          end
        end.to raise_error
      end

      it 'should create 5 VMware VCenter hosts in compute hierarchy' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @vmware_vcenter_host_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:compute_vmware_vcenter_host)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should create 5 VMware VCenter virtual machines in compute hierarchy' do
        extend Asset::CloudDiscoverySpecHelper
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @vmware_vcenter_vm_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:compute_vmware_vcenter_vm)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should process VMware VCenter host and vm relation payload' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @vmware_vcenter_host_payload }) }
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @vmware_vcenter_vm_payload }) }
        relations_payload = get_host_vm_relations_payload(@vmware_vcenter_host_payload, @vmware_vcenter_vm_payload)
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::RelationsDataProcessor.perform_async({ msg: relations_payload }) }
        relations = @account.ci_relationships
        expect(relations.size).to be_eql(relations_payload[:payload].size)
      end
      after do
        @account.clear_advanced_cloud_hierarchy_migration!
      end
    end

    context 'Delete Assets in Compute Hierarchy', :sidekiq_testing_inline do
      before do
        @account.reload
        @account.enable_advanced_cloud_hierarchy_migration!
        allow(CloudAdapter::Storage).to receive(:exists?).and_return(false)
      end
      it 'should delete assets received in delete flow' do
        extend Asset::CloudDiscoverySpecHelper
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_vm_payload }) }
        asset_ids = @azure_vm_payload[:payload].map { |s| s[0][:data][:item_id] }
        asset_ids << SecureRandom.uuid
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: build_delete_assets_payload(asset_ids) }) }
        config_items = @account.config_items.where('deleted=false')
        expect(config_items.size).to be_eql(0)
      end

      it 'should destroy cmdb_source_mapping entry while destroying asset' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_vm_payload }) }
        source_account_id = @azure_vm_payload[:metadata][:config_id]
        source_id = Cmdb::CmdbHelper::SOURCE_ID_BY_AUTHOR_LABEL['Azure Discovery']
        source_mappings = Cmdb::SourceMapping.where(source_account_id: source_account_id, account_id: @account.id, item_type: Cmdb::SourceMapping::ITEM_TYPES[:config_item], source_id: source_id)
        expect(source_mappings.size).to be_eql(5)
        asset_item_ids = @azure_vm_payload[:payload].map { |s| s[0][:data][:item_id] }
        assets = Cmdb::ConfigItem.joins(:cmdb_ci_level_1_field).where(["#{Cmdb::CiLevel_1Field.compute_item_id_field} in (?)", asset_item_ids])
        assets.each do |asset|
          asset.destroy!
        end
        source_mappings = Cmdb::SourceMapping.where(source_account_id: source_account_id, account_id: @account.id, item_type: Cmdb::SourceMapping::ITEM_TYPES[:config_item], source_id: source_id)
        expect(source_mappings.size).to be_eql(0)
      end

      it 'should cleanup stale assets for the ASSET_CLEANUP payload' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_vm_payload }) }
        config_items = @account.config_items.where('deleted=false')
        expect(config_items.size).to be_eql(@azure_vm_payload[:payload].size)
        second_payload = Marshal.load(Marshal.dump(@azure_vm_payload))
        2.times { second_payload[:payload].pop }
        start_time = Time.now.utc + 5.seconds
        Timecop.travel(Time.now.utc + 5.seconds) do
          Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: second_payload }) }
        end
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::CloudAssetCleanup.perform_async({ msg: get_asset_cleanup_payload(@azure_vm_payload, start_time) }) }
        config_items = @account.config_items.where('deleted=false')
        expect(config_items.size).to be_eql(second_payload[:payload].size)
      end

      after do
        @account.clear_advanced_cloud_hierarchy_migration!
      end
    end

    context 'Create Assets and Relations', :sidekiq_testing_inline do
      before do
        @account.reload
        @account.enable_itam_cloud_compute_old!
        allow(CloudAdapter::Storage).to receive(:exists?).and_return(false)
      end

      it 'should process azure vm payload' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_vm_payload }) }
        # Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_vm_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:azure_vm)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should process azure disk payload' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_disk_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:azure_disk)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should process azure vm and disk relation payload' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_vm_payload }) }
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_disk_payload }) }
        relations_payload = get_relations_payload(@azure_vm_payload, @azure_disk_payload)
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::RelationsDataProcessor.perform_async({ msg: relations_payload }) }
        relations = @account.ci_relationships
        expect(relations.size).to be_eql(relations_payload[:payload].size)
      end

      it 'should create AWS virtual machines' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @aws_vm_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:aws_vm)}")
        expect(assets.size).to be_eql(@aws_vm_payload[:payload].size)
      end

      it 'should create 5 VMware VCenter hosts' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @vmware_vcenter_host_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:vmware_vcenter_host)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should create 5 VMware VCenter virtual machines' do
        extend Asset::CloudDiscoverySpecHelper
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @vmware_vcenter_vm_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:vmware_vcenter_vm)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should process VMware VCenter host and vm relation payload' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @vmware_vcenter_host_payload }) }
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @vmware_vcenter_vm_payload }) }
        relations_payload = get_host_vm_relations_payload(@vmware_vcenter_host_payload, @vmware_vcenter_vm_payload)
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::RelationsDataProcessor.perform_async({ msg: relations_payload }) }
        relations = @account.ci_relationships
        expect(relations.size).to be_eql(relations_payload[:payload].size)
      end

      it 'should create 5 VMware VCenter disks' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @vmware_vcenter_disk_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:vmware_vcenter_disk)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should create 5 AWS images' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @aws_image_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:aws_image)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should create 5 Azure images' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_image_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:azure_image)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should create 5 AWS Load Balancer' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @aws_lb_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:aws_lb)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should create 5 Azure Load Balancer' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_lb_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:azure_lb)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should create 5 AWS public IP addresses' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @aws_public_ip_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', get_ci_type_id(:aws_public_ip_address))
        expect(assets.size).to be_eql(5)
      end

      it 'should create 5 Azure public IP addresses' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_public_ip_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', get_ci_type_id(:azure_public_ip_address))
        expect(assets.size).to be_eql(5)
      end

      it 'should create 5 AWS network interfaces' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @aws_ni_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', get_ci_type_id(:aws_network_interface))
        expect(assets.size).to be_eql(5)
      end

      it 'should create 5 Azure network interfaces' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_ni_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', get_ci_type_id(:azure_network_interface))
        expect(assets.size).to be_eql(5)
      end

      it 'should create 5 AWS VPC' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @aws_vpc_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:aws_vpc)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should create 5 Azure VPC' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_vpc_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:azure_vpc)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should create 5 AWS Subnet' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @aws_subnet_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:aws_subnet)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should create 5 Azure Subnet' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_subnet_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:azure_subnet)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should create 5 AWS security groups' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @aws_sg_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:aws_security_group)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should create 5 Azure security groups' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_sg_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:azure_security_group)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should create 5 AWS RDS' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @aws_rds_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:aws_rds)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should create 5 VMware VCenter datacenter and its relations' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @vmware_vcenter_datacenter_payload }) }
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @vmware_vcenter_datastore_payload }) }
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @vmware_vcenter_host_payload }) }
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @vmware_vcenter_vm_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:vmware_vcenter_datacenter)}")
        Asset::CloudDiscovery::RelationsDataProcessor.perform_async({ msg: @datacenter_datastore_relations_payload })
        Asset::CloudDiscovery::RelationsDataProcessor.perform_async({ msg: @datacenter_host_relations_payload })
        Asset::CloudDiscovery::RelationsDataProcessor.perform_async({ msg: @datacenter_vm_relations_payload })
        relations = @account.ci_relationships.all
        expect(assets.size).to be_eql(5)
        expect(relations.size).to be_eql(@datacenter_datastore_relations_payload[:payload].size + @datacenter_host_relations_payload[:payload].size + @datacenter_vm_relations_payload[:payload].size)
      end

      it 'should create 5 VMware VCenter datastore and its relations' do
        Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @vmware_vcenter_datastore_payload })
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @vmware_vcenter_host_payload }) }
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @vmware_vcenter_vm_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:vmware_vcenter_datastore)}")
        Asset::CloudDiscovery::RelationsDataProcessor.perform_async({ msg: @datastore_host_relations_payload })
        Asset::CloudDiscovery::RelationsDataProcessor.perform_async({ msg: @datastore_vm_relations_payload })
        relations = @account.ci_relationships.all
        expect(assets.size).to be_eql(5)
        expect(relations.size).to be_eql(@datastore_host_relations_payload[:payload].size + @datastore_vm_relations_payload[:payload].size)
      end

      it 'should create 5 VMware VCenter network and its relations' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @vmware_vcenter_network_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:vmware_vcenter_network)}")
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @vmware_vcenter_host_payload }) }
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @vmware_vcenter_vm_payload }) }
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @vmware_vcenter_datacenter_payload }) }
        Asset::CloudDiscovery::RelationsDataProcessor.perform_async({ msg: @datacenter_network_relations_payload })
        Asset::CloudDiscovery::RelationsDataProcessor.perform_async({ msg: @network_host_relations_payload })
        Asset::CloudDiscovery::RelationsDataProcessor.perform_async({ msg: @network_vm_relations_payload })
        relations = @account.ci_relationships.all
        expect(assets.size).to be_eql(5)
        expect(relations.size).to be_eql(@datacenter_network_relations_payload[:payload].size + @network_host_relations_payload[:payload].size + @network_vm_relations_payload[:payload].size)
      end

      it 'should create 5 VMware VCenter resource pool and its relations' do
        Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @vmware_vcenter_resourcepool_payload })
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @vmware_vcenter_vm_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:vmware_vcenter_resourcepool)}")
        Asset::CloudDiscovery::RelationsDataProcessor.perform_async({ msg: @resourcepool_vm_relations_payload })
        Asset::CloudDiscovery::RelationsDataProcessor.perform_async({ msg: @resourcepool_childresourcepool_relations_payload })
        relations = @account.ci_relationships.all
        expect(assets.size).to be_eql(5)
        expect(relations.size).to be_eql(@resourcepool_vm_relations_payload[:payload].size + @resourcepool_childresourcepool_relations_payload[:payload].size)
      end

      it 'should create 5 VMware VCenter images' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @vmware_vcenter_image_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:vmware_vcenter_image)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should create 5 AWS key pair' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @aws_key_pair_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:aws_key_pair)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should create 5 AWS s3 bucket' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @aws_s3_bucket_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:aws_s3_bucket)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should create 5 Azure key vault' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_key_vault_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:azure_key_vault)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should create 5 Azure subscription' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_subscription_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:azure_subscription)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should create 5 Azure resource group' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_resource_group_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:azure_resource_group)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should create 5 Azure application gateway' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_application_gateway_payload }) }
        assets = @account.config_items.where('ci_type_id in (?)', "#{get_ci_type_id(:azure_application_gateway)}")
        expect(assets.size).to be_eql(5)
      end

      it 'should create cmdb_source_mapping entry while creating new asset' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_vm_payload }) }
        source_account_id = @azure_vm_payload[:metadata][:config_id]
        source_id = Cmdb::CmdbHelper::SOURCE_ID_BY_AUTHOR_LABEL['Azure Discovery']
        source_mappings = Cmdb::SourceMapping.where(source_account_id: source_account_id, account_id: @account.id, item_type: Cmdb::SourceMapping::ITEM_TYPES[:config_item], source_id: source_id)
        expect(source_mappings.size).to be_eql(@azure_vm_payload[:payload].size)
      end
    end

    context 'Update Assets', :sidekiq_testing_inline do
      before do
        @account.reload
        allow(CloudAdapter::Storage).to receive(:exists?).and_return(false)
      end

      it 'should update asset with new alias name and attempt to recreate existing relations' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_vm_payload }) }
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_disk_payload }) }
        @azure_disk_payload[:payload][0][0][:data][:item_name] = 'UpdatedAliasName'
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_disk_payload }) }
        relations_payload = get_relations_payload(@azure_vm_payload, @azure_disk_payload)
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::RelationsDataProcessor.perform_async({ msg: relations_payload }) }
      end

      it 'should create cmdb_source_mapping entry while updating asset' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_vm_payload }) }
        # Destroying the cmdb_source_mappings entries
        Cmdb::SourceMapping.destroy_all
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_vm_payload }) }
        source_account_id = @azure_vm_payload[:metadata][:config_id]
        source_id = Cmdb::CmdbHelper::SOURCE_ID_BY_AUTHOR_LABEL['Azure Discovery']
        source_mappings = Cmdb::SourceMapping.where(source_account_id: source_account_id, account_id: @account.id, item_type: Cmdb::SourceMapping::ITEM_TYPES[:config_item], source_id: source_id)
        expect(source_mappings.size).to be_eql(@azure_vm_payload[:payload].size)
      end

      context 'update asset created by scan agent and probe' do

        before_all do
          @aws_vm_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:aws_vm])
          @azure_vm_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:azure_vm])
          @vmware_vcenter_vm_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:vmware_vcenter_vm])
          @vmware_vcenter_host_vm_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:vmware_vcenter_host])
        end

        before(:each) do
          allow(CloudAdapter::Storage).to receive(:exists?).and_return(false)
        end

        ['Itil::Probe', 'Itil::ScanAgent'].each do |native_discovery_author|

          it "should update cloud asset created by #{native_discovery_author} by matching with item_id" do
            azure_vm_payload = get_azure_vm_payload
            assets_payload_size = azure_vm_payload[:payload].size
            azure_vm_payload[:payload].pop(assets_payload_size - 1) # testing for single asset alone
            instance_id = azure_vm_payload[:payload][0][0][:data][:item_id]
            test_azure_vm = @account.config_items.create({ name: Faker::Name.last_name, ci_type_id: @azure_vm_type.id, author_type: native_discovery_author, level_field_attributes: { "item_id_#{@aws_vm_type.parent_ci_type}" => instance_id, "vm_state_#{@aws_vm_type.parent_ci_type}" => 'stopped' }, from_discovery: true })

            Sidekiq::Testing.inline! do
              azure_vm_payload[:payload][0][0][:data][:vm_state] = 'Running'
              Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: azure_vm_payload })
            end
            expected_vm_state = 'Running'
            actual_vm_state = test_azure_vm.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.vm_state_field)
            expect(actual_vm_state).to be_eql(expected_vm_state)
          end

        end

        it 'should update vmware_vcenter vm created by probe by matching with bios uuid' do
          allow(Account).to receive(:current).and_return(@account)
          allow(Account.current).to receive(:itam_dynamic_dropdown?).and_return(false)
          vmware_vcenter_vm_payload = get_vmware_vcenter_vm_payload
          assets_payload_size = vmware_vcenter_vm_payload[:payload].size
          vmware_vcenter_vm_payload[:payload].pop(assets_payload_size - 1) # testing for single asset alone
          swap_cloud_and_vcenter_index(vmware_vcenter_vm_payload)
          bios_uuid = vmware_vcenter_vm_payload[:payload][0][1][:data][:bios_uuid]
          test_vmware_vcenter_vm = @account.config_items.create({ name: Faker::Name.last_name, ci_type_id: @vmware_vcenter_vm_type.id, author_type: 'Itil::Probe', level_field_attributes: { "bios_uuid_#{@vmware_vcenter_vm_type.id}" => bios_uuid, "vm_state_#{@vmware_vcenter_vm_type.parent_ci_type}" => 'stopped' }, from_discovery: true })

          Sidekiq::Testing.inline! do
            vmware_vcenter_vm_payload[:payload][0][0][:data][:vm_state] = 'running'
            Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: vmware_vcenter_vm_payload })
          end

          expected_vm_state = 'running'
          actual_vm_state = test_vmware_vcenter_vm.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.vm_state_field)
          actual_item_id = test_vmware_vcenter_vm.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.cloud_item_id_field)
          expect(actual_vm_state).to be_eql(expected_vm_state)
          expect(actual_item_id).not_to be_nil
        end

        it 'should update vmware_vcenter_host vm created by probe by matching with bios uuid' do
          vmware_vcenter_host_vm_payload = get_vmware_vcenter_host_payload
          assets_payload_size = vmware_vcenter_host_vm_payload[:payload].size
          vmware_vcenter_host_vm_payload[:payload].pop(assets_payload_size - 1) # testing for single asset alone
          swap_cloud_and_vcenter_index(vmware_vcenter_host_vm_payload)
          bios_uuid = vmware_vcenter_host_vm_payload[:payload][0][1][:data][:bios_uuid]
          test_vmware_vcenter_host_vm = @account.config_items.create({ name: Faker::Name.last_name, ci_type_id: @vmware_vcenter_host_vm_type.id, author_type: 'Itil::Probe', level_field_attributes: { "bios_uuid_#{@vmware_vcenter_host_vm_type.id}" => bios_uuid }, from_discovery: true })

          Sidekiq::Testing.inline! do
            Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: vmware_vcenter_host_vm_payload })
          end

          actual_item_id = test_vmware_vcenter_host_vm.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.cloud_item_id_field)
          expect(actual_item_id).not_to be_nil
        end

      end

    end

    context 'Delete Assets and Relations', :sidekiq_testing_inline do
      before do
        @account.reload
        allow(CloudAdapter::Storage).to receive(:exists?).and_return(false)
      end

      it 'should delete stale relations' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_vm_payload }) }
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_disk_payload }) }
        relations_payload = get_relations_payload(@azure_vm_payload, @azure_disk_payload)
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::RelationsDataProcessor.perform_async({ msg: relations_payload }) }
        Account.current.ci_relationships.each do |rel|
          rel.update(sync_trace_id: @azure_vm_payload[:metadata][:trace_id])
        end
        Account.current.ci_relationships.last.update!(sync_trace_id: '')
        @relation_type_ids = fetch_relation_type_ids({})
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::RelationsCleanup.perform_async({ msg: { rel_ids: @relation_type_ids, sync_trace_id: @azure_disk_payload[:metadata][:trace_id]}}) }
      end

      it 'should delete assets received in delete flow' do
        extend Asset::CloudDiscoverySpecHelper
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_vm_payload }) }
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_disk_payload }) }
        asset_ids = @azure_vm_payload[:payload].map { |s| s[0][:data][:item_id] }
        asset_ids.concat(@azure_disk_payload[:payload].map { |s| s[0][:data][:item_id] })
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: build_delete_assets_payload(asset_ids) }) }
        config_items = @account.config_items.where('deleted=false')
        expect(config_items.size).to be_eql(0)
      end

      it 'should destroy cmdb_source_mapping entry while destroying asset' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_vm_payload }) }
        source_account_id = @azure_vm_payload[:metadata][:config_id]
        source_id = Cmdb::CmdbHelper::SOURCE_ID_BY_AUTHOR_LABEL['Azure Discovery']
        source_mappings = Cmdb::SourceMapping.where(source_account_id: source_account_id, account_id: @account.id, item_type: Cmdb::SourceMapping::ITEM_TYPES[:config_item], source_id: source_id)
        expect(source_mappings.size).to be_eql(5)
        asset_item_ids = @azure_vm_payload[:payload].map { |s| s[0][:data][:item_id] }
        assets = Cmdb::ConfigItem.joins(:cmdb_ci_level_1_field).where(['cmdb_ci_level_1_fields.string_ci_50 in (?)', asset_item_ids])
        assets.each do |asset|
          asset.destroy!
        end
        source_mappings = Cmdb::SourceMapping.where(source_account_id: source_account_id, account_id: @account.id, item_type: Cmdb::SourceMapping::ITEM_TYPES[:config_item], source_id: source_id)
        expect(source_mappings.size).to be_eql(0)
      end

      it 'should cleanup stale assets for the ASSET_CLEANUP payload' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_vm_payload }) }
        config_items = @account.config_items.where('deleted=false')
        expect(config_items.size).to be_eql(@azure_vm_payload[:payload].size)
        second_payload = Marshal.load(Marshal.dump(@azure_vm_payload))
        2.times { second_payload[:payload].pop }
        start_time = Time.now.utc + 5.seconds
        Timecop.travel(Time.now.utc + 5.seconds) do
          Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: second_payload }) }
        end
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::CloudAssetCleanup.perform_async({ msg: get_asset_cleanup_payload(@azure_vm_payload, start_time) }) }
        config_items = @account.config_items.where('deleted=false')
        expect(config_items.size).to be_eql(second_payload[:payload].size)
      end

      it 'should cleanup stale assets for the ASSET_CLEANUP payload and should not delete failed asset' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_vm_payload }) }
        config_items = @account.config_items.where('deleted=false')
        expect(config_items.size).to be_eql(@azure_vm_payload[:payload].size)
        second_payload = Marshal.load(Marshal.dump(@azure_vm_payload))
        second_payload[:payload].pop
        # Simulating error scenario by adding invalid data(Fail by column length validation)
        second_payload[:payload].last[0][:data][:item_name] = Faker::Lorem.characters(number: 500)
        second_payload[:metadata][:is_hagrid_payload] = true
        start_time = Time.now.utc + 5.seconds
        Timecop.travel(Time.now.utc + 5.seconds) do
          Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: second_payload }) }
        end
        failed_asset = Cmdb::ConfigItem.joins(:cmdb_ci_level_1_field).where(['cmdb_ci_level_1_fields.string_ci_50 in (?)', second_payload[:payload].last[0][:data][:item_id]])
        redis_key = Asset::CloudDiscovery::CloudDiscoveryConstants::FAILED_ASSET_REDIS_KEY % { account_id: Account.current.id, trace_id: second_payload[:metadata][:trace_id] }
        failed_asset_in_redis = BaseRedis.smembers(redis_key)
        # Checking failed asset is present in redis
        expect(failed_asset_in_redis.size).to be_eql(1)
        expect(failed_asset_in_redis.first).to be_eql(failed_asset.first.id.to_s)
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::CloudAssetCleanup.perform_async({ msg: get_asset_cleanup_payload(@azure_vm_payload, start_time) }) }
        config_items = @account.config_items.where('deleted=false')
        # Checking failed asset is not deleted
        expect(false).to be_eql(failed_asset.first.deleted)
        # Checking failed asset is removed from redis
        expect(false).to be_eql(BaseRedis.key_exists?(redis_key))
        expect(config_items.size).to be_eql(second_payload[:payload].size)
      end
    end

    context 'SQS Polling', :sidekiq_testing_inline do
      before do
        @account.reload
      end

      it 'should poll data from sqs and call respective processors' do
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::CloudDiscoveryDataPoller.perform_async({}) }
      end
    end

    context 'Code Coverage', :sidekiq_testing_inline do
      before do
        @account.reload
      end

      it 'should cover invalid_action received in payload' do
        @azure_vm_payload[:metadata][:action] = 'invalid_action'
        expect do
          Sidekiq::Testing.inline! do
            Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_vm_payload })
          end
        end.to raise_error do |error|
          expect(error.message).to include('No matching action to perform for cloud discovery data')
        end
      end

      it 'should cover all exception cases in asset processing' do
        @azure_vm_payload[:metadata][:sub_category] = 'invalid_subcategory'
        expect do
          Sidekiq::Testing.inline! do
            Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_vm_payload })
          end
        end.to raise_error

        @azure_vm_payload[:metadata][:payload_type] = 'invalid_payload_type'
        expect do
          Sidekiq::Testing.inline! do
            Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_vm_payload })
          end
        end.to raise_error

        @azure_vm_payload[:payload][0][0][:data][:item_name] = ''
        expect do
          Sidekiq::Testing.inline! do
            Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_vm_payload })
          end
        end.to raise_error
      end

      it 'should cover all exceptions in relation processing' do
        extend Asset::CloudDiscoverySpecHelper
        allow(CloudAdapter::Storage).to receive(:exists?).and_return(false)
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_vm_payload }) }
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_disk_payload }) }
        relations_payload = get_relations_payload(@azure_vm_payload, @azure_disk_payload)
        relations_payload[:payload] = []
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::RelationsDataProcessor.perform_async({ msg: relations_payload }) }
        relations_payload = get_relations_payload(@azure_vm_payload, @azure_disk_payload)
        relations_payload[:payload][0][:forward_relation] = 'incorrect'; relations_payload[:payload][0][:backward_relation] = 'incorrect';
        Sidekiq::Testing.inline! { Asset::CloudDiscovery::RelationsDataProcessor.perform_async({ msg: relations_payload }) }
        expect do
          Sidekiq::Testing.inline! do
            Asset::CloudDiscovery::RelationsDataProcessor.perform_async({})
          end
        end.to raise_error
      end

      it 'should handle exeception when pushing sync status' do
        push_instance = instance_double(FreshpipeServices::PushToCentral)
        allow(FreshpipeServices::PushToCentral).to receive(:new).and_return(push_instance)
        allow(push_instance).to receive(:perform).and_raise(StandardError.new('Push failed'))
        allow(Rails.logger).to receive(:error)
        @azure_vm_payload[:metadata][:is_sync_status_enabled] = true
        Sidekiq::Testing.inline! do
          Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: @azure_vm_payload })
        end
        expect(Rails.logger).to have_received(:error).with(/message=failed to send cloud sync status event to central/)
      end
    end

    describe 'Update software installations' do

      before_all do
        Account.current.enable_itam_cloud_compute_old!
      end

      context 'on cloud vm creation' do

        %w(aws azure vmware_vcenter).each do |provider|
          it "should update software details for #{provider} vm if probe payload is present" do
            vm_asset_payload = send(:"get_#{provider}_vm_payload")
            assets_payload_size = vm_asset_payload[:payload].size
            vm_asset_payload[:payload].pop(assets_payload_size - 1) # testing for single asset alone
            instance_id = vm_asset_payload[:payload][0][0][:data][:item_id]
            probe_asset_payload = construct_probe_asset_payload({software_name: 'Github desktop', cloud_info: {instance_id: instance_id, provider: provider.upcase }})

            Sidekiq::Testing.inline! do
              allow(CloudAdapter::Storage).to receive(:exists?).and_return(true)
              allow_any_instance_of(Asset::CloudDiscovery::SoftwareInstallationUpdater).to receive(:allow_software_discovery?).and_return(true)
              allow(CloudAdapter::Storage).to receive(:read).and_return(probe_asset_payload.to_json)
              Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: vm_asset_payload })
            end

            cloud_asset = Cmdb::ConfigItem.active.joins(:cmdb_ci_level_1_field).where({ Cmdb::CiLevel_1Field.cloud_item_id_table_column => instance_id, ci_type_id: get_ci_type_id(:"#{provider}_vm") }).first
            expect(cloud_asset.application_installations.count).to be_eql(1)
          end
        end

        %w(aws azure vmware_vcenter).each do |provider|
          it "should not update software details for #{provider} vm if probe payload is not present" do
            vm_asset_payload = send(:"get_#{provider}_vm_payload")
            assets_payload_size = vm_asset_payload[:payload].size
            vm_asset_payload[:payload].pop(assets_payload_size - 1) # testing for single asset alone
            instance_id = vm_asset_payload[:payload][0][0][:data][:item_id]

            Sidekiq::Testing.inline! do
              allow(CloudAdapter::Storage).to receive(:exists?).and_return(false)
              Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: vm_asset_payload })
            end

            cloud_asset = Cmdb::ConfigItem.active.joins(:cmdb_ci_level_1_field).where({ Cmdb::CiLevel_1Field.cloud_item_id_table_column => instance_id, ci_type_id: get_ci_type_id(:"#{provider}_vm") }).first
            expect(cloud_asset.application_installations.count).to be_eql(0)
          end
        end

      end

      context 'on cloud vm updation' do

        %w(aws azure vmware_vcenter).each do |provider|
          it "should update software details for #{provider} vm if probe payload is present" do
            Account.current.enable_advanced_cloud_hierarchy_migration!
            vm_asset_payload = send(:"get_#{provider}_vm_payload")
            assets_payload_size = vm_asset_payload[:payload].size
            vm_asset_payload[:payload].pop(assets_payload_size - 1) # testing for single asset alone
            instance_id = vm_asset_payload[:payload][0][0][:data][:item_id]
            vm_asset_payload[:payload][0][0][:data][:vm_state] = 'stopped'
            allow(CloudAdapter::Storage).to receive(:exists?).and_return(false)
            Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: vm_asset_payload }) }
            probe_asset_payload = construct_probe_asset_payload({software_name: 'Github desktop', cloud_info: {instance_id: instance_id, provider: provider.upcase }})
            vm_asset_payload[:payload][0][0][:data][:vm_state] = 'running'

            Sidekiq::Testing.inline! do
              allow(CloudAdapter::Storage).to receive(:exists?).and_return(true)
              allow_any_instance_of(Asset::CloudDiscovery::SoftwareInstallationUpdater).to receive(:allow_software_discovery?).and_return(true)
              allow(CloudAdapter::Storage).to receive(:read).and_return(probe_asset_payload.to_json)
              Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: vm_asset_payload })

            end

            cloud_asset = Cmdb::ConfigItem.active.joins(:cmdb_ci_level_1_field).where({ Cmdb::CiLevel_1Field.cloud_item_id_table_column => instance_id, ci_type_id: get_ci_type_id(:"#{provider}_vm") }).first
            expect(cloud_asset.application_installations.count).to be_eql(1)
            Account.current.clear_advanced_cloud_hierarchy_migration!
          end
        end

        %w(aws azure vmware_vcenter).each do |provider|
          it "should not update software details for #{provider} vm if probe payload is not present" do
            vm_asset_payload = send(:"get_#{provider}_vm_payload")
            assets_payload_size = vm_asset_payload[:payload].size
            vm_asset_payload[:payload].pop(assets_payload_size - 1) # testing for single asset alone
            instance_id = vm_asset_payload[:payload][0][0][:data][:item_id]
            vm_asset_payload[:payload][0][0][:data][:vm_state] = 'stopped'
            allow(CloudAdapter::Storage).to receive(:exists?).and_return(false)
            Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: vm_asset_payload }) }
            vm_asset_payload[:payload][0][0][:data][:vm_state] = 'running'

            Sidekiq::Testing.inline! do
              allow(CloudAdapter::Storage).to receive(:exists?).and_return(false)
              Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: vm_asset_payload })
            end

            cloud_asset = Cmdb::ConfigItem.active.joins(:cmdb_ci_level_1_field).where({ Cmdb::CiLevel_1Field.cloud_item_id_table_column => instance_id, ci_type_id: get_ci_type_id(:"#{provider}_vm") }).first
            expect(cloud_asset.application_installations.count).to be_eql(0)
          end
        end

      end

      it 'should not update software details if software discovery is disabled' do
        vm_asset_payload = get_azure_vm_payload
        assets_payload_size = vm_asset_payload[:payload].size
        vm_asset_payload[:payload].pop(assets_payload_size - 1) # testing for single asset alone
        instance_id = vm_asset_payload[:payload][0][0][:data][:item_id]
        probe_asset_payload = construct_probe_asset_payload({software_name: 'Github desktop', cloud_info: {instance_id: instance_id, provider: 'AZURE' }})

        Sidekiq::Testing.inline! do
          allow(CloudAdapter::Storage).to receive(:exists?).and_return(true)
          allow_any_instance_of(Asset::CloudDiscovery::SoftwareInstallationUpdater).to receive(:allow_software_discovery?).and_return(false)
          allow(CloudAdapter::Storage).to receive(:read).and_return(probe_asset_payload.to_json)
          Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: vm_asset_payload })
        end

        cloud_asset = Cmdb::ConfigItem.active.joins(:cmdb_ci_level_1_field).where({ Cmdb::CiLevel_1Field.cloud_item_id_table_column => instance_id, ci_type_id: get_ci_type_id(:azure_vm) }).first
        expect(cloud_asset.application_installations.count).to be_eql(0)
      end

      it 'should set last_updated_source as probe after updating software details' do
        vm_asset_payload = get_azure_vm_payload
        assets_payload_size = vm_asset_payload[:payload].size
        vm_asset_payload[:payload].pop(assets_payload_size - 1) # testing for single asset alone
        instance_id = vm_asset_payload[:payload][0][0][:data][:item_id]
        probe_asset_payload = construct_probe_asset_payload({software_name: 'Github desktop', cloud_info: {instance_id: instance_id, provider: 'AZURE' }})

        Sidekiq::Testing.inline! do
          allow(CloudAdapter::Storage).to receive(:exists?).and_return(true)
          allow(CloudAdapter::Storage).to receive(:read).and_return(probe_asset_payload.to_json)
          Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: vm_asset_payload })
        end

        cloud_asset = Cmdb::ConfigItem.active.joins(:cmdb_ci_level_1_field).where({ Cmdb::CiLevel_1Field.cloud_item_id_table_column => instance_id, ci_type_id: get_ci_type_id(:azure_vm) }).first
        expect(cloud_asset.application_installations.count).to be_eql(1)
        expect(cloud_asset.last_updated_source).to be_eql('Itil::Probe')
      end

      it 'should log an error if exception occurred on enqueuing software update job' do
        vm_asset_payload = get_azure_vm_payload
        assets_payload_size = vm_asset_payload[:payload].size
        vm_asset_payload[:payload].pop(assets_payload_size - 1)

        Sidekiq::Testing.inline! do
          allow(CloudAdapter::Storage).to receive(:exists?).and_return(true)
          allow(SidekiqWorker).to receive(:enqueue).and_call_original
          allow(SidekiqWorker).to receive(:enqueue).with(Asset::CloudDiscovery::SoftwareInstallationUpdateWorker, { cloud_asset_id: anything, provider_type: anything }).and_raise(StandardError)
          expect(Rails.logger).to receive(:error).with(/Error occurred on enqueuing software installation update job for cloud_asset/).at_least(:once)
          Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: vm_asset_payload })
        end
      end

      it 'should not update software if more than one asset matched for vmware vcenter uuid' do
        vm_asset_payload = get_vmware_vcenter_vm_payload
        assets_payload_size = vm_asset_payload[:payload].size
        vm_asset_payload[:payload].pop(assets_payload_size - 1)
        instance_id = vm_asset_payload[:payload][0][0][:data][:item_id]
        probe_asset_payload = construct_probe_asset_payload({software_name: 'Github desktop', cloud_info: {instance_id: instance_id, provider: 'VMWARE_VCENTER' }})

        Sidekiq::Testing.inline! do
          allow(CloudAdapter::Storage).to receive(:exists?).and_return(true)
          allow(CloudAdapter::Storage).to receive(:read).and_return(probe_asset_payload.to_json)
          allow_any_instance_of(Asset::CloudDiscovery::SoftwareInstallationUpdater).to receive(:more_than_one_asset_match_for_bios_uuid?).and_return(true)
          Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: vm_asset_payload })
        end

        cloud_asset = Cmdb::ConfigItem.active.joins(:cmdb_ci_level_1_field).where({ Cmdb::CiLevel_1Field.cloud_item_id_table_column => instance_id, ci_type_id: get_ci_type_id(:vmware_vcenter_vm) }).first
        expect(cloud_asset.application_installations.count).to be_eql(0)
      end

    end

  end

  describe Asset::CloudDiscovery::InitiateCloudDiscoveryPoller, type: :worker do
    let(:args) { { some: 'args' } }
    let(:worker) { described_class.new }

    before do
      allow(worker).to receive(:queue_attributes).and_return({ 'ApproximateNumberOfMessages' => '10' })
      allow(worker).to receive(:pollers_count).and_return(2)
    end

    it 'enqueues the correct number of pollers' do
      worker.perform(args)
    end
  end
end
