# frozen_string_literal: true
require 'spec_helper'

# hardcoding the mode to itsm for now, as the helper is using the mode to construct the tags
# there's no real business logic to test here, so we're just testing the tags
RSpec.describe FreshchatHelper, type: :helper, mode: :itsm do
  let(:current_user) { instance_double(User, privilege?: true) }

  before(:each) do
    allow_any_instance_of(described_class).to receive(:current_account).and_return(Account.current)
    allow(helper).to receive(:current_user).and_return(current_user)
  end

  # the older tag specs can be removed from all specs once the older tags are removed from the helper
  it 'should return freshchat default tag' do
    tags = helper.freshchat_tags
    expect(tags).to include("fswebapp-itsm")
  end

  it 'should return freshchat tag for active accounts' do
    allow(helper).to receive(:account_state).and_return(:active)
    tags = helper.freshchat_tags
    expect(tags).to include("fswebapp-itsm", "fswebapp-itsm-active")
  end

  it 'returns the ITSM/ESM widget UUID' do
    allow(Account.current).to receive(:cloud_type).and_return(:esm)
    uuid = helper.freshchat_widget_uuid
    expect(uuid).to eq(FreshchatHelper::WIDGET_UUID_ITSM_ESM)
  end

  it 'returns the ITSM widget UUID' do
    uuid = helper.freshchat_widget_uuid
    expect(uuid).to eq(FreshchatHelper::WIDGET_UUID_DEFAULT)
  end

  it 'returns tag without suffix when tag is nil or blank' do
    allow(Account.current).to receive(:mode).and_return('itsm')
    allow(Account.current).to receive(:cloud_type).and_return('esm')

    result = helper.send(:construct_account_cloud_type_tag, tag: nil)
    expect(result).to eq('fswebapp-itsm-esm')
  end

  it 'should return freshchat tag for active accounts with page if passed' do
    allow(helper).to receive(:account_state).and_return(:active)
    tags = helper.freshchat_tags('account')
    expect(tags).to include('fswebapp-itsm-account')
  end

  it 'should return freshchat tag for trial accounts' do
    allow(helper).to receive(:account_state).and_return(:trial)
    tags = helper.freshchat_tags
    expect(tags).to include("fswebapp-itsm", "fswebapp-itsm-trial")
  end

  it 'should return freshchat tag for trial accounts for ESM cloud type ' do
    allow(helper).to receive(:account_state).and_return(:trial)
    allow(Account.current).to receive(:cloud_type).and_return(:esm)
    tags = helper.freshchat_tags
    expect(tags).to include("fswebapp-itsm", "fswebapp-itsm-esm-trial")
  end

  it 'should append requestdemo tag for trial SMB account' do
    allow(helper).to receive(:account_state).and_return(:trial)
    allow(helper).to receive(:trigger_demo_chat?).and_return(true)
    tags = helper.freshchat_tags
    expect(tags).to include(FreshchatHelper::FRESHCHAT_SMB_TAG, "fswebapp-itsm", "fswebapp-itsm-trial")
  end

  it 'should not append requestdemo tag for active SMB account' do
    allow(helper).to receive(:account_state).and_return(:active)
    allow(helper).to receive(:trigger_demo_chat?).and_return(false)
    tags = helper.freshchat_tags
    expect(tags).not_to include(FreshchatHelper::FRESHCHAT_SMB_TAG)
    expect(tags).to include("fswebapp-itsm", "fswebapp-itsm-active")
  end

  it 'should append premium-support tag when premium_support_flag is enabled' do
    allow(helper).to receive(:premium_support_enabled?).and_return(true)
    expect(helper.freshchat_tags).to include(FreshchatHelper::PREMIUM_SUPPORT_TAG)
  end

  it 'should not append premium-support tag when premium_support_flag is disabled' do
    @account.account_additional_settings.update_additional_settings({ premium_support_enabled: false })
    expect(helper.freshchat_tags).not_to include(FreshchatHelper::PREMIUM_SUPPORT_TAG)
  end

  describe '#trigger_demo_chat?' do
    let(:current_account) { instance_double(Account, primary_trial_account?: true, segment: AccountConstants::ACCOUNT_SEGMENT_TYPES[:smb]) }

    before do
      allow(helper).to receive(:current_account).and_return(current_account)
      allow(current_user).to receive(:privilege?).with(:admin_tasks).and_return(true)
      helper.remove_instance_variable(:@show_request_demo) if helper.instance_variable_defined?(:@show_request_demo)
      helper.remove_instance_variable(:@account_segment) if helper.instance_variable_defined?(:@account_segment)
    end

    context 'when all conditions are met for SMB trial account' do
      it 'returns true' do
        expect(helper.trigger_demo_chat?).to eq(true)
      end

      it 'caches the result in @show_request_demo' do
        helper.trigger_demo_chat?
        expect(helper.instance_variable_get(:@show_request_demo)).to eq(true)
      end

      it 'returns cached value on subsequent calls' do
        helper.instance_variable_set(:@show_request_demo, false)
        expect(helper.trigger_demo_chat?).to eq(false)
      end
    end

    context 'when account is not a primary trial account' do
      it 'returns false' do
        allow(current_account).to receive(:primary_trial_account?).and_return(false)
        expect(helper.trigger_demo_chat?).to eq(false)
      end
    end

    context 'when current_user is nil' do
      it 'returns false' do
        allow(helper).to receive(:current_user).and_return(nil)
        expect(helper.trigger_demo_chat?).to eq(false)
      end
    end

    context 'when user lacks admin_tasks privilege' do
      it 'returns false' do
        allow(current_user).to receive(:privilege?).with(:admin_tasks).and_return(false)
        expect(helper.trigger_demo_chat?).to eq(false)
      end
    end

    context 'when account segment is non-SMB' do
      it 'returns false' do
        allow(current_account).to receive(:segment).and_return(AccountConstants::ACCOUNT_SEGMENT_TYPES[:non_smb])
        expect(helper.trigger_demo_chat?).to eq(false)
      end
    end

    context 'when account segment is default' do
      it 'returns false' do
        allow(current_account).to receive(:segment).and_return(AccountConstants::ACCOUNT_SEGMENT_TYPES[:default])
        expect(helper.trigger_demo_chat?).to eq(false)
      end
    end

    context 'when segment is fetched from account' do
      it 'caches the segment in @account_segment' do
        helper.trigger_demo_chat?
        expect(helper.instance_variable_get(:@account_segment)).to eq(AccountConstants::ACCOUNT_SEGMENT_TYPES[:smb])
      end

      it 'uses cached segment value on subsequent calls' do
        helper.instance_variable_set(:@account_segment, AccountConstants::ACCOUNT_SEGMENT_TYPES[:non_smb])
        expect(helper.trigger_demo_chat?).to eq(false)
      end
    end
  end

  describe '#can_request_demo?' do
    let(:current_account) { instance_double(Account, demo_request?: false, segment: AccountConstants::ACCOUNT_SEGMENT_TYPES[:default]) }

    before do
      allow(helper).to receive(:current_account).and_return(current_account)
      allow(current_user).to receive(:privilege?).with(:admin_tasks).and_return(true)
      allow(current_user).to receive(:privilege?).with(:view_admin).and_return(true)
      helper.remove_instance_variable(:@can_request_demo) if helper.instance_variable_defined?(:@can_request_demo)
      helper.remove_instance_variable(:@account_segment) if helper.instance_variable_defined?(:@account_segment)
    end

    context 'when all conditions are met for non-SMB account' do
      it 'returns true' do
        expect(helper.can_request_demo?).to eq(true)
      end

      it 'caches the result in @can_request_demo' do
        helper.can_request_demo?
        expect(helper.instance_variable_get(:@can_request_demo)).to eq(true)
      end

      it 'returns cached value on subsequent calls' do
        helper.instance_variable_set(:@can_request_demo, false)
        expect(helper.can_request_demo?).to eq(false)
      end
    end

    context 'when demo request has already been made' do
      it 'returns false' do
        allow(current_account).to receive(:demo_request?).and_return(true)
        expect(helper.can_request_demo?).to be(false)
      end
    end

    context 'when current_user is nil' do
      it 'returns false' do
        allow(helper).to receive(:current_user).and_return(nil)
        expect(helper.can_request_demo?).to eq(false)
      end
    end

    context 'when user lacks admin_tasks privilege' do
      it 'returns false' do
        allow(current_user).to receive(:privilege?).with(:admin_tasks).and_return(false)
        expect(helper.can_request_demo?).to be(false)
      end
    end

    context 'when user lacks view_admin privilege' do
      it 'returns false' do
        allow(current_user).to receive(:privilege?).with(:view_admin).and_return(false)
        expect(helper.can_request_demo?).to be(false)
      end
    end

    context 'when segment is SMB' do
      it 'returns false' do
        allow(current_account).to receive(:segment).and_return(AccountConstants::ACCOUNT_SEGMENT_TYPES[:smb])
        expect(helper.can_request_demo?).to eq(false)
      end
    end

    context 'when segment is non-SMB' do
      it 'returns true' do
        allow(current_account).to receive(:segment).and_return(AccountConstants::ACCOUNT_SEGMENT_TYPES[:non_smb])
        expect(helper.can_request_demo?).to eq(true)
      end
    end

    context 'when segment is fetched from account' do
      it 'caches the segment in @account_segment' do
        helper.can_request_demo?
        expect(helper.instance_variable_get(:@account_segment)).to eq(AccountConstants::ACCOUNT_SEGMENT_TYPES[:default])
      end

      it 'uses cached segment value on subsequent calls' do
        helper.instance_variable_set(:@account_segment, AccountConstants::ACCOUNT_SEGMENT_TYPES[:smb])
        expect(helper.can_request_demo?).to eq(false)
      end
    end
  end

  describe '#show_freshchat_support?' do
    before do
      allow(Rails.env).to receive(:production?).and_return(false)
      allow(Account.current).to receive(:freshchat_enabled?).and_return(false)
    end

    it 'should return cached value if already defined' do
      helper.instance_variable_set(:@show_freshchat_support, true)
      expect(helper.show_freshchat_support?).to be true
    end

    it 'should return true in production environment' do
      allow(Rails.env).to receive(:production?).and_return(true)
      expect(helper.show_freshchat_support?).to be true
    end

    it 'should return true when freshchat is enabled in non-production' do
      allow(Account.current).to receive(:freshchat_enabled?).and_return(true)
      expect(helper.show_freshchat_support?).to be true
    end

    it 'should return false when freshchat is not enabled in non-production' do
      expect(helper.show_freshchat_support?).to be false
    end

    it 'should return false when user is not present' do
      allow(helper).to receive(:current_user).and_return(nil)
      expect(helper.show_freshchat_support?).to be false
    end

    it 'should return false when user does not have admin_tasks privilege' do
      allow(current_user).to receive(:privilege?).with(:admin_tasks).and_return(false)
      expect(helper.show_freshchat_support?).to be false
    end
  end
end
