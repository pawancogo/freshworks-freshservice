# frozen_string_literal: true

module Solution
  class Folder
    module PortalAccessMethods
      private

      def remove_portal_accesses(portal_ids)
        portal_accesses.where(portal_id: portal_ids).destroy_all
      end

      def create_portal_accesses(portal_ids)
        (portal_ids || []).uniq.each do |portal_id|
          portal_accesses.build(portal_id: portal_id)
        end
      end

      def update_portal_accesses(new_portal_ids)
        new_portal_ids = (new_portal_ids || []).uniq
        old_portal_ids = portal_accesses.pluck(:portal_id)
        to_remove = old_portal_ids - new_portal_ids
        to_add = new_portal_ids - old_portal_ids
        self.portal_ids_changed = true if to_remove.any? || to_add.any?
        remove_portal_accesses(to_remove)
        create_portal_accesses(to_add)
      end
    end
  end
end
