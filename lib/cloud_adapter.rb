# frozen_string_literal: true
module CloudAdapter
  extend self
  DEFAULT_BASE_KEY = "ca"

  mattr_accessor :configuration do
    {}
  end

  def get_cloud_provider(service)
    configuration[:default_provider]
    # Un-comment below section when we actually enable multi cloud for the application and remove above line
    # Current::CloudProvider.get_provider_config(service) do
    #   Along with below condition, we can include a account level flag also for multi cloud enabled, so we can check specifically
    #   if this tenant also has multi cloud enabled, before proceeding to fetch. This can be included when application uses multi cloud.
    #   if configuration[:multi_cloud_enabled]
    #     tenant_id = defined?(Account) ? Account.current&.id : nil
    #     if tenant_id
    #       tenant_provider, service_tenant_provider = configuration[:redis_store].pipelined do |redis_conn|
    #         redis_conn.get "#{DEFAULT_BASE_KEY}:#{tenant_id}"
    #         redis_conn.get "#{DEFAULT_BASE_KEY}:#{tenant_id}:#{service}"
    #       end
    #       service_tenant_provider || tenant_provider || configuration[:service_provider][service.to_sym] || configuration[:default_provider]
    #     else
    #       configuration[:service_provider][service.to_sym] || configuration[:default_provider]
    #     end
    #   else
    #     configuration[:default_provider]
    #   end
    # end
  end

  def configure
    yield configuration if block_given?
  end

  # CloudAdapter.configure_provider("aws") - AWS is default provider
  # CloudAdapter.configure_provider("gcp", 1) - GCP is used for account ID 1 alone
  # CloudAdapter.configure_provider("aws", 1, "storage") - AWS is used for account ID 1's storage service requests

  def configure_provider(provider, tenant_id, service = nil)
    raise Exception.new "Multi cloud flag not enabled for this application, see cloud_config.yml" unless configuration[:multi_cloud_enabled]
    key = "#{DEFAULT_BASE_KEY}:#{tenant_id}"
    key = "#{key}:#{service}" if service
    configuration[:redis_store].set(key, provider)
  end
end
