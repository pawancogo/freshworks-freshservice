# frozen_string_literal: true
module ESignature
  module DropboxSignConstants
    CONFIG = Psych::load_file(DocumentGenerator::Engine.root.join('config', 'dropbox_sign.yml'))[Rails.env].deep_symbolize_keys!
    DB_ENDPOINT = 'https://api.hellosign.com/v3'
    ENDPOINTS = {
      create_sign: "#{DB_ENDPOINT}/signature_request/send",
      reminder: "#{DB_ENDPOINT}/signature_request/remind",
      cancel: "#{DB_ENDPOINT}/signature_request/cancel",
      destroy: "#{DB_ENDPOINT}/signature_request/remove",
      download_file: "#{DB_ENDPOINT}/signature_request/files",
    }
    HEADERS = { 'Content-Type' => 'application/json', 'Authorization' => "Basic #{Base64.strict_encode64("#{CONFIG[:token]}:")}" }
    CALLBACK_SUCCESS_MSG = "Hello API Event Received"
    PROCESSABLE_EVENTS = %w[signature_request_signed signature_request_declined signature_request_all_signed signature_request_expired]
    SIGNATURE_REQ_EXPIRY = 60
    SIGNATURE_DESTROY_RETRY_LIMIT = 3
  end
end
