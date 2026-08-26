 class ProjectDelegator < BaseDelegator

   validate :valid_owner?, if: -> { self[:owner_id].present? }

   private

   def valid_owner?
      user = User.find_by(id: self[:owner_id]) 

      if !user || user.deactivated_agent? || !(user.privilege?(:manage_own_projects) || user.privilege?(:manage_all_projects))
        errors.add(:owner_id, :invalid_owner_id, id: self[:owner_id])
      end
   end
  end