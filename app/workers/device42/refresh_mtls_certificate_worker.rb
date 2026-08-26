# frozen_string_literal: true
module Device42
  class RefreshMtlsCertificateWorker < BaseWorker
    sidekiq_options queue: :random_jobs
    include Cmdb::Device42Constants

    def perform(args)
      Rails.logger.info('Current D42 certificate is valid') and return if validity_exists?
      begin
        response_hsh = Cmdb::Device42::Device42ApiService.new({ action: 'certgen', request_body: {} }).call
        store_in_s3(response_hsh)
      rescue => e
        Rails.logger.error("Error while communicating to D42 while rotating certificates | Message: #{e.message}")
      end
    end

    private

    def store_in_s3(response_hsh)
      begin
        CloudAdapter::Storage.store(certificate_path, response_hsh[:body]['signed'], CERTIFICATE_BUCKET_NAME, { region: PodConfig['GLOBAL_REGION'] })
        CloudAdapter::Storage.store(certificate_private_key_path, response_hsh[:body]['private'],  CERTIFICATE_BUCKET_NAME, { region: PodConfig['GLOBAL_REGION'] })
        Rails.logger.info("D42 mTLS certificates rotated successfully at #{DateTime.now}")
      rescue => e
        Rails.logger.error("Error occurred while storing d42 certificate in S3 | Error: #{e} | Trace: #{e.backtrace.take(10)}")
      end
    end

    def certificate_path
      "#{CERTIFICATE_PATH}/#{CommonConstants::POD_NAME_REGION_MAP[PodConfig['CURRENT_POD']]}/#{CERTIFICATE_FILE_NAME}"
    end

    def certificate_private_key_path
      "#{CERTIFICATE_PATH}/#{CommonConstants::POD_NAME_REGION_MAP[PodConfig['CURRENT_POD']]}/#{CERTIFICATE_PRIVATE_KEY_FILE_NAME}"
    end

    def validity_exists?
      certificate = CloudAdapter::Storage.read(certificate_path, CERTIFICATE_BUCKET_NAME, { region: PodConfig['GLOBAL_REGION'] })
      decrypted_certificate = OpenSSL::X509::Certificate.new(certificate)
      decrypted_certificate.not_after > Time.now.utc + 14.days # checking if certificate is valid for the next 14 days with 7 day once interval
    end
  end
end
