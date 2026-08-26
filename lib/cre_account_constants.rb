# frozen_string_literal: true
# Account IDs are loaded from S3 for easy updates without deployment
module CreAccountConstants
  S3_KEY = 'cre/cre_account_ids.json'
  S3_BUCKET = S3_CONFIG[:common_us_bucket]

  class << self
    def account_ids
      @account_ids ||= load_from_s3
    end

    private

    def load_from_s3
      s3_content = CloudAdapter::Storage.read(
        S3_KEY,
        S3_BUCKET,
        { region: PodConfig['GLOBAL_REGION'] }
      )

      data = JSON.parse(s3_content)
      account_ids = data['account_ids']
      account_ids.map(&:to_i)
    rescue => e
      Rails.logger.error("Error loading CRE account IDs from S3: #{e.message}")
      raise e
    end
  end
end
