# frozen_string_literal: true

require 'rails_helper'

RSpec::describe Seeds::Account::Itsm::BusinessCalendar, type: :model do
  let(:business_calendar_class) { described_class.new }
  let(:business_calendar_object) { BusinessCalendar.new }

  describe '#seed', account_mode: :itsm do
    it 'should seed the default business calendar in primary workspace' do
      Account.current.account_managers.first.make_current
      allow(BusinessCalendar).to receive(:new).and_return(business_calendar_object)
      allow(BusinessCalendar).to receive(:import!).and_return(true)
      business_calendar_class.seed
      expect(business_calendar_object.created_by).to be(User.current.id)
    end

    it 'should seed the default business calendar in global workspace if multi_ws_source_account is true ' do
      allow(BusinessCalendar).to receive(:new).and_call_original
      allow(BusinessCalendar).to receive(:import!).and_return(true)
      allow_any_instance_of(Account).to receive(:multi_ws_source_account).and_return(true)
      business_calendar_class.seed
      expect(::BusinessCalendar).to have_received(:new).with(hash_including(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID))
    end

    it 'does not call seed_sla_policy if account is cloned' do
      allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
      business_calendar_class.seed
      expect(business_calendar_class).not_to receive(:seed_sla_policy)
    end

    it 'should seed the default business calendar if user current is nil' do
      allow(User).to receive(:current).and_return(nil)
      allow(BusinessCalendar).to receive(:new).and_return(business_calendar_object)
      allow(BusinessCalendar).to receive(:import!).and_return(true)
      business_calendar_class.seed
      expect(business_calendar_object.created_by).to be(nil)
    end
  end
end
