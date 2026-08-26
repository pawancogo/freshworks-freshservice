# frozen_string_literal: true

require 'workflow_service/engine'

module WorkflowService
  WAAS_MGMT_CONFIG = YAML.load_file(Engine.root.join('config', 'workflow_service_management.yml'))[Rails.env]
  PRIVATE_KEY = OpenSSL::PKey::RSA.new(File.read('config/cert/iam-private.pem'))
end
