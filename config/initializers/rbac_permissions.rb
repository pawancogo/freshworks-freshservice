# frozen_string_literal: true

Rails.application.config.after_initialize do
  # Load and compile permission adjacency once at boot time
  Rbac::PermissionRegistry.initialize!
rescue => e
  Rails.logger.error "Failed to initialize RBAC permissions: #{e.message}"
  raise e if Rails.env.development? || Rails.env.test?
end
