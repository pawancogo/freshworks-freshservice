# frozen_string_literal: true

module DocumentGenerator
  module SignatureUtils
    include Marketplace::ApiActions

    def marketplace_installed_esign_apps
      sanitized_esign_apps.select { |app| app[:installed_app_id].present? }
    end

    def installed_esign_apps
      apps = marketplace_installed_esign_apps.push({ id: DocTemplate::Constants::NATIVE_APP_ID.to_s, name: 'native' })
      apps
    end

    def find_installed_esign_app(app_id)
      get_esign_apps.detect do |app|
        app[:installed_app_id].present? && app[:id] == app_id
      end
    end

    def esign_app_enabled?(app_id)
      return true if app_id == DocTemplate::Constants::NATIVE_APP_ID
      app = find_installed_esign_app(app_id)
      return false if app.blank?

      app[:esign_enabled] && app[:app_enabled]
    end

    module_function

    def build_signature_meta(document, meta)
      signature_info = document.document_template.configs['signature_info']
      return if signature_info.blank?
      signers = meta.group_by { |s| s['order'] }.transform_values(&:first)
      signature_info.map do |sig|
        signer = signers[sig['order']]
        signer.present? ? sig.merge(signer: { name: signer['name'], email: signer['email_address'] }) : sig
      end
    end
  end
end
