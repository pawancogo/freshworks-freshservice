# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Catalog::LoanedAssetHelper do
  let(:controller_class) do
    Class.new(ActionController::API) do
      include Catalog::LoanedAssetHelper
    end
  end
  let(:controller_instance) { controller_class.new }

  before do
    @account = Account.current
    @config_items = @account.config_items
  end

  context 'when skip_asset_permission_check is true' do
    let(:cond_hash) do
      {
        location_id: 1,
        product_id: 123,
        ci_type_id: 1,
        skip_asset_permission_check: true
      }
    end

    it 'returns the correct assets' do
      allow(@config_items).to receive_message_chain(:active, :loaner, :joins, :where).and_return([1, 2, 3])
      result = controller_instance.asset_scope(cond_hash)
      expect(@config_items).not_to receive(:permissible)
      expect(result).to eq([1, 2, 3])
    end
  end
end
