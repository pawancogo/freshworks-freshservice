# frozen_string_literal: true
require 'cloud_wrapper/storage'

module CloudAdapter
  module Storage
    extend self

    def read(path, bucket_name, options = {})
      CloudWrapper::Storage.read(get_cloud_provider, path, bucket_name, options)
    end

    def store(path, file, bucket_name, options = {})
      CloudWrapper::Storage.store(get_cloud_provider, path, file, bucket_name, options)
    end

    def delete(path, bucket_name, options = {})
      CloudWrapper::Storage.delete(get_cloud_provider, path, bucket_name, options)
    end

    def url_for(path, bucket_name, options = {})
      return if path.blank?
      if !Rails.env.development? && options[:action] != :put && CloudAdapter::Cdn.cdn_enabled?(bucket_name)
        CloudWrapper::Cdn.presigned_url(get_cloud_provider, path, CloudAdapter::Cdn.cloud_front_domain(bucket_name), CLOUD_FRONT_CONFIG[:key_pair_id], CLOUD_FRONT_CONFIG[:private_key], options)
      else
        CloudWrapper::Storage.presigned_url(get_cloud_provider, path, bucket_name, options)
      end
    end

    def exists?(path, bucket_name, options = {})
      CloudWrapper::Storage.exists?(get_cloud_provider, path, bucket_name, options)
    end

    def get_object(path, bucket_name, options = {})
      CloudWrapper::Storage.get_object(get_cloud_provider, path, bucket_name, options)
    end

    def copy(object, source_bucket_name, source_file_path, options = {})
      CloudWrapper::Storage.copy(get_cloud_provider, object, source_bucket_name, source_file_path, options)
    end

    def find_with_prefix(prefix, bucket_name, options = {})
      CloudWrapper::Storage.find_with_prefix(get_cloud_provider, prefix, bucket_name, options)
    end

    def get_bucket(bucket_name, options = {})
      CloudWrapper::Storage.get_bucket(get_cloud_provider, bucket_name, options)
    end

    def move(object, target_bucket_name, target_key, options = {})
      CloudWrapper::Storage.move(get_cloud_provider, object, target_bucket_name, target_key, options)
    end

    def download_object_to_disk(path, bucket_name, response_target, options = {})
      CloudWrapper::Storage.download_object_to_disk(get_cloud_provider, path, bucket_name, response_target, options)
    end

    def batch_delete(objects, options = {})
      CloudWrapper::Storage.batch_delete(get_cloud_provider, objects, options)
    end

    # replace with batch_delete_with_prefix from cloud_wrapper once updated to 2.0.1
    def batch_delete_with_prefix(prefix, bucket_name, options = {})
      objects = find_with_prefix(prefix, bucket_name, options)
      batch_delete(objects, options)
    end

    def get_client(region = nil)
      CloudWrapper::Storage.get_client(get_cloud_provider, region)
    end

    private

    def get_cloud_provider
      'aws'
    end
  end
end
