# frozen_string_literal: true
module Release
  module ItilAssociation
    class Handler < Itil::AssociationBaseHandler
      include Itil::ModuleMappingsHelper::ChangeAssociations

      def link_itil_changes(item, change_ids)
        # TODO: Multi association support will be added to release in future, using existing mechanism for the time being
        Account.current.itil_changes.where(id: change_ids).each { |change| change.update('release_id' => item.id) }
      end

      def unlink_itil_changes(item, change_ids)
        # TODO: Multi association support will be added to release in future, using existing mechanism for the time being
        Account.current.itil_changes.where(id: change_ids).update('release_id' => nil)
      end
    end

    class Validator < Itil::AssociationBaseValidator
      def get_permitted_items
        Account.current.releases.exclude_archived_ws.permissible(@current_user).where(where_cond)
      end
    end
  end
end
