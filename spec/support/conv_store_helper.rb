# frozen_string_literal: true
module ConvStoreHelper
  include ::ApiV2Helper

  def stub_conv_store_note_create(note)
    allow(ConversationStore::Service).to receive(:call).with(
      action: :create_message,
      conv_id: anything,
      msg: instance_of(Helpdesk::Note),
      options: anything
    ).and_return(fd_response_builder(status: 201, body: conv_store_note_response(note)))
  end

  def stub_conv_store_tkt_create(tkt, note)
    allow(ConversationStore::Service).to receive(:call).with(
      action: :create_conversation,
      conv: instance_of(Helpdesk::Ticket),
      msg: instance_of(Helpdesk::Note),
      options: anything
    ).and_return(fd_response_builder(status: 201, body: conv_store_tkt_response(tkt, note)))
  end

  def stub_conv_store_account_create
    allow(ConversationStore::Service).to receive(:call).with(
      action: :create_account
    ).and_return(fd_response_builder(status: 201, body: { store_account_id:  rand(10**12)} ))
  end

  def stub_conv_store_note_fetch(note)
    allow(ConversationStore::Service).to receive(:call).with(
      action: :fetch_message,
      conv_id: anything,
      msg_id: anything
    ).and_return(fd_response_builder(status: 201, body: conv_store_note_response(note)))
  end

  def conv_store_tkt_response(tkt, note)
    {
      'id' => rand(10**12),
      'account_id' => rand(10**12),
      'context_id' => tkt.id,
      'context_type' => 'ticket',
      'product_created_at' => '2024-04-22T05:17:21Z',
      'product_updated_at' => '2024-04-22T05:17:21Z',
      'system_created_at' => '2024-09-06T05:05:34.458609Z',
      'system_updated_at' => '2024-09-06T05:05:34.458609Z',
      'version' => 1,
      'created_by_product' => 'freshservice',
      'created_by_user' => 19,
      'created_by_user_type' => 1,
      'updated_by_product' => 'freshservice',
      'updated_by_user' => 19,
      'updated_by_user_type' => 1,
      'conversation_status' => 2,
      'source' => 'portal',
      'fields' => {
        'created_at' => '2024-09-04T13:58:25Z',
        'ticket_id' => tkt.id
      },
      'messages' => [
        conv_store_note_response(note)
      ]
    }
  end

  def conv_store_note_response(note)
    {
      'id' => rand(10**12),
      'account_id' => rand(10**12),
      'product_created_at' => '2024-04-22T05:17:21Z',
      'product_updated_at' => '2024-04-22T05:17:21Z',
      'system_created_at' => '2024-09-06T05:06:40.284501Z',
      'system_updated_at' => '2024-09-06T05:06:40.284501Z',
      'version' => 1,
      'created_by_product' => 'freshservice',
      'created_by_user' => 12,
      'created_by_user_type' => 1,
      'updated_by_product' => 'freshservice',
      'updated_by_user' => 12,
      'updated_by_user_type' => 1,
      'conversation_id' => rand(10**12),
      'message_body' => 'réponse en anglais',
      'source' => 'portal',
      'status' => 2,
      'fields' => {
        'note_id' => note.id,
        'created_at' => '2024-09-04T14:14:48Z',
        'locale' => 'fr',
        'ticket_id' => note.notable.id
      }
    }
  end
end
