# frozen_string_literal: true
require 'spec_helper'

describe MspPluginFeature do

  it 'should update account data version on msp feature creation' do
    feature_status = @account.features_included?(:msp_plugin)
    @account.features.msp_plugin.destroy
    old_version = DataVersion::Account.get(@account.id)
    @account.features.msp_plugin.create
    expect(DataVersion::Account.get(@account.id)).to_not be_eql(old_version)
  ensure
    @account.features.msp_plugin.destroy unless feature_status
  end

  it 'should update account data version on msp feature deletion' do
    feature_status = @account.features_included?(:msp_plugin)
    @account.features.msp_plugin.create
    old_version = DataVersion::Account.get(@account.id)
    @account.features.msp_plugin.destroy
    expect(DataVersion::Account.get(@account.id)).to_not be_eql(old_version)
  ensure
    @account.features.msp_plugin.create if feature_status
  end

  context '#post_trigger_signup_callbacks' do
    it 'Should push data to central' do
      allow_any_instance_of(Account).to receive(:msp_website_signup?).and_return(true)
      expect_any_instance_of(MspPluginFeature).to receive(:push_to_central_v2)
      expect_any_instance_of(::UtilityConcerns::CentralService).to receive(:push_to_central_v2)
      described_class.new.trigger_post_signup_callbacks
    end
  end

  describe '#should_hypertrail_consume?' do
    context 'when action is :update' do
      let(:action) { :update }

      context 'when model_changes is blank' do
        let(:model_changes) { {} }

        it 'returns false' do
          expect(subject.send(:should_hypertrail_consume?, action, model_changes)).to eq(false)
        end
      end

      context 'when model_changes is not blank' do
        let(:model_changes) { { some_key: 'value' } }

        it 'returns true' do
          expect(subject.send(:should_hypertrail_consume?, action, model_changes)).to eq(true)
        end
      end
    end

    context 'when action is not :update' do
      let(:action) { :create }
      let(:model_changes) { { other_key: 'value' } }

      it 'returns true' do
        expect(subject.send(:should_hypertrail_consume?, action, model_changes)).to eq(true)
      end
    end
  end

  describe '#business_agent_presence' do
    let(:msp_plugin_feature) { described_class.new }

    context 'when account is in essentials plan' do
      before do
        allow(msp_plugin_feature).to(receive(:account).and_return(@account))
        ::Subscription::CloudTypes.set_current_as(:esm)
        allow(@account).to receive(:business_agent_type_addon?).and_return(false)
      end

      it 'adds error for essentials plan' do
        msp_plugin_feature.send(:business_agent_presence)
        expect(msp_plugin_feature.errors[:base]).to include('Msp mode cannot be enabled if account is in esm cloud')
      end
    end

    context 'when account meets all requirements' do
      before do
        allow(@account).to receive(:business_agent_type_addon?).and_return(false)
        ::Subscription::CloudTypes.set_current_as(:itsm)
      end

      it 'does not add any errors' do
        msp_plugin_feature.send(:business_agent_presence)
        expect(msp_plugin_feature.errors[:base]).to be_empty
      end
    end
  end
end
