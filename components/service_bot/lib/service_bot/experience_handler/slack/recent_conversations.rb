# frozen_string_literal: true
class ServiceBot::ExperienceHandler::Slack::RecentConversations

  def initialize(notes:)
    @notes = notes
  end

  def recent_conversations
    @notes.map.with_index do |note|
      {
        name: user_handle(email: User.find_by(id: note.user_id).email) || User.find_by(id: note.user_id).name,
        created_at: format_date(note.created_at),
        comments: note.body.to_s.truncate(1000, separator: '').presence,
        is_private: note.private
      }
    end
  end

  private

  def user_handle(email:)
    ServiceBot::Slack::UserInfo.new(params: { user_email: email }).call[:user_handle]
  end

  def format_date(date)
    (Date.current.year == date.year) ? date.strftime('%a, %b %-d %l:%M %p') : date.strftime('%a, %Y, %b %-d %l:%M %p')
  end
end
