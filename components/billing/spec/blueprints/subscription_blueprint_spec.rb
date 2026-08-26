# frozen_string_literal: true

require 'spec_helper'

RSpec.describe SubscriptionBlueprint do

  describe 'JSON render' do
    it 'should render with fr_account_id and bundle_id' do
      json = SubscriptionBlueprint.render_as_hash(@account.subscription, { view: :associated_skeleton })
      (json.keys).should include(:fr_account_id, :bundle_id)
    end
  end
end
