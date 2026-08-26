class Workers::PcrDelete < BaseWorker

  sidekiq_options queue: :purge_data

  def perform(args)
    priv_class = args[:cname].pluralize
    performing_user = Account.current.users.find_by(id: args[:current_user_id])
    name = args[:cname]
    name = "itil_change" if name.eql?("change")
    scoper = Account.current.safe_send(name.pluralize)
    # if args[:ids] is present it is delete forever operation or else it is empty_trash operation
    where_params = args[:ids] ? { display_id: args[:ids], deleted: 1 } : { deleted: 1 }
    addl_where = get_addl_condtional_clause(performing_user, priv_class)
    scoper.where(where_params).where(addl_where).find_each(batch_size: 300) do |item|
      item.destroy
    end
  end

  private

  def get_addl_condtional_clause(performing_user, priv_class)
    condition_clause = ''
    privilege = "delete_#{priv_class}".to_sym
    condition_clause += "#{ Workspace::PermissibleQuery::Pcr.build(performing_user, priv_class, privilege) }"
    condition_clause
  end
end
