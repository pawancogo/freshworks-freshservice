# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.shared_examples 'contract_types_index_2xx' do
  context '2xx' do
    it('with no params') do
      contract_types = Account.current.cmdb_contract_types.order(id: :asc)
      get(:index, controller_params)
      assert_response(200)
      match_json(contract_types_index_pattern(contract_types))
    end

    it('with warranty type') do
      contract_types = Account.current.cmdb_contract_types.order(id: :asc)
      get(:index, controller_params)
      assert_response(200)
      match_json(contract_types_index_pattern(contract_types))
    end
  end
end

RSpec.shared_examples 'contract_types_index_feature' do
  context 'feature' do
    it('contract feature availability') do
      begin
        @account.make_current.features.contract.destroy
        get(:index, controller_params)
        assert_response(403)
      ensure
        @account.make_current.features.contract.create
      end
    end
  end
end

RSpec.shared_examples 'contract_types_index_pagination' do
  context 'pagination' do
    it('with valid params') do
      2.times { (@contract_types << create_contract_type) }
      contract_types = Account.current.cmdb_contract_types.order(id: :asc)
      get(:index, controller_params(per_page: 2, page: 2))
      assert_response(200)
      match_json(contract_types_index_pattern(contract_types[(2..3)]))
    end

    it('with invalid per page param') do
      get(:index, controller_params(per_page: -5, page: 2))
      assert_response(400)
      match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:per_page, 'It should be a Positive Integer less than or equal to 100', code: :invalid_value)]))
    end

    it('with invalid page param') do
      get(:index, controller_params(per_page: 5, page: -2))
      assert_response(400)
      match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:page, 'It should be of type Positive Integer', code: :invalid_value)]))
    end
  end
end
