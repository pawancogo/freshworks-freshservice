# frozen_string_literal: true
module Seeds
  module Helper
    module HelpdeskTicketSources
      def seed_helpdesk_ticket_sources(source_list)
        return if current_account.cloned_account?
        Helpdesk::TicketSource.seed_many(:account_id, :value, :default, source_list.map.with_index(1) do |src, pos|
          {
            account_id: current_account.id,
            value: src[1],
            choice_id: src[2],
            default: true,
            position: pos,
            field_type: Itil::FieldChoice::FIELD_TYPE[:ticket_source],
            visible: (src[3].blank? ? true : current_account.features_included?(src[3]))
          }
        end
        )
      end
    end
  end
end
