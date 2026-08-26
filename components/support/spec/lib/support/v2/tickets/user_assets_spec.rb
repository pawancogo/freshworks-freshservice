# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/cmdb/spec/helpers/cmdb/asset_association_util_spec_helper.rb')

RSpec.describe Support::V2::Tickets::UserAssets do

  include Cmdb::ProductHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::AssetAssociationUtilSpecHelper

  describe '#call' do
    before(:each) do
      allow_any_instance_of(ActionController::TestRequest).to receive(:uuid).and_return(SecureRandom.uuid)
      @account.make_current
      @agent.make_current
      5.times { create_config_item(user_id: @agent.id, ci_type_id: @account.ci_types.hardware.id) }
    end

    after(:each) do
      User.reset_current
      Account.reset_current_account
    end

    let(:params) { {} }
    let(:request) { ActionController::TestRequest.create(described_class) }

    context 'when asset_association ' do
      it 'should render fields from constant for the assets' do
        user_assets = @agent.config_items.active.order('cmdb_config_items.display_id DESC')
        expected_result = { assets: asset_default_fields_data(user_assets) }
        actual_result = Support::V2::Tickets::UserAssets.new(params, request).call
        expect(expected_result).to eq(actual_result)
      end
    end
  end
end
