# frozen_string_literal: true

module Channel
  class EmailTemplatesController < ::EmailTemplatesController
    include Channel::Internal::InternalServicesConcern
  end
end
