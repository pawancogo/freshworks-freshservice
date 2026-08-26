# frozen_string_literal: true
Rails.application.reloader.to_prepare do
SQS = YAML::load_file("#{Rails.root}/config/sqs.yml")[Rails.env].symbolize_keys!
SNS = YAML::load_file("#{Rails.root}/config/sns.yml")[Rails.env]
S3_CONFIG = YAML::load_file("#{Rails.root}/config/s3.yml")[Rails.env].symbolize_keys!
CLOUD_FRONT_CONFIG = YAML::load_file("#{Rails.root}/config/cloud_front.yml")[Rails.env].symbolize_keys!
LAMBDA_CONFIG = YAML.load_file("#{Rails.root}/config/aws_lambda.yml")[Rails.env].symbolize_keys
LAMBDA_FUNCTIONS = LAMBDA_CONFIG[:functions].symbolize_keys
ASPOSE_CONFIG = YAML.load_file("#{Rails.root}/config/aspose.yml")[Rails.env].symbolize_keys!
require_relative '../../../spec/support/s3_helper'
# This retry config requires to aws objects when it we are using instance profile credentials.If there
# are any problem while getting credentials from instance profile this retry will be useful.
# https://github.com/aws/aws-sdk-ruby/issues/1301  https://github.com/aws/aws-sdk-ruby/issues/1774
# Please initilize all the AWS objects after this config update.Then only this change will take effect
# https://docs.aws.amazon.com/sdk-for-ruby/v2/api/Aws/InstanceProfileCredentials.html#initialize-instance_method
# Please do not delete these configs, default config as mentioned in above link works only when we are not using CredentialProviderChain
Aws.config.update(
  instance_profile_credentials_retries: 5, # default is 0
  instance_profile_credentials_timeout: 3  # default is 1, this var is commonly used for both read and open timeout
)

CLOUD_CONFIG = YAML.load_file(File.join(Rails.root, 'config', 'cloud_config.yml'))[Rails.env].deep_symbolize_keys!
CloudAdapter.configure do |config|
  # config[:redis_store] = Redis.new(CLOUD_CONFIG[:redis_store])
  config[:multi_cloud_enabled] = CLOUD_CONFIG[:multi_cloud_enabled]
  config[:default_provider] = CLOUD_CONFIG[:default_provider]
end

begin
  CloudWrapper.init_providers({ storage: ['aws'], sqs: ['aws'], cdn: ['aws'], codecommit: ['aws'], dns: ['aws'], event_notification: ['aws'], lambda: ['aws'] })

  Aws.config.update(region: PodConfig['CURRENT_REGION'])

  #Global SQS client
  $sqs_client = CloudAdapter::Sqs.get_client()

  # Reports etl msgs queue
  $sqs_reports_etl = CloudAdapter::Sqs.new(queue_name: SQS[:reports_etl_msg_queue])

  $sqs_autorefresh = CloudAdapter::Sqs.new(queue_name: SQS[:auto_refresh_alb_queue])
  $sqs_agent_collision = CloudAdapter::Sqs.new(queue_name: SQS[:agent_collision_alb_queue])

  $reports_failed_msgs_queue = CloudAdapter::Sqs.new(queue_name: SQS[:reports_failed_msgs_queue])

  #team huddle message queue
  $collab_agent_update_queue = CloudAdapter::Sqs.new(queue_name: SQS[:collab_agent_update_queue])
  
  $sqs_mailbox = CloudAdapter::Sqs.new(queue_url: SQS[:custom_mailbox_queue_url])
  $custom_mailbox_status = CloudAdapter::Sqs.new(queue_name: SQS[:custom_mailbox_status_check])

  $central_sqs = CloudAdapter::Sqs.new(queue_name: SQS[:central_backup])

  $freshrelease_notification_sqs = CloudAdapter::Sqs.new(queue_name: SQS[:freshrelease_notifications_queue])

  $webhook_job_sqs = CloudAdapter::Sqs.new(queue_name: SQS[:webhook_jobs])

  $sidekiq_backup_slow = CloudAdapter::Sqs.new(queue_name: SQS[:sidekiq_backup_queue_slow])
  $sidekiq_backup_dlq = CloudAdapter::Sqs.new(queue_name: SQS[:sidekiq_backup_queue_dlq])

rescue => e
  puts "SQS connection establishment failed - #{e.message}"
end
S3Helper.enable_s3_stubs if Rails.env.test? # This is added here to support shrine, once we upgrade shrine to 3.0 we can use Shrine::Storage::Memory and move this call in s3_helper.rb
end
