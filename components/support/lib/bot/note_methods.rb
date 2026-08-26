# frozen_string_literal: true
module Bot::NoteMethods
  include SupportNoteControllerMethods
  include CloudFilesHelper

  def create_note
    @attachments = params[:helpdesk_note].delete(:attachments)
    @note = (@ticket || ticket).notes.build({
                                              incoming: true,
                                              private: false,
                                              source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
                                              user_id: current_user && current_user.id
                                            }.merge!(params[:helpdesk_note]))

    associate_attachments(@note, params)
    build_attachments
    return unless @note.save_note
    update_cc_list if privilege?(:department_head)
    @note
  end
end
