# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe DevopsPlatform::ListAssociatedEntityValidation do

  it 'returns invalid when per_page exceeds 30' do
    response = described_class.new({per_page: 40, entity_id: rand(1..100), page: -1 })
    expect(response).not_to be_valid
    expect(response.errors).to be_of_kind(:per_page, :per_page_invalid)
    expect(response.errors).to be_of_kind(:page, :datatype_mismatch)
  end

  it 'return valid when all request params are valid' do
    response = described_class.new({per_page: 30, entity_id: rand(1..100), page: 1 })
    expect(response).to be_valid
  end
end
