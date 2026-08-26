# frozen_string_literal: true

module DocumentGenerator
  module Utils
    def invoke_lambda
      newrelic_begin_rescue do
        response = CloudAdapter::Lambda.invoke({payload: lambda_payload.to_json, function_name: LAMBDA_CONFIG[:functions]['file_converter'], invocation_type: 'RequestResponse'}, {region: PodConfig['CURRENT_REGION']})
        parsed_response = JSON.parse(response.payload.string)
        Rails.logger.info("Document Generator Response for preview_code:: #{preview_code} status_code:: #{response.status_code}, exception_msg:: #{parsed_response}")
        @file_content = (response.status_code == 200) ? parsed_response['fileBytes'] : ''
      end
    end

    private

    # DOCX_PUBLIC_KEY DOCX_PRIVATE_KEY is added to test aspose api as prod key is needed for huge page or complex conversions
    def lambda_payload
      {
        convertTo: generator_type,
        convertFrom: 'docx',
        bucketName: attachment.content.bucket_name,
        s3Region: S3_CONFIG[:region],
        inputFilePath: att_s3_path,
        asposePubKey: BaseRedis.get_key(Redis::RedisKeys::DOCX_PUBLIC_KEY) || DocumentGenerator::Constants::PUBLIC_KEY,
        asposePrivateKey: BaseRedis.get_key(Redis::RedisKeys::DOCX_PRIVATE_KEY) || DocumentGenerator::Constants::PRIVATE_KEY
      }
    end
  end
end
