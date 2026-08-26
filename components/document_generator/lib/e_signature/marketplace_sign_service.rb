# frozen_string_literal: true
module ESignature
  class MarketplaceSignService
    include ::DocumentGenerator::SignatureUtils
    include ::DocumentGenerator::Ticket::CommonMethods

    attr_accessor :requested_document, :requested_item, :service_request

    def initialize(requested_document:)
      @requested_document = requested_document
      @requested_item = requested_document.requested_item
      @service_request = requested_item.service_request
    end

    def send_signature_request
      signature_proxy(build_signature_payload(method: :sendForESign, input: build_send_input_payload))
    end

    def cancel_signature_request
      response = signature_proxy(build_signature_payload(method: :cancelESign, input: build_cancel_input_payload))
      parse_signature_result(response)
    end

    def handle_signature_cancellation
      return unless requested_document.can_cancel?

      raise "Signature Request Cancellation Failed" unless cancel_signature_request.success?
      requested_document.status_signature_cancelled!
    end

    def handle_signature_initiation
      response = send_signature_request
      handle_signature_response(response)
    end

    private

    def handle_signature_response(response)
      send_signature_result = parse_signature_result(response)
      if send_signature_result.success?
        BaseRedis.remove_key(ESignature::Utils.esign_code(requested_item))
        requested_document.update(
          signature_request_id: envelope_id(response.body),
          status: :signature_awaiting,
          esign_app_id: app_config[:id])
      else
        requested_document.status_signature_initiation_failed!
        Rails.logger.error("SIGNATURE-INITIATION-FAILED requested_item_id:#{requested_item.id} error:#{response.body}")
        raise "Signature Request Initiation Failed"
      end
    end

    def build_signature_payload(method:, input:)
      {
        app_id: app_config[:id].to_s,
        version_id: app_config[:version_id].to_s,
        installation_id: app_config[:installed_app_id].to_s,
        data: {
          method: method,
          metadata: build_metadata(method),
          input: input
        }
      }
   end

    def build_send_input_payload
      document_template = requested_document.document_template
      payload = RequestedDocumentBlueprint.render_as_hash(requested_document, view: :marketplace_send_for_esign)
      payload[:fs_document_signers] = build_signers(document_template)
      payload[:fs_document_meta] = {
        page_layout: document_template&.page_layout || {},
        coordinate_system: document_template&.coordinate_system || {}
      }
      payload[:email_meta] = {}
      payload[:connector_credentials] = app_config[:configs]
      payload
    end

    def build_cancel_input_payload
      {
        fs_document_id: requested_document.id,
        external_document_id: requested_document.signature_request_id,
        connector_credentials: app_config[:configs]
      }
    end

    def build_metadata(method)
      {
        osr_name: nil,
        account_id: Account.current.id,
        preview_code: SecureRandom.hex(8),
        app_name: app_config[:esign_provider_name],
        app_id: app_config[:id].to_s,
        pod: PodConfig['CURRENT_POD'],
        source_type: nil,
        region: PodConfig['CURRENT_REGION'],
        start_time: Time.now.utc.iso8601(3),
        credentials_value: nil,
        callback: nil
      }
    end

    def build_signers(document_template)
      signature_info = document_template.configs['signature_info']
      signers_info = signature_info.index_by { |config| config['name'] }
      resolved_props = resolve_signature_properties(requested_item, service_request)
      signers = resolved_props.filter_map do |prop_map|
        signer_info = signers_info[prop_map['label']]
        {
          id: signer_info['id'].to_s,
          name: prop_map['signeeName'],
          email: prop_map['signeeEmail'],
          order: signer_info['order'].to_s,
          x: signer_info['x'].to_s,
          y: signer_info['y'].to_s,
          page: signer_info['page'].to_s,
          width: signer_info['width'].to_s,
          height: signer_info['height'].to_s
        }
      end
      Account.current.esm_esign_clone_fix? ? signers : signers.uniq { |signer| signer[:order] }
    end

    def signature_proxy(payload)
      ::Software::FreshOrchestratorProxy.new(url: endpoint, request_method: :post, body: payload).call
    end

    def endpoint
      "#{ORCHESTRATOR_CONFIG[:api_domain]}/hagrid/v1/app_ecosystem/e-sign/"
    end

    def parse_signature_result(response)
      if response.success? && response.body.dig('meta', 'exitCode').to_i == 0
        Rails.logger.info("Signature Request Processed Successfully: #{response.body}")
        Result.success
      else
        Result.failure
      end
    end

    def envelope_id(response_body)
      response_body.dig('result', 'envelopeId' )
    end

    def app_config
      @app_config ||= find_installed_esign_app(requested_document.resolved_esign_app_id)
    end
  end
end
