# frozen_string_literal: true
require_relative '../../spec_helper'

describe Software::InstallationsUsageDataBitsDiscarder do
  include Cmdb::RedisClearHelper
  include Cmdb::ProductHelper
  include Cmdb::CmdbTestHelper

  before do
    remove_total_asset_key(@account)
    @account.reload
  end

  before_all do
    @test_app = create_cmdb_application(name: "test_app_install-#{Time.zone.now.to_s}", status: Cmdb::Application::STATUS_CODES.key(:managed), managed_by_id: User.first.id, last_installations_discovery_date: (Time.zone.now - 2.days).utc.iso8601.to_date)
    @test_app1 = create_cmdb_application(name: "test_app_install1-#{Time.zone.now.to_s}", status: Cmdb::Application::STATUS_CODES.key(:managed), managed_by_id: User.first.id)
    @test_usage_data = 1152921504606846975
  end

  after(:each) do
    app_installs_asset_id = Cmdb::ApplicationInstallation.where(application_id: [@test_app.id, @test_app1.id]).pluck(:config_item_id)
    Cmdb::ApplicationInstallation.where(application_id: [@test_app.id, @test_app1.id]).delete_all
    Cmdb::ConfigItem.where(id: app_installs_asset_id).delete_all
  end

  it 'should update application installations usage data based on installation last_discovery_date and app last_installations_discovery_date when installation last_discovery_date is null' do
    test_assets = []
    (0..19).each do |x|
      test_assets << create_config_item
      test_app_install = @test_app.application_installations.new(config_item_id: test_assets[x].id)
      test_app_install.usage_data = @test_usage_data
      test_app_install.last_discovery_date = (Time.zone.now - 1.day).utc.iso8601.to_date if x <= 9
      test_app_install.save
    end
    Software::InstallationsUsageDataBitsDiscarder.new(@test_app, false, 5).call
    expected_usage_data1 = discard_usage_data_bits(@test_usage_data, (Time.zone.now - 1.day).utc.iso8601.to_date)
    expected_usage_data2 = discard_usage_data_bits(@test_usage_data, (Time.zone.now - 2.days).utc.iso8601.to_date)
    expect(@test_app.reload.application_installations.map(&:last_discovery_date)).to all(eq(Time.zone.now.utc.iso8601.to_date))
    expect(@test_app.application_installations[0...10].map(&:usage_data)).to all(eq(expected_usage_data1))
    expect(@test_app.application_installations[10..19].map(&:usage_data)).to all(eq(expected_usage_data2))
  end

  it 'should update application installations usage data based on installation last_discovery_date and app last_installations_discovery_date when installation last_discovery_date is null and sync to central' do
    test_assets = []
    (0..4).each do |x|
      test_assets << create_config_item
      test_app_install = @test_app.application_installations.new(config_item_id: test_assets[x].id)
      test_app_install.usage_data = @test_usage_data
      test_app_install.last_discovery_date = (Time.zone.now - 1.day).utc.iso8601.to_date if x <= 2
      test_app_install.save
    end
    # expect_any_instance_of(Cmdb::ApplicationInstallation).to receive(:push_to_central_v2).at_least(:once)
    Software::InstallationsUsageDataBitsDiscarder.new(@test_app, true).call
    expected_usage_data1 = discard_usage_data_bits(@test_usage_data, (Time.zone.now - 1.day).utc.iso8601.to_date)
    expected_usage_data2 = discard_usage_data_bits(@test_usage_data, (Time.zone.now - 2.days).utc.iso8601.to_date)
    expect(@test_app.reload.application_installations.map(&:last_discovery_date)).to all(eq(Time.zone.now.utc.iso8601.to_date))
    expect(@test_app.application_installations[0...3].map(&:usage_data)).to all(eq(expected_usage_data1))
    expect(@test_app.application_installations[3..4].map(&:usage_data)).to all(eq(expected_usage_data2))
  end

  it 'should set last_discovery_date for installations if it is nil' do
    test_assets = []
    (0..4).each do |x|
      test_assets << create_config_item
      test_app_install = @test_app1.application_installations.new(config_item_id: test_assets[x].id)
      test_app_install.usage_data = @test_usage_data
      test_app_install.save
    end
    Software::InstallationsUsageDataBitsDiscarder.new(@test_app1).call
    expect(@test_app1.reload.application_installations.map(&:last_discovery_date)).to all(eq(Time.zone.now.utc.iso8601.to_date))
  end
end
