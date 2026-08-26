# frozen_string_literal: true
require_relative '../../spec_helper'

describe Asset::AssetCandidateDestroyWorker do

  after(:each) do
    Cmdb::AssetCandidate.all.each { |asset_candidate| asset_candidate.destroy }
  end

  it 'should destroy asset candidates', :sidekiq_testing_inline do
    source_id = Faker::Number.number(digits: 8).to_i
    source_type = Cmdb::AssetCandidate.source_types[:alert_integrations]
    FactoryBot.create_list(:asset_candidates, 2, source_id: source_id)
    described_class.new.perform({ source_id: source_id, source_type: source_type })
    expect(@account.asset_candidates.where(source_id: source_id)).to be_blank
  end

  it 'should not destroy asset candidates when source_id is not passed', :sidekiq_testing_inline do
    source_id = Faker::Number.number(digits: 8).to_i
    source_type = Cmdb::AssetCandidate.source_types[:alert_integrations]
    FactoryBot.create_list(:asset_candidates, 2, source_id: source_id)
    described_class.new.perform({ source_type: source_type })
    expect(@account.asset_candidates.where(source_type: source_type)).to be_present
  end

  it 'should not destroy asset candidates when source_type is not passed', :sidekiq_testing_inline do
    source_id = Faker::Number.number(digits: 8).to_i
    FactoryBot.create_list(:asset_candidates, 2, source_id: source_id)
    described_class.new.perform({ source_id: source_id })
    expect(@account.asset_candidates.where(source_id: source_id)).to be_present
  end
end
