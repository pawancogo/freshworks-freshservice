# frozen_string_literal: true
require 'spec_helper'
RSpec.describe SeedFixtures::HrDataManagementConfig do
  describe '#seed_data' do
    before(:each) do
      UserFieldGroup.where(account_id: @account.id).delete_all
      @account.clear_user_field_groups_from_cache
    end

    it 'should seed fixtures without doc gen privilege' do
      SeedFixtures::HrDataManagementConfig.new(@account).seed_data
      expect(@account.user_field_groups.count).to eq(2)
    end

    it 'should update user_field_groups if already exists' do
      SeedFixtures::HrDataManagementConfig.new(@account).seed_data
      SeedFixtures::HrDataManagementConfig.new(@account).seed_data
      expect(@account.user_field_groups.count).to eq(2)
    end

    it 'should seed fixtures with doc gen privilege' do
      SeedFixtures::HrDataManagementConfig.new(@account).seed_data(true)
      expect(@account.user_field_groups.count).to eq(2)
    end
  end
end
