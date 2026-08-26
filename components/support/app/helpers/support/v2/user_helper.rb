# frozen_string_literal: true

module Support::V2::UserHelper
  def user_info_json
    sanitize_json(current_user.as_blueprint(view: :support_placeholders, is_assumed_user: is_assumed_user?))
  end
end
