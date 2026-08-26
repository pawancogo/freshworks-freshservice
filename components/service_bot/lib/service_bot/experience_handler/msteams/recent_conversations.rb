# frozen_string_literal: true
class ServiceBot::ExperienceHandler::Msteams::RecentConversations

  def initialize(notes:)
    @notes = notes
  end

  def recent_conversations
    @notes.map.with_index do |note|
      {
        name: note.user.name,
        created_at: format_date(note.created_at),
        comments: note.body,
        read_less_comments: note.body.to_s.truncate(250, separator: '').presence,
        is_private: note.private
      }
    end
  end

  private

  def format_date(date)
    (Date.current.year == date.year) ? date.strftime('%a, %b %-d %l:%M %p') : date.strftime('%a, %Y, %b %-d %l:%M %p')
  end
end
