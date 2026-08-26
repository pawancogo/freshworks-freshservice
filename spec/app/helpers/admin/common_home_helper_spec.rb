# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Admin::CommonHomeHelper, type: :helper do
  describe 'single_workspace?' do
    it 'should raise NotImplementedError' do
      expect { helper.send(:single_workspace?) }.to raise_error(NotImplementedError)
    end
  end

  describe 'admin_group_list' do
    it 'should raise NotImplementedError' do
      expect { helper.send(:admin_group_list) }.to raise_error(NotImplementedError)
    end
  end

  describe 'global_ws_admin_group' do
    it 'should raise NotImplementedError' do
      expect { helper.send(:global_ws_admin_group) }.to raise_error(NotImplementedError)
    end
  end

  describe 'sb_admin_group' do
    it 'should raise NotImplementedError' do
      expect { helper.send(:sb_admin_group) }.to raise_error(NotImplementedError)
    end
  end

  describe 'sandbox_removable_list' do
    it 'should raise NotImplementedError' do
      expect { helper.send(:sandbox_removable_list) }.to raise_error(NotImplementedError)
    end
  end

  describe 'cloned_removable_list' do
    it 'should raise NotImplementedError' do
      expect { helper.send(:cloned_removable_list) }.to raise_error(NotImplementedError)
    end
  end

  describe 'requester_group_or_contact_group?' do
    it 'should raise NotImplementedError' do
      expect { helper.send(:requester_group_or_contact_group?, nil) }.to raise_error(NotImplementedError)
    end
  end

  describe '#manage_cmdb_ws_level?' do
    let(:current_user) { double('User') }

    before do
      allow(helper).to receive(:current_user).and_return(current_user)
    end

    context 'when cmdb is enabled and user has manage_configuration_settings privilege in a workspace' do
      before do
        allow(helper).to receive(:cmdb_enabled?).and_return(true)
        allow(current_user).to receive(:privileged_workspaces_cache).with(:manage_configuration_settings).and_return([1, 2])
      end

      it 'returns true' do
        expect(helper.send(:manage_cmdb_ws_level?)).to be_truthy
      end
    end

    context 'when cmdb is disabled' do
      before do
        allow(helper).to receive(:cmdb_enabled?).and_return(false)
        allow(current_user).to receive(:privileged_workspaces_cache).with(:manage_configuration_settings).and_return([1, 2])
      end

      it 'returns false' do
        expect(helper.send(:manage_cmdb_ws_level?)).to be_falsey
      end
    end

    context 'when user does not have manage_configuration_settings privilege in any workspace' do
      before do
        allow(helper).to receive(:cmdb_enabled?).and_return(true)
        allow(current_user).to receive(:privileged_workspaces_cache).with(:manage_configuration_settings).and_return([])
      end

      it 'returns false' do
        expect(helper.send(:manage_cmdb_ws_level?)).to be_falsey
      end
    end

    context 'when cmdb is disabled and user has no privilege' do
      before do
        allow(helper).to receive(:cmdb_enabled?).and_return(false)
        allow(current_user).to receive(:privileged_workspaces_cache).with(:manage_configuration_settings).and_return([])
      end

      it 'returns false' do
        expect(helper.send(:manage_cmdb_ws_level?)).to be_falsey
      end
    end
  end

  describe 'should return true if user has all privilieges for an_view_policies_rules?' do
  end

  describe '#can_view_assignment_policies?' do
    it 'returns true when privilege :view_assignment_policies is granted' do
      allow(helper).to receive(:privilege?).with(:view_assignment_policies).and_return(true)
      expect(helper.safe_send(:can_view_assignment_policies?)).to be(true)
    end

    it 'returns false when privilege :view_assignment_policies is not granted' do
      allow(helper).to receive(:privilege?).with(:view_assignment_policies).and_return(false)
      expect(helper.safe_send(:can_view_assignment_policies?)).to be(false)
    end
  end

  describe '#can_view_policies_rules?' do
    it 'returns true when all relevant privileges/features are granted' do
      # privileges
      allow(helper).to receive(:privilege?).with(:manage_business_calendars_and_sla_policies).and_return(true)
      allow(helper).to receive(:privilege?).with(:manage_supervisor_rules).and_return(true)
      allow(helper).to receive(:privilege?).with(:manage_dispatch_rules).and_return(true)
      allow(helper).to receive(:privilege?).with(:manage_closure_rules).and_return(true)
      allow(helper).to receive(:privilege?).with(:view_assignment_policies).and_return(true)

      # features
      allow(helper).to receive(:feature?).with(:business_hours).and_return(true)
      allow(helper).to receive(:feature?).with(:route_iq).and_return(true)

      # account
      account_double = double('Account', business_rules_enabled?: true)
      allow(helper).to receive(:current_account).and_return(account_double)

      expect(helper.safe_send(:can_view_policies_rules?)).to be(true)
    end

    it 'reflects newly added assignment policies gate: true when can_view_assignment_policies? && route_iq feature' do
      # Make other gates false
      allow(helper).to receive(:privilege?).with(:manage_business_calendars_and_sla_policies).and_return(false)
      allow(helper).to receive(:feature?).with(:business_hours).and_return(false)
      allow(helper).to receive(:privilege?).with(:manage_supervisor_rules).and_return(false)
      allow(helper).to receive(:privilege?).with(:manage_dispatch_rules).and_return(false)
      allow(helper).to receive(:privilege?).with(:manage_closure_rules).and_return(false)

      # Newly added gate
      allow(helper).to receive(:privilege?).with(:view_assignment_policies).and_return(true)
      allow(helper).to receive(:feature?).with(:route_iq).and_return(true)

      # account irrelevant for this branch
      account_double = double('Account', business_rules_enabled?: false)
      allow(helper).to receive(:current_account).and_return(account_double)

      expect(helper.safe_send(:can_view_policies_rules?)).to be(true)
    end

    it 'returns false when all privileges/features including assignment policies are false' do
      allow(helper).to receive(:privilege?).and_return(false)
      allow(helper).to receive(:feature?).and_return(false)
      account_double = double('Account', business_rules_enabled?: false)
      allow(helper).to receive(:current_account).and_return(account_double)

      expect(helper.safe_send(:can_view_policies_rules?)).to be(false)
    end
  end

  describe 'freddy ai license badge methods' do
    let(:account) { double('Account') }

    before do
      allow(helper).to receive(:current_account).and_return(account)
    end

    describe '#show_freddy_ai_license_badge?' do
      it 'returns false for non-freddy items' do
        expect(helper.show_freddy_ai_license_badge?('other')).to be false
        expect(helper.show_freddy_ai_license_badge?(nil)).to be false
      end

      it 'returns false when show_freddy_copilot_notifications? is false' do
        allow(account).to receive(:show_freddy_copilot_notifications?).and_return(false)
        allow(account).to receive(:admin_eligible_for_copilot_banner?).and_return(true)
        expect(helper.show_freddy_ai_license_badge?(:freddy)).to be false
      end

      it 'returns false when show_freddy_copilot_notifications? is true but admin_eligible_for_copilot_banner? is false' do
        allow(account).to receive(:show_freddy_copilot_notifications?).and_return(true)
        allow(account).to receive(:admin_eligible_for_copilot_banner?).and_return(false)
        expect(helper.show_freddy_ai_license_badge?(:freddy)).to be false
      end

      it 'returns true for freddy item when show_freddy_copilot_notifications? and admin_eligible_for_copilot_banner? are true' do
        allow(account).to receive(:show_freddy_copilot_notifications?).and_return(true)
        allow(account).to receive(:admin_eligible_for_copilot_banner?).and_return(true)
        expect(helper.show_freddy_ai_license_badge?(:freddy)).to be true
        expect(helper.show_freddy_ai_license_badge?('freddy')).to be true
      end
    end

    describe '#freddy_ai_license_label' do
      it 'returns empty string when badge should not be shown' do
        allow(helper).to receive(:show_freddy_ai_license_badge?).and_return(false)
        expect(helper.freddy_ai_license_label(:freddy)).to eq('')
      end

      it 'returns the ai-license-badge span when badge should be shown' do
        allow(helper).to receive(:show_freddy_ai_license_badge?).and_return(true)
        allow(I18n).to receive(:t).with('admin.home.index.ai_licenses_available').and_return('AI licenses available')

        expect(helper.freddy_ai_license_label(:freddy)).to eq('<span class="ai-license-badge">AI licenses available</span>')
      end
    end

    describe '#freddy_ai_license_badge_class' do
      it 'returns empty string when badge should not be shown' do
        allow(helper).to receive(:show_freddy_ai_license_badge?).and_return(false)
        expect(helper.freddy_ai_license_badge_class(:freddy)).to eq('')
      end

      it 'returns has-license-badge class when badge should be shown' do
        allow(helper).to receive(:show_freddy_ai_license_badge?).and_return(true)
        expect(helper.freddy_ai_license_badge_class(:freddy)).to eq('has-license-badge')
      end
    end
  end
end
