# frozen_string_literal: true

class Itil::DeleteAliasesFid < BaseWorker
  sidekiq_options queue: :delete_aliases_fid

  def perform(args)
    delete_aliases_in_fid(args[:user_email], args[:forget_or_deactivate])
  end

  def delete_aliases_in_fid(user_eml, forget)
    curr_acct = Account.current
    delete_aliases = true
    other_acct_id = nil
    begin
      Organisation.current.account_ids.each do |account_id|
        Sharding.select_shard_of(account_id) do
          acct = Account.fetch_by_id(account_id).make_current
          next if curr_acct.id == acct.id || !(acct.freshid_org_v2_enabled?)
          other_acct_id = acct.id
          user = acct.all_contacts.find_by('email = ?', user_eml)
          if user && !(user.deleted?)
            delete_aliases = false
            Account.reset_current
            break
          end
          Account.reset_current
        end
      end
      Account.fetch_by_id(curr_acct.id).make_current
      delete_alias_if_agent(delete_aliases, user_eml, curr_acct.id, forget, other_acct_id)
    rescue => err
      Rails.logger.info "Error while fetching accounts >>> #{err.inspect}"
    end
  end

  def delete_alias_if_agent(delete_aliases, user_eml, curr_acct_id, forget, other_acct_id)
    return unless delete_aliases || (forget && other_acct_id.nil?)
    acct_id = forget ? other_acct_id : curr_acct_id
    acct = Account.fetch_by_id(acct_id).make_current
    fid_user = Freshid::V2::Models::User.find_by_email(user_eml)
    fs_user = acct.all_users.find_by('email = ?', user_eml)
    unless fid_user || fs_user
      make_curr_account(curr_acct_id) if acct_id != curr_acct_id
      return
    end
    delete_aliases = []
    fid_user.alias.each do |alias_obj|
      next if alias_obj[:label_name] == 'email'
      delete_aliases << {label_id: alias_obj[:label_id], label_name: alias_obj[:label_name].to_s, alias_value: ''}
    end
    response = fs_user.class.freshid_user_class.new({ uuid: fs_user.freshid_user_id, id: fs_user.freshid_user_id }).update({alias: delete_aliases}) if delete_aliases.present? && fs_user
    make_curr_account(curr_acct_id)
    response
  end

  def make_curr_account(acct_id)
    Account.reset_current
    Account.fetch_by_id(acct_id).make_current
  end
end
