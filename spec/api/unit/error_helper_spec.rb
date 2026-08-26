require 'spec_helper'
RSpec.describe ErrorHelper do
  it "format error" do
    error_array = { "requester_id" => :duplicate_value, "email" => :"has already been taken", "error_field" => :invalid_field }
    @errors = ErrorHelper.format_error(error_array)
    expect(error_array.count).to(eq(@errors.count))
    @errors.each.with_index do |error, i|
      code = (ErrorConstants::API_ERROR_CODES_BY_VALUE[error_array.values[i]] or "invalid_value")
      expect(error.field).to(eq(error_array.keys[i]))
      expect(error.http_code).to(eq((ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[code] or 400)))
      expect(error.message).to(eq(ErrorConstants::ERROR_MESSAGES[error_array.values[i].to_sym]))
      expect(error.code).to(eq(code))
    end
  end
  it "find http error code" do
    errors = []
    [:"can't be blank", :"has already been taken"].each do |value|
      (errors << BadRequestError.new("name", value))
    end
    code = ErrorHelper.find_http_error_code(errors)
    expect(code).to(eq(400))
  end
  it 'constructs error message for private api' do
    error_msg = ErrorHelper.construct_error_message_for_private_api(:mandatory_field_missing, 'Fields missing', [{ mandatory_fields: 'fields missing'}]);
    expect(error_msg[:errors][0][:code]).to eq(:mandatory_field_missing)
    expect(error_msg[:errors][0][:message]).to eq('Fields missing')
    expect(error_msg[:errors][0][:description][:mandatory_fields]).to eq('fields missing')
  end

  describe '.build_error_response' do

    it 'sets h[:meta] to error.meta when error.meta.present?' do
      error_with_meta = BadRequestError.new(:cf_quantity, :invalid_value, { meta: { type: :inline, item_id: 42 } })
      result = ErrorHelper.build_error_response([error_with_meta])
      expect(result.size).to eq(1)
      expect(result[0]).to include(field: :cf_quantity, message: be_present, code: be_present)
      expect(result[0][:meta]).to eq({ type: :inline, item_id: 42 })
    end

    it 'does not add :meta key when error.meta is blank' do
      error_no_meta = BadRequestError.new(:email, :missing_field, {})
      result = ErrorHelper.build_error_response([error_no_meta])
      expect(result[0].keys).to contain_exactly(:field, :message, :code)
      expect(result[0]).not_to have_key(:meta)
    end
  end
end
