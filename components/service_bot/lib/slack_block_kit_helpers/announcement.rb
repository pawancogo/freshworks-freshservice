# frozen_string_literal: true

module SlackBlockKitHelpers
  class Announcement
    def self.posted_by(announcement)
      "*#{I18n.t('posted_by')}:* #{announcement.user.name}"
    end
  end
end
