# frozen_string_literal: true
require_relative '../../spec_helper'

describe Software::UsersUsageDataBitsDiscarder do
  include Cmdb::CmdbTestHelper
  include Cmdb::RedisClearHelper

  before do
    remove_total_asset_key(@account)
    @account.reload
  end

  before_all do
    @test_app = create_cmdb_application(name: "test_app_user-#{Time.zone.now.to_s}", status: Cmdb::Application::STATUS_CODES.key(:managed), managed_by_id: User.first.id, last_users_discovery_date: (Time.zone.now - 2.days).utc.iso8601.to_date)
    @test_app1 = create_cmdb_application(name: "test_app_user2-#{Time.zone.now.to_s}", status: Cmdb::Application::STATUS_CODES.key(:managed), managed_by_id: User.first.id)
    @test_usage_data = 1152921504606846975
  end

  after(:each) do
    app_users_user_id = Cmdb::ApplicationUser.where(application_id: [@test_app.id, @test_app1.id]).pluck(:user_id)
    Cmdb::ApplicationUser.where(application_id: [@test_app.id, @test_app1.id]).delete_all
    User.where(id: app_users_user_id).delete_all
  end

  it 'should update application users usage data based on user last_discovery_date and app last_users_discovery_date when user last_discovery_date is null' do
    test_users = []
    (0..19).each do |x|
      test_users << add_new_user(@account)
      test_app_user = @test_app.application_users.new(user_id: test_users[x].id)
      test_app_user.usage_data = @test_usage_data
      test_app_user.last_discovery_date = (Time.zone.now - 1.day).utc.iso8601.to_date if x <= 9
      test_app_user.save
    end
    Software::UsersUsageDataBitsDiscarder.new(@test_app, nil, false, 5).call
    expected_usage_data1 = discard_usage_data_bits(@test_usage_data, (Time.zone.now - 1.day).utc.iso8601.to_date)
    expected_usage_data2 = discard_usage_data_bits(@test_usage_data, (Time.zone.now - 2.days).utc.iso8601.to_date)
    expect(@test_app.reload.application_users.map(&:last_discovery_date)).to all(eq(Time.zone.now.utc.iso8601.to_date))
    expect(@test_app.application_users[0...10].map(&:usage_data)).to all(eq(expected_usage_data1))
    expect(@test_app.application_users[10..19].map(&:usage_data)).to all(eq(expected_usage_data2))
  end

  it 'should update application users usage data based on user last_discovery_date and app last_users_discovery_date when user last_discovery_date is null and sync to central' do
    test_users = []
    (0..4).each do |x|
      test_users << add_new_user(@account)
      test_app_user = @test_app.application_users.new(user_id: test_users[x].id)
      test_app_user.usage_data = @test_usage_data
      test_app_user.last_discovery_date = (Time.zone.now - 1.day).utc.iso8601.to_date if x <= 2
      test_app_user.save
    end
    # expect_any_instance_of(Cmdb::ApplicationUser).to receive(:push_to_central_v2).at_least(:once)
    Software::UsersUsageDataBitsDiscarder.new(@test_app, nil, true).call
    expected_usage_data1 = discard_usage_data_bits(@test_usage_data, (Time.zone.now - 1.day).utc.iso8601.to_date)
    expected_usage_data2 = discard_usage_data_bits(@test_usage_data, (Time.zone.now - 2.days).utc.iso8601.to_date)
    expect(@test_app.reload.application_users.map(&:last_discovery_date)).to all(eq(Time.zone.now.utc.iso8601.to_date))
    expect(@test_app.application_users[0...3].map(&:usage_data)).to all(eq(expected_usage_data1))
    expect(@test_app.application_users[3..4].map(&:usage_data)).to all(eq(expected_usage_data2))
  end

  it 'should set last_discovery_date for users if it is nil' do
    test_users = []
    (0..4).each do |x|
      test_users << add_new_user(@account)
      test_app_user = @test_app1.application_users.new(user_id: test_users[x].id)
      test_app_user.usage_data = @test_usage_data
      test_app_user.save
    end
    Software::UsersUsageDataBitsDiscarder.new(@test_app1).call
    expect(@test_app1.reload.application_users.map(&:last_discovery_date)).to all(eq(Time.zone.now.utc.iso8601.to_date))
  end
end
