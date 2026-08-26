['roles_helper.rb'].each { |file| require "#{Rails.root}/spec/support/#{file}" }
module RolesTestHelper
  include RolesHelper
  DATE_REGEX = %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$}
  # Patterns
  def role_pattern(expected_output = {}, role)
    role_hash = {}
    role_hash.tap do |result|
      result[:id] = expected_output.key?(:id) ? nil : Integer
      result[:name] = expected_output[:name] || role.name
      result[:description] = expected_output[:description] || role.description
      result[:default] = expected_output[:default] || role.default?
      result[:created_at] = expected_output.key?(:created_at) ? expected_output[:created_at] : DATE_REGEX
      result[:updated_at] = expected_output.key?(:updated_at) ? expected_output[:updated_at] : DATE_REGEX
      result[:privileges] = expected_output[:privileges] || (role.abilities + role.report_abilities) if Current.private_api?
      result[:role_type] = expected_output[:role_type] || role.role_type
    end
    { role: role_hash }
  end
end
