# frozen_string_literal: true
require_relative '../../../spec_helper'

describe Billing::Events::InvoiceGenerated do

  before(:each) do
    @account.make_current
    @account.account_additional_settings.update(additional_settings: {})
    allow(@account).to receive(:workflow_orchestration?).and_return(true)
    ubx_subscription_id = Faker::Number.number(digits: 18)
    allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
  end

  it "should enable payment banner and auto collection" do
    type = "invoice_generated"
    subscription = @account.subscription
    invoice_due_date = (Time.current.to_i + 3.days).to_i
    content = invoice_params({ invoice: { subscription_id: subscription.ubx_subscription_id, due_date: invoice_due_date}})
    url = "https://int.ubx.freshworks360.io/subscriptions/#{subscription.ubx_subscription_id}"
    stub_request(:get, url).to_return(status: 200, body: ubx_subscription_object.to_json)
    event_handler = Billing::Events.const_get(type.camelize).new(content, {})
    event_handler.pre_process
    event_handler.execute
    event_handler.post_process
    @account.account_additional_settings_from_cache.additional_settings[:pmt_banner_enabled].should eql true
    @account.account_additional_settings_from_cache.additional_settings[:auto_collection].should eql "on"
    @account.account_additional_settings_from_cache.additional_settings[:invoice_due_date].should eql invoice_due_date
  end

  it "should disable payment banner when invoice is paid" do
    type = "invoice_generated"
    subscription = @account.subscription
    @account.account_additional_settings.update(additional_settings: { pmt_banner_enabled: true, auto_collection: "on"})
    content = invoice_params({ invoice: { subscription_id: subscription.ubx_subscription_id, status: "paid", auto_collection: "on"}})
    url = "https://int.ubx.freshworks360.io/subscriptions/#{subscription.ubx_subscription_id}"
    stub_request(:get, url).to_return(status: 200, body: ubx_subscription_object.to_json)
    event_handler = Billing::Events.const_get(type.camelize).new(content, {})
    event_handler.pre_process
    event_handler.execute
    event_handler.post_process
    @account.account_additional_settings_from_cache.additional_settings[:pmt_banner_enabled].should eql nil
  end

  it "should update orch pack" do
    type = "invoice_generated"
    orch_payload = [
          {
            "amount" => 25000,
            "customer_id" => "458937741805520581_INT",
            "date_from" => 1656399344,
            "date_to" => 1657263344,
            "description" => "Freshservice - Orchestration Transaction Pack",
            "discount_amount" => 0,
            "entity_id" => "fs_orch_pack",
            "entity_type" => "addon",
            "id" => "li_AzyzfrTA26qSW6KG",
            "is_taxed" => false,
            "item_level_discount_amount" => 0,
            "object" => "line_item",
            "pricing_model" => "per_unit",
            "quantity" => 5,
            "subscription_id" => "458937997249396865",
            "tax_amount" => 0,
            "tax_exempt_reason" => "export",
            "unit_amount" => 25000
          }.deep_symbolize_keys
        ]
    subscription = @account.subscription
    @account.account_additional_settings.update(additional_settings: { pmt_banner_enabled: true, auto_collection: "on"})
    content = invoice_params({ invoice: { subscription_id: subscription.ubx_subscription_id, status: "paid", auto_collection: "on", line_items: orch_payload}})
    url = "https://int.ubx.freshworks360.io/subscriptions/#{subscription.ubx_subscription_id}"
    stub_request(:get, url).to_return(status: 200, body: ubx_subscription_object.to_json)
    existing_quantity = @account.subscription&.transaction_limit&.dig('orchestration').to_i
    event_handler = Billing::Events.const_get(type.camelize).new(content, {})
    event_handler.pre_process
    event_handler.execute
    event_handler.post_process
    p "existing_quantity ", existing_quantity
    p "@account.subscription ", @account.subscription
    @account.subscription.transaction_limit["orchestration"].should eql(existing_quantity + orch_payload.first[:quantity])
  end

  context 'day pass line item purchase' do
    it 'should purchase day pass if day pass revamp is enabled' do
      type = "invoice_generated"
      day_pass_payload = [
        {
          "id": "li_169khSUNo5bsr2shz",
          "date_from": 1725818266,
          "date_to": 1727679600,
          "unit_amount": 1800,
          "quantity": 10,
          "amount": 18000,
          "pricing_model": "per_unit",
          "is_taxed": true,
          "tax_amount": 0,
          "tax_rate": 0,
          "object": "line_item",
          "subscription_id": "748588560237658307",
          "customer_id": "748588560128606402_INT",
          "description": "Freshservice - Enterprise Day Pass",
          "entity_type": "addon",
          "entity_id": "enterprise",
          "tax_exempt_reason": "zero_rated",
          "discount_amount": 0,
          "item_level_discount_amount": 0
        }
      ]
      subscription = @account.subscription
      BaseRedis.set_key(Itil::RedisKeys::CB_DAY_PASS_PURCHASE % { region: PodConfig['CURRENT_POD'] }, 1)
      content = invoice_params({ invoice: { subscription_id: subscription.ubx_subscription_id, status: "paid", auto_collection: "on", line_items: day_pass_payload}})
      url = "https://int.ubx.freshworks360.io/subscriptions/#{subscription.ubx_subscription_id}"
      stub_request(:get, url).to_return(status: 200, body: ubx_subscription_object.to_json)
      event_handler = Billing::Events.const_get(type.camelize).new(content, payload: {event_payload: {source: Ubx::Constants::ADMIN_CONSOLE}})
      existing_quantity = @account.day_pass_config.available_passes
      event_handler.pre_process
      event_handler.execute
      event_handler.post_process
      @account.day_pass_config.reload
      @account.day_pass_config.available_passes.should eql(existing_quantity + 10)
      BaseRedis.remove_key(Itil::RedisKeys::CB_DAY_PASS_PURCHASE % { region: PodConfig['CURRENT_POD'] })
    end

    it 'should not purchase day pass is redis key is not present' do
      type = "invoice_generated"
      day_pass_payload = [
        {
          "id": "li_169khSUNo5bsr2shz",
          "date_from": 1725818266,
          "date_to": 1727679600,
          "unit_amount": 1800,
          "quantity": 10,
          "amount": 18000,
          "pricing_model": "per_unit",
          "is_taxed": true,
          "tax_amount": 0,
          "tax_rate": 0,
          "object": "line_item",
          "subscription_id": "748588560237658307",
          "customer_id": "748588560128606402_INT",
          "description": "Freshservice - Enterprise Day Pass",
          "entity_type": "addon",
          "entity_id": "enterprise",
          "tax_exempt_reason": "zero_rated",
          "discount_amount": 0,
          "item_level_discount_amount": 0
        }
      ]
      subscription = @account.subscription
      content = invoice_params({ invoice: { subscription_id: subscription.ubx_subscription_id, status: "paid", auto_collection: "on", line_items: day_pass_payload}})
      url = "https://int.ubx.freshworks360.io/subscriptions/#{subscription.ubx_subscription_id}"
      stub_request(:get, url).to_return(status: 200, body: ubx_subscription_object.to_json)
      event_handler = Billing::Events.const_get(type.camelize).new(content, payload: {event_payload: {source: Ubx::Constants::ADMIN_CONSOLE}})
      existing_quantity = @account.day_pass_config.available_passes
      event_handler.pre_process
      event_handler.execute
      event_handler.post_process
      @account.day_pass_config.reload
      @account.day_pass_config.available_passes.should eql(existing_quantity)
    end

    it 'Should do nothing if entity id is invalid' do
      type = "invoice_generated"
      day_pass_payload = [
        {
          "id": "li_169khSUNo5bsr2shz",
          "date_from": 1725818266,
          "date_to": 1727679600,
          "unit_amount": 1800,
          "quantity": 10,
          "amount": 18000,
          "pricing_model": "per_unit",
          "is_taxed": true,
          "tax_amount": 0,
          "tax_rate": 0,
          "object": "line_item",
          "subscription_id": "748588560237658307",
          "customer_id": "748588560128606402_INT",
          "description": "INVALID DESCRIPTION",
          "entity_type": "addon",
          "entity_id": "INVALID ID",
          "tax_exempt_reason": "zero_rated",
          "discount_amount": 0,
          "item_level_discount_amount": 0
        }
      ]
      subscription = @account.subscription
      content = invoice_params({ invoice: { subscription_id: subscription.ubx_subscription_id, status: "paid", auto_collection: "on", line_items: day_pass_payload}})
      url = "https://int.ubx.freshworks360.io/subscriptions/#{subscription.ubx_subscription_id}"
      stub_request(:get, url).to_return(status: 200, body: ubx_subscription_object.to_json)
      event_handler = Billing::Events.const_get(type.camelize).new(content, payload: {event_payload: {source: Ubx::Constants::ADMIN_CONSOLE}})
      existing_day_pass_quantity = @account.day_pass_config.available_passes
      existing_orch_quantity = @account.subscription&.transaction_limit&.dig('orchestration').to_i
      event_handler.pre_process
      event_handler.execute
      event_handler.post_process
      @account.day_pass_config.reload
      @account.day_pass_config.available_passes.should eql(existing_day_pass_quantity)
      (@account.subscription.transaction_limit.try('orchestration').to_i).should eql(existing_orch_quantity)
    end
  end

  it "should update connector app pack" do
    type = "invoice_generated"
    entity_id = "#{Ubx::Constants::FEATURE_ADDON_CBNAME[:connector_app]}_#{current_account.currency_name.downcase}"
    connector_app_payload = [ { "amount" => 25000, "customer_id" => "458937741805520581_INT", "date_from" => 1656399344, "date_to" => 1657263344, "description" => "Freshservice - Connector App Recurring Pack", "discount_amount" => 0, "entity_id" => entity_id, "entity_type" => "addon", "id" => "li_AzyzfrTA26qSW6KG", "is_taxed" => false, "item_level_discount_amount" => 0, "object" => "line_item", "pricing_model" => "per_unit", "quantity" => 5, "subscription_id" => "458937997249396865", "tax_amount" => 0, "tax_exempt_reason" => "export", "unit_amount" => 25000 }.deep_symbolize_keys ]
    subscription = @account.subscription
    @account.account_additional_settings.update(additional_settings: { pmt_banner_enabled: true, auto_collection: "on"})
    content = invoice_params({ invoice: { subscription_id: subscription.ubx_subscription_id, status: "paid", auto_collection: "on", line_items: connector_app_payload}})
    url = "https://int.ubx.freshworks360.io/subscriptions/#{subscription.ubx_subscription_id}"
    stub_request(:get, url).to_return(status: 200, body: ubx_subscription_object.to_json)
    event_handler = Billing::Events.const_get(type.camelize).new(content, {})
    event_handler.pre_process
    event_handler.execute
    event_handler.post_process
    p "@account.subscription ", @account.subscription
  end

  it "should not update connector app pack without entity_id" do
    type = "invoice_generated"
    connector_app_payload = [ { "amount" => 25000, "customer_id" => "458937741805520581_INT", "date_from" => 1656399344, "date_to" => 1657263344, "description" => "Freshservice - Connector App Recurring Pack", "discount_amount" => 0, "entity_type" => "addon", "id" => "li_AzyzfrTA26qSW6KG", "is_taxed" => false, "item_level_discount_amount" => 0, "object" => "line_item", "pricing_model" => "per_unit", "quantity" => 5, "subscription_id" => "458937997249396865", "tax_amount" => 0, "tax_exempt_reason" => "export", "unit_amount" => 25000 }.deep_symbolize_keys ]
    subscription = @account.subscription
    @account.account_additional_settings.update(additional_settings: { pmt_banner_enabled: true, auto_collection: "on"})
    content = invoice_params({ invoice: { subscription_id: subscription.ubx_subscription_id, status: "paid", auto_collection: "on", line_items: connector_app_payload}})
    url = "https://int.ubx.freshworks360.io/subscriptions/#{subscription.ubx_subscription_id}"
    stub_request(:get, url).to_return(status: 200, body: ubx_subscription_object.to_json)
    event_handler = Billing::Events.const_get(type.camelize).new(content, {})
    event_handler.pre_process
    event_handler.execute
    event_handler.post_process
    p "@account.subscription ", @account.subscription
  end
end
