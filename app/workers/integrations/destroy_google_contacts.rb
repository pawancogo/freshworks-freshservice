# frozen_string_literal: true
class Integrations::DestroyGoogleContacts < BaseWorker
  sidekiq_options queue: :integrationbg_Worker

  def perform(args)
    user = User.find_by(id: args[:user_id])
    return unless user
    user.google_contacts.each do |google_contact|
      google_contact.destroy and next if google_contact.google_account.nil?
      google_contact.google_account.delete_google_contact([user])
    end
  end
end
