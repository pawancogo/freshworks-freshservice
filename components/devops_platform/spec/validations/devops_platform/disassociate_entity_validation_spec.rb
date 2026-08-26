# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe DevopsPlatform::DisassociateEntityValidation do

  it 'returns invalid when disassociate_id is not in numeric format' do
    response = described_class.new( { entity_id: -1, associate_type: 'pull_request', disassociate_ids: 'one' } )
    expect(response).not_to be_valid
    expect(response.errors).to be_of_kind(:disassociate_ids, :datatype_mismatch)
  end

  it 'returns valid' do
    response = described_class.new( { entity_id: rand(1..100), entity_type: 'pull_request', disassociate_ids: Array.new(3) { rand(1..100) } } )
    expect(response).to be_valid
  end
end
