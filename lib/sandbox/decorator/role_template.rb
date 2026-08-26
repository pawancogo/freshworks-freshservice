class Sandbox::Decorator::RoleTemplate

  include Sandbox::Handler::DiffDecorator

  def decorate_data(diff)
    resolve_privilege_changes(diff)
    resolve_scope_changes(diff)
  end

  private

  def resolve_privilege_changes(diff)
    resolve_data(diff, PRIVILEGES, PRIVILEGES_BY_NAME, :privileges)
  end

  def resolve_scope_changes(diff)
    scope_hash = Helpdesk::Roles::PERMISSION_KEYS_BY_TOKEN
    resolve_data(diff, scope_hash, scope_hash.keys, :scopes)
  end

  def resolve_data(diff, data_hash, params, data_type)
    block = proc do |changes|
                next unless changes[data_type]
                prod_data = params.select{|scope| !(changes[data_type][0].to_i & 2**data_hash[scope]).zero?}
                sb_data = params.select{|scope| !(changes[data_type][1].to_i & 2**data_hash[scope]).zero?}
                removed = prod_data - sb_data
                added = (sb_data - prod_data)
                changes[data_type] = {:removed => removed, :added => added}
              end

    process_item_changes(:role, diff, &block)
  end
end