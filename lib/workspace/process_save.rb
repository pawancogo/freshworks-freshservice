# frozen_string_literal: true
module Workspace::ProcessSave
  include Helpdesk::Services::ProcessSave

  def save(...)
    process_save do
      super(...)
    end
  end

  def save!(...)
    process_save(false) do
      super(...)
    end
  end

  def process_save(suppress_exception = true)
    tries = 1
    begin
      yield
    rescue ActiveRecord::RecordNotUnique => e
      if (e.message =~ /on_account_id_and_display_id/) && ((tries -= 1) >= 0)
        reset_display_id('workspace')
        raise e unless suppress_exception
        retry
      end
    end
  end
end
