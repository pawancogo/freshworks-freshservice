# frozen_string_literal: true

module Communication
  class EmailCommunicationDeliveryWorker < BaseWorker
    sidekiq_options queue: :communications, retry: 3

    def perform(args)
      communication = Account.current.communications.includes(:communication_channels).find(args[:id])
      Channels::Email::EmailDeliveryService.new(communication).send_communications
    end
  end
end
