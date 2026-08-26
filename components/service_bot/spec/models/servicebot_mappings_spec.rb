# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb')

RSpec.describe ServicebotMappings do
  include ServicebotMappingsHelper

  before_all do
    @group = create_group(Account.current, name: 'Test Group')
  end

  describe 'associations' do
    it { should belong_to(:account) }
    it { should belong_to(:group) }
  end

  describe 'validations' do
    it { is_expected.to validate_presence_of(:mappable_id) }
    it { is_expected.to validate_presence_of(:external_group_id) }
    it { is_expected.to validate_presence_of(:channel) }
  end

  describe 'scopes' do
    it 'should order records by id' do
      FactoryBot.create(:servicebot_mappings, account: @account, mappable_id: @group.id, external_group_id: Faker::Number.number(digits: 4).to_i, channel: 'msteams')
      FactoryBot.create(:servicebot_mappings, account: @account, mappable_id: @group.id, external_group_id: Faker::Number.number(digits: 4).to_i, channel: 'msteams')
      expect(ServicebotMappings.order_by_id.first.id).to eq(ServicebotMappings.last.id)
    end
  end

  describe 'methods' do
    before(:each) do
      @servicebot_mapping = FactoryBot.build(:servicebot_mappings, account: @account, mappable_id: @group.id, external_group_id: Faker::Number.number(digits: 4).to_i, channel: 'msteams')
      @servicebot_mapping.additional_settings = { channel_name: 'test_channel_name', team_name: 'test_team_name', priorities: [1, 2] }
      @servicebot_mapping.save
    end

    it 'should return a hash of additional_settings' do
      expect(@servicebot_mapping.reload.additional_settings).to be_a(Hash)
      expect(@servicebot_mapping.reload.additional_settings).to eq({ 'channel_name' => 'test_channel_name', 'priorities' => [1, 2 ], 'team_name' => 'test_team_name'})
    end
  end

  describe 'db_index' do
    it { is_expected.to have_db_index([:account_id, :mappable_id, :external_group_id, :channel]).unique(true) }
  end

  context 'crud operations' do
    it 'create a record for valid attributes' do
      servicebot_mapping = FactoryBot.build(:servicebot_mappings, account: @account, mappable_id: @group.id, external_group_id: Faker::Number.number(digits: 4).to_i, channel: 'msteams')
      expect(servicebot_mapping.save).to be_truthy
    end
  end
end
