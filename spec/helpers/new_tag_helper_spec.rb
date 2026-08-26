# frozen_string_literal: false
require 'spec_helper'

RSpec.describe NewTagHelper, type: :helper do

  setup :activate_authlogic

  describe 'Test add_new_tag_class method' do
    let(:mock_flags_data) do
      {
        'new_admin_ui' => {
          'new_signup_date' => Time.zone.today.next_month.strftime('%d-%m-%Y'),
          'new_features' => [
            { 'name' => 'profile', 'category' => %w[home_page header] },
            { 'name' => 'user', 'category' => %w[home_page] }
          ]
        },
        'new_user_profile_ui' => {
          'new_signup_date' => Time.zone.today.prev_month.strftime('%d-%m-%Y'),
          'new_features' => [
            { 'name' => 'settings', 'category' => %w[footer] }
          ]
        },
        'new_sandbox' => {
          'release_tag' => 'Nov_2024'
        },
        'employee_onboarding' => {
          'new_signup_date' => Time.zone.today.next_month.strftime('%d-%m-%Y'),
          'new_features' => [
            { 'name' => 'settings' }
          ]
        }
      }
    end

    before(:each) do
      @account.reload
      @account.make_current
      login_admin
      allow_any_instance_of(NewTagHelper).to receive(:load_flags_data).and_return(mock_flags_data)
    end

    it 'should return the new features if the new_signup_date and category condition is satisfies' do
      @account.created_at = Time.zone.now
      @account.save
      result = helper.send(:get_new_features, 'home_page')
      expect(result).to contain_exactly('profile', 'user')
    end

    it 'should not return features if new_signup_date condition is not satisfied' do
      @account.created_at = Time.zone.now
      @account.save
      result = helper.send(:get_new_features, 'footer')
      expect(result).to be_empty
    end

    it 'should not return features for list that do not match category' do
      @account.created_at = Time.zone.now
      @account.save
      result = helper.send(:get_new_features, 'nav_items')
      expect(result).to be_empty
    end

    it 'should return empty array if the account is created after new_signup_date for a feature' do
      @account.created_at = Time.zone.today.next_month(2)
      @account.save
      result = helper.send(:get_new_features, 'home_page')
      expect(result).to be_empty
    end

    it 'returns empty array if there are no new features for a given category' do
      @account.created_at = Time.zone.today.next_month(2)
      @account.save
      result = helper.send(:get_new_features, 'header')
      expect(result).to be_empty
    end
  end

  describe 'Test add_new_tag_class method' do
    let(:item_list) { %w[user_profile advanced_setting] }

    it 'returns new-tag class when the item is in the item_list' do
      result = helper.send(:add_new_tag_class, 'user_profile', item_list)
      expect(result).to eq('new-tag')
    end

    it 'returns nil when the item is not in the item_list' do
      result = helper.send(:add_new_tag_class, 'language_settings', item_list)
      expect(result).to be_nil
    end

    # TODO [CLEANUP_CLASSIC_UI]: Remove this spec after DEW is globally enforced and Classic UI is deprecated.
    it 'returns new-tag class when item is rebranding and modern switcher is enabled' do
      @account.reload
      @account.make_current
      login_admin
      allow(helper).to receive(:current_account).and_return(@account)
      allow(@account).to receive(:emb_modern_ui_switcher?).and_return(true)
      allow(helper).to receive(:classic_ui_enabled?).and_return(true)
      result = helper.send(:add_new_tag_class, 'rebranding', item_list)
      expect(result).to eq('new-tag')
    end

    it 'returns nil when item is rebranding but emb_modern_ui_switcher? is false' do
      @account.reload
      @account.make_current
      login_admin
      allow(helper).to receive(:current_account).and_return(@account)
      allow(@account).to receive(:emb_modern_ui_switcher?).and_return(false)
      result = helper.send(:add_new_tag_class, 'rebranding', item_list)
      expect(result).to be_nil
    end

    it 'returns nil when item is rebranding but classic_ui_enabled? is false' do
      @account.reload
      @account.make_current
      login_admin
      allow(helper).to receive(:current_account).and_return(@account)
      allow(@account).to receive(:emb_modern_ui_switcher?).and_return(true)
      allow(helper).to receive(:classic_ui_enabled?).and_return(false)
      result = helper.send(:add_new_tag_class, 'rebranding', item_list)
      expect(result).to be_nil
    end
  end

  describe 'Test load_combined_erm_config method' do
    before(:each) do
      @account.reload
      @account.make_current
      login_admin
    end

    it 'Handles missing main erm.yml file' do
      main_config_path = Rails.root.join('config/erm.yml')
      erm_dir = Rails.root.join('config/erm')

      allow(File).to receive(:exist?).with(main_config_path).and_return(false)
      allow(Dir).to receive(:exist?).with(erm_dir).and_return(false)

      result = helper.send(:load_combined_erm_config)
      expect(result).to eq({ 'features' => {} })
    end

    it 'Handles missing config/erm directory' do
      main_config_path = Rails.root.join('config/erm.yml')
      erm_dir = Rails.root.join('config/erm')

      allow(File).to receive(:exist?).with(main_config_path).and_return(true)
      allow(YAML).to receive(:load_file).with(main_config_path).and_return({ 'features' => {} })
      allow(Dir).to receive(:exist?).with(erm_dir).and_return(false)

      result = helper.send(:load_combined_erm_config)
      expect(result).to eq({ 'features' => {} })
    end

    it 'Handles additional config without features key' do
      main_config_path = Rails.root.join('config/erm.yml')
      erm_dir = Rails.root.join('config/erm')

      allow(File).to receive(:exist?).with(main_config_path).and_return(true)
      allow(YAML).to receive(:load_file).with(main_config_path).and_return({ 'features' => {} })
      allow(Dir).to receive(:exist?).with(erm_dir).and_return(true)
      allow(Dir).to receive(:glob).with(File.join(erm_dir, '*.yml')).and_return(['/path/to/test.yml'])
      allow(YAML).to receive(:load_file).with('/path/to/test.yml').and_return({ 'default_feature_owner' => 'test' })

      result = helper.send(:load_combined_erm_config)
      expect(result['features']).to eq({})
    end
  end
end
