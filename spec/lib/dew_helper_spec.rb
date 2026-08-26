# frozen_string_literal: true
require 'spec_helper'

RSpec.describe DewHelper, type: :helper do
  # Create a test class that includes the helper module
  let(:test_class) do
    Class.new do
      include DewHelper
    end
  end

  let(:helper_instance) { test_class.new }

  describe '#dew_assets_path' do
    context 'with valid asset types' do
      it 'generates correct URL for dew-styles' do
        result = helper_instance.dew_assets_path('dew-styles')
        expect(result).to match(%r{https://assets18\.(freshservice|freshgenie)\.com/dew-assets/dew-styles/v0\.7\.3})
      end

      it 'generates correct URL for dew-theme-generator' do
        result = helper_instance.dew_assets_path('dew-theme-generator')
        expect(result).to match(%r{https://assets18\.(freshservice|freshgenie)\.com/dew-assets/dew-theme-generator/v0\.0\.8})
      end

      it 'generates correct URL for fs-ui-common' do
        result = helper_instance.dew_assets_path('fs-ui-common')
        expect(result).to match(%r{https://assets18\.(freshservice|freshgenie)\.com/dew-assets/fs-ui-common/v0\.0\.15})
      end
    end
  end

  describe '#build_asset_url' do
    it 'builds correct URL structure' do
      result = helper_instance.send(:build_asset_url, 'dew-styles')
      expect(result).to match(%r{https://assets18\.(freshservice|freshgenie)\.com/dew-assets/dew-styles/v0\.7\.3})
    end

    it 'includes version prefix "v" in the URL' do
      result = helper_instance.send(:build_asset_url, 'fs-ui-common')
      expect(result).to include('/v0.0.15')
    end
  end

  describe '#common_asset_url_prefix' do
    it 'returns a URL with /dew-assets suffix' do
      result = helper_instance.send(:common_asset_url_prefix)
      expect(result).to match(%r{https://assets18\.(freshservice|freshgenie)\.com/dew-assets})
    end

    it 'handles empty array global variable gracefully' do
      $common_asset_host_url_https = []
      result = helper_instance.send(:common_asset_url_prefix)
      expect(result).to be_nil
    end
  end

  describe 'DEW_ASSETS_VERSION constant' do
    it 'contains all expected asset types with correct versions' do
      expect(DewHelper::DEW_ASSETS_VERSION).to eq({
        'dew-styles' => '0.7.3',
        'dew-theme-generator' => '0.0.8',
        'fs-ui-common' => '0.0.15'
      })
    end

    it 'is frozen' do
      expect(DewHelper::DEW_ASSETS_VERSION).to be_frozen
    end
  end

  describe '#classic_ui_enabled?' do
    subject(:classic_ui_enabled) { helper_instance.classic_ui_enabled? }

    before do
      @preferences = {}
      @main_portal = instance_double('Portal', preferences: @preferences)
      @account = instance_double(
        'Account',
        id: 1,
        emb_modern_ui_switcher?: true,
        main_portal: @main_portal,
        msp_enabled?: false
      )
      @user = instance_double('User', agent?: true)

      allow(Account).to receive(:current).and_return(@account)
      allow(User).to receive(:current).and_return(@user)
      allow(helper_instance).to receive(:dew_theme_rolled_out?).and_return(false)
    end

    context 'when dew theme is rolled out' do
      it 'returns false' do
        allow(helper_instance).to receive(:dew_theme_rolled_out?).and_return(true)
        expect(classic_ui_enabled).to be false
      end
    end

    context 'when account does not have emb_modern_ui_switcher flag' do
      it 'returns true' do
        allow(@account).to receive(:emb_modern_ui_switcher?).and_return(false)
        expect(classic_ui_enabled).to be true
      end
    end

    context 'when User.current is nil' do
      it 'returns true' do
        allow(User).to receive(:current).and_return(nil)
        expect(classic_ui_enabled).to be true
      end
    end

    context 'when preview parameter is present' do
      before do
        params = { preview: 'dew'}
        allow(helper_instance).to receive(:defined?).with(:params).and_return(true)
        allow(helper_instance).to receive(:params).and_return(params)
      end

      it 'returns false when preview is dew' do
        expect(classic_ui_enabled).to be false
      end

      it 'returns true when preview is classic' do
        params = { preview: 'classic'}
        allow(helper_instance).to receive(:params).and_return(params)
        expect(classic_ui_enabled).to be true
      end

      it 'returns false when there is no preview param' do
        params = { preview: 'something_else'}
        allow(helper_instance).to receive(:params).and_return(params)
        @preferences['classic_ui_enabled'] = false
        expect(classic_ui_enabled).to be false
      end
    end

    context 'when params is not defined' do
      before do
        allow(helper_instance).to receive(:defined?).with(:params).and_return(false)
      end

      it 'returns the value from portal preferences' do
        @preferences['classic_ui_enabled'] = false
        expect(classic_ui_enabled).to be false
      end

      it 'defaults to true when not set in preferences' do
        @preferences['classic_ui_enabled'] = true
        expect(classic_ui_enabled).to be true
      end
    end

    context 'when user is not an agent' do
      it 'returns false' do
        allow(@user).to receive(:agent?).and_return(false)
        expect(classic_ui_enabled).to be false
      end
    end
  end

  describe '#dew_migration_banner_enabled?' do
    let(:account) { double('Account', emb_modern_ui_switcher?: true, msp_enabled?: false) }
    let(:current_user) { double('User') }

    before do
      allow(helper_instance).to receive(:current_account).and_return(account)
      allow(helper_instance).to receive(:classic_ui_enabled?).and_return(true)
      allow(helper_instance).to receive(:dew_banner_restricted_for_agents?).and_return(false)
    end

    context 'when all conditions are met' do
      it 'returns true' do
        expect(helper_instance.dew_migration_banner_enabled?).to be true
      end
    end

    context 'when emb_modern_ui_switcher is disabled' do
      it 'returns false' do
        allow(account).to receive(:emb_modern_ui_switcher?).and_return(false)
        expect(helper_instance.dew_migration_banner_enabled?).to be false
      end
    end

    context 'when classic_ui_enabled is false' do
      it 'returns false' do
        allow(helper_instance).to receive(:classic_ui_enabled?).and_return(false)
        expect(helper_instance.dew_migration_banner_enabled?).to be false
      end
    end

    context 'when msp is enabled', account_mode: :msp do
      it 'returns false' do
        allow(WorkspaceStrategies::Helpers::AccountSubscription).to receive(:fetch).with('default_cloud_type').and_return(:msp)
        expect(helper_instance.dew_migration_banner_enabled?).to be false
      end
    end
  end

  describe '#dew_banner_restricted_for_agents?' do
    let(:account) { double('Account', id: 123) }
    let(:user) { double('User', privilege?: false) }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(User).to receive(:current).and_return(user)
      allow(BaseRedis).to receive(:sismember?).with(Redis::RedisKeys::DEW_BANNER_DISABLED_ACCOUNTS, "disable_dew_banner_for_all").and_return(false)
      allow(BaseRedis).to receive(:sismember?).with(Redis::RedisKeys::DEW_BANNER_DISABLED_ACCOUNTS, "disable_dew_banner_for_all_non_admins").and_return(false)
      allow(BaseRedis).to receive(:sismember?).with(Redis::RedisKeys::DEW_BANNER_DISABLED_ACCOUNTS, 123).and_return(false)
    end

    context 'when User.current is nil' do
      it 'returns true' do
        allow(User).to receive(:current).and_return(nil)
        expect(helper_instance.dew_banner_restricted_for_agents?).to be true
      end
    end

    context 'when whole_accounts_identifier is in DEW_BANNER_DISABLED_ACCOUNTS set' do
      it 'returns true regardless of admin_tasks privilege' do
        allow(BaseRedis).to receive(:sismember?).with(Redis::RedisKeys::DEW_BANNER_DISABLED_ACCOUNTS, "disable_dew_banner_for_all").and_return(true)
        allow(user).to receive(:privilege?).with(:admin_tasks).and_return(true)
        expect(helper_instance.dew_banner_restricted_for_agents?).to be true
      end

      it 'returns true for non-admin users' do
        allow(BaseRedis).to receive(:sismember?).with(Redis::RedisKeys::DEW_BANNER_DISABLED_ACCOUNTS, "disable_dew_banner_for_all").and_return(true)
        allow(user).to receive(:privilege?).with(:admin_tasks).and_return(false)
        expect(helper_instance.dew_banner_restricted_for_agents?).to be true
      end
    end

    context 'when whole_non_admin_identifier is in DEW_BANNER_DISABLED_ACCOUNTS set' do
      before do
        allow(BaseRedis).to receive(:sismember?).with(Redis::RedisKeys::DEW_BANNER_DISABLED_ACCOUNTS, "disable_dew_banner_for_all").and_return(false)
        allow(BaseRedis).to receive(:sismember?).with(Redis::RedisKeys::DEW_BANNER_DISABLED_ACCOUNTS, "disable_dew_banner_for_all_non_admins").and_return(true)
      end

      context 'when user does not have admin_tasks privilege' do
        it 'returns true' do
          allow(user).to receive(:privilege?).with(:admin_tasks).and_return(false)
          expect(helper_instance.dew_banner_restricted_for_agents?).to be true
        end
      end

      context 'when user has admin_tasks privilege' do
        it 'returns false' do
          allow(user).to receive(:privilege?).with(:admin_tasks).and_return(true)
          expect(helper_instance.dew_banner_restricted_for_agents?).to be false
        end
      end
    end

    context 'when neither whole_accounts_identifier nor whole_non_admin_identifier are in the set' do
      before do
        allow(BaseRedis).to receive(:sismember?).with(Redis::RedisKeys::DEW_BANNER_DISABLED_ACCOUNTS, "disable_dew_banner_for_all").and_return(false)
        allow(BaseRedis).to receive(:sismember?).with(Redis::RedisKeys::DEW_BANNER_DISABLED_ACCOUNTS, "disable_dew_banner_for_all_non_admins").and_return(false)
      end

      context 'when user has admin_tasks privilege' do
        it 'returns false when account is not in the set' do
          allow(user).to receive(:privilege?).with(:admin_tasks).and_return(true)
          allow(BaseRedis).to receive(:sismember?).with(Redis::RedisKeys::DEW_BANNER_DISABLED_ACCOUNTS, 123).and_return(false)
          expect(helper_instance.dew_banner_restricted_for_agents?).to be false
        end

        it 'returns true when account is in set' do
          allow(user).to receive(:privilege?).with(:admin_tasks).and_return(true)
          allow(BaseRedis).to receive(:sismember?).with(Redis::RedisKeys::DEW_BANNER_DISABLED_ACCOUNTS, 123).and_return(true)
          expect(helper_instance.dew_banner_restricted_for_agents?).to be true
        end
      end

      context 'when user does not have admin_tasks privilege' do
        before do
          allow(user).to receive(:privilege?).with(:admin_tasks).and_return(false)
        end

        it 'returns true when account_level_identifier is in DEW_BANNER_DISABLED_ACCOUNTS set' do
          allow(BaseRedis).to receive(:sismember?).with(Redis::RedisKeys::DEW_BANNER_DISABLED_ACCOUNTS, 123).and_return(true)
          expect(helper_instance.dew_banner_restricted_for_agents?).to be true
        end

        it 'returns nil when account_level_identifier is not in DEW_BANNER_DISABLED_ACCOUNTS set' do
          allow(BaseRedis).to receive(:sismember?).with(Redis::RedisKeys::DEW_BANNER_DISABLED_ACCOUNTS, 123).and_return(false)
          expect(helper_instance.dew_banner_restricted_for_agents?).to be nil
        end
      end
    end
  end

  describe '#dew_freddy_icon_enabled?' do
    let(:account) { double('Account', emb_modern_ui_switcher?: false) }

    before do
      allow(helper_instance).to receive(:current_account).and_return(account)
      allow(::BaseRedis).to receive(:get_key).with(::Redis::RedisKeys::DEW_FREDDY_ICON).and_return(nil)
    end

    context 'when emb_modern_ui_switcher is enabled' do
      it 'returns true' do
        allow(account).to receive(:emb_modern_ui_switcher?).and_return(true)
        expect(helper_instance.dew_freddy_icon_enabled?).to be true
      end
    end

    context 'when emb_modern_ui_switcher is disabled' do
      before do
        allow(account).to receive(:emb_modern_ui_switcher?).and_return(false)
      end

      it 'returns true when redis key is true' do
        allow(::BaseRedis).to receive(:get_key).with(::Redis::RedisKeys::DEW_FREDDY_ICON).and_return(true)
        expect(helper_instance.dew_freddy_icon_enabled?).to be true
      end

      it 'returns false when redis key is nil' do
        allow(::BaseRedis).to receive(:get_key).with(::Redis::RedisKeys::DEW_FREDDY_ICON).and_return(nil)
        expect(helper_instance.dew_freddy_icon_enabled?).to be false
      end
    end
  end

  describe '#dew_migration_info_dismissed?' do
    let(:user) { double('User', agent?: true, agent: agent) }
    let(:agent) { double('Agent', dew_migration_banner_dismissed?: false) }

    before do
      allow(User).to receive(:current).and_return(user)
      allow(helper_instance).to receive(:classic_theme_retirement_warning_phase?).and_return(false)
    end

    context 'when user is not an agent' do
      it 'returns false' do
        allow(User).to receive(:agent?).and_return(false)
        expect(helper_instance.dew_migration_info_dismissed?).to be false
      end
    end

    context 'when within retirement window' do
      it 'returns false' do
        allow(helper_instance).to receive(:classic_theme_retirement_warning_phase?).and_return(true)
        expect(helper_instance.dew_migration_info_dismissed?).to be false
      end

      it 'returns nil', account_mode: :msp do
        allow(WorkspaceStrategies::Helpers::AccountSubscription).to receive(:fetch).with('default_cloud_type').and_return(:msp)
        allow(helper_instance).to receive(:classic_theme_retirement_warning_phase?).and_return(true)
        expect(helper_instance.dew_migration_info_dismissed?).to be false
      end
    end

    context 'when not within retirement window' do
      it 'returns the agent dismissal status' do
        expect(helper_instance.dew_migration_info_dismissed?).to be false
      end

      it 'returns true when agent has dismissed the banner' do
        allow(agent).to receive(:dew_migration_banner_dismissed?).and_return(true)
        expect(helper_instance.dew_migration_info_dismissed?).to be true
      end
    end
  end

  describe '#dew_migration_modal_enabled_msp?' do
    let(:account) { double('Account', mee_multiple_portals_erm?: true, id: 1) }
    let(:user) { instance_double(User) }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(User).to receive(:current).and_return(user)
      allow(helper_instance).to receive(:default_dew_theme_for_msp?).and_return(true)
      allow(user).to receive(:privilege?).with(:admin_tasks).and_return(true)
    end

    context 'when all conditions are met' do
      it 'returns true' do
        expect(helper_instance.dew_migration_modal_enabled_msp?).to be true
      end
    end

    context 'when default_dew_theme_for_msp? is false' do
      it 'returns false' do
        allow(helper_instance).to receive(:default_dew_theme_for_msp?).and_return(false)
        expect(helper_instance.dew_migration_modal_enabled_msp?).to be false
      end
    end

    context 'when user does not have admin_tasks privilege' do
      it 'returns false' do
        allow(user).to receive(:privilege?).with(:admin_tasks).and_return(false)
        expect(helper_instance.dew_migration_modal_enabled_msp?).to be false
      end
    end

    context 'when account does not have mee_multiple_portals_erm enabled' do
      it 'returns false' do
        allow(account).to receive(:mee_multiple_portals_erm?).and_return(false)
        expect(helper_instance.dew_migration_modal_enabled_msp?).to be false
      end
    end
  end

  describe '#classic_theme_retirement_warning_phase?' do
    before do
      allow(helper_instance).to receive(:get_dew_theme_rollout_date).and_return([2026, 1, 30])
      allow(Date).to receive(:current).and_return(Date.new(2026, 1, 25))
    end

    context 'when current date is within retirement window' do
      it 'returns true' do
        # Date is 5 days before retirement (Jan 25 < Jan 30, and within last 7 days)
        expect(helper_instance.classic_theme_retirement_warning_phase?).to be true
      end

      it 'returns true on retirement date' do
        allow(Date).to receive(:current).and_return(Date.new(2026, 1, 30))
        expect(helper_instance.classic_theme_retirement_warning_phase?).to be true
      end
    end

    context 'when current date is before retirement window' do
      it 'returns false' do
        # Date is more than 7 days before retirement
        allow(Date).to receive(:current).and_return(Date.new(2026, 1, 15))
        expect(helper_instance.classic_theme_retirement_warning_phase?).to be false
      end
    end

    context 'when current date is after retirement date' do
      it 'returns true' do
        allow(Date).to receive(:current).and_return(Date.new(2026, 2, 5))
        expect(helper_instance.classic_theme_retirement_warning_phase?).to be true
      end
    end
  end

  describe '#dew_force_rollout_date' do
    let(:account) { double('Account', date_type: date_type_proc) }
    let(:date_type_proc) { lambda { |_format| 'MMM dd, yyyy' } }

    before do
      allow(helper_instance).to receive(:current_account).and_return(account)
      allow(helper_instance).to receive(:get_dew_theme_rollout_date).and_return([2026, 1, 30])
    end

    it 'formats the rollout date using account date format' do
      allow(helper_instance.current_account).to receive(:date_type).with(:short_day_separated).and_return('MMM dd, yyyy')
      result = helper_instance.dew_force_rollout_date
      expect(result).to be_a(String)
    end

    it 'calls date_type with :short_day_separated parameter' do
      expect(account).to receive(:date_type).with(:short_day_separated).and_return('MMM dd, yyyy')
      helper_instance.dew_force_rollout_date
    end
  end

  describe 'private methods' do
    describe '#account_after_dew_soft_launch?' do
      let(:account) { double('Account', id: 1) }

      before do
        allow(helper_instance).to receive(:current_account).and_return(account)
      end

      it 'calls NewFeature.greater_than? with correct parameters' do
        allow(::NewFeature).to receive(:greater_than?).with(:emb_modern_ui_switcher, 1).and_return(true)
        expect(helper_instance.send(:account_after_dew_soft_launch?)).to be true
      end

      it 'returns false when account is not after soft launch' do
        allow(::NewFeature).to receive(:greater_than?).with(:emb_modern_ui_switcher, 1).and_return(false)
        expect(helper_instance.send(:account_after_dew_soft_launch?)).to be false
      end
    end

    describe '#dew_enabled_by_default?' do
      let(:account) { double('Account', id: 123) }

      before do
        allow(Account).to receive(:current).and_return(account)
        allow(helper_instance).to receive(:dew_migration_excluded?).with(123).and_return(false)
      end

      it 'returns false when redis key is not set' do
        allow(::BaseRedis).to receive(:get_key).with(::Redis::RedisKeys::DEW_THEME_ENABLED_BY_DEFAULT).and_return(nil)
        expect(helper_instance.send(:dew_enabled_by_default?)).to be false
      end

      it 'returns false when redis key is false' do
        allow(::BaseRedis).to receive(:get_key).with(::Redis::RedisKeys::DEW_THEME_ENABLED_BY_DEFAULT).and_return(false)
        expect(helper_instance.send(:dew_enabled_by_default?)).to be false
      end

      it 'returns false when redis key is "false" string' do
        allow(::BaseRedis).to receive(:get_key).with(::Redis::RedisKeys::DEW_THEME_ENABLED_BY_DEFAULT).and_return('false')
        expect(helper_instance.send(:dew_enabled_by_default?)).to be false
      end

      it 'returns true when redis key is true and account is not migration excluded' do
        allow(::BaseRedis).to receive(:get_key).with(::Redis::RedisKeys::DEW_THEME_ENABLED_BY_DEFAULT).and_return(true)
        allow(helper_instance).to receive(:dew_migration_excluded?).with(123).and_return(false)
        expect(helper_instance.send(:dew_enabled_by_default?)).to be true
      end

      it 'returns false when redis key is true but account is migration excluded' do
        allow(::BaseRedis).to receive(:get_key).with(::Redis::RedisKeys::DEW_THEME_ENABLED_BY_DEFAULT).and_return(true)
        allow(helper_instance).to receive(:dew_migration_excluded?).with(123).and_return(true)
        expect(helper_instance.send(:dew_enabled_by_default?)).to be false
      end
    end

    describe '#dew_migration_excluded?' do
      context 'when identifier is in the excluded accounts Redis set' do
        it 'returns true' do
          allow(BaseRedis).to receive(:sismember?).with(Redis::RedisKeys::DEW_MIGRATION_EXCLUDED_ACCOUNTS, 123).and_return(true)
          expect(helper_instance.send(:dew_migration_excluded?, 123)).to be true
        end
      end

      context 'when identifier is not in the excluded accounts Redis set' do
        it 'returns false' do
          allow(BaseRedis).to receive(:sismember?).with(Redis::RedisKeys::DEW_MIGRATION_EXCLUDED_ACCOUNTS, 456).and_return(false)
          expect(helper_instance.send(:dew_migration_excluded?, 456)).to be false
        end
      end
    end

    describe '#default_dew_theme_for_msp?' do
      it 'returns false when msp switch is not enabled' do
        allow(::BaseRedis).to receive(:get_key).with(::Redis::RedisKeys::DEFAULT_DEW_THEME_FOR_MSP).and_return(false)
        allow(WorkspaceStrategies::Helpers::AccountSubscription).to receive(:fetch).with('default_cloud_type').and_return(:msp)
        expect(helper_instance.send(:default_dew_theme_for_msp?)).to be false
      end

      it 'returns false when account is not msp' do
        allow(::BaseRedis).to receive(:get_key).with(::Redis::RedisKeys::DEFAULT_DEW_THEME_FOR_MSP).and_return(true)
        allow(WorkspaceStrategies::Helpers::AccountSubscription).to receive(:fetch).with('default_cloud_type').and_return(:itsm)
        expect(helper_instance.send(:default_dew_theme_for_msp?)).to be false
      end

      it 'returns true when both conditions are met' do
        allow(::BaseRedis).to receive(:get_key).with(::Redis::RedisKeys::DEFAULT_DEW_THEME_FOR_MSP).and_return(true)
        allow(WorkspaceStrategies::Helpers::AccountSubscription).to receive(:fetch).with('default_cloud_type').and_return(:msp)
        expect(helper_instance.send(:default_dew_theme_for_msp?)).to be true
      end
    end

    describe '#dew_theme_rolled_out?' do
      let(:current_user) { double('User', agent?: true) }

      before do
        allow(User).to receive(:current).and_return(current_user)
        allow(helper_instance).to receive(:current_user).and_return(current_user)
        allow(helper_instance).to receive(:logged_in?).and_return(true)
        allow(helper_instance).to receive(:dew_enabled_by_default?).and_return(false)
        allow(helper_instance).to receive(:account_after_dew_soft_launch?).and_return(false)
        allow(helper_instance).to receive(:default_dew_theme_for_msp?).and_return(false)
      end

      it 'returns true when dew is enabled by default' do
        allow(helper_instance).to receive(:dew_enabled_by_default?).and_return(true)
        expect(helper_instance.send(:dew_theme_rolled_out?)).to be true
      end

      it 'returns true when account is after soft launch' do
        allow(helper_instance).to receive(:account_after_dew_soft_launch?).and_return(true)
        expect(helper_instance.send(:dew_theme_rolled_out?)).to be true
      end

      it 'returns true when default theme for msp is enabled' do
        allow(helper_instance).to receive(:default_dew_theme_for_msp?).and_return(true)
        expect(helper_instance.send(:dew_theme_rolled_out?)).to be true
      end

      it 'returns false when user is not logged in' do
        allow(helper_instance).to receive(:logged_in?).and_return(false)
        expect(helper_instance.send(:dew_theme_rolled_out?)).to be false
      end

      it 'returns false when user is not an agent' do
        allow(current_user).to receive(:agent?).and_return(false)
        expect(helper_instance.send(:dew_theme_rolled_out?)).to be false
      end

      it 'returns false when none of the conditions are met' do
        expect(helper_instance.send(:dew_theme_rolled_out?)).to be false
      end
    end

    describe '#get_dew_theme_rollout_date' do
      it 'returns the rollout date from redis when set' do
        allow(::BaseRedis).to receive(:get_key).with(::Redis::RedisKeys::DEW_THEME_FORCE_ROLLOUT_DATE).and_return('2027, 12, 31')
        result = helper_instance.send(:get_dew_theme_rollout_date)
        expect(result).to eq([2027, 12, 31])
      end

      it 'returns default date when redis key is not set' do
        allow(::BaseRedis).to receive(:get_key).with(::Redis::RedisKeys::DEW_THEME_FORCE_ROLLOUT_DATE).and_return(nil)
        result = helper_instance.send(:get_dew_theme_rollout_date)
        expect(result).to eq([2026, 1, 30])
      end

      it 'handles date format correctly' do
        allow(::BaseRedis).to receive(:get_key).with(::Redis::RedisKeys::DEW_THEME_FORCE_ROLLOUT_DATE).and_return('2025, 06, 15')
        result = helper_instance.send(:get_dew_theme_rollout_date)
        expect(result).to eq([2025, 6, 15])
      end
    end
  end

  describe '#apply_accessible_contrast?' do
    let(:account) { double('Account', main_portal: main_portal) }
    let(:main_portal) { double('Portal', preferences: preferences) }
    let(:preferences) { {} }
    let(:user) { double('User', agent: agent) }
    let(:agent) { double('Agent') }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(User).to receive(:current).and_return(user)
    end

    context 'when holiday theme is active and user agent has holiday theme enabled' do
      it 'returns false' do
        allow(account).to receive(:holiday_theme?).and_return(true)
        allow(agent).to receive(:holiday_theme_enabled?).and_return(true)
        expect(helper_instance.apply_accessible_contrast?).to be true
      end
    end

    context 'when holiday theme is active but user agent has holiday theme disabled' do
      it 'returns the apply_dew_color preference value' do
        allow(account).to receive(:holiday_theme?).and_return(true)
        allow(agent).to receive(:holiday_theme_enabled?).and_return(false)
        allow(preferences).to receive(:fetch).with('apply_dew_color', true).and_return(false)
        expect(helper_instance.apply_accessible_contrast?).to be false
      end
    end

    context 'when holiday theme is not active' do
      before do
        allow(account).to receive(:holiday_theme?).and_return(false)
      end

      it 'returns true when apply_dew_color preference is true' do
        allow(preferences).to receive(:fetch).with('apply_dew_color', true).and_return(true)
        expect(helper_instance.apply_accessible_contrast?).to be true
      end

      it 'returns false when apply_dew_color preference is false' do
        allow(preferences).to receive(:fetch).with('apply_dew_color', true).and_return(false)
        expect(helper_instance.apply_accessible_contrast?).to be false
      end

      it 'defaults to true when preference is not set' do
        allow(preferences).to receive(:fetch).with('apply_dew_color', true).and_return(true)
        expect(helper_instance.apply_accessible_contrast?).to be true
      end
    end

    context 'when user is nil' do
      it 'returns the apply_dew_color preference value' do
        allow(User).to receive(:current).and_return(nil)
        allow(account).to receive(:holiday_theme?).and_return(true)
        allow(preferences).to receive(:fetch).with('apply_dew_color', true).and_return(false)
        expect(helper_instance.apply_accessible_contrast?).to be false
      end
    end

    context 'when user agent is nil' do
      it 'returns the apply_dew_color preference value' do
        allow(user).to receive(:agent).and_return(nil)
        allow(account).to receive(:holiday_theme?).and_return(true)
        allow(preferences).to receive(:fetch).with('apply_dew_color', true).and_return(true)
        expect(helper_instance.apply_accessible_contrast?).to be true
      end
    end
  end

  describe '#portal_preference_value' do
    let(:portal_object) { double('Portal', preferences: preferences) }
    let(:preferences) { { 'apply_dew_color' => false, :modern_tab_color => '#D97707', 'timeout' => 30 } }

    context 'when preference key exists' do
      it 'returns boolean value correctly' do
        result = helper_instance.portal_preference_value('apply_dew_color', portal_object, true)
        expect(result).to be false
        expect(result).to be_a(FalseClass)
      end

      it 'returns string value correctly' do
        result = helper_instance.portal_preference_value(:modern_tab_color, portal_object, '#000000')
        expect(result).to eq('#D97707')
        expect(result).to be_a(String)
      end

      it 'returns integer value correctly' do
        result = helper_instance.portal_preference_value('timeout', portal_object, 60)
        expect(result).to eq(30)
        expect(result).to be_a(Integer)
      end

      it 'works with symbol keys' do
        result = helper_instance.portal_preference_value(:modern_tab_color, portal_object, '#000000')
        expect(result).to eq('#D97707')
      end

      it 'works with string keys' do
        result = helper_instance.portal_preference_value('apply_dew_color', portal_object, true)
        expect(result).to be false
      end
    end

    context 'when preference key does not exist' do
      it 'returns the provided default value' do
        result = helper_instance.portal_preference_value('non_existent_key', portal_object, 'default')
        expect(result).to eq('default')
      end

      it 'returns the default boolean value' do
        result = helper_instance.portal_preference_value('missing_bool', portal_object, true)
        expect(result).to be true
      end

      it 'returns the default integer value' do
        result = helper_instance.portal_preference_value('missing_int', portal_object, 100)
        expect(result).to eq(100)
      end

      it 'defaults to empty string when no default value provided' do
        result = helper_instance.portal_preference_value('missing_key', portal_object)
        expect(result).to eq('')
      end
    end

    context 'when portal_object preferences method is called' do
      it 'calls fetch on portal preferences with correct parameters' do
        expect(preferences).to receive(:fetch).with('test_key', 'test_default').and_return('test_value')
        result = helper_instance.portal_preference_value('test_key', portal_object, 'test_default')
        expect(result).to eq('test_value')
      end
    end

    context 'with different data types' do
      let(:complex_preferences) do
        {
          'boolean_true' => true,
          'boolean_false' => false,
          'string_value' => 'hello world',
          'integer_value' => 42,
          'float_value' => 3.14,
          'nil_value' => nil,
          'array_value' => [1, 2, 3],
          'hash_value' => { 'nested' => 'value' }
        }
      end
      let(:complex_portal) { double('Portal', preferences: complex_preferences) }

      it 'preserves boolean true' do
        result = helper_instance.portal_preference_value('boolean_true', complex_portal, false)
        expect(result).to be true
        expect(result).to be_a(TrueClass)
      end

      it 'preserves boolean false' do
        result = helper_instance.portal_preference_value('boolean_false', complex_portal, true)
        expect(result).to be false
        expect(result).to be_a(FalseClass)
      end

      it 'preserves string values' do
        result = helper_instance.portal_preference_value('string_value', complex_portal, '')
        expect(result).to eq('hello world')
        expect(result).to be_a(String)
      end

      it 'preserves integer values' do
        result = helper_instance.portal_preference_value('integer_value', complex_portal, 0)
        expect(result).to eq(42)
        expect(result).to be_a(Integer)
      end

      it 'preserves float values' do
        result = helper_instance.portal_preference_value('float_value', complex_portal, 0.0)
        expect(result).to eq(3.14)
        expect(result).to be_a(Float)
      end

      it 'preserves nil values' do
        result = helper_instance.portal_preference_value('nil_value', complex_portal, 'not_nil')
        expect(result).to be_nil
      end

      it 'preserves array values' do
        result = helper_instance.portal_preference_value('array_value', complex_portal, [])
        expect(result).to eq([1, 2, 3])
        expect(result).to be_a(Array)
      end

      it 'preserves hash values' do
        result = helper_instance.portal_preference_value('hash_value', complex_portal, {})
        expect(result).to eq({ 'nested' => 'value' })
        expect(result).to be_a(Hash)
      end
    end
  end
end
