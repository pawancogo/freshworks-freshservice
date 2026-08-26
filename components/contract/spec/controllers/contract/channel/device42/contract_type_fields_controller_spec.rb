# frozen_string_literal: true
require_relative '../../../../spec_helper'
require_relative '../../shared_contract_type_fields_controller_spec'

module Contract
  module Channel
    module Device42
      RSpec.describe ContractTypeFieldsController, type: :controller, v2_controller: true do
        routes { Contract::Engine.routes }
        include(::Contract::ApiContractTypeFieldsTestHelper)
        include(JsonPattern)
        include(Cmdb::CmdbTestHelper)

        describe '#fields' do
          before do
            setup
          end

          include_examples 'contract_type_fields_2xx', true
          include_examples 'contract_type_fields_pagination'
          include_examples 'contract_type_fields_feature'

          after do
            Cmdb::ContractTypeField.all.each { |field| field.destroy }
          end
        end
      end
    end
  end
end
