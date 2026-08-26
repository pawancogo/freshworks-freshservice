# frozen_string_literal: true
require 'spec_helper'

describe DisplayAlertIntelligenceFeature do

  before(:each) do
    display_alert_intelligence_feature = @account.features.display_alert_intelligence.destroy
    display_alert_intelligence_feature.run_callbacks(:commit)
    @account.clear_account_features_cache
    @account.reload
  end

  context '#create' do
    it 'should validate for trial accounts & no insight addons ' do
      begin
        allow_any_instance_of(Subscription).to receive(:active?).and_return(false)
        display_alert_intelligence_feature = @account.features.display_alert_intelligence.create
        expect(display_alert_intelligence_feature.errors.full_messages.first).to be_eql('Alert Intelligence can be added only for active accounts with insights addon')
      end
    end
    
    it 'should add depenedent feature display_alert_intelligence_feature only when creating ams when susbcription is active and has insight addon' do
      begin
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        allow_any_instance_of(::Account).to receive(:freddy_insights_feature?).and_return(true)
        @account.features.alert_management.create
        @account.clear_account_features_cache
        @account.reload
        expect(@account.features.display_alert_intelligence?).to be_truthy
      ensure
        @account.features.alert_management.destroy
        @account.features.display_alert_intelligence.destroy
      end
    end
    
    it 'should add depenedent feature display_alert_intelligence_feature only when creating ams when susbcription is active and has pro migration addon' do
      begin
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        allow_any_instance_of(Account).to receive(:addons_from_cache).and_return({freddy_freshservice_pro: 'testagent'})
        @account.features.alert_management.create
        @account.clear_account_features_cache
        @account.reload
        expect(@account.features.display_alert_intelligence?).to be_truthy
      ensure
        @account.features.alert_management.destroy
        @account.features.display_alert_intelligence.destroy
      end
    end
    
    it 'should add dependent feature display_alert_intelligence_feature only when creating ams when subscription is active and has enterprise migration addon' do
      begin
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        allow_any_instance_of(Account).to receive(:addons_from_cache).and_return({freddy_freshservice_enterprise: 'testagent'})
        @account.features.alert_management.create
        @account.clear_account_features_cache
        @account.reload
        expect(@account.features.display_alert_intelligence?).to be_truthy
      ensure
        @account.features.alert_management.destroy
        @account.features.display_alert_intelligence.destroy
      end
    end
  end
end
