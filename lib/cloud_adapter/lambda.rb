# frozen_string_literal: true
require 'cloud_wrapper/lambda'

module CloudAdapter
  module Lambda
    extend self

    def invoke(params = {}, options = {})
      CloudWrapper.configure_credentials(get_cloud_provider, {access_key_id: LAMBDA_CONFIG[:access_key_id] , secret_access_key: LAMBDA_CONFIG[:secret_access_key]}) if AppConfig[:docker]
      CloudWrapper::Lambda.invoke(get_cloud_provider, params, {region: options[:region] || LAMBDA_CONFIG[:region]})
    end

    private

    def get_cloud_provider
      CloudAdapter.get_cloud_provider(name.demodulize.downcase)
    end
  end
end
