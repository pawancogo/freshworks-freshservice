# frozen_string_literal: true

module Workers
  class TestBedExportWorker < BaseWorker
    sidekiq_options queue: :im_clone_data, retry: 3
    def perform(args)
      uniq_job_id = args[:uniq_job_id]
      Rails.logger.tagged("[TestBedExport] [#{uniq_job_id}]") do
        account_ids = args[:account_ids]
        import_api_info = args[:import_api_info].deep_symbolize_keys

        account_ids.each do |account_id|
          next if BaseRedis.sismember?(uniq_job_id, account_id)
          Sharding.select_shard_of(account_id) do
            begin
              Account.fetch_by_id(account_id).make_current
              ActsAsTenant.current_tenant = Account.current

              config_set = MigrationService::TestBed::ExportManager.new.export
              Rails.logger.info("config_set: #{config_set.inspect}")

              remote_zip_file_path = "#{config_set.export_path}/data.tar.gz"
              s3_object_data = CloudAdapter::Storage.get_object(remote_zip_file_path, S3_CONFIG[:bucket])
              presigned_url_for_data = s3_object_data.presigned_url(:get, expires_in: 5.hours.to_i)

              index_csv_path = "#{config_set.export_path}/index.csv"
              s3_object_index = CloudAdapter::Storage.get_object(index_csv_path, S3_CONFIG[:bucket])
              presigned_url_for_index = s3_object_index.presigned_url(:get, expires_in: 5.hours.to_i)

              config_set_info = {
                source_account_id: Account.current.id,
                config_set_name: config_set.name,
                config_set_description: config_set.description,
                config_set_path: config_set.export_path,
                export_config_set_id: config_set.id,
                operation_context: config_set.operation_context,
              }

              co_api_names = Account.current.business_objects.collect(&:api_name)
              presigned_url_for_co = MigrationService::TestBed::CoRecordsExporter.new({
                source_account_id: account_id,
                target_account_id: account_id
              }).execute(co_api_names)

              test_bed_export_info = {
                config_set_info: config_set_info,
                presigned_url_for_data: presigned_url_for_data,
                presigned_url_for_index: presigned_url_for_index,
                remote_zip_file_path: remote_zip_file_path,
                index_csv_path: index_csv_path,
                account_name: Account.current.name,
                single_workspace_mode: Account.current.account_additional_settings_from_cache.additional_settings[:single_workspace_mode],
                time_zone: Account.current.time_zone,
                locale: Account.current.language,
                source_account_id: Account.current.id,
                presigned_url_for_co: presigned_url_for_co
              }

              test_bed_importer_api(test_bed_export_info, import_api_info, uniq_job_id)
              BaseRedis.sadd(uniq_job_id, account_id)
            rescue => ex
              MigrationService::AccountService.log("ex.message: #{ex.message}")
              MigrationService::AccountService.log("ex.backtrace: #{ex.backtrace}")
            ensure
              Account.reset_current
              ActsAsTenant.current_tenant = nil
            end
          end
        end
      end
    end

    def test_bed_importer_api(test_bed_export_info, import_api_info, uniq_job_id)
      uri = URI("#{import_api_info[:domain]}/account_tools/test_bed_importer?callFrom=API")

      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = true if uri.scheme == 'https'
      request = Net::HTTP::Post.new(uri)

      request['Authorization'] = "Basic #{import_api_info[:encoded_token]}"
      request['Content-Type'] = 'application/json'

      request.body = {
        test_bed_export_info: test_bed_export_info,
        uniq_job_id: uniq_job_id,
        pod_info: import_api_info[:pod_info]
      }.to_json

      response = http.request(request)

      result = {
        code: response.code.to_i,
        body: response.body,
        headers: response.to_hash
      }
      Rails.logger.info("result: #{result.inspect}")
      result
    end
  end
end
