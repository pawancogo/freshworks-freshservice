class SettingDelegator < BaseDelegator
	attr_accessor :user_id
	validate :validate_user_id
	
	def validate_user_id
			fs_user = User.find_by(id: self[:user_id])
			errors.add(:user_invalid, :user_invalid) if !fs_user.present? || !fs_user.agent?
		end
end