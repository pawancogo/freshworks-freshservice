# frozen_string_literal: true
require 'rails_helper'

RSpec.describe ExplorePlan::FeatureRecommendation do

  describe '#all' do
    context 'when feature recommendation is present' do
      it 'returns the recommended features' do
        BaseRedis.set_key(@account.feature_recommendations.send(:account_redis_key), [{'value' => 0, 'name' => 'round_robin', 'segment' => 'SMB', 'agent_bucket' => '11-20', 'percentile_benchmarks' => {'25' => 0, '50' => 0, '75' => 0}}, {'value' => 0, 'name' => 'canned_responses', 'segment' => 'SMB', 'agent_bucket' => '11-20', 'percentile_benchmarks' => {'25' => 0, '50' => 1, '75' => 7}}, {'value' => 13, 'name' => 'solution_articles', 'segment' => 'SMB', 'agent_bucket' => '11-20', 'percentile_benchmarks' => {'25' => 2, '50' => 16, '75' => 61}}, {'value' => 1, 'name' => 'csat_enabled', 'segment' => 'SMB', 'agent_bucket' => '11-20', 'percentile_benchmarks' => {'25' => 1, '50' => 1, '75' => 1}}, {'value' => 0, 'name' => 'employee_onboarding', 'segment' => 'SMB', 'agent_bucket' => '11-20', 'percentile_benchmarks' => {'25' => 0, '50' => 0, '75' => 0}}, {'value' => 0, 'name' => 'ticket_templates', 'segment' => 'SMB', 'agent_bucket' => '11-20', 'percentile_benchmarks' => {'25' => 0, '50' => 0, '75' => 1}}, {'value' => 31, 'name' => 'workflows', 'segment' => 'SMB', 'agent_bucket' => '11-20', 'percentile_benchmarks' => {'25' => 18, '50' => 24, '75' => 37}}, {'value' => 33, 'name' => 'scenario_automations', 'segment' => 'SMB', 'agent_bucket' => '11-20', 'percentile_benchmarks' => {'25' => 3, '50' => 6, '75' => 14}}, {'value' => 62, 'name' => 'service_items', 'segment' => 'SMB', 'agent_bucket' => '11-20', 'percentile_benchmarks' => {'25' => 12, '50' => 39, '75' => 46}}, {'value' => 0, 'name' => 'aws_iam_gcp_aws_cloudformation_aws_ec2', 'segment' => 'SMB', 'agent_bucket' => '11-20', 'percentile_benchmarks' => {'25' => 0, '50' => 0, '75' => 0}}].to_json)
        fr = @account.feature_recommendations
        expect(fr.all.first.keys).to eq(%w(value name segment agent_bucket percentile_benchmarks))
      end
    end
  end

  describe '#map_to' do
    it 'maps an account to an another account' do
      fr = @account.feature_recommendations
      fr.map_to(12)
      expect(fr.mapped_to).to eq('12')
      fr.unset_mapped_to
    end
  end

  describe '#mapped_to' do
    it 'maps an account to an another account' do
      fr = @account.feature_recommendations
      fr.map_to(12)
      expect(fr.mapped_to).to eq('12')
      fr.unset_mapped_to
    end
  end

  describe '#unset_mapped_to' do
    it 'unsets an account mapping' do
      fr = @account.feature_recommendations
      fr.map_to(12)
      expect(fr.mapped_to).to eq('12')
      fr.unset_mapped_to
      expect(fr.mapped_to).to eq(@account.id)
    end
  end
end
