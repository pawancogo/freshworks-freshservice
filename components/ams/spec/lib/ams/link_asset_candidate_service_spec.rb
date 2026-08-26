# frozen_string_literal: true

require_relative '../../spec_helper'

describe Ams::LinkAssetCandidateService do
  include Cmdb::CmdbTestHelper
  let(:asset) { create_config_item(ci_type_id: @account.ci_types.services.id) }
  let(:asset_candidate) { FactoryBot.create(:asset_candidates) }

  describe '#Calling LinkAssetCandidate' do
    it 'should call ams ProxyService' do
      expect_any_instance_of(Ams::ProxyService).to receive(:initialize).once.and_return('')
      expect_any_instance_of(Ams::ProxyService).to receive(:perform).once.and_return('')
      Ams::LinkAssetCandidateService.call(candidate_id: asset_candidate.id, asset_id: asset.display_id, asset_ref_id: asset.id)
    end
  end

end
