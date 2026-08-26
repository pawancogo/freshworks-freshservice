# frozen_string_literal: true
class Board::DefaultTicketBoard < Board::TicketBoard
  skip_callback :commit, :after, :clear_cache_on_create_and_delete
  skip_callback :commit, :after, :clear_cache
  validates :name, uniqueness: { scope: [:account_id, :user_id] }

  before_destroy :stop_destroy

  def self.deserialize_from_params(params)
    filter = Board::DefaultTicketBoard.new(params[:wf_model])
    filter.user = User.current
    filter.deserialize_from_params(params)
  end

  def default?
    true
  end

  private

  def stop_destroy
    errors[:base] = :undestroyable
    throw(:abort)
  end
end
