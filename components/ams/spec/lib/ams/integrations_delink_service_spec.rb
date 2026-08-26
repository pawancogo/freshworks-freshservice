# frozen_string_literal: true

require_relative '../../spec_helper'

describe Ams::IntegrationsDelinkService do
  include Cmdb::CmdbTestHelper
  let(:asset) { create_config_item(ci_type_id: @account.ci_types.services.id) }

  describe '#enqueuing delink worker' do
    it 'should call ams ProxyService' do
      expect_any_instance_of(Ams::ProxyService).to receive(:initialize).once.and_return('')
      expect_any_instance_of(Ams::ProxyService).to receive(:perform).once.and_return('')
      Ams::IntegrationsDelinkService.call(asset_id: asset.display_id)
    end
  end

end
