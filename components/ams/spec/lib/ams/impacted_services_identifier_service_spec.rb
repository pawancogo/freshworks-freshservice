# frozen_string_literal: true

require_relative '../../spec_helper'

describe ::Ams::ImpactedServicesIdentifierService, type: :helper do
  include Cmdb::CmdbTestHelper

  describe 'valid item parameter' do
    before do
      @account.make_current
      @account.reload
    end

    it 'return successful result' do
      asset = create_config_item(ci_type_id: @account.ci_types.services.id)
      params = { root_asset_display_name: asset.name, root_asset_display_id: asset.display_id, level: 3 }
      result = described_class.new(params).call
      expected_result = [{ asset_id: asset.id, display_id: asset.display_id, display_name: asset.name }]
      expect(result).to match_array(expected_result)
    end

    it 'return multiple items Error' do
      asset1 = create_config_item( name:'same name', ci_type_id: @account.ci_types.services.id)
      create_config_item(name:'same name', ci_type_id: @account.ci_types.services.id)
      params = { root_asset_display_name: asset1.name, root_asset_display_id: nil, level: 3 }
      expect { described_class.new(params).call }.to raise_error(Ams::Services::Errors::SameNamedItemsError)
    end

    it 'return No item found Error' do
      params = { root_asset_display_name: Faker::Name.name, root_asset_display_id: nil, level: 3 }
      expect { described_class.new(params).call }.to raise_error(Ams::Services::Errors::NoItemFoundError)
    end

    it 'return error if mandatory params not given' do
      params = { root_asset_display_name: nil, root_asset_display_id: nil, level: 3 }
      expect { described_class.new(params).call }.to raise_exception(Exception)
    end
  end
end
