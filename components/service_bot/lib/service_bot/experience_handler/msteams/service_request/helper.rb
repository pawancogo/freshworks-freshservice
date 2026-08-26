# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Msteams
      module ServiceRequest
        module Helper
          include Support::Catalog::Items::Access

          def item_access?
            item && !item_not_visible?(item, User.current)
          end

          def item
            @item ||= Account.current.catalog_items.active.visible.find_by(display_id: payload['display_id'])
          end

          def error_message
            I18n.t('answer_bot.item_not_found')
          end

          def scope
            @params[:action_block][:scope].eql?('personal') ? 'DM' : 'GROUP'
          end

          def trace_id
            payload['trace_id']
          end

          def ticket
            @ticket ||= Account.current.tickets.find(@params[:ticket_id])
          end

          def profile_unique_id
            @params[:app_users][0][:profile][:profile_unique_id]
          end
        end
      end
    end
  end
end
