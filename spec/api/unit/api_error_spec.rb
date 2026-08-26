require 'spec_helper'
RSpec.describe BaseError do
  it "base error" do
    base_error = BaseError.new(ErrorConstants::API_ERROR_CODES.first[1][0].to_sym)
    expect(base_error.message).to(eq(ErrorConstants::ERROR_MESSAGES[ErrorConstants::API_ERROR_CODES.first[1][0].to_sym]))
  end
  it "bad request" do
    base_error = BadRequestError.new("name", ErrorConstants::API_ERROR_CODES.to_a.second[1][0].to_sym)
    code = ErrorConstants::API_ERROR_CODES.to_a.second[0]
    expect(base_error.code).to(eq(code))
    expect(base_error.message).to(eq(ErrorConstants::ERROR_MESSAGES[ErrorConstants::API_ERROR_CODES.to_a.second[1][0].to_sym]))
    expect(base_error.http_code).to(eq(ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[code]))
    expect(base_error.field).to(eq("name"))
  end
  it "request error without params" do
    base_error = RequestError.new(:access_denied)
    expect(base_error.message).to(eq(ErrorConstants::ERROR_MESSAGES[:access_denied]))
    expect(base_error.code).to(eq("access_denied"))
  end
  it "request error with params" do
    base_error = RequestError.new(:require_feature, :feature => "ServiceCatalog")
    expect(base_error.message).to(eq((ErrorConstants::ERROR_MESSAGES[:require_feature] % { :feature => "ServiceCatalog" })))
    expect(base_error.code).to(eq("require_feature"))
  end
end
