# frozen_string_literal: true

class Helpdesk::NoteBody < ApplicationRecord
  self.table_name =  :helpdesk_note_bodies
  self.primary_key = :id

  belongs_to_account
  belongs_to :note, class_name: 'Helpdesk::Note', foreign_key: :note_id

  scope :default_select, -> {
    select("id, note_id, account_id, body, body_html, full_text, full_text_html")
  }

  scope :lite_select, -> {
    select("id, note_id, account_id, body, body_html")
  }
  after_commit :unset_detected_language, on: [:update]

  def self.force_index(index_name)
    from("#{table_name} FORCE INDEX(#{index_name})")
  end

  private

  def unset_detected_language
    return unless account.freddy_translations_enabled?
    note.notable_type.eql?('Helpdesk::Ticket') &&
      saved_change_to_body? &&
      note.detected_lang.present? &&
      note.update_detected_lang(nil)
  end
end