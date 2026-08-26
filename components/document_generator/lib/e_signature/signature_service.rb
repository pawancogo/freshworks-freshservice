# frozen_string_literal: true
=begin
  This class is responsible for handling the signature service related operations
=end
module ESignature
  class SignatureService
    attr_accessor :template_id, :attachment_id, :requested_item_id, :req_args, :meta_data
=begin
  @param [Hash] args
  @option args [Integer] :requested_item_id
  @option args [Integer] :attachment_id
  @option args [Integer] :template_id
  @option args [Hash] :meta_data
=end
    def initialize(args)
      @req_args = args
      @attachment_id = args[:attachment_id]
      @template_id = args[:template_id]
      @requested_item_id = args[:requested_item_id]
      @meta_data = args[:meta_data].symbolize_keys
    end

=begin
  @return [Symbol] e_sign provider class_name
=end
    def self.e_signature_provider
      :DropboxSignService
    end

=begin
  this should be overrided in e_sign provider class
  @return [hash] response from e_sign provider signature_request
=end
    def send_signature_request
      raise NotImplementedError
    end

=begin
  this should be overrided in e_sign provider class
  sends reminder to the signers
  @return [hash] response from e_sign provider reminder_request
=end
    def send_reminder_request
      raise NotImplementedError
    end

=begin
  this should be overrided in e_sign provider class
  cancels the signature request
  @return [hash] response from e_sign provider cancel_signature_request
=end
    def cancel_signature_request
      raise NotImplementedError
    end

=begin
  this should be overrided in e_sign provider class
  destroys the signature requests in esign_provider
  @return [hash] response from e_sign provider destroy_signature_request
=end
    def destroy_signature_request
      raise NotImplementedError
    end

=begin
  this should be overrided in e_sign provider class
  downloads the file from drobox
  @return [hash] response from e_sign provider cancel_signature_request
=end
    def download_file_request
      raise NotImplementedError
    end

    private

=begin
  returns the signers details
  @return [Array] signers details
=end
    def get_signers
      meta_data[:signature_meta]
    end

=begin
  returns the signature request meta data
  @return [Hash] signature request meta data
=end
    def get_sign_positions
      template = Account.current.document_templates.find_by(id: template_id)
      DocumentGenerator::TemplateBlueprint.render_as_json(template.configs['signature_info'], view: :sign_positions)
    end

=begin
  returns the attachment url
  @return [String] attachment url
=end
    def get_attachment_url
      Account.current.attachments.find_by(id: attachment_id).attachment_url_for_api
    end

=begin
  returns the reminder params
  @return [Hash] reminder params
=end
    def get_reminder_params
      {
        email_address: meta_data[:email_id]
      }
    end
  end
end
