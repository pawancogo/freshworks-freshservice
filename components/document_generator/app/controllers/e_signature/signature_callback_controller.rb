# frozen_string_literal: true

=begin
  This controller is used to receive the callbacks from Dropbox.
  The callbacks are received for the following events: signature_request_signed,
  signature_request_all_signed, signature_request_declined.
=end
module ESignature
  class SignatureCallbackController < DocumentGenerator::ApplicationController
    include ESignature::DropboxSignConstants
    skip_before_action :set_current_account
    skip_before_action :check_privilege, :verify_authenticity_token,
                       :check_day_pass_usage_with_user_time_zone, :build_object, :load_object, only: :dropbox_callback

    def dropbox_callback
      safe_send(@event_type)
      return callback_response
    end

    private

    def signature_request_signed
      signature_request_sync
      @item.requested_document.update!(signed_at: Time.zone.at(@event_time.to_i)) if @item.requested_document.present?
    end

    def signature_request_declined
      signature_request_sync
      return if @item.blank?
      Rails.logger.tagged('SIGNATURE-CALLBACK-DECLINED') { Rails.logger.error("Got signature declined callback for account: #{Account.current.id} and signature_id: #{@item.signature_id} when document status is #{@item.requested_document.status}") } if @item.requested_document.present? and !@item.requested_document.status_signature_awaiting?
      update_signature_usage_status(@item.sign_request_id, :declined)
      SidekiqWorker.enqueue(ESignature::SignatureDestroyRequester, { sign_request_ids: [@item.sign_request_id], action: :destroy })
      @item.requested_document.update!(status: :signature_declined) if @item.requested_document.present?
    end

    def signature_request_expired
      signatures = Account.current.signature_requests.where(sign_request_id: @sign_request_id)
      update_signature_usage_status(@sign_request_id, :expired)

      requested_document = associated_requested_document || signatures.first&.requested_document
      return if requested_document.blank?

      requested_document.add_signature_meta(expired_at: Time.zone.at(@event_time.to_i))
      requested_document.update!(status: :signature_expired, meta: requested_document.meta)
    end

    def signature_request_all_signed
      signature_request = params.dig('json', 'signature_request')
      sign_request_id = signature_request['signature_request_id']
      meta_data = signature_request['metadata'].slice('attachment_id', 'requested_item_id', 'requested_document_id', 'requester_note_meta')
      args = meta_data.merge!({ sign_request_id: sign_request_id })
      update_signature_usage_status(sign_request_id, :signed)
      SidekiqWorker.enqueue(ESignature::SignedDocumentDownloader, args)
    end

=begin
  Overriding this method to allow multipart_form content type.
=end
    def valid_content_type?
      super || request.content_mime_type.ref.eql?(:multipart_form)
    end

=begin
  Overriding this method to set the current account and portal from the request headers.
=end
    def select_shard
      return if valid_request? == CALLBACK_SUCCESS_MSG
      Sharding.select_shard_of(@account_id) do
        @current_account = Account.fetch_by_id(@account_id).make_current
        @current_user = @current_account.system_user_from_cache.make_current
        yield
      end
    end

    def parse_request
      params[:json] = JSON.parse(params[:json])
      @event_type = params.dig(:json, 'event', 'event_type')
      @event_time = params.dig(:json, 'event', 'event_time')
      @event_hash = params.dig(:json, 'event', 'event_hash')
      @account_id = params.dig(:json, 'signature_request', 'metadata', 'account_id')
      @sign_request_id = params.dig(:json, 'signature_request', 'signature_request_id')
    end

    def associated_requested_document
      requested_document_id = params.dig(:json, 'signature_request', 'metadata', 'requested_document_id')
      @requsted_document ||= Catalog::RequestedDocument.find_by(id: requested_document_id) if requested_document_id.present?
    end

=begin
Validates the request by comparing the event_hash with the hash generated from the event_time and event_type.
=end
    def valid_request?
      parse_request
      valid_req = @event_hash.eql?(OpenSSL::HMAC.hexdigest(OpenSSL::Digest::Digest.new('sha256'), CONFIG[:token], (@event_time + @event_type)))
      render_request_error :invalid_signature, 401 unless valid_req
      return callback_response unless PROCESSABLE_EVENTS.include?(@event_type)
    end

    def callback_response
      @json_response = CALLBACK_SUCCESS_MSG
      render '/json_response', status: :ok
    end

    def signature_request_sync
      signature_id = params.dig('json', 'event', 'event_metadata', 'related_signature_id')
      signature = params.dig('json', 'signature_request', 'signatures').detect { |sign| sign['signature_id'] == signature_id }
      @item = Account.current.signature_requests.find_by(signature_id: signature_id)
      return log_and_render_404(signature_id) if @item.blank?
      meta_info = @item.meta_info || {}
      meta_info.merge!({
        signed_at: signature['signed_at'].present? ? Time.zone.at(signature['signed_at']) : nil,
        decline_reason: signature['decline_reason'],
        last_viewed_at: signature['last_viewed_at'].present? ? Time.zone.at(signature['last_viewed_at']) : nil
      })
      meta_info[:declined_at] = Time.zone.at(@event_time.to_i) if @event_type == 'signature_request_declined'
      @item.update({ state: signature['status_code'], meta_info: meta_info })
    end

    def update_signature_usage_status(sign_request_id, status)
      signature_usage = Account.current.signature_usage.find_by(sign_request_id: sign_request_id)
      if signature_usage.present?
        signature_usage.update(status: status)
      else
        Rails.logger.error("Signature Usage not found for Account: #{Account.current.id} and sign request ID: #{sign_request_id}")
      end
    end
  end
end
