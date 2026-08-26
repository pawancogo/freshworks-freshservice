# frozen_string_literal: true
=begin
  This class is responsible for destroying signature requests from esign provider.
=end
module ESignature
  class SignatureDestroyRequester < BaseWorker
    sidekiq_options queue: :document_generator
    attr_reader :sign_request_ids, :action, :retry_count, :succeeded_sign_request_ids, :failed_sign_request_ids

=begin
  @param [String] :action => possible_values 'destroy'/ 'cancel'
  @param [Array] :sign_request_ids => [], [1,2,3,3]
  This method performs:
   1. determines the signature operation based on action param
   2. retries the signature deletion
=end
    def perform(args)
      @sign_request_ids = args[:sign_request_ids].uniq
      @action = args[:action]
      @retry_count = args[:retry_count].to_i
      send("handle_signature_#{@action}")
      retry_signature_destroy
    rescue => e
      Result::ErrorHandler.call(e, context: "SIGNATURE-REQUESTER-DESTROYER account_id:#{Account.current.id}")
    end

=begin
  @param [Hash] :args
  This method performs
  - destroy the esign requests from esign provider, doesn't delete esign req from our DB
=end
    def handle_signature_destroy
      @succeeded_sign_request_ids, @failed_sign_request_ids = [], []
      sign_request_ids.each do |sign_request_id|
        response = ESignature.const_get(ESignature::SignatureService.e_signature_provider).new({ meta_data: { sign_request_id: sign_request_id } }).send(signature_action)
        if response.success?
          succeeded_sign_request_ids << sign_request_id
        else
          Rails.logger.tagged('SIGNATURE-REQUESTER-DESTROYER') { Rails.logger.error("account_id:#{Account.current.id} sign_request_id:#{sign_request_id} - #{response.body.inspect}") }
          failed_sign_request_ids << sign_request_id
        end
      end
    end

=begin
  @param [Hash] :args
  This method performs
  - cancel the esign requests from esign provider, delete esign req from our DB
=end
    def handle_signature_cancel
      @sign_request_ids = Catalog::RequestedDocument.where(signature_request_id: @sign_request_ids, status: :signature_awaiting).distinct.pluck(:signature_request_id)
      handle_signature_destroy
      raise Result::Error.new(code: :sign_request_id_not_found) if succeeded_sign_request_ids.blank?
      Account.current.signature_requests.where(sign_request_id: succeeded_sign_request_ids).update_all(deleted: true)
      Account.current.signature_usage.where(sign_request_id: succeeded_sign_request_ids).update(status: :cancelled)
    end

=begin
  @param [String] :action => possible_values 'destroy'/ 'cancel'
  This method determines the signature action bpossible values 'destroy'/ 'cancel'ased on the param passed
=end
    def signature_action
      :"#{action}_signature_request"
    end

=begin
  @param [String] :action => possible_values 'destroy'/ 'cancel'
  @param [Array] :failed_sign_request_ids => [], [1,2]
  This method req enqueue the signature destroy worker if any failed_sign_request_ids are present
=end
    def retry_signature_destroy
      return if failed_sign_request_ids.blank? || retry_count > ESignature::DropboxSignConstants::SIGNATURE_DESTROY_RETRY_LIMIT
      SidekiqWorker.enqueue_at(15.minutes.from_now, ESignature::SignatureDestroyRequester, { sign_request_ids: failed_sign_request_ids, action: action , retry_count: retry_count + 1})
    end
  end
end
