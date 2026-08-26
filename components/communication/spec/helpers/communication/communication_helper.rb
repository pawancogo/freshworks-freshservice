# frozen_string_literal: true

module CommunicationHelper
  def create_communication(account, options = {})
    communication = build_communication(account)
    set_subject(communication, options[:subject])
    set_message(communication, options[:message])
    set_sender_id(communication, options[:sender_id])
    set_sender_email(communication, options[:sender_email])
    set_object_id(communication, options[:object_id])
    set_object_type(communication, options[:object_type])
    set_attachments(communication, options[:attachment_ids])
    communication.save!
    communication
  end

  private

  def build_communication(account)
    communication = FactoryBot.build(:communication)
    communication.account = account
    communication
  end

  def set_subject(communication, subject)
    communication.subject = subject || Faker::Lorem.sentence(word_count: 5)
  end

  def set_message(communication, message)
    communication.message = message || Faker::Lorem.sentence(word_count: 10)
  end

  def set_sender_id(communication, sender_id)
    communication.sender_id = sender_id || Faker::Number.number(digits: 5).to_i
  end

  def set_sender_email(communication, sender_email)
    communication.sender_email = sender_email || Faker::Internet.email
  end

  def set_object_id(communication, object_id)
    communication.object_id = object_id || Faker::Number.number(digits: 5).to_i
  end

  def set_object_type(communication, object_type)
    communication.object_type = object_type || 'tickets'
  end

  def set_attachments(communication, attachment_ids)
    communication.attachment_ids = attachment_ids
  end

  def communication_params(object_record, sender, options = {})
    {
      object_id: object_record.display_id,
      object_type: 'tickets',
      sender_id: sender.id,
      sender_email: sender.email,
      channels: [{ channel_type: 'email', notifiers: sample_notifiers }],
      subject: Faker::Lorem.sentence(word_count: 3),
      message: Faker::Lorem.sentence(word_count: 3)
    }
  end

  def communication_public_params(object_record, sender, options = {})
    {
      object_id: object_record.display_id,
      object_type: 'tickets',
      sender_id: sender.id,
      sender_email: sender.email,
      notifiers: sample_notifiers,
      subject: Faker::Lorem.sentence(word_count: 3),
      message: Faker::Lorem.sentence(word_count: 3)
    }
  end
end
