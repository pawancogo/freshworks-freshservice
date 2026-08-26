# frozen_string_literal: true
require_relative '../../spec_helper'
require Rails.root.join('components/ticket/spec/helpers/ticket/requested_items_test_helper.rb')

RSpec.describe Asset::DestroyCmdbConfigItems do
  include Cmdb::CmdbTestHelper
  include Ticket::TicketsTestHelper
  include Ticket::RequestedItemsTestHelper

  before_all do
    @account.config_items.destroy_all
  end

  before(:each) do
    10.times do
      asset = create_config_item
      app = create_cmdb_application
      create_cmdb_application_installation({application_id: app.id, config_item_id: asset.id})
      relationship = @account.relationship_types.first
      create_cmdb_ci_relationship(relationship.id, asset.id)
      @service_request = get_ticket(create_service_request)
      create_cmdb_request(item: asset, requestable: @service_request)
    end
    @account.config_items.each do |asset|
       asset.trashed = 1
       asset.deleted = 1
       asset.save!
     end
  end

  it 'should remove asset when asset id is given and mark application for resync' do
    config_item = @account.config_items.order(:id).first
    asset_id = config_item.id
    asset_count = @account.config_items.count
    app_id = config_item.application_installations.pick(:application_id)
    Asset::DestroyCmdbConfigItems.new.perform({asset_ids: asset_id })
    expect(@account.config_items.count).to be_eql(asset_count - 1)
    expect(@account.config_items.find_by(id: asset_id)).to be_eql(nil)
    expect(BaseRedis.sismember?(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS, @account.id)).to be_eql(true)
    app = Cmdb::Application.where(id: app_id).first
    expect(app).to be_present, "expected application #{app_id} to exist and be marked for resync"
    expect(app.is_synced_to_central).to be_eql(false)
  end

  it 'should remove trashed asset when asset id is not provided and mark application for resync' do
    app_ids = account.config_items.where(trashed: true).map { |config_item| config_item.application_installations.pluck(:application_id) }.flatten.uniq
    Asset::DestroyCmdbConfigItems.new.perform({})
    expect(@account.config_items.where(trashed: 1).count == 0).to(be_truthy)
    expect(BaseRedis.sismember?(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS, @account.id)).to be_eql(true)
    expect(Cmdb::Application.where(id: app_ids, is_synced_to_central: false).count).to eq(app_ids.count)
  end
end
