# frozen_string_literal: true
require_relative '../../spec_helper'

describe Cmdb::NestedField do
  include Cmdb::CmdbTestHelper

  describe '#api name case' do

    context 'api name case - format_api_name' do
      it 'should return the format of api name for cmdb nested field' do
        asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:support_service]).id
        custom_field = create_nested_custom_field(:ci_type_id => asset_type_id)
        nested_field = custom_field.nested_fields.reload.first
        expect(nested_field.safe_send(:format_api_name)).to_not(be_nil)
        allow_any_instance_of(Cmdb::NestedField).to(receive(:ci_type_field).and_return(nil))
        expect(nested_field.safe_send(:format_api_name)).to_not(be_nil)
      end
    end
  end
end
