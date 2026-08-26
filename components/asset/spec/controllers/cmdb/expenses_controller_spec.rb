# frozen_string_literal: true
require_relative '../../spec_helper'

describe Cmdb::ExpensesController do
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include Cmdb::RedisClearHelper
  include WorkspacesHelper

  setup :activate_authlogic

  before do
    remove_total_asset_key(@account)
    @account.reload
    login_admin
  end

  let(:config_item) { create_config_item(ci_type_id: @account.ci_types.laptop.id) }

  let(:expense) { create_cmdb_expense }

  let(:purchase_expense)	{ create_cmdb_expense expense_type: 1 }

  describe '#new' do

    it 'should go to the New Expense page' do
      get :new, format: 'html', params: { item_id: config_item.display_id }
      expect(response).to be_successful
      response.body.should =~ %r{"/cmdb/items/#{config_item.display_id}/expenses"}
      response.should render_template 'cmdb/expenses/_new'
    end

    it 'should redirect to support url if if the user dose not have manage cost privilege for the asset' do
      allow_any_instance_of(User).to receive(:privilege?).and_call_original
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_cost, config_item, options: {workspace_id: config_item.workspace_id}).and_return(false)
      get :new, format: 'html', params: { item_id: config_item.display_id }
      flash[:notice].should be_eql(I18n.t('flash.general.access_denied'))
      response.should redirect_to Rails.application.routes.url_helpers.support_login_url(host: request.host)
    end
  end

  describe '#create' do

    it 'should create a New Expense' do
      expense_type = Cmdb::Expense::EXPENSE_TYPE.sample[2]
      post :create, format: 'html', params: { item_id: config_item.display_id, cmdb_config_item_expense: { expense_type: "#{expense_type}", cost: "#{rand(1..5000)}",
                          expense_date: Time.zone.today.strftime('%m/%d/%y'), description: Faker::Lorem.paragraph(sentence_count: 3)} }
      expect(response).to be_successful
      response.should render_template 'cmdb/expenses/_update_expense'
      assigns[:expense].new_record?.should be_falsey
    end

    it 'should redirect to support url if if the user dose not have manage cost privilege for the asset' do
      allow_any_instance_of(User).to receive(:privilege?).and_call_original
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_cost, config_item, options: {workspace_id: config_item.workspace_id}).and_return(false)
      expense_type = Cmdb::Expense::EXPENSE_TYPE.sample[2]
      post :create, format: 'html', params: { item_id: config_item.display_id, cmdb_config_item_expense: { expense_type: "#{expense_type}", cost: "#{rand(1..5000)}",
                          expense_date: Time.zone.today.strftime('%m/%d/%y'), description: Faker::Lorem.paragraph(sentence_count: 3)} }
      flash[:notice].should be_eql(I18n.t('flash.general.access_denied'))
      response.should redirect_to Rails.application.routes.url_helpers.support_login_url(host: request.host)
    end

  end

  describe '#edit' do

    it 'should go to the Edit Expense page' do
      get :edit, format: 'html', params: { item_id: config_item.display_id, id: expense.id }
      expect(response).to be_successful
      response.should render_template 'cmdb/expenses/_edit'
      response.body.should =~ %r{"/cmdb/items/#{config_item.display_id}/expenses/#{expense.id}\\\"}
    end

    it 'should throw record not found for invalid id' do
      get :edit, format: 'html', params: { item_id: 10000000, id: expense.id }
      response.should be_not_found
      response.body.should include('You may have mistyped the address or the page may have moved')
    end

    it 'should throw record not found for invalid workspace' do
      secondary_workspace = create_workspace({ name: 'Test Workspace 1' })
      Workspace.primary_workspace.make_current
      new_config_item = create_config_item(ci_type_id: @account.ci_types.laptop.id, workspace_id: secondary_workspace.display_id)
      get :edit, format: 'html', params: { item_id: new_config_item.display_id, id: expense.id }
      response.should be_not_found
      response.body.should include('You may have mistyped the address or the page may have moved')
    end

    it 'should redirect to support url if if the user dose not have manage cost privilege for the asset' do
        allow_any_instance_of(User).to receive(:privilege?).and_call_original
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_cost, config_item, options: {workspace_id: config_item.workspace_id}).and_return(false)
        get :edit, format: 'html', params: { item_id: config_item.display_id, id: expense.id }
        flash[:notice].should be_eql(I18n.t('flash.general.access_denied'))
        response.should redirect_to Rails.application.routes.url_helpers.support_login_url(host: request.host)
      end
  end

  describe '#update' do

    it 'should update an Expense without expense_date' do
      updated_cost = "#{rand(0..5000)}"
      put :update, format: 'html', params: { item_id: config_item.display_id, id: expense.id, cmdb_config_item_expense: { cost: updated_cost, description: "#{Faker::Lorem.paragraph(sentence_count: 3)}", } }
      expect(response).to be_successful
      expense.reload.cost.to_i.should == updated_cost.to_i
      response.should render_template 'cmdb/expenses/_update_expense'
    end

    it 'should update an Expense of type purchase' do
      updated_cost = "#{rand(0..5000)}"
      put :update, format: 'html', params: { item_id: config_item.display_id, id: purchase_expense.id, cmdb_config_item_expense: { cost: updated_cost, expense_date: "#{Time.zone.today.strftime("%m/%d/%y")}", description: "#{Faker::Lorem.paragraph(sentence_count: 3)}", } }
      expect(response).to be_successful
      purchase_expense.reload.cost.to_i.should == updated_cost.to_i
      response.should render_template 'cmdb/expenses/_update_expense'
    end

    it 'should redirect to support url if if the user dose not have manage cost privilege for the asset' do
        allow_any_instance_of(User).to receive(:privilege?).and_call_original
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_cost, config_item, options: {workspace_id: config_item.workspace_id}).and_return(false)
        updated_cost = "#{rand(0..5000)}"
        put :update, format: 'html', params: { item_id: config_item.display_id, id: expense.id, cmdb_config_item_expense: { cost: updated_cost, expense_date: "#{Time.zone.today.strftime("%m/%d/%y")}", description: "#{Faker::Lorem.paragraph(sentence_count: 3)}", } }
        flash[:notice].should be_eql(I18n.t('flash.general.access_denied'))
        response.should redirect_to Rails.application.routes.url_helpers.support_login_url(host: request.host)
      end

  end

  describe '#delete' do

    it 'should not delete a Purchase Expense ' do
      purchase_expense = create_cmdb_expense(expense_type: 1)
      delete :destroy, format: 'html', params: { item_id: config_item.display_id, id: purchase_expense.id }
      expect(response).to be_successful
      config_item.reload.cmdb_expenses.should_not be_empty
      response.should render_template 'cmdb/expenses/_update_expense'
    end

    it 'should delete a Non-Purchase Expense ' do
      expense = create_cmdb_expense(expense_type: 2)
      delete :destroy, format: 'html', params: { item_id: config_item.display_id, id: expense.id }
      expect(response).to be_successful
      config_item.reload.cmdb_expenses.should be_empty
      response.should render_template 'cmdb/expenses/_update_expense'
    end

    it 'should redirect to support url if if the user dose not have manage cost privilege for the asset' do
      allow_any_instance_of(User).to receive(:privilege?).and_call_original
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_cost, config_item, options: {workspace_id: config_item.workspace_id}).and_return(false)
      expense = create_cmdb_expense(expense_type: 2)
      delete :destroy, format: 'html', params: { item_id: config_item.display_id, id: expense.id }
      flash[:notice].should be_eql(I18n.t('flash.general.access_denied'))
      response.should redirect_to Rails.application.routes.url_helpers.support_login_url(host: request.host)
    end
  end

end
