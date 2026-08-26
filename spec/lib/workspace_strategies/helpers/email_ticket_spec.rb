# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkspaceStrategies::Helpers::EmailTicket do
  let(:helper) { described_class }
  let(:primary_ws) { Workspace.primary_workspace }
  let(:global_ws) { Workspace.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

  describe '#allowed_keys' do
    it 'returns the correct array of allowed keys' do
      expect(helper.send(:allowed_keys)).to eq(%i[global_context? validate_from_email_domain? validate_belongs_to_workspace? assign_user_to_workspace? set_ticket_value_for_message_id get_ticket_details_from_redis check_duplicate_email? mark_email should_add_ws_identifier? can_add_multi_email_within_ws_note? default_workspace reset_ws?])
    end
  end

  describe '#itsm_global_context?' do
    it 'returns false' do
      expect(helper.send(:itsm_global_context?, **{ current_context: Workspace.second })).to be_falsey
    end
  end

  describe '#msp_global_context?' do
    it 'returns based on current_context being global or not' do
      expect(helper.send(:msp_global_context?, **{ current_context: global_ws })).to be_truthy # global workspace
      expect(helper.send(:msp_global_context?, **{ current_context: primary_ws })).to be_falsey # non global workspace
    end
  end

  describe '#itsm_validate_from_email_domain?' do
    it 'returns based on flag: itsm_email_domain' do
      expect(helper.send(:itsm_validate_from_email_domain?)).to be_falsey
    end
  end

  describe '#msp_validate_from_email_domain?' do
    it 'returns true' do
      expect(helper.send(:msp_validate_from_email_domain?)).to be_truthy
    end
  end

  describe '#itsm_validate_belongs_to_workspace?' do
    it 'returns false' do
      expect(helper.send(:itsm_validate_belongs_to_workspace?, **{ workspace: primary_ws })).to be_falsey
    end
  end

  describe '#msp_validate_belongs_to_workspace?' do
    it 'returns based on workspace being global or not' do
      expect(helper.send(:msp_validate_belongs_to_workspace?, **{ workspace: primary_ws })).to be_truthy
      expect(helper.send(:msp_validate_belongs_to_workspace?, **{ workspace: global_ws })).to be_falsey
    end
  end

  describe '#itsm_assign_user_to_workspace?' do
    it 'returns false' do
      expect(helper.send(:itsm_assign_user_to_workspace?)).to be_falsey
    end
  end

  describe '#msp_assign_user_to_workspace?' do
    it 'returns true' do
      expect(helper.send(:msp_assign_user_to_workspace?)).to be_truthy
    end
  end
end
