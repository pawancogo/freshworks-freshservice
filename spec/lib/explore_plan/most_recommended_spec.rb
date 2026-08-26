# frozen_string_literal: true

RSpec.describe ExplorePlan::MostRecommended do
  include FeatureRecommendationsTestHelper

  let(:feature_recommendation) { instance_double(ExplorePlan::FeatureRecommendation) }
  let(:feature_data) { sample_master_list['features'].first }

  before(:each) do
    @agent.make_current
    BaseRedis.set_key(master_list_key, sample_master_list.to_json)
    allow(feature_recommendation).to receive(:all).and_return(sample_master_list)
    BaseRedis.remove_key(check_later_key)
    BaseRedis.remove_key(user_skip_key)
  end

  before_all do
    @agent.make_current
  end

  it 'should return the most recommended feature' do
    actual_response = described_class.new(feature_recommendation: feature_recommendation).call
    expect(actual_response).to eq(expected_response)
  end

  it 'should returns nil when there are no feature recommendations' do
    allow(feature_recommendation).to receive(:all).and_return({})
    BaseRedis.set_key(master_list_key, {}.to_json)
    actual_response = described_class.new(feature_recommendation: feature_recommendation).call
    expect(actual_response).to be_nil
  end

  it 'should exclude user-skipped features from the most recommended' do
    expect(described_class.new(feature_recommendation: feature_recommendation).call).to eq(expected_response)
    skip_user_keys(%w(canned_responses service_items))
    actual_response = described_class.new(feature_recommendation: feature_recommendation).call
    expect(actual_response['name']).to eq(sample_master_list['features'].second['name'])
  end

  it 'should exclude all user-skipped features from the most recommended' do
    skip_user_keys(ExplorePlan::FEATURES)
    actual_response = described_class.new(feature_recommendation: feature_recommendation).call
    expect(actual_response).to be_nil
  end

  it 'should exclude check-later features from the most recommended' do
    expect(described_class.new(feature_recommendation: feature_recommendation).call).to eq(expected_response)
    BaseRedis.sadd(check_later_key, 'canned_responses')
    actual_response = described_class.new(feature_recommendation: feature_recommendation).call
    expect(actual_response['name']).to eq(sample_master_list['features'].second['name'])
  end

  it 'should exclude all check-later features from the most recommended' do
    set_check_later_keys
    actual_response = described_class.new(feature_recommendation: feature_recommendation).call
    expect(actual_response).to eq(expected_response)
  end

  private

  def expected_response
    @expected_response ||= feature_data.merge!({
      segment: 'SMB', agent_bucket: '1-10',
      binary: false,
      goal: ExplorePlan::FEATURES[feature_data['name']][:goal],
      total_recommended_features: sample_master_list['features'].size
    })
  end
end
