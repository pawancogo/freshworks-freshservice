# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ams::AlertAssetAssociationWorker do
  include Cmdb::ProductHelper
  include Cmdb::CmdbTestHelper

  it { is_expected.to be_retryable 1 }

  it { is_expected.to be_processed_in :ams_asset_sync }

  let(:asset) { create_config_item(ci_type_id: @account.ci_types.services.id) }

  describe '#calling AlertAssetAssociationWorker' do
    it 'should call ImpactedAssetsService with impacted services' do
      asset = create_config_item(ci_type_id: @account.ci_types.services.id)
      alert_id = Faker::Number.number(digits: 2)
      alerts_assets_map = [{
        alert_id: alert_id, root_asset_display_id: asset.display_id,
        root_asset_display_name: asset.name,
        level: rand(1..5)
      }]

      expect(::Ams::ImpactedServicesIdentifierService).to receive(:new).with(alerts_assets_map.first).and_call_original
      expect_any_instance_of(::Ams::ImpactedServicesIdentifierService).to receive(:call).once.and_call_original

      expect(::Ams::AlertAssetAssociationService).to receive(:new).with({
        alert_id: alert_id, impacted_assets: [{
          asset_id: asset.id, display_id: asset.display_id, display_name: asset.name
        }]
      }).and_call_original
      expect_any_instance_of(::Ams::AlertAssetAssociationService).to receive(:call).once

      described_class.new.perform({
        account_id: @account.id , alerts_assets_map: alerts_assets_map
      })
    end

    it 'should not call link asset service with zero impacted services' do
      asset = create_config_item(ci_type_id: @account.ci_types.hardware.id)
      alert_id = Faker::Number.number(digits: 2)
      alerts_assets_map = [{
                             alert_id: alert_id, root_asset_display_id: asset.display_id,
                             root_asset_display_name: asset.name,
                             level: rand(1..5)
                           }]

      expect(::Ams::ImpactedServicesIdentifierService).to receive(:new).with(alerts_assets_map.first).and_call_original
      expect_any_instance_of(::Ams::ImpactedServicesIdentifierService).to receive(:call).once.and_call_original

      expect(::Ams::AlertAssetAssociationService).not_to receive(:new)
      described_class.new.perform({ account_id: @account.id , alerts_assets_map: alerts_assets_map })
    end

    context 'alert suppression cases' do
      let(:occurrence_time) { Time.zone.now }
      before do
        allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(OpenStruct.new(status: 201, body: {}))
      end

      it 'should call AlertAssetChangeAssociationService' do
        asset = create_config_item(ci_type_id: @account.ci_types.services.id)
        impacted_assets = [{ asset_id: asset.id, display_id: asset.display_id, display_name: asset.name }]
        alert_id = Faker::Number.number(digits: 2)
        alerts_assets_map = [{
          alert_id: alert_id, root_asset_display_id: asset.display_id,
          root_asset_display_name: asset.name,
          level: rand(1..5),
          occurrence_time: occurrence_time
        }]

        expect(::Ams::ImpactedServicesIdentifierService).to receive(:new).with(alerts_assets_map.first).and_call_original
        expect_any_instance_of(::Ams::ImpactedServicesIdentifierService).to receive(:call).once.and_call_original

        expect(::Ams::AlertAssetChangeAssociationService).to receive(:new).with({
          alert_id: alert_id,
          impacted_assets: impacted_assets,
          resource_asset_id: asset.display_id,
          occurrence_time: occurrence_time
        }).and_call_original
        expect_any_instance_of(::Ams::AlertAssetChangeAssociationService).to receive(:call).once

        described_class.new.perform({
          account_id: @account.id , alerts_assets_map: alerts_assets_map
        })
      end

      it 'shouldnt call AlertAssetChangeAssociationService as there is no resource_asset' do
        asset = create_config_item(ci_type_id: @account.ci_types.services.id)
        impacted_assets = [{ asset_id: asset.id, display_id: asset.display_id, display_name: Faker::Name.name }]
        alert_id = Faker::Number.number(digits: 2)
        alerts_assets_map = [{
          alert_id: alert_id, root_asset_display_id: asset.display_id,
          root_asset_display_name: Faker::Lorem.word,
          level: rand(1..5),
          occurrence_time: occurrence_time
        }]

        allow_any_instance_of(::Ams::ImpactedServicesIdentifierService).to receive(:call).and_return(impacted_assets)

        expect(::Ams::AlertAssetAssociationService).to receive(:new).with({
          alert_id: alert_id,
          impacted_assets: impacted_assets
        }).and_call_original
        expect_any_instance_of(::Ams::AlertAssetAssociationService).to receive(:call).once

        expect(::Ams::AlertAssetChangeAssociationService).not_to receive(:new)
        expect_any_instance_of(::Ams::AlertAssetChangeAssociationService).not_to receive(:call)

        described_class.new.perform({
          account_id: @account.id , alerts_assets_map: alerts_assets_map
        })
      end

      it 'shouldnt call AlertAssetChangeAssociationService but call AlertAssetAssociationService' do
        asset = create_config_item(ci_type_id: @account.ci_types.services.id)
        alert_id = Faker::Number.number(digits: 2)
        alerts_assets_map = [{
          alert_id: alert_id, root_asset_display_id: asset.display_id,
          root_asset_display_name: asset.name,
          level: rand(1..5)
        }]

        expect(::Ams::ImpactedServicesIdentifierService).to receive(:new).with(alerts_assets_map.first).and_call_original
        expect_any_instance_of(::Ams::ImpactedServicesIdentifierService).to receive(:call).once.and_call_original

        expect(::Ams::AlertAssetAssociationService).to receive(:new).with({
          alert_id: alert_id,
          impacted_assets: [{ asset_id: asset.id, display_id: asset.display_id, display_name: asset.name }]
        }).and_call_original
        expect_any_instance_of(::Ams::AlertAssetAssociationService).to receive(:call).once

        expect(::Ams::AlertAssetChangeAssociationService).not_to receive(:new)
        expect_any_instance_of(::Ams::AlertAssetChangeAssociationService).not_to receive(:call)

        described_class.new.perform({
          account_id: @account.id , alerts_assets_map: alerts_assets_map
        })
      end
    end
  end
end
