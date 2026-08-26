module RabbitMq::Keys

  # IMPORTANT!!! - Always add new subscribers for the models at the last

  TICKET_SUBSCRIBERS           =  %w[auto_refresh reports collaboration]
  NOTE_SUBSCRIBERS             =  %w[auto_refresh reports]
  REQUESTED_ITEM_SUBSCRIBERS   =  %w[reports]
  ACCOUNT_SUBSCRIBERS          =  %w[collaboration]
end
