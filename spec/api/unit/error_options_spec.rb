require 'spec_helper'
class ErrorOption
  include(ErrorOptions)
end
RSpec.describe ErrorOptions do
  it "infer data type" do
    expect(ErrorOption.new.infer_data_type(ActionController::Parameters.new)).to(eq("key/value pair"))
    expect(ErrorOption.new.infer_data_type([])).to(eq(Array))
    expect(ErrorOption.new.infer_data_type(ActiveSupport::JSON::Variable.new)).to(eq(String))
    expect(ErrorOption.new.infer_data_type(2.3)).to(eq(Float))
    expect(ErrorOption.new.infer_data_type(true)).to(eq("Boolean"))
    expect(ErrorOption.new.infer_data_type(ActionDispatch::Http::UploadedFile.new(:tempfile => 1))).to(eq("valid file format"))
    expect(ErrorOption.new.infer_data_type(2)).to(eq(Integer))
    expect(ErrorOption.new.infer_data_type(nil)).to(eq("Null"))
    expect(ErrorOption.new.infer_data_type(BigDecimal.new(2, 2))).to(eq("Unidentified Type"))
  end
end
