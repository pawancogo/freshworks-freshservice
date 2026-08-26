# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::DelegationBlueprint, type: :blueprint do
  include UsersHelper

  before do
    @account.make_current
    @user = add_test_agent(@account)
    @delegatee = add_test_agent(@account)
    @delegation = @user.create_delegation(
      user_id: @user.id,
      delegatee_id: @delegatee.id,
      start_date: Time.zone.now + 1.day,
      end_date: Time.zone.now + 7.days,
      notes: 'Test delegation notes'
    )
  end

  describe '#central_skeleton' do
    it 'renders user_name from associated user' do
      json = described_class.render_as_json(@delegation, view: :central_skeleton)
      expect(json['user_name']).to eq(@user.name)
    end

    it 'renders user_name as nil when user is nil' do
      allow(@delegation).to receive(:user).and_return(nil)
      json = described_class.render_as_json(@delegation, view: :central_skeleton)
      expect(json['user_name']).to be_nil
    end

    it 'renders delegatee_name from associated delegatee' do
      json = described_class.render_as_json(@delegation, view: :central_skeleton)
      expect(json['delegatee_name']).to eq(@delegatee.name)
    end

    it 'renders has_end_date as true when end_date present' do
      json = described_class.render_as_json(@delegation, view: :central_skeleton)
      expect(json['has_end_date']).to eq('true')
    end

    it 'renders has_end_date as false when end_date nil' do
      @delegation.update(end_date: nil)
      json = described_class.render_as_json(@delegation, view: :central_skeleton)
      expect(json['has_end_date']).to eq('false')
    end
  end

  describe '#support' do
    it 'renders support view fields' do
      json = described_class.render_as_json(@delegation, view: :support)
      expect(json.keys).to include('start_date', 'end_date', 'notes', 'delegatee')
      expect(json['delegatee']).to be_present
    end
  end
end
