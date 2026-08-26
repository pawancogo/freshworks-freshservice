# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ExplorePlan, type: :model do
  describe '#presigned_url' do
    it 'gets the presigned url' do
      S3_CONFIG[:explore_plan_bucket] ||= 'cdn.freshgenie.com'
      expect(ExplorePlan.presigned_url).to be_truthy
    end
  end
  it 'returns source_body' do
    allow(CloudAdapter::Storage).to receive(:read).and_return('')
    source_body_response = ExplorePlan.source_body
    expect(source_body_response).not_to be_nil
  end
  it 'returns etag' do
    allow(CloudAdapter::Storage).to receive(:get_object).and_return(double('test', etag: '12345'))
    etag_result = ExplorePlan.send(:etag)
    expect(etag_result).to eq('12345')
  end
  describe '#process_source_file' do
    context 'when new file is present in s3' do
      it 'calls ExplorePlan::ProcessSourceFile' do
        # stub
        expect(ExplorePlan).to receive(:new_file?).and_return(true)
        allow_any_instance_of(ExplorePlan::ProcessSourceFile).to receive(:call).and_return(true)
        allow(CloudAdapter::Storage).to receive(:get_object).and_return(double('test'))
        # stub
        expect(ExplorePlan.process_source_file).to eq(true)
      end
    end
    context 'when new file is not present' do
      it 'returns immediately' do
        expect(ExplorePlan).to receive(:new_file?).and_return(false)
        expect(ExplorePlan.process_source_file).to be_nil
      end
    end
  end
  describe '#unset_etag' do
    it 'unsets etag' do
      BaseRedis.set_key(Redis::RedisKeys::EXPLORE_PLAN_SOURCE_FILE_ETAG, 'etag')
      ExplorePlan.unset_etag
      expect(BaseRedis.get_key(Redis::RedisKeys::EXPLORE_PLAN_SOURCE_FILE_ETAG)).to be_nil
    end
  end
  describe '#new_file?' do
    context 'when s3 etag is same as the etag stored in redis' do
      it 'returns false' do
        expect(ExplorePlan).to receive(:etag).and_return('old-etag')
        BaseRedis.set_key(Redis::RedisKeys::EXPLORE_PLAN_SOURCE_FILE_ETAG, 'old-etag')
        expect(ExplorePlan.send(:new_file?)).to eq(false)
      end
    end
    context 'when s3 etag is not same as the etag stored in redis' do
      it 'returns true' do
        expect(ExplorePlan).to receive(:etag).and_return('new-etag')
        BaseRedis.set_key(Redis::RedisKeys::EXPLORE_PLAN_SOURCE_FILE_ETAG, 'old-etag')
        expect(ExplorePlan.send(:new_file?)).to eq(true)
      end
    end
  end

  ExplorePlan::FEATURES.each do |feature_name, feature|
    describe "#{feature_name} feature" do
      it 'should have a current value' do
        expect(feature[:current_value].call(@account)).to be_a(Numeric)
      end

      it 'should have a current value with active employee_onboarding_form and predictive_intelligence' do
        allow_any_instance_of(ActiveRecord::Associations::CollectionProxy).to receive(:predictive_intelligence).and_return(true)
        allow_any_instance_of(EmployeeOnboardingForm).to receive(:active?).and_return(true)
        expect(feature[:current_value].call(@account)).to be_a(Numeric)
      end

      it 'should have a validate function' do
        User.current = @agent
        expect(feature[:validate].call(@account)).to be_in([true, false])
      end
    end
  end
end
