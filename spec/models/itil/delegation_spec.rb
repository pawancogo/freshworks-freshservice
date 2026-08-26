# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::Delegation, type: :model do
  include UsersHelper

  before do
    @account.make_current
    @user = add_test_agent(@account)
    @user.make_current
    @delegatee = add_test_agent(@account)
  end

  describe '#collect_properties_v2' do
    let(:delegation) do
      @user.create_delegation(
        user_id: @user.id,
        delegatee_id: @delegatee.id,
        start_date: Time.zone.now + 1.day,
        end_date: Time.zone.now + 7.days,
        notes: 'Test notes'
      )
    end

    it 'sets actor with original user information' do
      Current.original_user = @user.id
      delegation.collect_properties_v2
      expect(delegation.instance_variable_get(:@actor)).to be_present
      expect(delegation.instance_variable_get(:@actor).id).to eq(@user.id)
    end

    it 'handles nil original_user gracefully' do
      Current.original_user = nil
      delegation.collect_properties_v2
      expect(delegation.instance_variable_get(:@actor)).to be_present
    end

    it 'sets original_name when technician is found' do
      Current.original_user = @user.id
      delegation.collect_properties_v2
      expect(delegation.instance_variable_get(:@actor).name).to eq(@user.name)
    end
  end
end
