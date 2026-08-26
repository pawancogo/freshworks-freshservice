class AuditLog::Transformers::SandboxJob < AuditLog::Transformers::Base

  ACTION_MAPPER_HASH = {
      "account_creation" => "create",
      "sync_sandbox" => "update",
      "destroy_sandbox" => "delete"
  }

  def transform_description
    render_audit_log(@action)
  end

  private
  def render_audit_log(action)
    if action.to_sym.eql?(:update)
      properties = @entry[:content][:properties]
      job_type = properties[:job_type_hash][:name]
      status = properties[:status_hash][:name]
      [I18n.t("sandbox.audit.#{job_type}.#{status}")]
    end
  end

  def object_name(properties)
    I18n.t("admin.home.index.sandbox")
  end

  def action_name
      I18n.t("audit_log.transformer.action_type.#{ACTION_MAPPER_HASH[@entry[:content][:properties][:job_type_hash][:name]]}")
  end
end