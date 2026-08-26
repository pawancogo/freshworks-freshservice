# frozen_string_literal: true
module AccountSignup
  module WorkspaceHelper
    def create_primary_ws
      account.itsm_workspaces.create!({ name: workspace_name, account_id: account.id, primary: true, state: Workspace::WORKSPACE_STATE[:active],
                                   template_type: cloud_type_params.dig(:template_type_id), seed_data: true, seed_template_data: true })
      # During signup without template type primary email will be created with hr email
      # we need to update it based on selected workspace
      update_primary_email_config unless template_type.to_s == existing_template_in_email
    end

    private

    def workspace_name
      msp_or_skipped? ? 'My Team' : I18n.t("js_translations.workspace.templates.#{template_type}.name")
    end

    def msp_or_skipped?
      cloud_type_params[:msp] || (@skipped == true && esm_cloud_type?)
    end

    def template_type
      Workspace::TEMPLATE_TYPE_BY_ID[cloud_type_params[:template_type_id]]
    end

    def update_primary_email_config
      email_prefix =
        if %w[all_purpose blank_template].include?(template_type.to_s) && esm_cloud_type?
          ::MailboxConstants::ESM_DEFAULT_MAILBOX_NAME
        else
          template_type
        end
      email = "#{email_prefix.to_s}@#{account.full_domain}"
      account.primary_email_config.update(to_email: email, reply_email: email)
    end

    def existing_template_in_email
      account.primary_email_config.to_email.split('@')[0]
    end
  end
end
