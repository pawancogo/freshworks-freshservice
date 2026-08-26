# frozen_string_literal: true
require_relative('../../spec_helper')

RSpec.shared_examples 'index action specs' do
  context('index endpoint') do
    it('index') do
      get(:index, controller_params)
      assert_response(200)
    end

    it('index to list asset types') do
      asset_types = @account.ci_types.order('ref_id').limit(5)
      get(:index, controller_params(per_page: 5))
      assert_response(200)
      match_json(asset_type_index_pattern(asset_types))
    end
  end
end
