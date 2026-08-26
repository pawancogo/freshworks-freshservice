require 'spec_helper'
RSpec.describe BadRequestError do
  it "missing field code" do
    missing_field_messages = { :missing_field => ({}), :not_included => ({ :code => :missing_field, :list => "2,3" }), :datatype_mismatch => ({ :code => :missing_field, :expected_data_type => (String) }), :invalid_format => ({ :code => :missing_field, :accepted => :test }) }
    missing_field_messages.each do |message, params|
      test = BadRequestError.new("attribute", message, params)
      expect(test.code.to_s).to(eq("missing_field"))
      expect(test.http_code).to(eq(400))
      expect(test.field).to(eq("attribute"))
    end
  end
  it "duplicate code" do
    duplicate_code_messages = [:"has already been taken", :"already exists in the selected category", :"Email has already been taken"]
    duplicate_code_messages.each do |message|
      test = BadRequestError.new("attribute", message)
      expect(test.code.to_s).to(eq("duplicate_value"))
      expect(test.http_code).to(eq(409))
      expect(test.field).to(eq("attribute"))
    end
  end
  it "invalid value code" do
    invalid_code_messages = { :"can't be blank" => ({}), :junk_message => ({}), :"is not included in the list" => ({ :list => "1,2" }), :invalid_user => ({ :id => 1, :name => "name" }) }
    invalid_code_messages.each do |message, params|
      test = BadRequestError.new("attribute", message, params)
      expect(test.code.to_s).to(eq("invalid_value"))
      expect(test.http_code).to(eq(400))
      expect(test.field).to(eq("attribute"))
    end
  end
  it "invalid size code" do
    invalid_size_messages = { :invalid_size => ({ :max_size => 78, :current_size => 79 }) }
    invalid_size_messages.each do |message, params|
      test = BadRequestError.new("attribute", message, params)
      expect(test.code.to_s).to(eq("invalid_size"))
      expect(test.http_code).to(eq(400))
      expect(test.field).to(eq("attribute"))
    end
  end
  it "nested field error" do
    test = BadRequestError.new("attribute", :missing_field, :nested_field => "nested_field")
    expect(test.code.to_s).to(eq("missing_field"))
    expect(test.http_code).to(eq(400))
    expect(test.field).to(eq("attribute"))
    expect(test.nested_field).to(eq("nested_field"))
  end

  describe '@meta from placeholders' do
    it 'sets @meta to placeholders[:meta] when meta is present' do
      test = BadRequestError.new('cf_quantity', :invalid_value, { meta: { type: :inline, item_id: 42 } })
      expect(test.meta).to eq({ type: :inline, item_id: 42 })
    end

    it 'leaves @meta as nil when placeholders[:meta] is nil' do
      test = BadRequestError.new('attribute', :invalid_value, {})
      expect(test.meta).to be_nil
    end

    it 'leaves @meta as nil when placeholders[:meta] is blank' do
      test = BadRequestError.new('attribute', :invalid_value, { meta: '' })
      expect(test.meta).to be_nil
    end

    it 'uses attribute-scoped params when params_hash key matches attribute' do
      test = BadRequestError.new(:cf_quantity, :invalid_value, { cf_quantity: { meta: { item_id: 10 } } })
      expect(test.meta).to eq({ item_id: 10 })
    end
  end
end
