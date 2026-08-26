# frozen_string_literal: true
require_relative '../../../../spec_helper'
require_relative '../../shared_contract_types_controller_spec'

module Contract
  module Channel
    module Device42
      RSpec.describe ContractTypesController, type: :controller, v2_controller: true do
        routes { Contract::Engine.routes }
        include(::Contract::ApiContractTypesTestHelper)
        include(JsonPattern)
        include(::Cmdb::CmdbTestHelper)

        describe '#index' do
          before do
            setup
            @contract_types = []
            2.times { (@contract_types << create_contract_type) }
          end

          include_examples 'contract_types_index_2xx'
          include_examples 'contract_types_index_feature'
          include_examples 'contract_types_index_pagination'
        end

        after do
          Cmdb::ContractType.all.each_with_index do |contract_type, i|
            contract_type.destroy if contract_type.id == @contract_types[i]&.id
          end
        end
      end
    end
  end
end
