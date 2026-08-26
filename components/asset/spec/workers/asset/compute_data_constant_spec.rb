# frozen_string_literal: true

require_relative '../../spec_helper'

module Asset
  class ComputeDataConstantSpec
    describe Asset::CloudDiscovery::AssetsDataProcessor do
      before_all do
        @account.make_current
      end

      it 'should check compute ci type level5 data count' do
        ci_type_ids = Asset::CloudDiscoveryDataConstants.cmdb_compute_type_data_level5
        expect(ci_type_ids.count).to be_eql(1)
      end
      it 'should check compute ci type level4 data count' do
        ci_type_ids = Asset::CloudDiscoveryDataConstants.cmdb_compute_type_data_level4
        expect(ci_type_ids.count).to be_eql(6)
      end

      it 'should check compute ci type level3 data count' do
        ci_type_ids = Asset::CloudDiscoveryDataConstants.cmdb_compute_type_data_level3
        expect(ci_type_ids.count).to be_eql(1)
      end

      it 'should check compute eks ci type level3 data count' do
        ci_type_ids = Asset::CloudDiscoveryDataConstants.cmdb_eks_kubernetes_level3_data
        expect(ci_type_ids.count).to be_eql(11)
      end

      it 'should check compute eks ci type level3 data count for new heirarchy' do
        @account.enable_advanced_cloud_hierarchy_migration!
        ci_type_ids = Asset::CloudDiscoveryDataConstants.cmdb_eks_kubernetes_level3_data
        expect(ci_type_ids.count).to be_eql(10)
      end

      it 'should check compute gcp ci type level3 data count' do
        ci_type_ids = Asset::CloudDiscoveryDataConstants.cmdb_gcp_level3_data
        expect(ci_type_ids.count).to be_eql(10)
      end

      it 'should check compute gcp ci type level3 data count for new heirarchy' do
        @account.enable_advanced_cloud_hierarchy_migration!
        ci_type_ids = Asset::CloudDiscoveryDataConstants.cmdb_gcp_level3_data
        expect(ci_type_ids.count).to be_eql(9)
      end

      it 'should check compute eks ci type level2 data count' do
        ci_type_ids = Asset::CloudDiscoveryDataConstants.cmdb_kubernetes_level2_data
        expect(ci_type_ids.count).to be_eql(11)
      end

      it 'should check compute eks ci type level2 data count for new heirarchy' do
        @account.enable_advanced_cloud_hierarchy_migration!
        ci_type_ids = Asset::CloudDiscoveryDataConstants.cmdb_kubernetes_level2_data
        expect(ci_type_ids.count).to be_eql(10)
      end

      it 'should check compute gcp ci type fields data count' do
        ci_type_ids = Asset::CloudDiscoveryDataConstants.cmdb_gcp_field_data
        expect(ci_type_ids.count).to be_eql(76)
      end

      it 'should check compute gcp ci type fields data count for new heirarchy' do
        @account.enable_advanced_cloud_hierarchy_migration!
        ci_type_ids = Asset::CloudDiscoveryDataConstants.cmdb_gcp_field_data
        expect(ci_type_ids.count).to be_eql(65)
      end

      it 'should check compute eks ci type fields data count' do
        ci_type_ids = Asset::CloudDiscoveryDataConstants.cmdb_eks_kubernetes_field_data
        expect(ci_type_ids.count).to be_eql(93)
      end

      it 'should check compute eks ci type fields data count for new heirarchy' do
        @account.enable_advanced_cloud_hierarchy_migration!
        ci_type_ids = Asset::CloudDiscoveryDataConstants.cmdb_eks_kubernetes_field_data
        expect(ci_type_ids.count).to be_eql(84)
      end

      it 'should check cmdb hardware and computer fields data count' do
        max_position_hardware = Cmdb::CiTypeField.where(ci_type_id:  Cmdb::CiType.hardware.id).maximum(:position)
        max_position_computer = Cmdb::CiTypeField.where(ci_type_id:  Cmdb::CiType.computer.id).maximum(:position)
        ci_type_ids = Asset::CloudDiscoveryDataConstants.cmdb_hardware_and_computer_fields(max_position_hardware, max_position_computer, account.itam_dynamic_dropdown?)
        expect(ci_type_ids.count).to be_eql(12)
      end

      it 'should check cmdb compute type aws vm node fields data count' do
        ci_type_ids = Asset::CloudDiscoveryDataConstants.cmdb_compute_type_aws_vm_node_fields
        expect(ci_type_ids.count).to be_eql(23)
      end

      it 'should check cmdb compute type gcp azure vm fields data count' do
        ci_type_ids = Asset::CloudDiscoveryDataConstants.cmdb_compute_type_gcp_azure_vm_fields
        expect(ci_type_ids.count).to be_eql(18)
      end

      it 'should check cmdb compute type vmware vm host fields data count' do
        ci_type_ids = Asset::CloudDiscoveryDataConstants.cmdb_compute_type_vmware_vm_host_fields
        expect(ci_type_ids.count).to be_eql(28)
      end

      it 'should return static_choices: true for region, az, instance type and physical subtype when itam_dynamic_dropdown flag is disabled' do
        hardware_max_position = Cmdb::CmdbConstants::DEFAULT_FIXTURE_HARDWARE_ASSET_TYPE_MAX_POSITION
        computer_max_position = Cmdb::CmdbConstants::DEFAULT_FIXTURE_COMPUTER_ASSET_TYPE_MAX_POSITION
        allow(Account).to receive(:current).and_return(@account)
        allow(Account.current).to receive(:itam_dynamic_dropdown?).and_return(false)
        fields = Asset::CloudDiscoveryDataConstants.cmdb_hardware_and_computer_fields(hardware_max_position, computer_max_position, Account.current.itam_dynamic_dropdown?)
        expect(fields[1][:field_options]).to eql({ 'static_choices' => true })
        expect(fields[3][:field_options]).to eql({ 'static_choices' => true })
        expect(fields[4][:field_options]).to eql({ 'static_choices' => true })
        expect(fields[9][:field_options]).to eql({ 'static_choices' => true })
      end

      it 'should return field_options as empty hash for region, az, instance type and physical subtype when itam_dynamic_dropdown flag is enabled' do
        hardware_max_position = Cmdb::CmdbConstants::DEFAULT_FIXTURE_HARDWARE_ASSET_TYPE_MAX_POSITION
        computer_max_position = Cmdb::CmdbConstants::DEFAULT_FIXTURE_COMPUTER_ASSET_TYPE_MAX_POSITION
        @account.enable_itam_dynamic_dropdown!
        fields = Asset::CloudDiscoveryDataConstants.cmdb_hardware_and_computer_fields(hardware_max_position, computer_max_position, Account.current.itam_dynamic_dropdown?)
        expect(fields[1][:field_options]).to be_nil
        expect(fields[3][:field_options]).to be_nil
        expect(fields[4][:field_options]).to be_nil
        expect(fields[9][:field_options]).to be_nil
      end
    end
  end
end
