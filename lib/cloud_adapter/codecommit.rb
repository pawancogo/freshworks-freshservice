# frozen_string_literal: true
require 'cloud_wrapper/codecommit'

module CloudAdapter
  module Codecommit
    extend self

    def delete_branch(params = {})
      CloudWrapper::Codecommit.delete_branch(get_cloud_provider, params, {region: S3_CONFIG[:region]})
    end

    private

    def get_cloud_provider
      CloudAdapter.get_cloud_provider(name.demodulize.downcase)
    end
  end
end
