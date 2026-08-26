# frozen_string_literal: true
module StrongParams
  module AccountAdditionalSettings
    private

    def permit_cname
      :account_additional_settings
    end

    def accessible_permit_keys
      [:bcc_email, :supported_languages, :email_cmds_delimeter]
    end

    def allowed_permit_action?
      [:update].include?(action_name.to_sym)
    end
  end
end
