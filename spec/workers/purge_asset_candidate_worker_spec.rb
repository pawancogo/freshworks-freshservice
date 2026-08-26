# frozen_string_literal: true
require 'spec_helper'
RSpec.describe PurgeAssetCandidateWorker do
  include Cmdb::CmdbTestHelper

  it { is_expected.to be_processed_in :destroy_cmdb }
  it { is_expected.to be_retryable 1 }

  it 'should delete unmapped Active asset candidates created before 1 month' do
    allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(nil)
    asset_candidates = FactoryBot.create_list(:asset_candidates, 3)
    asset_candidates.first.update(created_at: 2.months.ago)
    described_class.new.perform({ account_id: @account.id })
    expect(@account.asset_candidates.find_by(id: asset_candidates.first.id)).to be_nil
    expect(@account.asset_candidates.active.unmapped.where('id in (?)', asset_candidates.map(&:id)).count).to be_eql(asset_candidates.count - 1)
  end

  it 'should not delete mapped active candidates created before 1 month' do
    allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(nil)
    asset_candidates = FactoryBot.create_list(:asset_candidates, 2, created_at: 35.days.ago)
    asset_candidates.second.update(asset_id: create_config_item({ ci_type_id: Cmdb::CiType.services.id }).id)
    described_class.new.perform({ account_id: @account.id })
    expect(@account.asset_candidates.find_by(id: asset_candidates.first.id)).to be_nil
    expect(@account.asset_candidates.find_by(id: asset_candidates.second.id)).not_to be_nil
  end

  it 'should delete unmapped Dismissed candidates created before 1 month' do
    allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(nil)
    dismissed_candidates = FactoryBot.create_list(:dismissed_asset_candidates, 3)
    dismissed_candidates.first.update(created_at: 2.months.ago)
    asset_candidate_to_be_purged = dismissed_candidates.first
    described_class.new.perform({ account_id: @account.id })
    expect(@account.asset_candidates.find_by(id: asset_candidate_to_be_purged.id)).to be_nil
    expect(@account.asset_candidates.deleted.unmapped.count).to be_eql(dismissed_candidates.count - 1)
  end

  it 'should not delete mapped dismissed candidates created before 1 month' do
    allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(nil)
    dismissed_candidates = FactoryBot.create_list(:dismissed_asset_candidates, 2, created_at: 35.days.ago, updated_at: 35.days.ago)
    dismissed_candidates.second.update(asset_id: create_config_item({ ci_type_id: Cmdb::CiType.services.id }).id)
    described_class.new.perform({ account_id: @account.id })
    expect(@account.asset_candidates.find_by(id: dismissed_candidates.first.id)).to be_nil
    expect(@account.asset_candidates.find_by(id: dismissed_candidates.second.id)).not_to be_nil
  end

  it 'should call AMS Proxy service with the deleted candidate id' do
    FactoryBot.create_list(:dismissed_asset_candidates, 2, created_at: 35.days.ago, updated_at: 35.days.ago)
    expect_any_instance_of(Ams::ProxyService).to receive(:initialize).once.and_return('')
    expect_any_instance_of(Ams::ProxyService).to receive(:perform).once.and_return('')
    described_class.new.perform({ account_id: @account.id })
  end

  it 'should not delete candidate in case of error' do
    asset_candidates = FactoryBot.create(:asset_candidates)
    asset_candidates.update(meta: nil, created_at: 35.days.ago)
    expect { described_class.new.perform({ account_id: @account.id }) }.to raise_error("Error while deleting Asset Candidates for account:: #{@account.id}")
  end
end
