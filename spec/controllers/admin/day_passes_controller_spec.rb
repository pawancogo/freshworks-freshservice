# frozen_string_literal: true
require 'spec_helper'
require "rails_helper.rb"
require Rails.root.join('components/billing/spec/support/ubx_events_helper.rb')

RSpec.describe Admin::DayPassesController do
	include SubscriptionHelper

  setup :activate_authlogic

  before_all do
    User.current = nil
    @account = @account
    @agent = @agent
  end

  before(:each) do
    @account.make_current
    login_admin
    allow(FileUtils).to receive(:remove_dir)
  end

  it 'should flash the error when quantity is missing'do
		allow(@controller).to receive(:skip_config_update).and_return(false)
  	allow_any_instance_of(Subscription).to receive(:retrieve_addon_price).with(:day_pass).and_return(18.0)
  	addon_hash = {subscription: OpenStruct.new({addons: [OpenStruct.new({'id': 'day_passes', 'quantity': 2, 'unit_price': 2000})], status: Billing::Constants::ACTIVE }), customer: OpenStruct.new({ auto_collection: Billing::Constants::ONLINE})}
  	allow(Billing::Service::AddonService).to receive(:addon_amount).and_return(OpenStruct.new(addon_hash))
  	put 'buy_now'
  	flash[:error].should eql "your day passes purchase failed. Please try again later"
  end

  it 'should buy daypasses for reachage quantity' do
  	recharge_quantity = 25
		allow(@controller).to receive(:skip_config_update).and_return(false)
  	allow_any_instance_of(Subscription).to receive(:retrieve_addon_price).with(:day_pass).and_return(18.0)
  	addon_hash = {subscription: OpenStruct.new({addons: [OpenStruct.new({'id': 'day_passes', 'quantity': 2, 'unit_price': 2000})], status: Billing::Constants::ACTIVE }), customer: OpenStruct.new({ auto_collection: Billing::Constants::ONLINE})}
  	allow(Billing::Service::AddonService).to receive(:invoices_charge_addon).and_return(OpenStruct.new(addon_hash))
		available_passes = Account.current.day_pass_config.available_passes
  	put 'buy_now', params: {quantity: recharge_quantity}
  	flash[:notice].should eql '25 Day Passes have been successfully added to your account.'
		Account.current.day_pass_config.reload
		expect(Account.current.day_pass_config.available_passes).to eq(available_passes + recharge_quantity)
  end

	it 'should set recharge_quantity' do
		recharge_quantity = 25
		allow(@controller).to receive(:skip_config_update).and_return(false)
		allow_any_instance_of(Subscription).to receive(:retrieve_addon_price).with(:day_pass).and_return(18.0)
		post 'update', params: {day_pass_config: { recharge_quantity: recharge_quantity }}
		day_pass_config = assigns[:day_pass_config]
		day_pass_config.recharge_quantity.should eql recharge_quantity
	end

	it 'Handle Number validation case' do
		recharge_quantity = 25
		allow(@controller).to receive(:skip_config_update).and_return(false)
		allow_any_instance_of(Subscription).to receive(:retrieve_addon_price).with(:day_pass).and_return(18.0)
		post 'update', params: {day_pass_config: { recharge_quantity: recharge_quantity }}
		day_pass_config = assigns[:day_pass_config]
		day_pass_config.recharge_quantity.should eql recharge_quantity.to_i.abs
	end

	it 'Handle Invalid Number validation case' do
		recharge_quantity = 25
		allow(@controller).to receive(:skip_config_update).and_return(false)
		allow_any_instance_of(Subscription).to receive(:retrieve_addon_price).with(:day_pass).and_return(18.0)
		post 'update', params: {day_pass_config: { recharge_quantity: recharge_quantity }}
		day_pass_config = assigns[:day_pass_config]
		day_pass_config.recharge_quantity.should eql recharge_quantity

		recharge_quantity = -27
		post 'update', params: {day_pass_config: { recharge_quantity: recharge_quantity }}
		day_pass_config = assigns[:day_pass_config]
		day_pass_config.recharge_quantity.should_not eql recharge_quantity.to_i.abs
	end

	it 'should not buy daypasses without card info' do
		purchase_quantity = 10
		allow(@controller).to receive(:skip_config_update).and_return(false)
		allow_any_instance_of(Subscription).to receive(:retrieve_addon_price).with(:day_pass).and_return(18.0)
		available_passes = Account.current.day_pass_config.available_passes
		put 'buy_now', params: {quantity: purchase_quantity}
		Account.current.day_pass_config.reload
		expect(Account.current.day_pass_config.available_passes).to eq(available_passes)
	end

	it 'should toggle auto recharge' do
		allow(@controller).to receive(:skip_config_update).and_return(false)
		allow_any_instance_of(Subscription).to receive(:retrieve_addon_price).with(:day_pass).and_return(18.0)
		day_pass_config = @account.day_pass_config
		prev_status = day_pass_config.auto_recharge
		post 'toggle_auto_recharge'
		day_pass_config = assigns[:day_pass_config]
		day_pass_config.auto_recharge.should eql !prev_status
	end

	it 'should buy daypasses when subscription is active' do
		addon_hash = {addons: [OpenStruct.new({'id': 'day_passes', 'quantity': 2, 'unit_price': 2000})]}
		allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
		allow_any_instance_of(Account).to receive(:has_credit_card?).and_return(true)
		allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
		allow_any_instance_of(Subscription).to receive(:retrieve_addon_price).with(:day_pass).and_return(18.0)
		allow(Billing::Service::AddonService).to receive(:invoices_charge_addon).and_return(addon_hash)
		purchase_quantity = 10
		available_passes = Account.current.day_pass_config.available_passes
		put 'buy_now', params: {quantity: purchase_quantity}
		flash[:notice].should eql "#{purchase_quantity} Day Passes have been successfully added to your account."
		Account.current.day_pass_config.reload
		expect(Account.current.day_pass_config.available_passes).to eq(available_passes + purchase_quantity)
  end

	describe 'day_pass_activities flag enabled' do
		context 'Skip #update #buy_now #toggle_auto_recharge' do
			it 'should be failed if account is not active' do
				recharge_quantity = 25
				allow_any_instance_of(Subscription).to receive(:active?).and_return(false)
				allow_any_instance_of(Account).to receive(:has_credit_card?).and_return(true)
				allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
				post 'update', format: :json, params: {day_pass_config: { recharge_quantity: recharge_quantity }}
				expect(response.body).to eq({success: false}.to_json)
				post 'toggle_auto_recharge', format: :json
				expect(response.body).to eq({success: false}.to_json)
				put 'buy_now', format: :json, params: {quantity: recharge_quantity}
				expect(response.body).to eq({success: false}.to_json)
			end

			it 'should be failed if account deos not have credit card' do
				recharge_quantity = 25
				allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
				allow_any_instance_of(Account).to receive(:has_credit_card?).and_return(false)
				allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
				post 'update', format: :json, params: {day_pass_config: { recharge_quantity: recharge_quantity }}
				expect(response.body).to eq({success: false}.to_json)
				post 'toggle_auto_recharge', format: :json
				expect(response.body).to eq({success: false}.to_json)
				put 'buy_now', format: :json, params: {quantity: recharge_quantity}
				expect(response.body).to eq({success: false}.to_json)
			end

			it 'should be failed if account has auto_collection off' do
				recharge_quantity = 25
				allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
				allow_any_instance_of(Account).to receive(:has_credit_card?).and_return(true)
				allow_any_instance_of(Subscription).to receive(:reseller_paid_account?).and_return(true)
				post 'update', format: :json, params: {day_pass_config: { recharge_quantity: recharge_quantity }}
				expect(response.body).to eq({success: false}.to_json)
				post 'toggle_auto_recharge', format: :json
				expect(response.body).to eq({success: false}.to_json)
				put 'buy_now', format: :json, params: {quantity: recharge_quantity}
				expect(response.body).to eq({success: false}.to_json)
			end

			it 'should be failed if account has auto_collection off' do
				recharge_quantity = 25
				allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
				allow_any_instance_of(Account).to receive(:has_credit_card?).and_return(true)
				allow_any_instance_of(Subscription).to receive(:auto_collection?).and_return(false)
				post 'update', format: :json, params: {day_pass_config: { recharge_quantity: recharge_quantity }}
				expect(response.body).to eq({success: false}.to_json)
				post 'toggle_auto_recharge', format: :json
				expect(response.body).to eq({success: false}.to_json)
				put 'buy_now', format: :json, params: {quantity: recharge_quantity}
				expect(response.body).to eq({success: false}.to_json)
			end

			it 'should be failed if account has non_renewing true' do
				recharge_quantity = 25
				allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
				allow_any_instance_of(Account).to receive(:has_credit_card?).and_return(true)
				allow_any_instance_of(Subscription).to receive(:non_renewing).and_return(true)
				post 'update', format: :json, params: {day_pass_config: { recharge_quantity: recharge_quantity }}
				expect(response.body).to eq({success: false}.to_json)
				post 'toggle_auto_recharge', format: :json
				expect(response.body).to eq({success: false}.to_json)
				put 'buy_now', format: :json, params: {quantity: recharge_quantity}
				expect(response.body).to eq({success: false}.to_json)
			end

		end

		context 'GET #index' do
			it 'returns day pass config details for JSON format' do
				allow_any_instance_of(ActionController::TestRequest).to receive(:path).and_return('/admin/day_passes')
				get :index, format: :html
				response.should redirect_to "/a/admin/day-passes"
			end

			it 'returns day pass config details for JSON format' do
				allow_any_instance_of(Subscription).to receive(:retrieve_addon_price).with(:day_pass).and_return(18.0)
				get :index, format: :json
				expect(JSON.parse(response.body)).to eq(JSON.parse({ day_pass_config: Account.current.day_pass_config.attributes, day_pass_amounts: DayPassConfig::VALID_QUANTITIES.map { |pass| [pass, (pass * 18.0).to_i] }, success: true }.to_json))
			end
		end

		context 'POST #update' do
			it 'should be successful response' do
				recharge_quantity = 25
				allow(@controller).to receive(:skip_config_update).and_return(false)
				post 'update', format: :json, params: {day_pass_config: { recharge_quantity: recharge_quantity }}
				expect(JSON.parse(response.body)).to match_json_expression(JSON.parse({day_pass_config: Account.current.day_pass_config.attributes, success: true}.to_json))
				expect(Account.current.day_pass_config.recharge_quantity).to eq(25)
			end

			it 'should be failure response' do
				recharge_quantity = 25
				allow(@controller).to receive(:skip_config_update).and_return(false)
				allow_any_instance_of(DayPassConfig).to receive(:update).and_return(false)
				post 'update', format: :json, params: {day_pass_config: { recharge_quantity: recharge_quantity }}
				expect(response.body).to eq({success: false}.to_json)
			end
		end

		context 'POST #toggle-auto-recharge' do
			it 'should be successful response' do
				prev_status = Account.current.day_pass_config.auto_recharge
				allow(@controller).to receive(:skip_config_update).and_return(false)
				post 'toggle_auto_recharge', format: :json
				Account.current.day_pass_config.reload
				expect(JSON.parse(response.body)).to match_json_expression(JSON.parse({day_pass_config: Account.current.day_pass_config.attributes, success: true}.to_json))
				expect(Account.current.day_pass_config.auto_recharge).to eq(!prev_status)
			end

			it 'should be failure response' do
				allow(@controller).to receive(:skip_config_update).and_return(false)
				allow_any_instance_of(DayPassConfig).to receive(:update).and_return(false)
				post 'toggle_auto_recharge', format: :json
				expect(response.body).to eq({success: false}.to_json)
			end
		end

		context 'PUT #buy_now' do
			it 'should be successful response' do
				recharge_quantity = 25
				allow(@controller).to receive(:skip_config_update).and_return(false)
				allow_any_instance_of(Subscription).to receive(:retrieve_addon_price).with(:day_pass).and_return(18.0)
				addon_hash = {subscription: OpenStruct.new({addons: [OpenStruct.new({'id': 'day_passes', 'quantity': 2, 'unit_price': 2000})], status: Billing::Constants::ACTIVE }), customer: OpenStruct.new({ auto_collection: Billing::Constants::ONLINE})}
				allow(Billing::Service::AddonService).to receive(:invoices_charge_addon).and_return(OpenStruct.new(addon_hash))
				available_passes = Account.current.day_pass_config.available_passes
				put 'buy_now', format: :json, params: {quantity: recharge_quantity}
				Account.current.day_pass_config.reload
				expect(JSON.parse(response.body)).to match_json_expression(JSON.parse({ day_pass_config: Account.current.day_pass_config.attributes, success: true }.to_json))
				expect(Account.current.day_pass_config.available_passes).to eq(available_passes + recharge_quantity)
			end

			it 'should be failure response' do
				allow(@controller).to receive(:skip_config_update).and_return(false)
				allow_any_instance_of(DayPassConfig).to receive(:buy_now).and_return(false)
				purchase_quantity = 10
				put 'buy_now', format: :json, params: {quantity: purchase_quantity}
				expect(response.body).to eq({success: false}.to_json)
			end
		end

		context 'GET #activities' do
			it 'returns day pass activities as JSON' do
				get :activities, format: :json
				expect(response).to have_http_status(:success)
			end
  	end

		context 'POST #export-activities' do
			it 'returns day pass activities as JSON' do
				post :export_activities, format: :json
				expect(response).to have_http_status(:success)
			end
  	end
  end
end
