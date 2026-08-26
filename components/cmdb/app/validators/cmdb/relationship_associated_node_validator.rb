# frozen_string_literal: true
class Cmdb::RelationshipAssociatedNodeValidator < ApiValidator
  private

  def invalid?
    set_account_n_user
    !valid?
   end

  def set_account_n_user
    @account = Account.current
    @current_user = User.current
  end

  def valid?
    case get_node_type
    when 'asset'
      @account.config_items.active.permissible(@current_user).exists?(display_id: value)
    when 'agent'
      @account.agents.exists?(id: value)
    when 'department'
      @account.departments.exists?(id: value)
    when 'requester'
      @account.requesters.exists?(id: value)
    when 'software'
      @account.cmdb_applications.permissible(@current_user).exists?(id: value)
    end
  end

  # for validating, node_id/primary_id/secondary_id we need its type, which is available in node_type/primary_type/secondary_type,
  # getting value of node_type/primary_type/secondary_type from this method.
  def get_node_type
    key = attribute.to_s.sub('id', 'type')
    @node_type = record[key.to_sym]
  end

  def message
    Asset::RelationshipConstants::ERROR_MESSAGE_KEY_N_PLACEHOLDER[@node_type.to_sym][:key]
  end

  def custom_error_options
    { Asset::RelationshipConstants::ERROR_MESSAGE_KEY_N_PLACEHOLDER[@node_type.to_sym][:placeholder] => value }
  end
end
