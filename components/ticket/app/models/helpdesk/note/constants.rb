class Helpdesk::Note
  module Constants
      extend ActiveSupport::Concern

	SOURCES = %w{email form note status meta feedback forward_email document contextual_collab_note}

  NOTE_TYPE = { true => :private, false => :public }
  
  SOURCE_KEYS_BY_TOKEN = Hash[SOURCES.zip((0..SOURCES.size-1).to_a)]
  
  ACTIVITIES_HASH = { Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:feedback_widget] => "cssurvey" }

  CATEGORIES = {
    :customer_response => 1,
    :agent_private_response => 2,
    :agent_public_response => 3,
    :third_party_response => 4,
    :meta_response => 5
  }
	
  CATEGORIES_BY_TOKEN = CATEGORIES.invert
  end
end