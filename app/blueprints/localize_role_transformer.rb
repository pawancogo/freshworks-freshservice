# frozen_string_literal: true

class LocalizeRoleTransformer < Blueprinter::Transformer
  def transform(result_hash, role, options = {})
    if role.default?
      default_role_label = role.name.parameterize.underscore
      result_hash[:name] = I18n.t("roles.default_roles.#{default_role_label}")
      result_hash[:description] = I18n.t("roles.default_roles.#{default_role_label + '_description'}")
    else
      result_hash[:name] = role.name
      result_hash[:description] = role.description
    end
  end
end
