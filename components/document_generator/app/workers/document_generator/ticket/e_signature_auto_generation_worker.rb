# frozen_string_literal: true
=begin
  This class is responsible for sending signature request to esign provider
=end
module DocumentGenerator
  module Ticket
    class ESignatureAutoGenerationWorker < DocumentGenerator::Ticket::AutoGenerationWorker
      include ESignature::Utils
      include ::DocumentGenerator::SignatureUtils
      attr_reader :esign_req_args

=begin
  Below params has been initialized in the extended class
  @param [Hash] :args
  @option [Integer] :requested_item_id
  @option [Object] :service_request
  This will perform below actions:
    generating pdf
    sending the pdf to esign provider
=end
      def handle_document_generation
        unless check_esign_app_enabled
          Rails.logger.info('Esign app disabled')
          key = Redis::RedisKeys.multi_key(:e_signature_status, Account.current.id, requested_item.id)
          BaseRedis.remove_key(key)
          return
        end
        @resolved_props = Account.current&.esm_doc_list_view? ?
          document_template_properties(requested_item, service_request, template_key: 'field_name') :
          document_template_properties(requested_item, service_request)
        generate_document
        handle_signature_request if attachment.present? && valid_signature_args?
      end

      private

=begin
  This will perform below actions:
    validating the signature request params
    signature request status update if failed
=end
      def valid_signature_args?
        @esign_req_args = esign_request_payload
        signature_request = ESignature::RequestArgsValidation.new(esign_req_args[:meta_data].deep_symbolize_keys)
        return true if signature_request.valid?
        key = Redis::RedisKeys.multi_key(:e_signature_status, Account.current.id, requested_item.id)
        messages = signature_request.errors[:signature_meta] || []
        if messages.any? { |m| m.include?('valid email address') || m.include?('type String') }
          BaseRedis.set_key_and_expiry(key, { status: ::DocumentGenerator::Constants::ESIGN_EMAIL_VALIDATION_FAILED }.to_json)
        else
          signature_request_failed
        end
        Rails.logger.tagged('SIGNATURE-REQUESTER-AUTO-VALIDATION-FAILED') { Rails.logger.error("account_id:#{Account.current.id} requested_item_id:#{requested_item.id} ticket_id:#{service_request.display_id} Error: \n #{signature_request.error_options.inspect}") }
        return false
      end

=begin
  esignature_request payload to be sent to esign_provider
=end
      def esign_request_payload
        {
          attachment_id: attachment.id,
          template_id: requested_item.item.template_id,
          requested_item_id: requested_item.id,
          requested_document_id: attachment.attachable.id,
          meta_data: {
            email_meta: signer_email_content,
            signature_meta: construct_signature_meta(requested_item.item.document_template)
          }
        }
      end

      def signer_email_content
        I18n.with_locale(service_request.requester.language.to_sym) do
          {
            title: I18n.t('js_translations.document_template.signee_mail_subject'),
            subject: I18n.t('js_translations.document_template.signee_mail_subject'),
            message: I18n.t('js_translations.document_template.signee_mail_messsage', requester: service_request.requester_name, service_item: requested_item.item.name)
          }
        end
      end

=begin
@param [Model] :document_template
  This will perform below actions:
    gets the signer's order
    updates the signer's info structure in resolved_props
=end
      def construct_signature_meta(template)
        signer_order = template.configs['signature_info'].each_with_object({}) do |config, hash|
          hash[config['name']] = config['order']
        end
        resolved_props[:esign_props].map! do |prop_map|
          { name: prop_map['signeeName'], email_address: prop_map['signeeEmail'], order: signer_order[prop_map['label']], label: prop_map['label'] }
        end
      end

      def check_esign_app_enabled
        app_id = requested_item.item.document_template.resolved_esign_app_id
        esign_app_enabled?(app_id)
      end
    end
  end
end
