class Helpdesk::NoteBodyWeekly < Helpdesk::Mysql::DynamicTable

  def self.find_note_body(table_name, note_id, account_id)
    self.table_name = table_name
    find_by(note_id: note_id, account_id: account_id)
  end
end
