# frozen_string_literal: true
module Export::Project::S3Util
  S3_BUCKET = S3_CONFIG[:temp_bucket]
  def export(key, file)
    begin
      delete(key) # delete file if it's present
    rescue => e
      Rails.logger.info("#{e.inspect} ::: No file exists in bucket, proceeding with pushing the file")
    end
    response = CloudAdapter::Storage.store(key, IO.read(file), S3_BUCKET, {acl: 'bucket-owner-full-control'})
    response
  end

  def import(file_key, destination_file = nil)
    response = CloudAdapter::Storage.read(file_key, S3_BUCKET)
    if destination_file.present?
      File.open(destination_file, 'wb') do |file|
        file.puts(response.body.read)
      end
    else
      response
    end
  end

  def delete(file_key)
    response = CloudAdapter::Storage.delete(file_key, S3_BUCKET)
    response
  end

  def file_url(file_key)
    response = CloudAdapter::Storage.get_object(file_key, S3_BUCKET).public_url()
    response
  end
end
