# frozen_string_literal: true

RSpec.shared_examples 'data usage account settings group entries' do |home_helper_module|
  it 'includes data_usage in account-settings for admin and global workspace groups' do
    expect(home_helper_module::ADMIN_GROUP[:"account-settings"]).to include('data_usage')
    expect(home_helper_module::GLOBAL_WS_ADMIN_GROUP[:"account-settings"]).to include('data_usage')
  end
end

RSpec.shared_examples 'data usage admin_items behavior' do
  before do
    allow(helper).to receive(:privilege?).and_return(true)
    allow(helper).to receive(:feature?).and_return(true)
    allow(helper).to receive(:multi_account_msp_enabled?).and_return(false)
    allow(helper).to receive(:msp_enabled?).and_return(false)
    allow(helper).to receive(:admin_tasks_privilege?).and_return(true)
    allow(current_account).to receive(:app_data_usage?).and_return(true)
  end

  def data_usage_item
    helper.instance_variable_set(:@admin_items, nil)
    helper.send(:admin_items)[:data_usage]
  end

  it 'includes data_usage with correct url, route type, and visibility' do
    item = data_usage_item
    expect(item).to be_present
    expect(item[:url]).to eq('/a/admin/data-usage')
    expect(item[:ember_route]).to be(true)
    expect(item[:visible]).to be(Admin::CommonHomeHelper::VISIBILITY[:global_only])
  end

  it 'sets privilege to true when admin_tasks and feature flag are enabled' do
    expect(data_usage_item[:privilege]).to be(true)
  end

  it 'sets privilege to false when app_data_usage is disabled' do
    allow(current_account).to receive(:app_data_usage?).and_return(false)
    expect(data_usage_item[:privilege]).to be(false)
  end

  it 'sets privilege to false when admin_tasks privilege is missing' do
    allow(helper).to receive(:admin_tasks_privilege?).and_return(false)
    expect(data_usage_item[:privilege]).to be(false)
  end
end
