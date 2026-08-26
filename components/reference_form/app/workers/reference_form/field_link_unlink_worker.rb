# frozen_string_literal: true
module ReferenceForm
  class FieldLinkUnlinkWorker < BaseWorker
    sidekiq_options queue: :reference_form_fields

    include Helpdesk::Utils::LocaleMethods

    def perform(args)
      set_current_user(args[:current_user_id])
      args[:link_unlink_field_service].constantize.new(args).send(args[:action])
    end

    private

    def set_current_user(user_id)
      user = Account.current.users.find_by(id: user_id)
      user.make_current
      set_locale
    end
  end
end
