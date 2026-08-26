# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Cmdb::ApplicationInstallationDestroyHelper do
  include Cmdb::ProductHelper
  include Cmdb::ApplicationInstallationDestroyHelper
  include Cmdb::CmdbTestHelper

  before_all do
    @applications = []
    @config_item = create_config_item( {ci_type_id: @account.ci_types.hardware.id })
    20.times { @applications << create_cmdb_application({ application_type: 2}) }
  end

  before(:each) do
    @applications.each do |app|
      Cmdb::ApplicationInstallation.create(config_item_id: @config_item.id, application_id: app.id)
    end
  end

  it 'should delete app installations in bulk' do
    conditions = ActiveRecord::Base.send(:sanitize_sql_array, ['application_id in (?) AND config_item_id = ?', @applications.map(&:id), @config_item.id])
    expect(Cmdb::ApplicationInstallation.where(conditions).count).to eq(@applications.size)
    bulk_delete_installations(conditions)
    Cmdb::ApplicationInstallation.where(conditions).should be_empty
  end

  it 'should log error in case of exception in central push' do
    conditions = ActiveRecord::Base.send(:sanitize_sql_array, ['application_id in (?) AND config_item_id = ?', @applications.map(&:id), @config_item.id])
    expect(Cmdb::ApplicationInstallation.where(conditions).count).to eq(@applications.size)
    expect(Rails.logger).to receive(:error).with(/Error in pushing application_installations destroy record to central/).at_least(:once)
    allow_any_instance_of(FreshpipeServices::PushToCentral).to receive(:perform).and_raise(StandardError)
    bulk_delete_installations(conditions)
  end

  it 'should delete app installations in bulk and update the count of installations' do
    conditions = ActiveRecord::Base.send(:sanitize_sql_array, ['application_id in (?) AND config_item_id = ?', @applications.map(&:id), @config_item.id])
    bulk_delete_installations(conditions)
    @applications.each do |app|
      app.reload
      expect(app.installations_count).to be_eql(app.application_installations.count)
    end
  end
end
