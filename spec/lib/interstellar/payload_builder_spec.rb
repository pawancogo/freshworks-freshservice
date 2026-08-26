# frozen_string_literal: true
require 'spec_helper'

describe Interstellar::PayloadBuilder do
  context 'build_payload' do
    before do
      allow(BaseRedis).to receive(:key_exists?).and_return(true)
    end

    let(:admin_email) { "sample@freshservice.com" }

    def validate_payload(type, expected_payload, options = {})
      payload = Interstellar::PayloadBuilder.new(type).build_payload(options)
      if expected_payload[:contact]&.dig(:custom_field)
        actual_payload = payload.dup
        actual_payload[:contact][:custom_field].delete(:cf_cf_fservicesignupdate) if actual_payload[:contact][:custom_field].key?(:cf_cf_fservicesignupdate)
        actual_payload[:contact][:custom_field].delete(:cf_cf_fservicerenewaldate) if actual_payload[:contact][:custom_field].key?(:cf_cf_fservicerenewaldate)
        expect(actual_payload).to eq(expected_payload)
      else
        expect(payload).to eq(expected_payload)
      end
    end

    it 'should return new signup payload' do
      expected_payload = {
        unique_identifier: { emails: admin_email },
        contact: {
          custom_field: {
            cf_cf_fserviceaccountid: 1,
            cf_cf_fserviceaccounturl: "localhost.freshgenie.com",
            cf_cf_fserviceplan: "Enterprise",
            cf_cf_fservicemrr: "119.0",
            cf_cf_fserviceagentcount: "",
            cf_cf_fservicecustomerstatus: "Trial",
            cf_cf_fservicerenewalperiod: "1",
            cf_fservice_billing_url: "https:///subscriptions//checkout"
          }
        }
      }
      payload = Interstellar::PayloadBuilder.new(:new_signup).build_payload
      actual_payload = payload.dup
      signup_date = actual_payload[:contact][:custom_field].delete(:cf_cf_fservicesignupdate)
      renewal_date = actual_payload[:contact][:custom_field].delete(:cf_cf_fservicerenewaldate)
      expect(actual_payload).to eq(expected_payload)
      expect { Date.parse(signup_date) }.not_to raise_error
      expect { Date.parse(renewal_date) }.not_to raise_error
    end

    it 'should return new signup payload with conversion metrics' do
      @account.conversion_metric&.destroy
      ConversionMetric.new(account_id: @account.id, referrer: "http://#{Faker::Internet.domain_word}.com", landing_url: "http://#{Faker::Internet.domain_word}.com", first_referrer: "http://#{Faker::Internet.domain_word}.com", first_landing_url:'').save
      @account.reload
      payload = Interstellar::PayloadBuilder.new(:new_signup).build_payload
      custom_fields = payload[:contact][:custom_field]
      expect(custom_fields).to include(:cf_fserviceotherreferrer)
      expect(custom_fields).to include(:cf_cf_fservicesignupreferrer)
      expect(custom_fields).to include(:cf_cf_fservicelastreferrer)
      @account.conversion_metric&.destroy
    end

    it 'should return subscription_updated payload' do
      expected_payload = {
        contact: {
          custom_field: {
            cf_cf_fserviceplan: "Enterprise",
            cf_cf_fservicemrr: "119.0",
            cf_cf_fserviceagentcount: "",
            cf_cf_fservicecustomerstatus: "Trial",
            cf_cf_fservicerenewalperiod: "1",
            cf_fservice_billing_url: "https:///subscriptions//checkout"
          }
        },
        unique_identifier: { emails: admin_email }
      }
      validate_payload(:subscription_updated, expected_payload)
    end

    it 'should return account_activated payload' do
      expected_payload = {
        contact: { custom_field: { cf_cf_fserviceactivated: true } },
        unique_identifier: { emails: admin_email }
      }
      validate_payload(:account_activated, expected_payload)
    end

    it 'should return account_deleted payload' do
      expected_payload = {
        contact: { custom_field: { cf_cf_fservicecustomerstatus: "Deleted" } },
        unique_identifier: { emails: admin_email }
      }
      validate_payload(:account_deleted, expected_payload)
    end

    it 'should return high_intent_activity payload' do
      expected_payload = {
        unique_identifier: { emails: admin_email },
        contact: { custom_field: { cf_exintentscore: "High" } }
      }
      validate_payload(:high_intent_activity, expected_payload)
    end

    it 'should return update_lead payload for MSP accounts' do
      allow(Account.current).to receive(:mode).and_return('msp')
      expected_payload = {
        event_name: "survey_for_freshservice",
        goals_with_Freshservice_for_MSPs: ["Incident Management", "Service Desk Support"],
        team_size: "1 to 5",
        services_offered_by_msp: ["IT Service Desk", "IT Project Management"]
      }
      answers = { 'q1' => %w[option1 option2], 'q2' => ['option1'], 'q3' => %w[option1 option2] }
      validate_payload(:update_lead, expected_payload, answers)
    end
  end
end
