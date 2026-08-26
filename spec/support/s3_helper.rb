# frozen_string_literal: true
module S3Helper
	def stub_s3_writes
    allow(CloudAdapter::Storage).to receive(:write).and_return(true)
    allow(CloudAdapter::Storage).to receive(:delete).and_return(true)
	end
  def self.enable_s3_stubs
    $s3_buckets = Hash.new { |hash, key| hash[key] = {} }

    Aws.config[:s3] = {
      stub_responses: {
        list_buckets: -> (_) {
          { buckets: $s3_buckets.keys.map { |name| { name: name } } }
        },
        put_object: -> (context) {
          bucket = context.params[:bucket]
          key = context.params[:key]
          body = context.params[:body]
          body_content = body.respond_to?(:read) ? body.read : body
          $s3_buckets[bucket] unless $s3_buckets.key?(bucket)
          $s3_buckets[bucket][key] = {
            body: body_content,
            etag: 'etag-value',
            version_id: 'version-id'
          }
          { etag: 'etag-value', version_id: 'version-id' }
        },
        get_object: -> (context) {
          bucket = context.params[:bucket]
          key = context.params[:key]
          obj = $s3_buckets.key?(bucket) && $s3_buckets[bucket][key]
          raise Aws::S3::Errors::NoSuchKey.new(context, 'The specified key does not exist') unless obj # rubocop:disable all
          {
            body: obj[:body],
            content_type: 'text/plain',
            metadata: { 'key' => 'value' }
          }
        },
        delete_object: -> (context) {
          bucket = context.params[:bucket]
          key = context.params[:key]
          $s3_buckets[bucket].delete(key) if $s3_buckets.key?(bucket)
          {}
        },
        head_object: -> (context) {
          bucket = context.params[:bucket]
          key = context.params[:key]
          obj = $s3_buckets.key?(bucket) && $s3_buckets[bucket][key]
          if obj
            {
              content_length: obj[:body].bytesize,
              content_type: 'text/plain',
              metadata: { 'key' => 'value' }
            }
          else
            { status_code: 404, headers: {}, body: '' }
          end
        }
      }
    }
    # Setting aws client pool to empty which will apply above config while creating new s3 client
    CloudWrapper::Aws::Storage.client_pool = {}
  end

  def self.disable_s3_stubs
    Aws.config[:s3] = {}
    # Setting aws client pool to empty which will apply above config while creating new s3 client
    CloudWrapper::Aws::Storage.client_pool = {}
  end
end
