# frozen_string_literal: true

require 'rails_helper'

RSpec::describe Seeds::Account::Msp::BusinessCalendar, type: :model do
  let(:business_calendar_class) { described_class.new }
  let(:business_calendar_object) { BusinessCalendar.new }

  describe '#seed', account_mode: :msp do
    it 'should seed the default business calendar in global workspace' do
      expect(Account.current.business_calendar.default.first.workspace_id).eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end

    it 'does not call seed_sla_policy if account is cloned' do
      allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
      business_calendar_class.seed
      expect(business_calendar_class).not_to receive(:seed_sla_policy)
    end

    it 'should seed business calendar when user current is present' do
      current_user = Account.current.account_managers.first.make_current
      allow(User).to receive(:current).and_return(current_user)
      allow(BusinessCalendar).to receive(:new).and_return(business_calendar_object)
      allow(BusinessCalendar).to receive(:import!).and_return(true)
      business_calendar_class.seed
      expect(business_calendar_object.created_by).to be(current_user.id)
    end

    it 'should seed business calendar when user current is nil' do
      allow(User).to receive(:current).and_return(nil)
      allow(BusinessCalendar).to receive(:new).and_return(business_calendar_object)
      allow(BusinessCalendar).to receive(:import!).and_return(true)
      business_calendar_class.seed
      expect(business_calendar_object.created_by).to be(nil)
    end

  end
end
