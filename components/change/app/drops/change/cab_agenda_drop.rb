class Change::CabAgendaDrop < BaseDrop

  def comments
    @source.comments
  end

  def change
    @source.itil_change
  end

end
