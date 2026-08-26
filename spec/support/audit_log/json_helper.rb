RSpec::Matchers.define :match_audit_log_payload do
  match do |data|
    schema_path = "#{Dir.pwd}/spec/support/audit_log/schemas/generic_payload.json"
    # Passing strict: true to the validator ensures that validation will fail when an object contains properties not defined in the schema.
    JSON::Validator.validate!(schema_path, data, strict: false)
  end
end

RSpec::Matchers.define :match_audit_log_payload_v2 do
  match do |data|
    schema_path = "#{Dir.pwd}/spec/support/audit_log/schemas/generic_payload_v2.json"
    # Passing strict: true to the validator ensures that validation will fail when an object contains properties not defined in the schema.
    JSON::Validator.validate!(schema_path, data, strict: false)
  end
end