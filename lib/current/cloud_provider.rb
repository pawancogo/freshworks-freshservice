# frozen_string_literal: true
class Current
  class CloudProvider
    def self.get_provider_config(service, &block)
      # In some cases in our initializer and specs, before Account model and BelongsToAccount
      # are loaded, we're making calls to cloud provider SDK and hence Account.current will fail
      # To handle that, below we're checking if Account is defined and only then load Account.current.id
      # will be called from CloudAdapter module when multi cloud setting is enabled.
      key = defined?(Account) ? "#{service}_#{Account.current&.id}".to_sym : service.to_sym
      RequestStore[key] ||= yield
    end
  end
end
