# frozen_string_literal: true

# This class represents a Sidekiq worker responsible for moving data within an S3 bucket using CloudAdapter.
class MoveS3DataWorker < BaseWorker
  sidekiq_options queue: :move_s3_data, retry: 3

  # Perform the S3 data movement operation.
  #
  # @param args [Hash] The arguments hash containing information about the data movement.
  # @option args [String] :new_s3_path The new S3 path where the data should be moved.
  # @option args [String] :old_bucket The name of the old S3 bucket containing the data.
  # @option args [String] :new_bucket The name of the new S3 bucket to which we need to move the data.
  # @option args [String] :old_s3_path The current path of the data within the old S3 bucket.
  # @return [void]
  def perform(args)
    # Gets an S3 object for the destination that the file is going to be copied to.
    source_object = CloudAdapter::Storage.get_object(args[:old_s3_path], args[:old_bucket])
    CloudAdapter::Storage.move(source_object, args[:new_bucket], args[:new_s3_path])
  end
end
