# frozen_string_literal: true
require_relative '../../../spec_helper'

describe Cmdb::Finance::DepreciationsController do
  include Cmdb::CmdbTestHelper

  setup :activate_authlogic

  let(:finance_depreciation) { create_finance_depreciation }

  let(:finance_name) { Faker::Lorem.characters(number: 30) }

  before do
    @account.reload
    login_admin
  end

  describe '#create' do

    it 'should create a Finance Depreciation' do
       post :create, format: 'html', params: { cmdb_finance_depreciation: {name: finance_name, depreciation_type: Cmdb::CmdbHelper::DEPRECIATION_TYPE.sample[2],
         years: rand(1..5) * 12, description: Faker::Lorem.sentence(word_count: 2)} }
       expect(response).to be_successful
       response.should render_template 'cmdb/finance/depreciations/_create'
       @account.cmdb_depreciations.find_by(name: finance_name).should be_an_instance_of Cmdb::Finance::Depreciation
     end

    it 'should trigger Depreciation central push on create' do
      expect_any_instance_of(Cmdb::Finance::Depreciation).to receive(:push_to_central_v2).once
      post :create, format: 'html', params: { cmdb_finance_depreciation: {name: finance_name, depreciation_type: Cmdb::CmdbHelper::DEPRECIATION_TYPE.sample[2],
      years: rand(1..5) * 12, description: Faker::Lorem.sentence(word_count: 2)} }
      expect(response).to be_successful
    end

  end

  describe '#edit' do

    it 'should go to the Edit page' do
       get :edit, format: 'html', params: { id: finance_depreciation.id }
       expect(response).to be_successful
       response.should render_template 'cmdb/finance/depreciations/_edit_depreciation'
       response.body.should =~ /#{finance_depreciation.name}/
     end

  end

  describe '#update' do

    it 'should Update a Finance Depreciation' do
       put :update, format: 'html', params: { cmdb_finance_depreciation: {name: finance_name, years: rand(1..5) * 12,
         description: 'Edited description'} , id: finance_depreciation.id }
       expect(response).to be_successful
       response.should render_template 'cmdb/finance/depreciations/_update'
       finance_depreciation.reload.name.should be_eql(finance_name)
     end

    it 'should trigger Depreciation central push on update' do
      finance_depreciation
      expect_any_instance_of(Cmdb::Finance::Depreciation).to receive(:push_to_central_v2).once
      put :update, format: 'html', params: { cmdb_finance_depreciation: {name: finance_name, years: rand(1..5) * 12,
        description: 'Edited description'} , id: finance_depreciation.id }
      expect(response).to be_successful
    end

  end

  describe '#delete' do

    it 'should delete a depreciation' do
      delete :destroy, params: { id: finance_depreciation.id }
      expect(response).to be_successful
      response.should render_template 'cmdb/finance/depreciations/_destroy'
      @account.cmdb_depreciations.find_by(id: finance_depreciation.id).should be_nil
    end

    it 'should trigger Depreciation central push on delete' do
      finance_depreciation
      expect_any_instance_of(Cmdb::Finance::Depreciation).to receive(:push_to_central_v2).once
      delete :destroy, params: { id: finance_depreciation.id }
      expect(response).to be_successful
    end

  end

end
