# frozen_string_literal: true
require 'open3'
require 'json'

if (Rails.env.development? || Rails.env.test?) && ENV['FETCH_DEV_SECRETS']
  Rails.logger.info('called fetch_dev_secrets')
  # Define the path to the secrets utility
  secrets_util_path = File.expand_path('~/fw-secrets-util')

  # Check if the secrets utility exists
  unless File.exist?(secrets_util_path)
    Rails.logger.info('Secret util does not exist.')
    Rails.logger.info('Downloading from S3, Please wait ..')
    # Download the secrets utility from S3
    system("aws s3 cp s3://fs-attachment-test/fwss/fw-secrets-util #{secrets_util_path}")

    # Make it executable
    system("chmod +x #{secrets_util_path}")
  else
    Rails.logger.info('Secret util present already, skipping download.')
  end

  Rails.logger.info('Fetching secret from FWSS ...')

  # Fetch the secret using the secrets utility
  command = "#{secrets_util_path} get secret freshservice-developer/dev-environment-secrets --region=us-east-1 --tenant freshservice-developer --environment=staging --assume-role arn:aws:iam::442227716440:role/fwss-secret-reader-freshservice"
  stdout, stderr, status = Open3.capture3(command)
  if status.success?
    DEV_SECRETS = JSON.parse(stdout.strip)['freshservice-developer']['dev-environment-secrets']
    # Set each key-value pair from DEV_SECRETS as environment variables
    DEV_SECRETS.each do |key, value|
      ENV[key.to_s.upcase] = value.to_s
      Rails.logger.info("Setting Environment value for the #{key} :: #{value}")
    end
  else
    Rails.logger.error("Error fetching secret: #{stderr}")
  end
end
