# frozen_string_literal: true
=begin
  This class is responsible for sending the signature request to dropbox
=end
module ESignature
  class DropboxSignService < SignatureService
    include ESignature::DropboxSignConstants

=begin
  send signature request to dropbox
  @return [Hash] signature request response
=end
    def send_signature_request
      ::ESignature::DropboxProxy.new(**proxy_params(type: :post, url: ENDPOINTS[:create_sign], params: construct_signature_params )).call
    end

=begin
  sends reminder to the signers
  @return [Hash] signature request response
=end
    def send_reminder_request
      ::ESignature::DropboxProxy.new(**proxy_params(type: :post, url: "#{ENDPOINTS[:reminder]}/#{meta_data[:sign_request_id]}", params: send_reminder_params)).call
    end

=begin
  cancels the signature request
  @return [Hash] signature request response
=end
    def cancel_signature_request
      ::ESignature::DropboxProxy.new(**proxy_params(type: :post, url: "#{ENDPOINTS[:cancel]}/#{meta_data[:sign_request_id]}", params: {})).call
    end

=begin
  destroy the signature request
  @return [Hash] signature request response
=end
    def destroy_signature_request
      ::ESignature::DropboxProxy.new(**proxy_params(type: :post, url: "#{ENDPOINTS[:destroy]}/#{meta_data[:sign_request_id]}", params: {})).call
    end

=begin
  cancels the download signed file request
  @return [Hash] download signed file response
=end
    def download_file_request
      ::ESignature::DropboxProxy.new(**proxy_params(type: :get, url: "#{ENDPOINTS[:download_file]}/#{meta_data[:sign_request_id]}", params: download_file_params)).call
    end

    private

=begin
  returns the HTTP params for the signature request
  @return [Hash] HTTP params for the signature request
=end
    def proxy_params(type:, url:, params:)
      {
        request_method: type,
        url: url,
        headers: HEADERS,
        body: params,
        handler_type: :dropbox_sign
      }
    end

=begin
  returns the signers details
  @return [Array] signers details
  Example: { "signers": [{ "name": "John Doe", "email": "", "order": "Signer 1" }],
             "test_mode": true, file_urls: ["https://www.dropbox.com/s/1234567890/abc.pdf?dl=0"],
             "allow_decline": true, "expires_at": 121080786
              "form_fields_per_document": [{ "x": 522.6503567787971, "y": 523.8425196850393,
              "width": 138.6340468909276, "height": 29.09940968911479,
              "signer": 0, "page": 1, "document_index": 0, "api_id": "123_456_0",
              "type": "signature", "required": true }]
           }
=end
    def construct_signature_params
      expires_at = SIGNATURE_REQ_EXPIRY.days.from_now.to_i
      expires_at = 1.day.from_now.utc.to_i + 3600  if Account.current.esm_test_esign_expiry_callback?

      meta_data[:email_meta].merge!({
                          signers: get_signers,
                          test_mode: !Rails.env.production?,
                          file_urls: get_attachment_url,
                          allow_decline: true,
                          form_fields_per_document: signature_meta_data,
                          expires_at: expires_at,
                          metadata: {
                            attachment_id: attachment_id,
                            account_id: Account.current.id,
                            requested_item_id: requested_item_id,
                            requested_document_id: req_args[:requested_document_id]
                         }
      })
    end

=begin
  returns the signers details
  @return [Array] signers details
  Example: [{ "x": 522.6503567787971, "y": 523.8425196850393,
              "width": 138.6340468909276, "height": 29.09940968911479,
              "signer": 0, "page": 1, "document_index": 0,
              "api_id": "123_456_0", "type": "signature", "required": true, "metadata": {}]
=end
    def signature_meta_data
      get_sign_positions.each_with_index do |data, index|
        data.merge!({
                      document_index: 0, api_id: "#{requested_item_id}_#{attachment_id}_#{index}",
                      type: 'signature', required: true,
                    })
      end
    end

=begin
  returns reminder params
  @return [Hash] reminder params
=end
    def send_reminder_params
      get_reminder_params
    end

=begin
  returns download signed file params
  @return [Hash] download signed file params
=end
    def download_file_params
      { file_type: 'zip'}
    end
  end
end
