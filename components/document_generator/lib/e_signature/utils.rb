# frozen_string_literal: true

module ESignature
  module Utils
    def handle_signature_request
      unpublished_requested_document = @requested_item.requested_documents.active.unpublished.last
      if unpublished_requested_document.document_template.native_provider?
        process_native_signature_request(unpublished_requested_document)
      else
        process_marketplace_signature_request(unpublished_requested_document)
      end
    end

    def process_native_signature_request(requested_document)
      delete_already_signed_document
      deduplicate_signature_meta
      @response = ESignature.const_get(ESignature::SignatureService.e_signature_provider).new(esign_req_args).send_signature_request
      if @response.success?
        Metering::Helper.metering_method(:e_signature, :e_signature_increment_count)
        BaseRedis.remove_key(esign_code)
        requested_document.update(
          signature_request_id: @response.body['signature_request']['signature_request_id'],
          status: :signature_awaiting,
          esign_app_id: ::DocTemplate::Constants::NATIVE_APP_ID
        )
        post_persist
      else
        signature_request_failed
        # :nocov:
        Rails.logger.error("SIGNATURE-REQUESTER-FAILED Exception Raised While Requesting Signature account_id:#{Account.current.id} requested_item_id:#{esign_req_args[:requested_item_id]} error:#{@response.body.inspect}")
        # :nocov:
      end
    end

    def process_marketplace_signature_request(requested_document)
      Rails.logger.tagged('MARKETPLACE-SIGNATURE-REQUESTER', Account.current.id) do
        sign_service = ESignature::MarketplaceSignService.new(
          requested_document: requested_document
        )
        sign_service.handle_signature_initiation
      end
    end

    # Handled this for regenerate doc via workflow
    # check if this is still required after regen?
    def delete_already_signed_document
      @requested_item.signature_requests.update_all(deleted: true)
    end

    def deduplicate_signature_meta
      return unless esign_req_args.dig(:meta_data, :signature_meta).is_a?(Array)
      esign_req_args[:meta_data][:signature_meta].uniq! { |signer| signer[:email_address] }
    end

    def post_persist
      sign_request = @response.body['signature_request']
      meta_data = @response.body['signature_request']['metadata'].slice('requested_item_id')
      signature_request_hash = SignatureRequest.where(sign_request_id: sign_request['signature_request_id']).map { |sr| [sr[:signature_id], sr] }.to_h
      signature_requests = sign_request['signatures'].map do |signature|
        signature['meta_info'] = signature.slice('last_viewed_at', 'last_reminded_at')
        signature['meta_info'].merge!({ 'order' => signature['order'] })
        signature.slice!('signature_id', 'signer_email_address', 'status_code', 'meta_info', 'signer_name')
        signature.merge!(meta_data)
        signature['sign_request_id'] = sign_request['signature_request_id']
        signature_id = signature['signature_id']
        signature_request = signature_request_hash.key?(signature_id) ? signature_request_hash[signature_id] : SignatureRequest.new
        signature_request.assign_attributes(signature)
        signature_request.save
        signature_request
      end
      return unless Account.current.features_included?(:esign_usage)
      catalog_req_item = signature_requests.first.requested_item
      signature_usage = SignatureUsage.find_or_initialize_by(sign_request_id: sign_request['signature_request_id'])
      signature_usage.assign_attributes(sign_request_id: sign_request['signature_request_id'], ticket_id: catalog_req_item.service_request_id, status: :pending, workspace_id: catalog_req_item.service_request.workspace_id, requested_item_id: catalog_req_item.id)
      signature_usage.save
    end

    def esign_code
      @eisgn_code ||= ESignature::Utils.esign_code(@requested_item)
    end

    def self.esign_code(requested_item)
      Redis::RedisKeys.multi_key(:e_signature_status, Account.current.id, requested_item.id)
    end

    [:pending, :failed].each do |status|
      define_method("signature_request_#{status}") do
        BaseRedis.set_key_and_expiry(esign_code, { status: status }.to_json) if esign_code.present?
      end
    end
  end
end
